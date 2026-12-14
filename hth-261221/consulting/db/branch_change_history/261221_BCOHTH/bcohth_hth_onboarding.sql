-- 261221 BCO HTH onboarding, first installation on BCO with Inquiry.
-- Run as the BCO configuration owner in the stopped maintenance window.
-- Use a dedicated session with autocommit off; stop and roll back on the first error.
-- Supply the seven named input binds as VARCHAR2 in the deployment session:
--   HTH_RUNTIME_OWNER, BM_MAKER_POLICY, BM_APPROVER_POLICY, HTH_CODE_KEY,
--   DSP_MGMT_URL, DSP_MGMT_CLIENT_ID, DSP_MGMT_CLIENT_SECRET.
-- After this file succeeds, run BCOHTH_ONBOARDING_UI_TOGGLES.sql.

-- SQL*Plus / SQLcl: run this entry point once with its onboarding/ directory in place.
-- Configure the client to stop on SQL and OS errors and roll back pending work.
-- Use the same session for every part. RELEASE_STEP identifies the file in the log.

SELECT 'onboarding/01_prechecks_and_journal.sql' AS RELEASE_STEP FROM DUAL;
@@onboarding/01_prechecks_and_journal.sql

SELECT 'onboarding/02_tables_and_grants.sql' AS RELEASE_STEP FROM DUAL;
@@onboarding/02_tables_and_grants.sql

SELECT 'onboarding/03_api_catalog_and_portal_tasks.sql' AS RELEASE_STEP FROM DUAL;
@@onboarding/03_api_catalog_and_portal_tasks.sql

SELECT 'onboarding/04_account_access.sql' AS RELEASE_STEP FROM DUAL;
@@onboarding/04_account_access.sql

SELECT 'onboarding/05_api_password.sql' AS RELEASE_STEP FROM DUAL;
@@onboarding/05_api_password.sql

SELECT 'onboarding/06_authorization_and_notifications.sql' AS RELEASE_STEP FROM DUAL;
@@onboarding/06_authorization_and_notifications.sql

SELECT 'onboarding/07_audit_dsp_and_finalize.sql' AS RELEASE_STEP FROM DUAL;
@@onboarding/07_audit_dsp_and_finalize.sql
