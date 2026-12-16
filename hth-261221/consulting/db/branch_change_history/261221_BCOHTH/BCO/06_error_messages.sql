-- 261221 | BCO | connect as the BCO owner | 06 error messages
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

  PROCEDURE verify_step IS
    v_total NUMBER;
    v_matched NUMBER;
  BEGIN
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
  PROCEDURE put_1_fw_error_messages(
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
    r DIGX_FW_ERROR_MESSAGES%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM DIGX_FW_ERROR_MESSAGES t
       WHERE (t.ERROR_CODE=p_ERROR_CODE OR (t.ERROR_CODE IS NULL AND p_ERROR_CODE IS NULL))
        AND (t.USER_LOCALE=p_USER_LOCALE OR (t.USER_LOCALE IS NULL AND p_USER_LOCALE IS NULL));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO DIGX_FW_ERROR_MESSAGES (ERROR_CODE,ERROR_MESSAGE,USER_LOCALE,FACTORY_SHIPPED_FLAG,SUMMARY_TEXT,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS_FLAG,OBJECT_VERSION_NUMBER)
          VALUES (p_ERROR_CODE,p_ERROR_MESSAGE,p_USER_LOCALE,p_FACTORY_SHIPPED_FLAG,p_SUMMARY_TEXT,p_CREATED_BY,p_CREATION_DATE,p_LAST_UPDATED_BY,p_LAST_UPDATED_DATE,p_OBJECT_STATUS_FLAG,p_OBJECT_VERSION_NUMBER);
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20621,'Duplicate DIGX_FW_ERROR_MESSAGES business key');
    END;
    require_ok(((r.ERROR_MESSAGE=p_ERROR_MESSAGE) OR (r.ERROR_MESSAGE IS NULL AND p_ERROR_MESSAGE IS NULL))
      AND ((r.FACTORY_SHIPPED_FLAG=p_FACTORY_SHIPPED_FLAG) OR (r.FACTORY_SHIPPED_FLAG IS NULL AND p_FACTORY_SHIPPED_FLAG IS NULL))
      AND ((r.SUMMARY_TEXT=p_SUMMARY_TEXT) OR (r.SUMMARY_TEXT IS NULL AND p_SUMMARY_TEXT IS NULL))
      AND ((r.OBJECT_STATUS_FLAG=p_OBJECT_STATUS_FLAG) OR (r.OBJECT_STATUS_FLAG IS NULL AND p_OBJECT_STATUS_FLAG IS NULL)),
      'Conflicting existing DIGX_FW_ERROR_MESSAGES row');
  END;
