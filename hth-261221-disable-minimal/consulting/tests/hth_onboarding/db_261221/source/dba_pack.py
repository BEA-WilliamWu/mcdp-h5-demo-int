"""Prepare editable, SQL-only 261221 templates. This utility never accepts credentials."""
from argparse import ArgumentParser
from io import BytesIO
from pathlib import Path
import re
from textwrap import indent
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

import build
import bco_modules as modules
import hth_modules

BCO = ('HTH_CODE_KEY', 'DSP_MGMT_URL', 'DSP_MGMT_CLIENT_ID', 'DSP_MGMT_CLIENT_SECRET')
BCO_TEMPLATE_HEADER = (
    '-- 261221 | BCO 02 | TEMPLATE | Do not run with empty release values.\n'
    '-- UATC regression uses UATC/BCO/02_adapter_config.sql from HTH-261221-UATC-BCO-SMOKE-ONLY.7z.\n'
    '-- Production requires the approved production values. Never use UATC credentials in production.\n')
BM = ('BM_MAKER_POLICY', 'BM_APPROVER_POLICY')
ENV = {
    'UATC': ('BEA_HTHUAT', 'UATC-FirstInstall'),
    'PROD': ('HTH_BEA', 'PROD-FirstInstall'),
}
TEMPLATES = build.OUT


def once(text, old, new):
    if text.count(old) != 1:
        raise ValueError('Unexpected SQL block structure: ' + old)
    return text.replace(old, new)


def standalone(action, title, body, names=()):
    """Use release constants in static SQL only. Dynamic SQL keeps its own USING parameters."""
    body = body[body.index('DECLARE\n'):]
    declarations = []
    for name in names:
        var = 'c_' + name
        declarations.append(f"  {var:<26} CONSTANT VARCHAR2(4000) := q'[]';")
        body, count = re.subn(':' + name + r'\b', var, body)
        if not count:
            raise ValueError('Unused input ' + name)
    if declarations:
        body = once(body, 'DECLARE\n', """DECLARE
  -- Release preparation only. Fill each empty q'[]' below before distribution.
  -- Insert the exact approved text between [ and ]. Use another delimiter if it contains ]'.
""" + '\n'.join(declarations) + '\n  -- End of release values. No operator input.\n')
    body, markers = re.subn(r":HTH261221_RESULT := '([A-Z_]+)';",
        lambda m: f"DBMS_OUTPUT.PUT_LINE('HTH261221|{action}|{m[1]}');", body)
    if markers != 2 or not body.rstrip().endswith('END;'):
        raise ValueError('Missing terminal result for ' + action)
    # The other colons in the templates occur inside SQL text, never as client binds.
    if re.search(r':(?:HTH|BCO|BM|DSP)[A-Z0-9_]+', body) or '1/0' in body:
        raise ValueError('External input or legacy error sentinel in ' + action)
    header = BCO_TEMPLATE_HEADER if action == 'BCO_02' else ''
    return build.block(f"""{header}-- 261221 | {title}
-- Dedicated connection. Run the entire file as a script. Stop the job on error.
-- Restricted after preparation. Do not echo, trace, publish or commit filled copies.
SET ECHO OFF
SET VERIFY OFF
SET DEFINE OFF
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
{body.rstrip()}
/""")


# No environment or owner name is needed. Refuse a redirected session or a BCO installation.
HTH_GUARD = """  IF SYS_CONTEXT('USERENV','CURRENT_SCHEMA')<>SYS_CONTEXT('USERENV','SESSION_USER')
     OR USER IN ('SYS','SYSTEM') THEN
    RAISE_APPLICATION_ERROR(-20621,'Connect directly as the HTH table owner');
  END IF;
  SELECT COUNT(*) INTO {counter} FROM USER_TABLES
    WHERE TABLE_NAME IN ('DIGX_FW_CONFIG_ALL_O','DIGX_CZ_FW_CONFIG_ALL_O','DIGX_CM_TASK','HTH261221_FB_LOG');
  IF {counter}<>0 THEN
    RAISE_APPLICATION_ERROR(-20621,'BCO tables found. Connect as the HTH table owner');
  END IF;"""


