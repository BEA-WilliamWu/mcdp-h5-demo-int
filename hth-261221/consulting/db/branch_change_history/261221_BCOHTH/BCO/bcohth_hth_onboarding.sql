-- BCO configuration owner only. Confirm the separate HTH installation first.
-- Binds: BM_MAKER_POLICY, BM_APPROVER_POLICY, HTH_CODE_KEY, DSP_MGMT_URL,
-- DSP_MGMT_CLIENT_ID and DSP_MGMT_CLIENT_SECRET. Keep the session open through step 10.
-- Run BCOHTH_ONBOARDING_UI_TOGGLES.sql separately after checking APPLIED.
-- Use a dedicated SQL*Plus session with autocommit off and the binds in DBA-Runbook.md.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK

SELECT '00_prechecks.sql' AS RELEASE_STEP FROM DUAL;
@@00_prechecks.sql

SELECT '01_create_journal.sql' AS RELEASE_STEP FROM DUAL;
@@01_create_journal.sql

SELECT '03_snapshot_config.sql' AS RELEASE_STEP FROM DUAL;
@@03_snapshot_config.sql

SELECT '05_menu_access_rights.sql' AS RELEASE_STEP FROM DUAL;
@@05_menu_access_rights.sql

SELECT '06_authentication.sql' AS RELEASE_STEP FROM DUAL;
@@06_authentication.sql

SELECT '07_day_one_config.sql' AS RELEASE_STEP FROM DUAL;
@@07_day_one_config.sql

SELECT '08_error_messages.sql' AS RELEASE_STEP FROM DUAL;
@@08_error_messages.sql

SELECT '09_notification.sql' AS RELEASE_STEP FROM DUAL;
@@09_notification.sql

SELECT '10_finalize.sql' AS RELEASE_STEP FROM DUAL;
@@10_finalize.sql
