-- Register resources, entitlements, menu and audit tasks, and map access policies.

-- BM management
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

-- CM certificates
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

-- Account and API access
INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
   CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
   LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
VALUES
  ('hth-account-linkage', 'hth-account-linkageDisplayName',
   'hth-account-linkageDescription', 'UCN', 'PRM', NULL,
   'system', SYSDATE, 'system', 'A', SYSDATE, 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
   CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
   LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
VALUES
  ('hth-api-service-mapping', 'hth-api-service-mappingDisplayName',
   'hth-api-service-mappingDescription', 'UCN', 'PRM', NULL,
   'system', SYSDATE, 'system', 'A', SYSDATE, 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
   CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
   LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
VALUES
  ('review-hth-user-access', 'review-hth-user-accessDisplayName',
   'review-hth-user-accessDescription', 'UCN', 'PRM', NULL,
   'system', SYSDATE, 'system', 'A', SYSDATE, 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search',
   'HTH User Access search', 'HTH User Access search service', 'SVC', 'PRM',
   'system', SYSDATE, 'system', SYSDATE, 'A', 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts',
   'HTH User Access accounts', 'HTH User Access eligible accounts service',
   'SVC', 'PRM', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
   'HTH User Access submit', 'HTH User Access submit service', 'SVC', 'PRM',
   'system', SYSDATE, 'system', SYSDATE, 'A', 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
   'HTH User Access edit', 'HTH User Access edit service', 'SVC', 'PRM',
   'system', SYSDATE, 'system', SYSDATE, 'A', 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
   'HTH User Access delete', 'HTH User Access delete service', 'SVC', 'PRM',
   'system', SYSDATE, 'system', SYSDATE, 'A', 1);

INSERT ALL
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View',
     'HTH User Access search view', 'HTH User Access search view',
     'View HTH user access summary', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View',
     'HTH User Access accounts view', 'HTH User Access accounts view',
     'View eligible HTH accounts and APIs', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform',
     'HTH User Access submit perform', 'HTH User Access submit perform',
     'Submit new HTH user access', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve',
     'HTH User Access submit approve', 'HTH User Access submit approve',
     'Approve new HTH user access', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform',
     'HTH User Access edit perform', 'HTH User Access edit perform',
     'Submit an HTH user access amendment', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve',
     'HTH User Access edit approve', 'HTH User Access edit approve',
     'Approve an HTH user access amendment', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform',
     'HTH User Access delete perform', 'HTH User Access delete perform',
     'Submit HTH user access deletion', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve',
     'HTH User Access delete approve', 'HTH User Access delete approve',
     'Approve HTH user access deletion', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
SELECT 1 FROM DUAL;

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuaui-base-2026082501', 'VIW', 'user-access-management-base',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuaui-valid-2026082501', 'VIW', 'validation',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuaui-list-2026082501', 'VIW', 'user-list-details',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuaui-summary-2026082501', 'VIW', 'summary',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuaui-map-2026082501', 'VIW', 'mapping-modules',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuaui-link-2026082501', 'VIW', 'hth-account-linkage',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuaui-api-2026082501', 'VIW', 'hth-api-service-mapping',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuaui-review-2026082501', 'VIW', 'review-hth-user-access',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuasvc-search-2026082501', 'PRM',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuasvc-accts-2026082501', 'PRM',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuasvc-submit-2026082501', 'PRM',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuasvc-submit-apr-20260825', 'APR',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuasvc-edit-2026082501', 'PRM',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuasvc-edit-apr-2026082501', 'APR',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuasvc-delete-2026082501', 'PRM',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthuasvc-delete-apr-20260825', 'APR',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve');

INSERT ALL
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve')
SELECT 1 FROM DUAL;

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID, POLICY_ID)
SELECT DISTINCT M.TARGET_ENTITLEMENT_ID, P.POLICY_ID
  FROM (
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.read_Perform'
             AS SOURCE_ENTITLEMENT_ID,
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View'
             AS TARGET_ENTITLEMENT_ID
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.read_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.create_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.create_Approve',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update_Approve',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.delete_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.delete_Approve',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.linkedParty.user.LinkedUserAccountAccess.read_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.linkedParty.user.LinkedUserAccountAccess.read_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.linkedParty.user.LinkedUserAccountAccess.create_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.linkedParty.user.LinkedUserAccountAccess.create_Approve',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.linkedParty.user.LinkedUserAccountAccess.update_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.linkedParty.user.LinkedUserAccountAccess.update_Approve',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.linkedParty.user.LinkedUserAccountAccess.delete_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.linkedParty.user.LinkedUserAccountAccess.delete_Approve',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve'
      FROM DUAL
  ) M
  JOIN DIGX_AZ_POLICY_ENT_MAP P
    ON P.ENTITLEMENT_ID = M.SOURCE_ENTITLEMENT_ID
 WHERE NOT EXISTS (
       SELECT 1
         FROM DIGX_AZ_POLICY_ENT_MAP H
        WHERE H.ENTITLEMENT_ID = M.TARGET_ENTITLEMENT_ID
          AND H.POLICY_ID = P.POLICY_ID
 );

INSERT INTO DIGX_CM_TASK
  (ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS,
   OBJECT_VERSION_NUMBER)
SELECT P.TARGET_TASK_ID, P.TARGET_TASK_NAME, S.PARENT_ID, S.EXECUTABLE,
       S.TASK_TYPE, S.MODULE_TYPE, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
       S.OBJECT_STATUS, S.OBJECT_VERSION_NUMBER
  FROM DIGX_CM_TASK S
  JOIN (
    SELECT 'UAT_N_CA' SOURCE_TASK_ID, 'UAT_N_HUA_NEW' TARGET_TASK_ID,
           'HTH User Access - Create' TARGET_TASK_NAME FROM DUAL
    UNION ALL
    SELECT 'UAT_N_UA', 'UAT_N_HUA_EDT', 'HTH User Access - Edit' FROM DUAL
    UNION ALL
    SELECT 'UAT_N_DA', 'UAT_N_HUA_DEL', 'HTH User Access - Delete' FROM DUAL
  ) P ON P.SOURCE_TASK_ID = S.ID;

INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
SELECT P.TARGET_TASK_ID, A.ASPECT, A.ENABLED
  FROM DIGX_CM_TASK_ASPECTS A
  JOIN (
    SELECT 'UAT_N_CA' SOURCE_TASK_ID, 'UAT_N_HUA_NEW' TARGET_TASK_ID FROM DUAL
    UNION ALL
    SELECT 'UAT_N_UA', 'UAT_N_HUA_EDT' FROM DUAL
    UNION ALL
    SELECT 'UAT_N_DA', 'UAT_N_HUA_DEL' FROM DUAL
  ) P ON P.SOURCE_TASK_ID = A.TASK_ID;

INSERT INTO DIGX_CM_RESOURCE_TASK_REL
  (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
   LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES
  ((SELECT A.ID FROM
      (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
         FROM DIGX_CM_RESOURCE_TASK_REL) A),
   'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
   'UAT_N_HUA_NEW', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

INSERT INTO DIGX_CM_RESOURCE_TASK_REL
  (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
   LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES
  ((SELECT A.ID FROM
      (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
         FROM DIGX_CM_RESOURCE_TASK_REL) A),
   'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
   'UAT_N_HUA_EDT', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

INSERT INTO DIGX_CM_RESOURCE_TASK_REL
  (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
   LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES
  ((SELECT A.ID FROM
      (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
         FROM DIGX_CM_RESOURCE_TASK_REL) A),
   'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
   'UAT_N_HUA_DEL', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

-- API Password Code
INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
   'HTH API Password generate', 'HTH API Password generate service', 'SVC', 'PRM',
   'system', SYSDATE, 'system', SYSDATE, 'A', 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked',
   'HTH API Password masked', 'HTH API Password masked view service', 'SVC', 'PRM',
   'system', SYSDATE, 'system', SYSDATE, 'A', 1);

INSERT INTO DIGX_AZ_RESOURCE
  (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
   'HTH API Password reveal', 'HTH API Password reveal service', 'SVC', 'PRM',
   'system', SYSDATE, 'system', SYSDATE, 'A', 1);

INSERT ALL
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform',
     'HTH API Password generate perform', 'HTH API Password generate perform',
     'Generate or regenerate a one-time HTH API password setup code', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View',
     'HTH API Password masked view', 'HTH API Password masked view',
     'View masked HTH API password code lifecycle status', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform',
     'HTH API Password reveal perform', 'HTH API Password reveal perform',
     'Reveal plaintext HTH API password code (audit logged)', 'system', SYSDATE, 'system', SYSDATE, 'A', 1)
SELECT 1 FROM DUAL;

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthapsvc-gen-2026083001', 'PRM',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthapsvc-mask-2026083001', 'PRM',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View');

INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
VALUES ('hthapsvc-reveal-2026083001', 'PRM',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform');

INSERT ALL
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View')
  INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform')
SELECT 1 FROM DUAL;

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID, POLICY_ID)
SELECT DISTINCT M.TARGET_ENTITLEMENT_ID, P.POLICY_ID
  FROM (
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.create_Perform'
             AS SOURCE_ENTITLEMENT_ID,
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform'
             AS TARGET_ENTITLEMENT_ID
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.read_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View'
      FROM DUAL
    UNION ALL
    SELECT 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.read_Perform',
           'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform'
      FROM DUAL
  ) M
  JOIN DIGX_AZ_POLICY_ENT_MAP P
    ON P.ENTITLEMENT_ID = M.SOURCE_ENTITLEMENT_ID
 WHERE NOT EXISTS (
       SELECT 1
         FROM DIGX_AZ_POLICY_ENT_MAP H
        WHERE H.ENTITLEMENT_ID = M.TARGET_ENTITLEMENT_ID
          AND H.POLICY_ID = P.POLICY_ID
 );

INSERT INTO DIGX_CM_TASK
  (ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('UAT_N_HAP_GEN', 'HTH API Password - Generate', 'UAT', 'Y', 'MAINTENANCE',
   'BO', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

INSERT INTO DIGX_CM_TASK
  (ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS,
   OBJECT_VERSION_NUMBER)
VALUES
  ('UAT_N_HAP_RVL', 'HTH API Password - Reveal', 'UAT', 'Y', 'MAINTENANCE',
   'BO', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

INSERT ALL
  INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
  VALUES ('UAT_N_HAP_GEN', 'audit', 'Y')
  INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
  VALUES ('UAT_N_HAP_GEN', 'blackout', 'Y')
  INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
  VALUES ('UAT_N_HAP_RVL', 'audit', 'Y')
  INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
  VALUES ('UAT_N_HAP_RVL', 'blackout', 'Y')
SELECT 1 FROM DUAL;

INSERT INTO DIGX_CM_RESOURCE_TASK_REL
  (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
   LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES
  ((SELECT A.ID FROM
      (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
         FROM DIGX_CM_RESOURCE_TASK_REL) A),
   'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
   'UAT_N_HAP_GEN', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

INSERT INTO DIGX_CM_RESOURCE_TASK_REL
  (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
   LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES
  ((SELECT A.ID FROM
      (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
         FROM DIGX_CM_RESOURCE_TASK_REL) A),
   'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
   'UAT_N_HAP_RVL', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

-- API Password setup and reset
MERGE INTO DIGX_CM_TASK T
USING (
SELECT P.TARGET_TASK_ID AS ID, P.TARGET_TASK_NAME AS NAME, S.PARENT_ID, S.EXECUTABLE,
       S.TASK_TYPE, S.MODULE_TYPE, S.OBJECT_STATUS
  FROM DIGX_CM_TASK S
  CROSS JOIN (
    SELECT 'CM_N_HAP_SETUP' TARGET_TASK_ID,
           'Set Up HTH API Password' TARGET_TASK_NAME FROM DUAL
    UNION ALL
    SELECT 'CM_N_HAP_RESET', 'Reset HTH API Password' FROM DUAL
  ) P
 WHERE S.ID = 'CM_N_CC'
) S ON (T.ID = S.ID)
WHEN MATCHED THEN UPDATE SET
  T.NAME = S.NAME, T.PARENT_ID = S.PARENT_ID, T.EXECUTABLE = S.EXECUTABLE,
  T.TASK_TYPE = S.TASK_TYPE, T.MODULE_TYPE = S.MODULE_TYPE,
  T.OBJECT_STATUS = S.OBJECT_STATUS, T.LAST_UPDATED_BY = 'ofssuser',
  T.LAST_UPDATED_DATE = SYSDATE, T.OBJECT_VERSION_NUMBER = NVL(T.OBJECT_VERSION_NUMBER, 0) + 1
WHEN NOT MATCHED THEN INSERT
  (ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES
  (S.ID, S.NAME, S.PARENT_ID, S.EXECUTABLE, S.TASK_TYPE, S.MODULE_TYPE,
   'ofssuser', SYSDATE, 'ofssuser', SYSDATE, S.OBJECT_STATUS, 1);

INSERT ALL
  INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
  VALUES ('CM_N_HAP_SETUP', 'audit', 'Y')
  INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
  VALUES ('CM_N_HAP_RESET', 'audit', 'Y')
SELECT 1 FROM DUAL;

INSERT INTO DIGX_CM_RESOURCE_TASK_REL
  (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
   LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES
   ((SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) END), 0) + 1
       FROM DIGX_CM_RESOURCE_TASK_REL),
   'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup',
   'CM_N_HAP_SETUP', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

INSERT INTO DIGX_CM_RESOURCE_TASK_REL
  (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
   LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
VALUES
   ((SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) END), 0) + 1
       FROM DIGX_CM_RESOURCE_TASK_REL),
   'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset',
   'CM_N_HAP_RESET', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);

INSERT ALL
  INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
     CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
     LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
  VALUES
    ('api-password', 'api-passwordDisplayName',
     'HTH API Password setup and reset page', 'UCN', 'PRM', NULL,
     'system', SYSDATE, 'system', 'A', SYSDATE, 1)
  INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
     CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
     LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status',
     'HTH API Password status', 'Read HTH API Password state and public policy',
     'SVC', 'PRM', NULL, 'system', SYSDATE, 'system', 'A', SYSDATE, 1)
  INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
     CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
     LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup',
     'Set up HTH API Password', 'Create the current HTH API user credential in the configured store',
     'SVC', 'PRM', NULL, 'system', SYSDATE, 'system', 'A', SYSDATE, 1)
  INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
     CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
     LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset',
     'Reset HTH API Password', 'Atomically replace the current HTH API user credential in the configured store',
     'SVC', 'PRM', NULL, 'system', SYSDATE, 'system', 'A', SYSDATE, 1)
SELECT 1 FROM DUAL;

INSERT ALL
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View', 'View HTH API Password Status',
     'View HTH API Password Status', 'View current-user HTH API Password status',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup_Perform', 'Set Up HTH API Password',
     'Set Up HTH API Password', 'Set up the current HTH API user password',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1)
  INTO DIGX_AZ_ENTITLEMENT
    (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE,
     LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset_Perform', 'Reset HTH API Password',
     'Reset HTH API Password', 'Reset the current HTH API user password',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1)
SELECT 1 FROM DUAL;

INSERT ALL
  INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthapipwdui-2026090701', 'VIW', 'api-password', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View')
  INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthapipwdstatus-2026090701', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View')
  INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthapipwdsetup-2026090701', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup_Perform')
  INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthapipwdreset-2026090701', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset_Perform')
SELECT 1 FROM DUAL;

INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
SELECT DISTINCT SOURCE_GROUP.ENT_GROUP_ID, TARGET_ENT.ENTITLEMENT_ID
  FROM (
    SELECT EGM.ENT_GROUP_ID
      FROM DIGX_AZ_ENTGROUP_ENT_MAPPING EGM
      JOIN DIGX_AZ_RESOURCE_ACTION RA
        ON RA.ENTITLEMENT_ID = EGM.ENTITLEMENT_ID
     WHERE RA.RESOURCE_ID IN (
       'change-password',
       'com.ofss.digx.app.user.service.User.changeCredentials'
     )
  ) SOURCE_GROUP
  CROSS JOIN (
    SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View' ENTITLEMENT_ID FROM DUAL
    UNION ALL SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup_Perform' FROM DUAL
    UNION ALL SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset_Perform' FROM DUAL
  ) TARGET_ENT;

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID, POLICY_ID)
SELECT DISTINCT TARGET_ENT.ENTITLEMENT_ID, SOURCE_POLICY.POLICY_ID
  FROM (
    SELECT PEM.POLICY_ID
      FROM DIGX_AZ_POLICY_ENT_MAP PEM
      JOIN DIGX_AZ_RESOURCE_ACTION RA
        ON RA.ENTITLEMENT_ID = PEM.ENTITLEMENT_ID
     WHERE RA.RESOURCE_ID IN (
       'change-password',
       'com.ofss.digx.app.user.service.User.changeCredentials'
     )
  ) SOURCE_POLICY
  CROSS JOIN (
    SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View' ENTITLEMENT_ID FROM DUAL
    UNION ALL SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup_Perform' FROM DUAL
    UNION ALL SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset_Perform' FROM DUAL
  ) TARGET_ENT;

-- BM maker and approver policies
INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View', :BM_MAKER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_MAKER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View', :BM_MAKER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_MAKER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform', :BM_MAKER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_MAKER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform', :BM_MAKER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_MAKER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform', :BM_MAKER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_MAKER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View', :BM_APPROVER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_APPROVER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform', :BM_APPROVER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_APPROVER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve', :BM_APPROVER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_APPROVER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform', :BM_APPROVER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_APPROVER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve', :BM_APPROVER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_APPROVER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform', :BM_APPROVER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_APPROVER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');

INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
 SELECT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve', :BM_APPROVER_POLICY FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_AZ_POLICY_ENT_MAP WHERE POLICY_ID=:BM_APPROVER_POLICY
 AND ENTITLEMENT_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');

-- HTH audit tasks
INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'UAT_N_HAP_REGEN','HTH API Password Code - Re-Generate',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
 FROM DIGX_CM_TASK WHERE ID='UAT_N_HAP_GEN';

INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED) VALUES ('UAT_N_HAP_REGEN','audit','Y');

INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'MT_N_CUS_HTH','HTH User Management - Create',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
 FROM DIGX_CM_TASK WHERE ID='MT_N_CUS';

INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED) VALUES ('MT_N_CUS_HTH','audit','Y');

INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'MT_N_UUS_HTH','HTH User Management - Edit',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
 FROM DIGX_CM_TASK WHERE ID='MT_N_UUS';

INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED) VALUES ('MT_N_UUS_HTH','audit','Y');

INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'MT_N_RUS_HTH','HTH User Management - View',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
 FROM DIGX_CM_TASK WHERE ID='MT_N_RUS';

INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED) VALUES ('MT_N_RUS_HTH','audit','Y');