def owner_sql(body):
    """Scope the shared DBA scripts to the connected HTH owner, including dynamic SQL."""
    body = body.replace('HTH_BEA.', '')
    body = body.replace("JOIN ALL_OBJECTS o ON o.OWNER='HTH_BEA' AND ", "JOIN USER_OBJECTS o ON ")
    body = body.replace("FROM ALL_OBJECTS\n WHERE OWNER = 'HTH_BEA' AND ", "FROM USER_OBJECTS\n WHERE ")
    if 'ALL_OBJECTS' in body or 'HTH_BEA' in body or 'BEA_HTHUAT' in body:
        raise ValueError('Unexpected fixed HTH owner in shared SQL')
    return body


def hth_steps():
    create, catalog = hth_modules.steps(HTH_GUARD.format(counter='v_count'))
    title = 'HTH | connect as the HTH table owner | '
    return {
        '01_create_tables.sql': standalone('HTH_DDL', title + '01 tables and indexes',
            owner_sql(create)),
        '02_api_catalog.sql': standalone('HTH', title + '02 API and URI catalogue',
            owner_sql(catalog)),
        'check/01_installation.sql': build.fill('dba_hth_check.inc',
            NAMES=build.quoted_list(build.runtime_tables())),
    }


def profile_ready(enable_portals=False):
    """Set readiness after the BCO connection can resolve the application's profile table."""
    if not enable_portals:
        return build.fill('dba_profile_ready.inc',
            ACTION='Set profile readiness while keeping the current CM and BM switches.',
            PORTAL_KEYS='', RELEASE_GUARD='')

    portal_keys = """
        UNION ALL SELECT 'ENABLE_HTH_CM_ONBOARDING' FROM DUAL
        UNION ALL SELECT 'ENABLE_HTH_BM_ONBOARDING' FROM DUAL"""
    release_guard = """
       AND EXISTS (
        SELECT 1
          FROM DIGX_CZ_FW_CONFIG_ALL_O c
         WHERE c.PREFERENCE_NAME='DayOneConfig' AND c.DETERMINANT_VALUE='OBDX_BU'
           AND c.PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
        HAVING COUNT(*)=2 AND COUNT(DISTINCT c.PROP_ID)=2
           AND COUNT(CASE WHEN c.PROP_VALUE IN ('Y','N') THEN 1 END)=2
       )
       AND EXISTS (SELECT 1 FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE' AND ITEM='HTH261221:APPLIED')
       AND EXISTS (SELECT 1 FROM HTH261221_FB_LOG WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3')"""
    return build.fill('dba_profile_ready.inc',
        ACTION='Set profile readiness and enable both onboarding portals after the BCO release is complete.',
        PORTAL_KEYS=portal_keys, RELEASE_GUARD=release_guard)


