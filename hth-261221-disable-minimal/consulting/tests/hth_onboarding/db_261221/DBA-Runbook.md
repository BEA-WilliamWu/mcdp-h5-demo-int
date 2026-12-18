# HTH onboarding 261221 | Database release

## SQL-only delivery for Operations

**UATC BCO regression** — Release Engineering extracts `HTH-261221-UATC-BCO-SMOKE-ONLY.7z` outside Git. Hand over the complete `UATC/BCO/` folder from that archive. The prepared 02 starts with `PREPARED FOR UATC BCO REGRESSION ONLY`. A file marked `TEMPLATE` is not ready for execution.

If 02 stops at `BCO inputs` with missing values, stop the batch. That validation runs before adapter writes. Keep the original recovery tables. Use the complete prepared BCO set and retry 01–07 in the same PDB as the original owner. This input error alone does not require fallback. Never send the filled 02, screenshots of its values or unredacted console output to a public channel.

Use the prepared package for **one environment**. The SQL files under `consulting/db/branch_change_history/261221_BCOHTH/` are blank templates. Keep application writes, batch jobs and other schema changes stopped. Start in a dedicated session with no pending work. Operators enter no parameters.

For a retry, run the affected module from 01 with the same prepared files. Keep the database recovery tables intact. The numbered files check the database automatically. Operators do not need a separate check script, a previous log or individual SQL statements. Use this entire release together, including the matching fallback files.

1. Use SQL*Plus with the owner shown below for each folder in the same target PDB. Run only the direct SQL files with `@filename.sql`, in ascending order, one at a time. A separate connection per file is supported.
2. Exclude all subfolders. Never add the optional switches, synonyms, policy assignments (`BCO/policy_grants/`), checks or recovery scripts to the normal batch.
3. Stop on the first failure. Retain the restricted log and all recovery tables. Report the failed filename to Release Engineering. Avoid automatic recovery.

| Order | UATC | Production | Direct files |
|---|---|---|---|
| 1 | `HTH/` as BEA_HTHUAT | `HTH/` as HTH_BEA | 01 tables and indexes, 02 API catalogue |
| 2 | `BCO/` as the approved UATC BCO owner | `BCO/` as the approved production BCO owner | 01 through 07 below |

Both environments use the same `HTH/` files. Connect directly as the HTH table owner in the intended PDB. The scripts use local table names and never select an environment. They stop if the current schema differs from the login or if they find known BCO tables. A different empty schema can still pass these checks. Confirm the connection before running the batch.

| BCO file | Purpose |
|---|---|
| `01_create_recovery_tables.sql` | Create the four recovery tables or validate and reuse the existing BCO records. |
| `02_adapter_config.sql` | Validate the inputs, then configure Code encryption, password policy and the DSP management connection. |
| `03_menu_and_policy.sql` | Insert missing tasks, menu access, resources, entitlements and standard policy mappings. Conflicting password tasks stop the file without overwriting local task attributes. |
| `04_authentication.sql` | Register authentication rules and parameters. |
| `05_day_one_config.sql` | Append missing codes to the three lists below. Preserve existing switches and insert missing switches as N. |
| `06_error_messages.sql` | Register error messages in three locales. |
| `07_notification.sql` | Register notification templates and routing. Verify the completed release. |

Table grants require a separate DBA request. When requested, create private synonyms as the BCO datasource owner after HTH installation, BCO 07 and table access. The HTH scripts never create synonyms.

### UATC BCO regression test only

Extract the encrypted UATC archive into a new restricted directory and follow `DBA-Execution.md`. Store the password separately. The prepared values are for regression testing with temporary DSP settings. Use approved production values for a production release. A BCO retry alone requires only the seven direct BCO files.

### Release preparation

Confirm the PDB, owners, maintenance window, stopped writes and approved backup. The numbered BCO package accepts a fresh installation, a recorded V3 retry or the earlier split BCO installer with intact ownership and recovery records. Use a single release copy. Never combine files from different versions.