BEGIN
  LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT;
  IF scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='CARRY'!')>0 THEN
    LOCK TABLE DIGX_FW_ERROR_MESSAGES IN EXCLUSIVE MODE NOWAIT;
  END IF;
  inspect_journal(TRUE);
  require_ok(v_pending=0 OR 6=2,'Run BCO 02 to verify earlier adapter settings');
  require_ok(v_last>=5,'Run BCO files in numerical order from 01');

  IF v_last>=6 THEN
  verify_step;
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_06|ALREADY_APPLIED');
    RETURN;
  END IF;

  -- Record only this file's changes, in the same transaction as its completion marker.
  v_stage := '06_error_messages snapshot';
  IF v_carry=0 THEN
    LOCK TABLE DIGX_FW_ERROR_MESSAGES IN EXCLUSIVE MODE NOWAIT;
  END IF;
  FOR i IN 15..15 LOOP
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID) '
      ||'SELECT ''BEFORE'', :t, ROWIDTOCHAR(ROWID) FROM '||v_tables(i) USING v_tables(i);
  END LOOP;


  -- Begin business SQL
  v_stage := '06 statement 1';
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_001', 'Host to Host Certificate request is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_001', '需要提交 Host to Host 证书请求。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_001', '需要提交 Host to Host 證書請求。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_002', 'Host to Host API Channel is not enabled for this corporate customer.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_002', '此公司客户尚未启用 Host to Host API Channel。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_002', '此公司客戶尚未啟用 Host to Host API Channel。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_003', 'At least one PEM public key is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_003', '请至少上传一个 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_003', '請至少上載一個 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_004', 'A maximum of two PEM public keys can be uploaded.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_004', '最多只能上传两个 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_004', '最多只能上載兩個 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_005', 'Public key file name is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_005', '请输入公钥文件名。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_005', '請輸入公鑰文件名。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_006', 'Invalid public key file name.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_006', '公钥文件名无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_006', '公鑰文件名無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_007', 'Only PEM format certificate files are allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_007', '只允许上传 PEM 格式的证书文件。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_007', '只允許上載 PEM 格式的證書文件。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_008', 'Duplicate PEM file names are not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_008', '不允许上传重复的 PEM 文件名。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_008', '不允許上載重複的 PEM 文件名。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_009', 'Public key content is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_009', '请输入公钥内容。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_009', '請輸入公鑰內容。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_010', 'PEM content exceeds the allowed size.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_010', 'PEM 内容超过允许大小。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_010', 'PEM 內容超過允許大小。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_011', 'Private key content is not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_011', '不允许上传私钥内容。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_011', '不允許上載私鑰內容。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_012', 'Only one PEM public key or certificate is allowed per file.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_012', '每个文件只允许包含一个 PEM 公钥或证书。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_012', '每個文件只允許包含一個 PEM 公鑰或證書。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_013', 'Only RSA public key PEM files are supported.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_013', '只支持 RSA 公钥 PEM 文件。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_013', '只支援 RSA 公鑰 PEM 文件。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_014', 'Invalid PEM content.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_014', 'PEM 内容无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_014', 'PEM 內容無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_015', 'Invalid RSA public key PEM content.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_015', 'RSA 公钥 PEM 内容无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_015', 'RSA 公鑰 PEM 內容無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_016', 'RSA public key size must be at least 2048 bits.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_016', 'RSA 公钥长度必须至少为 2048 位。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_016', 'RSA 公鑰長度必須至少為 2048 位。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_017', 'Duplicate PEM public keys are not allowed.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_017', '不允许上传重复的 PEM 公钥。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_017', '不允許上載重複的 PEM 公鑰。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_018', 'The PEM public key has already been registered.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_018', '该 PEM 公钥已注册。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_018', '該 PEM 公鑰已註冊。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_019', 'Party ID is not available from session context.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_019', '无法从登录上下文取得 Party ID。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_019', '無法從登入上下文取得 Party ID。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_020', 'Certificate ID is required.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_020', '请输入证书 ID。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_020', '請輸入證書 ID。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_021', 'Certificate is not available.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_021', '证书不可用。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_CERT_021', '證書不可用。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  v_stage := '06 statement 2';
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_001', 'The HTH user profile or CloseID is not available.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_001', '找不到 HTH 用户资料或 CloseID。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_001', '找不到 HTH 用戶資料或 CloseID。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_002', 'Host to Host API Channel is not enabled for this company.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_002', '此公司尚未启用 Host to Host API Channel。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_002', '此公司尚未啟用 Host to Host API Channel。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_003', 'The related or associated company context is invalid.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_003', '关联公司上下文无效。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_003', '關聯公司上下文無效。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_004', 'Only Current and Savings or Time Deposit accounts are supported.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_004', '只支持活期及储蓄账户或定期存款账户。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_004', '只支援活期及儲蓄賬戶或定期存款賬戶。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_005', 'The account is not eligible for the selected company.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_005', '此账户不属于所选公司或不可维护。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_005', '此賬戶不屬於所選公司或不可維護。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_006', 'The API is inactive or is not enabled for the selected company.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_006', '此 API 已停用或所选公司尚未启用。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_006', '此 API 已停用或所選公司尚未啟用。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_007', 'This HTH user access was updated by another user. Refresh and try again.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_007', '此 HTH 用户权限已被其他用户更新，请刷新后重试。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_007', '此 HTH 用戶權限已被其他用戶更新，請重新整理後再試。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_008', 'A pending request already exists for this HTH user access.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_008', '此 HTH 用户权限已有待审批请求。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_008', '此 HTH 用戶權限已有待審批請求。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_009', 'Select at least one account and one API service.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_009', '请至少选择一个账户和一项 API 服务。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_009', '請至少選擇一個賬戶和一項 API 服務。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_010', 'This operation is not allowed in the current state.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_010', '当前状态不允许执行此操作。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_010', '目前狀態不允許執行此操作。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_011', 'The effective HTH user access data is inconsistent.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_011', 'HTH 用户权限数据不一致，请联系系统管理员。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_011', 'HTH 用戶權限資料不一致，請聯絡系統管理員。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_012', 'An account was closed or became inactive while the request was pending.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_012', '审批期间有账户已关闭或停用。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_UA_012', '審批期間有賬戶已關閉或停用。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  v_stage := '06 statement 3';
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_001', 'The HTH API Password feature is not enabled.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_001', 'HTH API Password 功能未启用。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_001', 'HTH API Password 功能未啟用。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_002', 'The HTH API Password Code is not available or its state does not allow this operation.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_002', 'HTH API Password Code 不可用或当前状态不允许此操作。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_002', 'HTH API Password Code 不可用或當前狀態不允許此操作。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_003', 'The HTH API Password Code has expired.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_003', 'HTH API Password Code 已过期。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_003', 'HTH API Password Code 已過期。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_004', 'Too many failed attempts. The HTH API Password Code has been invalidated.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_004', '失败次数超限，HTH API Password Code 已失效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_004', '失敗次數超限，HTH API Password Code 已失效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_005', 'The HTH API Password Code does not match.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_005', 'HTH API Password Code 不匹配。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_005', 'HTH API Password Code 不匹配。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_006', 'The HTH API Password Code has already been activated or a concurrent change was detected.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_006', 'HTH API Password Code 已被激活或检测到并发变更。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_006', 'HTH API Password Code 已被啟動或檢測到並發變更。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_007', 'The first-time API password setup has already been completed for this user.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_007', '该用户的首次 API 密码设置已完成。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_007', '該用戶的首次 API 密碼設置已完成。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_008', 'You are not allowed to view this HTH API Password Code.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_008', '您无权查看该 HTH API Password Code。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_008', '您無權查看該 HTH API Password Code。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_009', 'The HTH API Password generate request is invalid.', 'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_009', 'HTH API Password 生成请求无效。', 'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_PW_009', 'HTH API Password 生成請求無效。', 'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  v_stage := '06 statement 4';
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_001', 'The request is invalid. Please enter all required information again.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_001', '请求无效，请重新输入所有必填资料。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_001', '請求無效，請重新輸入所有必填資料。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_002', 'The HTH API password code you entered is invalid, please enter it again',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_002', '您输入的 HTH API 密码代码无效，请重新输入。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_002', '您輸入的 HTH API 密碼代碼無效，請重新輸入。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_003', 'The HTH API Password Code has expired. Please contact your Authorized Person to generate a new code.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_003', 'HTH API 密码代码已过期，请联络获授权人士生成新代码。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_003', 'HTH API 密碼代碼已過期，請聯絡獲授權人士生成新代碼。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_004', 'The API Password does not meet the password requirements.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_004', 'API 密码不符合密码要求。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_004', 'API 密碼不符合密碼要求。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_005', 'An HTH API Password has already been set up. Please use Change HTH API Password.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_005', 'HTH API 密码已设置，请使用更改 HTH API 密码。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_005', 'HTH API 密碼已設定，請使用更改 HTH API 密碼。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_006', 'No active HTH API Password is available to reset.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_006', '没有可重设的有效 HTH API 密码。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_006', '沒有可重設的有效 HTH API 密碼。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_007', 'The previous request cannot yet be confirmed. Please do not submit it again and contact the bank.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_007', '暂时无法确认上次请求，请勿再次提交并联络本行。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_007', '暫時無法確認上次請求，請勿再次提交並聯絡本行。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_008', 'HTH API Password service is not available for this user or company.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_008', '此用户或公司不适用 HTH API 密码服务。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_008', '此用戶或公司不適用 HTH API 密碼服務。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_009', 'The HTH API Password service is temporarily unavailable. Please try again later.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_009', 'HTH API 密码服务暂时不可用，请稍后再试。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_009', 'HTH API 密碼服務暫時不可用，請稍後再試。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_010', 'Unable to securely process your input. Refresh the page and try again.',
       'en', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_010', '无法安全处理输入内容，请刷新页面后重试。',
       'zh-hans-cn', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  put_1_fw_error_messages('DIGX_CZ_HTH_API_PASSWORD_010', '無法安全處理輸入內容，請重新整理頁面後重試。',
       'zh-hant', 'N', 'Error Message', 'ofssuser', SYSDATE, 'ofssuser', SYSDATE, 'A', 1);
  -- End business SQL

  v_stage := '06_error_messages verification';

  verify_step;
  FOR i IN 15..15 LOOP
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
    SELECT 'STEP','06_error_messages',
      (SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED')-v_added,
      (SELECT COUNT(*) FROM HTH261221_FB_CFG)+(SELECT COUNT(*) FROM HTH261221_FB_CZCFG)
        +(SELECT COUNT(*) FROM HTH261221_FB_TASK)-v_backups FROM DUAL;
  UPDATE HTH261221_FB_LOG SET ITEM='HTH261221:PARTIAL' WHERE REC_TYPE='RELEASE';
  require_ok(SQL%ROWCOUNT=1,'Missing BCO release marker');
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_06|APPLIED');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20622,'HTH 261221 BCO stopped at '||v_stage||'. See original error.',TRUE);
END;
/