def bco_steps(env, owner):
    title = 'BCO | connect as the BCO owner | '
    files = {
        '01_create_recovery_tables.sql': standalone('BCO_DDL',
            title + '01 create the recovery journal and three backup tables',
            modules.create_tables())
    }
    for name, sql in modules.modules():
        files[name+'.sql'] = standalone('BCO_'+name[:2], title+name.replace('_', ' '),
                                        sql, BCO if name.startswith('02_') else ())
    files['ui_toggles/enable.sql'] = profile_ready(enable_portals=True)
    files['ui_toggles/disable.sql'] = build.fill('dba_toggle.inc', ACTION='Disable', VALUE='N', OLD='Y')
    files['profile_ready/set_hth_profile_ready_y.sql'] = profile_ready()
    files['check/01_configuration.sql'] = build.source('dba_bco_check.inc')
    files['check/02_bm_user_policies.sql'] = build.source('dba_bm_lookup.inc')
    names = build.quoted_list(build.runtime_tables())
    files['check/03_synonyms.sql'] = build.fill('dba_bco_synonyms.inc', NAMES=names)
    runtime = build.fill('dba_own_synonyms.inc', NAMES=names, OWNER=owner,
        JOURNAL=build.source('dba_syn_journal.inc').rstrip(),
        OTHER_OWNER='BEA_HTHUAT' if env == 'PROD' else 'HTH_BEA')
    files[f'synonyms/{env.lower()}/01_create_private_synonyms.sql'] = standalone(
        'SYN_SELF_' + env, f'{env} | OPTIONAL | BCO login only | private synonyms for {owner} after table access',
        runtime)
    files[f'check/{env.lower()}/01_synonym_access.sql'] = build.fill('dba_own_synonym_check.inc',
        NAMES=names).replace('HTH_BEA', owner)
    files[f'check/{env.lower()}/02_runtime.sql'] = build.fill('dba_runtime_check.inc', NAMES=names,
        PROBES='\n  UNION ALL '.join('SELECT 1 FROM '+t+' WHERE 1=0'
                                  for t in build.runtime_tables())).replace('HTH_BEA', owner)
    bm = build.fill('dba_bm_access.inc', DEFS=modules.DEFS,
                    SCOPE='', PERMISSIONS=build.source('bm_permissions.inc').rstrip())
    files['policy_grants/01_bm_policy_grants.sql'] = standalone(
        'BM_ACCESS', title + 'optional approved BM policies only. Changes apply to all policy members',
        bm, BM)
    return files


def scripts(env):
    owner = ENV[env][0]
    folders = [('HTH', hth_steps()), ('BCO', bco_steps(env, owner))]
    result = {}
    for root, entries in folders:
        for path, sql in entries.items():
            if path.startswith('check/'):
                # Read-only SQL and local WITH functions. No dependency on a previous session.
                if re.search(r'(?i)\b(?:insert|update|delete|merge|alter|drop|create|commit|grant|truncate|revoke)\b',
                             re.sub(r"(?m)^--.*$|'(?:SELECT|INSERT|UPDATE|DELETE|CREATE SYNONYM)'", '', sql)):
                    raise ValueError('Unexpected write in optional check ' + path)
                sql = """SET DEFINE OFF
SET SQLBLANKLINES ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
""" + sql
            result[root+'/'+path] = sql
    return result


def uatc_adapter():
    """Render the MCDP regression copy only. Production and private packages stay unchanged."""
    sql = scripts('UATC')['BCO/02_adapter_config.sql']
    sql = once(sql, BCO_TEMPLATE_HEADER,
               '-- 261221 | BCO 02 | UATC BCO REGRESSION ONLY | No parameter entry.\n'
               '-- This file does not detect the environment. The default DSP endpoint is offline.\n'
               '-- For production, replace all four settings in a private copy before handoff.\n')
    start = sql.index('  -- Release preparation only.')
    end = sql.index('  -- End of release values.')
    if sql[start:end].count(":= q'[]';") != len(BCO):
        raise ValueError('Unexpected adapter inputs')
    sql = sql[:start] + build.source('dba_uatc_values.inc') + sql[end:]
    sql = once(sql, '  -- End of release values. No operator input.',
               """  -- End of release values. No operator input.
  test_prefix CONSTANT VARCHAR2(20) := 'UATC_BCO_ONLY_';
  offline_uatc CONSTANT BOOLEAN := c_DSP_MGMT_URL='https://'||'dsp-uatc-bco-smoke.invalid/dsp';
  password_enabled VARCHAR2(4000) := 'true';""")
    # Only this exact non-key marker is accepted for the offline endpoint.
    # Preserved real keys and all production keys still require 32 decoded bytes.
    key_check, = (s for s in build.b('00') if 'BASE64_DECODE' in s)
    key_guard = indent(build.require_guard(key_check, 'Code key format')
                       .replace(':HTH_CODE_KEY', 'c_HTH_CODE_KEY'), '    ')
    sql = once(sql, key_guard,
               "    IF NOT (offline_uatc AND c_HTH_CODE_KEY=test_prefix||'CODE_DISABLED') THEN\n"
               + indent(key_guard, '  ') + '\n    END IF;')
    enabled = "'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','ENABLED',"
    for prefix in ('    item(', '   SELECT '):
        sql = once(sql, prefix + enabled + "'true'", prefix + enabled + "password_enabled")
    flag = "PROP_ID='ENABLED' AND NVL(LOWER(TRIM(PROP_VALUE)),'?')<>"
    sql = once(sql, flag + "'true'", flag + 'password_enabled')
    sql = once(sql, '  PROCEDURE validate_inputs IS',
               build.source('dba_uatc_resolve.inc') + '\n  PROCEDURE validate_inputs IS')
    # Lock before checking the journal and reading any saved credentials, including on retries.
    lock = '    LOCK TABLE DIGX_FW_CONFIG_ADAPTER_PROP_B IN EXCLUSIVE MODE NOWAIT;'
    sql = once(sql, "  IF scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG "
               "WHERE REC_TYPE='CARRY'!')>0 THEN\n" + lock + '\n  END IF;', lock[2:])
    sql = once(sql, '  IF v_carry=0 THEN\n' + lock + '\n  END IF;\n', '')
    sql = once(sql, '  validate_inputs;', '  resolve_inputs;\n  validate_inputs;')
    return once(sql, "'. No adapter writes. For UATC use UATC/BCO/02_adapter_config.sql from '||\n"
                "      'HTH-261221-UATC-BCO-SMOKE-ONLY.7z. For production use the approved prepared file.'",
                "'. Use the complete UATC defaults or all four approved private settings.'")


