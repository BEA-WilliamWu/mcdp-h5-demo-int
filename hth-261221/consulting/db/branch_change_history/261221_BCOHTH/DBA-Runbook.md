# 261221 HTH Onboarding | DBA runbook

Use this package for a first installation on BCO with Inquiry already in service. Use the original package to recover any installation started with the earlier combined installer. Its journal covers both owners.

## 1. Choose one environment

| Environment | HTH login and current schema | HTH directory | BCO directory |
| --- | --- | --- | --- |
| PROD | `HTH_BEA` | `HTH_BEA/prod/` | `BCO/` |
| UATC | `BEA_HTHUAT` | `HTH_BEA/uatc/` | `BCO/` |

The MCDP directory is `hth-261221/consulting/db/branch_change_history/261221_BCOHTH/`. The three owner archives contain one SQL directory each. Give the BCO team the common package and the HTH team only the package for the selected environment. Verify `SHA256SUMS` from each extracted package root or from `hth-261221/` in MCDP using `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS. Keep each driver beside its numbered files. Run the drivers once in the sequence below. The original step numbers are retained for troubleshooting.

| Order | Account | Working directory | Script or action |
| --- | --- | --- | --- |
| 1 | BCO configuration owner | `BCO/` | Run `00_prechecks.sql` with the six BCO binds. Leave this session available. |
| 2 | HTH owner | Selected HTH directory | Run `hth_onboarding.sql` with the runtime account bind. Verify HTH before continuing. |
| 3 | BCO configuration owner | `BCO/` | Run `bcohth_hth_onboarding.sql` with the six BCO binds. It repeats the prechecks. |
| 4 | BCO configuration owner | `BCO/` | Verify the BCO phase, then run `BCOHTH_ONBOARDING_UI_TOGGLES.sql`. |

### Before starting

- Confirm the change window, database, PDB, both owner accounts and the application runtime account. Both owners need quota and permission to create tables in their own schemas. The HTH owner grants access to its own business tables. The BCO owner needs no DDL privileges on HTH.
- Record existing BM/CM flag values, Inquiry results and the approved backup or restore point. Stop application and job writes until acceptance or recovery is complete. Preserve table identities and ROWIDs during the rollback window.
- For UATC, have the application team verify that the deployed Java queries and ORM mappings resolve to `BEA_HTHUAT`. The source still qualifies queries with `HTH_BEA`. An unresolved owner can cause `ORA-00942`, including on user lookup. These SQL scripts do not redirect application queries.
- Open a dedicated UTF-8 SQL*Plus session in each selected directory. Run the following in every new session, including recovery sessions. Compare the results to the approved environment before proceeding. Use the actual owner login. Changing only CURRENT_SCHEMA will fail the owner checks.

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
```

Use the approved parameter source for this environment. Declare and populate the following VARCHAR2 binds in the indicated sessions before opening a spool. Keep keys and credentials out of files and logs. For example, declare the application account bind with `VARIABLE HTH_RUNTIME_OWNER VARCHAR2(4000)`.

| Session | Bind | Required value |
| --- | --- | --- |
| HTH | `HTH_RUNTIME_OWNER` | Existing application account that receives direct privileges on the 13 tables. Use an account distinct from the HTH owner. |
| BCO | `BM_MAKER_POLICY` | Approved existing maker policy |
| BCO | `BM_APPROVER_POLICY` | Approved existing approver policy |
| BCO | `HTH_CODE_KEY` | Base64 AES-256 key that decodes to 32 bytes |
| BCO | `DSP_MGMT_URL` | Environment-specific HTTPS management endpoint |
| BCO | `DSP_MGMT_CLIENT_ID` | DSP management client ID |
| BCO | `DSP_MGMT_CLIENT_SECRET` | DSP management client secret |

## 2. Install

Stop at the first SQL, OS or SQL*Plus error, including any `SP2-` message. A failed SQL guard raises `ORA-01476`. Retain the last `RELEASE_STEP` and `RELEASE_CHECK`. Oracle commits DDL and grants implicitly. Each owner has a separate transaction and journal.

### BCO preflight

```sql
@00_prechecks.sql
```

Expect every check to return 1. This step only reads the BCO tables.

### HTH installation

```sql
SPOOL hth261221-owner-install.log
@hth_onboarding.sql
SPOOL OFF
```

Expect `HTH261221:APPLIED`, `OWN_LOG=1`, `OWN_HTH=13` and `SEED=11`. The HTH owner records object IDs and seed ROWIDs in `HTH261221_OBJ_LOG`. It grants SELECT, INSERT, UPDATE and DELETE on each business table, 52 privileges in total. Verify read access in a separate runtime session. Run `SELECT COUNT(*) FROM HTH_BEA.HTH_API_MASTER;` for PROD or `SELECT COUNT(*) FROM BEA_HTHUAT.HTH_API_MASTER;` for UATC. Expect seven rows.

### BCO installation

