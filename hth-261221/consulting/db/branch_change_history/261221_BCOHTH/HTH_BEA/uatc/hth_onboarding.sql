-- BEA_HTHUAT only. Supply HTH_RUNTIME_OWNER as the application account for the 13 tables.
-- Use the BCO installer in a separate session only after the HTH checks pass.
-- Use a dedicated SQL*Plus session with autocommit off and the binds in DBA-Runbook.md.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK

SELECT '00_prechecks.sql' AS RELEASE_STEP FROM DUAL;
@@00_prechecks.sql

SELECT '01_create_tables.sql' AS RELEASE_STEP FROM DUAL;
@@01_create_tables.sql

SELECT '02_grant_access.sql' AS RELEASE_STEP FROM DUAL;
-- Oracle GRANT requires an identifier. Scope SQL*Plus substitution to this step.
COLUMN HTH_GRANTEE_SQL NEW_VALUE HTH_GRANTEE NOPRINT
SELECT DBMS_ASSERT.ENQUOTE_NAME(UPPER(:HTH_RUNTIME_OWNER)) AS HTH_GRANTEE_SQL FROM DUAL;
SET DEFINE ON
@@02_grant_access.sql
UNDEFINE HTH_GRANTEE
SET DEFINE OFF
COLUMN HTH_GRANTEE_SQL CLEAR

SELECT '04_api_catalog.sql' AS RELEASE_STEP FROM DUAL;
@@04_api_catalog.sql

SELECT '10_finalize.sql' AS RELEASE_STEP FROM DUAL;
@@10_finalize.sql
