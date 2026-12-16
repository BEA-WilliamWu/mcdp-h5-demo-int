SET DEFINE OFF
SET SQLBLANKLINES ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
-- Optional, read only. Release Engineering may enter two approved BM user names in a private copy.
-- Blank names return no candidates. A policy applies to all users sharing it.
-- Review every candidate with the access owner. This query never chooses or changes a policy.
WITH requested AS (
  SELECT 'MAKER' AS purpose, q'[]' AS login_name FROM DUAL
  UNION ALL
  SELECT 'APPROVER', q'[]' FROM DUAL
), candidates AS (
  SELECT DISTINCT r.purpose, u.PRINCIPAL AS application_role_id, p.POLICY_ID
    FROM requested r
    LEFT JOIN DIGX_UM_USER_PRINCIPAL u ON UPPER(u.USERNAME)=UPPER(TRIM(r.login_name))
    LEFT JOIN DIGX_AZ_POLICY_APP_MAP p ON p.APPLICATION_ROLE_ID=u.PRINCIPAL
   WHERE TRIM(r.login_name) IS NOT NULL
)
SELECT purpose, application_role_id, POLICY_ID
FROM candidates ORDER BY purpose, application_role_id, POLICY_ID;

SELECT POLICY_ID, COUNT(DISTINCT ENTITLEMENT_ID) AS management_permissions
FROM DIGX_AZ_POLICY_ENT_MAP
WHERE ENTITLEMENT_ID LIKE 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.%'
GROUP BY POLICY_ID ORDER BY POLICY_ID;
