-- 261221 | BCO | connect as the BCO owner | 05 day one config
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
    SELECT COUNT(*) INTO v_total FROM DIGX_CZ_FW_CONFIG_ALL_O WHERE PREFERENCE_NAME='DayOneConfig'
      AND DETERMINANT_VALUE='OBDX_BU' AND PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST'
      AND INSTR(','||REPLACE(UPPER(PROP_VALUE),' ','')||',',',HTH_API_SERVICE_SUBMIT_SUCCESS,')>0
      AND INSTR(','||REPLACE(UPPER(PROP_VALUE),' ','')||',',',HTH_API_SERVICE_DISABLE_SUCCESS,')>0
      AND INSTR(','||REPLACE(UPPER(PROP_VALUE),' ','')||',',',HTH_API_SERVICE_EDIT_SUCCESS,')>0;
    require_ok(v_total=1,'SMS dispatcher configuration');
  END;
  PROCEDURE put_1_fw_config_all_b(
      p_PROP_ID DIGX_FW_CONFIG_ALL_B.PROP_ID%TYPE,
      p_CATEGORY_ID DIGX_FW_CONFIG_ALL_B.CATEGORY_ID%TYPE,
      p_PROP_VALUE DIGX_FW_CONFIG_ALL_B.PROP_VALUE%TYPE,
      p_FACTORY_SHIPPED_FLAG DIGX_FW_CONFIG_ALL_B.FACTORY_SHIPPED_FLAG%TYPE,
      p_PROP_COMMENTS DIGX_FW_CONFIG_ALL_B.PROP_COMMENTS%TYPE,
      p_SUMMARY_TEXT DIGX_FW_CONFIG_ALL_B.SUMMARY_TEXT%TYPE,
      p_CREATED_BY DIGX_FW_CONFIG_ALL_B.CREATED_BY%TYPE,
      p_CREATION_DATE DIGX_FW_CONFIG_ALL_B.CREATION_DATE%TYPE,
      p_LAST_UPDATED_BY DIGX_FW_CONFIG_ALL_B.LAST_UPDATED_BY%TYPE,
      p_LAST_UPDATED_DATE DIGX_FW_CONFIG_ALL_B.LAST_UPDATED_DATE%TYPE,
      p_OBJECT_STATUS DIGX_FW_CONFIG_ALL_B.OBJECT_STATUS%TYPE,
      p_OBJECT_VERSION_NUMBER DIGX_FW_CONFIG_ALL_B.OBJECT_VERSION_NUMBER%TYPE,
      p_EDITABLE DIGX_FW_CONFIG_ALL_B.EDITABLE%TYPE,
      p_CATEGORY_DESCRIPTION DIGX_FW_CONFIG_ALL_B.CATEGORY_DESCRIPTION%TYPE) IS
    r DIGX_FW_CONFIG_ALL_B%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_FW_CONFIG_ALL_B t
       WHERE (t.PROP_ID=p_PROP_ID OR (t.PROP_ID IS NULL AND p_PROP_ID IS NULL))
        AND (t.CATEGORY_ID=p_CATEGORY_ID OR (t.CATEGORY_ID IS NULL AND p_CATEGORY_ID IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_FW_CONFIG_ALL_B (PROP_ID,CATEGORY_ID,PROP_VALUE,FACTORY_SHIPPED_FLAG,PROP_COMMENTS,SUMMARY_TEXT,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER,EDITABLE,CATEGORY_DESCRIPTION)
          VALUES (p_PROP_ID,p_CATEGORY_ID,p_PROP_VALUE,p_FACTORY_SHIPPED_FLAG,p_PROP_COMMENTS,p_SUMMARY_TEXT,p_CREATED_BY,p_CREATION_DATE,p_LAST_UPDATED_BY,p_LAST_UPDATED_DATE,p_OBJECT_STATUS,p_OBJECT_VERSION_NUMBER,p_EDITABLE,p_CATEGORY_DESCRIPTION);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_FW_CONFIG_ALL_B business key');
    END;
    require_ok(((r.PROP_VALUE=p_PROP_VALUE) OR (r.PROP_VALUE IS NULL AND p_PROP_VALUE IS NULL))
      AND ((r.FACTORY_SHIPPED_FLAG=p_FACTORY_SHIPPED_FLAG) OR (r.FACTORY_SHIPPED_FLAG IS NULL AND p_FACTORY_SHIPPED_FLAG IS NULL))
      AND ((r.PROP_COMMENTS=p_PROP_COMMENTS) OR (r.PROP_COMMENTS IS NULL AND p_PROP_COMMENTS IS NULL))
      AND ((r.SUMMARY_TEXT=p_SUMMARY_TEXT) OR (r.SUMMARY_TEXT IS NULL AND p_SUMMARY_TEXT IS NULL))
      AND ((r.OBJECT_STATUS=p_OBJECT_STATUS) OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
      AND ((r.EDITABLE=p_EDITABLE) OR (r.EDITABLE IS NULL AND p_EDITABLE IS NULL))
      AND ((r.CATEGORY_DESCRIPTION=p_CATEGORY_DESCRIPTION) OR (r.CATEGORY_DESCRIPTION IS NULL AND p_CATEGORY_DESCRIPTION IS NULL)),
      'Conflicting existing DIGX_FW_CONFIG_ALL_B row');
  END;
  PROCEDURE put_2_fw_config_all_o(
      p_PROP_ID DIGX_FW_CONFIG_ALL_O.PROP_ID%TYPE,
      p_PREFERENCE_NAME DIGX_FW_CONFIG_ALL_O.PREFERENCE_NAME%TYPE,
      p_PROP_VALUE DIGX_FW_CONFIG_ALL_O.PROP_VALUE%TYPE,
      p_DETERMINANT_VALUE DIGX_FW_CONFIG_ALL_O.DETERMINANT_VALUE%TYPE,
      p_CREATED_BY DIGX_FW_CONFIG_ALL_O.CREATED_BY%TYPE,
      p_CREATION_DATE DIGX_FW_CONFIG_ALL_O.CREATION_DATE%TYPE,
      p_LAST_UPDATED_BY DIGX_FW_CONFIG_ALL_O.LAST_UPDATED_BY%TYPE,
      p_LAST_UPDATED_DATE DIGX_FW_CONFIG_ALL_O.LAST_UPDATED_DATE%TYPE) IS
    r DIGX_FW_CONFIG_ALL_O%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_FW_CONFIG_ALL_O t
       WHERE (t.PROP_ID=p_PROP_ID OR (t.PROP_ID IS NULL AND p_PROP_ID IS NULL))
        AND (t.PREFERENCE_NAME=p_PREFERENCE_NAME OR (t.PREFERENCE_NAME IS NULL AND p_PREFERENCE_NAME IS NULL))
        AND (t.DETERMINANT_VALUE=p_DETERMINANT_VALUE OR (t.DETERMINANT_VALUE IS NULL AND p_DETERMINANT_VALUE IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_FW_CONFIG_ALL_O (PROP_ID,PREFERENCE_NAME,PROP_VALUE,DETERMINANT_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE)
          VALUES (p_PROP_ID,p_PREFERENCE_NAME,p_PROP_VALUE,p_DETERMINANT_VALUE,p_CREATED_BY,p_CREATION_DATE,p_LAST_UPDATED_BY,p_LAST_UPDATED_DATE);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_FW_CONFIG_ALL_O business key');
    END;
    require_ok(((r.PROP_VALUE=p_PROP_VALUE) OR (r.PROP_VALUE IS NULL AND p_PROP_VALUE IS NULL)),
      'Conflicting existing DIGX_FW_CONFIG_ALL_O row');
  END;
BEGIN
  LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT;
  IF scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='CARRY'!')>0 THEN
    LOCK TABLE DIGX_CZ_FW_CONFIG_ALL_O,
    DIGX_FW_CONFIG_ALL_B,
    DIGX_FW_CONFIG_ALL_O IN EXCLUSIVE MODE NOWAIT;
  END IF;
  inspect_journal(TRUE);
  require_ok(v_pending=0 OR 5=2,'Run BCO 02 to verify earlier adapter settings');
  require_ok(v_last>=4,'Run BCO files in numerical order from 01');

  IF v_last>=5 THEN
  verify_step;
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_05|ALREADY_APPLIED');
    RETURN;
  END IF;

  -- Record only this file's changes, in the same transaction as its completion marker.
  v_stage := '05_day_one_config snapshot';
  IF v_carry=0 THEN
    LOCK TABLE DIGX_CZ_FW_CONFIG_ALL_O,
    DIGX_FW_CONFIG_ALL_B,
    DIGX_FW_CONFIG_ALL_O IN EXCLUSIVE MODE NOWAIT;
  END IF;
  FOR i IN 12..14 LOOP
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID) '
      ||'SELECT ''BEFORE'', :t, ROWIDTOCHAR(ROWID) FROM '||v_tables(i) USING v_tables(i);
  END LOOP;
  INSERT INTO HTH261221_FB_CFG (RID, PROP_ID, PREFERENCE_NAME, DETERMINANT_VALUE, PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  SELECT ROWIDTOCHAR(ROWID), PROP_ID, PREFERENCE_NAME, DETERMINANT_VALUE, PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE FROM DIGX_FW_CONFIG_ALL_O original_row
   WHERE ((PROP_ID = 'TAB_CHANGE_TASK_CODES' AND PREFERENCE_NAME = 'DayOneConfig' AND DETERMINANT_VALUE = 'OBDX_BU')
      OR (PROP_ID = 'CRM_ALLOWED_TASK_CODES' AND PREFERENCE_NAME = 'CRMConfiguration' AND DETERMINANT_VALUE = 'N'))
     AND NOT EXISTS (SELECT 1 FROM HTH261221_FB_CFG b WHERE b.RID=ROWIDTOCHAR(original_row.ROWID))
     AND NOT EXISTS (SELECT 1 FROM HTH261221_FB_LOG l WHERE l.REC_TYPE='ADDED'
       AND l.ITEM='DIGX_FW_CONFIG_ALL_O' AND l.RID=ROWIDTOCHAR(original_row.ROWID));
  INSERT INTO HTH261221_FB_CZCFG (RID, PROP_ID, PREFERENCE_NAME, DETERMINANT_VALUE, PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  SELECT ROWIDTOCHAR(ROWID), PROP_ID, PREFERENCE_NAME, DETERMINANT_VALUE, PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE FROM DIGX_CZ_FW_CONFIG_ALL_O original_row
   WHERE (PROP_ID IN ('SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST',
                     'ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
     AND PREFERENCE_NAME = 'DayOneConfig' AND DETERMINANT_VALUE = 'OBDX_BU')
     AND NOT EXISTS (SELECT 1 FROM HTH261221_FB_CZCFG b WHERE b.RID=ROWIDTOCHAR(original_row.ROWID))
     AND NOT EXISTS (SELECT 1 FROM HTH261221_FB_LOG l WHERE l.REC_TYPE='ADDED'
       AND l.ITEM='DIGX_CZ_FW_CONFIG_ALL_O' AND l.RID=ROWIDTOCHAR(original_row.ROWID));
  check_certificate(FALSE);
  SELECT CASE WHEN N=0 THEN 1 ELSE 0 END INTO v_ok
  FROM (SELECT COUNT(*) N FROM (
   SELECT PROP_ID FROM DIGX_CZ_FW_CONFIG_ALL_O
   WHERE PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
     AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
   GROUP BY PROP_ID HAVING COUNT(*)<>1 OR MIN(NVL(PROP_VALUE,'?')) NOT IN ('Y','N')
  ));
  require_ok(v_ok=1, 'Invalid onboarding flags');
  -- Begin business SQL
  v_stage := '05 statement 1';
  put_1_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management submit approval','assembler class for Host to Host Management submit approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);
  v_stage := '05 statement 2';
  put_2_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);
  v_stage := '05 statement 3';
  put_1_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management edit approval','assembler class for Host to Host Management edit approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);
  v_stage := '05 statement 4';
  put_2_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);
  v_stage := '05 statement 5';
  put_1_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management disable approval','assembler class for Host to Host Management disable approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);
  v_stage := '05 statement 6';
  put_2_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);
  v_stage := '05 statement 7';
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
  WHERE DECODE(T.PROP_VALUE,CASE
        WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL THEN 'PP_N_HTH_ENB,PP_N_HTH_EDT,PP_N_HTH_DIS'
        ELSE T.PROP_VALUE
          || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_ENB') = 0 THEN ',PP_N_HTH_ENB' ELSE '' END
          || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_EDT') = 0 THEN ',PP_N_HTH_EDT' ELSE '' END
          || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_DIS') = 0 THEN ',PP_N_HTH_DIS' ELSE '' END
      END,0,1)=1
  WHEN NOT MATCHED THEN INSERT (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES (S.PROP_ID, S.PREFERENCE_NAME, 'PP_N_HTH_ENB,PP_N_HTH_EDT,PP_N_HTH_DIS', S.DETERMINANT_VALUE, 'system', SYSDATE, 'system', SYSDATE);
  v_stage := '05 statement 8';
  put_1_fw_config_all_b('HTH_MANAGEMENT_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
  v_stage := '05 statement 9';
  put_1_fw_config_all_b('HTH_MANAGEMENT_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementApiRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
  v_stage := '05 statement 10';
  put_1_fw_config_all_b('HTH_UAM_CLIENT_REGISTRY_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUamClientRegistryRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
  v_stage := '05 statement 11';
  put_1_fw_config_all_b('HTH_REQUEST_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
  v_stage := '05 statement 12';
  put_1_fw_config_all_b('HTH_REQUEST_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestApiRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
  v_stage := '05 statement 13';
  put_1_fw_config_all_b('HTH_API_MASTER_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiMasterRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
  v_stage := '05 statement 14';
  put_1_fw_config_all_b('HTH_API_URI_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiUriRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
  v_stage := '05 statement 15';
  put_2_fw_config_all_o('HTH_MANAGEMENT_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 16';
  put_2_fw_config_all_o('HTH_MANAGEMENT_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementApiRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 17';
  put_2_fw_config_all_o('HTH_UAM_CLIENT_REGISTRY_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUamClientRegistryRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 18';
  put_2_fw_config_all_o('HTH_REQUEST_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 19';
  put_2_fw_config_all_o('HTH_REQUEST_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestApiRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 20';
  put_2_fw_config_all_o('HTH_API_MASTER_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiMasterRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 21';
  put_2_fw_config_all_o('HTH_API_URI_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiUriRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 22';
  IF NOT v_cert_exists(6) THEN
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
  END IF;
  v_stage := '05 statement 23';
  IF NOT v_cert_exists(7) THEN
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
  END IF;
  v_stage := '05 statement 24';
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
  WHERE DECODE(T.PROP_VALUE,CASE
        WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL THEN 'PP_N_HTH_CERT_UPL'
        ELSE T.PROP_VALUE
          || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_CERT_UPL') = 0 THEN ',PP_N_HTH_CERT_UPL' ELSE '' END
      END,0,1)=1
  WHEN NOT MATCHED THEN INSERT (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES (S.PROP_ID, S.PREFERENCE_NAME, 'PP_N_HTH_CERT_UPL', S.DETERMINANT_VALUE, 'system', SYSDATE, 'system', SYSDATE);
  v_stage := '05 statement 25';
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
  WHERE DECODE(T.PROP_VALUE,CASE
        WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL THEN 'PP_N_HTH_CERT_UPL'
        ELSE T.PROP_VALUE
          || CASE WHEN INSTR(T.PROP_VALUE, 'PP_N_HTH_CERT_UPL') = 0 THEN '~PP_N_HTH_CERT_UPL' ELSE '' END
      END,0,1)=1
  WHEN NOT MATCHED THEN INSERT (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES (S.PROP_ID, S.PREFERENCE_NAME, 'PP_N_HTH_CERT_UPL', S.DETERMINANT_VALUE, 'system', SYSDATE, 'system', SYSDATE);
  v_stage := '05 statement 26';
  put_1_fw_config_all_b(
    'HTH_CERTIFICATE_LOCAL_REPOSITORY_ADAPTER',
    'repositoryadapterconfig',
    'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRepositoryAdapter',
    'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
    null, null, 'N', null
  );
  v_stage := '05 statement 27';
  put_1_fw_config_all_b(
    'HTH_CERTIFICATE_REQUEST_LOCAL_REPOSITORY_ADAPTER',
    'repositoryadapterconfig',
    'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRequestRepositoryAdapter',
    'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
    null, null, 'N', null
  );
  v_stage := '05 statement 28';
  put_2_fw_config_all_o(
    'HTH_CERTIFICATE_LOCAL_REPOSITORY_ADAPTER',
    'RepositoryAdapterFactories',
    'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRepositoryAdapter',
    'OBDX_BU',
    'ofssuser', SYSDATE, 'ofssuser', SYSDATE
  );
  v_stage := '05 statement 29';
  put_2_fw_config_all_o(
    'HTH_CERTIFICATE_REQUEST_LOCAL_REPOSITORY_ADAPTER',
    'RepositoryAdapterFactories',
    'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRequestRepositoryAdapter',
    'OBDX_BU',
    'ofssuser', SYSDATE, 'ofssuser', SYSDATE
  );
  v_stage := '05 statement 30';
  put_1_fw_config_all_b(
    'HTH_USER_PROFILE_LOCAL_REPOSITORY_ADAPTER',
    'repositoryadapterconfig',
    'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserProfileRepositoryAdapter',
    'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
    null, null, 'N', null
  );
  v_stage := '05 statement 31';
  put_2_fw_config_all_o(
    'HTH_USER_PROFILE_LOCAL_REPOSITORY_ADAPTER',
    'RepositoryAdapterFactories',
    'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserProfileRepositoryAdapter',
    'OBDX_BU',
    'ofssuser', SYSDATE, 'ofssuser', SYSDATE
  );
  v_stage := '05 statement 32';
  put_1_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
       'approval_assembler',
       'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
       'N', 'assembler class for HTH User Access submit approval',
       'assembler class for HTH User Access submit approval', 'system', SYSDATE,
       'system', SYSDATE, 'A', 1, 'N', NULL);
  put_1_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
       'approval_assembler',
       'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
       'N', 'assembler class for HTH User Access edit approval',
       'assembler class for HTH User Access edit approval', 'system', SYSDATE,
       'system', SYSDATE, 'A', 1, 'N', NULL);
  put_1_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
       'approval_assembler',
       'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
       'N', 'assembler class for HTH User Access delete approval',
       'assembler class for HTH User Access delete approval', 'system', SYSDATE,
       'system', SYSDATE, 'A', 1, 'N', NULL);
  v_stage := '05 statement 33';
  put_2_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
       'ApprovalAssemblers',
       'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
       '01', 'system', SYSDATE, 'system', SYSDATE);
  put_2_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
       'ApprovalAssemblers',
       'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
       '01', 'system', SYSDATE, 'system', SYSDATE);
  put_2_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
       'ApprovalAssemblers',
       'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
       '01', 'system', SYSDATE, 'system', SYSDATE);
  v_stage := '05 statement 34';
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
  WHERE DECODE(T.PROP_VALUE,CASE
        WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL
          THEN 'UAT_N_HUA_NEW,UAT_N_HUA_EDT,UAT_N_HUA_DEL'
        ELSE T.PROP_VALUE
          || CASE WHEN INSTR(T.PROP_VALUE, 'UAT_N_HUA_NEW') = 0 THEN ',UAT_N_HUA_NEW' ELSE '' END
          || CASE WHEN INSTR(T.PROP_VALUE, 'UAT_N_HUA_EDT') = 0 THEN ',UAT_N_HUA_EDT' ELSE '' END
          || CASE WHEN INSTR(T.PROP_VALUE, 'UAT_N_HUA_DEL') = 0 THEN ',UAT_N_HUA_DEL' ELSE '' END
      END,0,1)=1
  WHEN NOT MATCHED THEN INSERT
    (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES
    (S.PROP_ID, S.PREFERENCE_NAME,
     'UAT_N_HUA_NEW,UAT_N_HUA_EDT,UAT_N_HUA_DEL', S.DETERMINANT_VALUE,
     'system', SYSDATE, 'system', SYSDATE);
  v_stage := '05 statement 35';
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
  WHERE DECODE(T.PROP_VALUE,CASE
        WHEN T.PROP_VALUE IS NULL OR TRIM(T.PROP_VALUE) IS NULL
          THEN 'UAT_N_HUA_NEW~UAT_N_HUA_EDT~UAT_N_HUA_DEL'
        ELSE T.PROP_VALUE
          || CASE WHEN INSTR('~' || T.PROP_VALUE || '~', '~UAT_N_HUA_NEW~') = 0
               THEN '~UAT_N_HUA_NEW' ELSE '' END
          || CASE WHEN INSTR('~' || T.PROP_VALUE || '~', '~UAT_N_HUA_EDT~') = 0
               THEN '~UAT_N_HUA_EDT' ELSE '' END
          || CASE WHEN INSTR('~' || T.PROP_VALUE || '~', '~UAT_N_HUA_DEL~') = 0
               THEN '~UAT_N_HUA_DEL' ELSE '' END
      END,0,1)=1
  WHEN NOT MATCHED THEN INSERT
    (PROP_ID, PREFERENCE_NAME, PROP_VALUE, DETERMINANT_VALUE, CREATED_BY,
     CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATED_DATE)
  VALUES
    (S.PROP_ID, S.PREFERENCE_NAME,
     'UAT_N_HUA_NEW~UAT_N_HUA_EDT~UAT_N_HUA_DEL', S.DETERMINANT_VALUE,
     'system', SYSDATE, 'system', SYSDATE);
  v_stage := '05 statement 36';
  put_1_fw_config_all_b('HTH_USER_ACCESS_ACCOUNT_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
       'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountRepositoryAdapter',
       'N', 'Persists effective HTH user account grants and performs summary/runtime lookups.',
       'HTH user account grant repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
       NULL, 1, 'N', NULL);
  put_1_fw_config_all_b('HTH_USER_ACCESS_ACCOUNT_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
       'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountApiRepositoryAdapter',
       'N', 'Persists effective API grants under an HTH user account grant.',
       'HTH account API grant repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
       NULL, 1, 'N', NULL);
  v_stage := '05 statement 37';
  put_2_fw_config_all_o('HTH_USER_ACCESS_ACCOUNT_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
       'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountRepositoryAdapter',
       'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  put_2_fw_config_all_o('HTH_USER_ACCESS_ACCOUNT_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
       'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountApiRepositoryAdapter',
       'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 38';
  put_1_fw_config_all_b('HTH_API_PASSWORD_CODE_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
       'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiPasswordCodeRepositoryAdapter',
       'N', 'Persists one-time HTH API password setup codes and their approval-driven lifecycle.',
       'HTH API password code repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
       NULL, 1, 'N', NULL);
  v_stage := '05 statement 39';
  put_2_fw_config_all_o('HTH_API_PASSWORD_CODE_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
       'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiPasswordCodeRepositoryAdapter',
       'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
  v_stage := '05 statement 40';
  INSERT INTO DIGX_CZ_FW_CONFIG_ALL_O
   (PROP_ID,PREFERENCE_NAME,PROP_VALUE,DETERMINANT_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE)
   SELECT 'SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST','DayOneConfig','INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC','OBDX_BU',USER,SYSDATE,USER,SYSDATE FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_CZ_FW_CONFIG_ALL_O WHERE PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU');
  v_stage := '05 statement 41';
  UPDATE DIGX_CZ_FW_CONFIG_ALL_O SET PROP_VALUE=NVL(PROP_VALUE,'INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC') || ',HTH_API_SERVICE_SUBMIT_SUCCESS',
   LAST_UPDATED_BY=USER,LAST_UPDATED_DATE=SYSDATE
   WHERE PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
   AND INSTR(',' || REPLACE(UPPER(PROP_VALUE),' ','') || ',', ',HTH_API_SERVICE_SUBMIT_SUCCESS,')=0;
  v_stage := '05 statement 42';
  UPDATE DIGX_CZ_FW_CONFIG_ALL_O SET PROP_VALUE=NVL(PROP_VALUE,'INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC') || ',HTH_API_SERVICE_DISABLE_SUCCESS',
   LAST_UPDATED_BY=USER,LAST_UPDATED_DATE=SYSDATE
   WHERE PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
   AND INSTR(',' || REPLACE(UPPER(PROP_VALUE),' ','') || ',', ',HTH_API_SERVICE_DISABLE_SUCCESS,')=0;
  v_stage := '05 statement 43';
  UPDATE DIGX_CZ_FW_CONFIG_ALL_O SET PROP_VALUE=NVL(PROP_VALUE,'INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC') || ',HTH_API_SERVICE_EDIT_SUCCESS',
   LAST_UPDATED_BY=USER,LAST_UPDATED_DATE=SYSDATE
   WHERE PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
   AND INSTR(',' || REPLACE(UPPER(PROP_VALUE),' ','') || ',', ',HTH_API_SERVICE_EDIT_SUCCESS,')=0;
  -- End business SQL
  -- Install missing settings as disabled. Never reset an existing switch.
  INSERT INTO DIGX_CZ_FW_CONFIG_ALL_O
    (PROP_ID,PREFERENCE_NAME,PROP_VALUE,DETERMINANT_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE)
  SELECT f.PROP_ID,'DayOneConfig','N','OBDX_BU',USER,SYSDATE,USER,SYSDATE
  FROM (SELECT 'ENABLE_HTH_CM_ONBOARDING' PROP_ID FROM DUAL
        UNION ALL SELECT 'ENABLE_HTH_BM_ONBOARDING' FROM DUAL) f
  WHERE NOT EXISTS (SELECT 1 FROM DIGX_CZ_FW_CONFIG_ALL_O c WHERE c.PROP_ID=f.PROP_ID
      AND c.PREFERENCE_NAME='DayOneConfig' AND c.DETERMINANT_VALUE='OBDX_BU');

  -- Keep the original values and the installed state for safe recovery after UI changes.
  -- Defer V3-only column resolution until the journal version has passed validation.
  EXECUTE IMMEDIATE q'!MERGE INTO HTH261221_FB_CZCFG b
  USING (SELECT ROWIDTOCHAR(ROWID) RID, PROP_ID,PREFERENCE_NAME,DETERMINANT_VALUE,PROP_VALUE,
                LAST_UPDATED_BY,LAST_UPDATED_DATE
           FROM DIGX_CZ_FW_CONFIG_ALL_O
          WHERE PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
            AND (PROP_ID IN ('SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST',
                             'ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
              OR ROWIDTOCHAR(ROWID) IN (SELECT RID FROM HTH261221_FB_CZCFG))) c
  ON (b.RID=c.RID)
  WHEN MATCHED THEN UPDATE SET b.INSTALLED_VALUE=c.PROP_VALUE,
    b.INSTALLED_BY=c.LAST_UPDATED_BY,b.INSTALLED_DATE=c.LAST_UPDATED_DATE
  WHEN NOT MATCHED THEN INSERT (RID,PROP_ID,PREFERENCE_NAME,DETERMINANT_VALUE,PROP_VALUE,
    LAST_UPDATED_BY,LAST_UPDATED_DATE,INSTALLED_VALUE,INSTALLED_BY,INSTALLED_DATE)
    VALUES (c.RID,c.PROP_ID,c.PREFERENCE_NAME,c.DETERMINANT_VALUE,c.PROP_VALUE,
      c.LAST_UPDATED_BY,c.LAST_UPDATED_DATE,c.PROP_VALUE,c.LAST_UPDATED_BY,c.LAST_UPDATED_DATE)!';
  check_settings;

  v_stage := '05_day_one_config verification';
  check_certificate(TRUE);
  verify_step;
  FOR i IN 12..14 LOOP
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
    SELECT 'STEP','05_day_one_config',
      (SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED')-v_added,
      (SELECT COUNT(*) FROM HTH261221_FB_CFG)+(SELECT COUNT(*) FROM HTH261221_FB_CZCFG)
        +(SELECT COUNT(*) FROM HTH261221_FB_TASK)-v_backups FROM DUAL;
  UPDATE HTH261221_FB_LOG SET ITEM='HTH261221:PARTIAL' WHERE REC_TYPE='RELEASE';
  require_ok(SQL%ROWCOUNT=1,'Missing BCO release marker');
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_05|APPLIED');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20622,'HTH 261221 BCO stopped at '||v_stage||'. See original error.',TRUE);
END;
/