Use a new restricted folder outside Git. Never merge deliveries. Both installation owners need CREATE TABLE and quota in their own schemas. The BCO content checks target Oracle 19c or later and use SQL/JSON with CLOB output, DBMS_LOB and STANDARD_HASH. Test the exact prepared bundle on the target Oracle patch level before production.

Connect directly as the owner of the 23 BCO tables in the target PDB. The schema name can differ between environments. `BCO/01_create_recovery_tables.sql` needs no input. It checks the current schema and table ownership before creating the recovery tables.

Only `BCO/02_adapter_config.sql` needs values for the normal batch. Before handoff, fill the four empty `q'[]'` constants for HTH_CODE_KEY, DSP_MGMT_URL, DSP_MGMT_CLIENT_ID and DSP_MGMT_CLIENT_SECRET. Use another Oracle delimiter if a value contains `]'`.

Use a separate Base64-encoded 32-byte Code key per environment. Use the existing key on retries. All instances in the environment share that key. Use the HTTPS management endpoint. Protect the finished scripts, archives and logs as secrets. Disable SQL tracing and command echo.

The regular installation leaves the BCM high-risk list unchanged and does not assign BM policies to users. Keep certificate registration and authentication in scope. Review the deferred risk-list integration before BCM activation.

### Repeating a batch or resuming after a stop

Keep writes stopped. Use the same prepared files, owner and PDB. After correcting the cause of a failure, start the affected module at 01 in a fresh SQL*Plus session. Run HTH 01–02 and BCO 01–07 in order. Never run two copies at once. Never add a fallback file to an installation run.

| Situation | Expected behavior |
|---|---|
| A file completed successfully | It validates the recorded state and reports `ALREADY_APPLIED`. A newly completed file reports `APPLIED`. A clean repeat returns two HTH markers and seven BCO markers. |
| File 01 stopped after a recorded table or index | The installer checks the build, object identities and empty tables. It resumes at the first unfinished object. Temporary progress rows are removed when 01 completes. |
| HTH 02 or BCO 02–07 failed before commit | The failed file rolls back its data and completion marker together. Earlier successful files remain committed. A retry skips the completed files. |
| The earlier split BCO installer committed only some statements | BCO 01 validates the database records. Files 02–07 keep matching data, restore missing entries and stop on conflicts. |
| An earlier split HTH installation stopped | HTH 01 accepts a verified sequence of created objects. It also checks the actual catalogue when the old finalizer reported success. HTH 02 keeps matching entries and adds the missing ones. |
| An object was created before its record committed, a protected object or value changed, or an unsupported journal is present | Stop and retain the logs and tables for review. Never drop objects, clear journal rows or change the Code key to force a retry. |

Treat a nonzero SQL*Plus exit status, an Oracle or SQL*Plus error, or a missing completion marker as a failed run. Save the restricted log. A SQL*Plus client error can occur before the database receives the file.

BCO 01 creates HTH261221_FB_LOG, HTH261221_FB_CFG, HTH261221_FB_CZCFG and HTH261221_FB_TASK. The log identifies the release, tables, added rows and completed files. The backup tables retain the prior values for DIGX_FW_CONFIG_ALL_O, DIGX_CZ_FW_CONFIG_ALL_O and DIGX_CM_TASK. Retain them through acceptance.

BCO remains PARTIAL after 02 until 07 succeeds. The installer rejects attempts to skip an unfinished step. A retry preserves the original backups, existing Inquiry settings and the current Y/N settings of the onboarding switches.

The normal batch only extends existing business rows in three lists. BCO 05 appends missing complete codes to `TAB_CHANGE_TASK_CODES` and `SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST` using commas, and to `CRM_ALLOWED_TASK_CODES` using tildes. It preserves the original text, order and other columns. For an absent or null SMS value it retains the five application defaults before adding the three HTH events. A retry can append codes missed by earlier substring checks when the original journal and data match. No value is truncated. Optional UI switching and approved recovery are separate actions.