def recovery_scripts():
    """Recovery is always below a module's fallback directory, never in the normal batch."""
    root = 'HTH/fallback'

    def fixed_action(action, mode):
        body = owner_sql(hth_modules.recovery(mode, HTH_GUARD.format(counter='v_count'))).rstrip() + '\n/'
        if ':HTH' in body or not body.endswith('END;\n/'):
            raise ValueError('Unexpected fallback block')
        return build.block(f"""-- 261221 | HTH owner | Approved full recovery only | {action}
-- Stop on the first failure. Keep application and batch writes suspended.
SET ECHO OFF
SET VERIFY OFF
SET DEFINE OFF
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
{body}""")

    return {
        root+'/01_check_recovery.sql': fixed_action('Check HTH data', 'CHECK'),
        'BCO/profile_ready/fallback/set_hth_profile_ready_n.sql': build.source('dba_profile_not_ready.inc'),
        'BCO/synonyms/fallback/01_restore_private_synonyms.sql': standalone('SYN_FALLBACK',
            'BCO | Optional recovery of recorded private synonyms only | Run before BCO rollback',
            build.fill('dba_syn_restore.inc', NAMES=build.quoted_list(build.runtime_tables()),
                       JOURNAL=build.source('dba_syn_journal.inc').rstrip())),
        'BCO/fallback/02_restore_bco.sql': standalone('BCO_FALLBACK',
            'BCO | Approved rollback only | Restore completed BCO steps before reopening traffic',
            modules.restore()),
        root+'/03_cleanup_hth.sql': fixed_action(
            'Remove HTH tables after the DBA has withdrawn external access and synonyms', 'CLEANUP'),
    }


def pack(env, recovery=False):
    files = {} if recovery else scripts(env)
    files.update(recovery_scripts())
    content = BytesIO()
    with ZipFile(content, 'w') as archive:
        for name, sql in files.items():
            info = ZipInfo(name)
            info.external_attr = 0o100600 << 16
            archive.writestr(info, sql.encode('utf-8'), compress_type=ZIP_DEFLATED)
    with ZipFile(content) as archive:
        if archive.testzip() is not None or archive.namelist() != list(files):
            raise ValueError('Archive integrity failure')
    return content.getvalue()


