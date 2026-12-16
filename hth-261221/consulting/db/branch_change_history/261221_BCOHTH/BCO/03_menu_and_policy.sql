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
  v_carry NUMBER := 0;
  v_added NUMBER := 0;
  v_backups NUMBER := 0;
  v_pending NUMBER;
  -- Only rows owned by this release or captured in the three backup tables participate.
  -- Keep the journal layout. Store a per-table content digest in two exact NUMBER fields.
  -- The journal holds no copy of the adapter credentials.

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

  PROCEDURE table_content(t VARCHAR2, save_result BOOLEAN) IS
    backup VARCHAR2(30) := CASE t WHEN 'DIGX_FW_CONFIG_ALL_O' THEN 'HTH261221_FB_CFG'
      WHEN 'DIGX_CZ_FW_CONFIG_ALL_O' THEN 'HTH261221_FB_CZCFG'
      WHEN 'DIGX_CM_TASK' THEN 'HTH261221_FB_TASK' END;
    doc VARCHAR2(2000) := 'JSON_OBJECT(s.* RETURNING CLOB)';
    sig VARCHAR2(64) := RPAD('0',64,'0');
    hi NUMBER;
    lo NUMBER;
    n NUMBER;
    PROCEDURE consume(query_text VARCHAR2, source_label VARCHAR2, expected NUMBER) IS
      data_rows SYS_REFCURSOR;
      rid VARCHAR2(18);
      payload CLOB;
      pos INTEGER;
      amount INTEGER;
      part VARCHAR2(3500);
      rows_seen NUMBER := 0;
    BEGIN
      OPEN data_rows FOR query_text || q'! ORDER BY NLSSORT(j.RID,'NLS_SORT=BINARY')!';
      LOOP
        FETCH data_rows INTO rid,payload;
        EXIT WHEN data_rows%NOTFOUND;
        rows_seen:=rows_seen+1;
        require_ok(rid IS NOT NULL AND payload IS NOT NULL,'Missing content in '||t);
        -- Hash the entire CLOB, including long multilingual notification templates.
        pos:=1;
        WHILE pos<=DBMS_LOB.GETLENGTH(payload) LOOP
          amount:=LEAST(600,DBMS_LOB.GETLENGTH(payload)-pos+1);
          DBMS_LOB.READ(payload,amount,pos,part);
          SELECT RAWTOHEX(STANDARD_HASH(sig||source_label||rid||':'||TO_CHAR(pos,'FM9999999990')
                   ||':'||part,'SHA256')) INTO sig FROM DUAL;
          pos:=pos+amount;
        END LOOP;
        IF DBMS_LOB.ISTEMPORARY(payload)=1 THEN DBMS_LOB.FREETEMPORARY(payload); END IF;
      END LOOP;
      CLOSE data_rows;
      require_ok(rows_seen=expected,'Missing or replaced row in '||t);
    END;
  BEGIN
    -- Use only the fixed release table names. Normalize only valid CM/BM switches.
    IF t='DIGX_CZ_FW_CONFIG_ALL_O' THEN
      doc:=q'!CASE WHEN s.PREFERENCE_NAME='DayOneConfig' AND s.DETERMINANT_VALUE='OBDX_BU'
          AND s.PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
          AND s.PROP_VALUE IN ('Y','N')
        THEN JSON_MERGEPATCH(JSON_OBJECT(s.* RETURNING CLOB),'{"PROP_VALUE":"Y"}' RETURNING CLOB ERROR ON ERROR)
        ELSE JSON_OBJECT(s.* RETURNING CLOB) END!';
    END IF;
    EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
      WHERE REC_TYPE='ADDED' AND ITEM=:t!' INTO n USING t;
    IF n>0 THEN
      consume('SELECT j.RID,'||doc||' FROM HTH261221_FB_LOG j JOIN '||
        t||' s ON s.ROWID=CHARTOROWID(j.RID) WHERE j.REC_TYPE=''ADDED'' AND j.ITEM='''||t||'''','A',n);
    END IF;
    IF backup IS NOT NULL THEN
      n:=scalar_count('SELECT COUNT(*) FROM '||backup);
      IF n>0 THEN
        consume('SELECT j.RID,JSON_OBJECT(j.* RETURNING CLOB) FROM '||backup||' j','B',n);
        consume('SELECT j.RID,'||doc||' FROM '||backup||' j JOIN '||
          t||' s ON s.ROWID=CHARTOROWID(j.RID)','C',n);
      END IF;
    END IF;
    hi:=TO_NUMBER(SUBSTR(sig,1,30),RPAD('X',30,'X'));
    lo:=TO_NUMBER(SUBSTR(sig,31,30),RPAD('X',30,'X'));
    IF save_result THEN
      EXECUTE IMMEDIATE q'!MERGE INTO HTH261221_FB_LOG j
        USING (SELECT :name AS item, :h AS a, :l AS b FROM DUAL) v
        ON (j.REC_TYPE='CONTENT' AND j.ITEM=v.item)
        WHEN MATCHED THEN UPDATE SET j.OBJ_ID=v.a,j.DATA_ID=v.b
        WHEN NOT MATCHED THEN INSERT (REC_TYPE,ITEM,OBJ_ID,DATA_ID) VALUES ('CONTENT',v.item,v.a,v.b)!'
        USING t,hi,lo;
      require_ok(SQL%ROWCOUNT=1,'Could not save verified content for '||t);
    ELSE
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
        WHERE REC_TYPE='CONTENT' AND ITEM=:name AND OBJ_ID=:h AND DATA_ID=:l!' INTO n USING t,hi,lo;
      require_ok(n=1,'Changed release data or backup in '||t);
    END IF;
  END;
  -- Only the Y/N values of the two switches may differ.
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
    IF v_carry=1 THEN
      require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_CZCFG b
        WHERE b.PROP_ID NOT IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING',
          'SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST')
          AND NOT EXISTS (SELECT 1 FROM DIGX_CZ_FW_CONFIG_ALL_O c WHERE c.ROWID=CHARTOROWID(b.RID)
            AND c.PROP_ID=b.PROP_ID AND c.PREFERENCE_NAME=b.PREFERENCE_NAME
            AND c.DETERMINANT_VALUE=b.DETERMINANT_VALUE AND DECODE(c.PROP_VALUE,b.INSTALLED_VALUE,1,0)=1
            AND DECODE(c.LAST_UPDATED_BY,b.INSTALLED_BY,1,0)=1
            AND DECODE(c.LAST_UPDATED_DATE,b.INSTALLED_DATE,1,0)=1)!')=0,
        'Changed earlier configuration row');
    END IF;
  END;
  PROCEDURE inspect_journal(p_check_rows BOOLEAN, old_format BOOLEAN DEFAULT FALSE) IS
    n NUMBER;
    touched NUMBER := 0;
    t VARCHAR2(30);
  BEGIN
    v_stage := 'BCO recovery journal';
    require_ok(USER=SYS_CONTEXT('USERENV','CURRENT_SCHEMA'),'Use the BCO owner directly');
    v_version := scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3'!');
    require_ok(v_version=1,'Unknown installer or incomplete setup. Run BCO 01 first');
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
    v_carry := scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='CARRY' AND ITEM='BCO'!');
    require_ok(v_carry<=1,'Duplicate BCO carry-forward record');
    IF v_carry=1 THEN touched:=v_tables.COUNT; END IF;
    v_added := scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED'!');
    v_backups := scalar_count('SELECT (SELECT COUNT(*) FROM HTH261221_FB_CFG)+
      (SELECT COUNT(*) FROM HTH261221_FB_CZCFG)+(SELECT COUNT(*) FROM HTH261221_FB_TASK) FROM DUAL');
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED'!')=touched
      AND scalar_count(q'!SELECT NVL(SUM(OBJ_ID),0) FROM HTH261221_FB_LOG WHERE REC_TYPE IN ('STEP','BM_ACCESS','CARRY')!')=v_added
      AND scalar_count(q'!SELECT NVL(SUM(DATA_ID),0) FROM HTH261221_FB_LOG WHERE REC_TYPE IN ('STEP','CARRY')!')=v_backups
      AND scalar_count(q'!SELECT COUNT(*) FROM (SELECT DISTINCT ITEM,RID FROM HTH261221_FB_LOG
        WHERE REC_TYPE='ADDED' AND RID IS NOT NULL AND ITEM IN
        (SELECT ITEM FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED'))!')=v_added,'Incomplete recovery inventory');
    EXECUTE IMMEDIATE q'!SELECT OBJ_ID,NVL(DATA_ID,0) FROM HTH261221_FB_LOG
       WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3'!' INTO n,v_pending;
    IF old_format THEN
      require_ok(n IS NULL AND v_pending=0 AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
        WHERE REC_TYPE='CONTENT'!')=0,'Unsupported earlier journal');
    ELSE
      require_ok(n=1 AND v_pending IN (0,1) AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
        WHERE REC_TYPE='CONTENT'!')=touched,'Missing content records. Run BCO 01 first');
    END IF;
    FOR i IN 1..touched LOOP
      t := v_tables(i);
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG j JOIN USER_OBJECTS o
        ON o.OBJECT_ID=j.OBJ_ID AND o.OBJECT_NAME=j.ITEM AND o.OBJECT_TYPE='TABLE'
        AND NVL(o.DATA_OBJECT_ID,-1)=NVL(j.DATA_ID,-1) WHERE j.REC_TYPE='SHARED' AND j.ITEM=:t!'
        INTO n USING t;
      require_ok(n=1,'Missing, moved or replaced '||t);
      IF p_check_rows AND t='DIGX_CZ_FW_CONFIG_ALL_O' AND v_last>=5 THEN
        check_settings;
      END IF;
      IF p_check_rows AND NOT old_format THEN table_content(t,FALSE); END IF;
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
  PROCEDURE put_1_az_resource(
      p_ID DIGX_AZ_RESOURCE.ID%TYPE,
      p_DISPLAY_NAME DIGX_AZ_RESOURCE.DISPLAY_NAME%TYPE,
      p_DESCRIPTION DIGX_AZ_RESOURCE.DESCRIPTION%TYPE,
      p_RESOURCE_TYPE DIGX_AZ_RESOURCE.RESOURCE_TYPE%TYPE,
      p_ACTION_TYPE DIGX_AZ_RESOURCE.ACTION_TYPE%TYPE,
      p_IS_DEFAULT DIGX_AZ_RESOURCE.IS_DEFAULT%TYPE,
      p_CREATED_BY DIGX_AZ_RESOURCE.CREATED_BY%TYPE,
      p_CREATION_DATE DIGX_AZ_RESOURCE.CREATION_DATE%TYPE,
      p_LAST_UPDATED_BY DIGX_AZ_RESOURCE.LAST_UPDATED_BY%TYPE,
      p_ENTITY_STATUS DIGX_AZ_RESOURCE.ENTITY_STATUS%TYPE,
      p_LAST_UPDATE_DATE DIGX_AZ_RESOURCE.LAST_UPDATE_DATE%TYPE,
      p_OBJECT_VERSION_NUMBER DIGX_AZ_RESOURCE.OBJECT_VERSION_NUMBER%TYPE) IS
    r DIGX_AZ_RESOURCE%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_AZ_RESOURCE t
       WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_AZ_RESOURCE (ID,DISPLAY_NAME,DESCRIPTION,RESOURCE_TYPE,ACTION_TYPE,IS_DEFAULT,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,ENTITY_STATUS,LAST_UPDATE_DATE,OBJECT_VERSION_NUMBER)
          VALUES (p_ID,p_DISPLAY_NAME,p_DESCRIPTION,p_RESOURCE_TYPE,p_ACTION_TYPE,p_IS_DEFAULT,p_CREATED_BY,p_CREATION_DATE,p_LAST_UPDATED_BY,p_ENTITY_STATUS,p_LAST_UPDATE_DATE,p_OBJECT_VERSION_NUMBER);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_AZ_RESOURCE business key');
    END;
    require_ok(((r.DISPLAY_NAME=p_DISPLAY_NAME) OR (r.DISPLAY_NAME IS NULL AND p_DISPLAY_NAME IS NULL))
      AND ((r.DESCRIPTION=p_DESCRIPTION) OR (r.DESCRIPTION IS NULL AND p_DESCRIPTION IS NULL))
      AND ((r.RESOURCE_TYPE=p_RESOURCE_TYPE) OR (r.RESOURCE_TYPE IS NULL AND p_RESOURCE_TYPE IS NULL))
      AND ((r.ACTION_TYPE=p_ACTION_TYPE) OR (r.ACTION_TYPE IS NULL AND p_ACTION_TYPE IS NULL))
      AND ((r.IS_DEFAULT=p_IS_DEFAULT) OR (r.IS_DEFAULT IS NULL AND p_IS_DEFAULT IS NULL))
      AND ((r.ENTITY_STATUS=p_ENTITY_STATUS) OR (r.ENTITY_STATUS IS NULL AND p_ENTITY_STATUS IS NULL)),
      'Conflicting existing DIGX_AZ_RESOURCE row');
  END;
  PROCEDURE put_2_az_resource(
      p_ID DIGX_AZ_RESOURCE.ID%TYPE,
      p_DISPLAY_NAME DIGX_AZ_RESOURCE.DISPLAY_NAME%TYPE,
      p_DESCRIPTION DIGX_AZ_RESOURCE.DESCRIPTION%TYPE,
      p_RESOURCE_TYPE DIGX_AZ_RESOURCE.RESOURCE_TYPE%TYPE,
      p_ACTION_TYPE DIGX_AZ_RESOURCE.ACTION_TYPE%TYPE,
      p_CREATED_BY DIGX_AZ_RESOURCE.CREATED_BY%TYPE,
      p_CREATION_DATE DIGX_AZ_RESOURCE.CREATION_DATE%TYPE,
      p_LAST_UPDATED_BY DIGX_AZ_RESOURCE.LAST_UPDATED_BY%TYPE,
      p_LAST_UPDATE_DATE DIGX_AZ_RESOURCE.LAST_UPDATE_DATE%TYPE,
      p_ENTITY_STATUS DIGX_AZ_RESOURCE.ENTITY_STATUS%TYPE,
      p_OBJECT_VERSION_NUMBER DIGX_AZ_RESOURCE.OBJECT_VERSION_NUMBER%TYPE) IS
    r DIGX_AZ_RESOURCE%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_AZ_RESOURCE t
       WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_AZ_RESOURCE (ID,DISPLAY_NAME,DESCRIPTION,RESOURCE_TYPE,ACTION_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATE_DATE,ENTITY_STATUS,OBJECT_VERSION_NUMBER)
          VALUES (p_ID,p_DISPLAY_NAME,p_DESCRIPTION,p_RESOURCE_TYPE,p_ACTION_TYPE,p_CREATED_BY,p_CREATION_DATE,p_LAST_UPDATED_BY,p_LAST_UPDATE_DATE,p_ENTITY_STATUS,p_OBJECT_VERSION_NUMBER);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_AZ_RESOURCE business key');
    END;
    require_ok(((r.DISPLAY_NAME=p_DISPLAY_NAME) OR (r.DISPLAY_NAME IS NULL AND p_DISPLAY_NAME IS NULL))
      AND ((r.DESCRIPTION=p_DESCRIPTION) OR (r.DESCRIPTION IS NULL AND p_DESCRIPTION IS NULL))
      AND ((r.RESOURCE_TYPE=p_RESOURCE_TYPE) OR (r.RESOURCE_TYPE IS NULL AND p_RESOURCE_TYPE IS NULL))
      AND ((r.ACTION_TYPE=p_ACTION_TYPE) OR (r.ACTION_TYPE IS NULL AND p_ACTION_TYPE IS NULL))
      AND ((r.ENTITY_STATUS=p_ENTITY_STATUS) OR (r.ENTITY_STATUS IS NULL AND p_ENTITY_STATUS IS NULL)),
      'Conflicting existing DIGX_AZ_RESOURCE row');
  END;
  PROCEDURE put_3_az_entitlement(
      p_ID DIGX_AZ_ENTITLEMENT.ID%TYPE,
      p_NAME DIGX_AZ_ENTITLEMENT.NAME%TYPE,
      p_DISPLAY_NAME DIGX_AZ_ENTITLEMENT.DISPLAY_NAME%TYPE,
      p_DESCRIPTION DIGX_AZ_ENTITLEMENT.DESCRIPTION%TYPE,
      p_CREATED_BY DIGX_AZ_ENTITLEMENT.CREATED_BY%TYPE,
      p_CREATION_DATE DIGX_AZ_ENTITLEMENT.CREATION_DATE%TYPE,
      p_LAST_UPDATED_BY DIGX_AZ_ENTITLEMENT.LAST_UPDATED_BY%TYPE,
      p_LAST_UPDATE_DATE DIGX_AZ_ENTITLEMENT.LAST_UPDATE_DATE%TYPE,
      p_ENTITY_STATUS DIGX_AZ_ENTITLEMENT.ENTITY_STATUS%TYPE,
      p_OBJECT_VERSION_NUMBER DIGX_AZ_ENTITLEMENT.OBJECT_VERSION_NUMBER%TYPE) IS
    r DIGX_AZ_ENTITLEMENT%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_AZ_ENTITLEMENT t
       WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_AZ_ENTITLEMENT (ID,NAME,DISPLAY_NAME,DESCRIPTION,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATE_DATE,ENTITY_STATUS,OBJECT_VERSION_NUMBER)
          VALUES (p_ID,p_NAME,p_DISPLAY_NAME,p_DESCRIPTION,p_CREATED_BY,p_CREATION_DATE,p_LAST_UPDATED_BY,p_LAST_UPDATE_DATE,p_ENTITY_STATUS,p_OBJECT_VERSION_NUMBER);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_AZ_ENTITLEMENT business key');
    END;
    require_ok(((r.NAME=p_NAME) OR (r.NAME IS NULL AND p_NAME IS NULL))
      AND ((r.DISPLAY_NAME=p_DISPLAY_NAME) OR (r.DISPLAY_NAME IS NULL AND p_DISPLAY_NAME IS NULL))
      AND ((r.DESCRIPTION=p_DESCRIPTION) OR (r.DESCRIPTION IS NULL AND p_DESCRIPTION IS NULL))
      AND ((r.ENTITY_STATUS=p_ENTITY_STATUS) OR (r.ENTITY_STATUS IS NULL AND p_ENTITY_STATUS IS NULL)),
      'Conflicting existing DIGX_AZ_ENTITLEMENT row');
  END;
  PROCEDURE put_4_az_resource_action(
      p_ID DIGX_AZ_RESOURCE_ACTION.ID%TYPE,
      p_ACTION_TYPE DIGX_AZ_RESOURCE_ACTION.ACTION_TYPE%TYPE,
      p_RESOURCE_ID DIGX_AZ_RESOURCE_ACTION.RESOURCE_ID%TYPE,
      p_ENTITLEMENT_ID DIGX_AZ_RESOURCE_ACTION.ENTITLEMENT_ID%TYPE) IS
    r DIGX_AZ_RESOURCE_ACTION%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_AZ_RESOURCE_ACTION t
       WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_AZ_RESOURCE_ACTION (ID,ACTION_TYPE,RESOURCE_ID,ENTITLEMENT_ID)
          VALUES (p_ID,p_ACTION_TYPE,p_RESOURCE_ID,p_ENTITLEMENT_ID);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_AZ_RESOURCE_ACTION business key');
    END;
    require_ok(((r.ACTION_TYPE=p_ACTION_TYPE) OR (r.ACTION_TYPE IS NULL AND p_ACTION_TYPE IS NULL))
      AND ((r.RESOURCE_ID=p_RESOURCE_ID) OR (r.RESOURCE_ID IS NULL AND p_RESOURCE_ID IS NULL))
      AND ((r.ENTITLEMENT_ID=p_ENTITLEMENT_ID) OR (r.ENTITLEMENT_ID IS NULL AND p_ENTITLEMENT_ID IS NULL)),
      'Conflicting existing DIGX_AZ_RESOURCE_ACTION row');
  END;
  PROCEDURE put_5_az_entgroup_ent_mappi(
      p_ENT_GROUP_ID DIGX_AZ_ENTGROUP_ENT_MAPPING.ENT_GROUP_ID%TYPE,
      p_ENTITLEMENT_ID DIGX_AZ_ENTGROUP_ENT_MAPPING.ENTITLEMENT_ID%TYPE) IS
    r DIGX_AZ_ENTGROUP_ENT_MAPPING%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_AZ_ENTGROUP_ENT_MAPPING t
       WHERE (t.ENT_GROUP_ID=p_ENT_GROUP_ID OR (t.ENT_GROUP_ID IS NULL AND p_ENT_GROUP_ID IS NULL))
        AND (t.ENTITLEMENT_ID=p_ENTITLEMENT_ID OR (t.ENTITLEMENT_ID IS NULL AND p_ENTITLEMENT_ID IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_AZ_ENTGROUP_ENT_MAPPING (ENT_GROUP_ID,ENTITLEMENT_ID)
          VALUES (p_ENT_GROUP_ID,p_ENTITLEMENT_ID);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_AZ_ENTGROUP_ENT_MAPPING business key');
    END;
  END;
  PROCEDURE put_6_cm_task(
      p_ID DIGX_CM_TASK.ID%TYPE,
      p_NAME DIGX_CM_TASK.NAME%TYPE,
      p_PARENT_ID DIGX_CM_TASK.PARENT_ID%TYPE,
      p_EXECUTABLE DIGX_CM_TASK.EXECUTABLE%TYPE,
      p_TASK_TYPE DIGX_CM_TASK.TASK_TYPE%TYPE,
      p_MODULE_TYPE DIGX_CM_TASK.MODULE_TYPE%TYPE,
      p_CREATED_BY DIGX_CM_TASK.CREATED_BY%TYPE,
      p_CREATION_DATE DIGX_CM_TASK.CREATION_DATE%TYPE,
      p_LAST_UPDATED_BY DIGX_CM_TASK.LAST_UPDATED_BY%TYPE,
      p_LAST_UPDATED_DATE DIGX_CM_TASK.LAST_UPDATED_DATE%TYPE,
      p_OBJECT_STATUS DIGX_CM_TASK.OBJECT_STATUS%TYPE,
      p_OBJECT_VERSION_NUMBER DIGX_CM_TASK.OBJECT_VERSION_NUMBER%TYPE) IS
    r DIGX_CM_TASK%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_CM_TASK t
       WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_CM_TASK (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
          VALUES (p_ID,p_NAME,p_PARENT_ID,p_EXECUTABLE,p_TASK_TYPE,p_MODULE_TYPE,p_CREATED_BY,p_CREATION_DATE,p_LAST_UPDATED_BY,p_LAST_UPDATED_DATE,p_OBJECT_STATUS,p_OBJECT_VERSION_NUMBER);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_CM_TASK business key');
    END;
    require_ok(((r.NAME=p_NAME) OR (r.NAME IS NULL AND p_NAME IS NULL))
      AND ((r.PARENT_ID=p_PARENT_ID) OR (r.PARENT_ID IS NULL AND p_PARENT_ID IS NULL))
      AND ((r.EXECUTABLE=p_EXECUTABLE) OR (r.EXECUTABLE IS NULL AND p_EXECUTABLE IS NULL))
      AND ((r.TASK_TYPE=p_TASK_TYPE) OR (r.TASK_TYPE IS NULL AND p_TASK_TYPE IS NULL))
      AND ((r.MODULE_TYPE=p_MODULE_TYPE) OR (r.MODULE_TYPE IS NULL AND p_MODULE_TYPE IS NULL))
      AND ((r.OBJECT_STATUS=p_OBJECT_STATUS) OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL)),
      'Conflicting existing DIGX_CM_TASK row');
  END;
  PROCEDURE put_7_cm_task_aspects(
      p_TASK_ID DIGX_CM_TASK_ASPECTS.TASK_ID%TYPE,
      p_ASPECT DIGX_CM_TASK_ASPECTS.ASPECT%TYPE,
      p_ENABLED DIGX_CM_TASK_ASPECTS.ENABLED%TYPE) IS
    r DIGX_CM_TASK_ASPECTS%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_CM_TASK_ASPECTS t
       WHERE (t.TASK_ID=p_TASK_ID OR (t.TASK_ID IS NULL AND p_TASK_ID IS NULL))
        AND (t.ASPECT=p_ASPECT OR (t.ASPECT IS NULL AND p_ASPECT IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_CM_TASK_ASPECTS (TASK_ID,ASPECT,ENABLED)
          VALUES (p_TASK_ID,p_ASPECT,p_ENABLED);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_CM_TASK_ASPECTS business key');
    END;
    require_ok(((r.ENABLED=p_ENABLED) OR (r.ENABLED IS NULL AND p_ENABLED IS NULL)),
      'Conflicting existing DIGX_CM_TASK_ASPECTS row');
  END;
  PROCEDURE put_8_cm_resource_task_rel(
      p_ID DIGX_CM_RESOURCE_TASK_REL.ID%TYPE,
      p_RESOURCE_NAME DIGX_CM_RESOURCE_TASK_REL.RESOURCE_NAME%TYPE,
      p_TASK_ID DIGX_CM_RESOURCE_TASK_REL.TASK_ID%TYPE,
      p_CREATED_BY DIGX_CM_RESOURCE_TASK_REL.CREATED_BY%TYPE,
      p_CREATION_DATE DIGX_CM_RESOURCE_TASK_REL.CREATION_DATE%TYPE,
      p_LAST_UPDATED_BY DIGX_CM_RESOURCE_TASK_REL.LAST_UPDATED_BY%TYPE,
      p_LAST_UPDATED_DATE DIGX_CM_RESOURCE_TASK_REL.LAST_UPDATED_DATE%TYPE,
      p_OBJECT_STATUS DIGX_CM_RESOURCE_TASK_REL.OBJECT_STATUS%TYPE,
      p_OBJECT_VERSION_NUMBER DIGX_CM_RESOURCE_TASK_REL.OBJECT_VERSION_NUMBER%TYPE) IS
    r DIGX_CM_RESOURCE_TASK_REL%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_CM_RESOURCE_TASK_REL t
       WHERE (t.RESOURCE_NAME=p_RESOURCE_NAME OR (t.RESOURCE_NAME IS NULL AND p_RESOURCE_NAME IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_CM_RESOURCE_TASK_REL (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
          VALUES (p_ID,p_RESOURCE_NAME,p_TASK_ID,p_CREATED_BY,p_CREATION_DATE,p_LAST_UPDATED_BY,p_LAST_UPDATED_DATE,p_OBJECT_STATUS,p_OBJECT_VERSION_NUMBER);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_CM_RESOURCE_TASK_REL business key');
    END;
    require_ok(((r.TASK_ID=p_TASK_ID) OR (r.TASK_ID IS NULL AND p_TASK_ID IS NULL))
      AND ((r.OBJECT_STATUS=p_OBJECT_STATUS) OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL)),
      'Conflicting existing DIGX_CM_RESOURCE_TASK_REL row');
  END;
  PROCEDURE put_9_az_policy_ent_map(
      p_ENTITLEMENT_ID DIGX_AZ_POLICY_ENT_MAP.ENTITLEMENT_ID%TYPE,
      p_POLICY_ID DIGX_AZ_POLICY_ENT_MAP.POLICY_ID%TYPE) IS
    r DIGX_AZ_POLICY_ENT_MAP%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_AZ_POLICY_ENT_MAP t
       WHERE (t.ENTITLEMENT_ID=p_ENTITLEMENT_ID OR (t.ENTITLEMENT_ID IS NULL AND p_ENTITLEMENT_ID IS NULL))
        AND (t.POLICY_ID=p_POLICY_ID OR (t.POLICY_ID IS NULL AND p_POLICY_ID IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_AZ_POLICY_ENT_MAP (ENTITLEMENT_ID,POLICY_ID)
          VALUES (p_ENTITLEMENT_ID,p_POLICY_ID);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_AZ_POLICY_ENT_MAP business key');
    END;
  END;
BEGIN
  LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT;
  IF scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='CARRY'!')>0 THEN
    LOCK TABLE DIGX_AZ_ENTGROUP_ENT_MAPPING,
    DIGX_AZ_ENTITLEMENT,
    DIGX_AZ_POLICY_ENT_MAP,
    DIGX_AZ_RESOURCE,
    DIGX_AZ_RESOURCE_ACTION,
    DIGX_CM_RESOURCE_TASK_REL,
    DIGX_CM_TASK,
    DIGX_CM_TASK_ASPECTS IN EXCLUSIVE MODE NOWAIT;
  END IF;
  inspect_journal(TRUE);
  require_ok(v_pending=0 OR 3=2,'Run BCO 02 to verify earlier adapter settings');
  require_ok(v_last>=2,'Run BCO files in numerical order from 01');

  IF v_last>=3 THEN
  verify_step;
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_03|ALREADY_APPLIED');
    RETURN;
  END IF;

  -- Record only this file's changes, in the same transaction as its completion marker.
  v_stage := '03_menu_and_policy snapshot';
  IF v_carry=0 THEN
    LOCK TABLE DIGX_AZ_ENTGROUP_ENT_MAPPING,
    DIGX_AZ_ENTITLEMENT,
    DIGX_AZ_POLICY_ENT_MAP,
    DIGX_AZ_RESOURCE,
    DIGX_AZ_RESOURCE_ACTION,
    DIGX_CM_RESOURCE_TASK_REL,
    DIGX_CM_TASK,
    DIGX_CM_TASK_ASPECTS IN EXCLUSIVE MODE NOWAIT;
  END IF;
  FOR i IN 2..9 LOOP
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID) '
      ||'SELECT ''BEFORE'', :t, ROWIDTOCHAR(ROWID) FROM '||v_tables(i) USING v_tables(i);
  END LOOP;
  INSERT INTO HTH261221_FB_TASK (RID, ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, OBJECT_STATUS, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_VERSION_NUMBER)
  SELECT ROWIDTOCHAR(ROWID), ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, OBJECT_STATUS, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_VERSION_NUMBER FROM DIGX_CM_TASK original_row
   WHERE (ID IN ('CM_N_HAP_SETUP', 'CM_N_HAP_RESET'))
     AND NOT EXISTS (SELECT 1 FROM HTH261221_FB_TASK b WHERE b.RID=ROWIDTOCHAR(original_row.ROWID))
     AND NOT EXISTS (SELECT 1 FROM HTH261221_FB_LOG l WHERE l.REC_TYPE='ADDED'
       AND l.ITEM='DIGX_CM_TASK' AND l.RID=ROWIDTOCHAR(original_row.ROWID));
  check_certificate(FALSE);
  -- Begin business SQL
  v_stage := '03 statement 1';
  put_1_az_resource('host-to-host-management','host-to-host-managementDisplayName','host-to-host-managementDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 2';
  put_1_az_resource('host-to-host-search','host-to-host-searchDisplayName','host-to-host-searchDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 3';
  put_1_az_resource('host-to-host-details','host-to-host-detailsDisplayName','host-to-host-detailsDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 4';
  put_1_az_resource('host-to-host-review','host-to-host-reviewDisplayName','host-to-host-reviewDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 5';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.searchDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.searchDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 6';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientIdDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientIdDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 7';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submitDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submitDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 8';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.editDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.editDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 9';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disableDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disableDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 10';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View','HTH Management search view','HTH Management search view','HTH Management search view Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 11';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View','HTH Management validate UAM Client ID view','HTH Management validate UAM Client ID view','HTH Management validate UAM Client ID view Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 12';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform','HTH Management submit perform','HTH Management submit perform','HTH Management submit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 13';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve','HTH Management submit approve','HTH Management submit approve','HTH Management submit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 14';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform','HTH Management edit perform','HTH Management edit perform','HTH Management edit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 15';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve','HTH Management edit approve','HTH Management edit approve','HTH Management edit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 16';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform','HTH Management disable perform','HTH Management disable perform','HTH Management disable perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 17';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve','HTH Management disable approve','HTH Management disable approve','HTH Management disable approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 18';
  put_4_az_resource_action('hthmgmtui202604220101','VIW','host-to-host-management','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 19';
  put_4_az_resource_action('hthmgmtuisearch202604220101','VIW','host-to-host-search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 20';
  put_4_az_resource_action('hthmgmtuidetail202604220101','VIW','host-to-host-details','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 21';
  put_4_az_resource_action('hthmgmtuireview202604220101','VIW','host-to-host-review','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 22';
  put_4_az_resource_action('hthmgmtsvcsearch202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 23';
  put_4_az_resource_action('hthmgmtsvcvalidate202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');
  v_stage := '03 statement 24';
  put_4_az_resource_action('hthmgmtsvcsubmit202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');
  v_stage := '03 statement 25';
  put_4_az_resource_action('hthmgmtsvcsubmitapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');
  v_stage := '03 statement 26';
  put_4_az_resource_action('hthmgmtsvcedit202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');
  v_stage := '03 statement 27';
  put_4_az_resource_action('hthmgmtsvceditapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');
  v_stage := '03 statement 28';
  put_4_az_resource_action('hthmgmtsvcdisable202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');
  v_stage := '03 statement 29';
  put_4_az_resource_action('hthmgmtsvcdisableapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');
  v_stage := '03 statement 30';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
  v_stage := '03 statement 31';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');
  v_stage := '03 statement 32';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');
  v_stage := '03 statement 33';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');
  v_stage := '03 statement 34';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');
  v_stage := '03 statement 35';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');
  v_stage := '03 statement 36';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');
  v_stage := '03 statement 37';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');
  v_stage := '03 statement 38';
  put_6_cm_task('PP_N_HTH_ENB','Host to Host Management - Enable','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 39';
  put_6_cm_task('PP_N_HTH_EDT','Host to Host Management - Edit','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 40';
  put_6_cm_task('PP_N_HTH_DIS','Host to Host Management - Disable','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
  v_stage := '03 statement 41';
  put_7_cm_task_aspects('PP_N_HTH_ENB','approval','Y');
  v_stage := '03 statement 42';
  put_7_cm_task_aspects('PP_N_HTH_ENB','audit','Y');
  v_stage := '03 statement 43';
  put_7_cm_task_aspects('PP_N_HTH_ENB','blackout','Y');
  v_stage := '03 statement 44';
  put_7_cm_task_aspects('PP_N_HTH_EDT','approval','Y');
  v_stage := '03 statement 45';
  put_7_cm_task_aspects('PP_N_HTH_EDT','audit','Y');
  v_stage := '03 statement 46';
  put_7_cm_task_aspects('PP_N_HTH_EDT','blackout','Y');
  v_stage := '03 statement 47';
  put_7_cm_task_aspects('PP_N_HTH_DIS','approval','Y');
  v_stage := '03 statement 48';
  put_7_cm_task_aspects('PP_N_HTH_DIS','audit','Y');
  v_stage := '03 statement 49';
  put_7_cm_task_aspects('PP_N_HTH_DIS','blackout','Y');
  v_stage := '03 statement 50';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','PP_N_HTH_ENB','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 51';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','PP_N_HTH_EDT','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 52';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','PP_N_HTH_DIS','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 53';
  put_1_az_resource('host-to-host-certificate-management','host-to-host-certificate-managementDisplayName','host-to-host-certificate-managementDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
  v_stage := '03 statement 54';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.searchDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.searchDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 55';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submitDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submitDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 56';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.downloadDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.downloadDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 57';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View','HTH Certificate search view','HTH Certificate search view','HTH Certificate search view Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 58';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform','HTH Certificate submit perform','HTH Certificate submit perform','HTH Certificate submit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 59';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve','HTH Certificate submit approve','HTH Certificate submit approve','HTH Certificate submit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 60';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View','HTH Certificate download view','HTH Certificate download view','HTH Certificate download view Description','system',SYSDATE,'system',SYSDATE,'A',1);
  v_stage := '03 statement 61';
  put_4_az_resource_action('hthcertmgmtcmui202606220101','VIW','host-to-host-certificate-management','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
  v_stage := '03 statement 62';
  put_4_az_resource_action('hthcertsvcsearch202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
  v_stage := '03 statement 63';
  put_4_az_resource_action('hthcertsvcsubmit202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform');
  v_stage := '03 statement 64';
  put_4_az_resource_action('hthcertsvcsubmitapr202606220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve');
  v_stage := '03 statement 65';
  put_4_az_resource_action('hthcertsvcdownload202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View');
  v_stage := '03 statement 66';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
  v_stage := '03 statement 67';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform');
  v_stage := '03 statement 68';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve');
  v_stage := '03 statement 69';
  put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View');
  v_stage := '03 statement 70';
  FOR src IN (WITH candidates (ENTITLEMENT_ID,POLICY_ID) AS (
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
      )
    ) SELECT * FROM candidates) LOOP
    put_9_az_policy_ent_map(src.ENTITLEMENT_ID,src.POLICY_ID);
  END LOOP;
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
  put_1_az_resource('hth-account-linkage', 'hth-account-linkageDisplayName',
     'hth-account-linkageDescription', 'UCN', 'PRM', NULL,
     'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  v_stage := '03 statement 78';
  put_1_az_resource('hth-api-service-mapping', 'hth-api-service-mappingDisplayName',
     'hth-api-service-mappingDescription', 'UCN', 'PRM', NULL,
     'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  v_stage := '03 statement 79';
  put_1_az_resource('review-hth-user-access', 'review-hth-user-accessDisplayName',
     'review-hth-user-accessDescription', 'UCN', 'PRM', NULL,
     'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  v_stage := '03 statement 80';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search',
     'HTH User Access search', 'HTH User Access search service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 81';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts',
     'HTH User Access accounts', 'HTH User Access eligible accounts service',
     'SVC', 'PRM', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 82';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
     'HTH User Access submit', 'HTH User Access submit service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 83';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
     'HTH User Access edit', 'HTH User Access edit service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 84';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
     'HTH User Access delete', 'HTH User Access delete service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 85';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View',
       'HTH User Access search view', 'HTH User Access search view',
       'View HTH user access summary', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View',
       'HTH User Access accounts view', 'HTH User Access accounts view',
       'View eligible HTH accounts and APIs', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform',
       'HTH User Access submit perform', 'HTH User Access submit perform',
       'Submit new HTH user access', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve',
       'HTH User Access submit approve', 'HTH User Access submit approve',
       'Approve new HTH user access', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform',
       'HTH User Access edit perform', 'HTH User Access edit perform',
       'Submit an HTH user access amendment', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve',
       'HTH User Access edit approve', 'HTH User Access edit approve',
       'Approve an HTH user access amendment', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform',
       'HTH User Access delete perform', 'HTH User Access delete perform',
       'Submit HTH user access deletion', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve',
       'HTH User Access delete approve', 'HTH User Access delete approve',
       'Approve HTH user access deletion', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 86';
  put_4_az_resource_action('hthuaui-base-2026082501', 'VIW', 'user-access-management-base',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 87';
  put_4_az_resource_action('hthuaui-valid-2026082501', 'VIW', 'validation',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 88';
  put_4_az_resource_action('hthuaui-list-2026082501', 'VIW', 'user-list-details',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 89';
  put_4_az_resource_action('hthuaui-summary-2026082501', 'VIW', 'summary',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 90';
  put_4_az_resource_action('hthuaui-map-2026082501', 'VIW', 'mapping-modules',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  v_stage := '03 statement 91';
  put_4_az_resource_action('hthuaui-link-2026082501', 'VIW', 'hth-account-linkage',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  v_stage := '03 statement 92';
  put_4_az_resource_action('hthuaui-api-2026082501', 'VIW', 'hth-api-service-mapping',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  v_stage := '03 statement 93';
  put_4_az_resource_action('hthuaui-review-2026082501', 'VIW', 'review-hth-user-access',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 94';
  put_4_az_resource_action('hthuasvc-search-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  v_stage := '03 statement 95';
  put_4_az_resource_action('hthuasvc-accts-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  v_stage := '03 statement 96';
  put_4_az_resource_action('hthuasvc-submit-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform');
  v_stage := '03 statement 97';
  put_4_az_resource_action('hthuasvc-submit-apr-20260825', 'APR',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve');
  v_stage := '03 statement 98';
  put_4_az_resource_action('hthuasvc-edit-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform');
  v_stage := '03 statement 99';
  put_4_az_resource_action('hthuasvc-edit-apr-2026082501', 'APR',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve');
  v_stage := '03 statement 100';
  put_4_az_resource_action('hthuasvc-delete-2026082501', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform');
  v_stage := '03 statement 101';
  put_4_az_resource_action('hthuasvc-delete-apr-20260825', 'APR',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve');
  v_stage := '03 statement 102';
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve');
  v_stage := '03 statement 103';
  FOR src IN (WITH candidates (ENTITLEMENT_ID,POLICY_ID) AS (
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
       )
    ) SELECT * FROM candidates) LOOP
    put_9_az_policy_ent_map(src.ENTITLEMENT_ID,src.POLICY_ID);
  END LOOP;
  v_stage := '03 statement 104';
  FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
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
        ) P ON P.SOURCE_TASK_ID = S.ID
    ) SELECT * FROM candidates) LOOP
    put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 105';
  FOR src IN (WITH candidates (TASK_ID,ASPECT,ENABLED) AS (
      SELECT P.TARGET_TASK_ID, A.ASPECT, A.ENABLED
        FROM DIGX_CM_TASK_ASPECTS A
        JOIN (
          SELECT 'UAT_N_CA' SOURCE_TASK_ID, 'UAT_N_HUA_NEW' TARGET_TASK_ID FROM DUAL
          UNION ALL
          SELECT 'UAT_N_UA', 'UAT_N_HUA_EDT' FROM DUAL
          UNION ALL
          SELECT 'UAT_N_DA', 'UAT_N_HUA_DEL' FROM DUAL
        ) P ON P.SOURCE_TASK_ID = A.TASK_ID
    ) SELECT * FROM candidates) LOOP
    put_7_cm_task_aspects(src.TASK_ID,src.ASPECT,src.ENABLED);
  END LOOP;
  v_stage := '03 statement 106';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT A.ID FROM
            (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
               FROM DIGX_CM_RESOURCE_TASK_REL) A),
         'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
         'UAT_N_HUA_NEW', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 107';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT A.ID FROM
            (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
               FROM DIGX_CM_RESOURCE_TASK_REL) A),
         'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
         'UAT_N_HUA_EDT', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 108';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT A.ID FROM
            (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
               FROM DIGX_CM_RESOURCE_TASK_REL) A),
         'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
         'UAT_N_HUA_DEL', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 109';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
     'HTH API Password generate', 'HTH API Password generate service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 110';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked',
     'HTH API Password masked', 'HTH API Password masked view service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 111';
  put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
     'HTH API Password reveal', 'HTH API Password reveal service', 'SVC', 'PRM',
     'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 112';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform',
       'HTH API Password generate perform', 'HTH API Password generate perform',
       'Generate or regenerate a one-time HTH API password setup code', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View',
       'HTH API Password masked view', 'HTH API Password masked view',
       'View masked HTH API password code lifecycle status', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform',
       'HTH API Password reveal perform', 'HTH API Password reveal perform',
       'Reveal plaintext HTH API password code (audit logged)', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 113';
  put_4_az_resource_action('hthapsvc-gen-2026083001', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform');
  v_stage := '03 statement 114';
  put_4_az_resource_action('hthapsvc-mask-2026083001', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View');
  v_stage := '03 statement 115';
  put_4_az_resource_action('hthapsvc-reveal-2026083001', 'PRM',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
          'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform');
  v_stage := '03 statement 116';
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View');
  put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform');
  v_stage := '03 statement 117';
  FOR src IN (WITH candidates (ENTITLEMENT_ID,POLICY_ID) AS (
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
       )
    ) SELECT * FROM candidates) LOOP
    put_9_az_policy_ent_map(src.ENTITLEMENT_ID,src.POLICY_ID);
  END LOOP;
  v_stage := '03 statement 118';
  put_6_cm_task('UAT_N_HAP_GEN', 'HTH API Password - Generate', 'UAT', 'Y', 'MAINTENANCE',
     'BO', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 119';
  put_6_cm_task('UAT_N_HAP_RVL', 'HTH API Password - Reveal', 'UAT', 'Y', 'MAINTENANCE',
     'BO', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
  v_stage := '03 statement 120';
  put_7_cm_task_aspects('UAT_N_HAP_GEN', 'audit', 'Y');
  put_7_cm_task_aspects('UAT_N_HAP_GEN', 'blackout', 'Y');
  put_7_cm_task_aspects('UAT_N_HAP_RVL', 'audit', 'Y');
  put_7_cm_task_aspects('UAT_N_HAP_RVL', 'blackout', 'Y');
  v_stage := '03 statement 121';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT A.ID FROM
            (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
               FROM DIGX_CM_RESOURCE_TASK_REL) A),
         'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
         'UAT_N_HAP_GEN', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 122';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT A.ID FROM
            (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
               FROM DIGX_CM_RESOURCE_TASK_REL) A),
         'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
         'UAT_N_HAP_RVL', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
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
  WHERE DECODE(T.NAME,S.NAME,0,1)=1 OR DECODE(T.PARENT_ID,S.PARENT_ID,0,1)=1 OR DECODE(T.EXECUTABLE,S.EXECUTABLE,0,1)=1 OR DECODE(T.TASK_TYPE,S.TASK_TYPE,0,1)=1 OR DECODE(T.MODULE_TYPE,S.MODULE_TYPE,0,1)=1 OR DECODE(T.OBJECT_STATUS,S.OBJECT_STATUS,0,1)=1
  WHEN NOT MATCHED THEN INSERT
    (ID, NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_STATUS, OBJECT_VERSION_NUMBER)
  VALUES
    (S.ID, S.NAME, S.PARENT_ID, S.EXECUTABLE, S.TASK_TYPE, S.MODULE_TYPE,
     'ofssuser', SYSDATE, 'ofssuser', SYSDATE, S.OBJECT_STATUS, 1);
  v_stage := '03 statement 124';
  put_7_cm_task_aspects('CM_N_HAP_SETUP', 'audit', 'Y');
  put_7_cm_task_aspects('CM_N_HAP_RESET', 'audit', 'Y');
  v_stage := '03 statement 125';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) END), 0) + 1
             FROM DIGX_CM_RESOURCE_TASK_REL),
         'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup',
         'CM_N_HAP_SETUP', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 126';
  FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT (SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) END), 0) + 1
             FROM DIGX_CM_RESOURCE_TASK_REL),
         'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset',
         'CM_N_HAP_RESET', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
    ) SELECT * FROM candidates) LOOP
    put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 127';
  put_1_az_resource('api-password', 'api-passwordDisplayName',
       'HTH API Password setup and reset page', 'UCN', 'PRM', NULL,
       'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  put_1_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status',
       'HTH API Password status', 'Read HTH API Password state and public policy',
       'SVC', 'PRM', NULL, 'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  put_1_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup',
       'Set up HTH API Password', 'Create the current HTH API user credential in the configured store',
       'SVC', 'PRM', NULL, 'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  put_1_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset',
       'Reset HTH API Password', 'Atomically replace the current HTH API user credential in the configured store',
       'SVC', 'PRM', NULL, 'system', SYSDATE, 'system', 'A', SYSDATE, 1);
  v_stage := '03 statement 128';
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View', 'View HTH API Password Status',
       'View HTH API Password Status', 'View current-user HTH API Password status',
       'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup_Perform', 'Set Up HTH API Password',
       'Set Up HTH API Password', 'Set up the current HTH API user password',
       'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset_Perform', 'Reset HTH API Password',
       'Reset HTH API Password', 'Reset the current HTH API user password',
       'system', SYSDATE, 'system', SYSDATE, 'A', 1);
  v_stage := '03 statement 129';
  put_4_az_resource_action('hthapipwdui-2026090701', 'VIW', 'api-password', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View');
  put_4_az_resource_action('hthapipwdstatus-2026090701', 'PRM',
            'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status',
            'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View');
  put_4_az_resource_action('hthapipwdsetup-2026090701', 'PRM',
            'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup',
            'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup_Perform');
  put_4_az_resource_action('hthapipwdreset-2026090701', 'PRM',
            'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset',
            'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset_Perform');
  v_stage := '03 statement 130';
  FOR src IN (WITH candidates (ENT_GROUP_ID,ENTITLEMENT_ID) AS (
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
        ) TARGET_ENT
    ) SELECT * FROM candidates) LOOP
    put_5_az_entgroup_ent_mappi(src.ENT_GROUP_ID,src.ENTITLEMENT_ID);
  END LOOP;
  v_stage := '03 statement 131';
  FOR src IN (WITH candidates (ENTITLEMENT_ID,POLICY_ID) AS (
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
        ) TARGET_ENT
    ) SELECT * FROM candidates) LOOP
    put_9_az_policy_ent_map(src.ENTITLEMENT_ID,src.POLICY_ID);
  END LOOP;
  v_stage := '03 statement 132';
  FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT 'UAT_N_HAP_REGEN','HTH API Password Code - Re-Generate',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
       FROM DIGX_CM_TASK WHERE ID='UAT_N_HAP_GEN'
    ) SELECT * FROM candidates) LOOP
    put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 133';
  put_7_cm_task_aspects('UAT_N_HAP_REGEN','audit','Y');
  v_stage := '03 statement 134';
  FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT 'MT_N_CUS_HTH','HTH User Management - Create',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
       FROM DIGX_CM_TASK WHERE ID='MT_N_CUS'
    ) SELECT * FROM candidates) LOOP
    put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 135';
  put_7_cm_task_aspects('MT_N_CUS_HTH','audit','Y');
  v_stage := '03 statement 136';
  FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT 'MT_N_UUS_HTH','HTH User Management - Edit',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
       FROM DIGX_CM_TASK WHERE ID='MT_N_UUS'
    ) SELECT * FROM candidates) LOOP
    put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 137';
  put_7_cm_task_aspects('MT_N_UUS_HTH','audit','Y');
  v_stage := '03 statement 138';
  FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
      SELECT 'MT_N_RUS_HTH','HTH User Management - View',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
       FROM DIGX_CM_TASK WHERE ID='MT_N_RUS'
    ) SELECT * FROM candidates) LOOP
    put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
  END LOOP;
  v_stage := '03 statement 139';
  put_7_cm_task_aspects('MT_N_RUS_HTH','audit','Y');
  -- End business SQL

  v_stage := '03_menu_and_policy verification';

  verify_step;
  FOR i IN 2..9 LOOP
    IF v_carry=1 THEN
      UPDATE HTH261221_FB_LOG j SET DATA_ID=(SELECT o.DATA_OBJECT_ID FROM USER_OBJECTS o
          WHERE o.OBJECT_ID=j.OBJ_ID AND o.OBJECT_TYPE='TABLE' AND o.OBJECT_NAME=j.ITEM)
        WHERE j.REC_TYPE='SHARED' AND j.ITEM=v_tables(i);
    ELSE
      INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,OBJ_ID,DATA_ID)
        SELECT 'SHARED',o.OBJECT_NAME,o.OBJECT_ID,o.DATA_OBJECT_ID
        FROM USER_OBJECTS o JOIN USER_TABLES t ON t.TABLE_NAME=o.OBJECT_NAME
        WHERE o.OBJECT_TYPE='TABLE' AND t.IOT_TYPE IS NULL AND t.PARTITIONED='NO'
          AND t.TABLE_NAME=v_tables(i);
    END IF;
    require_ok(SQL%ROWCOUNT=1,'Unexpected table '||v_tables(i));
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID) '
      ||'SELECT ''ADDED'', :t, ROWIDTOCHAR(s.ROWID) FROM '||v_tables(i)||' s '
      ||'WHERE NOT EXISTS (SELECT 1 FROM HTH261221_FB_LOG j WHERE j.REC_TYPE=''BEFORE'' '
      ||'AND j.ITEM=:k AND j.RID=ROWIDTOCHAR(s.ROWID))' USING v_tables(i),v_tables(i);
    table_content(v_tables(i),TRUE);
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
