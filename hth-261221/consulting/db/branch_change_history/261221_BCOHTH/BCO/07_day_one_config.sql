-- Apply BCO framework preferences, HTH adapters, dispatcher settings and DSP configuration.

-- BM management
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

-- CM certificates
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

-- HTH user profiles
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

-- Account and API access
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

-- API Password Code
INSERT ALL
  INTO DIGX_FW_CONFIG_ALL_B
    (PROP_ID, CATEGORY_ID, PROP_VALUE, FACTORY_SHIPPED_FLAG, PROP_COMMENTS,
     SUMMARY_TEXT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER, EDITABLE,
     CATEGORY_DESCRIPTION)
  VALUES
    ('HTH_API_PASSWORD_CODE_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
     'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiPasswordCodeRepositoryAdapter',
     'N', 'Persists one-time HTH API password setup codes and their approval-driven lifecycle.',
     'HTH API password code repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
     NULL, 1, 'N', NULL)
SELECT 1 FROM DUAL;

INSERT ALL
  INTO DIGX_FW_CONFIG_ALL_O
    (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES
    ('HTH_API_PASSWORD_CODE_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
     'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiPasswordCodeRepositoryAdapter',
     'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE)
SELECT 1 FROM DUAL;

-- Dispatcher country-code preference
INSERT INTO DIGX_CZ_FW_CONFIG_ALL_O
 (PROP_ID,PREFERENCE_NAME,PROP_VALUE,DETERMINANT_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE)
 SELECT 'SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST','DayOneConfig','INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC','OBDX_BU',USER,SYSDATE,USER,SYSDATE FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_CZ_FW_CONFIG_ALL_O WHERE PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU');

UPDATE DIGX_CZ_FW_CONFIG_ALL_O SET PROP_VALUE=NVL(PROP_VALUE,'INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC') || ',HTH_API_SERVICE_SUBMIT_SUCCESS',
 LAST_UPDATED_BY=USER,LAST_UPDATED_DATE=SYSDATE
 WHERE PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
 AND INSTR(',' || REPLACE(UPPER(PROP_VALUE),' ','') || ',', ',HTH_API_SERVICE_SUBMIT_SUCCESS,')=0;

UPDATE DIGX_CZ_FW_CONFIG_ALL_O SET PROP_VALUE=NVL(PROP_VALUE,'INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC') || ',HTH_API_SERVICE_DISABLE_SUCCESS',
 LAST_UPDATED_BY=USER,LAST_UPDATED_DATE=SYSDATE
 WHERE PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
 AND INSTR(',' || REPLACE(UPPER(PROP_VALUE),' ','') || ',', ',HTH_API_SERVICE_DISABLE_SUCCESS,')=0;

UPDATE DIGX_CZ_FW_CONFIG_ALL_O SET PROP_VALUE=NVL(PROP_VALUE,'INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC') || ',HTH_API_SERVICE_EDIT_SUCCESS',
 LAST_UPDATED_BY=USER,LAST_UPDATED_DATE=SYSDATE
 WHERE PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
 AND INSTR(',' || REPLACE(UPPER(PROP_VALUE),' ','') || ',', ',HTH_API_SERVICE_EDIT_SUCCESS,')=0;

-- Certificate high-risk task
UPDATE DIGX_CZ_FW_CONFIG_ALL_O
 SET PROP_VALUE=CASE WHEN TRIM(PROP_VALUE) IS NULL THEN 'PP_N_HTH_CERT_UPL'
 ELSE PROP_VALUE || ',PP_N_HTH_CERT_UPL' END,LAST_UPDATED_BY=USER,LAST_UPDATED_DATE=SYSDATE
 WHERE PROP_ID='SUSPICIOUS_HIGH_RISK_TASK_ID' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
 AND INSTR(',' || REPLACE(PROP_VALUE,' ','') || ',', ',PP_N_HTH_CERT_UPL,')=0;

-- DSP and Code configuration
INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','ENABLED','true',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='ENABLED');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','CODE_CIPHER_KEY',:HTH_CODE_KEY,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='CODE_CIPHER_KEY');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_MIN_LENGTH','8',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_MIN_LENGTH');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_MAX_LENGTH','16',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_MAX_LENGTH');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_NUMERIC_REQUIRED','2',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_NUMERIC_REQUIRED');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_ALPHABET_REQUIRED','1',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_ALPHABET_REQUIRED');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_SPECIAL_ALLOWED','false',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_SPECIAL_ALLOWED');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_SPACES_ALLOWED','false',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_SPACES_ALLOWED');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'DSPApi','DSP','APIC_CLIENT_ID',:DSP_MGMT_CLIENT_ID,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='DSPApi' AND TRANSACTION_TYPE='DSP' AND PROP_ID='APIC_CLIENT_ID');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'DSPApi','DSP','APIC_CLIENT_SECRET',:DSP_MGMT_CLIENT_SECRET,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='DSPApi' AND TRANSACTION_TYPE='DSP' AND PROP_ID='APIC_CLIENT_SECRET');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'DSPApi','DSP','SERVICE_URL',:DSP_MGMT_URL,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='DSPApi' AND TRANSACTION_TYPE='DSP' AND PROP_ID='SERVICE_URL');

INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
 (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
 SELECT 'DSPApi','DSP','CHANNEL','BCO',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
 WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
 WHERE HOST_ID='DSPApi' AND TRANSACTION_TYPE='DSP' AND PROP_ID='CHANNEL');
