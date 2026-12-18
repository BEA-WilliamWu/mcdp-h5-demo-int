"""Offline regression checks for the two SQL-only release archives."""
from io import BytesIO
from pathlib import Path
import re
import unittest
from xml.etree import ElementTree
from zipfile import ZipFile

from dba_pack import pack, scripts, uatc_adapter, verify_templates


class DbaPackTest(unittest.TestCase):
    names = [
        '01_create_recovery_tables', '02_adapter_config', '03_menu_and_policy',
        '04_authentication', '05_day_one_config', '06_error_messages', '07_notification',
    ]

    def files(self, env, hth):
        folder = env.lower()
        h = 'HTH/'
        syn = f'BCO/synonyms/{folder}/01_create_private_synonyms.sql'
        syn_undo = 'BCO/synonyms/fallback/01_restore_private_synonyms.sql'
        bco = ['BCO/'+name+'.sql' for name in self.names]
        bm = 'BCO/policy_grants/01_bm_policy_grants.sql'
        with ZipFile(BytesIO(pack(env))) as archive:
            self.assertEqual(archive.namelist(), [
                h+'01_create_tables.sql', h+'02_api_catalog.sql', h+'check/01_installation.sql',
                *bco, 'BCO/ui_toggles/enable.sql', 'BCO/ui_toggles/disable.sql',
                'BCO/profile_ready/set_hth_profile_ready_y.sql',
                'BCO/check/01_configuration.sql', 'BCO/check/02_bm_user_policies.sql',
                'BCO/check/03_synonyms.sql', syn, f'BCO/check/{folder}/01_synonym_access.sql',
                f'BCO/check/{folder}/02_runtime.sql', bm, h+'fallback/01_check_recovery.sql',
                'BCO/profile_ready/fallback/set_hth_profile_ready_n.sql', syn_undo,
                'BCO/fallback/02_restore_bco.sql', h+'fallback/03_cleanup_hth.sql'])
            files = {n: archive.read(n).decode() for n in archive.namelist()}
        for path, text in files.items():
            self.assertIn('WHENEVER SQLERROR EXIT FAILURE ROLLBACK', text)
            self.assertIn('WHENEVER OSERROR EXIT FAILURE ROLLBACK', text)
            self.assertIn('SET DEFINE OFF', text)
            if '/check/' in path:
                sql = re.sub(r"(?m)^--.*$|^(?:SET |WHENEVER ).*$|'(?:INSERT|UPDATE|DELETE|CREATE SYNONYM)'", '', text)
                self.assertRegex(sql.lstrip(), r'^(SELECT|WITH)\s')
                self.assertNotRegex(sql, r'(?i)\b(?:UPDATE|MERGE|INSERT|DELETE|CREATE|ALTER|GRANT|REVOKE|DROP|COMMIT|TRUNCATE)\b')
                for line in re.findall(r'(?im)^\s*EXECUTE IMMEDIATE (.+)', sql):
                    self.assertRegex(line, r"^(?:q'!|')SELECT ")
            if not any(folder in path for folder in ('/check/', '/ui_toggles/', '/profile_ready/')):
                self.assertNotRegex(text, r'(?im)^\s*(?:@|ACCEPT |VAR(?:IABLE)? |PROMPT )')
                self.assertNotRegex(text, r':(?:HTH|BCO|BM|DSP)\w+')
                self.assertEqual(text.count('\n/\n'), 1)
                if '/fallback/' not in path:
                    self.assertEqual(text.count("DBMS_OUTPUT.PUT_LINE('HTH261221|"), 2)
                    self.assertNotIn('FALLBACK|', text)
        first, catalog = files[h+'01_create_tables.sql'], files[h+'02_api_catalog.sql']
        synonyms, bm = files[syn], files[bm]
        group = [files[path] for path in bco]
        for name, body in files.items():
            if not name.startswith(h):
                continue
            self.assertNotRegex(body, r"(?i)HTH_BEA|BEA_HTHUAT|UATC|HTH_PROD|\bPROD\b|\bALL_OBJECTS\b")
            if '/check/' not in name:
                self.assertIn("SYS_CONTEXT('USERENV','CURRENT_SCHEMA')<>SYS_CONTEXT('USERENV','SESSION_USER')", body)
                self.assertIn("BCO tables found", body)
                self.assertIn("HTH261221|HTH", body)
        self.assertEqual(self.values(first + catalog + synonyms), [])
        self.assertIn("c_owner CONSTANT VARCHAR2(30) := '" + hth + "';", synonyms)
        self.assertIn("SYS_CONTEXT('USERENV','CURRENT_SCHEMA')<>USER", synonyms)
        self.assertIn("FROM SESSION_PRIVS WHERE PRIVILEGE='CREATE SYNONYM'", synonyms)
        self.assertIn("EXECUTE IMMEDIATE 'CREATE SYNONYM '||current_name||' FOR '||c_owner", synonyms)
        self.assertIn("HTH261221_SYN|CREATED|", synonyms)
        self.assertIn("OWNER='PUBLIC'", synonyms)
        self.assertIn('s.DB_LINK IS NULL', synonyms)
        self.assertNotRegex(synonyms, r'(?i)DBA_\w+|ANY SYNONYM|OR REPLACE|HTH261221_OBJ_LOG')
        self.assertEqual(first.count('CREATE TABLE HTH'), 14)
        self.assertIn("HTH261221|HTH_DDL|APPLIED", first)
        self.assertIn("HTH261221|HTH|APPLIED", catalog)
        self.assertLess(catalog.index("FROM USER_TABLES WHERE TABLE_NAME='HTH261221_OBJ_LOG'"),
                        catalog.index('LOCK TABLE HTH261221_OBJ_LOG'))
        for sql in (first, catalog):
            self.assertIn('TABLES_READY', sql)
        self.assertNotIn('MERGE INTO', first)
        self.assertEqual(catalog.count('MERGE INTO HTH_API_MASTER'), 7)
        self.assertEqual(catalog.count('INSERT INTO HTH_API_URI'), 4)
        self.assertEqual(self.values(bm), ['BM_MAKER_POLICY','BM_APPROVER_POLICY'])
        self.assertEqual(bm.count(', c_BM_MAKER_POLICY);'), 5)
        self.assertEqual(bm.count(', c_BM_APPROVER_POLICY);'), 7)
        self.assertIn("VALUES('BM_ACCESS','DIGX_AZ_POLICY_ENT_MAP',v_inserted,v_pair)", bm)
        self.assertIn("v_saved_pair=v_pair", bm)
        self.assertIn('DIGX_UM_USER_PRINCIPAL', files['BCO/check/02_bm_user_policies.sql'])
        for path, sql in files.items():
            self.assertNotRegex(sql, r'(?i)HTH_RUNTIME_OWNER|BCO_HIGH_RISK_TASK_IDS|\bORA_ROWSCN\b')
            # The historical recognizer may read a saved value. No business step may write it.
            without_recognizer = re.sub(r'(?s)    FUNCTION allowed_list\b.*?    PROCEDURE previous_bm IS',
                                        '', sql)
            self.assertNotIn('SUSPICIOUS_HIGH_RISK_TASK_ID', without_recognizer.upper())
            self.assertNotRegex(sql, r'(?i)\b(?:GRANT (?:SELECT|INSERT|UPDATE|DELETE)|REVOKE |CREATE PUBLIC SYNONYM|DROP PUBLIC SYNONYM)\b')
            if path != syn_undo:
                self.assertNotIn('DROP SYNONYM', sql.upper())
            if path != syn:
                self.assertNotRegex(sql, r"(?i)EXECUTE IMMEDIATE\s+'CREATE SYNONYM")
            if '/policy_grants/' not in path:
                self.assertNotRegex(sql, r'BM_(?:MAKER|APPROVER)_POLICY|grant_missing\(')
        return group

    def test_unpacked_modules_match_the_archives(self):
        paths = {Path(name) for name in verify_templates()}
        self.assertEqual(len(paths), 28)
        self.assertEqual({p.parts[0] for p in paths}, {'BCO', 'HTH'})
        hth = {p.as_posix() for p in paths if p.parts[0] == 'HTH'}
        self.assertEqual(len(hth), 5)
        with ZipFile(BytesIO(pack('PROD'))) as prod, ZipFile(BytesIO(pack('UATC'))) as uatc:
            for p in hth:
                self.assertEqual(prod.read(p), uatc.read(p))
        for root, count in [('BCO', 7), ('HTH', 2)]:
            numbers = sorted(p.name[:3] for p in paths if p.parent == Path(root))
            self.assertEqual(numbers, [f'{i:02}_' for i in range(1, count + 1)])
        for env in ('PROD', 'UATC'):
            with ZipFile(BytesIO(pack(env))) as archive, ZipFile(BytesIO(pack(env, recovery=True))) as fallback:
                self.assertEqual([p for p in archive.namelist() if '/fallback/' in p], fallback.namelist())
                for p in fallback.namelist():
                    self.assertEqual(archive.read(p), fallback.read(p))

    def test_session_bind_workflow_matches_external_access_scope(self):
        import build
        sql = build.hth_body()+build.bco_body()
        self.assertNotRegex(sql, r':BM_|:HTH_RUNTIME_OWNER|HIGH_RISK_TASK_ID|GRANT SELECT|CREATE SYNONYM')

    def test_adapter_template_points_to_the_prepared_file_before_writing(self):
        for env in ('PROD','UATC'):
            sql = scripts(env)['BCO/02_adapter_config.sql']
            self.assertIn('TEMPLATE',sql.splitlines()[0])
            self.assertIn('UATC/BCO/02_adapter_config.sql',sql)
            self.assertIn('HTH-261221-UATC-BCO-SMOKE-ONLY.7z',sql)
            self.assertLess(sql.index('  validate_inputs;'),sql.index('-- Begin business SQL'))
            keys = ['HTH_CODE_KEY','DSP_MGMT_URL','DSP_MGMT_CLIENT_ID','DSP_MGMT_CLIENT_SECRET']
            self.assertEqual(self.values(sql),keys)
            for key in keys:
                self.assertIn(f"CASE WHEN TRIM(c_{key}) IS NULL THEN ' {key}' END",sql)
                self.assertNotRegex(sql,r'(?i)DBMS_OUTPUT.*c_'+key)

    @staticmethod
    def values(sql):
        return re.findall(r"(?m)^  c_(\w+) +CONSTANT VARCHAR2\(4000\) := q'\[\]';$", sql)

    def test_direct_uatc_uses_only_inert_test_settings(self):
        direct = uatc_adapter()
        self.assertIn('UATC BCO REGRESSION ONLY', direct.splitlines()[0])
        self.assertEqual(re.findall(r"(?m)^  c_(\w+) +(?:CONSTANT )?VARCHAR2\(4000\) := q'\[(.*?)\]';$", direct), [
            ('HTH_CODE_KEY', 'UATC_BCO_ONLY_CODE_DISABLED'),
            ('DSP_MGMT_URL', 'https://dsp-uatc-bco-smoke.invalid/dsp'),
            ('DSP_MGMT_CLIENT_ID', 'UATC_BCO_ONLY_CLIENT'),
            ('DSP_MGMT_CLIENT_SECRET', 'UATC_BCO_ONLY_NO_DSP_ACCESS')])
        self.assertNotRegex(direct, r'(?im)^\s*(?:@|ACCEPT |VAR(?:IABLE)? |PROMPT |GRANT )|\.7z|@@')
        self.assertNotRegex(direct, r'(?i)DBMS_OUTPUT.*(?:p_value|random_value|c_HTH|c_DSP)')
        self.assertNotRegex(direct, r'(?i)DBMS_CRYPTO|RANDOMBYTES|DBMS_RANDOM|SYS_GUID')
        self.assertIn("IF NOT (offline_uatc AND c_HTH_CODE_KEY=test_prefix||'CODE_DISABLED') THEN", direct)
        for token in ('UATC_BCO_ONLY_CODE_DISABLED', 'UATC_BCO_ONLY_CLIENT',
                      'UATC_BCO_ONLY_NO_DSP_ACCESS', 'https://dsp-uatc-bco-smoke.invalid/dsp'):
            self.assertEqual(direct.count(token), 1)
        self.assertIn('Code key format', direct)
        self.assertIn('Incomplete UATC defaults', direct)
        self.assertIn("SELECT NVL(MAX(PROP_VALUE),'false') INTO password_enabled", direct)
        self.assertIn('v_last<2 OR v_pending<>0 OR tracked<>1', direct)
        self.assertEqual(len(re.findall(r"'[0-9A-F]{64}', c_", direct)), 3)
        self.assertIn('existing_value=p_value OR digest=p_prior_sha256', direct)
        checks = ['LOCK TABLE DIGX_FW_CONFIG_ADAPTER_PROP_B', '  inspect_journal(TRUE);',
                  '  resolve_inputs;', '  validate_inputs;', '-- Begin business SQL']
        positions = [direct.index(marker) for marker in checks]
        self.assertEqual(positions, sorted(positions))
        for env in ('UATC', 'PROD'):
            template = scripts(env)['BCO/02_adapter_config.sql']
            self.assertNotIn('UATC_BCO_ONLY', template)
            self.assertNotIn('offline_uatc', template)
            direct_dml = direct.split('-- Begin business SQL')[1]
            self.assertEqual(direct_dml.count("'ENABLED',password_enabled,"), 1)
            self.assertEqual(template.split('-- Begin business SQL')[1],
                             direct_dml.replace("'ENABLED',password_enabled,", "'ENABLED','true',"))

    def test_same_backend_uses_the_thirteen_externally_managed_tables(self):
        consulting = Path(__file__).resolve().parents[4]
        config = consulting / 'config'
        orm = config / 'orm/eclipselink'
        cfg = ElementTree.parse(orm / 'cfg/cz-hosttohost.cfg.xml')
        files = [config / item.attrib['resource'] for item in cfg.getroot()]
        files.append(orm / 'mappings/cz/sms/user/UserExtensionData/UserExtensionData-Query.orm.xml')
        names = set()
        for file in files:
            self.assertNotRegex(file.read_text(), r'(?i)\b(HTH_BEA\w*|BEA_HTH\w*)\b')
            for table in ElementTree.parse(file).findall('.//{*}entity/{*}table'):
                if table.attrib['name'].startswith('HTH_'):
                    self.assertNotIn('schema', table.attrib)
                    names.add(table.attrib['name'])
        self.assertEqual(len(names), 13)
        for src in (consulting / 'middleware/projects').rglob('*.java'):
            if re.search(rb'\b(HTH_BEA\w*|BEA_HTH\w*)\s*\.', src.read_bytes(), re.I):
                self.fail('Environment-specific HTH table qualification in ' + str(src))
        for env in ('PROD', 'UATC'):
            files = scripts(env)
            probe, = [s for p, s in files.items() if p.endswith('/02_runtime.sql')]
            for ending in ('/01_synonym_access.sql', '/01_create_private_synonyms.sql', '/03_synonyms.sql'):
                sql, = [s for p, s in files.items() if p.endswith(ending)]
                self.assertEqual(set(re.findall(r"'(HTH_\w+)'", sql)) - {'HTH_BEA'}, names)
            self.assertEqual(set(re.findall(r"'(HTH_\w+)'", probe)) - {'HTH_BEA'}, names)
            self.assertEqual(set(re.findall(r'FROM (HTH_\w+) WHERE 1=0', probe)), names)

    def test_same_clean_install_for_both_environments(self):
        uatc = self.files('UATC', 'BEA_HTHUAT')
        prod = self.files('PROD', 'HTH_BEA')
        self.assertEqual(uatc, prod)
        ddl, adapter, policy, auth, config, errors, notifications = prod
        self.assertEqual(self.values(ddl), [])
        self.assertNotIn('BCO_OWNER', ddl.upper())
        self.assertNotIn('Wrong BCO owner', ddl)
        self.assertIn("USER=SYS_CONTEXT('USERENV','CURRENT_SCHEMA')", ddl)
        self.assertIn('COUNT(*)=23', ddl)
        self.assertIn('FROM USER_TABLES', ddl)
        self.assertLess(ddl.index('Wrong BCO login or shared tables'), ddl.index('CREATE TABLE HTH261221_FB_'))
        self.assertIn('resume_previous(TRUE)', ddl)
        self.assertIn('Missing or ambiguous original snapshot', ddl)
        self.assertEqual(ddl.count('CREATE TABLE HTH261221_FB_'), 4)
        self.assertEqual(self.values(adapter), ['HTH_CODE_KEY','DSP_MGMT_URL',
            'DSP_MGMT_CLIENT_ID','DSP_MGMT_CLIENT_SECRET'])
        self.assertEqual(self.values(''.join(prod[2:])), [])
        self.assertNotRegex(''.join(prod), r'20261215|OBDX_BEAUAT2|HTH261221:REPAIR')
        self.assertIn('INSERT INTO DIGX_AZ_POLICY_ENT_MAP', policy)
        self.assertIn('INSERT INTO DIGX_AU_MAPPING', auth)
        self.assertIn("f.PROP_ID,'DayOneConfig','N','OBDX_BU'", config)
        self.assertIn('INTO DIGX_FW_ERROR_MESSAGES', errors)
        self.assertIn('DIGX_EP_EVT_REC_B', notifications)
        self.assertIn("SET ITEM='HTH261221:APPLIED'", notifications)
        for index, sql in enumerate(prod[1:], 2):
            self.assertIn('inspect_journal(TRUE);', sql)
            self.assertIn(f"SELECT 'STEP','{self.names[index-1]}'", sql)
            self.assertIn(f'require_ok(v_last>={index-1},', sql)
            self.assertIn('ALREADY_APPLIED', sql)
            self.assertNotIn('CREATE TABLE ', sql)
            self.assertEqual(sql.count('\n  COMMIT;'), 1)
            self.assertNotIn('UPDATE DIGX_CZ_FW_CONFIG_ALL_O SET PROP_VALUE=\'Y\'', sql)
            if index < 7:
                self.assertIn("SET ITEM='HTH261221:PARTIAL'", sql)
                self.assertNotIn("SET ITEM='HTH261221:APPLIED'", sql)

    def test_sqlplus_ddl_checkpoints_cover_every_create_in_order(self):
        with ZipFile(BytesIO(pack('PROD'))) as archive:
            for path, total, marker in [
                ('HTH/01_create_tables.sql', 24, "VALUES ('STEP','TABLES_READY')"),
                ('BCO/01_create_recovery_tables.sql', 4, "VALUES ('INSTALLER','261221-V3',1)"),
            ]:
                sql = archive.read(path).decode()
                checks = re.findall(r"check_object\((\d+),'(\w+)','(\w+)'\);", sql)
                creates = re.findall(
                    r"IF v_done<(\d+) THEN\s+EXECUTE IMMEDIATE q'!CREATE (?:UNIQUE )?(TABLE|INDEX) (\w+)", sql)
                self.assertEqual(len(checks), total)
                self.assertEqual([(i, 'INDEX' if kind == 'DDL_INDEX' else 'TABLE', name)
                                  for i, kind, name in checks], creates)
                self.assertEqual([int(i) for i, _, _ in checks], list(range(1, total + 1)))
                self.assertEqual(re.findall(r'save_progress\((\d+)\);', sql), [i for i, _, _ in checks])
                self.assertIn("AND ITEM=:stamp AND OBJ_ID=:previous", sql)
                self.assertIn("o.OBJECT_ID=j.OBJ_ID", sql)
                self.assertIn("Unexpected data in ", sql)
                self.assertIn("Unrecorded object ", sql)
                self.assertIn("HTH261221:DDL", sql)
                self.assertNotIn('WHEN OTHERS THEN NULL', sql)
                self.assertLess(sql.index('verify_progress;'), sql.index('IF v_done<1 THEN'))
                self.assertLess(sql.index(f'save_progress({total});'), sql.rindex('verify_progress;'))
                final = sql[sql.rindex('verify_progress;'):]
                self.assertLess(final.index("DELETE FROM HTH261221_"), final.index(marker))
                self.assertLess(final.index(marker), final.index('COMMIT;'))
                self.assertEqual(final.count('COMMIT;'), 1)

    def test_content_protection_on_install_retry_and_recovery(self):
        with ZipFile(BytesIO(pack('UATC'))) as archive:
            texts = {p:archive.read(p).decode() for p in archive.namelist()}
        bco = [texts['BCO/'+n+'.sql'] for n in self.names]
        undo = texts['BCO/fallback/02_restore_bco.sql']
        bm = texts['BCO/policy_grants/01_bm_policy_grants.sql']
        for sql in bco+[undo,bm]:
            self.assertIn("table_content(t,FALSE)", sql)
            self.assertIn("REC_TYPE='CONTENT'", sql)
            self.assertIn("DBMS_LOB.READ(payload,amount,pos,part)", sql)
            self.assertIn("JSON_OBJECT(j.* RETURNING CLOB)", sql)
            self.assertIn("JSON_OBJECT(s.* RETURNING CLOB)", sql)
            self.assertIn("inspect_journal(TRUE);", sql)
        for sql in bco[1:]:
            self.assertLess(sql.index('table_content(v_tables(i),TRUE);'),sql.index("SELECT 'STEP',"))
        for sql in (bco[0],undo):
            self.assertIn('inspect_journal(TRUE,TRUE);',sql)
            self.assertLess(sql.index('require_ok(pending(idx)'),sql.index('table_content(v_tables(i),TRUE);'))
            conversion = sql.split('PROCEDURE upgrade_content IS')[1].split('PROCEDURE resume_previous')[0]
            self.assertNotRegex(conversion, r'(?i)(?:DELETE FROM|UPDATE|INSERT INTO|MERGE INTO) DIGX_')
        self.assertIn("table_content('DIGX_AZ_POLICY_ENT_MAP',TRUE);",bm)
        self.assertLess(undo.index('require_ok(v_pending=0'),undo.index("'DELETE FROM '||children_first"))
        self.assertIn('check_adapters(TRUE);',bco[1])
        for path,sql in texts.items():
            if path.startswith('HTH/') and '/check/' not in path:
                self.assertIn("check_seed_content('HTH_API_MASTER');",sql)
                self.assertIn("check_seed_content('HTH_API_URI');",sql)
                self.assertIn("a.OBJECT_VERSION_NUMBER=1",sql)
                if '/fallback/' in path:
                    self.assertIn('check_seed_content(t);',sql)

    def test_original_business_sql_occurs_once_in_the_correct_module(self):
        import build
        import bco_modules
        from collections import Counter
        expected = Counter(s for i in range(5, 10) for s in build.b(f'{i:02}'))
        self.assertEqual(Counter(s for group in bco_modules.GROUPS.values() for s in group), expected)
        self.assertEqual(sorted(bco_modules.TABLES), sorted(build.tables))
        self.assertEqual(len(set(bco_modules.TABLES)), 23)
        for name, sql in bco_modules.modules():
            body = sql.split('-- Begin business SQL')[1].split('-- End business SQL')[0]
            # One append per list can cover several original source statements.
            ids = re.findall(r"v_stage := '\d+ statement ([\d,]+)'", body)
            self.assertEqual(sorted(int(i) for group in ids for i in group.split(',')),
                             list(range(1,len(bco_modules.GROUPS[name])+1)))

    def test_numbered_bco_preserves_existing_rows_except_for_list_suffixes(self):
        for env in ('PROD','UATC'):
            with ZipFile(BytesIO(pack(env))) as archive:
                sql = {p:archive.read(p).decode() for p in archive.namelist()}
            steps = [sql['BCO/'+name+'.sql'] for name in self.names]
            for i,step in enumerate(steps,1):
                self.assertNotRegex(step,r'(?i)\b(?:DELETE FROM|MERGE INTO|TRUNCATE TABLE|DROP TABLE)\s+DIGX_')
                if i!=5:
                    self.assertNotRegex(step,r'(?i)\bUPDATE\s+DIGX_')
            self.assertIn("WHERE S.ID = 'CM_N_CC'",steps[2])
            self.assertIn("Conflicting existing DIGX_CM_TASK row",steps[2])
            config = steps[4]
            updates = re.findall(r'\bUPDATE (DIGX_\w+) SET (.*?)\s+WHERE (.*?);',config,re.S)
            self.assertEqual(len(updates),3)
            for (table,assignment,condition),prop in zip(updates,(
                    'TAB_CHANGE_TASK_CODES','CRM_ALLOWED_TASK_CODES','SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST')):
                self.assertEqual(table, 'DIGX_CZ_FW_CONFIG_ALL_O' if prop.startswith('SMS_') else 'DIGX_FW_CONFIG_ALL_O')
                self.assertEqual(assignment,'PROP_VALUE=PROP_VALUE||suffix')
                self.assertIn("PROP_ID='"+prop+"'",condition)
                self.assertIn('DECODE(PROP_VALUE,old_value,1,0)=1',condition)
                self.assertIn('Append verification failed for '+prop,config)
            keys = [re.findall(r"'(\w+)'",v) for v in re.findall(
                r'entry_keys SYS\.ODCIVARCHAR2LIST := SYS\.ODCIVARCHAR2LIST\((.*?)\);',config,re.S)]
            crm = ['PP_N_HTH_CERT_UPL','UAT_N_HUA_NEW','UAT_N_HUA_EDT','UAT_N_HUA_DEL']
            self.assertEqual(keys, [['PP_N_HTH_ENB','PP_N_HTH_EDT','PP_N_HTH_DIS']+crm,crm,
                ['HTH_API_SERVICE_SUBMIT_SUCCESS','HTH_API_SERVICE_DISABLE_SUCCESS','HTH_API_SERVICE_EDIT_SUCCESS']])
            self.assertEqual(config.count('INSTR(sep||value_so_far||sep,sep||entry_keys(i)||sep)'),2)
            self.assertEqual(config.count('SUBSTR(value_so_far,-1)<>sep'),3)
            self.assertLess(config.index("table_content('DIGX_FW_CONFIG_ALL_O',FALSE);"),
                            config.index("table_content('DIGX_FW_CONFIG_ALL_O',TRUE);"))
            self.assertIn("DECODE(t.'||col||',b.'||col||',0,1)=1",sql['BCO/fallback/02_restore_bco.sql'])

    def test_resume_preserves_original_ownership_and_snapshots(self):
        with ZipFile(BytesIO(pack('UATC'))) as z:
            forward = [z.read('BCO/'+name+'.sql').decode() for name in self.names]
            recovery = z.read('BCO/fallback/02_restore_bco.sql').decode()
        for sql in forward + [recovery]:
            self.assertNotRegex(sql, r'\b(?:1018|1047|20261215)\b')
            self.assertIn("REC_TYPE IN ('STEP','BM_ACCESS','CARRY')", sql)
        self.assertIn("SELECT 'CARRY','BCO'", forward[0])
        self.assertIn("resume_previous(FALSE)", recovery)
        self.assertIn("IF v_last>=5 OR v_carry=1", recovery)
        self.assertIn("IF v_last>=3 OR v_carry=1", recovery)
        self.assertIn("verify_progress;", recovery)
        for sql in (forward[2], forward[4]):
            self.assertIn("b.RID=ROWIDTOCHAR(original_row.ROWID)", sql)
            self.assertIn("l.REC_TYPE='ADDED'", sql)
        for sql in forward:
            self.assertNotRegex(sql, r'(?i)\b(?:DELETE FROM|TRUNCATE TABLE|DROP TABLE)\s+DIGX_')
        for sql in forward[2:]:
            self.assertIn("WHEN NO_DATA_FOUND THEN", sql)
            self.assertIn("WHEN TOO_MANY_ROWS THEN", sql)
            self.assertNotRegex(sql, r'(?i)WHEN (?:DUP_VAL_ON_INDEX|OTHERS) THEN\s+NULL')

    def test_reconciliation_keys_cover_all_plain_inserts(self):
        import bco_modules
        import reconcile
        tables = set()
        for number, group in enumerate(bco_modules.GROUPS.values(), 2):
            if number < 3:
                continue
            handlers, body = bco_modules.dml(number, group)
            tables.update(re.findall(r'SELECT \* INTO r FROM (\w+) t', handlers))
            self.assertNotIn('INSERT ALL', body)
            self.assertEqual(len(re.findall(r'WHEN NO_DATA_FOUND THEN\s+INSERT INTO DIGX_',handlers)),
                             handlers.count('PROCEDURE put_'))
        self.assertEqual(tables, set(reconcile.KEYS))
        self.assertNotIn('ID', reconcile.KEYS['DIGX_AU_MAPPING'].split())
        self.assertEqual(reconcile.KEYS['DIGX_CM_RESOURCE_TASK_REL'], 'RESOURCE_NAME')

    def test_readiness_and_portal_switches_are_optional(self):
        for env in ('UATC', 'PROD'):
            with ZipFile(BytesIO(pack(env))) as archive:
                enable = archive.read('BCO/ui_toggles/enable.sql').decode()
                disable = archive.read('BCO/ui_toggles/disable.sql').decode()
                ready = archive.read('BCO/profile_ready/set_hth_profile_ready_y.sql').decode()
                rollback = archive.read('BCO/profile_ready/fallback/set_hth_profile_ready_n.sql').decode()
            for sql in (enable, disable, ready, rollback):
                self.assertEqual(sql.count('COMMIT;'), 1)
                self.assertNotRegex(sql, r'(?i)\\b(DECLARE|BEGIN|ACCEPT|PROMPT)\\b')
            for sql in (enable, ready):
                self.assertIn('MERGE INTO DIGX_CZ_FW_CONFIG_ALL_O', sql)
                self.assertIn('FROM HTH_USER_PROFILE', sql)
                self.assertIn("WHERE source.PROP_ID = 'HTH_PROFILE_READY'", sql)
                self.assertNotRegex(sql, r'HTH_BEA\\.|BEA_HTHUAT\\.')
            self.assertIn("ITEM='HTH261221:APPLIED'", enable)
            self.assertIn('HAVING COUNT(*)=2 AND COUNT(DISTINCT c.PROP_ID)=2', enable)
            self.assertIn("SET PROP_VALUE='N'", disable)
            self.assertNotIn('HTH_PROFILE_READY', disable)
            self.assertNotIn('ENABLE_HTH_', ready)
            self.assertNotIn('ENABLE_HTH_', rollback)
            self.assertIn("AND PROP_ID = 'HTH_PROFILE_READY'", rollback)

    def test_catalogue_is_insert_only_and_recovery_protects_unowned_rows(self):
        import build
        with ZipFile(BytesIO(pack('PROD'))) as z:
            ddl = z.read('HTH/01_create_tables.sql').decode()
            seed = z.read('HTH/02_api_catalog.sql').decode()
            check = z.read('HTH/fallback/01_check_recovery.sql').decode()
            cleanup = z.read('HTH/fallback/03_cleanup_hth.sql').decode()
        for sql in (ddl, seed, check, cleanup):
            self.assertIn('PROCEDURE inspect_seeds', sql)
            self.assertIn(build.catalogue_sql(build.h('04')).replace('HTH_BEA.', ''), sql)
            self.assertIn('BASE_SEED', sql)
        self.assertEqual(ddl.count("previous_object('"), 23)
        self.assertIn('resume_previous;', ddl)
        self.assertNotIn('WHEN MATCHED THEN UPDATE', seed)
        self.assertEqual(seed.count('WHEN NOT MATCHED THEN INSERT'), 7)
        self.assertEqual(seed.count('WHERE NOT EXISTS (SELECT 1 FROM HTH_API_URI WHERE ID='), 4)
        self.assertLess(seed.index("inspect_seeds('HTH261221:APPLIED'"), seed.index('  COMMIT;'))
        self.assertNotRegex(check, r'(?i)\b(?:UPDATE|DELETE|INSERT|DROP TABLE|COMMIT)\b')
        self.assertIn('USER_TAB_PRIVS_MADE', cleanup)
        self.assertLess(cleanup.index("remove_additions('HTH_API_URI')"), cleanup.index("remove_additions('HTH_API_MASTER')"))
        self.assertLess(cleanup.index('BASELINE_RETAINED'), cleanup.index('DROP TABLE '))
        self.assertLess(cleanup.index('Release objects remain'), cleanup.index('DROP TABLE HTH261221_OBJ_LOG'))

    def test_private_synonym_recovery_only_uses_verified_local_records(self):
        for env in ('UATC', 'PROD'):
            with ZipFile(BytesIO(pack(env))) as z:
                make = z.read(f'BCO/synonyms/{env.lower()}/01_create_private_synonyms.sql').decode()
                undo = z.read('BCO/synonyms/fallback/01_restore_private_synonyms.sql').decode()
                bco = z.read('BCO/fallback/02_restore_bco.sql').decode()
            self.assertIn("SET REC_TYPE='SYN_KEEP'", make)
            self.assertLess(make.index("VALUES ('SYN_PLAN'"), make.index("EXECUTE IMMEDIATE 'CREATE SYNONYM"))
            for sql in (make, undo):
                self.assertIn('o.OBJECT_ID=expected_id', sql)
                self.assertIn('o.LAST_DDL_TIME', sql)
                self.assertIn('s.TABLE_OWNER=v_target', sql)
                self.assertIn('s.DB_LINK IS NULL', sql)
            self.assertIn('BCO/synonyms/fallback/01_restore_private_synonyms.sql', bco)
            self.assertLess(undo.index("IF v_kind='SYN_NEW'"), undo.index("EXECUTE IMMEDIATE 'DROP SYNONYM"))
            self.assertEqual(undo.count('DROP SYNONYM'), 1)

    def test_recovery_includes_bm_but_leaves_external_access_to_the_dba(self):
        for env in ('PROD', 'UATC'):
            with ZipFile(BytesIO(pack(env, recovery=True))) as archive:
                check, readiness, private, bco, cleanup = [archive.read(n).decode() for n in archive.namelist()]
            self.assertIn("SET PROP_VALUE = 'N'", readiness)
            self.assertIn('SYN_FALLBACK', private)
            self.assertIn(":= 'CHECK';", check)
            self.assertIn('BCO_FALLBACK', bco)
            self.assertIn('BM_ACCESS', bco)
            self.assertNotRegex(check + bco + cleanup, r'(?i)DROP SYNONYM|REVOKE ')
            self.assertIn(":= 'CLEANUP';", cleanup)
            self.assertIn('Run the DBA private synonym fallback', cleanup)
            self.assertNotIn(':HTH_', check + bco + cleanup)


if __name__ == '__main__':
    unittest.main()
