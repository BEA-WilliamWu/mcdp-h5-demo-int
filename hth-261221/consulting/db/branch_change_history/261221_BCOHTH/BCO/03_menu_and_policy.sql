-- 261221 | BCO | connect as the BCO owner | 03 menu and policy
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


  PROCEDURE verify_step IS
    v_total NUMBER;
    v_matched NUMBER;
  BEGIN
    SELECT COUNT(*),COUNT(DISTINCT ID) INTO v_total,v_matched FROM DIGX_CM_TASK WHERE ID IN (
      'PP_N_HTH_ENB','PP_N_HTH_EDT','PP_N_HTH_DIS','PP_N_HTH_CERT_UPL',
      'UAT_N_HUA_NEW','UAT_N_HUA_EDT','UAT_N_HUA_DEL','UAT_N_HAP_GEN','UAT_N_HAP_REGEN',
      'UAT_N_HAP_RVL','CM_N_HAP_SETUP','CM_N_HAP_RESET','MT_N_CUS_HTH','MT_N_UUS_HTH','MT_N_RUS_HTH');
    require_ok(v_total=15 AND v_matched=15,'Missing or duplicate HTH task');
  END;
BEGIN
  LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT;
  inspect_journal(TRUE);
  require_ok(v_last>=2,'Run BCO files in numerical order from 01');

  IF v_last>=3 THEN
  verify_step;
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_03|ALREADY_APPLIED');
    RETURN;
  END IF;

  -- Record only this file's changes, in the same transaction as its completion marker.
  v_stage := '03_menu_and_policy snapshot';
  LOCK TABLE DIGX_AZ_ENTGROUP_ENT_MAPPING,
    DIGX_AZ_ENTITLEMENT,
    DIGX_AZ_POLICY_ENT_MAP,
    DIGX_AZ_RESOURCE,
    DIGX_AZ_RESOURCE_ACTION,
    DIGX_CM_RESOURCE_TASK_REL,
    DIGX_CM_TASK,
    DIGX_CM_TASK_ASPECTS IN EXCLUSIVE MODE NOWAIT;
  FOR i IN 2..9 LOOP
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID) '
      ||'SELECT ''BEFORE'', :t, ROWIDTOCHAR(ROWID) FROM '||v_tables(i) USING v_tables(i);
  END LOOP;
  INSERT INTO HTH261221_FB_TASK (RID, ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, OBJECT_STATUS, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_VERSION_NUMBER)
  SELECT ROWIDTOCHAR(ROWID), ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, OBJECT_STATUS, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_VERSION_NUMBER FROM DIGX_CM_TASK
   WHERE ID IN ('CM_N_HAP_SETUP', 'CM_N_HAP_RESET');
  check_certificate(FALSE);
  -- Begin business SQL
  v_stage := '03 statement 1';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES ('host-to-host-management','host-to-host-managementDisplayName','host-to-host-managementDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 2';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES ('host-to-host-search','host-to-host-searchDisplayName','host-to-host-searchDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 3';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES ('host-to-host-details','host-to-host-detailsDisplayName','host-to-host-detailsDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 4';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER) VALUES ('host-to-host-review','host-to-host-reviewDisplayName','host-to-host-reviewDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 5';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.searchDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.searchDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 6';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientIdDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientIdDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 7';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submitDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submitDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 8';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.editDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.editDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 9';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disableDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disableDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 10';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View','HTH Management search view','HTH Management search view','HTH Management search view Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 11';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View','HTH Management validate UAM Client ID view','HTH Management validate UAM Client ID view','HTH Management validate UAM Client ID view Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 12';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform','HTH Management submit perform','HTH Management submit perform','HTH Management submit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 13';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve','HTH Management submit approve','HTH Management submit approve','HTH Management submit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 14';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform','HTH Management edit perform','HTH Management edit perform','HTH Management edit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 15';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve','HTH Management edit approve','HTH Management edit approve','HTH Management edit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 16';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform','HTH Management disable perform','HTH Management disable perform','HTH Management disable perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 17';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER) VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve','HTH Management disable approve','HTH Management disable approve','HTH Management disable approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 18';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtui202604220101','VIW','host-to-host-management','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 19';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtuisearch202604220101','VIW','host-to-host-search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 20';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtuidetail202604220101','VIW','host-to-host-details','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 21';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtuireview202604220101','VIW','host-to-host-review','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 22';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcsearch202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 23';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcvalidate202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');
  v_stage := '03 statement 24';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcsubmit202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');
  v_stage := '03 statement 25';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcsubmitapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');
  v_stage := '03 statement 26';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcedit202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');
  v_stage := '03 statement 27';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvceditapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');
  v_stage := '03 statement 28';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcdisable202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');
  v_stage := '03 statement 29';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID) VALUES ('hthmgmtsvcdisableapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');
  v_stage := '03 statement 30';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 31';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');
  v_stage := '03 statement 32';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');
  v_stage := '03 statement 33';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');
  v_stage := '03 statement 34';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');
  v_stage := '03 statement 35';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');
  v_stage := '03 statement 36';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');
  v_stage := '03 statement 37';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID) VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');
  v_stage := '03 statement 38';
  INSERT INTO DIGX_CM_TASK(ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ('PP_N_HTH_ENB','Host to Host Management - Enable','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 39';
  INSERT INTO DIGX_CM_TASK(ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ('PP_N_HTH_EDT','Host to Host Management - Edit','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 40';
  INSERT INTO DIGX_CM_TASK(ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ('PP_N_HTH_DIS','Host to Host Management - Disable','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 41';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_ENB','approval','Y');
  v_stage := '03 statement 42';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_ENB','audit','Y');
  v_stage := '03 statement 43';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_ENB','blackout','Y');
  v_stage := '03 statement 44';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_EDT','approval','Y');
  v_stage := '03 statement 45';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_EDT','audit','Y');
  v_stage := '03 statement 46';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_EDT','blackout','Y');
  v_stage := '03 statement 47';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_DIS','approval','Y');
  v_stage := '03 statement 48';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_DIS','audit','Y');
  v_stage := '03 statement 49';
  INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_DIS','blackout','Y');
  v_stage := '03 statement 50';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL(ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ((SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','PP_N_HTH_ENB','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 51';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL(ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ((SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','PP_N_HTH_EDT','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 52';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL(ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER) VALUES ((SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','PP_N_HTH_DIS','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 53';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS, LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
  VALUES ('host-to-host-certificate-management','host-to-host-certificate-managementDisplayName','host-to-host-certificate-managementDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 54';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.searchDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.searchDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 55';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submitDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submitDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 56';
  INSERT INTO DIGX_AZ_RESOURCE (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.downloadDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.downloadDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 57';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View','HTH Certificate search view','HTH Certificate search view','HTH Certificate search view Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 58';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform','HTH Certificate submit perform','HTH Certificate submit perform','HTH Certificate submit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 59';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve','HTH Certificate submit approve','HTH Certificate submit approve','HTH Certificate submit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 60';
  INSERT INTO DIGX_AZ_ENTITLEMENT (ID, NAME, DISPLAY_NAME, DESCRIPTION, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS, OBJECT_VERSION_NUMBER)
  VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View','HTH Certificate download view','HTH Certificate download view','HTH Certificate download view Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 61';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthcertmgmtcmui202606220101','VIW','host-to-host-certificate-management','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
  v_stage := '03 statement 62';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthcertsvcsearch202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
  v_stage := '03 statement 63';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthcertsvcsubmit202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform');
  v_stage := '03 statement 64';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthcertsvcsubmitapr202606220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve');
  v_stage := '03 statement 65';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthcertsvcdownload202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View');
  v_stage := '03 statement 66';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
  v_stage := '03 statement 67';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform');
  v_stage := '03 statement 68';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve');
  v_stage := '03 statement 69';
  INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
  VALUES ('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View');
  v_stage := '03 statement 70';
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
  v_stage := '03 statement 71';
  IF NOT v_cert_exists(0) THEN
    INSERT INTO DIGX_CM_TASK(ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
    VALUES ('PP_N_HTH_CERT_UPL','Host to Host Certificate Management - Upload','AH_MN','Y','MAINTENANCE','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  END IF;
  v_stage := '03 statement 72';
  IF NOT v_cert_exists(1) THEN
    INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_CERT_UPL','approval','Y');
  END IF;
  v_stage := '03 statement 73';
  IF NOT v_cert_exists(2) THEN
    INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_CERT_UPL','audit','Y');
  END IF;
  v_stage := '03 statement 74';
  IF NOT v_cert_exists(3) THEN
    INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_CERT_UPL','blackout','Y');
  END IF;
  v_stage := '03 statement 75';
  IF NOT v_cert_exists(4) THEN
    INSERT INTO DIGX_CM_TASK_ASPECTS(TASK_ID, ASPECT, ENABLED) VALUES ('PP_N_HTH_CERT_UPL','2fa','Y');
  END IF;
  v_stage := '03 statement 76';
  IF NOT v_cert_exists(5) THEN
    INSERT INTO DIGX_CM_RESOURCE_TASK_REL(ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
    VALUES ((SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','PP_N_HTH_CERT_UPL','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  END IF;
  v_stage := '03 statement 77';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
     CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
     LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
  VALUES
    ('hth-account-linkage', 'hth-account-linkageDisplayName',
     'hth-account-linkageDescription', 'UCN', 'PRM', NULL,
     'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  v_stage := '03 statement 78';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
     CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
     LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
  VALUES
    ('hth-api-service-mapping', 'hth-api-service-mappingDisplayName',
     'hth-api-service-mappingDescription', 'UCN', 'PRM', NULL,
     'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  v_stage := '03 statement 79';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, IS_DEFAULT,
     CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, ENTITY_STATUS,
     LAST_UPDATE_DATE, OBJECT_VERSION_NUMBER)
  VALUES
    ('review-hth-user-access', 'review-hth-user-accessDisplayName',
     'review-hth-user-accessDescription', 'UCN', 'PRM', NULL,
     'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  v_stage := '03 statement 80';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search',
     'HTH User Access search', 'HTH User Access search service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 81';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts',
     'HTH User Access accounts', 'HTH User Access eligible accounts service',
     'SVC', 'PRM', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 82';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
     'HTH User Access submit', 'HTH User Access submit service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 83';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
     'HTH User Access edit', 'HTH User Access edit service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 84';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
     'HTH User Access delete', 'HTH User Access delete service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 85';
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
  v_stage := '03 statement 86';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuaui-base-2026082501', 'VIW', 'user-access-management-base',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 87';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuaui-valid-2026082501', 'VIW', 'validation',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 88';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuaui-list-2026082501', 'VIW', 'user-list-details',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 89';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuaui-summary-2026082501', 'VIW', 'summary',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 90';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuaui-map-2026082501', 'VIW', 'mapping-modules',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  v_stage := '03 statement 91';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuaui-link-2026082501', 'VIW', 'hth-account-linkage',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  v_stage := '03 statement 92';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuaui-api-2026082501', 'VIW', 'hth-api-service-mapping',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  v_stage := '03 statement 93';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuaui-review-2026082501', 'VIW', 'review-hth-user-access',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 94';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuasvc-search-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 95';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuasvc-accts-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  v_stage := '03 statement 96';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuasvc-submit-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform');
  v_stage := '03 statement 97';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuasvc-submit-apr-20260825', 'APR',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve');
  v_stage := '03 statement 98';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuasvc-edit-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform');
  v_stage := '03 statement 99';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuasvc-edit-apr-2026082501', 'APR',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve');
  v_stage := '03 statement 100';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuasvc-delete-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform');
  v_stage := '03 statement 101';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthuasvc-delete-apr-20260825', 'APR',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve');
  v_stage := '03 statement 102';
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
  v_stage := '03 statement 103';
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
  v_stage := '03 statement 104';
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
  v_stage := '03 statement 105';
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
  v_stage := '03 statement 106';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL
    (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ((SELECT A.ID FROM
        (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
           FROM DIGX_CM_RESOURCE_TASK_REL) A),
     'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
     'UAT_N_HUA_NEW', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 107';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL
    (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ((SELECT A.ID FROM
        (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
           FROM DIGX_CM_RESOURCE_TASK_REL) A),
     'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
     'UAT_N_HUA_EDT', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 108';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL
    (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ((SELECT A.ID FROM
        (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
           FROM DIGX_CM_RESOURCE_TASK_REL) A),
     'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
     'UAT_N_HUA_DEL', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 109';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
     'HTH API Password generate', 'HTH API Password generate service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 110';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked',
     'HTH API Password masked', 'HTH API Password masked view service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 111';
  INSERT INTO DIGX_AZ_RESOURCE
    (ID, DISPLAY_NAME, DESCRIPTION, RESOURCE_TYPE, ACTION_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, ENTITY_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
     'HTH API Password reveal', 'HTH API Password reveal service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 112';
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
  v_stage := '03 statement 113';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthapsvc-gen-2026083001', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform');
  v_stage := '03 statement 114';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthapsvc-mask-2026083001', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View');
  v_stage := '03 statement 115';
  INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID, ACTION_TYPE, RESOURCE_ID, ENTITLEMENT_ID)
  VALUES ('hthapsvc-reveal-2026083001', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform');
  v_stage := '03 statement 116';
  INSERT ALL
    INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
    VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform')
    INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
    VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View')
    INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID, ENTITLEMENT_ID)
    VALUES ('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform')
  SELECT 1 FROM DUAL;
  v_stage := '03 statement 117';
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
  v_stage := '03 statement 118';
  INSERT INTO DIGX_CM_TASK
    (ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('UAT_N_HAP_GEN', 'HTH API Password - Generate', 'UAT', 'Y', 'MAINTENANCE',
     'BO', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 119';
  INSERT INTO DIGX_CM_TASK
    (ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS,
     OBJECT_VERSION_NUMBER)
  VALUES
    ('UAT_N_HAP_RVL', 'HTH API Password - Reveal', 'UAT', 'Y', 'MAINTENANCE',
     'BO', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 120';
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
  v_stage := '03 statement 121';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL
    (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ((SELECT A.ID FROM
        (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
           FROM DIGX_CM_RESOURCE_TASK_REL) A),
     'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
     'UAT_N_HAP_GEN', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 122';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL
    (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    ((SELECT A.ID FROM
        (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
           FROM DIGX_CM_RESOURCE_TASK_REL) A),
     'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
     'UAT_N_HAP_RVL', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 123';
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
  v_stage := '03 statement 124';
  INSERT ALL
    INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
    VALUES ('CM_N_HAP_SETUP', 'audit', 'Y')
    INTO DIGX_CM_TASK_ASPECTS (TASK_ID, ASPECT, ENABLED)
    VALUES ('CM_N_HAP_RESET', 'audit', 'Y')
  SELECT 1 FROM DUAL;
  v_stage := '03 statement 125';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL
    (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
     ((SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) END), 0) + 1
         FROM DIGX_CM_RESOURCE_TASK_REL),
     'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup',
     'CM_N_HAP_SETUP', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 126';
  INSERT INTO DIGX_CM_RESOURCE_TASK_REL
    (ID, RESOURCE_NAME, TASK_ID, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY,
     LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
     ((SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) END), 0) + 1
         FROM DIGX_CM_RESOURCE_TASK_REL),
     'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset',
     'CM_N_HAP_RESET', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 127';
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
  v_stage := '03 statement 128';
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
  v_stage := '03 statement 129';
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
  v_stage := '03 statement 130';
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
  v_stage := '03 statement 131';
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
  v_stage := '03 statement 132';
  INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'UAT_N_HAP_REGEN','HTH API Password Code - Re-Generate',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
   FROM DIGX_CM_TASK WHERE ID='UAT_N_HAP_GEN';
  v_stage := '03 statement 133';
  INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED) VALUES ('UAT_N_HAP_REGEN','audit','Y');
  v_stage := '03 statement 134';
  INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'MT_N_CUS_HTH','HTH User Management - Create',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
   FROM DIGX_CM_TASK WHERE ID='MT_N_CUS';
  v_stage := '03 statement 135';
  INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED) VALUES ('MT_N_CUS_HTH','audit','Y');
  v_stage := '03 statement 136';
  INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'MT_N_UUS_HTH','HTH User Management - Edit',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
   FROM DIGX_CM_TASK WHERE ID='MT_N_UUS';
  v_stage := '03 statement 137';
  INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED) VALUES ('MT_N_UUS_HTH','audit','Y');
  v_stage := '03 statement 138';
  INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'MT_N_RUS_HTH','HTH User Management - View',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
   FROM DIGX_CM_TASK WHERE ID='MT_N_RUS';
  v_stage := '03 statement 139';
  INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED) VALUES ('MT_N_RUS_HTH','audit','Y');
  -- End business SQL

  v_stage := '03_menu_and_policy verification';

  verify_step;
  FOR i IN 2..9 LOOP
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
    SELECT 'STEP','03_menu_and_policy',
      (SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED')-v_added,
      (SELECT COUNT(*) FROM HTH261221_FB_CFG)+(SELECT COUNT(*) FROM HTH261221_FB_CZCFG)
        +(SELECT COUNT(*) FROM HTH261221_FB_TASK)-v_backups FROM DUAL;
  UPDATE HTH261221_FB_LOG SET ITEM='HTH261221:PARTIAL' WHERE REC_TYPE='RELEASE';
  require_ok(SQL%ROWCOUNT=1,'Missing BCO release marker');
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_03|APPLIED');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20622,'HTH 261221 BCO stopped at '||v_stage||'. See original error.',TRUE);
END;
/
