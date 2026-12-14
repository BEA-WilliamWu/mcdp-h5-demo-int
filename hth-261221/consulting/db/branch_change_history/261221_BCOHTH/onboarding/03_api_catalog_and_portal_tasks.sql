
-- All release DDL and grants must have finished: keep the following DML in ONE transaction.
-- This is a stopped maintenance window. Do not move, truncate or rebuild a tracked heap table.
-- Baseline snapshots contain physical row identifiers only, restricted to 23 configuration tables.
-- No mail bodies, Code keys or DSP credential values are copied to the journal.
DECLARE
  targets SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
      'DIGX_EP_EVT_REC_B', 'DIGX_EP_MSG_SRC_B', 'DIGX_EP_ACT_EVT_ACN_B',
      'DIGX_EP_MSG_TMPL_B', 'DIGX_EP_ACT_EVT_B', 'DIGX_PM_EVENT_ALL_B',
      'DIGX_EP_ACT_B', 'DIGX_AU_MAPPING_PARAM', 'DIGX_AU_MAPPING',
      'DIGX_AZ_POLICY_ENT_MAP', 'DIGX_AZ_ENTGROUP_ENT_MAPPING', 'DIGX_AZ_RESOURCE_ACTION',
      'DIGX_CM_RESOURCE_TASK_REL', 'DIGX_CM_TASK_ASPECTS', 'DIGX_MD_SERVICE_ATTR',
      'DIGX_AZ_ENTITLEMENT', 'DIGX_AZ_RESOURCE', 'DIGX_CM_TASK',
      'DIGX_FW_ERROR_MESSAGES', 'DIGX_FW_CONFIG_ADAPTER_PROP_B', 'DIGX_CZ_FW_CONFIG_ALL_O',
      'DIGX_FW_CONFIG_ALL_O', 'DIGX_FW_CONFIG_ALL_B');
  n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM HTH261221_FB_LOG WHERE REC_TYPE = 'OWN_HTH';
  IF n <> 13 THEN RAISE_APPLICATION_ERROR(-20072, 'Missing HTH table ownership record.'); END IF;
  FOR i IN 1..targets.COUNT LOOP
    EXECUTE IMMEDIATE 'LOCK TABLE ' || targets(i) || ' IN EXCLUSIVE MODE NOWAIT';
    SELECT COUNT(*) INTO n FROM USER_TABLES
     WHERE TABLE_NAME = targets(i) AND IOT_TYPE IS NULL AND PARTITIONED = 'NO';
    IF n <> 1 THEN RAISE_APPLICATION_ERROR(-20072, 'Expected a local non-partitioned heap: ' || targets(i)); END IF;
    INSERT INTO HTH261221_FB_LOG (REC_TYPE, ITEM, OBJ_ID, DATA_ID)
    SELECT 'SHARED', OBJECT_NAME, OBJECT_ID, DATA_OBJECT_ID FROM USER_OBJECTS
     WHERE OBJECT_TYPE='TABLE' AND OBJECT_NAME=targets(i);
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG (REC_TYPE, ITEM, RID) '
      || 'SELECT ''BEFORE'', :name, ROWIDTOCHAR(t.ROWID) FROM ' || targets(i) || ' t' USING targets(i);
  END LOOP;
END;
/

