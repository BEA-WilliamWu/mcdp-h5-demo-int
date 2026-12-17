-- 261221 | BCO | Approved rollback only | Restore completed BCO steps before reopening traffic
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
  c_build CONSTANT VARCHAR2(24) := '7ac06b81e5a1f19d491fd3a5';
  v_done NUMBER := 0;
  children_first SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'DIGX_EP_EVT_REC_B', 'DIGX_EP_MSG_SRC_B', 'DIGX_EP_ACT_EVT_ACN_B',
    'DIGX_EP_MSG_TMPL_B', 'DIGX_EP_ACT_EVT_B', 'DIGX_PM_EVENT_ALL_B',
    'DIGX_EP_ACT_B', 'DIGX_AU_MAPPING_PARAM', 'DIGX_AU_MAPPING',
    'DIGX_AZ_POLICY_ENT_MAP', 'DIGX_AZ_ENTGROUP_ENT_MAPPING', 'DIGX_AZ_RESOURCE_ACTION',
    'DIGX_CM_RESOURCE_TASK_REL', 'DIGX_CM_TASK_ASPECTS', 'DIGX_MD_SERVICE_ATTR',
    'DIGX_AZ_ENTITLEMENT', 'DIGX_AZ_RESOURCE', 'DIGX_CM_TASK',
    'DIGX_FW_ERROR_MESSAGES', 'DIGX_FW_CONFIG_ADAPTER_PROP_B', 'DIGX_CZ_FW_CONFIG_ALL_O',
    'DIGX_FW_CONFIG_ALL_O', 'DIGX_FW_CONFIG_ALL_B');
  aux SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'HTH261221_FB_TASK','HTH261221_FB_CZCFG','HTH261221_FB_CFG','HTH261221_FB_LOG');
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

  -- Earlier split and numbered journals have row IDs but no saved content digests.
  -- Validate those claims against the release before enabling content verification.
  PROCEDURE upgrade_content IS
    TYPE check_set IS TABLE OF BOOLEAN INDEX BY VARCHAR2(100);
    pending check_set;
    tables_used check_set;
    tracked SYS_REFCURSOR;
    t VARCHAR2(30);
    rid VARCHAR2(18);
    idx VARCHAR2(100);
    n NUMBER;
    needs_inputs NUMBER := 0;
    FUNCTION needs_check(tab VARCHAR2, row_id VARCHAR2) RETURN BOOLEAN IS
    BEGIN
      RETURN pending.EXISTS(tab||'/'||row_id);
    END;
    PROCEDURE recognize(tab VARCHAR2, row_id VARCHAR2) IS
    BEGIN
      IF needs_check(tab,row_id) THEN pending(tab||'/'||row_id):=TRUE; END IF;
    END;
    PROCEDURE adapter(host VARCHAR2,txn VARCHAR2,prop VARCHAR2,expected VARCHAR2) IS
    BEGIN
      FOR r IN (SELECT ROWIDTOCHAR(d.ROWID) AS physical_id,d.*
          FROM DIGX_FW_CONFIG_ADAPTER_PROP_B d
         WHERE d.HOST_ID=host AND d.TRANSACTION_TYPE=txn AND d.PROP_ID=prop) LOOP
        IF needs_check('DIGX_FW_CONFIG_ADAPTER_PROP_B',r.physical_id) THEN
          require_ok(r.OBJECT_STATUS='A' AND r.OBJECT_VERSION_NUMBER=1 AND r.PROP_VALUE IS NOT NULL
            AND (expected IS NULL OR r.PROP_VALUE=expected),
            'Missing or modified release row in DIGX_FW_CONFIG_ADAPTER_PROP_B');
          -- Only the prepared 02 knows the four environment-specific values.
          IF expected IS NULL THEN needs_inputs:=1; END IF;
          recognize('DIGX_FW_CONFIG_ADAPTER_PROP_B',r.physical_id);
        END IF;
      END LOOP;
    END;
    -- Two task overrides are derived from the original BCO card task.
    PROCEDURE task_settings IS
      matched NUMBER;
    BEGIN
      FOR r IN (
        SELECT ROWIDTOCHAR(c.ROWID) physical_id FROM DIGX_CM_TASK c JOIN DIGX_CM_TASK src ON src.ID='CM_N_CC'
         WHERE c.ID IN ('CM_N_HAP_SETUP','CM_N_HAP_RESET')
           AND c.NAME=CASE c.ID WHEN 'CM_N_HAP_SETUP' THEN 'Set Up HTH API Password'
                       ELSE 'Reset HTH API Password' END
           AND DECODE(c.PARENT_ID,src.PARENT_ID,1,0)=1 AND DECODE(c.EXECUTABLE,src.EXECUTABLE,1,0)=1
           AND DECODE(c.TASK_TYPE,src.TASK_TYPE,1,0)=1 AND DECODE(c.MODULE_TYPE,src.MODULE_TYPE,1,0)=1
           AND DECODE(c.OBJECT_STATUS,src.OBJECT_STATUS,1,0)=1
           AND c.LAST_UPDATED_BY='ofssuser' AND c.OBJECT_VERSION_NUMBER=1) LOOP
        recognize('DIGX_CM_TASK',r.physical_id);
      END LOOP;
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_TASK b
        JOIN DIGX_CM_TASK c ON c.ROWID=CHARTOROWID(b.RID) AND c.ID=b.ID
        WHERE b.ID IN ('CM_N_HAP_SETUP','CM_N_HAP_RESET') AND (
          (DECODE(c.NAME,b.NAME,1,0)=1 AND DECODE(c.PARENT_ID,b.PARENT_ID,1,0)=1
           AND DECODE(c.EXECUTABLE,b.EXECUTABLE,1,0)=1 AND DECODE(c.TASK_TYPE,b.TASK_TYPE,1,0)=1
           AND DECODE(c.MODULE_TYPE,b.MODULE_TYPE,1,0)=1 AND DECODE(c.OBJECT_STATUS,b.OBJECT_STATUS,1,0)=1
           AND DECODE(c.OBJECT_VERSION_NUMBER,b.OBJECT_VERSION_NUMBER,1,0)=1
           AND DECODE(c.LAST_UPDATED_BY,b.LAST_UPDATED_BY,1,0)=1
           AND DECODE(c.LAST_UPDATED_DATE,b.LAST_UPDATED_DATE,1,0)=1)
          OR (c.NAME=CASE c.ID WHEN 'CM_N_HAP_SETUP' THEN 'Set Up HTH API Password'
                       ELSE 'Reset HTH API Password' END AND c.LAST_UPDATED_BY='ofssuser'
           AND c.OBJECT_VERSION_NUMBER=NVL(b.OBJECT_VERSION_NUMBER,0)+1
           AND EXISTS (SELECT 1 FROM DIGX_CM_TASK src WHERE src.ID='CM_N_CC'
             AND DECODE(c.PARENT_ID,src.PARENT_ID,1,0)=1 AND DECODE(c.EXECUTABLE,src.EXECUTABLE,1,0)=1
             AND DECODE(c.TASK_TYPE,src.TASK_TYPE,1,0)=1 AND DECODE(c.MODULE_TYPE,src.MODULE_TYPE,1,0)=1
             AND DECODE(c.OBJECT_STATUS,src.OBJECT_STATUS,1,0)=1)))!' INTO matched;
      require_ok(matched=scalar_count('SELECT COUNT(*) FROM HTH261221_FB_TASK'),
        'Changed earlier task or missing original task');
    END;

    -- Derive allowed list values from the saved original. An earlier file could have
    -- stopped after any of its appends. Never accept arbitrary suffixes.
    FUNCTION allowed_list(prop VARCHAR2, original VARCHAR2, actual VARCHAR2) RETURN BOOLEAN IS
      candidate VARCHAR2(32767);
      sep VARCHAR2(1) := CASE WHEN prop='CRM_ALLOWED_TASK_CODES' THEN '~' ELSE ',' END;
      sms_default CONSTANT VARCHAR2(250) :=
        'INWARD_REMITTANCE_ALERT_SUCCESS,TD_MODE1_NOTIFICATION,TD_MODE1_NOTIFICATION_SMS_EN,TD_MODE1_NOTIFICATION_SMS_TC,TD_MODE1_NOTIFICATION_SMS_SC';
      PROCEDURE append_key(k VARCHAR2) IS
      BEGIN
        IF TRIM(candidate) IS NULL THEN candidate:=k;
        -- Recognize the original installer's substring tests only on the old journal.
        -- Step 05 separately checks complete codes and can append an overlooked entry.
        ELSIF prop='TAB_CHANGE_TASK_CODES' OR (prop='CRM_ALLOWED_TASK_CODES' AND k='PP_N_HTH_CERT_UPL') THEN
          IF INSTR(candidate,k)=0 THEN candidate:=candidate||sep||k; END IF;
        ELSIF prop='CRM_ALLOWED_TASK_CODES' THEN
          IF INSTR(sep||candidate||sep,sep||k||sep)=0 THEN candidate:=candidate||sep||k; END IF;
        ELSIF INSTR(sep||REPLACE(UPPER(candidate),' ','')||sep,sep||k||sep)=0 THEN
          candidate:=candidate||sep||k;
        END IF;
      END;
    BEGIN
      IF actual=original OR (actual IS NULL AND original IS NULL) THEN RETURN TRUE; END IF;
      IF prop='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST' THEN
        FOR choice IN 0..7 LOOP
          candidate:=NVL(original,sms_default);
          IF BITAND(choice,1)=1 THEN append_key('HTH_API_SERVICE_SUBMIT_SUCCESS'); END IF;
          IF BITAND(choice,2)=2 THEN append_key('HTH_API_SERVICE_DISABLE_SUCCESS'); END IF;
          IF BITAND(choice,4)=4 THEN append_key('HTH_API_SERVICE_EDIT_SUCCESS'); END IF;
          IF actual=candidate THEN RETURN TRUE; END IF;
        END LOOP;
      ELSIF prop IN ('TAB_CHANGE_TASK_CODES','CRM_ALLOWED_TASK_CODES') THEN
        FOR choice IN 1..7 LOOP
          candidate:=original;
          IF prop='TAB_CHANGE_TASK_CODES' AND BITAND(choice,4)=4 THEN
            append_key('PP_N_HTH_ENB'); append_key('PP_N_HTH_EDT'); append_key('PP_N_HTH_DIS');
          END IF;
          IF BITAND(choice,1)=1 THEN append_key('PP_N_HTH_CERT_UPL'); END IF;
          IF BITAND(choice,2)=2 THEN
            append_key('UAT_N_HUA_NEW'); append_key('UAT_N_HUA_EDT'); append_key('UAT_N_HUA_DEL');
          END IF;
          IF actual=candidate THEN RETURN TRUE; END IF;
        END LOOP;
      ELSIF prop='SUSPICIOUS_HIGH_RISK_TASK_ID' AND v_carry=1 THEN
        -- Read-only recognition of the historical split release. No new risk-list action.
        candidate:=original;
        append_key('PP_N_HTH_CERT_UPL');
        IF actual=candidate THEN RETURN TRUE; END IF;
      END IF;
      RETURN FALSE;
    END;

    PROCEDURE previous_settings IS
      PROCEDURE settings(tab VARCHAR2,backup VARCHAR2,scope_sql VARCHAR2) IS
        entries SYS_REFCURSOR;
        physical_id VARCHAR2(18);
        prop VARCHAR2(256);
        val VARCHAR2(32767);
        orig VARCHAR2(32767);
        saved_id VARCHAR2(18);
        matches NUMBER;
      BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM '||backup||' b JOIN '||tab||' c ON c.ROWID=CHARTOROWID(b.RID)'
          ||' AND b.PROP_ID=c.PROP_ID AND b.PREFERENCE_NAME=c.PREFERENCE_NAME'
          ||' AND b.DETERMINANT_VALUE=c.DETERMINANT_VALUE WHERE '||scope_sql INTO matches;
        require_ok(matches=scalar_count('SELECT COUNT(*) FROM '||backup),'Missing or replaced original row in '||tab);
        OPEN entries FOR 'SELECT ROWIDTOCHAR(c.ROWID),c.PROP_ID,c.PROP_VALUE,b.PROP_VALUE,b.RID FROM '||
          tab||' c LEFT JOIN '||backup||' b ON b.RID=ROWIDTOCHAR(c.ROWID) WHERE '||scope_sql;
        LOOP
          FETCH entries INTO physical_id,prop,val,orig,saved_id;
          EXIT WHEN entries%NOTFOUND;
          IF prop IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING') THEN
            require_ok(val IN ('Y','N'),'Invalid onboarding switch');
            recognize(tab,physical_id);
          ELSIF prop='SUSPICIOUS_HIGH_RISK_TASK_ID' THEN
            IF saved_id IS NOT NULL THEN
              require_ok(allowed_list(prop,orig,val),'Changed earlier protected setting');
            END IF;
          ELSE
            require_ok(allowed_list(prop,orig,val),'Unexpected list content in '||tab||' / '||prop);
            recognize(tab,physical_id);
          END IF;
        END LOOP;
        CLOSE entries;
      END;
    BEGIN
      settings('DIGX_FW_CONFIG_ALL_O','HTH261221_FB_CFG',q'!(
        (c.PROP_ID='TAB_CHANGE_TASK_CODES' AND c.PREFERENCE_NAME='DayOneConfig' AND c.DETERMINANT_VALUE='OBDX_BU')
        OR (c.PROP_ID='CRM_ALLOWED_TASK_CODES' AND c.PREFERENCE_NAME='CRMConfiguration' AND c.DETERMINANT_VALUE='N'))!');
      settings('DIGX_CZ_FW_CONFIG_ALL_O','HTH261221_FB_CZCFG',q'!c.PREFERENCE_NAME='DayOneConfig'
        AND c.DETERMINANT_VALUE='OBDX_BU' AND c.PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING',
        'ENABLE_HTH_BM_ONBOARDING','SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST','SUSPICIOUS_HIGH_RISK_TASK_ID')!');
    END;
    -- Recognize the optional approved assignment only when its saved pair and rights agree.
    PROCEDURE previous_bm IS
      maker SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform',
    'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');
      approver SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve',
    'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform',
    'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');
      pair_hash VARCHAR2(18);
      found NUMBER := 0;
      expected NUMBER;
      matched NUMBER := 0;
      grants_found NUMBER := 0;
    BEGIN
      IF scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='BM_ACCESS'!')=0 THEN RETURN; END IF;
      EXECUTE IMMEDIATE q'!SELECT RID,OBJ_ID FROM HTH261221_FB_LOG
        WHERE REC_TYPE='BM_ACCESS' AND ITEM='DIGX_AZ_POLICY_ENT_MAP'!' INTO pair_hash,expected;
      FOR pair IN (
        WITH roles AS (SELECT DISTINCT POLICY_ID FROM DIGX_AZ_POLICY_APP_MAP),
        rights AS (SELECT p.POLICY_ID,p.ENTITLEMENT_ID FROM DIGX_AZ_POLICY_ENT_MAP p
                     JOIN roles r ON r.POLICY_ID=p.POLICY_ID)
        SELECT m.POLICY_ID a, p.POLICY_ID b
        FROM (SELECT POLICY_ID FROM rights WHERE ENTITLEMENT_ID IN (SELECT COLUMN_VALUE FROM TABLE(maker))
              GROUP BY POLICY_ID HAVING COUNT(DISTINCT ENTITLEMENT_ID)=5) m
        CROSS JOIN (SELECT POLICY_ID FROM rights WHERE ENTITLEMENT_ID IN (SELECT COLUMN_VALUE FROM TABLE(approver))
              GROUP BY POLICY_ID HAVING COUNT(DISTINCT ENTITLEMENT_ID)=7) p
        WHERE m.POLICY_ID<>p.POLICY_ID AND SUBSTR(RAWTOHEX(STANDARD_HASH(
          LENGTH(m.POLICY_ID)||':'||m.POLICY_ID||p.POLICY_ID,'SHA256')),1,18)=pair_hash) LOOP
        found:=found+1;
        FOR r IN (SELECT ROWIDTOCHAR(p.ROWID) AS physical_id FROM DIGX_AZ_POLICY_ENT_MAP p
          WHERE (p.POLICY_ID=pair.a AND p.ENTITLEMENT_ID IN (SELECT COLUMN_VALUE FROM TABLE(maker)))
             OR (p.POLICY_ID=pair.b AND p.ENTITLEMENT_ID IN (SELECT COLUMN_VALUE FROM TABLE(approver)))) LOOP
          grants_found:=grants_found+1;
          IF needs_check('DIGX_AZ_POLICY_ENT_MAP',r.physical_id) THEN
            recognize('DIGX_AZ_POLICY_ENT_MAP',r.physical_id);
            matched:=matched+1;
          END IF;
        END LOOP;
      END LOOP;
      require_ok(found=1 AND grants_found=12 AND matched=expected,'Unverified earlier BM policy assignment');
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
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_AZ_RESOURCE') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_AZ_RESOURCE t
          WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_AZ_RESOURCE',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.DISPLAY_NAME=p_DISPLAY_NAME OR (r.DISPLAY_NAME IS NULL AND p_DISPLAY_NAME IS NULL))
                AND (r.DESCRIPTION=p_DESCRIPTION OR (r.DESCRIPTION IS NULL AND p_DESCRIPTION IS NULL))
                AND (r.RESOURCE_TYPE=p_RESOURCE_TYPE OR (r.RESOURCE_TYPE IS NULL AND p_RESOURCE_TYPE IS NULL))
                AND (r.ACTION_TYPE=p_ACTION_TYPE OR (r.ACTION_TYPE IS NULL AND p_ACTION_TYPE IS NULL))
                AND (r.IS_DEFAULT=p_IS_DEFAULT OR (r.IS_DEFAULT IS NULL AND p_IS_DEFAULT IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.ENTITY_STATUS=p_ENTITY_STATUS OR (r.ENTITY_STATUS IS NULL AND p_ENTITY_STATUS IS NULL))
                AND (r.LAST_UPDATE_DATE IS NULL)=(p_LAST_UPDATE_DATE IS NULL)
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL)) THEN
            recognize('DIGX_AZ_RESOURCE',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_AZ_RESOURCE');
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
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_AZ_RESOURCE') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_AZ_RESOURCE t
          WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_AZ_RESOURCE',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.DISPLAY_NAME=p_DISPLAY_NAME OR (r.DISPLAY_NAME IS NULL AND p_DISPLAY_NAME IS NULL))
                AND (r.DESCRIPTION=p_DESCRIPTION OR (r.DESCRIPTION IS NULL AND p_DESCRIPTION IS NULL))
                AND (r.RESOURCE_TYPE=p_RESOURCE_TYPE OR (r.RESOURCE_TYPE IS NULL AND p_RESOURCE_TYPE IS NULL))
                AND (r.ACTION_TYPE=p_ACTION_TYPE OR (r.ACTION_TYPE IS NULL AND p_ACTION_TYPE IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATE_DATE IS NULL)=(p_LAST_UPDATE_DATE IS NULL)
                AND (r.ENTITY_STATUS=p_ENTITY_STATUS OR (r.ENTITY_STATUS IS NULL AND p_ENTITY_STATUS IS NULL))
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL)) THEN
            recognize('DIGX_AZ_RESOURCE',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_AZ_RESOURCE');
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
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_AZ_ENTITLEMENT') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_AZ_ENTITLEMENT t
          WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_AZ_ENTITLEMENT',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.NAME=p_NAME OR (r.NAME IS NULL AND p_NAME IS NULL))
                AND (r.DISPLAY_NAME=p_DISPLAY_NAME OR (r.DISPLAY_NAME IS NULL AND p_DISPLAY_NAME IS NULL))
                AND (r.DESCRIPTION=p_DESCRIPTION OR (r.DESCRIPTION IS NULL AND p_DESCRIPTION IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATE_DATE IS NULL)=(p_LAST_UPDATE_DATE IS NULL)
                AND (r.ENTITY_STATUS=p_ENTITY_STATUS OR (r.ENTITY_STATUS IS NULL AND p_ENTITY_STATUS IS NULL))
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL)) THEN
            recognize('DIGX_AZ_ENTITLEMENT',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_AZ_ENTITLEMENT');
    END;
    PROCEDURE put_4_az_resource_action(
          p_ID DIGX_AZ_RESOURCE_ACTION.ID%TYPE,
          p_ACTION_TYPE DIGX_AZ_RESOURCE_ACTION.ACTION_TYPE%TYPE,
          p_RESOURCE_ID DIGX_AZ_RESOURCE_ACTION.RESOURCE_ID%TYPE,
          p_ENTITLEMENT_ID DIGX_AZ_RESOURCE_ACTION.ENTITLEMENT_ID%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_AZ_RESOURCE_ACTION') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_AZ_RESOURCE_ACTION t
          WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_AZ_RESOURCE_ACTION',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.ACTION_TYPE=p_ACTION_TYPE OR (r.ACTION_TYPE IS NULL AND p_ACTION_TYPE IS NULL))
                AND (r.RESOURCE_ID=p_RESOURCE_ID OR (r.RESOURCE_ID IS NULL AND p_RESOURCE_ID IS NULL))
                AND (r.ENTITLEMENT_ID=p_ENTITLEMENT_ID OR (r.ENTITLEMENT_ID IS NULL AND p_ENTITLEMENT_ID IS NULL)) THEN
            recognize('DIGX_AZ_RESOURCE_ACTION',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_AZ_RESOURCE_ACTION');
    END;
    PROCEDURE put_5_az_entgroup_ent_mappi(
          p_ENT_GROUP_ID DIGX_AZ_ENTGROUP_ENT_MAPPING.ENT_GROUP_ID%TYPE,
          p_ENTITLEMENT_ID DIGX_AZ_ENTGROUP_ENT_MAPPING.ENTITLEMENT_ID%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_AZ_ENTGROUP_ENT_MAPPING') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_AZ_ENTGROUP_ENT_MAPPING t
          WHERE (t.ENT_GROUP_ID=p_ENT_GROUP_ID OR (t.ENT_GROUP_ID IS NULL AND p_ENT_GROUP_ID IS NULL))
            AND (t.ENTITLEMENT_ID=p_ENTITLEMENT_ID OR (t.ENTITLEMENT_ID IS NULL AND p_ENTITLEMENT_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_AZ_ENTGROUP_ENT_MAPPING',r.physical_id) THEN
          tracked:=TRUE;
          IF TRUE THEN
            recognize('DIGX_AZ_ENTGROUP_ENT_MAPPING',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_AZ_ENTGROUP_ENT_MAPPING');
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
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_CM_TASK') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_CM_TASK t
          WHERE (t.ID=p_ID OR (t.ID IS NULL AND p_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_CM_TASK',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.NAME=p_NAME OR (r.NAME IS NULL AND p_NAME IS NULL))
                AND (r.PARENT_ID=p_PARENT_ID OR (r.PARENT_ID IS NULL AND p_PARENT_ID IS NULL))
                AND (r.EXECUTABLE=p_EXECUTABLE OR (r.EXECUTABLE IS NULL AND p_EXECUTABLE IS NULL))
                AND (r.TASK_TYPE=p_TASK_TYPE OR (r.TASK_TYPE IS NULL AND p_TASK_TYPE IS NULL))
                AND (r.MODULE_TYPE=p_MODULE_TYPE OR (r.MODULE_TYPE IS NULL AND p_MODULE_TYPE IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_STATUS=p_OBJECT_STATUS OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL)) THEN
            recognize('DIGX_CM_TASK',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_CM_TASK');
    END;
    PROCEDURE put_7_cm_task_aspects(
          p_TASK_ID DIGX_CM_TASK_ASPECTS.TASK_ID%TYPE,
          p_ASPECT DIGX_CM_TASK_ASPECTS.ASPECT%TYPE,
          p_ENABLED DIGX_CM_TASK_ASPECTS.ENABLED%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_CM_TASK_ASPECTS') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_CM_TASK_ASPECTS t
          WHERE (t.TASK_ID=p_TASK_ID OR (t.TASK_ID IS NULL AND p_TASK_ID IS NULL))
            AND (t.ASPECT=p_ASPECT OR (t.ASPECT IS NULL AND p_ASPECT IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_CM_TASK_ASPECTS',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.ENABLED=p_ENABLED OR (r.ENABLED IS NULL AND p_ENABLED IS NULL)) THEN
            recognize('DIGX_CM_TASK_ASPECTS',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_CM_TASK_ASPECTS');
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
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_CM_RESOURCE_TASK_REL') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_CM_RESOURCE_TASK_REL t
          WHERE (t.RESOURCE_NAME=p_RESOURCE_NAME OR (t.RESOURCE_NAME IS NULL AND p_RESOURCE_NAME IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_CM_RESOURCE_TASK_REL',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.TASK_ID=p_TASK_ID OR (r.TASK_ID IS NULL AND p_TASK_ID IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_STATUS=p_OBJECT_STATUS OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL)) THEN
            recognize('DIGX_CM_RESOURCE_TASK_REL',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_CM_RESOURCE_TASK_REL');
    END;
    PROCEDURE put_9_az_policy_ent_map(
          p_ENTITLEMENT_ID DIGX_AZ_POLICY_ENT_MAP.ENTITLEMENT_ID%TYPE,
          p_POLICY_ID DIGX_AZ_POLICY_ENT_MAP.POLICY_ID%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_AZ_POLICY_ENT_MAP') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_AZ_POLICY_ENT_MAP t
          WHERE (t.ENTITLEMENT_ID=p_ENTITLEMENT_ID OR (t.ENTITLEMENT_ID IS NULL AND p_ENTITLEMENT_ID IS NULL))
            AND (t.POLICY_ID=p_POLICY_ID OR (t.POLICY_ID IS NULL AND p_POLICY_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_AZ_POLICY_ENT_MAP',r.physical_id) THEN
          tracked:=TRUE;
          IF TRUE THEN
            recognize('DIGX_AZ_POLICY_ENT_MAP',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_AZ_POLICY_ENT_MAP');
    END;
    PROCEDURE put_10_au_mapping(
          p_ID DIGX_AU_MAPPING.ID%TYPE,
          p_MAINTENANCE_ID DIGX_AU_MAPPING.MAINTENANCE_ID%TYPE,
          p_ENTITY_VALUE DIGX_AU_MAPPING.ENTITY_VALUE%TYPE,
          p_TASK_ID DIGX_AU_MAPPING.TASK_ID%TYPE,
          p_ENTITY_TYPE DIGX_AU_MAPPING.ENTITY_TYPE%TYPE,
          p_DETERMINANT_VALUE DIGX_AU_MAPPING.DETERMINANT_VALUE%TYPE,
          p_CREATED_BY DIGX_AU_MAPPING.CREATED_BY%TYPE,
          p_CREATION_DATE DIGX_AU_MAPPING.CREATION_DATE%TYPE,
          p_LAST_UPDATED_BY DIGX_AU_MAPPING.LAST_UPDATED_BY%TYPE,
          p_LAST_UPDATED_DATE DIGX_AU_MAPPING.LAST_UPDATED_DATE%TYPE,
          p_OBJECT_STATUS DIGX_AU_MAPPING.OBJECT_STATUS%TYPE,
          p_OBJECT_VERSION_NUMBER DIGX_AU_MAPPING.OBJECT_VERSION_NUMBER%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_AU_MAPPING') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_AU_MAPPING t
          WHERE (t.TASK_ID=p_TASK_ID OR (t.TASK_ID IS NULL AND p_TASK_ID IS NULL))
            AND (t.MAINTENANCE_ID=p_MAINTENANCE_ID OR (t.MAINTENANCE_ID IS NULL AND p_MAINTENANCE_ID IS NULL))
            AND (t.ENTITY_VALUE=p_ENTITY_VALUE OR (t.ENTITY_VALUE IS NULL AND p_ENTITY_VALUE IS NULL))
            AND (t.ENTITY_TYPE=p_ENTITY_TYPE OR (t.ENTITY_TYPE IS NULL AND p_ENTITY_TYPE IS NULL))
            AND (t.DETERMINANT_VALUE=p_DETERMINANT_VALUE OR (t.DETERMINANT_VALUE IS NULL AND p_DETERMINANT_VALUE IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_AU_MAPPING',r.physical_id) THEN
          tracked:=TRUE;
          IF r.ID IS NOT NULL
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_STATUS=p_OBJECT_STATUS OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL)) THEN
            recognize('DIGX_AU_MAPPING',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_AU_MAPPING');
    END;
    PROCEDURE put_11_au_mapping_param(
          p_MAP_ID DIGX_AU_MAPPING_PARAM.MAP_ID%TYPE,
          p_LEVEL_NO DIGX_AU_MAPPING_PARAM.LEVEL_NO%TYPE,
          p_AUTH_TYPE_ID DIGX_AU_MAPPING_PARAM.AUTH_TYPE_ID%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_AU_MAPPING_PARAM') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_AU_MAPPING_PARAM t
          WHERE (t.MAP_ID=p_MAP_ID OR (t.MAP_ID IS NULL AND p_MAP_ID IS NULL))
            AND (t.LEVEL_NO=p_LEVEL_NO OR (t.LEVEL_NO IS NULL AND p_LEVEL_NO IS NULL))
            AND (t.AUTH_TYPE_ID=p_AUTH_TYPE_ID OR (t.AUTH_TYPE_ID IS NULL AND p_AUTH_TYPE_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_AU_MAPPING_PARAM',r.physical_id) THEN
          tracked:=TRUE;
          IF TRUE THEN
            recognize('DIGX_AU_MAPPING_PARAM',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_AU_MAPPING_PARAM');
    END;
    PROCEDURE put_12_fw_config_all_b(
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
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_FW_CONFIG_ALL_B') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_FW_CONFIG_ALL_B t
          WHERE (t.PROP_ID=p_PROP_ID OR (t.PROP_ID IS NULL AND p_PROP_ID IS NULL))
            AND (t.CATEGORY_ID=p_CATEGORY_ID OR (t.CATEGORY_ID IS NULL AND p_CATEGORY_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_FW_CONFIG_ALL_B',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.PROP_VALUE=p_PROP_VALUE OR (r.PROP_VALUE IS NULL AND p_PROP_VALUE IS NULL))
                AND (r.FACTORY_SHIPPED_FLAG=p_FACTORY_SHIPPED_FLAG OR (r.FACTORY_SHIPPED_FLAG IS NULL AND p_FACTORY_SHIPPED_FLAG IS NULL))
                AND (r.PROP_COMMENTS=p_PROP_COMMENTS OR (r.PROP_COMMENTS IS NULL AND p_PROP_COMMENTS IS NULL))
                AND (r.SUMMARY_TEXT=p_SUMMARY_TEXT OR (r.SUMMARY_TEXT IS NULL AND p_SUMMARY_TEXT IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_STATUS=p_OBJECT_STATUS OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL))
                AND (r.EDITABLE=p_EDITABLE OR (r.EDITABLE IS NULL AND p_EDITABLE IS NULL))
                AND (r.CATEGORY_DESCRIPTION=p_CATEGORY_DESCRIPTION OR (r.CATEGORY_DESCRIPTION IS NULL AND p_CATEGORY_DESCRIPTION IS NULL)) THEN
            recognize('DIGX_FW_CONFIG_ALL_B',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_FW_CONFIG_ALL_B');
    END;
    PROCEDURE put_13_fw_config_all_o(
          p_PROP_ID DIGX_FW_CONFIG_ALL_O.PROP_ID%TYPE,
          p_PREFERENCE_NAME DIGX_FW_CONFIG_ALL_O.PREFERENCE_NAME%TYPE,
          p_PROP_VALUE DIGX_FW_CONFIG_ALL_O.PROP_VALUE%TYPE,
          p_DETERMINANT_VALUE DIGX_FW_CONFIG_ALL_O.DETERMINANT_VALUE%TYPE,
          p_CREATED_BY DIGX_FW_CONFIG_ALL_O.CREATED_BY%TYPE,
          p_CREATION_DATE DIGX_FW_CONFIG_ALL_O.CREATION_DATE%TYPE,
          p_LAST_UPDATED_BY DIGX_FW_CONFIG_ALL_O.LAST_UPDATED_BY%TYPE,
          p_LAST_UPDATED_DATE DIGX_FW_CONFIG_ALL_O.LAST_UPDATED_DATE%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_FW_CONFIG_ALL_O') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_FW_CONFIG_ALL_O t
          WHERE (t.PROP_ID=p_PROP_ID OR (t.PROP_ID IS NULL AND p_PROP_ID IS NULL))
            AND (t.PREFERENCE_NAME=p_PREFERENCE_NAME OR (t.PREFERENCE_NAME IS NULL AND p_PREFERENCE_NAME IS NULL))
            AND (t.DETERMINANT_VALUE=p_DETERMINANT_VALUE OR (t.DETERMINANT_VALUE IS NULL AND p_DETERMINANT_VALUE IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_FW_CONFIG_ALL_O',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.PROP_VALUE=p_PROP_VALUE OR (r.PROP_VALUE IS NULL AND p_PROP_VALUE IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL) THEN
            recognize('DIGX_FW_CONFIG_ALL_O',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_FW_CONFIG_ALL_O');
    END;
    PROCEDURE put_14_fw_error_messages(
          p_ERROR_CODE DIGX_FW_ERROR_MESSAGES.ERROR_CODE%TYPE,
          p_ERROR_MESSAGE DIGX_FW_ERROR_MESSAGES.ERROR_MESSAGE%TYPE,
          p_USER_LOCALE DIGX_FW_ERROR_MESSAGES.USER_LOCALE%TYPE,
          p_FACTORY_SHIPPED_FLAG DIGX_FW_ERROR_MESSAGES.FACTORY_SHIPPED_FLAG%TYPE,
          p_SUMMARY_TEXT DIGX_FW_ERROR_MESSAGES.SUMMARY_TEXT%TYPE,
          p_CREATED_BY DIGX_FW_ERROR_MESSAGES.CREATED_BY%TYPE,
          p_CREATION_DATE DIGX_FW_ERROR_MESSAGES.CREATION_DATE%TYPE,
          p_LAST_UPDATED_BY DIGX_FW_ERROR_MESSAGES.LAST_UPDATED_BY%TYPE,
          p_LAST_UPDATED_DATE DIGX_FW_ERROR_MESSAGES.LAST_UPDATED_DATE%TYPE,
          p_OBJECT_STATUS_FLAG DIGX_FW_ERROR_MESSAGES.OBJECT_STATUS_FLAG%TYPE,
          p_OBJECT_VERSION_NUMBER DIGX_FW_ERROR_MESSAGES.OBJECT_VERSION_NUMBER%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_FW_ERROR_MESSAGES') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_FW_ERROR_MESSAGES t
          WHERE (t.ERROR_CODE=p_ERROR_CODE OR (t.ERROR_CODE IS NULL AND p_ERROR_CODE IS NULL))
            AND (t.USER_LOCALE=p_USER_LOCALE OR (t.USER_LOCALE IS NULL AND p_USER_LOCALE IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_FW_ERROR_MESSAGES',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.ERROR_MESSAGE=p_ERROR_MESSAGE OR (r.ERROR_MESSAGE IS NULL AND p_ERROR_MESSAGE IS NULL))
                AND (r.FACTORY_SHIPPED_FLAG=p_FACTORY_SHIPPED_FLAG OR (r.FACTORY_SHIPPED_FLAG IS NULL AND p_FACTORY_SHIPPED_FLAG IS NULL))
                AND (r.SUMMARY_TEXT=p_SUMMARY_TEXT OR (r.SUMMARY_TEXT IS NULL AND p_SUMMARY_TEXT IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_STATUS_FLAG=p_OBJECT_STATUS_FLAG OR (r.OBJECT_STATUS_FLAG IS NULL AND p_OBJECT_STATUS_FLAG IS NULL))
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL)) THEN
            recognize('DIGX_FW_ERROR_MESSAGES',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_FW_ERROR_MESSAGES');
    END;
    PROCEDURE put_15_ep_act_b(
          p_COD_ACT_ID DIGX_EP_ACT_B.COD_ACT_ID%TYPE,
          p_TXT_ACT_NAME DIGX_EP_ACT_B.TXT_ACT_NAME%TYPE,
          p_TXT_ACT_DESC DIGX_EP_ACT_B.TXT_ACT_DESC%TYPE,
          p_MODULE_TYPE DIGX_EP_ACT_B.MODULE_TYPE%TYPE,
          p_FLG_IP_REQD DIGX_EP_ACT_B.FLG_IP_REQD%TYPE,
          p_FLG_OP_REQD DIGX_EP_ACT_B.FLG_OP_REQD%TYPE,
          p_FLG_LOG_REQD DIGX_EP_ACT_B.FLG_LOG_REQD%TYPE,
          p_TXT_LOG_CLASS DIGX_EP_ACT_B.TXT_LOG_CLASS%TYPE,
          p_CREATED_BY DIGX_EP_ACT_B.CREATED_BY%TYPE,
          p_CREATION_DATE DIGX_EP_ACT_B.CREATION_DATE%TYPE,
          p_LAST_UPDATED_BY DIGX_EP_ACT_B.LAST_UPDATED_BY%TYPE,
          p_LAST_UPDATED_DATE DIGX_EP_ACT_B.LAST_UPDATED_DATE%TYPE,
          p_OBJECT_VERSION_NUMBER DIGX_EP_ACT_B.OBJECT_VERSION_NUMBER%TYPE,
          p_OBJECT_STATUS DIGX_EP_ACT_B.OBJECT_STATUS%TYPE,
          p_DOMAIN_OBJECT_EXTN DIGX_EP_ACT_B.DOMAIN_OBJECT_EXTN%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_EP_ACT_B') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_EP_ACT_B t
          WHERE (t.COD_ACT_ID=p_COD_ACT_ID OR (t.COD_ACT_ID IS NULL AND p_COD_ACT_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_EP_ACT_B',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.TXT_ACT_NAME=p_TXT_ACT_NAME OR (r.TXT_ACT_NAME IS NULL AND p_TXT_ACT_NAME IS NULL))
                AND (r.TXT_ACT_DESC=p_TXT_ACT_DESC OR (r.TXT_ACT_DESC IS NULL AND p_TXT_ACT_DESC IS NULL))
                AND (r.MODULE_TYPE=p_MODULE_TYPE OR (r.MODULE_TYPE IS NULL AND p_MODULE_TYPE IS NULL))
                AND (r.FLG_IP_REQD=p_FLG_IP_REQD OR (r.FLG_IP_REQD IS NULL AND p_FLG_IP_REQD IS NULL))
                AND (r.FLG_OP_REQD=p_FLG_OP_REQD OR (r.FLG_OP_REQD IS NULL AND p_FLG_OP_REQD IS NULL))
                AND (r.FLG_LOG_REQD=p_FLG_LOG_REQD OR (r.FLG_LOG_REQD IS NULL AND p_FLG_LOG_REQD IS NULL))
                AND (r.TXT_LOG_CLASS=p_TXT_LOG_CLASS OR (r.TXT_LOG_CLASS IS NULL AND p_TXT_LOG_CLASS IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL))
                AND (r.OBJECT_STATUS=p_OBJECT_STATUS OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
                AND (r.DOMAIN_OBJECT_EXTN=p_DOMAIN_OBJECT_EXTN OR (r.DOMAIN_OBJECT_EXTN IS NULL AND p_DOMAIN_OBJECT_EXTN IS NULL)) THEN
            recognize('DIGX_EP_ACT_B',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_EP_ACT_B');
    END;
    PROCEDURE put_16_pm_event_all_b(
          p_EVENT_CODE DIGX_PM_EVENT_ALL_B.EVENT_CODE%TYPE,
          p_EVENT_DESC DIGX_PM_EVENT_ALL_B.EVENT_DESC%TYPE,
          p_PRODUCT_CLASS DIGX_PM_EVENT_ALL_B.PRODUCT_CLASS%TYPE,
          p_PRICING_EVENT_TYPE DIGX_PM_EVENT_ALL_B.PRICING_EVENT_TYPE%TYPE,
          p_ALERT_EVENT_TYPE DIGX_PM_EVENT_ALL_B.ALERT_EVENT_TYPE%TYPE,
          p_FINANCIAL_TYPE DIGX_PM_EVENT_ALL_B.FINANCIAL_TYPE%TYPE,
          p_PRICING_DOMAIN_CATEGORY DIGX_PM_EVENT_ALL_B.PRICING_DOMAIN_CATEGORY%TYPE,
          p_ACCT_DOMAIN_CATEGORY DIGX_PM_EVENT_ALL_B.ACCT_DOMAIN_CATEGORY%TYPE,
          p_ALERTS_FLAG DIGX_PM_EVENT_ALL_B.ALERTS_FLAG%TYPE,
          p_FEES_FLAG DIGX_PM_EVENT_ALL_B.FEES_FLAG%TYPE,
          p_DOCUMENTATION_FLAG DIGX_PM_EVENT_ALL_B.DOCUMENTATION_FLAG%TYPE,
          p_ACCOUNTING_FLAG DIGX_PM_EVENT_ALL_B.ACCOUNTING_FLAG%TYPE,
          p_ACCT_ENTRY_FLAG DIGX_PM_EVENT_ALL_B.ACCT_ENTRY_FLAG%TYPE,
          p_DOMAIN_CODE DIGX_PM_EVENT_ALL_B.DOMAIN_CODE%TYPE,
          p_REWARDS_FLAG DIGX_PM_EVENT_ALL_B.REWARDS_FLAG%TYPE,
          p_RESTRICT_OFFER_FLAG DIGX_PM_EVENT_ALL_B.RESTRICT_OFFER_FLAG%TYPE,
          p_TASK_NAME DIGX_PM_EVENT_ALL_B.TASK_NAME%TYPE,
          p_FEE_RECOGNITION_BRANCH_TYPE DIGX_PM_EVENT_ALL_B.FEE_RECOGNITION_BRANCH_TYPE%TYPE,
          p_DOMAIN_GEN_BANK_LEVEL_FLAG DIGX_PM_EVENT_ALL_B.DOMAIN_GEN_BANK_LEVEL_FLAG%TYPE,
          p_DOMAIN_SPE_BANK_LEVEL_FLAG DIGX_PM_EVENT_ALL_B.DOMAIN_SPE_BANK_LEVEL_FLAG%TYPE,
          p_TXN_RES_FLAG DIGX_PM_EVENT_ALL_B.TXN_RES_FLAG%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_PM_EVENT_ALL_B') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_PM_EVENT_ALL_B t
          WHERE (t.EVENT_CODE=p_EVENT_CODE OR (t.EVENT_CODE IS NULL AND p_EVENT_CODE IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_PM_EVENT_ALL_B',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.EVENT_DESC=p_EVENT_DESC OR (r.EVENT_DESC IS NULL AND p_EVENT_DESC IS NULL))
                AND (r.PRODUCT_CLASS=p_PRODUCT_CLASS OR (r.PRODUCT_CLASS IS NULL AND p_PRODUCT_CLASS IS NULL))
                AND (r.PRICING_EVENT_TYPE=p_PRICING_EVENT_TYPE OR (r.PRICING_EVENT_TYPE IS NULL AND p_PRICING_EVENT_TYPE IS NULL))
                AND (r.ALERT_EVENT_TYPE=p_ALERT_EVENT_TYPE OR (r.ALERT_EVENT_TYPE IS NULL AND p_ALERT_EVENT_TYPE IS NULL))
                AND (r.FINANCIAL_TYPE=p_FINANCIAL_TYPE OR (r.FINANCIAL_TYPE IS NULL AND p_FINANCIAL_TYPE IS NULL))
                AND (r.PRICING_DOMAIN_CATEGORY=p_PRICING_DOMAIN_CATEGORY OR (r.PRICING_DOMAIN_CATEGORY IS NULL AND p_PRICING_DOMAIN_CATEGORY IS NULL))
                AND (r.ACCT_DOMAIN_CATEGORY=p_ACCT_DOMAIN_CATEGORY OR (r.ACCT_DOMAIN_CATEGORY IS NULL AND p_ACCT_DOMAIN_CATEGORY IS NULL))
                AND (r.ALERTS_FLAG=p_ALERTS_FLAG OR (r.ALERTS_FLAG IS NULL AND p_ALERTS_FLAG IS NULL))
                AND (r.FEES_FLAG=p_FEES_FLAG OR (r.FEES_FLAG IS NULL AND p_FEES_FLAG IS NULL))
                AND (r.DOCUMENTATION_FLAG=p_DOCUMENTATION_FLAG OR (r.DOCUMENTATION_FLAG IS NULL AND p_DOCUMENTATION_FLAG IS NULL))
                AND (r.ACCOUNTING_FLAG=p_ACCOUNTING_FLAG OR (r.ACCOUNTING_FLAG IS NULL AND p_ACCOUNTING_FLAG IS NULL))
                AND (r.ACCT_ENTRY_FLAG=p_ACCT_ENTRY_FLAG OR (r.ACCT_ENTRY_FLAG IS NULL AND p_ACCT_ENTRY_FLAG IS NULL))
                AND (r.DOMAIN_CODE=p_DOMAIN_CODE OR (r.DOMAIN_CODE IS NULL AND p_DOMAIN_CODE IS NULL))
                AND (r.REWARDS_FLAG=p_REWARDS_FLAG OR (r.REWARDS_FLAG IS NULL AND p_REWARDS_FLAG IS NULL))
                AND (r.RESTRICT_OFFER_FLAG=p_RESTRICT_OFFER_FLAG OR (r.RESTRICT_OFFER_FLAG IS NULL AND p_RESTRICT_OFFER_FLAG IS NULL))
                AND (r.TASK_NAME=p_TASK_NAME OR (r.TASK_NAME IS NULL AND p_TASK_NAME IS NULL))
                AND (r.FEE_RECOGNITION_BRANCH_TYPE=p_FEE_RECOGNITION_BRANCH_TYPE OR (r.FEE_RECOGNITION_BRANCH_TYPE IS NULL AND p_FEE_RECOGNITION_BRANCH_TYPE IS NULL))
                AND (r.DOMAIN_GEN_BANK_LEVEL_FLAG=p_DOMAIN_GEN_BANK_LEVEL_FLAG OR (r.DOMAIN_GEN_BANK_LEVEL_FLAG IS NULL AND p_DOMAIN_GEN_BANK_LEVEL_FLAG IS NULL))
                AND (r.DOMAIN_SPE_BANK_LEVEL_FLAG=p_DOMAIN_SPE_BANK_LEVEL_FLAG OR (r.DOMAIN_SPE_BANK_LEVEL_FLAG IS NULL AND p_DOMAIN_SPE_BANK_LEVEL_FLAG IS NULL))
                AND (r.TXN_RES_FLAG=p_TXN_RES_FLAG OR (r.TXN_RES_FLAG IS NULL AND p_TXN_RES_FLAG IS NULL)) THEN
            recognize('DIGX_PM_EVENT_ALL_B',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_PM_EVENT_ALL_B');
    END;
    PROCEDURE put_17_ep_act_evt_b(
          p_COD_ACT_ID DIGX_EP_ACT_EVT_B.COD_ACT_ID%TYPE,
          p_COD_EVENT_ID DIGX_EP_ACT_EVT_B.COD_EVENT_ID%TYPE,
          p_TXT_ACT_EVT_DESC DIGX_EP_ACT_EVT_B.TXT_ACT_EVT_DESC%TYPE,
          p_TXT_EVT_TYP DIGX_EP_ACT_EVT_B.TXT_EVT_TYP%TYPE,
          p_TXT_ACT_EVT_TYP DIGX_EP_ACT_EVT_B.TXT_ACT_EVT_TYP%TYPE,
          p_DOMAIN_OBJECT_EXTN DIGX_EP_ACT_EVT_B.DOMAIN_OBJECT_EXTN%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_EP_ACT_EVT_B') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_EP_ACT_EVT_B t
          WHERE (t.COD_ACT_ID=p_COD_ACT_ID OR (t.COD_ACT_ID IS NULL AND p_COD_ACT_ID IS NULL))
            AND (t.COD_EVENT_ID=p_COD_EVENT_ID OR (t.COD_EVENT_ID IS NULL AND p_COD_EVENT_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_EP_ACT_EVT_B',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.TXT_ACT_EVT_DESC=p_TXT_ACT_EVT_DESC OR (r.TXT_ACT_EVT_DESC IS NULL AND p_TXT_ACT_EVT_DESC IS NULL))
                AND (r.TXT_EVT_TYP=p_TXT_EVT_TYP OR (r.TXT_EVT_TYP IS NULL AND p_TXT_EVT_TYP IS NULL))
                AND (r.TXT_ACT_EVT_TYP=p_TXT_ACT_EVT_TYP OR (r.TXT_ACT_EVT_TYP IS NULL AND p_TXT_ACT_EVT_TYP IS NULL))
                AND (r.DOMAIN_OBJECT_EXTN=p_DOMAIN_OBJECT_EXTN OR (r.DOMAIN_OBJECT_EXTN IS NULL AND p_DOMAIN_OBJECT_EXTN IS NULL)) THEN
            recognize('DIGX_EP_ACT_EVT_B',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_EP_ACT_EVT_B');
    END;
    PROCEDURE put_18_ep_act_evt_acn_b(
          p_COD_ACT_ID DIGX_EP_ACT_EVT_ACN_B.COD_ACT_ID%TYPE,
          p_COD_EVENT_ID DIGX_EP_ACT_EVT_ACN_B.COD_EVENT_ID%TYPE,
          p_COD_ACTION_ID DIGX_EP_ACT_EVT_ACN_B.COD_ACTION_ID%TYPE,
          p_FLG_TRANSACTIONAL DIGX_EP_ACT_EVT_ACN_B.FLG_TRANSACTIONAL%TYPE,
          p_ACTION_SOURCE DIGX_EP_ACT_EVT_ACN_B.ACTION_SOURCE%TYPE,
          p_COD_DEC_ID DIGX_EP_ACT_EVT_ACN_B.COD_DEC_ID%TYPE,
          p_FLG_CONDITIONAL DIGX_EP_ACT_EVT_ACN_B.FLG_CONDITIONAL%TYPE,
          p_COD_ACN_TMPL_ID DIGX_EP_ACT_EVT_ACN_B.COD_ACN_TMPL_ID%TYPE,
          p_ALERT_NAME DIGX_EP_ACT_EVT_ACN_B.ALERT_NAME%TYPE,
          p_CREATED_BY DIGX_EP_ACT_EVT_ACN_B.CREATED_BY%TYPE,
          p_CREATION_DATE DIGX_EP_ACT_EVT_ACN_B.CREATION_DATE%TYPE,
          p_LAST_UPDATED_BY DIGX_EP_ACT_EVT_ACN_B.LAST_UPDATED_BY%TYPE,
          p_LAST_UPDATED_DATE DIGX_EP_ACT_EVT_ACN_B.LAST_UPDATED_DATE%TYPE,
          p_OBJECT_VERSION_NUMBER DIGX_EP_ACT_EVT_ACN_B.OBJECT_VERSION_NUMBER%TYPE,
          p_NUM_RETRY_CNT DIGX_EP_ACT_EVT_ACN_B.NUM_RETRY_CNT%TYPE,
          p_FLG_RETRY_ALLOWED DIGX_EP_ACT_EVT_ACN_B.FLG_RETRY_ALLOWED%TYPE,
          p_EXPIRY_DATE DIGX_EP_ACT_EVT_ACN_B.EXPIRY_DATE%TYPE,
          p_ALERT_TYPE DIGX_EP_ACT_EVT_ACN_B.ALERT_TYPE%TYPE,
          p_ALERT_DISPATCH_TYPE DIGX_EP_ACT_EVT_ACN_B.ALERT_DISPATCH_TYPE%TYPE,
          p_OBJECT_STATUS DIGX_EP_ACT_EVT_ACN_B.OBJECT_STATUS%TYPE,
          p_DOMAIN_OBJECT_EXTN DIGX_EP_ACT_EVT_ACN_B.DOMAIN_OBJECT_EXTN%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_EP_ACT_EVT_ACN_B') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_EP_ACT_EVT_ACN_B t
          WHERE (t.COD_ACT_ID=p_COD_ACT_ID OR (t.COD_ACT_ID IS NULL AND p_COD_ACT_ID IS NULL))
            AND (t.COD_EVENT_ID=p_COD_EVENT_ID OR (t.COD_EVENT_ID IS NULL AND p_COD_EVENT_ID IS NULL))
            AND (t.COD_ACTION_ID=p_COD_ACTION_ID OR (t.COD_ACTION_ID IS NULL AND p_COD_ACTION_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_EP_ACT_EVT_ACN_B',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.FLG_TRANSACTIONAL=p_FLG_TRANSACTIONAL OR (r.FLG_TRANSACTIONAL IS NULL AND p_FLG_TRANSACTIONAL IS NULL))
                AND (r.ACTION_SOURCE=p_ACTION_SOURCE OR (r.ACTION_SOURCE IS NULL AND p_ACTION_SOURCE IS NULL))
                AND (r.COD_DEC_ID=p_COD_DEC_ID OR (r.COD_DEC_ID IS NULL AND p_COD_DEC_ID IS NULL))
                AND (r.FLG_CONDITIONAL=p_FLG_CONDITIONAL OR (r.FLG_CONDITIONAL IS NULL AND p_FLG_CONDITIONAL IS NULL))
                AND (r.COD_ACN_TMPL_ID=p_COD_ACN_TMPL_ID OR (r.COD_ACN_TMPL_ID IS NULL AND p_COD_ACN_TMPL_ID IS NULL))
                AND (r.ALERT_NAME=p_ALERT_NAME OR (r.ALERT_NAME IS NULL AND p_ALERT_NAME IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL))
                AND (r.NUM_RETRY_CNT=p_NUM_RETRY_CNT OR (r.NUM_RETRY_CNT IS NULL AND p_NUM_RETRY_CNT IS NULL))
                AND (r.FLG_RETRY_ALLOWED=p_FLG_RETRY_ALLOWED OR (r.FLG_RETRY_ALLOWED IS NULL AND p_FLG_RETRY_ALLOWED IS NULL))
                AND (r.EXPIRY_DATE=p_EXPIRY_DATE OR (r.EXPIRY_DATE IS NULL AND p_EXPIRY_DATE IS NULL))
                AND (r.ALERT_TYPE=p_ALERT_TYPE OR (r.ALERT_TYPE IS NULL AND p_ALERT_TYPE IS NULL))
                AND (r.ALERT_DISPATCH_TYPE=p_ALERT_DISPATCH_TYPE OR (r.ALERT_DISPATCH_TYPE IS NULL AND p_ALERT_DISPATCH_TYPE IS NULL))
                AND (r.OBJECT_STATUS=p_OBJECT_STATUS OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
                AND (r.DOMAIN_OBJECT_EXTN=p_DOMAIN_OBJECT_EXTN OR (r.DOMAIN_OBJECT_EXTN IS NULL AND p_DOMAIN_OBJECT_EXTN IS NULL)) THEN
            recognize('DIGX_EP_ACT_EVT_ACN_B',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_EP_ACT_EVT_ACN_B');
    END;
    PROCEDURE put_19_ep_msg_tmpl_b(
          p_COD_TMPL_ID DIGX_EP_MSG_TMPL_B.COD_TMPL_ID%TYPE,
          p_DESTINATION_TYPE DIGX_EP_MSG_TMPL_B.DESTINATION_TYPE%TYPE,
          p_MSG_TMPL_NAME DIGX_EP_MSG_TMPL_B.MSG_TMPL_NAME%TYPE,
          p_MSG_TMPL_DESC DIGX_EP_MSG_TMPL_B.MSG_TMPL_DESC%TYPE,
          p_TXT_MSG_TMPL DIGX_EP_MSG_TMPL_B.TXT_MSG_TMPL%TYPE,
          p_CREATED_BY DIGX_EP_MSG_TMPL_B.CREATED_BY%TYPE,
          p_CREATION_DATE DIGX_EP_MSG_TMPL_B.CREATION_DATE%TYPE,
          p_LAST_UPDATED_BY DIGX_EP_MSG_TMPL_B.LAST_UPDATED_BY%TYPE,
          p_LAST_UPDATED_DATE DIGX_EP_MSG_TMPL_B.LAST_UPDATED_DATE%TYPE,
          p_OBJECT_VERSION_NUMBER DIGX_EP_MSG_TMPL_B.OBJECT_VERSION_NUMBER%TYPE,
          p_OBJECT_STATUS DIGX_EP_MSG_TMPL_B.OBJECT_STATUS%TYPE,
          p_TXT_SUBJECT_TMPL DIGX_EP_MSG_TMPL_B.TXT_SUBJECT_TMPL%TYPE,
          p_DOMAIN_OBJECT_EXTN DIGX_EP_MSG_TMPL_B.DOMAIN_OBJECT_EXTN%TYPE,
          p_DETERMINANT_VALUE DIGX_EP_MSG_TMPL_B.DETERMINANT_VALUE%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_EP_MSG_TMPL_B') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_EP_MSG_TMPL_B t
          WHERE (t.COD_TMPL_ID=p_COD_TMPL_ID OR (t.COD_TMPL_ID IS NULL AND p_COD_TMPL_ID IS NULL))
            AND (t.DESTINATION_TYPE=p_DESTINATION_TYPE OR (t.DESTINATION_TYPE IS NULL AND p_DESTINATION_TYPE IS NULL))
            AND (t.DETERMINANT_VALUE=p_DETERMINANT_VALUE OR (t.DETERMINANT_VALUE IS NULL AND p_DETERMINANT_VALUE IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_EP_MSG_TMPL_B',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.MSG_TMPL_NAME=p_MSG_TMPL_NAME OR (r.MSG_TMPL_NAME IS NULL AND p_MSG_TMPL_NAME IS NULL))
                AND (r.MSG_TMPL_DESC=p_MSG_TMPL_DESC OR (r.MSG_TMPL_DESC IS NULL AND p_MSG_TMPL_DESC IS NULL))
                AND (r.TXT_MSG_TMPL=p_TXT_MSG_TMPL OR (r.TXT_MSG_TMPL IS NULL AND p_TXT_MSG_TMPL IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL))
                AND (r.OBJECT_STATUS=p_OBJECT_STATUS OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
                AND (r.TXT_SUBJECT_TMPL=p_TXT_SUBJECT_TMPL OR (r.TXT_SUBJECT_TMPL IS NULL AND p_TXT_SUBJECT_TMPL IS NULL))
                AND (r.DOMAIN_OBJECT_EXTN=p_DOMAIN_OBJECT_EXTN OR (r.DOMAIN_OBJECT_EXTN IS NULL AND p_DOMAIN_OBJECT_EXTN IS NULL)) THEN
            recognize('DIGX_EP_MSG_TMPL_B',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_EP_MSG_TMPL_B');
    END;
    PROCEDURE put_20_ep_evt_rec_b(
          p_COD_ACT_ID DIGX_EP_EVT_REC_B.COD_ACT_ID%TYPE,
          p_COD_EVENT_ID DIGX_EP_EVT_REC_B.COD_EVENT_ID%TYPE,
          p_COD_ACTION_ID DIGX_EP_EVT_REC_B.COD_ACTION_ID%TYPE,
          p_COD_MSG_TMPL_ID DIGX_EP_EVT_REC_B.COD_MSG_TMPL_ID%TYPE,
          p_TXT_DEST_TYP DIGX_EP_EVT_REC_B.TXT_DEST_TYP%TYPE,
          p_COD_DEC_ID DIGX_EP_EVT_REC_B.COD_DEC_ID%TYPE,
          p_FLG_CONDITIONAL DIGX_EP_EVT_REC_B.FLG_CONDITIONAL%TYPE,
          p_SUBSCRIBER_TYPE DIGX_EP_EVT_REC_B.SUBSCRIBER_TYPE%TYPE,
          p_RECIPIENT_TYPE DIGX_EP_EVT_REC_B.RECIPIENT_TYPE%TYPE,
          p_ALERTTYPE DIGX_EP_EVT_REC_B.ALERTTYPE%TYPE,
          p_DOMAIN_OBJECT_EXTN DIGX_EP_EVT_REC_B.DOMAIN_OBJECT_EXTN%TYPE,
          p_LOCALE DIGX_EP_EVT_REC_B.LOCALE%TYPE,
          p_GROUPE_NAME DIGX_EP_EVT_REC_B.GROUPE_NAME%TYPE,
          p_BANKER_TYPE DIGX_EP_EVT_REC_B.BANKER_TYPE%TYPE,
          p_AMOUNT DIGX_EP_EVT_REC_B.AMOUNT%TYPE,
          p_UNSECURE_MSG_TMPL_ID DIGX_EP_EVT_REC_B.UNSECURE_MSG_TMPL_ID%TYPE,
          p_SUBSCRIBER_VALUE DIGX_EP_EVT_REC_B.SUBSCRIBER_VALUE%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_EP_EVT_REC_B') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_EP_EVT_REC_B t
          WHERE (t.COD_ACT_ID=p_COD_ACT_ID OR (t.COD_ACT_ID IS NULL AND p_COD_ACT_ID IS NULL))
            AND (t.COD_EVENT_ID=p_COD_EVENT_ID OR (t.COD_EVENT_ID IS NULL AND p_COD_EVENT_ID IS NULL))
            AND (t.COD_ACTION_ID=p_COD_ACTION_ID OR (t.COD_ACTION_ID IS NULL AND p_COD_ACTION_ID IS NULL))
            AND (t.TXT_DEST_TYP=p_TXT_DEST_TYP OR (t.TXT_DEST_TYP IS NULL AND p_TXT_DEST_TYP IS NULL))
            AND (t.LOCALE=p_LOCALE OR (t.LOCALE IS NULL AND p_LOCALE IS NULL))
            AND (t.SUBSCRIBER_TYPE=p_SUBSCRIBER_TYPE OR (t.SUBSCRIBER_TYPE IS NULL AND p_SUBSCRIBER_TYPE IS NULL))
            AND (t.SUBSCRIBER_VALUE=p_SUBSCRIBER_VALUE OR (t.SUBSCRIBER_VALUE IS NULL AND p_SUBSCRIBER_VALUE IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_EP_EVT_REC_B',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.COD_MSG_TMPL_ID=p_COD_MSG_TMPL_ID OR (r.COD_MSG_TMPL_ID IS NULL AND p_COD_MSG_TMPL_ID IS NULL))
                AND (r.COD_DEC_ID=p_COD_DEC_ID OR (r.COD_DEC_ID IS NULL AND p_COD_DEC_ID IS NULL))
                AND (r.FLG_CONDITIONAL=p_FLG_CONDITIONAL OR (r.FLG_CONDITIONAL IS NULL AND p_FLG_CONDITIONAL IS NULL))
                AND (r.RECIPIENT_TYPE=p_RECIPIENT_TYPE OR (r.RECIPIENT_TYPE IS NULL AND p_RECIPIENT_TYPE IS NULL))
                AND (r.ALERTTYPE=p_ALERTTYPE OR (r.ALERTTYPE IS NULL AND p_ALERTTYPE IS NULL))
                AND (r.DOMAIN_OBJECT_EXTN=p_DOMAIN_OBJECT_EXTN OR (r.DOMAIN_OBJECT_EXTN IS NULL AND p_DOMAIN_OBJECT_EXTN IS NULL))
                AND (r.GROUPE_NAME=p_GROUPE_NAME OR (r.GROUPE_NAME IS NULL AND p_GROUPE_NAME IS NULL))
                AND (r.BANKER_TYPE=p_BANKER_TYPE OR (r.BANKER_TYPE IS NULL AND p_BANKER_TYPE IS NULL))
                AND (r.AMOUNT=p_AMOUNT OR (r.AMOUNT IS NULL AND p_AMOUNT IS NULL))
                AND (r.UNSECURE_MSG_TMPL_ID=p_UNSECURE_MSG_TMPL_ID OR (r.UNSECURE_MSG_TMPL_ID IS NULL AND p_UNSECURE_MSG_TMPL_ID IS NULL)) THEN
            recognize('DIGX_EP_EVT_REC_B',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_EP_EVT_REC_B');
    END;
    PROCEDURE put_21_md_service_attr(
          p_COD_SERVICE_ATTR_ID DIGX_MD_SERVICE_ATTR.COD_SERVICE_ATTR_ID%TYPE,
          p_TYP_DATA_AVAIL DIGX_MD_SERVICE_ATTR.TYP_DATA_AVAIL%TYPE,
          p_TYP_DATA_SRC DIGX_MD_SERVICE_ATTR.TYP_DATA_SRC%TYPE,
          p_COD_ATTR_ID DIGX_MD_SERVICE_ATTR.COD_ATTR_ID%TYPE,
          p_COD_SERVICE_ID DIGX_MD_SERVICE_ATTR.COD_SERVICE_ID%TYPE,
          p_PARAMETER_NAME DIGX_MD_SERVICE_ATTR.PARAMETER_NAME%TYPE,
          p_REF_ENT_DEFN_ID DIGX_MD_SERVICE_ATTR.REF_ENT_DEFN_ID%TYPE,
          p_KEY_SERVICE_ATTR_ID DIGX_MD_SERVICE_ATTR.KEY_SERVICE_ATTR_ID%TYPE,
          p_CREATED_BY DIGX_MD_SERVICE_ATTR.CREATED_BY%TYPE,
          p_CREATION_DATE DIGX_MD_SERVICE_ATTR.CREATION_DATE%TYPE,
          p_LAST_UPDATED_BY DIGX_MD_SERVICE_ATTR.LAST_UPDATED_BY%TYPE,
          p_LAST_UPDATED_DATE DIGX_MD_SERVICE_ATTR.LAST_UPDATED_DATE%TYPE,
          p_OBJECT_VERSION_NUMBER DIGX_MD_SERVICE_ATTR.OBJECT_VERSION_NUMBER%TYPE,
          p_OBJECT_STATUS DIGX_MD_SERVICE_ATTR.OBJECT_STATUS%TYPE,
          p_REF_FIELD_DEFN_ID DIGX_MD_SERVICE_ATTR.REF_FIELD_DEFN_ID%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_MD_SERVICE_ATTR') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_MD_SERVICE_ATTR t
          WHERE (t.COD_SERVICE_ATTR_ID=p_COD_SERVICE_ATTR_ID OR (t.COD_SERVICE_ATTR_ID IS NULL AND p_COD_SERVICE_ATTR_ID IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_MD_SERVICE_ATTR',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.TYP_DATA_AVAIL=p_TYP_DATA_AVAIL OR (r.TYP_DATA_AVAIL IS NULL AND p_TYP_DATA_AVAIL IS NULL))
                AND (r.TYP_DATA_SRC=p_TYP_DATA_SRC OR (r.TYP_DATA_SRC IS NULL AND p_TYP_DATA_SRC IS NULL))
                AND (r.COD_ATTR_ID=p_COD_ATTR_ID OR (r.COD_ATTR_ID IS NULL AND p_COD_ATTR_ID IS NULL))
                AND (r.COD_SERVICE_ID=p_COD_SERVICE_ID OR (r.COD_SERVICE_ID IS NULL AND p_COD_SERVICE_ID IS NULL))
                AND (r.PARAMETER_NAME=p_PARAMETER_NAME OR (r.PARAMETER_NAME IS NULL AND p_PARAMETER_NAME IS NULL))
                AND (r.REF_ENT_DEFN_ID=p_REF_ENT_DEFN_ID OR (r.REF_ENT_DEFN_ID IS NULL AND p_REF_ENT_DEFN_ID IS NULL))
                AND (r.KEY_SERVICE_ATTR_ID=p_KEY_SERVICE_ATTR_ID OR (r.KEY_SERVICE_ATTR_ID IS NULL AND p_KEY_SERVICE_ATTR_ID IS NULL))
                AND (r.CREATED_BY=p_CREATED_BY OR (r.CREATED_BY IS NULL AND p_CREATED_BY IS NULL))
                AND (r.CREATION_DATE IS NULL)=(p_CREATION_DATE IS NULL)
                AND (r.LAST_UPDATED_BY=p_LAST_UPDATED_BY OR (r.LAST_UPDATED_BY IS NULL AND p_LAST_UPDATED_BY IS NULL))
                AND (r.LAST_UPDATED_DATE IS NULL)=(p_LAST_UPDATED_DATE IS NULL)
                AND (r.OBJECT_VERSION_NUMBER=p_OBJECT_VERSION_NUMBER OR (r.OBJECT_VERSION_NUMBER IS NULL AND p_OBJECT_VERSION_NUMBER IS NULL))
                AND (r.OBJECT_STATUS=p_OBJECT_STATUS OR (r.OBJECT_STATUS IS NULL AND p_OBJECT_STATUS IS NULL))
                AND (r.REF_FIELD_DEFN_ID=p_REF_FIELD_DEFN_ID OR (r.REF_FIELD_DEFN_ID IS NULL AND p_REF_FIELD_DEFN_ID IS NULL)) THEN
            recognize('DIGX_MD_SERVICE_ATTR',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_MD_SERVICE_ATTR');
    END;
    PROCEDURE put_22_ep_msg_src_b(
          p_COD_MESS_TMPL_ID DIGX_EP_MSG_SRC_B.COD_MESS_TMPL_ID%TYPE,
          p_COD_ATTR_ID DIGX_EP_MSG_SRC_B.COD_ATTR_ID%TYPE,
          p_COD_ACT_ID DIGX_EP_MSG_SRC_B.COD_ACT_ID%TYPE,
          p_COD_SERVICE_ATTR_ID DIGX_EP_MSG_SRC_B.COD_SERVICE_ATTR_ID%TYPE,
          p_DETERMINANT_VALUE DIGX_EP_MSG_SRC_B.DETERMINANT_VALUE%TYPE) IS
      hits NUMBER := 0;
      tracked BOOLEAN := FALSE;
    BEGIN
      IF NOT tables_used.EXISTS('DIGX_EP_MSG_SRC_B') THEN RETURN; END IF;
      FOR r IN (SELECT ROWIDTOCHAR(t.ROWID) AS physical_id,t.* FROM DIGX_EP_MSG_SRC_B t
          WHERE (t.COD_MESS_TMPL_ID=p_COD_MESS_TMPL_ID OR (t.COD_MESS_TMPL_ID IS NULL AND p_COD_MESS_TMPL_ID IS NULL))
            AND (t.COD_ATTR_ID=p_COD_ATTR_ID OR (t.COD_ATTR_ID IS NULL AND p_COD_ATTR_ID IS NULL))
            AND (t.COD_ACT_ID=p_COD_ACT_ID OR (t.COD_ACT_ID IS NULL AND p_COD_ACT_ID IS NULL))
            AND (t.DETERMINANT_VALUE=p_DETERMINANT_VALUE OR (t.DETERMINANT_VALUE IS NULL AND p_DETERMINANT_VALUE IS NULL))) LOOP
        hits:=hits+1;
        IF needs_check('DIGX_EP_MSG_SRC_B',r.physical_id) THEN
          tracked:=TRUE;
          IF (r.COD_SERVICE_ATTR_ID=p_COD_SERVICE_ATTR_ID OR (r.COD_SERVICE_ATTR_ID IS NULL AND p_COD_SERVICE_ATTR_ID IS NULL)) THEN
            recognize('DIGX_EP_MSG_SRC_B',r.physical_id);
          END IF;
        END IF;
      END LOOP;
      require_ok(NOT tracked OR hits=1,'Duplicate recorded business key in DIGX_EP_MSG_SRC_B');
    END;
    PROCEDURE previous_03 IS
    BEGIN
      put_1_az_resource('host-to-host-management','host-to-host-managementDisplayName','host-to-host-managementDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
      put_1_az_resource('host-to-host-search','host-to-host-searchDisplayName','host-to-host-searchDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
      put_1_az_resource('host-to-host-details','host-to-host-detailsDisplayName','host-to-host-detailsDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
      put_1_az_resource('host-to-host-review','host-to-host-reviewDisplayName','host-to-host-reviewDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.searchDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.searchDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientIdDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientIdDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submitDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submitDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.editDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.editDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disableDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disableDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View','HTH Management search view','HTH Management search view','HTH Management search view Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View','HTH Management validate UAM Client ID view','HTH Management validate UAM Client ID view','HTH Management validate UAM Client ID view Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform','HTH Management submit perform','HTH Management submit perform','HTH Management submit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve','HTH Management submit approve','HTH Management submit approve','HTH Management submit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform','HTH Management edit perform','HTH Management edit perform','HTH Management edit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve','HTH Management edit approve','HTH Management edit approve','HTH Management edit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform','HTH Management disable perform','HTH Management disable perform','HTH Management disable perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve','HTH Management disable approve','HTH Management disable approve','HTH Management disable approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_4_az_resource_action('hthmgmtui202604220101','VIW','host-to-host-management','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
      put_4_az_resource_action('hthmgmtuisearch202604220101','VIW','host-to-host-search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
      put_4_az_resource_action('hthmgmtuidetail202604220101','VIW','host-to-host-details','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
      put_4_az_resource_action('hthmgmtuireview202604220101','VIW','host-to-host-review','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
      put_4_az_resource_action('hthmgmtsvcsearch202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
      put_4_az_resource_action('hthmgmtsvcvalidate202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');
      put_4_az_resource_action('hthmgmtsvcsubmit202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');
      put_4_az_resource_action('hthmgmtsvcsubmitapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');
      put_4_az_resource_action('hthmgmtsvcedit202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');
      put_4_az_resource_action('hthmgmtsvceditapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');
      put_4_az_resource_action('hthmgmtsvcdisable202604220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');
      put_4_az_resource_action('hthmgmtsvcdisableapr202604220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve');
      put_6_cm_task('PP_N_HTH_ENB','Host to Host Management - Enable','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
      put_6_cm_task('PP_N_HTH_EDT','Host to Host Management - Edit','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
      put_6_cm_task('PP_N_HTH_DIS','Host to Host Management - Disable','PP','Y','ADMINISTRATION','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
      put_7_cm_task_aspects('PP_N_HTH_ENB','approval','Y');
      put_7_cm_task_aspects('PP_N_HTH_ENB','audit','Y');
      put_7_cm_task_aspects('PP_N_HTH_ENB','blackout','Y');
      put_7_cm_task_aspects('PP_N_HTH_EDT','approval','Y');
      put_7_cm_task_aspects('PP_N_HTH_EDT','audit','Y');
      put_7_cm_task_aspects('PP_N_HTH_EDT','blackout','Y');
      put_7_cm_task_aspects('PP_N_HTH_DIS','approval','Y');
      put_7_cm_task_aspects('PP_N_HTH_DIS','audit','Y');
      put_7_cm_task_aspects('PP_N_HTH_DIS','blackout','Y');
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','PP_N_HTH_ENB','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','PP_N_HTH_EDT','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','PP_N_HTH_DIS','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      put_1_az_resource('host-to-host-certificate-management','host-to-host-certificate-managementDisplayName','host-to-host-certificate-managementDescription','UCN','PRM',NULL,'system',SYSDATE,'system','A',SYSDATE,1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.searchDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.searchDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submitDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submitDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.downloadDisplayName','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.downloadDescription','SVC','PRM','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View','HTH Certificate search view','HTH Certificate search view','HTH Certificate search view Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform','HTH Certificate submit perform','HTH Certificate submit perform','HTH Certificate submit perform Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve','HTH Certificate submit approve','HTH Certificate submit approve','HTH Certificate submit approve Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View','HTH Certificate download view','HTH Certificate download view','HTH Certificate download view Description','system',SYSDATE,'system',SYSDATE,'A',1);
      put_4_az_resource_action('hthcertmgmtcmui202606220101','VIW','host-to-host-certificate-management','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
      put_4_az_resource_action('hthcertsvcsearch202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
      put_4_az_resource_action('hthcertsvcsubmit202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform');
      put_4_az_resource_action('hthcertsvcsubmitapr202606220101','APR','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve');
      put_4_az_resource_action('hthcertsvcdownload202606220101','PRM','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.search_View');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Perform');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit_Approve');
      put_5_az_entgroup_ent_mappi('PP','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.download_View');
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
      put_6_cm_task('PP_N_HTH_CERT_UPL','Host to Host Certificate Management - Upload','AH_MN','Y','MAINTENANCE','BO','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1);
      put_7_cm_task_aspects('PP_N_HTH_CERT_UPL','approval','Y');
      put_7_cm_task_aspects('PP_N_HTH_CERT_UPL','audit','Y');
      put_7_cm_task_aspects('PP_N_HTH_CERT_UPL','blackout','Y');
      put_7_cm_task_aspects('PP_N_HTH_CERT_UPL','2fa','Y');
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM (SELECT TO_NUMBER(MAX(TO_NUMBER(ID))) + 1 AS ID FROM DIGX_CM_RESOURCE_TASK_REL) A),'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit','PP_N_HTH_CERT_UPL','ofssuser',SYSDATE,'ofssuser',SYSDATE,NULL,1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      put_1_az_resource('hth-account-linkage', 'hth-account-linkageDisplayName',
         'hth-account-linkageDescription', 'UCN', 'PRM', NULL,
         'system', SYSDATE, 'system', 'A', SYSDATE, 1);
      put_1_az_resource('hth-api-service-mapping', 'hth-api-service-mappingDisplayName',
         'hth-api-service-mappingDescription', 'UCN', 'PRM', NULL,
         'system', SYSDATE, 'system', 'A', SYSDATE, 1);
      put_1_az_resource('review-hth-user-access', 'review-hth-user-accessDisplayName',
         'review-hth-user-accessDescription', 'UCN', 'PRM', NULL,
         'system', SYSDATE, 'system', 'A', SYSDATE, 1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search',
         'HTH User Access search', 'HTH User Access search service', 'SVC', 'PRM',
         'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts',
         'HTH User Access accounts', 'HTH User Access eligible accounts service',
         'SVC', 'PRM', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
         'HTH User Access submit', 'HTH User Access submit service', 'SVC', 'PRM',
         'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
         'HTH User Access edit', 'HTH User Access edit service', 'SVC', 'PRM',
         'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
         'HTH User Access delete', 'HTH User Access delete service', 'SVC', 'PRM',
         'system', SYSDATE, 'system', SYSDATE, 'A', 1);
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
      put_4_az_resource_action('hthuaui-base-2026082501', 'VIW', 'user-access-management-base',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
      put_4_az_resource_action('hthuaui-valid-2026082501', 'VIW', 'validation',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
      put_4_az_resource_action('hthuaui-list-2026082501', 'VIW', 'user-list-details',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
      put_4_az_resource_action('hthuaui-summary-2026082501', 'VIW', 'summary',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
      put_4_az_resource_action('hthuaui-map-2026082501', 'VIW', 'mapping-modules',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
      put_4_az_resource_action('hthuaui-link-2026082501', 'VIW', 'hth-account-linkage',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
      put_4_az_resource_action('hthuaui-api-2026082501', 'VIW', 'hth-api-service-mapping',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
      put_4_az_resource_action('hthuaui-review-2026082501', 'VIW', 'review-hth-user-access',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
      put_4_az_resource_action('hthuasvc-search-2026082501', 'PRM',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
      put_4_az_resource_action('hthuasvc-accts-2026082501', 'PRM',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
      put_4_az_resource_action('hthuasvc-submit-2026082501', 'PRM',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform');
      put_4_az_resource_action('hthuasvc-submit-apr-20260825', 'APR',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve');
      put_4_az_resource_action('hthuasvc-edit-2026082501', 'PRM',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform');
      put_4_az_resource_action('hthuasvc-edit-apr-2026082501', 'APR',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve');
      put_4_az_resource_action('hthuasvc-delete-2026082501', 'PRM',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform');
      put_4_az_resource_action('hthuasvc-delete-apr-20260825', 'APR',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.search_View');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.accounts_View');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Perform');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit_Approve');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Perform');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit_Approve');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Perform');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete_Approve');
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
        ) SELECT * FROM candidates) LOOP
        put_9_az_policy_ent_map(src.ENTITLEMENT_ID,src.POLICY_ID);
      END LOOP;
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
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM
                (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
                   FROM DIGX_CM_RESOURCE_TASK_REL) A),
             'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
             'UAT_N_HUA_NEW', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM
                (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
                   FROM DIGX_CM_RESOURCE_TASK_REL) A),
             'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
             'UAT_N_HUA_EDT', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM
                (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
                   FROM DIGX_CM_RESOURCE_TASK_REL) A),
             'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
             'UAT_N_HUA_DEL', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
         'HTH API Password generate', 'HTH API Password generate service', 'SVC', 'PRM',
         'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked',
         'HTH API Password masked', 'HTH API Password masked view service', 'SVC', 'PRM',
         'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_2_az_resource('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
         'HTH API Password reveal', 'HTH API Password reveal service', 'SVC', 'PRM',
         'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform',
           'HTH API Password generate perform', 'HTH API Password generate perform',
           'Generate or regenerate a one-time HTH API password setup code', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View',
           'HTH API Password masked view', 'HTH API Password masked view',
           'View masked HTH API password code lifecycle status', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform',
           'HTH API Password reveal perform', 'HTH API Password reveal perform',
           'Reveal plaintext HTH API password code (audit logged)', 'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_4_az_resource_action('hthapsvc-gen-2026083001', 'PRM',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform');
      put_4_az_resource_action('hthapsvc-mask-2026083001', 'PRM',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View');
      put_4_az_resource_action('hthapsvc-reveal-2026083001', 'PRM',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
              'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate_Perform');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.masked_View');
      put_5_az_entgroup_ent_mappi('UAT', 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal_Perform');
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
        ) SELECT * FROM candidates) LOOP
        put_9_az_policy_ent_map(src.ENTITLEMENT_ID,src.POLICY_ID);
      END LOOP;
      put_6_cm_task('UAT_N_HAP_GEN', 'HTH API Password - Generate', 'UAT', 'Y', 'MAINTENANCE',
         'BO', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
      put_6_cm_task('UAT_N_HAP_RVL', 'HTH API Password - Reveal', 'UAT', 'Y', 'MAINTENANCE',
         'BO', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1);
      put_7_cm_task_aspects('UAT_N_HAP_GEN', 'audit', 'Y');
      put_7_cm_task_aspects('UAT_N_HAP_GEN', 'blackout', 'Y');
      put_7_cm_task_aspects('UAT_N_HAP_RVL', 'audit', 'Y');
      put_7_cm_task_aspects('UAT_N_HAP_RVL', 'blackout', 'Y');
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM
                (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
                   FROM DIGX_CM_RESOURCE_TASK_REL) A),
             'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.generate',
             'UAT_N_HAP_GEN', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT A.ID FROM
                (SELECT NVL(MAX(TO_NUMBER(ID)), 0) + 1 AS ID
                   FROM DIGX_CM_RESOURCE_TASK_REL) A),
             'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reveal',
             'UAT_N_HAP_RVL', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      put_7_cm_task_aspects('CM_N_HAP_SETUP', 'audit', 'Y');
      put_7_cm_task_aspects('CM_N_HAP_RESET', 'audit', 'Y');
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) END), 0) + 1
                 FROM DIGX_CM_RESOURCE_TASK_REL),
             'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup',
             'CM_N_HAP_SETUP', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (ID,RESOURCE_NAME,TASK_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT (SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID, '^[0-9]+$') THEN TO_NUMBER(ID) END), 0) + 1
                 FROM DIGX_CM_RESOURCE_TASK_REL),
             'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset',
             'CM_N_HAP_RESET', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, NULL, 1 FROM DUAL
        ) SELECT * FROM candidates) LOOP
        put_8_cm_resource_task_rel(src.ID,src.RESOURCE_NAME,src.TASK_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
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
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.status_View', 'View HTH API Password Status',
           'View HTH API Password Status', 'View current-user HTH API Password status',
           'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup_Perform', 'Set Up HTH API Password',
           'Set Up HTH API Password', 'Set up the current HTH API user password',
           'system', SYSDATE, 'system', SYSDATE, 'A', 1);
      put_3_az_entitlement('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset_Perform', 'Reset HTH API Password',
           'Reset HTH API Password', 'Reset the current HTH API user password',
           'system', SYSDATE, 'system', SYSDATE, 'A', 1);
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
      FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT 'UAT_N_HAP_REGEN','HTH API Password Code - Re-Generate',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
           FROM DIGX_CM_TASK WHERE ID='UAT_N_HAP_GEN'
        ) SELECT * FROM candidates) LOOP
        put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      put_7_cm_task_aspects('UAT_N_HAP_REGEN','audit','Y');
      FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT 'MT_N_CUS_HTH','HTH User Management - Create',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
           FROM DIGX_CM_TASK WHERE ID='MT_N_CUS'
        ) SELECT * FROM candidates) LOOP
        put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      put_7_cm_task_aspects('MT_N_CUS_HTH','audit','Y');
      FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT 'MT_N_UUS_HTH','HTH User Management - Edit',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
           FROM DIGX_CM_TASK WHERE ID='MT_N_UUS'
        ) SELECT * FROM candidates) LOOP
        put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      put_7_cm_task_aspects('MT_N_UUS_HTH','audit','Y');
      FOR src IN (WITH candidates (ID,NAME,PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT 'MT_N_RUS_HTH','HTH User Management - View',PARENT_ID,EXECUTABLE,TASK_TYPE,MODULE_TYPE,USER,SYSDATE,USER,SYSDATE,OBJECT_STATUS,1
           FROM DIGX_CM_TASK WHERE ID='MT_N_RUS'
        ) SELECT * FROM candidates) LOOP
        put_6_cm_task(src.ID,src.NAME,src.PARENT_ID,src.EXECUTABLE,src.TASK_TYPE,src.MODULE_TYPE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      put_7_cm_task_aspects('MT_N_RUS_HTH','audit','Y');
    END;
    PROCEDURE previous_04 IS
    BEGIN
      FOR src IN (WITH candidates (ID,MAINTENANCE_ID,ENTITY_VALUE,TASK_ID,ENTITY_TYPE,DETERMINANT_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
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
           ) MAX_ID
        ) SELECT * FROM candidates) LOOP
        put_10_au_mapping(src.ID,src.MAINTENANCE_ID,src.ENTITY_VALUE,src.TASK_ID,src.ENTITY_TYPE,src.DETERMINANT_VALUE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (MAP_ID,LEVEL_NO,AUTH_TYPE_ID) AS (
          SELECT ID, 1, 'SIGNEROTPITOKEN'
            FROM DIGX_AU_MAPPING
           WHERE TASK_ID = 'PP_N_HTH_CERT_UPL'
        ) SELECT * FROM candidates) LOOP
        put_11_au_mapping_param(src.MAP_ID,src.LEVEL_NO,src.AUTH_TYPE_ID);
      END LOOP;
      FOR src IN (WITH candidates (ID,MAINTENANCE_ID,ENTITY_VALUE,TASK_ID,ENTITY_TYPE,DETERMINANT_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT TO_CHAR((SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID,'^[0-9]+$') THEN TO_NUMBER(ID) END),0)
           FROM DIGX_AU_MAPPING) + ROW_NUMBER() OVER (ORDER BY M.ID)),
           M.MAINTENANCE_ID, M.ENTITY_VALUE, 'UAT_N_HUA_NEW', M.ENTITY_TYPE, M.DETERMINANT_VALUE,
           USER, SYSDATE, USER, SYSDATE, M.OBJECT_STATUS, 1
           FROM DIGX_AU_MAPPING M WHERE M.TASK_ID = 'UAT_N_CA'
        ) SELECT * FROM candidates) LOOP
        put_10_au_mapping(src.ID,src.MAINTENANCE_ID,src.ENTITY_VALUE,src.TASK_ID,src.ENTITY_TYPE,src.DETERMINANT_VALUE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (MAP_ID,LEVEL_NO,AUTH_TYPE_ID) AS (
          SELECT N.ID, P.LEVEL_NO, P.AUTH_TYPE_ID FROM DIGX_AU_MAPPING M
           JOIN DIGX_AU_MAPPING_PARAM P ON P.MAP_ID=M.ID
           JOIN DIGX_AU_MAPPING N ON N.TASK_ID='UAT_N_HUA_NEW'
           AND (N.MAINTENANCE_ID=M.MAINTENANCE_ID OR (N.MAINTENANCE_ID IS NULL AND M.MAINTENANCE_ID IS NULL))
           AND (N.ENTITY_VALUE=M.ENTITY_VALUE OR (N.ENTITY_VALUE IS NULL AND M.ENTITY_VALUE IS NULL))
           AND (N.ENTITY_TYPE=M.ENTITY_TYPE OR (N.ENTITY_TYPE IS NULL AND M.ENTITY_TYPE IS NULL))
           AND (N.DETERMINANT_VALUE=M.DETERMINANT_VALUE OR (N.DETERMINANT_VALUE IS NULL AND M.DETERMINANT_VALUE IS NULL))
           WHERE M.TASK_ID='UAT_N_CA'
        ) SELECT * FROM candidates) LOOP
        put_11_au_mapping_param(src.MAP_ID,src.LEVEL_NO,src.AUTH_TYPE_ID);
      END LOOP;
      FOR src IN (WITH candidates (ID,MAINTENANCE_ID,ENTITY_VALUE,TASK_ID,ENTITY_TYPE,DETERMINANT_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT TO_CHAR((SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID,'^[0-9]+$') THEN TO_NUMBER(ID) END),0)
           FROM DIGX_AU_MAPPING) + ROW_NUMBER() OVER (ORDER BY M.ID)),
           M.MAINTENANCE_ID, M.ENTITY_VALUE, 'UAT_N_HUA_EDT', M.ENTITY_TYPE, M.DETERMINANT_VALUE,
           USER, SYSDATE, USER, SYSDATE, M.OBJECT_STATUS, 1
           FROM DIGX_AU_MAPPING M WHERE M.TASK_ID = 'UAT_N_UA'
        ) SELECT * FROM candidates) LOOP
        put_10_au_mapping(src.ID,src.MAINTENANCE_ID,src.ENTITY_VALUE,src.TASK_ID,src.ENTITY_TYPE,src.DETERMINANT_VALUE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (MAP_ID,LEVEL_NO,AUTH_TYPE_ID) AS (
          SELECT N.ID, P.LEVEL_NO, P.AUTH_TYPE_ID FROM DIGX_AU_MAPPING M
           JOIN DIGX_AU_MAPPING_PARAM P ON P.MAP_ID=M.ID
           JOIN DIGX_AU_MAPPING N ON N.TASK_ID='UAT_N_HUA_EDT'
           AND (N.MAINTENANCE_ID=M.MAINTENANCE_ID OR (N.MAINTENANCE_ID IS NULL AND M.MAINTENANCE_ID IS NULL))
           AND (N.ENTITY_VALUE=M.ENTITY_VALUE OR (N.ENTITY_VALUE IS NULL AND M.ENTITY_VALUE IS NULL))
           AND (N.ENTITY_TYPE=M.ENTITY_TYPE OR (N.ENTITY_TYPE IS NULL AND M.ENTITY_TYPE IS NULL))
           AND (N.DETERMINANT_VALUE=M.DETERMINANT_VALUE OR (N.DETERMINANT_VALUE IS NULL AND M.DETERMINANT_VALUE IS NULL))
           WHERE M.TASK_ID='UAT_N_UA'
        ) SELECT * FROM candidates) LOOP
        put_11_au_mapping_param(src.MAP_ID,src.LEVEL_NO,src.AUTH_TYPE_ID);
      END LOOP;
      FOR src IN (WITH candidates (ID,MAINTENANCE_ID,ENTITY_VALUE,TASK_ID,ENTITY_TYPE,DETERMINANT_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER) AS (
          SELECT TO_CHAR((SELECT NVL(MAX(CASE WHEN REGEXP_LIKE(ID,'^[0-9]+$') THEN TO_NUMBER(ID) END),0)
           FROM DIGX_AU_MAPPING) + ROW_NUMBER() OVER (ORDER BY M.ID)),
           M.MAINTENANCE_ID, M.ENTITY_VALUE, 'UAT_N_HUA_DEL', M.ENTITY_TYPE, M.DETERMINANT_VALUE,
           USER, SYSDATE, USER, SYSDATE, M.OBJECT_STATUS, 1
           FROM DIGX_AU_MAPPING M WHERE M.TASK_ID = 'UAT_N_DA'
        ) SELECT * FROM candidates) LOOP
        put_10_au_mapping(src.ID,src.MAINTENANCE_ID,src.ENTITY_VALUE,src.TASK_ID,src.ENTITY_TYPE,src.DETERMINANT_VALUE,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_STATUS,src.OBJECT_VERSION_NUMBER);
      END LOOP;
      FOR src IN (WITH candidates (MAP_ID,LEVEL_NO,AUTH_TYPE_ID) AS (
          SELECT N.ID, P.LEVEL_NO, P.AUTH_TYPE_ID FROM DIGX_AU_MAPPING M
           JOIN DIGX_AU_MAPPING_PARAM P ON P.MAP_ID=M.ID
           JOIN DIGX_AU_MAPPING N ON N.TASK_ID='UAT_N_HUA_DEL'
           AND (N.MAINTENANCE_ID=M.MAINTENANCE_ID OR (N.MAINTENANCE_ID IS NULL AND M.MAINTENANCE_ID IS NULL))
           AND (N.ENTITY_VALUE=M.ENTITY_VALUE OR (N.ENTITY_VALUE IS NULL AND M.ENTITY_VALUE IS NULL))
           AND (N.ENTITY_TYPE=M.ENTITY_TYPE OR (N.ENTITY_TYPE IS NULL AND M.ENTITY_TYPE IS NULL))
           AND (N.DETERMINANT_VALUE=M.DETERMINANT_VALUE OR (N.DETERMINANT_VALUE IS NULL AND M.DETERMINANT_VALUE IS NULL))
           WHERE M.TASK_ID='UAT_N_DA'
        ) SELECT * FROM candidates) LOOP
        put_11_au_mapping_param(src.MAP_ID,src.LEVEL_NO,src.AUTH_TYPE_ID);
      END LOOP;
    END;
    PROCEDURE previous_05 IS
    BEGIN
      put_12_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management submit approval','assembler class for Host to Host Management submit approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);
      put_13_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);
      put_12_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management edit approval','assembler class for Host to Host Management edit approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);
      put_13_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);
      put_12_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','approval_assembler','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','N','assembler class for Host to Host Management disable approval','assembler class for Host to Host Management disable approval','system',SYSDATE,'system',SYSDATE,'A',1,'N',NULL);
      put_13_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','ApprovalAssemblers','com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostManagementApprovalAssembler','01','system',SYSDATE,'system',SYSDATE);
      put_12_fw_config_all_b('HTH_MANAGEMENT_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
      put_12_fw_config_all_b('HTH_MANAGEMENT_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementApiRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
      put_12_fw_config_all_b('HTH_UAM_CLIENT_REGISTRY_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUamClientRegistryRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
      put_12_fw_config_all_b('HTH_REQUEST_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
      put_12_fw_config_all_b('HTH_REQUEST_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestApiRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
      put_12_fw_config_all_b('HTH_API_MASTER_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiMasterRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
      put_12_fw_config_all_b('HTH_API_URI_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiUriRepositoryAdapter', 'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, null, null, 'N', null);
      put_13_fw_config_all_o('HTH_MANAGEMENT_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_13_fw_config_all_o('HTH_MANAGEMENT_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthManagementApiRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_13_fw_config_all_o('HTH_UAM_CLIENT_REGISTRY_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUamClientRegistryRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_13_fw_config_all_o('HTH_REQUEST_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_13_fw_config_all_o('HTH_REQUEST_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthRequestApiRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_13_fw_config_all_o('HTH_API_MASTER_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiMasterRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_13_fw_config_all_o('HTH_API_URI_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories', 'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiUriRepositoryAdapter', 'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_12_fw_config_all_b(
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit',
        'approval_assembler',
        'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostCertificateApprovalAssembler',
        'N',
        'assembler class for Host to Host Certificate upload approval',
        'assembler class for Host to Host Certificate upload approval',
        'system', SYSDATE, 'system', SYSDATE, 'A', 1, 'N', NULL
      );
      put_13_fw_config_all_o(
        'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostCertificateManagement.submit',
        'ApprovalAssemblers',
        'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostCertificateApprovalAssembler',
        '01',
        'system', SYSDATE, 'system', SYSDATE
      );
      put_12_fw_config_all_b(
        'HTH_CERTIFICATE_LOCAL_REPOSITORY_ADAPTER',
        'repositoryadapterconfig',
        'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRepositoryAdapter',
        'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
        null, null, 'N', null
      );
      put_12_fw_config_all_b(
        'HTH_CERTIFICATE_REQUEST_LOCAL_REPOSITORY_ADAPTER',
        'repositoryadapterconfig',
        'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRequestRepositoryAdapter',
        'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
        null, null, 'N', null
      );
      put_13_fw_config_all_o(
        'HTH_CERTIFICATE_LOCAL_REPOSITORY_ADAPTER',
        'RepositoryAdapterFactories',
        'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRepositoryAdapter',
        'OBDX_BU',
        'ofssuser', SYSDATE, 'ofssuser', SYSDATE
      );
      put_13_fw_config_all_o(
        'HTH_CERTIFICATE_REQUEST_LOCAL_REPOSITORY_ADAPTER',
        'RepositoryAdapterFactories',
        'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthCertificateRequestRepositoryAdapter',
        'OBDX_BU',
        'ofssuser', SYSDATE, 'ofssuser', SYSDATE
      );
      put_12_fw_config_all_b(
        'HTH_USER_PROFILE_LOCAL_REPOSITORY_ADAPTER',
        'repositoryadapterconfig',
        'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserProfileRepositoryAdapter',
        'N', null, null, 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
        null, null, 'N', null
      );
      put_13_fw_config_all_o(
        'HTH_USER_PROFILE_LOCAL_REPOSITORY_ADAPTER',
        'RepositoryAdapterFactories',
        'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserProfileRepositoryAdapter',
        'OBDX_BU',
        'ofssuser', SYSDATE, 'ofssuser', SYSDATE
      );
      put_12_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
           'approval_assembler',
           'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
           'N', 'assembler class for HTH User Access submit approval',
           'assembler class for HTH User Access submit approval', 'system', SYSDATE,
           'system', SYSDATE, 'A', 1, 'N', NULL);
      put_12_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
           'approval_assembler',
           'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
           'N', 'assembler class for HTH User Access edit approval',
           'assembler class for HTH User Access edit approval', 'system', SYSDATE,
           'system', SYSDATE, 'A', 1, 'N', NULL);
      put_12_fw_config_all_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
           'approval_assembler',
           'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
           'N', 'assembler class for HTH User Access delete approval',
           'assembler class for HTH User Access delete approval', 'system', SYSDATE,
           'system', SYSDATE, 'A', 1, 'N', NULL);
      put_13_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
           'ApprovalAssemblers',
           'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
           '01', 'system', SYSDATE, 'system', SYSDATE);
      put_13_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
           'ApprovalAssemblers',
           'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
           '01', 'system', SYSDATE, 'system', SYSDATE);
      put_13_fw_config_all_o('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.delete',
           'ApprovalAssemblers',
           'com.ofss.digx.cz.bea.app.hosttohost.assembler.SubmitHostToHostUserAccessApprovalAssembler',
           '01', 'system', SYSDATE, 'system', SYSDATE);
      put_12_fw_config_all_b('HTH_USER_ACCESS_ACCOUNT_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
           'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountRepositoryAdapter',
           'N', 'Persists effective HTH user account grants and performs summary/runtime lookups.',
           'HTH user account grant repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
           NULL, 1, 'N', NULL);
      put_12_fw_config_all_b('HTH_USER_ACCESS_ACCOUNT_API_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
           'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountApiRepositoryAdapter',
           'N', 'Persists effective API grants under an HTH user account grant.',
           'HTH account API grant repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
           NULL, 1, 'N', NULL);
      put_13_fw_config_all_o('HTH_USER_ACCESS_ACCOUNT_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
           'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountRepositoryAdapter',
           'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_13_fw_config_all_o('HTH_USER_ACCESS_ACCOUNT_API_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
           'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthUserAccessAccountApiRepositoryAdapter',
           'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
      put_12_fw_config_all_b('HTH_API_PASSWORD_CODE_LOCAL_REPOSITORY_ADAPTER', 'repositoryadapterconfig',
           'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiPasswordCodeRepositoryAdapter',
           'N', 'Persists one-time HTH API password setup codes and their approval-driven lifecycle.',
           'HTH API password code repository adapter', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE,
           NULL, 1, 'N', NULL);
      put_13_fw_config_all_o('HTH_API_PASSWORD_CODE_LOCAL_REPOSITORY_ADAPTER', 'RepositoryAdapterFactories',
           'com.ofss.digx.cz.bea.domain.hosttohost.entity.repository.adapter.LocalHthApiPasswordCodeRepositoryAdapter',
           'OBDX_BU', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE);
    END;
    PROCEDURE previous_06 IS
    BEGIN
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_001', 'Host to Host Certificate request is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_001', '需要提交 Host to Host 证书请求。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_001', '需要提交 Host to Host 證書請求。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_002', 'Host to Host API Channel is not enabled for this corporate customer.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_002', '此公司客户尚未启用 Host to Host API Channel。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_002', '此公司客戶尚未啟用 Host to Host API Channel。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_003', 'At least one PEM public key is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_003', '请至少上传一个 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_003', '請至少上載一個 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_004', 'A maximum of two PEM public keys can be uploaded.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_004', '最多只能上传两个 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_004', '最多只能上載兩個 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_005', 'Public key file name is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_005', '请输入公钥文件名。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_005', '請輸入公鑰文件名。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_006', 'Invalid public key file name.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_006', '公钥文件名无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_006', '公鑰文件名無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_007', 'Only PEM format certificate files are allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_007', '只允许上传 PEM 格式的证书文件。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_007', '只允許上載 PEM 格式的證書文件。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_008', 'Duplicate PEM file names are not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_008', '不允许上传重复的 PEM 文件名。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_008', '不允許上載重複的 PEM 文件名。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_009', 'Public key content is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_009', '请输入公钥内容。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_009', '請輸入公鑰內容。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_010', 'PEM content exceeds the allowed size.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_010', 'PEM 内容超过允许大小。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_010', 'PEM 內容超過允許大小。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_011', 'Private key content is not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_011', '不允许上传私钥内容。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_011', '不允許上載私鑰內容。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_012', 'Only one PEM public key or certificate is allowed per file.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_012', '每个文件只允许包含一个 PEM 公钥或证书。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_012', '每個文件只允許包含一個 PEM 公鑰或證書。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_013', 'Only RSA public key PEM files are supported.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_013', '只支持 RSA 公钥 PEM 文件。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_013', '只支援 RSA 公鑰 PEM 文件。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_014', 'Invalid PEM content.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_014', 'PEM 内容无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_014', 'PEM 內容無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_015', 'Invalid RSA public key PEM content.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_015', 'RSA 公钥 PEM 内容无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_015', 'RSA 公鑰 PEM 內容無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_016', 'RSA public key size must be at least 2048 bits.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_016', 'RSA 公钥长度必须至少为 2048 位。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_016', 'RSA 公鑰長度必須至少為 2048 位。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_017', 'Duplicate PEM public keys are not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_017', '不允许上传重复的 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_017', '不允許上載重複的 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_018', 'The PEM public key has already been registered.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_018', '该 PEM 公钥已注册。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_018', '該 PEM 公鑰已註冊。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_019', 'Party ID is not available from session context.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_019', '无法从登录上下文取得 Party ID。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_019', '無法從登入上下文取得 Party ID。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_020', 'Certificate ID is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_020', '请输入证书 ID。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_020', '請輸入證書 ID。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_021', 'Certificate is not available.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_021', '证书不可用。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_CERT_021', '證書不可用。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_001', 'The HTH user profile or CloseID is not available.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_001', '找不到 HTH 用户资料或 CloseID。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_001', '找不到 HTH 用戶資料或 CloseID。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_002', 'Host to Host API Channel is not enabled for this company.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_002', '此公司尚未启用 Host to Host API Channel。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_002', '此公司尚未啟用 Host to Host API Channel。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_003', 'The related or associated company context is invalid.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_003', '关联公司上下文无效。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_003', '關聯公司上下文無效。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_004', 'Only Current and Savings or Time Deposit accounts are supported.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_004', '只支持活期及储蓄账户或定期存款账户。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_004', '只支援活期及儲蓄賬戶或定期存款賬戶。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_005', 'The account is not eligible for the selected company.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_005', '此账户不属于所选公司或不可维护。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_005', '此賬戶不屬於所選公司或不可維護。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_006', 'The API is inactive or is not enabled for the selected company.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_006', '此 API 已停用或所选公司尚未启用。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_006', '此 API 已停用或所選公司尚未啟用。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_007', 'This HTH user access was updated by another user. Refresh and try again.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_007', '此 HTH 用户权限已被其他用户更新，请刷新后重试。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_007', '此 HTH 用戶權限已被其他用戶更新，請重新整理後再試。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_008', 'A pending request already exists for this HTH user access.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_008', '此 HTH 用户权限已有待审批请求。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_008', '此 HTH 用戶權限已有待審批請求。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_009', 'Select at least one account and one API service.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_009', '请至少选择一个账户和一项 API 服务。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_009', '請至少選擇一個賬戶和一項 API 服務。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_010', 'This operation is not allowed in the current state.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_010', '当前状态不允许执行此操作。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_010', '目前狀態不允許執行此操作。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_011', 'The effective HTH user access data is inconsistent.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_011', 'HTH 用户权限数据不一致，请联系系统管理员。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_011', 'HTH 用戶權限資料不一致，請聯絡系統管理員。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_012', 'An account was closed or became inactive while the request was pending.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_012', '审批期间有账户已关闭或停用。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_UA_012', '審批期間有賬戶已關閉或停用。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_001', 'The HTH API Password feature is not enabled.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_001', 'HTH API Password 功能未启用。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_001', 'HTH API Password 功能未啟用。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_002', 'The HTH API Password Code is not available or its state does not allow this operation.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_002', 'HTH API Password Code 不可用或当前状态不允许此操作。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_002', 'HTH API Password Code 不可用或當前狀態不允許此操作。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_003', 'The HTH API Password Code has expired.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_003', 'HTH API Password Code 已过期。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_003', 'HTH API Password Code 已過期。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_004', 'Too many failed attempts. The HTH API Password Code has been invalidated.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_004', '失败次数超限，HTH API Password Code 已失效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_004', '失敗次數超限，HTH API Password Code 已失效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_005', 'The HTH API Password Code does not match.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_005', 'HTH API Password Code 不匹配。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_005', 'HTH API Password Code 不匹配。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_006', 'The HTH API Password Code has already been activated or a concurrent change was detected.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_006', 'HTH API Password Code 已被激活或检测到并发变更。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_006', 'HTH API Password Code 已被啟動或檢測到並發變更。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_007', 'The first-time API password setup has already been completed for this user.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_007', '该用户的首次 API 密码设置已完成。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_007', '該用戶的首次 API 密碼設置已完成。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_008', 'You are not allowed to view this HTH API Password Code.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_008', '您无权查看该 HTH API Password Code。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_008', '您無權查看該 HTH API Password Code。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_009', 'The HTH API Password generate request is invalid.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_009', 'HTH API Password 生成请求无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_PW_009', 'HTH API Password 生成請求無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_001', 'The request is invalid. Please enter all required information again.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_001', '请求无效，请重新输入所有必填资料。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_001', '請求無效，請重新輸入所有必填資料。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_002', 'The HTH API password code you entered is invalid, please enter it again',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_002', '您输入的 HTH API 密码代码无效，请重新输入。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_002', '您輸入的 HTH API 密碼代碼無效，請重新輸入。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_003', 'The HTH API Password Code has expired. Please contact your Authorized Person to generate a new code.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_003', 'HTH API 密码代码已过期，请联络获授权人士生成新代码。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_003', 'HTH API 密碼代碼已過期，請聯絡獲授權人士生成新代碼。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_004', 'The API Password does not meet the password requirements.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_004', 'API 密码不符合密码要求。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_004', 'API 密碼不符合密碼要求。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_005', 'An HTH API Password has already been set up. Please use Change HTH API Password.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_005', 'HTH API 密码已设置，请使用更改 HTH API 密码。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_005', 'HTH API 密碼已設定，請使用更改 HTH API 密碼。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_006', 'No active HTH API Password is available to reset.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_006', '没有可重设的有效 HTH API 密码。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_006', '沒有可重設的有效 HTH API 密碼。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_007', 'The previous request cannot yet be confirmed. Please do not submit it again and contact the bank.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_007', '暂时无法确认上次请求，请勿再次提交并联络本行。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_007', '暫時無法確認上次請求，請勿再次提交並聯絡本行。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_008', 'HTH API Password service is not available for this user or company.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_008', '此用户或公司不适用 HTH API 密码服务。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_008', '此用戶或公司不適用 HTH API 密碼服務。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_009', 'The HTH API Password service is temporarily unavailable. Please try again later.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_009', 'HTH API 密码服务暂时不可用，请稍后再试。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_009', 'HTH API 密碼服務暫時不可用，請稍後再試。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_010', 'Unable to securely process your input. Refresh the page and try again.',
           'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_010', '无法安全处理输入内容，请刷新页面后重试。',
           'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
      put_14_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_010', '無法安全處理輸入內容，請重新整理頁面後重試。',
           'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
    END;
    PROCEDURE previous_07 IS
    BEGIN
      put_15_ep_act_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HostToHostManagement.submit','HTH company submit notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
      put_16_pm_event_all_b('HTH_API_SERVICE_SUBMIT_SUCCESS','HTH company submit notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','HTH company submit notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','N',NULL,'0','N','1','HTH company submit notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_19_ep_msg_tmpl_b('HTH1288_ENABLE_EMAIL_en','EMAIL','HTH1288_ENABLE_EMAIL_en','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_ENABLE_SMS_en','SMS','HTH1288_ENABLE_SMS_en','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('Your company''s BEA H2H API service has been activated. Please complete the required setup and configuration in accordance with the Bank''s setup guidance. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_ENABLE_EMAIL_zh-hant','EMAIL','HTH1288_ENABLE_EMAIL_zh-hant','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_ENABLE_SMS_zh-hant','SMS','HTH1288_ENABLE_SMS_zh-hant','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務已啟用。請根據本行提供的設定指引完成所需設定及配置程序。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_ENABLE_EMAIL_zh-hans-cn','EMAIL','HTH1288_ENABLE_EMAIL_zh-hans-cn','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_ENABLE_SMS_zh-hans-cn','SMS','HTH1288_ENABLE_SMS_zh-hans-cn','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务已启用。请根据本行提供的设置指引完成所需设置及配置程序。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
      put_15_ep_act_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HostToHostManagement.disable','HTH company disable notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
      put_16_pm_event_all_b('HTH_API_SERVICE_DISABLE_SUCCESS','HTH company disable notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','HTH company disable notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','N',NULL,'0','N','1','HTH company disable notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_19_ep_msg_tmpl_b('HTH1288_DISABLE_EMAIL_en','EMAIL','HTH1288_DISABLE_EMAIL_en','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_DISABLE_SMS_en','SMS','HTH1288_DISABLE_SMS_en','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('Your company''s BEA H2H API service has been deactivated. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_DISABLE_EMAIL_zh-hant','EMAIL','HTH1288_DISABLE_EMAIL_zh-hant','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_DISABLE_SMS_zh-hant','SMS','HTH1288_DISABLE_SMS_zh-hant','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務已停用。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_DISABLE_EMAIL_zh-hans-cn','EMAIL','HTH1288_DISABLE_EMAIL_zh-hans-cn','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_DISABLE_SMS_zh-hans-cn','SMS','HTH1288_DISABLE_SMS_zh-hans-cn','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务已停用。详情请参阅电邮。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
      put_15_ep_act_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HostToHostManagement.edit','HTH company edit notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
      put_16_pm_event_all_b('HTH_API_SERVICE_EDIT_SUCCESS','HTH company edit notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','HTH company edit notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','N',NULL,'0','N','1','HTH company edit notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_19_ep_msg_tmpl_b('HTH1288_EDIT_EMAIL_en','EMAIL','HTH1288_EDIT_EMAIL_en','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_EDIT_SMS_en','SMS','HTH1288_EDIT_SMS_en','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('Your company''s BEA H2H API service configuration has been updated. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_EDIT_EMAIL_zh-hant','EMAIL','HTH1288_EDIT_EMAIL_zh-hant','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_EDIT_SMS_zh-hant','SMS','HTH1288_EDIT_SMS_zh-hant','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務設定已更新。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_EDIT_EMAIL_zh-hans-cn','EMAIL','HTH1288_EDIT_EMAIL_zh-hans-cn','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH1288_EDIT_SMS_zh-hans-cn','SMS','HTH1288_EDIT_SMS_zh-hans-cn','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务设置已更新。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');
      put_15_ep_act_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HostToHostApiPassword.setup','HTH API Password setup user notification','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
      put_16_pm_event_all_b('HTH_API_PASSWORD_SETUP_SUCCESS','HTH API Password setup user notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','HTH API Password setup user notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','N',NULL,'0','N','1','HTH API Password setup user notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_SETUP_USER_EMAIL_en','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_en','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_SETUP_USER_SMS_en','SMS','HTH_API_PWD_SETUP_USER_SMS_en','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('Your company has successfully set up a BEA H2H API password. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_SETUP_USER_SMS_zh-Hant','SMS','HTH_API_PWD_SETUP_USER_SMS_zh-Hant','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('貴公司已成功設定東亞銀行H2H API密碼。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_zh-Hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','SMS','HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('贵公司已成功设置东亚银行H2H API密码。如欲了解更多详情，请登陆你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
      put_15_ep_act_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HostToHostApiPassword.reset','HTH API Password reset user notification','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
      put_16_pm_event_all_b('HTH_API_PASSWORD_RESET_SUCCESS','HTH API Password reset user notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','HTH API Password reset user notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','N',NULL,'0','N','1','HTH API Password reset user notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_RESET_USER_EMAIL_en','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_en','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_RESET_USER_SMS_en','SMS','HTH_API_PWD_RESET_USER_SMS_en','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('Your company has successfully set up a BEA H2H API password. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_RESET_USER_SMS_zh-Hant','SMS','HTH_API_PWD_RESET_USER_SMS_zh-Hant','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('貴公司已成功設定東亞銀行H2H API密碼。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_zh-Hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','SMS','HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('贵公司已成功设置东亚银行H2H API密码。如欲了解更多详情，请登陆你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
      put_15_ep_act_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HostToHostApiPassword.activateOnUserApproval','HTH API Password Code approval USER email','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
      put_16_pm_event_all_b('HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','HTH API Password Code approval USER email',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','HTH API Password Code approval USER email','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','N',NULL,'0','N','1','HTH API Password Code approval USER email',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_CODE_USER_EMAIL_en','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_en','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p' ||
        '> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀' ||
        '行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網' ||
        '上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
      put_16_pm_event_all_b('HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','HTH API Password Code approval COMPANY email',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','HTH API Password Code approval COMPANY email','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','N',NULL,'0','N','1','HTH API Password Code approval COMPANY email',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_CODE_COMPANY_EMAIL_en','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_en','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行' ||
        '。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業' ||
        '網上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');
      put_19_ep_msg_tmpl_b('HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞' ||
        '企業網上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');
      put_20_ep_evt_rec_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');
      put_15_ep_act_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HostToHostUserAccess.submit','HTH user accounts and service access notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
      put_16_pm_event_all_b('HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_16_pm_event_all_b('HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      FOR src IN (WITH candidates (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE) AS (
          SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
           R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
           FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='EMAIL'
        ) SELECT * FROM candidates) LOOP
        put_20_ep_evt_rec_b(src.COD_ACT_ID,src.COD_EVENT_ID,src.COD_ACTION_ID,src.COD_MSG_TMPL_ID,src.TXT_DEST_TYP,src.COD_DEC_ID,src.FLG_CONDITIONAL,src.SUBSCRIBER_TYPE,src.RECIPIENT_TYPE,src.ALERTTYPE,src.DOMAIN_OBJECT_EXTN,src.LOCALE,src.GROUPE_NAME,src.BANKER_TYPE,src.AMOUNT,src.UNSECURE_MSG_TMPL_ID,src.SUBSCRIBER_VALUE);
      END LOOP;
      FOR src IN (WITH candidates (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE) AS (
          SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
           R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
           FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='SMS'
        ) SELECT * FROM candidates) LOOP
        put_20_ep_evt_rec_b(src.COD_ACT_ID,src.COD_EVENT_ID,src.COD_ACTION_ID,src.COD_MSG_TMPL_ID,src.TXT_DEST_TYP,src.COD_DEC_ID,src.FLG_CONDITIONAL,src.SUBSCRIBER_TYPE,src.RECIPIENT_TYPE,src.ALERTTYPE,src.DOMAIN_OBJECT_EXTN,src.LOCALE,src.GROUPE_NAME,src.BANKER_TYPE,src.AMOUNT,src.UNSECURE_MSG_TMPL_ID,src.SUBSCRIBER_VALUE);
      END LOOP;
      FOR src IN (WITH candidates (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE) AS (
          SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
           R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
           FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL'
        ) SELECT * FROM candidates) LOOP
        put_20_ep_evt_rec_b(src.COD_ACT_ID,src.COD_EVENT_ID,src.COD_ACTION_ID,src.COD_MSG_TMPL_ID,src.TXT_DEST_TYP,src.COD_DEC_ID,src.FLG_CONDITIONAL,src.SUBSCRIBER_TYPE,src.RECIPIENT_TYPE,src.ALERTTYPE,src.DOMAIN_OBJECT_EXTN,src.LOCALE,src.GROUPE_NAME,src.BANKER_TYPE,src.AMOUNT,src.UNSECURE_MSG_TMPL_ID,src.SUBSCRIBER_VALUE);
      END LOOP;
      FOR src IN (WITH candidates (COD_SERVICE_ATTR_ID,TYP_DATA_AVAIL,TYP_DATA_SRC,COD_ATTR_ID,COD_SERVICE_ID,PARAMETER_NAME,REF_ENT_DEFN_ID,KEY_SERVICE_ATTR_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,REF_FIELD_DEFN_ID) AS (
          SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,M.TYP_DATA_AVAIL,M.TYP_DATA_SRC,M.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
           M.PARAMETER_NAME,M.REF_ENT_DEFN_ID,M.KEY_SERVICE_ATTR_ID,USER,SYSDATE,USER,SYSDATE,1,M.OBJECT_STATUS,M.REF_FIELD_DEFN_ID
           FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
           JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
           JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID
        ) SELECT * FROM candidates) LOOP
        put_21_md_service_attr(src.COD_SERVICE_ATTR_ID,src.TYP_DATA_AVAIL,src.TYP_DATA_SRC,src.COD_ATTR_ID,src.COD_SERVICE_ID,src.PARAMETER_NAME,src.REF_ENT_DEFN_ID,src.KEY_SERVICE_ATTR_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_VERSION_NUMBER,src.OBJECT_STATUS,src.REF_FIELD_DEFN_ID);
      END LOOP;
      FOR src IN (WITH candidates (COD_MESS_TMPL_ID,COD_ATTR_ID,COD_ACT_ID,COD_SERVICE_ATTR_ID,DETERMINANT_VALUE) AS (
          SELECT DISTINCT R.TEMPLATE_ID,S.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,'OBDX_BU'
           FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
           JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
           JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID
        ) SELECT * FROM candidates) LOOP
        put_22_ep_msg_src_b(src.COD_MESS_TMPL_ID,src.COD_ATTR_ID,src.COD_ACT_ID,src.COD_SERVICE_ATTR_ID,src.DETERMINANT_VALUE);
      END LOOP;
      put_15_ep_act_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HostToHostUserAccess.edit','HTH user accounts and service access notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      put_17_ep_act_evt_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification','OTHER','ONLINE','CZ');
      put_18_ep_act_evt_acn_b('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');
      FOR src IN (WITH candidates (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE) AS (
          SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
           R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
           FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='EMAIL'
        ) SELECT * FROM candidates) LOOP
        put_20_ep_evt_rec_b(src.COD_ACT_ID,src.COD_EVENT_ID,src.COD_ACTION_ID,src.COD_MSG_TMPL_ID,src.TXT_DEST_TYP,src.COD_DEC_ID,src.FLG_CONDITIONAL,src.SUBSCRIBER_TYPE,src.RECIPIENT_TYPE,src.ALERTTYPE,src.DOMAIN_OBJECT_EXTN,src.LOCALE,src.GROUPE_NAME,src.BANKER_TYPE,src.AMOUNT,src.UNSECURE_MSG_TMPL_ID,src.SUBSCRIBER_VALUE);
      END LOOP;
      FOR src IN (WITH candidates (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE) AS (
          SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
           R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
           FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='SMS'
        ) SELECT * FROM candidates) LOOP
        put_20_ep_evt_rec_b(src.COD_ACT_ID,src.COD_EVENT_ID,src.COD_ACTION_ID,src.COD_MSG_TMPL_ID,src.TXT_DEST_TYP,src.COD_DEC_ID,src.FLG_CONDITIONAL,src.SUBSCRIBER_TYPE,src.RECIPIENT_TYPE,src.ALERTTYPE,src.DOMAIN_OBJECT_EXTN,src.LOCALE,src.GROUPE_NAME,src.BANKER_TYPE,src.AMOUNT,src.UNSECURE_MSG_TMPL_ID,src.SUBSCRIBER_VALUE);
      END LOOP;
      FOR src IN (WITH candidates (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE) AS (
          SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
           R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
           FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL'
        ) SELECT * FROM candidates) LOOP
        put_20_ep_evt_rec_b(src.COD_ACT_ID,src.COD_EVENT_ID,src.COD_ACTION_ID,src.COD_MSG_TMPL_ID,src.TXT_DEST_TYP,src.COD_DEC_ID,src.FLG_CONDITIONAL,src.SUBSCRIBER_TYPE,src.RECIPIENT_TYPE,src.ALERTTYPE,src.DOMAIN_OBJECT_EXTN,src.LOCALE,src.GROUPE_NAME,src.BANKER_TYPE,src.AMOUNT,src.UNSECURE_MSG_TMPL_ID,src.SUBSCRIBER_VALUE);
      END LOOP;
      FOR src IN (WITH candidates (COD_SERVICE_ATTR_ID,TYP_DATA_AVAIL,TYP_DATA_SRC,COD_ATTR_ID,COD_SERVICE_ID,PARAMETER_NAME,REF_ENT_DEFN_ID,KEY_SERVICE_ATTR_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,REF_FIELD_DEFN_ID) AS (
          SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,M.TYP_DATA_AVAIL,M.TYP_DATA_SRC,M.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
           M.PARAMETER_NAME,M.REF_ENT_DEFN_ID,M.KEY_SERVICE_ATTR_ID,USER,SYSDATE,USER,SYSDATE,1,M.OBJECT_STATUS,M.REF_FIELD_DEFN_ID
           FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
           JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
           JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID
        ) SELECT * FROM candidates) LOOP
        put_21_md_service_attr(src.COD_SERVICE_ATTR_ID,src.TYP_DATA_AVAIL,src.TYP_DATA_SRC,src.COD_ATTR_ID,src.COD_SERVICE_ID,src.PARAMETER_NAME,src.REF_ENT_DEFN_ID,src.KEY_SERVICE_ATTR_ID,src.CREATED_BY,src.CREATION_DATE,src.LAST_UPDATED_BY,src.LAST_UPDATED_DATE,src.OBJECT_VERSION_NUMBER,src.OBJECT_STATUS,src.REF_FIELD_DEFN_ID);
      END LOOP;
      FOR src IN (WITH candidates (COD_MESS_TMPL_ID,COD_ATTR_ID,COD_ACT_ID,COD_SERVICE_ATTR_ID,DETERMINANT_VALUE) AS (
          SELECT DISTINCT R.TEMPLATE_ID,S.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,'OBDX_BU'
           FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
           JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
           JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID
        ) SELECT * FROM candidates) LOOP
        put_22_ep_msg_src_b(src.COD_MESS_TMPL_ID,src.COD_ATTR_ID,src.COD_ACT_ID,src.COD_SERVICE_ATTR_ID,src.DETERMINANT_VALUE);
      END LOOP;
    END;
  BEGIN
    inspect_journal(TRUE,TRUE);
    v_stage:='verify earlier BCO contents';
    FOR i IN 1..v_tables.COUNT LOOP
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
        WHERE REC_TYPE='SHARED' AND ITEM=:t!' INTO n USING v_tables(i);
      IF n=1 THEN
        EXECUTE IMMEDIATE 'LOCK TABLE '||v_tables(i)||' IN EXCLUSIVE MODE NOWAIT';
        tables_used(v_tables(i)):=TRUE;
      END IF;
    END LOOP;
    OPEN tracked FOR q'!SELECT ITEM,RID FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED'!';
    LOOP
      FETCH tracked INTO t,rid;
      EXIT WHEN tracked%NOTFOUND;
      pending(t||'/'||rid):=FALSE;
    END LOOP;
    CLOSE tracked;
    adapter('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','ENABLED','true');
    adapter('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','CODE_CIPHER_KEY',NULL);
    adapter('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_MIN_LENGTH','8');
    adapter('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_MAX_LENGTH','16');
    adapter('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_NUMERIC_REQUIRED','2');
    adapter('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_ALPHABET_REQUIRED','1');
    adapter('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_SPECIAL_ALLOWED','false');
    adapter('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_SPACES_ALLOWED','false');
    adapter('DSPApi','DSP','APIC_CLIENT_ID',NULL);
    adapter('DSPApi','DSP','APIC_CLIENT_SECRET',NULL);
    adapter('DSPApi','DSP','SERVICE_URL',NULL);
    adapter('DSPApi','DSP','CHANNEL','BCO');
    IF v_carry=1 OR v_last>=3 THEN
      previous_03;
      previous_bm;
      task_settings;
    END IF;
    IF v_carry=1 OR v_last>=4 THEN previous_04; END IF;
    IF v_carry=1 OR v_last>=5 THEN
      previous_05;
      previous_settings;
    END IF;
    IF v_carry=1 OR v_last>=6 THEN previous_06; END IF;
    IF v_carry=1 OR v_last>=7 THEN previous_07; END IF;
    idx:=pending.FIRST;
    WHILE idx IS NOT NULL LOOP
      require_ok(pending(idx),'Missing or modified release row in '||SUBSTR(idx,1,INSTR(idx,'/')-1));
      idx:=pending.NEXT(idx);
    END LOOP;
    FOR i IN 1..v_tables.COUNT LOOP
      IF tables_used.EXISTS(v_tables(i)) THEN table_content(v_tables(i),TRUE); END IF;
    END LOOP;
    EXECUTE IMMEDIATE q'!UPDATE HTH261221_FB_LOG SET OBJ_ID=1,DATA_ID=:pending
      WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3' AND OBJ_ID IS NULL!' USING needs_inputs;
    require_ok(SQL%ROWCOUNT=1,'Unable to record verified BCO content');
    inspect_journal(TRUE);
  END;

  -- Split BCO releases before numbered V3 steps have one shared snapshot and no INSTALLER.
  PROCEDURE resume_previous(p_install BOOLEAN) IS
    phase VARCHAR2(30);
    n NUMBER;
    PROCEDURE check_snapshot(t VARCHAR2, b VARCHAR2, condition_sql VARCHAR2) IS
    BEGIN
      -- A mutable key must be either an addition or an original row with a saved value.
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM '||t||' r WHERE ('||condition_sql||') AND '
        ||'((SELECT COUNT(*) FROM '||b||' x WHERE x.RID=ROWIDTOCHAR(r.ROWID)) + '
        ||'(SELECT COUNT(*) FROM HTH261221_FB_LOG j WHERE j.REC_TYPE=''ADDED'' AND j.ITEM=:t '
        ||'AND j.RID=ROWIDTOCHAR(r.ROWID)))<>1' INTO n USING t;
      require_ok(n=0,'Missing or ambiguous original snapshot for '||t);
    END;
    PROCEDURE identify IS
    BEGIN
      EXECUTE IMMEDIATE 'LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT';
      require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SCOPE' AND ITEM='BCO'!')=1
        AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SCOPE'!')=1
        AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='OWN_AUX'!')=4
        AND scalar_count(q'!SELECT COUNT(DISTINCT j.ITEM) FROM HTH261221_FB_LOG j JOIN USER_OBJECTS o
          ON j.OBJ_ID=o.OBJECT_ID AND j.ITEM=o.OBJECT_NAME AND o.OBJECT_TYPE='TABLE'
          WHERE j.REC_TYPE='OWN_AUX' AND j.ITEM IN ('HTH261221_FB_LOG','HTH261221_FB_CFG',
            'HTH261221_FB_CZCFG','HTH261221_FB_TASK')!')=4,
        'Unrecognized or replaced BCO recovery tables');
      EXECUTE IMMEDIATE q'!SELECT ITEM FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE'!' INTO phase;
      require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
        WHERE REC_TYPE IS NULL OR REC_TYPE NOT IN ('SCOPE','RELEASE','OWN_AUX','SHARED','ADDED','UI_FLAGS')!')=0,
        'Incomplete snapshot or unsupported release. Keep the original recovery records');
      IF phase='HTH261221:DDL' THEN
        require_ok(scalar_count('SELECT COUNT(*) FROM HTH261221_FB_LOG')=6
          AND scalar_count('SELECT COUNT(*) FROM HTH261221_FB_CFG')=0
          AND scalar_count('SELECT COUNT(*) FROM HTH261221_FB_CZCFG')=0
          AND scalar_count('SELECT COUNT(*) FROM HTH261221_FB_TASK')=0,'Unfinished snapshot');
      ELSE
        require_ok(phase='HTH261221:APPLIED'
          AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED'!')=v_tables.COUNT
          AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='UI_FLAGS'!')<=1
          AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='UI_FLAGS'
             AND ITEM<>'DIGX_CZ_FW_CONFIG_ALL_O'!')=0,'Unsupported release or missing inventory');
        check_snapshot('DIGX_CM_TASK','HTH261221_FB_TASK',q'!r.ID IN ('CM_N_HAP_SETUP','CM_N_HAP_RESET')!');
        check_snapshot('DIGX_FW_CONFIG_ALL_O','HTH261221_FB_CFG',q'!
          (r.PROP_ID='TAB_CHANGE_TASK_CODES' AND r.PREFERENCE_NAME='DayOneConfig' AND r.DETERMINANT_VALUE='OBDX_BU')
          OR (r.PROP_ID='CRM_ALLOWED_TASK_CODES' AND r.PREFERENCE_NAME='CRMConfiguration' AND r.DETERMINANT_VALUE='N')!');
        check_snapshot('DIGX_CZ_FW_CONFIG_ALL_O','HTH261221_FB_CZCFG',q'!
          r.PROP_ID='SMS_DISPATCHER_SKIP_COUNTRY_CODE_EVENTID_LIST'
          AND r.PREFERENCE_NAME='DayOneConfig' AND r.DETERMINANT_VALUE='OBDX_BU'!');
      END IF;
    END;
    PROCEDURE carry_forward IS
    BEGIN
      identify;
      IF phase='HTH261221:APPLIED' THEN
        -- Keep all earlier additions and before-images. No step is declared complete here.
        EXECUTE IMMEDIATE q'!INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,OBJ_ID,DATA_ID)
          SELECT 'CARRY','BCO',(SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED'),
            (SELECT COUNT(*) FROM HTH261221_FB_CFG)+(SELECT COUNT(*) FROM HTH261221_FB_CZCFG)
            +(SELECT COUNT(*) FROM HTH261221_FB_TASK) FROM DUAL!';
        EXECUTE IMMEDIATE q'!UPDATE HTH261221_FB_LOG SET ITEM='HTH261221:DDL' WHERE REC_TYPE='RELEASE'!';
      END IF;
      EXECUTE IMMEDIATE q'!INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM) VALUES('INSTALLER','261221-V3')!';
      upgrade_content;
    END;
  BEGIN
    v_stage := 'verify previous split BCO release';
    carry_forward;
    IF p_install THEN
      SELECT COUNT(*) INTO n FROM USER_TAB_COLUMNS WHERE TABLE_NAME='HTH261221_FB_CZCFG'
        AND COLUMN_NAME IN ('INSTALLED_VALUE','INSTALLED_BY','INSTALLED_DATE');
      IF n=0 THEN
        -- Do not let Oracle DDL commit the conversion. Revalidate after adding nullable metadata.
        ROLLBACK;
        EXECUTE IMMEDIATE 'ALTER TABLE HTH261221_FB_CZCFG ADD '
          ||'(INSTALLED_VALUE VARCHAR2(4000), INSTALLED_BY VARCHAR2(4000), INSTALLED_DATE TIMESTAMP(9))';
        carry_forward;
      ELSE
        require_ok(n=3,'Incomplete settings backup definition');
      END IF;
    END IF;
  END;

  PROCEDURE verify_progress IS
    PROCEDURE check_object(p_step NUMBER, p_kind VARCHAR2, p_name VARCHAR2) IS
      n NUMBER;
      object_kind VARCHAR2(5) := CASE WHEN p_kind='DDL_INDEX' THEN 'INDEX' ELSE 'TABLE' END;
    BEGIN
      SELECT COUNT(*) INTO n FROM USER_OBJECTS WHERE OBJECT_NAME=p_name;
      IF p_step>v_done THEN
        require_ok(n=0,'Unrecorded object '||p_name);
        RETURN;
      END IF;
      require_ok(n=1,'Missing or ambiguous object '||p_name);
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG j JOIN USER_OBJECTS o
        ON o.OBJECT_NAME=j.ITEM AND o.OBJECT_ID=j.OBJ_ID
        WHERE j.REC_TYPE=:kind AND j.ITEM=:name AND o.OBJECT_TYPE=:typ AND o.STATUS='VALID'!'
        INTO n USING p_kind,p_name,object_kind;
      require_ok(n=1,'Unverified object '||p_name);
      IF object_kind='TABLE' AND p_step>1 THEN
        require_ok(scalar_count('SELECT COUNT(*) FROM '||p_name||' WHERE ROWNUM=1')=0,
          'Unexpected data in '||p_name);
      END IF;
    END;
  BEGIN
    v_stage := '01 verify recorded DDL';
    EXECUTE IMMEDIATE 'LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT';
    EXECUTE IMMEDIATE q'!SELECT COUNT(*),MAX(OBJ_ID) FROM HTH261221_FB_LOG
      WHERE REC_TYPE='DDL_BUILD' AND ITEM=:stamp!' INTO v_count,v_done USING c_build;
    require_ok(v_count=1 AND v_done BETWEEN 1 AND 4 AND v_done=TRUNC(v_done),
      'Missing or incompatible DDL checkpoint. Preserve the journal and use the same package');
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG!')=v_done+3
      AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
        WHERE REC_TYPE='RELEASE' AND ITEM='HTH261221:DDL'!')=1
      AND scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
        WHERE REC_TYPE='SCOPE' AND ITEM='BCO'!')=1,
      'Unexpected DDL journal contents');
    check_object(1,'OWN_AUX','HTH261221_FB_LOG');
    check_object(2,'OWN_AUX','HTH261221_FB_CFG');
    check_object(3,'OWN_AUX','HTH261221_FB_CZCFG');
    check_object(4,'OWN_AUX','HTH261221_FB_TASK');
  END;
  PROCEDURE restore_rows(target VARCHAR2, backup VARCHAR2, cols VARCHAR2) IS
    changed VARCHAR2(4000);
    col VARCHAR2(30);
  BEGIN
    -- Keep unchanged baseline rows out of UPDATE, including pre-existing password tasks.
    FOR i IN 1..REGEXP_COUNT(cols,',')+1 LOOP
      col:=TRIM(REGEXP_SUBSTR(cols,'[^,]+',1,i));
      IF i>1 THEN changed:=changed||' OR '; END IF;
      changed:=changed||'DECODE(t.'||col||',b.'||col||',0,1)=1';
    END LOOP;
    EXECUTE IMMEDIATE 'UPDATE '||target||' t SET ('||cols||')=(SELECT '||cols||' FROM '
      ||backup||' b WHERE b.RID=ROWIDTOCHAR(t.ROWID)) WHERE EXISTS (SELECT 1 FROM '
      ||backup||' b WHERE b.RID=ROWIDTOCHAR(t.ROWID) AND ('||changed||'))';
  END;
  PROCEDURE check_object(name_in VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM USER_OBJECTS o
      WHERE o.OBJECT_NAME=:n AND (o.OBJECT_TYPE<>'TABLE' OR NOT EXISTS
        (SELECT 1 FROM HTH261221_FB_LOG j WHERE j.REC_TYPE='OWN_AUX' AND j.ITEM=o.OBJECT_NAME
           AND j.OBJ_ID=o.OBJECT_ID))!' INTO v_count USING name_in;
    require_ok(v_count=0,'Unrecorded or replaced recovery object '||name_in);
  END;
BEGIN
  SELECT CASE WHEN USER=SYS_CONTEXT('USERENV','CURRENT_SCHEMA')
               AND COUNT(*)=23 THEN 1 ELSE 0 END INTO v_ok
  FROM USER_TABLES
  WHERE TABLE_NAME IN (
        'DIGX_EP_EVT_REC_B', 'DIGX_EP_MSG_SRC_B', 'DIGX_EP_ACT_EVT_ACN_B',
        'DIGX_EP_MSG_TMPL_B', 'DIGX_EP_ACT_EVT_B', 'DIGX_PM_EVENT_ALL_B',
        'DIGX_EP_ACT_B', 'DIGX_AU_MAPPING_PARAM', 'DIGX_AU_MAPPING',
        'DIGX_AZ_POLICY_ENT_MAP', 'DIGX_AZ_ENTGROUP_ENT_MAPPING', 'DIGX_AZ_RESOURCE_ACTION',
        'DIGX_CM_RESOURCE_TASK_REL', 'DIGX_CM_TASK_ASPECTS', 'DIGX_MD_SERVICE_ATTR',
        'DIGX_AZ_ENTITLEMENT', 'DIGX_AZ_RESOURCE', 'DIGX_CM_TASK',
        'DIGX_FW_ERROR_MESSAGES', 'DIGX_FW_CONFIG_ADAPTER_PROP_B', 'DIGX_CZ_FW_CONFIG_ALL_O',
        'DIGX_FW_CONFIG_ALL_O', 'DIGX_FW_CONFIG_ALL_B');
  require_ok(v_ok=1, 'Wrong BCO login or shared tables');
  SELECT COUNT(*) INTO v_objects FROM USER_OBJECTS WHERE OBJECT_NAME IN (
    'HTH261221_FB_LOG','HTH261221_FB_CFG','HTH261221_FB_CZCFG','HTH261221_FB_TASK');
  IF v_objects=0 THEN
    DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_FALLBACK|ALREADY_CLEAN');
    RETURN;
  END IF;
  SELECT COUNT(*) INTO v_count FROM USER_TABLES WHERE TABLE_NAME='HTH261221_FB_LOG';
  require_ok(v_count=1,'Missing local recovery journal');
  EXECUTE IMMEDIATE 'LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT';
  require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
      WHERE REC_TYPE IN ('SYN_PLAN','SYN_WAIT','SYN_NEW','SYN_KEEP','SYN_UNDO')!')=0,
    'Run BCO/synonyms/fallback/01_restore_private_synonyms.sql before BCO recovery');
  IF scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='INSTALLER'!')=0 THEN
    IF scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='DDL_BUILD'!')>0 THEN
      -- Only empty recovery tables can exist at this checkpoint. No business DML has run.
      verify_progress;
      EXECUTE IMMEDIATE q'!UPDATE HTH261221_FB_LOG SET ITEM='HTH261221:RESTORED' WHERE REC_TYPE='RELEASE'!';
      EXECUTE IMMEDIATE q'!UPDATE HTH261221_FB_LOG SET REC_TYPE='INSTALLER',ITEM='261221-V3',OBJ_ID=NULL
        WHERE REC_TYPE='DDL_BUILD'!';
      COMMIT;
    ELSE
      resume_previous(FALSE);
    END IF;
  END IF;
  require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
    WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3'!')=1,'Use the recovery plan for the original installation');
  FOR i IN 1..aux.COUNT LOOP check_object(aux(i)); END LOOP;
  EXECUTE IMMEDIATE q'!SELECT ITEM FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE'!' INTO v_phase;
  IF v_phase<>'HTH261221:RESTORED' OR v_phase IS NULL THEN
    -- The earlier split installer recorded all shared tables at once.
    FOR i IN 1..children_first.COUNT LOOP
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED' AND ITEM=:t!'
        INTO v_count USING children_first(i);
      IF v_count=1 THEN
        EXECUTE IMMEDIATE 'LOCK TABLE '||children_first(i)||' IN EXCLUSIVE MODE NOWAIT';
      END IF;
    END LOOP;
    IF scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
      WHERE REC_TYPE='INSTALLER' AND OBJ_ID IS NULL!')=1 THEN upgrade_content; END IF;
    inspect_journal(TRUE);
    require_ok(v_pending=0,'Run BCO 01 and 02 to verify earlier adapter settings before recovery');
    FOR i IN 1..children_first.COUNT LOOP
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED' AND ITEM=:t!'
        INTO v_count USING children_first(i);
      IF v_count>0 THEN
        EXECUTE IMMEDIATE 'DELETE FROM '||children_first(i)||' WHERE ROWID IN (SELECT CHARTOROWID(RID) '
          ||'FROM HTH261221_FB_LOG WHERE REC_TYPE=''ADDED'' AND ITEM=:t)' USING children_first(i);
        require_ok(SQL%ROWCOUNT=v_count,'Recovery row count differs for '||children_first(i));
      END IF;
    END LOOP;
    IF v_last>=5 OR v_carry=1 THEN
      restore_rows('DIGX_FW_CONFIG_ALL_O','HTH261221_FB_CFG','PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE');
      restore_rows('DIGX_CZ_FW_CONFIG_ALL_O','HTH261221_FB_CZCFG','PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE');
    END IF;
    IF v_last>=3 OR v_carry=1 THEN
      restore_rows('DIGX_CM_TASK','HTH261221_FB_TASK',
        'NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, OBJECT_STATUS, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_VERSION_NUMBER');
    END IF;
    EXECUTE IMMEDIATE q'!UPDATE HTH261221_FB_LOG SET ITEM='HTH261221:RESTORED' WHERE REC_TYPE='RELEASE'!';
    require_ok(SQL%ROWCOUNT=1,'Missing release marker');
    COMMIT;
  END IF;

  -- Drop the journal last so a failed cleanup can be resumed.
  FOR i IN 1..aux.COUNT LOOP
    check_object(aux(i));
    SELECT COUNT(*) INTO v_count FROM USER_TABLES WHERE TABLE_NAME=aux(i);
    IF v_count=1 THEN EXECUTE IMMEDIATE 'DROP TABLE '||aux(i); END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_FALLBACK|RESTORED');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