def templates():
    """Share the HTH and BCO batches. Only BCO synonym setup and access checks vary."""
    files = {}
    for env in ('PROD', 'UATC'):
        with ZipFile(BytesIO(pack(env))) as archive:
            for name in archive.namelist():
                path = Path(name)
                data = archive.read(name).decode('utf-8')
                if path in files and files[path] != data:
                    raise ValueError('Environment-specific SQL in shared path: ' + str(path))
                files[path] = data
    yield from files.items()


def verify_templates():
    """Reject stale, filled or extra SQL before building a release from this checkout."""
    archive = dict(templates())
    expected = archive.copy()
    actual = {p.relative_to(TEMPLATES) for p in TEMPLATES.rglob('*') if p.is_file() and p.name != '.DS_Store'}
    directories = {p.relative_to(TEMPLATES) for p in TEMPLATES.rglob('*') if p.is_dir()}
    # The synced checkout can carry the same verified SQL under the DBA's shorter names.
    synced_names = {
        'BCO/fallback/02_restore_bco.sql': 'BCO/fallback/restore_bco.sql',
        'HTH/check/01_installation.sql': 'HTH/check/installation.sql',
        'HTH/fallback/01_check_recovery.sql': 'HTH/fallback/check_recovery.sql',
        'HTH/fallback/03_cleanup_hth.sql': 'HTH/fallback/cleanup_hth.sql',
    }
    for generated, synced in synced_names.items():
        original, alternate = Path(generated), Path(synced)
        if original not in actual and alternate in actual:
            expected[alternate] = expected.pop(original)
    expected_dirs = {d for name in expected for d in name.parents if d != Path('.')}
    if set(expected) != actual or directories != expected_dirs:
        raise ValueError('Unexpected module template inventory')
    for name, sql in expected.items():
        content = (TEMPLATES / name).read_text(encoding='utf-8')
        if content == sql:
            continue
        # Accept only the exact generated offline smoke copy, never private inputs.
        if name == Path('BCO/02_adapter_config.sql') and content == uatc_adapter():
            continue
        raise ValueError('Template differs from the blank release source: ' + str(name))
    return {name.as_posix() for name in archive}


if __name__ == '__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('destination', type=Path)
    mode = cli.add_mutually_exclusive_group()
    mode.add_argument('--uatc-adapter', action='store_true',
                      help='Write only the MCDP regression 02 to a new file outside the SQL tree')
    mode.add_argument('--recovery', action='store_true', help='Only build the separate full recovery files')
    mode.add_argument('--unpacked', action='store_true', help='Write blank module templates to a new directory')
    args = cli.parse_args()
    dest = args.destination.resolve()
    if args.unpacked:
        if TEMPLATES in dest.parents or dest == build.SRC.parent or build.SRC.parent in dest.parents:
            cli.error('Use a new destination outside the source and release folders')
        dest.mkdir(parents=True, exist_ok=True)
        if any(dest.iterdir()):
            cli.error('Use an empty directory for the release templates')
        for name, sql in templates():
            path = dest / name
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open('x', encoding='utf-8', newline='\n') as out:
                out.write(sql)
        raise SystemExit(0)
    if dest == build.OUT or build.OUT in dest.parents or dest == build.SRC.parent or build.SRC.parent in dest.parents:
        cli.error('Use a separate directory outside the SQL tree')
    if args.uatc_adapter:
        verify_templates()
        adapter = uatc_adapter()
        dest.mkdir(parents=True, exist_ok=True)
        with (dest / '02_adapter_config.sql').open('x', encoding='utf-8', newline='\n') as out:
            out.write(adapter)
        raise SystemExit(0)
    if not args.recovery:
        verify_templates()
    dest.mkdir(parents=True, exist_ok=True)
    for env, (_, label) in ENV.items():
        purpose = 'FULL-FALLBACK' if args.recovery else 'MODULES-TEMPLATE'
        path = dest / f'HTH-261221-{label}-DBA-EXTERNAL-{purpose}.zip'
        # Never overwrite an archive that may already contain release values.
        with path.open('xb') as out:
            out.write(pack(env, args.recovery))
        print(path.name)
