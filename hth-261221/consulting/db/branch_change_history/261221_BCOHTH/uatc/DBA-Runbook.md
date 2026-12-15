# BCO 261221 HTH Onboarding | UATC DBA runbook

**UATC only.** Use the UATC BCO configuration owner for installation and recovery. The 13 Onboarding tables belong to `BEA_HTHUAT`. The four journal tables and shared BCO configuration belong to the BCO configuration owner. The application account supplied as `HTH_RUNTIME_OWNER` receives object privileges.

## 1. Confirm the target before running SQL

1. Verify `SHA256SUMS` from the root of the extracted DBA package or the MCDP `hth-261221` directory. Use `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS.
2. Change into `261221_BCOHTH/uatc/` under `consulting/db/branch_change_history/` in the source tree or directly under the extracted package root. Run only the files in this UATC directory and its own `fallback/` directory. Keep steps 00 through 10 beside the main installer. The parent directory in the source tree contains the production scripts.
3. Confirm that this is the first Onboarding installation, that Inquiry is already live and that the 13 new business tables are absent. Confirm the UATC PDB, the BCO owner, tablespace quotas and the approved rights to create, index, comment on, read, write, grant and drop the release objects. The scripts assume that `BEA_HTHUAT` already exists.
4. Have the application team check the deployed Java queries and ORM mappings. They must resolve to the UATC tables in `BEA_HTHUAT`. Grants alone cannot redirect a schema-qualified query. In an isolated test with only the UATC owner, the existing application query against the original owner failed with `ORA-00942`. Confirm the environment mapping before application testing, including the user lookup that joins `HTH_USER_PROFILE`.
5. Record current BM/CM flags and Inquiry behaviour. Take the approved backup or restore point. Stop writes from applications and jobs until acceptance or recovery is complete. Preserve the identities and ROWIDs of the 23 tracked BCO tables.
6. Open a dedicated UTF-8 SQL*Plus session as the UATC BCO configuration owner. Run the commands below. Compare the database, PDB and owner with the approved UATC connection details. Stop if they differ. The owner check must return 1.

```sql
SET AUTOCOMMIT OFF
SET DEFINE OFF
SET ECHO OFF
SET VERIFY OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK

SELECT SYS_CONTEXT('USERENV','DB_NAME') DB_NAME,
       SYS_CONTEXT('USERENV','CON_NAME') PDB,
       SYS_CONTEXT('USERENV','SESSION_USER') LOGIN_OWNER,
       SYS_CONTEXT('USERENV','CURRENT_SCHEMA') CURRENT_SCHEMA
FROM DUAL;

SELECT CASE WHEN COUNT(*) = 1 THEN 1 ELSE 1/0 END AS CHECK_UATC_OWNER
FROM ALL_USERS WHERE USERNAME = 'BEA_HTHUAT';
```

## 2. Supply the seven UATC inputs

Declare and populate all seven `VARCHAR2` binds in the same session before opening the spool. For example, declare the runtime account with `VARIABLE HTH_RUNTIME_OWNER VARCHAR2(4000)`. Use the approved UATC parameter source. Keep keys and credentials out of files and logs.

| Bind | Value from the release configuration |
| --- | --- |
| `HTH_RUNTIME_OWNER` | Existing UATC application account that needs direct access to the 13 HTH tables |
| `BM_MAKER_POLICY` | Existing approved BM maker policy |
| `BM_APPROVER_POLICY` | Existing approved BM approver policy |
| `HTH_CODE_KEY` | Approved Base64-encoded AES-256 Code key, with a decoded length of 32 bytes |
| `DSP_MGMT_URL` | HTTPS DSP management endpoint |
| `DSP_MGMT_CLIENT_ID` | DSP management client ID for the environment |
| `DSP_MGMT_CLIENT_SECRET` | DSP management client secret for the environment |

## 3. Install and verify

Run the main installer once. It calls steps 00 through 10 in order and sets the quoted grant recipient for step 02. Check every `CHECK_OK`, `RELEASE_STEP` and `RELEASE_CHECK`. Stop on SQL, operating system or SQL*Plus errors, including `SP2-` messages. Do not commit between files.

```sql
SPOOL hth261221-uatc-install.log
@bcohth_hth_onboarding.sql

SELECT ITEM AS RELEASE_PHASE
FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE';

SELECT REC_TYPE, COUNT(*) AS ROWS_RECORDED
FROM HTH261221_FB_LOG
WHERE REC_TYPE IN ('OWN_HTH','OWN_AUX','SHARED','SEED')
GROUP BY REC_TYPE
ORDER BY REC_TYPE;
```

Expect `HTH261221:APPLIED`, `OWN_HTH=13`, `OWN_AUX=4`, `SHARED=23` and `SEED=11`. Verify 52 direct grants to the runtime account, covering SELECT, INSERT, UPDATE and DELETE on all 13 business tables. In a separate session as that account, check read access with `SELECT COUNT(*) FROM BEA_HTHUAT.HTH_USER_PROFILE;`.

Return to the BCO configuration owner session. Run the UI script only after the main checks pass.

```sql
@BCOHTH_ONBOARDING_UI_TOGGLES.sql