```sql
SPOOL hth261221-bco-install.log
@bcohth_hth_onboarding.sql
SELECT ITEM AS BCO_PHASE FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE';
SELECT REC_TYPE, COUNT(*) AS ROWS_RECORDED
FROM HTH261221_FB_LOG WHERE REC_TYPE IN ('SCOPE','OWN_AUX','SHARED')
GROUP BY REC_TYPE ORDER BY REC_TYPE;
SPOOL OFF
```

Expect `HTH261221:APPLIED`, `SCOPE=1`, `OWN_AUX=4` and `SHARED=23`. The BCO owner holds the four recovery tables `HTH261221_FB_LOG`, `HTH261221_FB_CFG`, `HTH261221_FB_CZCFG` and `HTH261221_FB_TASK`. Steps 03 through 10 share a single BCO configuration transaction. Do not commit between files.

### BCO UI flags

```sql
SPOOL hth261221-ui.log
@BCOHTH_ONBOARDING_UI_TOGGLES.sql
SELECT PROP_ID, PROP_VALUE FROM DIGX_CZ_FW_CONFIG_ALL_O
WHERE PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
  AND PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
ORDER BY PROP_ID;
SELECT COUNT(*) AS PENDING_FLAGS FROM HTH261221_FB_LOG WHERE REC_TYPE='UI_PENDING';
SPOOL OFF
```

Expect one row per flag and zero pending flags. Existing Y/N values remain unchanged. Missing flags start at N. This step commits separately. Verify BCO login, user lookup, maintenance, approvals, existing HTH Inquiry and the Onboarding paths approved for the environment. Keep both owners' recovery tables until the rollback window closes.

## 3. Recover while writes remain stopped

Roll back uncommitted work in the failed session first. Reconnect and verify the PDB and owner. Determine the last committed phase from each owner's journal. Run the corresponding query only if the table exists.

| Owner | Phase query |
| --- | --- |
| HTH | `SELECT ITEM FROM HTH261221_OBJ_LOG WHERE REC_TYPE='RELEASE';` |
| BCO | `SELECT ITEM FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE';` |

| Condition | Action |
| --- | --- |
| Precheck failed without release objects | Correct the input or prerequisite. No cleanup is required for that owner. |
| HTH started but BCO never wrote anything | Perform A and C below. |
| BCO started, including a failure during UI flags or after a commit | Perform A, B and C in order. Stop if any step fails. |
| Phase ends in `DDL` | Some DDL or grants may already be committed. Follow the sequence for the owners that started. |
| Phase ends in `APPLIED` | The owner committed its changes. A failed verification can leave this phase. |
| BCO `RESTORED` or HTH `CLEANUP` | Fix the blocking dependency and repeat the interrupted owner fallback. Never cascade a drop. |
| Missing journal with objects present, wrong journal, unknown ownership, changed rows, lock conflict, committed pending UI marker or business data | Stop and retain the evidence for DBA review. Never bypass the checks. |
| Traffic has resumed | Use the site's recovery plan and coordinate with the application and business owners. |

### A. Check HTH before changing BCO

Use the selected HTH directory and owner. The check verifies ownership, table identities, business data and catalogue rows without dropping tables. Set the mode explicitly for every call. A failed check blocks the recovery sequence.

```sql
VARIABLE HTH_FALLBACK_MODE VARCHAR2(20)
EXEC :HTH_FALLBACK_MODE := 'CHECK';
@fallback/hth_onboarding_fallback.sql
```

### B. Restore BCO

Use the original BCO configuration owner in `BCO/`. This script restores the saved configuration and removes only recorded additions, including UI flags created by the release. If the BCO recovery fails, keep all HTH tables in place.

```sql
@fallback/bcohth_hth_onboarding_fallback.sql
```

Confirm that the original flag values and BCO configuration are restored and the four BCO recovery tables are gone.

### C. Remove the HTH installation

Return to the selected HTH directory and owner. Proceed only once BCO is restored or the DBA has confirmed that BCO never started. Separate owner sessions cannot enforce this order for each other. The script repeats the HTH safety checks before cleanup.

```sql
VARIABLE HTH_FALLBACK_MODE VARCHAR2(20)
EXEC :HTH_FALLBACK_MODE := 'CLEANUP';
@fallback/hth_onboarding_fallback.sql
```

Verify the removal of the 13 newly created HTH business tables, their grants and `HTH261221_OBJ_LOG`. Compare BCO and Inquiry results with the original checks. Retain both owners' logs.

## 4. File map

| Owner | Steps | Purpose |
| --- | --- | --- |
| HTH | 00, 01, 02 | Verify the login, runtime account and empty target. Create the local journal, business tables, indexes and constraints. Grant runtime access. |
| HTH | 04, 10 | Seed seven APIs and four URI mappings. Verify the grants, record the catalogue rows and commit. |
| BCO | 00, 01, 03 | Check prerequisites, create the BCO journal tables, lock the 23 shared tables and snapshot the original values. |
| BCO | 05, 06, 07 | Apply menu, entitlement, authentication, Day One and adapter configuration. |
| BCO | 08, 09, 10 | Register error messages and notifications, journal new rows, commit and verify. |
| BCO | UI flags | Preserve existing switches and add missing BM/CM flags in a separate transaction. |
