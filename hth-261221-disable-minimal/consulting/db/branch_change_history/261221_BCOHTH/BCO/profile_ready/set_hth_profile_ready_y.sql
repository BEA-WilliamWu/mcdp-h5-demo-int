-- Run as the BCO schema owner after the HTH profile is readable through the environment's private synonym.
-- Set profile readiness while keeping the current CM and BM switches.
-- The zero-row reference checks the same profile name and columns used by the application.
SET DEFINE OFF
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
MERGE INTO DIGX_CZ_FW_CONFIG_ALL_O target
USING (
    SELECT config_keys.PROP_ID, 'DayOneConfig' AS PREFERENCE_NAME, 'OBDX_BU' AS DETERMINANT_VALUE
      FROM (
        SELECT 'HTH_PROFILE_READY' AS PROP_ID FROM DUAL
      ) config_keys
     WHERE USER=SYS_CONTEXT('USERENV','CURRENT_SCHEMA')
       AND NOT EXISTS (
        SELECT 1
          FROM HTH_USER_PROFILE
         WHERE 1=0 AND PARTY_ID IS NOT NULL AND CLOSE_ID IS NOT NULL
       )
) source
ON (target.PROP_ID = source.PROP_ID
    AND target.PREFERENCE_NAME = source.PREFERENCE_NAME
    AND target.DETERMINANT_VALUE = source.DETERMINANT_VALUE)
WHEN MATCHED THEN
    UPDATE SET target.PROP_VALUE = 'Y',
               target.LAST_UPDATED_BY = CASE WHEN target.PROP_ID = 'HTH_PROFILE_READY'
                                             THEN USER ELSE target.LAST_UPDATED_BY END,
               target.LAST_UPDATED_DATE = CASE WHEN target.PROP_ID = 'HTH_PROFILE_READY'
                                               THEN SYSDATE ELSE target.LAST_UPDATED_DATE END
     WHERE target.PROP_VALUE IS NULL OR target.PROP_VALUE <> 'Y'
WHEN NOT MATCHED THEN
    INSERT (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE,
            CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
    VALUES (source.PROP_ID, source.PREFERENCE_NAME, 'Y', source.DETERMINANT_VALUE,
            USER, SYSDATE, USER, SYSDATE)
     WHERE source.PROP_ID = 'HTH_PROFILE_READY';
COMMIT;