SELECT PROP_ID, PROP_VALUE
FROM DIGX_CZ_FW_CONFIG_ALL_O
WHERE PREFERENCE_NAME='DayOneConfig'
  AND DETERMINANT_VALUE='OBDX_BU'
  AND PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
ORDER BY PROP_ID;

SELECT COUNT(*) AS UI_COMMIT_RECORDS
FROM HTH261221_FB_LOG
WHERE REC_TYPE='UI_FLAGS' AND ITEM='DIGX_CZ_FW_CONFIG_ALL_O';

SELECT COUNT(*) AS PENDING_FLAG_RECORDS
FROM HTH261221_FB_LOG WHERE REC_TYPE='UI_PENDING';
SPOOL OFF
```

Expect one row per flag. Existing Y/N values are preserved. Each missing flag starts at N. Expect no pending UI records and one UI commit record if the script inserted any flags. Otherwise expect zero UI commit records. Verify BCO login, user lookup, maintenance, approvals and existing HTH Inquiry. Confirm that Onboarding can access the intended UATC objects before reopening traffic.

## 4. Recover in the same stopped window

Keep both logs and the last release step. Roll back any open transaction. Oracle commits DDL implicitly. Steps 03 through 10 use a single configuration transaction. The UI step commits separately. A failed verification after step 10 can leave the release in `APPLIED`.

Reconnect as the original UATC BCO configuration owner, repeat the session settings and target checks in section 1, then inspect the journal. Run the phase query only when the journal exists.

```sql
SELECT TABLE_NAME
FROM USER_TABLES
WHERE TABLE_NAME IN ('HTH261221_FB_LOG','HTH261221_FB_CFG',
                     'HTH261221_FB_CZCFG','HTH261221_FB_TASK')
ORDER BY TABLE_NAME;

-- Run the next statement when HTH261221_FB_LOG exists.
SELECT ITEM AS RELEASE_PHASE FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE';
```

| Actual state | DBA action |
| --- | --- |
| Precheck failed and no release objects exist | Correct the failed input or prerequisite and rerun the main installer |
| `DDL` | Roll back pending work. Run the fallback to clean up recorded tables and grants that already committed |
| `APPLIED` | Run the fallback for committed shared configuration and any UI flags inserted by this release |
| `RESTORED` | Shared configuration is already restored. Resolve the object cleanup blocker and rerun the same fallback while writes remain stopped |
| Journal missing with release objects present, unrecorded or replaced objects, or committed `UI_PENDING` rows | Stop and retain the evidence. Verify ownership, row changes and dependencies before deciding on a DBA recovery action |
| Traffic resumed or HTH business data is present | Coordinate transactional recovery with the DBA and business teams using the site's recovery plan |

When the state allows recovery, run this UATC fallback from the same `uatc/` directory. The script checks recorded object identities, ROWIDs and row versions. Keep writes stopped if it detects a later change, business data or a lock conflict.

```sql
SPOOL hth261221-uatc-fallback.log
@fallback/bcohth_hth_onboarding_fallback.sql
SPOOL OFF
```

After successful recovery, verify that the 13 release tables in `BEA_HTHUAT` and four journal tables under the BCO owner are absent. Compare the original configuration, BM/CM flags and Inquiry behaviour with the pre-release record. Keep the journal tables throughout the rollback window if the installation is accepted.

## 5. Script map

| File | Purpose |
| --- | --- |
| `bcohth_hth_onboarding.sql` | SQL*Plus driver for 00 through 10. Prints step markers and supplies the validated, quoted grantee for step 02 |
| `00_prechecks.sql` | Read-only checks for binds, owner, initial release objects, BCO roles and tasks, notification sources and existing flags |
| `01_create_tables.sql` | Creates four journal tables, 13 HTH business tables, indexes and constraints. Records object ownership and the `DDL` phase |
| `02_grant_access.sql` | Checks registered tables and explicitly grants four object privileges per table to the runtime account |
| `03_snapshot_config.sql` | Locks the journal and 23 shared tables. Records table identities and row identifiers, plus the prior field values that the installer updates |
| `04_api_catalog.sql` | Seeds seven HTH API catalogue entries and four URI mappings |
| `05_menu_access_rights.sql` | Registers HTH resources, tasks, menus, entitlements, policy mappings and audit tasks |
| `06_authentication.sql` | Applies certificate and other HTH authentication mappings and parameters |
| `07_day_one_config.sql` | Configures Day One, HTH and DSP adapters, the Code key, dispatchers and the certificate high-risk task |
| `08_error_messages.sql` | Registers localized HTH error messages |
| `09_notification.sql` | Registers events, templates, routes and attributes for BM, account/API access and password notifications, including the Code approval expiry wording |
| `10_finalize.sql` | Journals the new row identifiers and seed rows, records `APPLIED`, commits and displays verification queries |
| `BCOHTH_ONBOARDING_UI_TOGGLES.sql` | Validates and seeds the BM/CM flags with plain SQL. Journals only the flags inserted by this step |
| `fallback/bcohth_hth_onboarding_fallback.sql` | Performs conditional recovery, including interrupted installs and partially completed cleanup |