INSERT INTO HTH261221_FB_CFG (RID, PROP_ID, PREFERENCE_NAME, DETERMINANT_VALUE, PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
SELECT ROWIDTOCHAR(ROWID), PROP_ID, PREFERENCE_NAME, DETERMINANT_VALUE, PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE FROM DIGX_FW_CONFIG_ALL_O
 WHERE (PROP_ID = 'TAB_CHANGE_TASK_CODES' AND PREFERENCE_NAME = 'DayOneConfig' AND DETERMINANT_VALUE = 'OBDX_BU')
    OR (PROP_ID = 'CRM_ALLOWED_TASK_CODES' AND PREFERENCE_NAME = 'CRMConfiguration' AND DETERMINANT_VALUE = 'N');

INSERT INTO HTH261221_FB_CZCFG (RID, PROP_ID, PREFERENCE_NAME, DETERMINANT_VALUE, PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
SELECT ROWIDTOCHAR(ROWID), PROP_ID, PREFERENCE_NAME, DETERMINANT_VALUE, PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE FROM DIGX_CZ_FW_CONFIG_ALL_O
 WHERE PROP_ID IN ('SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST', 'SUSPICIOUS_HIGH_RISK_TASK_ID')
   AND PREFERENCE_NAME = 'DayOneConfig' AND DETERMINANT_VALUE = 'OBDX_BU';

INSERT INTO HTH261221_FB_TASK (RID, ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, OBJECT_STATUS, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_VERSION_NUMBER)
SELECT ROWIDTOCHAR(ROWID), ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, OBJECT_STATUS, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_VERSION_NUMBER FROM DIGX_CM_TASK
 WHERE ID IN ('CM_N_HAP_SETUP', 'CM_N_HAP_RESET');

-- 02 / API catalogue and URI mappings
MERGE INTO HTH_BEA.HTH_API_MASTER T USING (SELECT 'HTH_API_ACCOUNT_ACTIVITY' ID, 'ACCOUNT_ACTIVITY' API_CODE, 'Account Activity / Trans. Inquiry' API_NAME, 10 DISPLAY_ORDER FROM DUAL) S ON (T.API_CODE = S.API_CODE)
WHEN MATCHED THEN UPDATE SET T.API_NAME = S.API_NAME, T.DISPLAY_ORDER = S.DISPLAY_ORDER, T.OBJECT_STATUS = 'A', T.LAST_UPDATED_BY = 'system', T.LAST_UPDATE_DATE = SYSDATE, T.OBJECT_VERSION_NUMBER = T.OBJECT_VERSION_NUMBER + 1
WHEN NOT MATCHED THEN INSERT (ID, API_CODE, API_NAME, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES (S.ID, S.API_CODE, S.API_NAME, S.DISPLAY_ORDER, 'A', 'system', SYSDATE, 'system', SYSDATE, 1);

MERGE INTO HTH_BEA.HTH_API_MASTER T USING (SELECT 'HTH_API_BALANCE_INQUIRY' ID, 'BALANCE_INQUIRY' API_CODE, 'Account available Balance / Net Balance Inquiry' API_NAME, 20 DISPLAY_ORDER FROM DUAL) S ON (T.API_CODE = S.API_CODE)
WHEN MATCHED THEN UPDATE SET T.API_NAME = S.API_NAME, T.DISPLAY_ORDER = S.DISPLAY_ORDER, T.OBJECT_STATUS = 'A', T.LAST_UPDATED_BY = 'system', T.LAST_UPDATE_DATE = SYSDATE, T.OBJECT_VERSION_NUMBER = T.OBJECT_VERSION_NUMBER + 1
WHEN NOT MATCHED THEN INSERT (ID, API_CODE, API_NAME, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES (S.ID, S.API_CODE, S.API_NAME, S.DISPLAY_ORDER, 'A', 'system', SYSDATE, 'system', SYSDATE, 1);

MERGE INTO HTH_BEA.HTH_API_MASTER T USING (SELECT 'HTH_API_DOWNLOAD_REPORT' ID, 'DOWNLOAD_REPORT' API_CODE, 'Download Report' API_NAME, 30 DISPLAY_ORDER FROM DUAL) S ON (T.API_CODE = S.API_CODE)
WHEN MATCHED THEN UPDATE SET T.API_NAME = S.API_NAME, T.DISPLAY_ORDER = S.DISPLAY_ORDER, T.OBJECT_STATUS = 'A', T.LAST_UPDATED_BY = 'system', T.LAST_UPDATE_DATE = SYSDATE, T.OBJECT_VERSION_NUMBER = T.OBJECT_VERSION_NUMBER + 1
WHEN NOT MATCHED THEN INSERT (ID, API_CODE, API_NAME, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES (S.ID, S.API_CODE, S.API_NAME, S.DISPLAY_ORDER, 'A', 'system', SYSDATE, 'system', SYSDATE, 1);

MERGE INTO HTH_BEA.HTH_API_MASTER T USING (SELECT 'HTH_API_LOCAL_PAYMENT' ID, 'LOCAL_PAYMENT_INQUIRY' API_CODE, 'Local Payment Inquiry' API_NAME, 40 DISPLAY_ORDER FROM DUAL) S ON (T.API_CODE = S.API_CODE)
WHEN MATCHED THEN UPDATE SET T.API_NAME = S.API_NAME, T.DISPLAY_ORDER = S.DISPLAY_ORDER, T.OBJECT_STATUS = 'A', T.LAST_UPDATED_BY = 'system', T.LAST_UPDATE_DATE = SYSDATE, T.OBJECT_VERSION_NUMBER = T.OBJECT_VERSION_NUMBER + 1
WHEN NOT MATCHED THEN INSERT (ID, API_CODE, API_NAME, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES (S.ID, S.API_CODE, S.API_NAME, S.DISPLAY_ORDER, 'A', 'system', SYSDATE, 'system', SYSDATE, 1);

MERGE INTO HTH_BEA.HTH_API_MASTER T USING (SELECT 'HTH_API_EXCHANGE_RATE' ID, 'EXCHANGE_RATE_INQUIRY' API_CODE, 'Exchange rate Inquiry' API_NAME, 50 DISPLAY_ORDER FROM DUAL) S ON (T.API_CODE = S.API_CODE)
WHEN MATCHED THEN UPDATE SET T.API_NAME = S.API_NAME, T.DISPLAY_ORDER = S.DISPLAY_ORDER, T.OBJECT_STATUS = 'A', T.LAST_UPDATED_BY = 'system', T.LAST_UPDATE_DATE = SYSDATE, T.OBJECT_VERSION_NUMBER = T.OBJECT_VERSION_NUMBER + 1
WHEN NOT MATCHED THEN INSERT (ID, API_CODE, API_NAME, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES (S.ID, S.API_CODE, S.API_NAME, S.DISPLAY_ORDER, 'A', 'system', SYSDATE, 'system', SYSDATE, 1);

MERGE INTO HTH_BEA.HTH_API_MASTER T USING (SELECT 'HTH_API_FX_TRANSACTION' ID, 'FX_TRANSACTION_INQUIRY' API_CODE, 'FX Transaction Inquiry' API_NAME, 60 DISPLAY_ORDER FROM DUAL) S ON (T.API_CODE = S.API_CODE)
WHEN MATCHED THEN UPDATE SET T.API_NAME = S.API_NAME, T.DISPLAY_ORDER = S.DISPLAY_ORDER, T.OBJECT_STATUS = 'A', T.LAST_UPDATED_BY = 'system', T.LAST_UPDATE_DATE = SYSDATE, T.OBJECT_VERSION_NUMBER = T.OBJECT_VERSION_NUMBER + 1
WHEN NOT MATCHED THEN INSERT (ID, API_CODE, API_NAME, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES (S.ID, S.API_CODE, S.API_NAME, S.DISPLAY_ORDER, 'A', 'system', SYSDATE, 'system', SYSDATE, 1);

MERGE INTO HTH_BEA.HTH_API_MASTER T USING (SELECT 'HTH_API_AUDIT_LOG' ID, 'AUDIT_LOG' API_CODE, 'Audit Log' API_NAME, 70 DISPLAY_ORDER FROM DUAL) S ON (T.API_CODE = S.API_CODE)
WHEN MATCHED THEN UPDATE SET T.API_NAME = S.API_NAME, T.DISPLAY_ORDER = S.DISPLAY_ORDER, T.OBJECT_STATUS = 'A', T.LAST_UPDATED_BY = 'system', T.LAST_UPDATE_DATE = SYSDATE, T.OBJECT_VERSION_NUMBER = T.OBJECT_VERSION_NUMBER + 1
WHEN NOT MATCHED THEN INSERT (ID, API_CODE, API_NAME, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES (S.ID, S.API_CODE, S.API_NAME, S.DISPLAY_ORDER, 'A', 'system', SYSDATE, 'system', SYSDATE, 1);

INSERT INTO HTH_BEA.HTH_API_URI
(ID, API_MASTER_ID, API_URI, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
VALUES('55859ADBAD27D284E063525E810AEE6D', 'HTH_API_BALANCE_INQUIRY', 'account/v1/balances/generic-enquiry', 1, 'A', 'system', TIMESTAMP '2026-06-25 18:34:34.000000', 'system', TIMESTAMP '2026-06-25 18:34:34.000000', 1);

INSERT INTO HTH_BEA.HTH_API_URI
(ID, API_MASTER_ID, API_URI, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
VALUES('551F01330C9C0FEFE063525E810AD119', 'HTH_API_BALANCE_INQUIRY', 'account/v1/balances/enquiry', 1, 'A', 'system', TIMESTAMP '2026-06-25 18:34:34.000000', 'system', TIMESTAMP '2026-06-25 18:34:34.000000', 1);

INSERT INTO HTH_BEA.HTH_API_URI
(ID, API_MASTER_ID, API_URI, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
VALUES('551F01330C9D0FEFE063525E810AD119', 'HTH_API_AUDIT_LOG', 'auditLog/v1/logs', 1, 'A', 'system', TIMESTAMP '2026-06-26 09:32:59.000000', 'system', TIMESTAMP '2026-06-26 09:32:59.000000', 1);

INSERT INTO HTH_BEA.HTH_API_URI
(ID, API_MASTER_ID, API_URI, DISPLAY_ORDER, OBJECT_STATUS, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
VALUES('551F01330C9E0FEFE063525E810AD119', 'HTH_API_EXCHANGE_RATE', 'fx/v1/getFxRate', 1, 'A', 'system', TIMESTAMP '2026-06-26 10:24:06.000000', 'system', TIMESTAMP '2026-06-26 10:24:06.000000', 1);

-- 03 / BM management permissions and adapter
INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES ('host-to-host-management','host-to-host-managementDisplayName','host-to-host-managementDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES ('host-to-host-search','host-to-host-searchDisplayName','host-to-host-searchDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES ('host-to-host-details','host-to-host-detailsDisplayName','host-to-host-detailsDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES ('host-to-host-review','host-to-host-reviewDisplayName','host-to-host-reviewDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.searchDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.searchDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientIdDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientIdDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submitDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submitDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.editDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.editDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disableDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disableDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View','HTH Management search view','HTH Management search view','HTH Management search view Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View','HTH Management validate UAM Client ID view','HTH Management validate UAM Client ID view','HTH Management validate UAM Client ID view Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform','HTH Management submit perform','HTH Management submit perform','HTH Management submit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve','HTH Management submit approve','HTH Management submit approve','HTH Management submit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform','HTH Management edit perform','HTH Management edit perform','HTH Management edit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve','HTH Management edit approve','HTH Management edit approve','HTH Management edit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform','HTH Management disable perform','HTH Management disable perform','HTH Management disable perform Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve','HTH Management disable approve','HTH Management disable approve','HTH Management disable approve Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtui202604220101','VIW','host-to-host-management','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtuisearch202604220101','VIW','host-to-host-search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtuidetail202604220101','VIW','host-to-host-details','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtuireview202604220101','VIW','host-to-host-review','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcsearch202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcvalidate202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcsubmit202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcsubmitapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcedit202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvceditapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcdisable202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcdisableapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');

INSERT INTO DIGX_CM_TASK(ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ('PP_N_HTH_ENB','Host to Host Management - Enable','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);

INSERT INTO DIGX_CM_TASK(ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ('PP_N_HTH_EDT','Host to Host Management - Edit','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);

INSERT INTO DIGX_CM_TASK(ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ('PP_N_HTH_DIS','Host to Host Management - Disable','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_ENB','approval','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_ENB','audit','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_ENB','blackout','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_EDT','approval','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_EDT','audit','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_EDT','blackout','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_DIS','approval','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_DIS','audit','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_DIS','blackout','Y');

INSERT INTO DIGX_CM_RESOURCE_TASK_REL(ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ((SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','PP_N_HTH_ENB','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);

INSERT INTO DIGX_CM_RESOURCE_TASK_REL(ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ((SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','PP_N_HTH_EDT','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);

INSERT INTO DIGX_CM_RESOURCE_TASK_REL(ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ((SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','PP_N_HTH_DIS','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);

INSERT INTO DIGX_FW_CONFIG_ALL_B (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE, CATEGORY_DESCRIPTION) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management submit approval','assembler class for Host to Host Management submit approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);

INSERT INTO DIGX_FW_CONFIG_ALL_O (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);

INSERT INTO DIGX_FW_CONFIG_ALL_B (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE, CATEGORY_DESCRIPTION) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management edit approval','assembler class for Host to Host Management edit approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);

INSERT INTO DIGX_FW_CONFIG_ALL_O (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);

INSERT INTO DIGX_FW_CONFIG_ALL_B (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE, CATEGORY_DESCRIPTION) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management disable approval','assembler class for Host to Host Management disable approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);

INSERT INTO DIGX_FW_CONFIG_ALL_O (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);

MERGE INTO DIGX_FW_CONFIG_ALL_O T
USING (SELECT 'TAB_CHANGE_TASK_CODES' PROP_ID, 'DayOneConfig' PREFERENCE_NAME, 'OBDX_BU' DETERMINANT_VALUE FROM DUAL) S
ON (T.PROP_ID = S.PROP_ID AND T.PREFERENCE_NAME = S.PREFERENCE_NAME AND T.DETERMINANT_VALUE = S.DETERMINANT_VALUE)
WHEN MATCHED THEN UPDATE SET T.PROP_VALUE =
    CASE
      WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL THEN 'PP_N_HTH_ENB,PP_N_HTH_EDT,PP_N_HTH_DIS'
      ELSE T.PROP_VALUE
        || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_ENB') = 0 THEN ',PP_N_HTH_ENB' ELSE '' END
        || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_EDT') = 0 THEN ',PP_N_HTH_EDT' ELSE '' END
        || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_DIS') = 0 THEN ',PP_N_HTH_DIS' ELSE '' END
    END,
    T.LAST_UPDATED_BY = 'system',
    T.LAST_UPDATED_DATE = SYSDATE
WHEN NOT MATCHED THEN INSERT (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
VALUES (S.PROP_ID, S.PREFERENCE_NAME, 'PP_N_HTH_ENB,PP_N_HTH_EDT,PP_N_HTH_DIS', S.DETERMINANT_VALUE, 'system', SYSDATE, 'system', SYSDATE);

INSERT INTO digx_fw_config_all_b (prop_id, category_id, prop_value, factory_shipped_flag, prop_comments, summary_text, created_by, creation_date, last_updated_by, last_updated_date, object_status, object_version_number, editable, category_description) VALUES ('HTH_MANAGEMENT_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);

INSERT INTO digx_fw_config_all_b (prop_id, category_id, prop_value, factory_shipped_flag, prop_comments, summary_text, created_by, creation_date, last_updated_by, last_updated_date, object_status, object_version_number, editable, category_description) VALUES ('HTH_MANAGEMENT_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementApiRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);

INSERT INTO digx_fw_config_all_b (prop_id, category_id, prop_value, factory_shipped_flag, prop_comments, summary_text, created_by, creation_date, last_updated_by, last_updated_date, object_status, object_version_number, editable, category_description) VALUES ('HTH_UAM_CLIENT_REGISTRY_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUamClientRegistryRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);

INSERT INTO digx_fw_config_all_b (prop_id, category_id, prop_value, factory_shipped_flag, prop_comments, summary_text, created_by, creation_date, last_updated_by, last_updated_date, object_status, object_version_number, editable, category_description) VALUES ('HTH_REQUEST_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);

INSERT INTO digx_fw_config_all_b (prop_id, category_id, prop_value, factory_shipped_flag, prop_comments, summary_text, created_by, creation_date, last_updated_by, last_updated_date, object_status, object_version_number, editable, category_description) VALUES ('HTH_REQUEST_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestApiRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);

INSERT INTO digx_fw_config_all_b (prop_id, category_id, prop_value, factory_shipped_flag, prop_comments, summary_text, created_by, creation_date, last_updated_by, last_updated_date, object_status, object_version_number, editable, category_description) VALUES ('HTH_API_MASTER_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiMasterRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);

INSERT INTO digx_fw_config_all_b (prop_id, category_id, prop_value, factory_shipped_flag, prop_comments, summary_text, created_by, creation_date, last_updated_by, last_updated_date, object_status, object_version_number, editable, category_description) VALUES ('HTH_API_URI_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiUriRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);

INSERT INTO digx_fw_config_all_o (prop_id, preference_name, prop_value, determinant_value, created_by, creation_date, last_updated_by, last_updated_date) VALUES ('HTH_MANAGEMENT_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);

INSERT INTO digx_fw_config_all_o (prop_id, preference_name, prop_value, determinant_value, created_by, creation_date, last_updated_by, last_updated_date) VALUES ('HTH_MANAGEMENT_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementApiRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);

INSERT INTO digx_fw_config_all_o (prop_id, preference_name, prop_value, determinant_value, created_by, creation_date, last_updated_by, last_updated_date) VALUES ('HTH_UAM_CLIENT_REGISTRY_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUamClientRegistryRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);

INSERT INTO digx_fw_config_all_o (prop_id, preference_name, prop_value, determinant_value, created_by, creation_date, last_updated_by, last_updated_date) VALUES ('HTH_REQUEST_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);

INSERT INTO digx_fw_config_all_o (prop_id, preference_name, prop_value, determinant_value, created_by, creation_date, last_updated_by, last_updated_date) VALUES ('HTH_REQUEST_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestApiRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);

INSERT INTO digx_fw_config_all_o (prop_id, preference_name, prop_value, determinant_value, created_by, creation_date, last_updated_by, last_updated_date) VALUES ('HTH_API_MASTER_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiMasterRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);

INSERT INTO digx_fw_config_all_o (prop_id, preference_name, prop_value, determinant_value, created_by, creation_date, last_updated_by, last_updated_date) VALUES ('HTH_API_URI_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiUriRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);

-- 04 / CM certificate permissions and adapter
INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
VALUES ('host-to-host-certificate-management','host-to-host-certificate-managementDisplayName','host-to-host-certificate-managementDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.searchDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.searchDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submitDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submitDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.downloadDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.downloadDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View','HTH Certificate search view','HTH Certificate search view','HTH Certificate search view Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform','HTH Certificate submit perform','HTH Certificate submit perform','HTH Certificate submit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve','HTH Certificate submit approve','HTH Certificate submit approve','HTH Certificate submit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View','HTH Certificate download view','HTH Certificate download view','HTH Certificate download view Description','system',SYSDATE,'system',SYSDATE,'A',1);

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthcertmgmtcmui202606220101','VIW','host-to-host-certificate-management','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthcertsvcsearch202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthcertsvcsubmit202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthcertsvcsubmitapr202606220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthcertsvcdownload202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve');

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID, POLICY_ID)
SELECT DISTINCT ENTITLEMENT_ID, POLICY_ID
FROM (
  SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View' ENTITLEMENT_ID, POLICY_ID
    FROM DIGX_AZ_POLICY_APP_MAP
   WHERE APPLICATION_ROLE_ID = 'AP_TL'
  UNION ALL
  SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform' ENTITLEMENT_ID, POLICY_ID
    FROM DIGX_AZ_POLICY_APP_MAP
   WHERE APPLICATION_ROLE_ID = 'AP_TL'
  UNION ALL
  SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve' ENTITLEMENT_ID, POLICY_ID
    FROM DIGX_AZ_POLICY_APP_MAP
   WHERE APPLICATION_ROLE_ID = 'AP_TL'
  UNION ALL
  SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View' ENTITLEMENT_ID, POLICY_ID
    FROM DIGX_AZ_POLICY_APP_MAP
   WHERE APPLICATION_ROLE_ID = 'AP_TL'
);

INSERT INTO DIGX_CM_TASK(ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES ('PP_N_HTH_CERT_UPL','Host to Host Certificate Management - Upload','AH_MN','Y','MAINTENANCE','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_CERT_UPL','approval','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_CERT_UPL','audit','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_CERT_UPL','blackout','Y');

INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_CERT_UPL','2fa','Y');

INSERT INTO DIGX_CM_RESOURCE_TASK_REL(ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES ((SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','PP_N_HTH_CERT_UPL','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);

INSERT INTO DIGX_FW_CONFIG_ALL_B (
  PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS,
  SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE,
  OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE, CATEGORY_DESCRIPTION
) VALUES (
  'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit',
  'approval_assembler',
  'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostCertificateApprovalAssembler',
  'N',
  'assembler class for Host to Host Certificate upload approval',
  'assembler class for Host to Host Certificate upload approval',
  'system', SYSDATE, 'system', SYSDATE, 'A', 1, 'N', NULL
);

INSERT INTO DIGX_FW_CONFIG_ALL_O (
  PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE,
  CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE
) VALUES (
  'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit',
  'ApprovalAssemblers',
  'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostCertificateApprovalAssembler',
  '01',
  'system', SYSDATE, 'system', SYSDATE
);

MERGE INTO DIGX_FW_CONFIG_ALL_O T
USING (SELECT 'TAB_CHANGE_TASK_CODES' PROP_ID, 'DayOneConfig' PREFERENCE_NAME, 'OBDX_BU' DETERMINANT_VALUE FROM DUAL) S
ON (T.PROP_ID = S.PROP_ID AND T.PREFERENCE_NAME = S.PREFERENCE_NAME AND T.DETERMINANT_VALUE = S.DETERMINANT_VALUE)
WHEN MATCHED THEN UPDATE SET T.PROP_VALUE =
    CASE
      WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL THEN 'PP_N_HTH_CERT_UPL'
      ELSE T.PROP_VALUE
        || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_CERT_UPL') = 0 THEN ',PP_N_HTH_CERT_UPL' ELSE '' END
    END,
    T.LAST_UPDATED_BY = 'system',
    T.LAST_UPDATED_DATE = SYSDATE
WHEN NOT MATCHED THEN INSERT (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
VALUES (S.PROP_ID, S.PREFERENCE_NAME, 'PP_N_HTH_CERT_UPL', S.DETERMINANT_VALUE, 'system', SYSDATE, 'system', SYSDATE);

MERGE INTO DIGX_FW_CONFIG_ALL_O T
USING (SELECT 'CRM_ALLOWED_TASK_CODES' PROP_ID, 'CRMConfiguration' PREFERENCE_NAME, 'N' DETERMINANT_VALUE FROM DUAL) S
ON (T.PROP_ID = S.PROP_ID AND T.PREFERENCE_NAME = S.PREFERENCE_NAME AND T.DETERMINANT_VALUE = S.DETERMINANT_VALUE)
WHEN MATCHED THEN UPDATE SET T.PROP_VALUE =
    CASE
      WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL THEN 'PP_N_HTH_CERT_UPL'
      ELSE T.PROP_VALUE
        || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_CERT_UPL') = 0 THEN '~PP_N_HTH_CERT_UPL' ELSE '' END
    END,
    T.LAST_UPDATED_BY = 'system',
    T.LAST_UPDATED_DATE = SYSDATE
WHEN NOT MATCHED THEN INSERT (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
VALUES (S.PROP_ID, S.PREFERENCE_NAME, 'PP_N_HTH_CERT_UPL', S.DETERMINANT_VALUE, 'system', SYSDATE, 'system', SYSDATE);

INSERT INTO DIGX_AU_MAPPING (
  ID, MAINTENANCE_ID, ENTITY_VALUE, TASK_ID, ENTITY_TYPE, DETERMINANT_VALUE,
  CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE,
  OBJECT_STATUS, OBJECT_VERSION_NUMBER
)
SELECT TO_CHAR(MAX_ID.MAX_ID + ROW_NUMBER() OVER (
         ORDER BY CONFIG.MAINTENANCE_ID, CONFIG.DETERMINANT_VALUE
       )),
       CONFIG.MAINTENANCE_ID,
       'corporateuser',
       'PP_N_HTH_CERT_UPL',
       'ROLE',
       CONFIG.DETERMINANT_VALUE,
       'system',
       SYSDATE,
       'system',
       SYSDATE,
       NULL,
       1
  FROM (
    SELECT '794049' MAINTENANCE_ID, '01' DETERMINANT_VALUE FROM DUAL
    UNION ALL
    SELECT '39173' MAINTENANCE_ID, 'OBDX_BU' DETERMINANT_VALUE FROM DUAL
  ) CONFIG
 CROSS JOIN (
    SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) ELSE 0 END), 0) MAX_ID
      FROM DIGX_AU_MAPPING
 ) MAX_ID;

INSERT INTO DIGX_AU_MAPPING_PARAM (MAP_ID, LEVEL_NO, AUTH_TYPE_ID)
SELECT ID, 1, 'SIGNEROTPITOKEN'
  FROM DIGX_AU_MAPPING
 WHERE TASK_ID = 'PP_N_HTH_CERT_UPL';

INSERT INTO digx_fw_config_all_b (
  prop_id, category_id, prop_value, factory_shipped_flag, prop_comments,
  summary_text, created_by, creation_date, last_updated_by, last_updated_date,
  object_status, object_version_number, editable, category_description
) VALUES (
  'HTH_CERTIFICATE_LOCAL_REPOSITORY_ADAPTER',
  'repositoryadapterconfig',
  'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRepositoryAdapter',
  'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
  null, null, 'N', null
);

INSERT INTO digx_fw_config_all_b (
  prop_id, category_id, prop_value, factory_shipped_flag, prop_comments,
  summary_text, created_by, creation_date, last_updated_by, last_updated_date,
  object_status, object_version_number, editable, category_description
) VALUES (
  'HTH_CERTIFICATE_REQUEST_LOCAL_REPOSITORY_ADAPTER',
  'repositoryadapterconfig',
  'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRequestRepositoryAdapter',
  'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
  null, null, 'N', null
);

INSERT INTO digx_fw_config_all_o (
  prop_id, preference_name, prop_value, determinant_value,
  created_by, creation_date, last_updated_by, last_updated_date
) VALUES (
  'HTH_CERTIFICATE_LOCAL_REPOSITORY_ADAPTER',
  'RepositoryAdapterFactories',
  'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRepositoryAdapter',
  'OBDX_BU',
  'ofssuser', SYSDATE, 'ofssuser', SYSDATE
);

INSERT INTO digx_fw_config_all_o (
  prop_id, preference_name, prop_value, determinant_value,
  created_by, creation_date, last_updated_by, last_updated_date
) VALUES (
  'HTH_CERTIFICATE_REQUEST_LOCAL_REPOSITORY_ADAPTER',
  'RepositoryAdapterFactories',
  'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRequestRepositoryAdapter',
  'OBDX_BU',
  'ofssuser', SYSDATE, 'ofssuser', SYSDATE
);

INSERT ALL
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_001', 'Host to Host Certificate request is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_001', '需要提交 Host to Host 证书请求。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_001', '需要提交 Host to Host 證書請求。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_002', 'Host to Host API Channel is not enabled for this corporate customer.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_002', '此公司客户尚未启用 Host to Host API Channel。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_002', '此公司客戶尚未啟用 Host to Host API Channel。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_003', 'At least one PEM public key is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_003', '请至少上传一个 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_003', '請至少上載一個 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_004', 'A maximum of two PEM public keys can be uploaded.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_004', '最多只能上传两个 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_004', '最多只能上載兩個 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_005', 'Public key file name is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_005', '请输入公钥文件名。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_005', '請輸入公鑰文件名。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_006', 'Invalid public key file name.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_006', '公钥文件名无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_006', '公鑰文件名無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_007', 'Only PEM format certificate files are allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_007', '只允许上传 PEM 格式的证书文件。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_007', '只允許上載 PEM 格式的證書文件。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_008', 'Duplicate PEM file names are not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_008', '不允许上传重复的 PEM 文件名。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_008', '不允許上載重複的 PEM 文件名。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_009', 'Public key content is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_009', '请输入公钥内容。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_009', '請輸入公鑰內容。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_010', 'PEM content exceeds the allowed size.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_010', 'PEM 内容超过允许大小。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_010', 'PEM 內容超過允許大小。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_011', 'Private key content is not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_011', '不允许上传私钥内容。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_011', '不允許上載私鑰內容。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_012', 'Only one PEM public key or certificate is allowed per file.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_012', '每个文件只允许包含一个 PEM 公钥或证书。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_012', '每個文件只允許包含一個 PEM 公鑰或證書。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_013', 'Only RSA public key PEM files are supported.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_013', '只支持 RSA 公钥 PEM 文件。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_013', '只支援 RSA 公鑰 PEM 文件。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_014', 'Invalid PEM content.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_014', 'PEM 内容无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_014', 'PEM 內容無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_015', 'Invalid RSA public key PEM content.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_015', 'RSA 公钥 PEM 内容无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_015', 'RSA 公鑰 PEM 內容無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_016', 'RSA public key size must be at least 2048 bits.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_016', 'RSA 公钥长度必须至少为 2048 位。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_016', 'RSA 公鑰長度必須至少為 2048 位。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_017', 'Duplicate PEM public keys are not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_017', '不允许上传重复的 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_017', '不允許上載重複的 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_018', 'The PEM public key has already been registered.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_018', '该 PEM 公钥已注册。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_018', '該 PEM 公鑰已註冊。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_019', 'Party ID is not available from session context.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_019', '无法从登录上下文取得 Party ID。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_019', '無法從登入上下文取得 Party ID。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_020', 'Certificate ID is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_020', '请输入证书 ID。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_020', '請輸入證書 ID。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_021', 'Certificate is not available.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_021', '证书不可用。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG, SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES ('DIGX_CZ_HTH_CERT_021', '證書不可用。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
SELECT 1 FROM DUAL;

-- 05 / HTH user profile adapter
INSERT INTO digx_fw_config_all_b (
  prop_id, category_id, prop_value, factory_shipped_flag, prop_comments,
  summary_text, created_by, creation_date, last_updated_by, last_updated_date,
  object_status, object_version_number, editable, category_description
) VALUES (
  'HTH_USER_PROFILE_LOCAL_REPOSITORY_ADAPTER',
  'repositoryadapterconfig',
  'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserProfileRepositoryAdapter',
  'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
  null, null, 'N', null
);

INSERT INTO digx_fw_config_all_o (
  prop_id, preference_name, prop_value, determinant_value,
  created_by, creation_date, last_updated_by, last_updated_date
) VALUES (
  'HTH_USER_PROFILE_LOCAL_REPOSITORY_ADAPTER',
  'RepositoryAdapterFactories',
  'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserProfileRepositoryAdapter',
  'OBDX_BU',
  'ofssuser', SYSDATE, 'ofssuser', SYSDATE
);