Each committed step saves a content digest for each affected table in the existing journal. It covers the rows added by this release, the saved original values and the corresponding current rows. Long notification text is processed in full. A change to another module's row in the same block does not invalidate these records. The checks still require the original table and row identities. A deleted or changed recorded row, an altered backup or a replaced object stops the batch. Keep the journal and refer the conflict to Release Engineering.

For an earlier journal without digests, BCO 01 first checks the recorded rows against the release definitions, source mappings and saved originals. Older records cannot establish every generated ID or original timestamp. Where the four private adapter settings already exist as recorded additions, the matching prepared BCO 02 must also succeed before recovery can remove them. Both checks run during the normal 01–07 retry. Never copy a new key into a retry to bypass a mismatch.

### HTH retries and ownership

HTH 01 creates the HTH261221_OBJ_LOG journal, 13 business tables and ten indexes. Preserve the journal. Each committed checkpoint records the object identity. An earlier split installation can resume from a verified sequence of registered tables and their indexes. Unexpected gaps, missing ownership records and tables without a journal require review.

HTH 02 checks the IDs, API codes or parent IDs, names or paths, status and display order against seven API and four URI definitions. It preserves matching rows, inserts missing entries and records ownership in the same transaction. The installers and cleanup check version and audit data on owned rows. New records also capture the creation time to the second. A missing recorded row or a different definition stops the run.

Matching rows found in an unfinished catalogue without row ownership are protected as BASE_SEED. The installer can complete this catalogue. A fallback preserves these rows, their tables and the journal. The read-only installation report shows the protected count.

### Earlier split BCO installations

The earlier split package could mark a partial installation APPLIED. BCO 01 checks the original table identities, recorded row IDs and snapshots. It carries forward the original additions and backups without marking any business step complete. It adds three nullable metadata columns to the old settings backup if needed. Oracle commits that DDL separately. The conversion is revalidated after the DDL.

Each business file checks its own keys, including generated mapping IDs through the corresponding business fields. Matching rows stay in place. Missing entries are recorded in the same transaction as the step. Existing shared lists receive only missing tokens. Earlier recordings of the original values are preserved. The current batch leaves BM assignments and the BCM risk list alone.

If there are no recovery records, the rows present when the new batch starts form its baseline. A later fallback preserves those pre-existing rows. Reconstructing the state before an unrecorded historical change requires an independent backup. An unfinished earlier snapshot, an unsupported installer or conflicting data causes a controlled stop.

### Optional UI switches

After HTH installation and private synonym setup, run the applicable script as the BCO owner. A BCO-only environment can leave the readiness row absent. Both portal switches are ignored until readiness is Y. Enabling the portals checks that the BCO connection can read the HTH profile, then sets readiness and both switches in one transaction.

