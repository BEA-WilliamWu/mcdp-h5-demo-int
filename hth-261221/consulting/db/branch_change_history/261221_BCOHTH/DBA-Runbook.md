# BCO 261221 HTH Onboarding DBA Runbook

This release installs HTH Onboarding into a BCO environment with HTH Inquiry already live and with the thirteen new Onboarding business tables absent. Run the main installer, confirm `APPLIED`, then run the BM/CM UI flag script in the same stopped maintenance window.

## 1. Prepare the maintenance window

- Verify the release manifest. On Linux or Windows Git Bash, run `sha256sum -c SHA256SUMS` from the handoff or MCDP overlay root. On macOS, use `shasum -a 256 -c SHA256SUMS`. Use the original file bytes if a Git checkout applies line-ending conversion.
- Change into `261221_BCOHTH` before starting SQL*Plus. In MCDP this is `hth-261221/consulting/db/branch_change_history/261221_BCOHTH`. In the standalone handoff it is directly under the extracted directory. Keep all numbered files beside the installer and keep the `fallback/` subdirectory.
- Confirm the intended database, PDB and BCO configuration owner. Connect as that owner and check that the login and current schema agree. Confirm access to the configuration tables, quota for the four journal tables and the approved rights to create, index, read, grant and drop the release objects in `HTH_BEA`.
- Stop writes from the relevant applications and jobs and keep the window closed until acceptance or recovery is complete. Preserve the table identities and ROWIDs of the 23 tracked nonpartitioned heap tables. Record the pre-release UI flag values and Inquiry checks. Use the site's backup or restore-point procedure.
- Use SQL*Plus with UTF-8 input so the multilingual error and notification text is read correctly. Configure the dedicated deployment session as shown below before setting the inputs or running either forward script.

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

### Bind the deployment inputs

Declare and populate the seven `VARCHAR2` binds in the same session using the approved environment parameter procedure. For example, declare the runtime account with `VARIABLE HTH_RUNTIME_OWNER VARCHAR2(4000)`. Set parameter values before opening the deployment spool. Keep the Code key and DSP credentials out of the handoff and logs.

| Bind | Value from the release configuration |
| --- | --- |
| `HTH_RUNTIME_OWNER` | Existing Oracle application account that accesses the HTH tables |
| `BM_MAKER_POLICY` | Existing approved BM maker policy |
| `BM_APPROVER_POLICY` | Existing approved BM approver policy |
| `HTH_CODE_KEY` | Approved Base64-encoded AES-256 Code key, with a decoded length of 32 bytes |
| `DSP_MGMT_URL` | HTTPS DSP management endpoint |
| `DSP_MGMT_CLIENT_ID` | DSP management client ID for the environment |
| `DSP_MGMT_CLIENT_SECRET` | DSP management client secret for the environment |

## 2. Install and verify

Start the main installer after the binds are populated. Read each `CHECK_OK` result and use `RELEASE_STEP` and `RELEASE_CHECK` in the log to locate a failure. Run through the installer so SQL*Plus derives the quoted grantee from the validated `HTH_RUNTIME_OWNER` bind. It enables substitution only for the static `GRANT` statements in step 02. [Oracle DDL bind restriction](https://docs.oracle.com/en/error-help/db/ora-01027/) · [SQL*Plus COLUMN NEW_VALUE](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqpug/COLUMN.html)

```sql
SPOOL hth261221-install.log
@bcohth_hth_onboarding.sql

SELECT ITEM AS RELEASE_PHASE
FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE';

SELECT REC_TYPE, COUNT(*) AS ROWS_RECORDED
FROM HTH261221_FB_LOG
WHERE REC_TYPE IN ('OWN_HTH','OWN_AUX','SHARED','SEED')
GROUP BY REC_TYPE
ORDER BY REC_TYPE;
```

Expect `HTH261221:APPLIED` and journal counts of `OWN_HTH=13`, `OWN_AUX=4`, `SHARED=23` and `SEED=11`. Check that the named runtime account has direct `SELECT`, `INSERT`, `UPDATE` and `DELETE` rights on each of the 13 business tables and run a read-only query as that account.

Run the UI step after the main checks pass. Keep automatic rollback on errors enabled. This file uses separate SQL statements in one transaction.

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

Expect one row per flag. Existing `Y/N` values are preserved and each missing row is inserted as `N`. Expect zero pending records. Expect one UI commit record if the release inserted any flags, or zero if both flags already existed. A completed run validates both keys again on repeat execution. A missing, duplicate or invalid flag stops at `CHECK_UI_EXISTING_FLAGS`. Verify the ordinary BCO maintenance and approval flows and the existing HTH Inquiry path during release acceptance.

## 3. Script map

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

Oracle commits DDL implicitly. Steps 03 through 10 share one configuration transaction, and the UI script uses a second transaction. The plain SQL checks print a step identifier and raise `ORA-01476` if a guard fails. The SQL*Plus settings above make the session exit and roll back on an error. Check the SQL*Plus output for `SP2` diagnostics as well. [Oracle COMMIT](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/COMMIT.html) · [SQL*Plus WHENEVER SQLERROR](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqpug/WHENEVER-SQLERROR.html) · [SQL*Plus WHENEVER OSERROR](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqpug/WHENEVER-OSERROR.html)

## 4. Recover in the same stopped window

Keep the logs and the last printed release step. Roll back the failed session's pending work if the client is still open. Reconnect as the same BCO configuration owner and apply the same error settings. Check the journal before selecting a recovery path. The final verification queries in step 10 run after its commit, so a verification error can leave the database in `APPLIED`.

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

When the state permits automated recovery, run the fallback from the release directory. The fallback uses the journal and snapshots already in the database.

```sql
SPOOL hth261221-fallback.log
@fallback/bcohth_hth_onboarding_fallback.sql
SPOOL OFF
```

- The fallback verifies object identities, recorded ROWIDs and row versions before changing shared data. It restores saved values and removes only rows recorded as added, including newly created UI flags. A lock conflict or later write triggers a protective stop. Block-level `ORA_ROWSCN` can also signal a later change to a neighbouring row. [Oracle ORA_ROWSCN](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/ORA_ROWSCN-Pseudocolumn.html)
- Once the configuration is restored, the fallback commits `RESTORED` and removes the recorded objects. An external foreign key can stop a drop. Resolve the dependency with the object owner and use the journal state to decide whether cleanup can resume.
- After successful recovery, check that the 13 named business tables and four auxiliary tables from step 01 are absent. Compare the BM/CM flags, original configuration and Inquiry behaviour to the pre-release checks. Retain both client logs. The DBA can review removal of the journal tables after an accepted deployment and closure of the rollback window.

## 5. Rehearsal and release reference

This handoff corresponds to source review commit `30a83eca`. The package passed 33 check groups on isolated Oracle Free 23.26.3.0.0 with synthetic BCO and Inquiry data. The rehearsal covered 10 file-boundary failures, a partial GRANT, an interrupted UI transaction, an error after the main commit, lock contention, a missing journal, an early committed UI record, and fallback retry. Completed recovery matched all 47 baseline configuration rows in the fixture. The SQL*Plus commands in this runbook were executed end to end. See Oracle-Rehearsal.json in the standalone package for the file hashes and results.

The company PDB, privileges, parameters and application acceptance results are verified by the DBA during the release rehearsal.
