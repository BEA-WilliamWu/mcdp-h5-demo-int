
-- 06 / Account and API access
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

INSERT ALL
  INTO DIGX_FW_CONFIG_ALL_B
    (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE,
     CATEGORY_DESCRIPTION)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
     'approval_assembler',
     'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
     'N', 'assembler class for HTH User Access submit approval',
     'assembler class for HTH User Access submit approval', 'system', SYSDATE,
     'system', SYSDATE, 'A', 1, 'N', NULL)
  INTO DIGX_FW_CONFIG_ALL_B
    (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE,
     CATEGORY_DESCRIPTION)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
     'approval_assembler',
     'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
     'N', 'assembler class for HTH User Access edit approval',
     'assembler class for HTH User Access edit approval', 'system', SYSDATE,
     'system', SYSDATE, 'A', 1, 'N', NULL)
  INTO DIGX_FW_CONFIG_ALL_B
    (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE,
     CATEGORY_DESCRIPTION)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
     'approval_assembler',
     'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
     'N', 'assembler class for HTH User Access delete approval',
     'assembler class for HTH User Access delete approval', 'system', SYSDATE,
     'system', SYSDATE, 'A', 1, 'N', NULL)
SELECT 1 FROM DUAL;

INSERT ALL
  INTO DIGX_FW_CONFIG_ALL_O
    (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
     'ApprovalAssemblers',
     'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
     '01', 'system', SYSDATE, 'system', SYSDATE)
  INTO DIGX_FW_CONFIG_ALL_O
    (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
     'ApprovalAssemblers',
     'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
     '01', 'system', SYSDATE, 'system', SYSDATE)
  INTO DIGX_FW_CONFIG_ALL_O
    (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
     'ApprovalAssemblers',
     'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
     '01', 'system', SYSDATE, 'system', SYSDATE)
SELECT 1 FROM DUAL;

MERGE INTO DIGX_FW_CONFIG_ALL_O T
USING (
  SELECT 'TAB_CHANGE_TASK_CODES' PROP_ID,
         'DayOneConfig' PREFERENCE_NAME,
         'OBDX_BU' DETERMINANT_VALUE
    FROM DUAL
) S
ON (T.PROP_ID = S.PROP_ID
    AND T.PREFERENCE_NAME = S.PREFERENCE_NAME
    AND T.DETERMINANT_VALUE = S.DETERMINANT_VALUE)
WHEN MATCHED THEN UPDATE SET
  T.PROP_VALUE =
    CASE
      WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL
        THEN 'UAT_N_HUA_NEW,UAT_N_HUA_EDT,UAT_N_HUA_DEL'
      ELSE T.PROP_VALUE
        || CASE WHEN INSTR(T.PROP_VALUE, 'UAT_N_HUA_NEW') = 0 THEN ',UAT_N_HUA_NEW' ELSE '' END
        || CASE WHEN INSTR(T.PROP_VALUE, 'UAT_N_HUA_EDT') = 0 THEN ',UAT_N_HUA_EDT' ELSE '' END
        || CASE WHEN INSTR(T.PROP_VALUE, 'UAT_N_HUA_DEL') = 0 THEN ',UAT_N_HUA_DEL' ELSE '' END
    END,
  T.LAST_UPDATED_BY = 'system',
  T.LAST_UPDATED_DATE = SYSDATE