| Action | File |
|---|---|
| Mark an existing HTH installation ready and keep the current portal switches | \`BCO/profile_ready/set_hth_profile_ready_y.sql\` |
| Mark HTH ready and enable both onboarding portals after BCO 07 | \`BCO/ui_toggles/enable.sql\` |
| Disable both onboarding portals while retaining HTH user identification | \`BCO/ui_toggles/disable.sql\` |

### Optional BM permissions

Use `BCO/check/02_bm_user_policies.sql` for the approved users on a restricted working copy. The access owner must approve the distinct maker and approver policies and all affected users. Release Engineering fills BM_MAKER_POLICY and BM_APPROVER_POLICY in `BCO/policy_grants/01_bm_policy_grants.sql` only for an approved assignment. Run it as the BCO owner after 07. It adds only missing mappings from the five maker and seven approver permissions. Repeat with the same approved pair. The BCO fallback preserves earlier mappings. A policy change affects everyone sharing that policy.

### Optional private synonyms

Use the BCO datasource owner with its own current schema. First obtain the approved read/write grants on the 13 HTH business tables through the DBA ticket. Use a fresh session with no pending work.

| Environment | File to run as BCO | HTH target |
|---|---|---|
| UATC | `BCO/synonyms/uatc/01_create_private_synonyms.sql` | BEA_HTHUAT |
| Production | `BCO/synonyms/prod/01_create_private_synonyms.sql` | HTH_BEA |

Confirm the target owner before approving the environment-specific file. These targets apply only to the optional BCO synonym and access scripts. The BCO login needs CREATE SYNONYM to add missing names. If the privilege is unavailable, use the DBA ticket. The script checks target visibility and read access, skips exact local matches and stops on conflicting names. It issues no grants. Oracle commits each DDL operation separately. Retry the same file with the same login.

The BCO journal tracks the plan and the object ID, target and last DDL time for each new mapping. If a name appears before its identity is recorded, a retry preserves the exact match as SYN_KEEP. Have the DBA reconcile untracked mappings under the access request. Keep concurrent schema changes stopped throughout the window.

### Application access and optional diagnostics

Use the same EAR and ORM mappings for both environments. Each applicable datasource must resolve all 13 business tables in the target PDB. HTH261221_OBJ_LOG is excluded. Replace `<env>` with `uatc` or `prod`.

| Read-only file | Connection and purpose |
|---|---|
| `HTH/check/01_installation.sql` | HTH owner. Check the phase, 13 business tables, 7 APIs, 4 URIs and direct grants. |
| `BCO/check/01_configuration.sql` | BCO owner. Show the release phase, step counts, populated adapter counts and UI switches. |
| `BCO/check/02_bm_user_policies.sql` | BCO owner. Look up the approved users' policies. |
| `BCO/check/03_synonyms.sql` | BCO login. Compare all 13 names and owners with the environment above. |
| `BCO/check/<env>/01_synonym_access.sql` | BCO login. Check the session, privilege, target visibility and existing mappings. |
| `BCO/check/<env>/02_runtime.sql` | BCO application login. RESOLVED means all 13 matching mappings passed a zero-row query. This does not prove write access. |

The BCO user list also reads HTH_USER_PROFILE. Confirm access through the actual DIGX and NONXA connections and test login, user maintenance, approvals, Inquiry and authorized HTH operations before reopening traffic.

### Approved recovery across both modules

Keep writes stopped. Use one file at a time, with approval for the target PDB. Never run a fallback folder as a batch. Only include modules that were started. Stop on errors or unexpected data. The restore and cleanup files perform their own checks. Each owner runs a separate transaction. A failure in one module does not undo a completed recovery in another module.

| Order | Login | Action |
|---|---|---|
| Optional | HTH owner | `HTH/fallback/01_check_recovery.sql` is a read-only preview for Release Engineering. The cleanup file repeats these checks automatically. |
| 1 | BCO owner | When removing HTH, run \`BCO/profile_ready/fallback/set_hth_profile_ready_n.sql\` before removing the profile or its private synonym. |
| 1a | BCO owner | If the optional synonym installer was used, run `BCO/synonyms/fallback/01_restore_private_synonyms.sql`. This removes only the recorded new private mappings. |
| 2 | BCO owner | `BCO/fallback/02_restore_bco.sql` reverses the entire recorded BCO installation, including earlier split changes, successful retry steps and recorded BM additions. It restores original switches and removes those inserted by this release. |
| External | BCO owner and DBA | Use the separate DBA ticket to reconcile external mappings and withdraw approved new table grants. Preserve pre-existing access. HTH cleanup stops while grants remain. |
| 3 | HTH owner | `HTH/fallback/03_cleanup_hth.sql` rechecks and removes the recorded release tables. |

Repeat an interrupted fallback with the same file and owner. Each cleanup retains its recovery records until the last step. BCO 02 refuses to discard a pending synonym plan. A completed removal returns ALREADY_CLEAN on a retry. BASELINE_RETAINED means that HTH removed only the supplemental rows or that the protected baseline was already present. Keep those tables and the journal.

Business data, replaced objects, conflicting records or missing backups require review. Never force a drop. The numbered recovery excludes external grants, manually created mappings and mappings created by an earlier untracked script. Use the approved backup for a state that predates the available records. Keep the previous application package and matching ORM files for application rollback.

## Separate workflow for jobs with preconfigured session binds

The following legacy V2 action packages support existing automated jobs only. Never combine them with the numbered V3 scripts or their journals. Keep these files out of the SQL-only delivery.

**Use one action archive, one dedicated connection and one new log per action.** Only extract the selected archive into an empty runner directory. Do not run the parent folder, combine files from different versions or add the fallback to an install job.

## Choose the path before execution

| Database state | Action |
|---|---|
| Clean BCO with Inquiry in service and no new HTH tables | Follow the clean installation sequence below. |
| Earlier split installation, including the UATC partial batch | Use the numbered SQL*Plus package described above. Keep all four recovery tables. |
| This release already succeeded | Repeating the same action with the same inputs verifies the state and leaves matching data unchanged. |
| Unknown earlier installer, inconsistent rows or missing journal | Stop. Retain the logs, the recovery tables and the approved backup for DBA review. |

A prior APPLIED marker alone cannot prove that all statements succeeded. On 15 December the earlier batch committed at log line 4441. A later rollback at line 4762 did not undo that commit.

## Session and job setup

- Confirm the approved target database, PDB, login, current schema, package hashes and maintenance window in the job configuration. Use a dedicated UTF-8 SQL*Plus session with autocommit off and no pending work. Scripts may roll back the session or exit on an error. Never use an open developer transaction.
- Suspend application and batch writes for installation and recovery. Keep the original backup or restore point and preserve the recovery tables, object identities and ROWIDs through acceptance. If traffic has resumed, obtain a site-specific DBA review before changing the database.
- Use the BCO configuration owner for BCO actions, including the UI step. For HTH actions use HTH_BEA in production or BEA_HTHUAT in UATC. Setting CURRENT_SCHEMA alone is insufficient. Each owner needs quota and CREATE TABLE in its own schema.
- Provision the named VARCHAR2 binds through the approved secure session setup before the SQL file. Use the same approved values on every run. Keep secrets out of source files, job arguments and logs. Disable command echo, verification and tracing before assigning secrets. Do not provide placeholder values.

| Owner and action | Required input |
|---|---|
| BCO preflight and installation | HTH_CODE_KEY, DSP_MGMT_URL, DSP_MGMT_CLIENT_ID and DSP_MGMT_CLIENT_SECRET |
| HTH install | No business binds |
| HTH recovery | HTH_FALLBACK_MODE as CHECK or CLEANUP, supplied again on each invocation |
| UI, BCO recovery | No business binds |

## Clean installation

| Order | Action | Entry point | Expected result |
|---|---|---|---|
| 1 | PREFLIGHT | Preflight/BCO_preflight.sql | READY or ALREADY_APPLIED |
| 2 | HTH_PROD or HTH_UATC | HTH_BEA/prod/hth_onboarding.sql or HTH_BEA/uatc/hth_onboarding.sql | APPLIED or ALREADY_APPLIED |
| 3 | Separate access request | Table privileges and private synonyms via DBA or the optional application login script | Confirm before application tests |
| 4 | BCO | BCO/bcohth_hth_onboarding.sql | APPLIED or ALREADY_APPLIED |
| 5 | UI | UI/BCOHTH_ONBOARDING_UI_TOGGLES.sql | MISSING_FLAGS_ADDED_AS_N or ALREADY_PRESENT |

The read-only preflight checks the four BCO inputs and installation state. HTH validates the owner, object identities, indexes, seven APIs and four URI definitions. Repeating a verified installation skips the DDL and seed writes. The separate access request is independent of these SQL jobs.

The BCO entry rechecks the inputs, compares certificate task, aspects, resource and assembler settings, and keeps matching rows. It checks configuration and permissions before marking the transaction verified. Conflicting inputs or changed protected rows block completion. An unrecognized or incomplete prior installation requires review. Oracle DDL commits independently. A failed V2 configuration transaction can resume only with the complete recorded empty DDL journal. An interruption during HTH DDL or partial ownership registration requires controlled recovery.

The UI action keeps existing Y and N settings. It inserts missing keys as N. Enabling onboarding is a separate change. Verify BCO login, ordinary user maintenance, approval, Inquiry, and authorized HTH operations before reopening traffic.

## Automatic outcome check

Configure the job to stop at the first failure. Use a fresh, restricted log per action. Require a zero SQL client exit status, no Oracle or SQL*Plus errors and exactly one matching result marker. A commit confirmation or an earlier phase marker is insufficient. Save the actual SQL client exit status before running any other command. The included script can check the result in Git Bash or Bash.

~~~bash
bash tools/check-result.sh "$action" "$fresh_log" "$sqlplus_status" || exit 1
~~~

Example of a successful repeat marker is `HTH261221|BCO|ALREADY_APPLIED`. A missing bind may be a client error. The entry point also checks a completion variable after the protected block. If the runner loses the connection or omits the final marker, stop and inspect the journal. A log checker cannot undo committed work. Never start a rollback job solely because a marker was lost.

## Approved recovery only

1. Keep writes stopped. Confirm the database, PDB, owners and journal phases. If HTH started, run Fallback/HTH_BEA/prod/hth_onboarding_fallback.sql or its uatc counterpart as the original HTH owner with HTH_FALLBACK_MODE set to CHECK. Use the HTH_PROD_CHECK or HTH_UATC_CHECK action. Stop on any failure.
2. As the original BCO owner run Fallback/BCO/bcohth_hth_onboarding_fallback.sql with action BCO_FALLBACK. Confirm RESTORED or ALREADY_CLEAN, the original BCO configuration, UI flags and Inquiry. This reverses the entire recorded BCO release, including its recorded UI flags and BM additions.
3. Coordinate the external DBA reversal before HTH cleanup. The retained scripts under Fallback/DBA apply only to earlier installations that recorded OWN_SYN. They are excluded from current delivery archives.
4. Use the matching HTH recovery file again with HTH_FALLBACK_MODE set to CLEANUP. Use HTH_PROD_CLEANUP or HTH_UATC_CLEANUP. Confirm CLEANED or ALREADY_CLEAN. Verify the original application state.

Do not remove, truncate or recreate journals manually. Recovery checks can stop conservatively on later activity on a shared data block. Preserve the evidence and use the site's recovery plan if ownership, business data, row changes or locks prevent safe recovery. Repeated recovery after verified cleanup does no further work.

## Source maintenance

Run these commands from `consulting/tests/hth_onboarding/db_261221/`. Use new output directories outside the repository. Keep all credentials outside Git.

| Purpose | Command |
|---|---|
| Validate the checked-in SQL and render legacy actions in memory | `python3 -B source/build.py --check` |
| Check directory layout, execution scope and application mappings | `python3 -B -m unittest discover -s source` |
| Build a blank ZIP per environment, including recovery in subfolders | `python3 -B source/dba_pack.py OUTPUT_DIRECTORY` |
| Render a new blank repository tree for review | `python3 -B source/dba_pack.py --unpacked NEW_PATH` |
| Export only the recovery files if requested | `python3 -B source/dba_pack.py --recovery RECOVERY_DIRECTORY` |

Review the generated differences before replacing any checked-in SQL. Rehearse all paths on an isolated database before publishing a new package.

For the separate session-bind workflow only, `python3 -B source/package.py LEGACY_DIRECTORY` builds the action packages. Verify an extracted action with `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS. Use `python3 -B source/build.py --export NEW_PATH` to inspect the raw legacy actions outside the release tree. Do not distribute these files with the standard SQL-only packages.
