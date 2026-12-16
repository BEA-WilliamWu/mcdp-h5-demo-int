# HTH onboarding 261221 | Database release

## SQL-only delivery for Operations

**UATC BCO regression** uses the seven numbered files directly in `BCO/`. Use the copy of 02 marked `UATC BCO REGRESSION ONLY`. There is no archive to unpack for the standard run and no operator input. The temporary DSP endpoint cannot test live HTH functionality.

**Production** requires a private release copy with all four approved parameters. The default 02 does not detect the environment. Never run the default file in production.

If an earlier blank 02 stopped at `BCO inputs` for missing values, retain all four recovery tables. Retry 01–07 in the same PDB as the original owner. The missing-input error alone does not require fallback. Keep application writes, batch jobs and other schema changes stopped. Start in a dedicated session with no pending work.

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

Use the direct 02 with its four defaults intact. The endpoint uses the reserved `.invalid` domain. When values are absent, 02 calls `SYS.DBMS_CRYPTO.RANDOMBYTES` for a new 32-byte Code key and temporary DSP client values. The script stores them only in the database. It never grants privileges or prints the values. It verifies recorded data and recognizes the earlier private UATC values. A changed or conflicting setting stops the batch. A complete retry needs no random generation. A full fallback that removes the settings followed by a fresh install generates new values.

If generation explicitly fails for lack of package access, stop. No adapter writes were made by that attempt. Use an approved account privilege or obtain the private prefilled 02 from Release Engineering for the same UATC test. The earlier encrypted package is retained for that case. Restart the batch from 01. Once direct 02 succeeds, use it again on retries. Do not substitute a private file containing a different key.

### Release preparation

Confirm the PDB, owners, maintenance window, stopped writes and approved backup. The numbered BCO package accepts a fresh installation, a recorded V3 retry or the earlier split BCO installer with intact ownership and recovery records. Use a single release copy. Never combine files from different versions.

Use a new restricted folder outside Git. Never merge deliveries. Both installation owners need CREATE TABLE and quota in their own schemas. The BCO content checks target Oracle 19c or later and use SQL/JSON with CLOB output, DBMS_LOB and STANDARD_HASH. Test the exact prepared bundle on the target Oracle patch level before production.

Connect directly as the owner of the 23 BCO tables in the target PDB. The schema name can differ between environments. `BCO/01_create_recovery_tables.sql` needs no input. It checks the current schema and table ownership before creating the recovery tables.

For UATC BCO regression leave 02 unchanged. For production replace all four values at the top of `BCO/02_adapter_config.sql` in the private release folder. Set HTH_CODE_KEY, DSP_MGMT_URL, DSP_MGMT_CLIENT_ID and DSP_MGMT_CLIENT_SECRET. Keep the Oracle quoting or use a different delimiter if a value contains `]'`. Leave the resolver code unchanged. Confirm that the four assignments contain neither UATC_AUTO nor the test address. Do not commit a filled copy.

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

Run one approved action as the BCO owner after 07. The single UPDATE changes only the CM and BM flags that need a new value. It requires exactly two distinct valid Y/N settings and a completed BCO installation. Zero rows can indicate an unchanged state or an unmet condition. The optional configuration report shows both values. Inquiry stays unchanged.

| Action | File |
|---|---|
| Enable both onboarding entry points | `BCO/ui_toggles/enable.sql` |
| Disable both onboarding entry points | `BCO/ui_toggles/disable.sql` |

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
| 1a | BCO owner | If the optional synonym installer was used, run `BCO/synonyms/fallback/01_restore_private_synonyms.sql`. This removes only the recorded new private mappings. |
| 2 | BCO owner | `BCO/fallback/02_restore_bco.sql` reverses the entire recorded BCO installation, including earlier split changes, successful retry steps and recorded BM additions. It restores original switches and removes those inserted by this release. |
| External | BCO owner and DBA | Use the separate DBA ticket to reconcile external mappings and withdraw approved new table grants. Preserve pre-existing access. HTH cleanup stops while grants remain. |
| 3 | HTH owner | `HTH/fallback/03_cleanup_hth.sql` rechecks and removes the recorded release tables. |

Repeat an interrupted fallback with the same file and owner. Each cleanup retains its recovery records until the last step. BCO 02 refuses to discard a pending synonym plan. A completed removal returns ALREADY_CLEAN on a retry. BASELINE_RETAINED means that HTH removed only the supplemental rows or that the protected baseline was already present. Keep those tables and the journal.

Business data, replaced objects, conflicting records or missing backups require review. Never force a drop. The numbered recovery excludes external grants, manually created mappings and mappings created by an earlier untracked script. Use the approved backup for a state that predates the available records. Keep the previous application package and matching ORM files for application rollback.
