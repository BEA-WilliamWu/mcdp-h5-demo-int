-- Read only. Use the BCO application login. This query also works before synonyms exist.
-- Compare TARGET_OWNER with BEA_HTHUAT in UATC or HTH_BEA in production.
-- Run the optional creation file under BCO/synonyms for the correct environment only.
SELECT USER AS login_name, t.COLUMN_VALUE AS expected_name,
       s.TABLE_OWNER AS target_owner, s.TABLE_NAME AS target_name,
       CASE WHEN s.SYNONYM_NAME IS NULL THEN 'MISSING'
            WHEN s.DB_LINK IS NOT NULL OR s.TABLE_NAME<>t.COLUMN_VALUE
              OR s.TABLE_OWNER NOT IN ('BEA_HTHUAT','HTH_BEA') THEN 'CHECK TARGET'
            ELSE 'LOCAL' END AS mapping_type
  FROM TABLE(SYS.ODCIVARCHAR2LIST(
    'HTH_API_MASTER', 'HTH_API_URI', 'HTH_MANAGEMENT',
    'HTH_UAM_CLIENT_REGISTRY', 'HTH_MANAGEMENT_API', 'HTH_MANAGEMENT_REQUEST',
    'HTH_MANAGEMENT_REQUEST_API', 'HTH_CERTIFICATE', 'HTH_CERTIFICATE_REQUEST',
    'HTH_USER_PROFILE', 'HTH_USER_ACCESS_ACCOUNT', 'HTH_USER_ACCESS_ACCOUNT_API',
    'HTH_API_PASSWORD_CODE')) t
  LEFT JOIN USER_SYNONYMS s ON s.SYNONYM_NAME=t.COLUMN_VALUE
 ORDER BY t.COLUMN_VALUE;
