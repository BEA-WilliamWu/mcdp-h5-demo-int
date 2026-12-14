-- 261221 BCO HTH onboarding, first installation on BCO with Inquiry.
-- Run as the BCO configuration owner in the stopped maintenance window.
-- Use a dedicated session with autocommit off; stop and roll back on the first error.
-- Supply the seven named input binds as VARCHAR2 in the deployment session:
--   HTH_RUNTIME_OWNER, BM_MAKER_POLICY, BM_APPROVER_POLICY, HTH_CODE_KEY,
--   DSP_MGMT_URL, DSP_MGMT_CLIENT_ID, DSP_MGMT_CLIENT_SECRET.
-- After this file succeeds, run BCOHTH_ONBOARDING_UI_TOGGLES.sql.

-- SQL*Plus / SQLcl: run this entry point once with all numbered SQL files beside it.
-- From a path containing spaces, change to the release directory before running @bcohth_hth_onboarding.sql.
-- Configure the client to stop on SQL and OS errors and roll back pending work.
-- Keep the same session and binds from prechecks through final verification.
-- Do not commit between configuration files. RELEASE_STEP identifies the current file.

SELECT '00_prechecks.sql' AS RELEASE_STEP FROM DUAL;
@@00_prechecks.sql

SELECT '01_create_tables.sql' AS RELEASE_STEP FROM DUAL;
@@01_create_tables.sql

SELECT '02_grant_access.sql' AS RELEASE_STEP FROM DUAL;
@@02_grant_access.sql

SELECT '03_snapshot_config.sql' AS RELEASE_STEP FROM DUAL;
@@03_snapshot_config.sql

SELECT '04_api_catalog.sql' AS RELEASE_STEP FROM DUAL;
@@04_api_catalog.sql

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
