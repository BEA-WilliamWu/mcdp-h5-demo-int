-- 261221 | BCO | connect as the BCO owner | optional approved BM policies only. Changes apply to all policy members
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
  -- Release preparation only. Fill each empty q'[]' below before distribution.
  -- Insert the exact approved text between [ and ]. Use another delimiter if it contains ]'.
  c_BM_MAKER_POLICY          CONSTANT VARCHAR2(4000) := q'[]';
  c_BM_APPROVER_POLICY       CONSTANT VARCHAR2(4000) := q'[]';
  -- End of release values. No operator input.
  v_inserted NUMBER := 0;
  v_applied NUMBER;
  v_rid ROWID;
  v_pair VARCHAR2(18);
  v_saved_pair VARCHAR2(18);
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

  PROCEDURE grant_missing(p_entitlement VARCHAR2, p_policy VARCHAR2) IS
  BEGIN
    SELECT COUNT(*) INTO v_count FROM DIGX_AZ_POLICY_ENT_MAP
     WHERE ENTITLEMENT_ID=p_entitlement AND POLICY_ID=p_policy;
    require_ok(v_count<=1,'Duplicate BM mapping');
    IF v_count=0 THEN
      require_ok(v_applied=0 OR v_saved_pair=v_pair,'Previous BM assignment differs. Review before changing it');
      INSERT INTO DIGX_AZ_POLICY_ENT_MAP(ENTITLEMENT_ID,POLICY_ID)
        VALUES(p_entitlement,p_policy) RETURNING ROWID INTO v_rid;
      INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID)
        VALUES('ADDED','DIGX_AZ_POLICY_ENT_MAP',ROWIDTOCHAR(v_rid));
      v_inserted := v_inserted+1;
    END IF;
  END;
BEGIN
  require_ok(USER=SYS_CONTEXT('USERENV','CURRENT_SCHEMA'),'Use the original BCO owner');
  require_ok(TRIM(c_BM_MAKER_POLICY) IS NOT NULL AND TRIM(c_BM_APPROVER_POLICY) IS NOT NULL
    AND TRIM(c_BM_MAKER_POLICY)<>TRIM(c_BM_APPROVER_POLICY),'Two distinct approved BM policies required');
  LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT;
  LOCK TABLE DIGX_AZ_POLICY_ENT_MAP IN EXCLUSIVE MODE NOWAIT;
  inspect_journal(TRUE);
  require_ok(v_pending=0,'Run BCO 02 to verify earlier adapter settings');
  require_ok(v_phase='HTH261221:APPLIED' AND v_version=1,'Run the BCO release first');

  v_stage := 'optional BM policy assignment';
  SELECT COUNT(DISTINCT POLICY_ID) INTO v_count FROM DIGX_AZ_POLICY_APP_MAP
   WHERE POLICY_ID IN (c_BM_MAKER_POLICY,c_BM_APPROVER_POLICY);
  require_ok(v_count=2,'Missing approved BM policy');
  -- Bind retries to the approved pair. Earlier releases did not save the pair.
  SELECT SUBSTR(RAWTOHEX(STANDARD_HASH(LENGTH(c_BM_MAKER_POLICY)||':'||c_BM_MAKER_POLICY||
    c_BM_APPROVER_POLICY,'SHA256')),1,18) INTO v_pair FROM DUAL;
  SELECT COUNT(*),MAX(RID) INTO v_applied,v_saved_pair FROM HTH261221_FB_LOG WHERE REC_TYPE='BM_ACCESS';
  require_ok(v_applied<=1 AND (v_saved_pair IS NULL OR v_saved_pair=v_pair),'Different or duplicate BM operation');
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View', c_BM_MAKER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.validateUamClientId_View', c_BM_MAKER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform', c_BM_MAKER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform', c_BM_MAKER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform', c_BM_MAKER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.search_View', c_BM_APPROVER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Perform', c_BM_APPROVER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit_Approve', c_BM_APPROVER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Perform', c_BM_APPROVER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit_Approve', c_BM_APPROVER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Perform', c_BM_APPROVER_POLICY);
  grant_missing('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable_Approve', c_BM_APPROVER_POLICY);
  IF v_inserted=0 THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('HTH261221|BM_ACCESS|ALREADY_APPLIED');
    RETURN;
  END IF;
  IF v_applied=0 THEN
    INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,OBJ_ID,RID)
      VALUES('BM_ACCESS','DIGX_AZ_POLICY_ENT_MAP',v_inserted,v_pair);
  ELSE
    UPDATE HTH261221_FB_LOG SET OBJ_ID=OBJ_ID+v_inserted
     WHERE REC_TYPE='BM_ACCESS' AND ITEM='DIGX_AZ_POLICY_ENT_MAP' AND RID=v_pair;
    require_ok(SQL%ROWCOUNT=1,'BM recovery record missing');
  END IF;
  table_content('DIGX_AZ_POLICY_ENT_MAP',TRUE);
  inspect_journal(FALSE);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('HTH261221|BM_ACCESS|APPLIED');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
