-- 261221 | BCO | connect as the BCO owner | 07 notification
-- Dedicated connection. Run the entire file as a script. Stop the job on error.
-- Restricted after preparation. Do not echo, trace, publish or commit filled copies.
SET ECHO OFF
SET VERIFY OFF
SET DEFINE OFF
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
DECLARE
  v_ok NUMBER;
  v_stage VARCHAR2(140) := 'prerequisites';
  v_count NUMBER;
  v_phase VARCHAR2(30);

  v_tables SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'DIGX_FW_CONFIG_ADAPTER_PROP_B', 'DIGX_AZ_ENTGROUP_ENT_MAPPING', 'DIGX_AZ_ENTITLEMENT',
    'DIGX_AZ_POLICY_ENT_MAP', 'DIGX_AZ_RESOURCE', 'DIGX_AZ_RESOURCE_ACTION',
    'DIGX_CM_RESOURCE_TASK_REL', 'DIGX_CM_TASK', 'DIGX_CM_TASK_ASPECTS',
    'DIGX_AU_MAPPING', 'DIGX_AU_MAPPING_PARAM', 'DIGX_CZ_FW_CONFIG_ALL_O',
    'DIGX_FW_CONFIG_ALL_B', 'DIGX_FW_CONFIG_ALL_O', 'DIGX_FW_ERROR_MESSAGES',
    'DIGX_EP_ACT_B', 'DIGX_EP_ACT_EVT_ACN_B', 'DIGX_EP_ACT_EVT_B',
    'DIGX_EP_EVT_REC_B', 'DIGX_EP_MSG_SRC_B', 'DIGX_EP_MSG_TMPL_B',
    'DIGX_MD_SERVICE_ATTR', 'DIGX_PM_EVENT_ALL_B');
  v_ends SYS.ODCINUMBERLIST := SYS.ODCINUMBERLIST(1,9,11,14,15,23);
  v_steps SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(    '02_adapter_config', '03_menu_and_policy', '04_authentication',
    '05_day_one_config', '06_error_messages', '07_notification');
  v_objects NUMBER;
  v_version NUMBER;
  v_last NUMBER := 1;
  v_added NUMBER := 0;
  v_backups NUMBER := 0;
  -- Oracle can advance the whole block SCN when a UI switch changes. Compare the three
  -- configuration rows directly. Only the Y/N values of the two switches may differ.

  TYPE flags IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;
  v_cert_exists flags;

  PROCEDURE require_ok(p_ok BOOLEAN, p_message VARCHAR2) IS
  BEGIN
    IF NOT p_ok OR p_ok IS NULL THEN
      RAISE_APPLICATION_ERROR(-20621,'HTH 261221 / '||v_stage||' / '||p_message);
    END IF;
  END;
  FUNCTION scalar_count(p_stmt VARCHAR2) RETURN NUMBER IS
    v_result NUMBER;
  BEGIN
    EXECUTE IMMEDIATE p_stmt INTO v_result;
    RETURN v_result;
  END;

  PROCEDURE check_settings IS
  BEGIN
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_CZCFG b
        JOIN DIGX_CZ_FW_CONFIG_ALL_O c ON c.ROWID=CHARTOROWID(b.RID)
       WHERE c.PROP_ID=b.PROP_ID AND c.PREFERENCE_NAME=b.PREFERENCE_NAME
         AND c.DETERMINANT_VALUE=b.DETERMINANT_VALUE
         AND DECODE(c.LAST_UPDATED_BY,b.INSTALLED_BY,1,0)=1
         AND DECODE(c.LAST_UPDATED_DATE,b.INSTALLED_DATE,1,0)=1
         AND ((c.PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
                AND c.PROP_VALUE IN ('Y','N'))
           OR (c.PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST'
                AND c.PROP_VALUE=b.INSTALLED_VALUE))!')=3
      AND scalar_count(q'!SELECT COUNT(*) FROM DIGX_CZ_FW_CONFIG_ALL_O
        WHERE PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
          AND PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING',
            'SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST')!')=3,
      'Changed or missing DayOneConfig rows');
  END;
  PROCEDURE inspect_journal(p_check_rows BOOLEAN) IS
    n NUMBER;
    touched NUMBER := 0;
    cutoff NUMBER;
    t VARCHAR2(30);
    backup VARCHAR2(30);
  BEGIN
    v_stage := 'BCO recovery journal';
    require_ok(USER=SYS_CONTEXT('USERENV','CURRENT_SCHEMA'),'Use the BCO owner directly');
    v_version := scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3'!');
    require_ok(v_version=1,'Older or incomplete installation. Stop and restore the approved baseline before a new install');
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SCOPE' AND ITEM='BCO'!')=1
      AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE IN ('SCOPE','INSTALLER','BEFORE')!')=2,
      'Wrong or incomplete BCO scope');
    require_ok(scalar_count(q'!SELECT COUNT(DISTINCT j.ITEM) FROM HTH261221_FB_LOG j
      JOIN USER_OBJECTS o ON o.OBJECT_ID=j.OBJ_ID AND o.OBJECT_NAME=j.ITEM AND o.OBJECT_TYPE='TABLE'
      WHERE j.REC_TYPE='OWN_AUX' AND j.ITEM IN ('HTH261221_FB_LOG','HTH261221_FB_CFG',
      'HTH261221_FB_CZCFG','HTH261221_FB_TASK')!')=4,'Missing or replaced recovery table');
    EXECUTE IMMEDIATE q'!SELECT ITEM FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE'!' INTO v_phase;
    v_last := 1+scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='STEP'!');
    require_ok(v_last<=v_steps.COUNT+1 AND
      ((v_last=1 AND v_phase='HTH261221:DDL') OR
       (v_last BETWEEN 2 AND v_steps.COUNT AND v_phase='HTH261221:PARTIAL') OR
       (v_last=v_steps.COUNT+1 AND v_phase='HTH261221:APPLIED')),'Unexpected release phase');
    FOR i IN 1..v_last-1 LOOP
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='STEP' AND ITEM=:k!'
        INTO n USING v_steps(i);
      require_ok(n=1,'Missing step '||v_steps(i));
      touched := v_ends(i);
    END LOOP;
    v_added := scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED'!');
    v_backups := scalar_count('SELECT (SELECT COUNT(*) FROM HTH261221_FB_CFG)+
      (SELECT COUNT(*) FROM HTH261221_FB_CZCFG)+(SELECT COUNT(*) FROM HTH261221_FB_TASK) FROM DUAL');
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED'!')=touched
      AND scalar_count(q'!SELECT NVL(SUM(OBJ_ID),0) FROM HTH261221_FB_LOG WHERE REC_TYPE IN ('STEP','BM_ACCESS')!')=v_added
      AND scalar_count(q'!SELECT NVL(SUM(DATA_ID),0) FROM HTH261221_FB_LOG WHERE REC_TYPE='STEP'!')=v_backups
      AND scalar_count(q'!SELECT COUNT(*) FROM (SELECT DISTINCT ITEM,RID FROM HTH261221_FB_LOG
        WHERE REC_TYPE='ADDED' AND RID IS NOT NULL AND ITEM IN
        (SELECT ITEM FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED'))!')=v_added,'Incomplete recovery inventory');
    FOR i IN 1..touched LOOP
      t := v_tables(i);
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG j JOIN USER_OBJECTS o
        ON o.OBJECT_ID=j.OBJ_ID AND o.OBJECT_NAME=j.ITEM AND o.OBJECT_TYPE='TABLE'
        AND NVL(o.DATA_OBJECT_ID,-1)=NVL(j.DATA_ID,-1) WHERE j.REC_TYPE='SHARED' AND j.ITEM=:t!'
        INTO n USING t;
      require_ok(n=1,'Missing, moved or replaced '||t);
      IF p_check_rows AND t='DIGX_CZ_FW_CONFIG_ALL_O' THEN
        check_settings;
      ELSIF p_check_rows THEN
        EXECUTE IMMEDIATE q'!SELECT MAX(ORA_ROWSCN) FROM HTH261221_FB_LOG
          WHERE REC_TYPE IN ('SHARED','BM_ACCESS') AND ITEM=:t!' INTO cutoff USING t;
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM HTH261221_FB_LOG j WHERE j.REC_TYPE=''ADDED'' AND j.ITEM=:t '
          ||'AND NOT EXISTS (SELECT 1 FROM '||t||' s WHERE s.ROWID=CHARTOROWID(j.RID) AND s.ORA_ROWSCN<=:cut)'
          INTO n USING t,cutoff;
        require_ok(n=0,'Missing or modified release row in '||t);
        backup := CASE t WHEN 'DIGX_FW_CONFIG_ALL_O' THEN 'HTH261221_FB_CFG'
                         WHEN 'DIGX_CM_TASK' THEN 'HTH261221_FB_TASK' END;
        IF backup IS NOT NULL THEN
          EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM '||backup||' j WHERE NOT EXISTS (SELECT 1 FROM '
            ||t||' s WHERE s.ROWID=CHARTOROWID(j.RID) AND s.ORA_ROWSCN<=:cut)'
            INTO n USING cutoff;
          require_ok(n=0,'Changed original row in '||t);
        END IF;
      END IF;
    END LOOP;
  END;

  PROCEDURE check_certificate(p_required BOOLEAN) IS
    v_total NUMBER;
    v_match NUMBER;
    PROCEDURE compare_key(p_index NUMBER,p_code VARCHAR2) IS
    BEGIN
      require_ok((v_total=0 AND NOT p_required) OR (v_total=1 AND v_match=1),
        'Missing or conflicting certificate '||p_code);
      v_cert_exists(p_index) := v_total=1;
    END;
  BEGIN
    SELECT COUNT(*),COUNT(CASE WHEN NAME='Host to Host Certificate Management - Upload' AND PARENT_ID='AH_MN' AND EXECUTABLE='Y' AND TASK_TYPE='MAINTENANCE' AND MODULE_TYPE='BO' THEN 1 END)
      INTO v_total,v_match FROM DIGX_CM_TASK WHERE ID='PP_N_HTH_CERT_UPL';
    compare_key(0,'task');
    SELECT COUNT(*),COUNT(CASE WHEN ENABLED='Y' THEN 1 END)
      INTO v_total,v_match FROM DIGX_CM_TASK_ASPECTS WHERE TASK_ID='PP_N_HTH_CERT_UPL' AND ASPECT='approval';
    compare_key(1,'approval');
    SELECT COUNT(*),COUNT(CASE WHEN ENABLED='Y' THEN 1 END)
      INTO v_total,v_match FROM DIGX_CM_TASK_ASPECTS WHERE TASK_ID='PP_N_HTH_CERT_UPL' AND ASPECT='audit';
    compare_key(2,'audit');
    SELECT COUNT(*),COUNT(CASE WHEN ENABLED='Y' THEN 1 END)
      INTO v_total,v_match FROM DIGX_CM_TASK_ASPECTS WHERE TASK_ID='PP_N_HTH_CERT_UPL' AND ASPECT='blackout';
    compare_key(3,'blackout');
    SELECT COUNT(*),COUNT(CASE WHEN ENABLED='Y' THEN 1 END)
      INTO v_total,v_match FROM DIGX_CM_TASK_ASPECTS WHERE TASK_ID='PP_N_HTH_CERT_UPL' AND ASPECT='2fa';
    compare_key(4,'2fa');
    SELECT COUNT(*),COUNT(CASE WHEN TASK_ID='PP_N_HTH_CERT_UPL' THEN 1 END)
      INTO v_total,v_match FROM DIGX_CM_RESOURCE_TASK_REL WHERE RESOURCE_NAME='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit';
    compare_key(5,'submit resource');
    SELECT COUNT(*),COUNT(CASE WHEN PROP_VALUE='com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostCertificateApprovalAssembler' AND OBJECT_STATUS='A' AND FACTORY_SHIPPED_FLAG='N' AND EDITABLE='N' THEN 1 END)
      INTO v_total,v_match FROM DIGX_FW_CONFIG_ALL_B WHERE PROP_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit' AND CATEGORY_ID='approval_assembler';
    compare_key(6,'base assembler');
    SELECT COUNT(*),COUNT(CASE WHEN PROP_VALUE='com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostCertificateApprovalAssembler' THEN 1 END)
      INTO v_total,v_match FROM DIGX_FW_CONFIG_ALL_O WHERE PROP_ID='com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit' AND PREFERENCE_NAME='ApprovalAssemblers' AND DETERMINANT_VALUE='01';
    compare_key(7,'override assembler');
  END;

  PROCEDURE verify_business IS
    v_total NUMBER;
    v_matched NUMBER;
  BEGIN
    v_stage := 'BCO verification';
    check_certificate(TRUE);
    -- Verify BCO step 03
    SELECT COUNT(*),COUNT(DISTINCT ID) INTO v_total,v_matched FROM DIGX_CM_TASK WHERE ID IN (
      'PP_N_HTH_ENB','PP_N_HTH_EDT','PP_N_HTH_DIS','PP_N_HTH_CERT_UPL',
      'UAT_N_HUA_NEW','UAT_N_HUA_EDT','UAT_N_HUA_DEL','UAT_N_HAP_GEN','UAT_N_HAP_REGEN',
      'UAT_N_HAP_RVL','CM_N_HAP_SETUP','CM_N_HAP_RESET','MT_N_CUS_HTH','MT_N_UUS_HTH','MT_N_RUS_HTH');
    require_ok(v_total=15 AND v_matched=15,'Missing or duplicate HTH task');
    -- Verify BCO step 04
    SELECT COUNT(DISTINCT m.TASK_ID) INTO v_total FROM DIGX_AU_MAPPING m
      JOIN DIGX_AU_MAPPING_PARAM p ON m.ID=p.MAP_ID
      WHERE m.TASK_ID IN ('UAT_N_HUA_NEW','UAT_N_HUA_EDT','UAT_N_HUA_DEL','PP_N_HTH_CERT_UPL');
    require_ok(v_total=4,'Authentication mappings');
    -- Verify BCO step 05
    SELECT COUNT(*) INTO v_total FROM DIGX_CZ_FW_CONFIG_ALL_O WHERE PREFERENCE_NAME='DayOneConfig'
      AND DETERMINANT_VALUE='OBDX_BU' AND PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST'
      AND INSTR(','||REPLACE(UPPER(PROP_VALUE),' ','')||',',',HTH_API_SERVICE_SUBMIT_SUCCESS,')>0
      AND INSTR(','||REPLACE(UPPER(PROP_VALUE),' ','')||',',',HTH_API_SERVICE_DISABLE_SUCCESS,')>0
      AND INSTR(','||REPLACE(UPPER(PROP_VALUE),' ','')||',',',HTH_API_SERVICE_EDIT_SUCCESS,')>0;
    require_ok(v_total=1,'SMS dispatcher configuration');
    -- Verify BCO step 07
    SELECT COUNT(DISTINCT r.COD_EVENT_ID) INTO v_total FROM DIGX_EP_EVT_REC_B r
      JOIN DIGX_EP_MSG_TMPL_B t ON t.COD_TMPL_ID=r.COD_MSG_TMPL_ID AND t.DESTINATION_TYPE=r.TXT_DEST_TYP
      AND t.OBJECT_STATUS='A' AND t.DETERMINANT_VALUE='OBDX_BU'
      WHERE r.LOCALE='en' AND r.COD_EVENT_ID IN (
        'HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',
        'HTH_API_PASSWORD_RESET_SUCCESS','HTH_API_PASSWORD_SETUP_SUCCESS','HTH_API_SERVICE_SUBMIT_SUCCESS',
        'HTH_API_SERVICE_DISABLE_SUCCESS','HTH_API_SERVICE_EDIT_SUCCESS',
        'HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH_USER_ACCOUNT_ACCESS_UPDATE');
    require_ok(v_total=9,'Notification routes or templates');
    -- Verify BCO step 06
    SELECT COUNT(*) INTO v_total FROM (
      SELECT ERROR_CODE,USER_LOCALE FROM DIGX_FW_ERROR_MESSAGES
      WHERE ERROR_CODE IN (    'DIGX_CZ_HTH_API_PASSWORD_001', 'DIGX_CZ_HTH_API_PASSWORD_002', 'DIGX_CZ_HTH_API_PASSWORD_003',
    'DIGX_CZ_HTH_API_PASSWORD_004', 'DIGX_CZ_HTH_API_PASSWORD_005', 'DIGX_CZ_HTH_API_PASSWORD_006',
    'DIGX_CZ_HTH_API_PASSWORD_007', 'DIGX_CZ_HTH_API_PASSWORD_008', 'DIGX_CZ_HTH_API_PASSWORD_009',
    'DIGX_CZ_HTH_API_PASSWORD_010', 'DIGX_CZ_HTH_CERT_001', 'DIGX_CZ_HTH_CERT_002',
    'DIGX_CZ_HTH_CERT_003', 'DIGX_CZ_HTH_CERT_004', 'DIGX_CZ_HTH_CERT_005',
    'DIGX_CZ_HTH_CERT_006', 'DIGX_CZ_HTH_CERT_007', 'DIGX_CZ_HTH_CERT_008',
    'DIGX_CZ_HTH_CERT_009', 'DIGX_CZ_HTH_CERT_010', 'DIGX_CZ_HTH_CERT_011',
    'DIGX_CZ_HTH_CERT_012', 'DIGX_CZ_HTH_CERT_013', 'DIGX_CZ_HTH_CERT_014',
    'DIGX_CZ_HTH_CERT_015', 'DIGX_CZ_HTH_CERT_016', 'DIGX_CZ_HTH_CERT_017',
    'DIGX_CZ_HTH_CERT_018', 'DIGX_CZ_HTH_CERT_019', 'DIGX_CZ_HTH_CERT_020',
    'DIGX_CZ_HTH_CERT_021', 'DIGX_CZ_HTH_PW_001', 'DIGX_CZ_HTH_PW_002',
    'DIGX_CZ_HTH_PW_003', 'DIGX_CZ_HTH_PW_004', 'DIGX_CZ_HTH_PW_005',
    'DIGX_CZ_HTH_PW_006', 'DIGX_CZ_HTH_PW_007', 'DIGX_CZ_HTH_PW_008',
    'DIGX_CZ_HTH_PW_009', 'DIGX_CZ_HTH_UA_001', 'DIGX_CZ_HTH_UA_002',
    'DIGX_CZ_HTH_UA_003', 'DIGX_CZ_HTH_UA_004', 'DIGX_CZ_HTH_UA_005',
    'DIGX_CZ_HTH_UA_006', 'DIGX_CZ_HTH_UA_007', 'DIGX_CZ_HTH_UA_008',
    'DIGX_CZ_HTH_UA_009', 'DIGX_CZ_HTH_UA_010', 'DIGX_CZ_HTH_UA_011',
    'DIGX_CZ_HTH_UA_012')
        AND USER_LOCALE IN ('en','zh-hans-cn','zh-hant')
      GROUP BY ERROR_CODE,USER_LOCALE HAVING COUNT(*)=1);
    require_ok(v_total=156,'Missing or duplicate translated error messages');
  END;

BEGIN
  LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT;
  inspect_journal(TRUE);
  require_ok(v_last>=6,'Run BCO files in numerical order from 01');

  IF v_last>=7 THEN
  verify_business;
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_07|ALREADY_APPLIED');
    RETURN;
  END IF;

  -- Record only this file's changes, in the same transaction as its completion marker.
  v_stage := '07_notification snapshot';
  LOCK TABLE DIGX_EP_ACT_B,
    DIGX_EP_ACT_EVT_ACN_B,
    DIGX_EP_ACT_EVT_B,
    DIGX_EP_EVT_REC_B,
    DIGX_EP_MSG_SRC_B,
    DIGX_EP_MSG_TMPL_B,
    DIGX_MD_SERVICE_ATTR,
    DIGX_PM_EVENT_ALL_B IN EXCLUSIVE MODE NOWAIT;
  FOR i IN 16..23 LOOP
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID) '
      ||'SELECT ''BEFORE'', :t, ROWIDTOCHAR(ROWID) FROM '||v_tables(i) USING v_tables(i);
  END LOOP;


  -- Begin business SQL
  v_stage := '07 statement 1';
  INSERT INTO DIGX_EP_ACT_B
   (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HostToHostManagement.submit','HTH company submit notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
  v_stage := '07 statement 2';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_API_SERVICE_SUBMIT_SUCCESS','HTH company submit notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 3';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','HTH company submit notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 4';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','N',NULL,'0','N','1','HTH company submit notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 5';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_ENABLE_EMAIL_en','EMAIL','HTH1288_ENABLE_EMAIL_en','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');
  v_stage := '07 statement 6';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 7';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_ENABLE_SMS_en','SMS','HTH1288_ENABLE_SMS_en','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('Your company''s BEA H2H API service has been activated. Please complete the required setup and configuration in accordance with the Bank''s setup guidance. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 8';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 9';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_ENABLE_EMAIL_zh-hant','EMAIL','HTH1288_ENABLE_EMAIL_zh-hant','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');
  v_stage := '07 statement 10';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 11';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_ENABLE_SMS_zh-hant','SMS','HTH1288_ENABLE_SMS_zh-hant','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務已啟用。請根據本行提供的設定指引完成所需設定及配置程序。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 12';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 13';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_ENABLE_EMAIL_zh-hans-cn','EMAIL','HTH1288_ENABLE_EMAIL_zh-hans-cn','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');
  v_stage := '07 statement 14';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 15';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_ENABLE_SMS_zh-hans-cn','SMS','HTH1288_ENABLE_SMS_zh-hans-cn','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务已启用。请根据本行提供的设置指引完成所需设置及配置程序。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 16';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 17';
  INSERT INTO DIGX_EP_ACT_B
   (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HostToHostManagement.disable','HTH company disable notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
  v_stage := '07 statement 18';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_API_SERVICE_DISABLE_SUCCESS','HTH company disable notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 19';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','HTH company disable notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 20';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','N',NULL,'0','N','1','HTH company disable notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 21';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_DISABLE_EMAIL_en','EMAIL','HTH1288_DISABLE_EMAIL_en','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');
  v_stage := '07 statement 22';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 23';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_DISABLE_SMS_en','SMS','HTH1288_DISABLE_SMS_en','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('Your company''s BEA H2H API service has been deactivated. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 24';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 25';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_DISABLE_EMAIL_zh-hant','EMAIL','HTH1288_DISABLE_EMAIL_zh-hant','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');
  v_stage := '07 statement 26';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 27';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_DISABLE_SMS_zh-hant','SMS','HTH1288_DISABLE_SMS_zh-hant','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務已停用。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 28';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 29';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_DISABLE_EMAIL_zh-hans-cn','EMAIL','HTH1288_DISABLE_EMAIL_zh-hans-cn','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');
  v_stage := '07 statement 30';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 31';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_DISABLE_SMS_zh-hans-cn','SMS','HTH1288_DISABLE_SMS_zh-hans-cn','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务已停用。详情请参阅电邮。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 32';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 33';
  INSERT INTO DIGX_EP_ACT_B
   (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HostToHostManagement.edit','HTH company edit notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
  v_stage := '07 statement 34';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_API_SERVICE_EDIT_SUCCESS','HTH company edit notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 35';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','HTH company edit notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 36';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','N',NULL,'0','N','1','HTH company edit notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 37';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_EDIT_EMAIL_en','EMAIL','HTH1288_EDIT_EMAIL_en','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');
  v_stage := '07 statement 38';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 39';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_EDIT_SMS_en','SMS','HTH1288_EDIT_SMS_en','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('Your company''s BEA H2H API service configuration has been updated. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 40';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 41';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_EDIT_EMAIL_zh-hant','EMAIL','HTH1288_EDIT_EMAIL_zh-hant','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');
  v_stage := '07 statement 42';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 43';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_EDIT_SMS_zh-hant','SMS','HTH1288_EDIT_SMS_zh-hant','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務設定已更新。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 44';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 45';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_EDIT_EMAIL_zh-hans-cn','EMAIL','HTH1288_EDIT_EMAIL_zh-hans-cn','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');
  v_stage := '07 statement 46';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 47';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH1288_EDIT_SMS_zh-hans-cn','SMS','HTH1288_EDIT_SMS_zh-hans-cn','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务设置已更新。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 48';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 49';
  INSERT INTO DIGX_EP_ACT_B
   (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HostToHostApiPassword.setup','HTH API Password setup user notification','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
  v_stage := '07 statement 50';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_API_PASSWORD_SETUP_SUCCESS','HTH API Password setup user notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 51';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','HTH API Password setup user notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 52';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','N',NULL,'0','N','1','HTH API Password setup user notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 53';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_SETUP_USER_EMAIL_en','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_en','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
  v_stage := '07 statement 54';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 55';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_SETUP_USER_SMS_en','SMS','HTH_API_PWD_SETUP_USER_SMS_en','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('Your company has successfully set up a BEA H2H API password. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 56';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 57';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
  v_stage := '07 statement 58';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 59';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_SETUP_USER_SMS_zh-Hant','SMS','HTH_API_PWD_SETUP_USER_SMS_zh-Hant','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('貴公司已成功設定東亞銀行H2H API密碼。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 60';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_zh-Hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 61';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
  v_stage := '07 statement 62';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 63';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','SMS','HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('贵公司已成功设置东亚银行H2H API密码。如欲了解更多详情，请登陆你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 64';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 65';
  INSERT INTO DIGX_EP_ACT_B
   (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HostToHostApiPassword.reset','HTH API Password reset user notification','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
  v_stage := '07 statement 66';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_API_PASSWORD_RESET_SUCCESS','HTH API Password reset user notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 67';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','HTH API Password reset user notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 68';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','N',NULL,'0','N','1','HTH API Password reset user notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 69';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_RESET_USER_EMAIL_en','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_en','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
  v_stage := '07 statement 70';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 71';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_RESET_USER_SMS_en','SMS','HTH_API_PWD_RESET_USER_SMS_en','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('Your company has successfully set up a BEA H2H API password. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 72';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 73';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
  v_stage := '07 statement 74';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 75';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_RESET_USER_SMS_zh-Hant','SMS','HTH_API_PWD_RESET_USER_SMS_zh-Hant','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('貴公司已成功設定東亞銀行H2H API密碼。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 76';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_zh-Hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 77';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
  v_stage := '07 statement 78';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 79';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','SMS','HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('贵公司已成功设置东亚银行H2H API密码。如欲了解更多详情，请登陆你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
  v_stage := '07 statement 80';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 81';
  INSERT INTO DIGX_EP_ACT_B
   (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HostToHostApiPassword.activateOnUserApproval','HTH API Password Code approval USER email','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
  v_stage := '07 statement 82';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','HTH API Password Code approval USER email',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 83';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','HTH API Password Code approval USER email','OTHER','ONLINE','CZ');
  v_stage := '07 statement 84';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','N',NULL,'0','N','1','HTH API Password Code approval USER email',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 85';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_CODE_USER_EMAIL_en','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_en','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p> <p> 4. ' ||
        '於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
  v_stage := '07 statement 86';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 87';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p' ||
        '> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
  v_stage := '07 statement 88';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 89';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p' ||
        '> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
  v_stage := '07 statement 90';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 91';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','HTH API Password Code approval COMPANY email',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 92';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','HTH API Password Code approval COMPANY email','OTHER','ONLINE','CZ');
  v_stage := '07 statement 93';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','N',NULL,'0','N','1','HTH API Password Code approval COMPANY email',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 94';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_CODE_COMPANY_EMAIL_en','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_en','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p> ' ||
        '<p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
  v_stage := '07 statement 95';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 96';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p' ||
        '><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
  v_stage := '07 statement 97';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 98';
  INSERT INTO DIGX_EP_MSG_TMPL_B
   (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
   VALUES ('HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行' ||
        '。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
  v_stage := '07 statement 99';
  INSERT INTO DIGX_EP_EVT_REC_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
  v_stage := '07 statement 100';
  INSERT INTO DIGX_EP_ACT_B
   (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HostToHostUserAccess.submit','HTH user accounts and service access notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
  v_stage := '07 statement 101';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 102';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 103';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 104';
  INSERT INTO DIGX_PM_EVENT_ALL_B
   (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
   VALUES ('HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
  v_stage := '07 statement 105';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 106';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 107';
  INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
   R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
   FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='EMAIL';
  v_stage := '07 statement 108';
  INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
   R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
   FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='SMS';
  v_stage := '07 statement 109';
  INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
   R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
   FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL';
  v_stage := '07 statement 110';
  INSERT INTO DIGX_MD_SERVICE_ATTR (COD_SERVICE_ATTR_ID,TYP_DATA_AVAIL,TYP_DATA_SRC,COD_ATTR_ID,COD_SERVICE_ID,PARAMETER_NAME,REF_ENT_DEFN_ID,KEY_SERVICE_ATTR_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,REF_FIELD_DEFN_ID)
   SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,M.TYP_DATA_AVAIL,M.TYP_DATA_SRC,M.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
   M.PARAMETER_NAME,M.REF_ENT_DEFN_ID,M.KEY_SERVICE_ATTR_ID,USER,SYSDATE,USER,SYSDATE,1,M.OBJECT_STATUS,M.REF_FIELD_DEFN_ID
   FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
   JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
   JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID;
  v_stage := '07 statement 111';
  INSERT INTO DIGX_EP_MSG_SRC_B (COD_MESS_TMPL_ID,COD_ATTR_ID,COD_ACT_ID,COD_SERVICE_ATTR_ID,DETERMINANT_VALUE)
   SELECT DISTINCT R.TEMPLATE_ID,S.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,'OBDX_BU'
   FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
   JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
   JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID;
  v_stage := '07 statement 112';
  INSERT INTO DIGX_EP_ACT_B
   (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HostToHostUserAccess.edit','HTH user accounts and service access notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
  v_stage := '07 statement 113';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 114';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 115';
  INSERT INTO DIGX_EP_ACT_EVT_B
   (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification','OTHER','ONLINE','CZ');
  v_stage := '07 statement 116';
  INSERT INTO DIGX_EP_ACT_EVT_ACN_B
   (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
   VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
  v_stage := '07 statement 117';
  INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
   R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
   FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='EMAIL';
  v_stage := '07 statement 118';
  INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
   R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
   FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='SMS';
  v_stage := '07 statement 119';
  INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
   SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
   R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
   FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL';
  v_stage := '07 statement 120';
  INSERT INTO DIGX_MD_SERVICE_ATTR (COD_SERVICE_ATTR_ID,TYP_DATA_AVAIL,TYP_DATA_SRC,COD_ATTR_ID,COD_SERVICE_ID,PARAMETER_NAME,REF_ENT_DEFN_ID,KEY_SERVICE_ATTR_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,REF_FIELD_DEFN_ID)
   SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,M.TYP_DATA_AVAIL,M.TYP_DATA_SRC,M.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
   M.PARAMETER_NAME,M.REF_ENT_DEFN_ID,M.KEY_SERVICE_ATTR_ID,USER,SYSDATE,USER,SYSDATE,1,M.OBJECT_STATUS,M.REF_FIELD_DEFN_ID
   FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
   JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
   JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID;
  v_stage := '07 statement 121';
  INSERT INTO DIGX_EP_MSG_SRC_B (COD_MESS_TMPL_ID,COD_ATTR_ID,COD_ACT_ID,COD_SERVICE_ATTR_ID,DETERMINANT_VALUE)
   SELECT DISTINCT R.TEMPLATE_ID,S.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,'OBDX_BU'
   FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
   JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
   JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID;
  -- End business SQL

  v_stage := '07_notification verification';
  verify_business;
  FOR i IN 16..23 LOOP
    INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,OBJ_ID,DATA_ID)
      SELECT 'SHARED',o.OBJECT_NAME,o.OBJECT_ID,o.DATA_OBJECT_ID
      FROM USER_OBJECTS o JOIN USER_TABLES t ON t.TABLE_NAME=o.OBJECT_NAME
      WHERE o.OBJECT_TYPE='TABLE' AND t.IOT_TYPE IS NULL AND t.PARTITIONED='NO'
        AND t.TABLE_NAME=v_tables(i);
    require_ok(SQL%ROWCOUNT=1,'Unexpected table '||v_tables(i));
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID) '
      ||'SELECT ''ADDED'', :t, ROWIDTOCHAR(s.ROWID) FROM '||v_tables(i)||' s '
      ||'WHERE NOT EXISTS (SELECT 1 FROM HTH261221_FB_LOG j WHERE j.REC_TYPE=''BEFORE'' '
      ||'AND j.ITEM=:k AND j.RID=ROWIDTOCHAR(s.ROWID))' USING v_tables(i),v_tables(i);
  END LOOP;
  DELETE FROM HTH261221_FB_LOG WHERE REC_TYPE='BEFORE';
  INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,OBJ_ID,DATA_ID)
    SELECT 'STEP','07_notification',
      (SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED')-v_added,
      (SELECT COUNT(*) FROM HTH261221_FB_CFG)+(SELECT COUNT(*) FROM HTH261221_FB_CZCFG)
        +(SELECT COUNT(*) FROM HTH261221_FB_TASK)-v_backups FROM DUAL;
  UPDATE HTH261221_FB_LOG SET ITEM='HTH261221:APPLIED' WHERE REC_TYPE='RELEASE';
  require_ok(SQL%ROWCOUNT=1,'Missing BCO release marker');
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_07|APPLIED');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20622,'HTH 261221 BCO stopped at '||v_stage||'. See original error.',TRUE);
END;
/