WHEN NOT MATCHED THEN INSERT
  (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
VALUES
  (S.PROP_ID, S.PREFERENCE_NAME,
   'UAT_N_HUA_NEW,UAT_N_HUA_EDT,UAT_N_HUA_DEL', S.DETERMINANT_VALUE,
   'system', SYSDATE, 'system', SYSDATE);

MERGE INTO DIGX_FW_CONFIG_ALL_O T
USING (
  SELECT 'CRM_ALLOWED_TASK_CODES' PROP_ID,
         'CRMConfiguration' PREFERENCE_NAME,
         'N' DETERMINANT_VALUE
    FROM DUAL
) S
ON (T.PROP_ID = S.PROP_ID
    AND T.PREFERENCE_NAME = S.PREFERENCE_NAME
    AND T.DETERMINANT_VALUE = S.DETERMINANT_VALUE)
WHEN MATCHED THEN UPDATE SET
  T.PROP_VALUE =
    CASE
      WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL
        THEN 'UAT_N_HUA_NEW~UAT_N_HUA_EDT~UAT_N_HUA_DEL'
      ELSE T.PROP_VALUE
        || CASE WHEN INSTR('~' || T.PROP_VALUE || '~', '~UAT_N_HUA_NEW~') = 0
             THEN '~UAT_N_HUA_NEW' ELSE '' END
        || CASE WHEN INSTR('~' || T.PROP_VALUE || '~', '~UAT_N_HUA_EDT~') = 0
             THEN '~UAT_N_HUA_EDT' ELSE '' END
        || CASE WHEN INSTR('~' || T.PROP_VALUE || '~', '~UAT_N_HUA_DEL~') = 0
             THEN '~UAT_N_HUA_DEL' ELSE '' END
    END,
  T.LAST_UPDATED_BY = 'system',
  T.LAST_UPDATED_DATE = SYSDATE
WHEN NOT MATCHED THEN INSERT
  (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
   CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
VALUES
  (S.PROP_ID, S.PREFERENCE_NAME,
   'UAT_N_HUA_NEW~UAT_N_HUA_EDT~UAT_N_HUA_DEL', S.DETERMINANT_VALUE,
   'system', SYSDATE, 'system', SYSDATE);

INSERT ALL
  INTO DIGX_FW_CONFIG_ALL_B
    (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE,
     CATEGORY_DESCRIPTION)
  VALUES
    ('HTH_USER_ACCESS_ACCOUNT_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
     'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountRepositoryAdapter',
     'N', 'Persists effective HTH user account grants and performs summary/runtime lookups.',
     'HTH user account grant repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
     NULL, 1, 'N', NULL)
  INTO DIGX_FW_CONFIG_ALL_B
    (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE,
     CATEGORY_DESCRIPTION)
  VALUES
    ('HTH_USER_ACCESS_ACCOUNT_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
     'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountApiRepositoryAdapter',
     'N', 'Persists effective API grants under an HTH user account grant.',
     'HTH account API grant repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
     NULL, 1, 'N', NULL)
SELECT 1 FROM DUAL;

INSERT ALL
  INTO DIGX_FW_CONFIG_ALL_O
    (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES
    ('HTH_USER_ACCESS_ACCOUNT_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
     'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountRepositoryAdapter',
     'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE)
  INTO DIGX_FW_CONFIG_ALL_O
    (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES
    ('HTH_USER_ACCESS_ACCOUNT_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
     'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountApiRepositoryAdapter',
     'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE)
SELECT 1 FROM DUAL;

INSERT ALL
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_001', 'The HTH user profile or CloseID is not available.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_001', '找不到 HTH 用户资料或 CloseID。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_001', '找不到 HTH 用戶資料或 CloseID。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_002', 'Host to Host API Channel is not enabled for this company.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_002', '此公司尚未启用 Host to Host API Channel。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_002', '此公司尚未啟用 Host to Host API Channel。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_003', 'The related or associated company context is invalid.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_003', '关联公司上下文无效。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_003', '關聯公司上下文無效。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_004', 'Only Current and Savings or Time Deposit accounts are supported.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_004', '只支持活期及储蓄账户或定期存款账户。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_004', '只支援活期及儲蓄賬戶或定期存款賬戶。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_005', 'The account is not eligible for the selected company.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_005', '此账户不属于所选公司或不可维护。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_005', '此賬戶不屬於所選公司或不可維護。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_006', 'The API is inactive or is not enabled for the selected company.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_006', '此 API 已停用或所选公司尚未启用。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_006', '此 API 已停用或所選公司尚未啟用。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_007', 'This HTH user access was updated by another user. Refresh and try again.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_007', '此 HTH 用户权限已被其他用户更新，请刷新后重试。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_007', '此 HTH 用戶權限已被其他用戶更新，請重新整理後再試。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_008', 'A pending request already exists for this HTH user access.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_008', '此 HTH 用户权限已有待审批请求。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_008', '此 HTH 用戶權限已有待審批請求。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_009', 'Select at least one account and one API service.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_009', '请至少选择一个账户和一项 API 服务。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_009', '請至少選擇一個賬戶和一項 API 服務。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_010', 'This operation is not allowed in the current state.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_010', '当前状态不允许执行此操作。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_010', '目前狀態不允許執行此操作。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_011', 'The effective HTH user access data is inconsistent.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_011', 'HTH 用户权限数据不一致，请联系系统管理员。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_011', 'HTH 用戶權限資料不一致，請聯絡系統管理員。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_012', 'An account was closed or became inactive while the request was pending.',
     'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_012', '审批期间有账户已关闭或停用。',
     'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
  INTO DIGX_FW_ERROR_MESSAGES
    (ERROR_CODE, ERROR_MESSAGE, USER_LOCALE, FACTORY_SHIPPED_FLAG,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS_FLAG, OBJECT_VERSION_NUMBER)
  VALUES
    ('DIGX_CZ_HTH_UA_012', '審批期間有賬戶已關閉或停用。',
     'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1)
SELECT 1 FROM DUAL;
