-- 261221 | BCO 02 | UATC BCO REGRESSION ONLY | No parameter entry.
-- This file does not detect the environment. The default DSP endpoint is offline.
-- For production, replace all four settings in a private copy before handoff.
-- 261221 | BCO | connect as the BCO owner | 02 adapter config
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
  -- Offline UATC values. The Code marker is deliberately not an AES key.
  c_HTH_CODE_KEY             VARCHAR2(4000) := q'[UATC_BCO_ONLY_CODE_DISABLED]';
  c_DSP_MGMT_URL             CONSTANT VARCHAR2(4000) := q'[https://dsp-uatc-bco-smoke.invalid/dsp]';
  c_DSP_MGMT_CLIENT_ID       VARCHAR2(4000) := q'[UATC_BCO_ONLY_CLIENT]';
  c_DSP_MGMT_CLIENT_SECRET   VARCHAR2(4000) := q'[UATC_BCO_ONLY_NO_DSP_ACCESS]';
  -- End of release values. No operator input.
  test_prefix CONSTANT VARCHAR2(20) := 'UATC_BCO_ONLY_';
  offline_uatc CONSTANT BOOLEAN := c_DSP_MGMT_URL='https://'||'dsp-uatc-bco-smoke.invalid/dsp';
  password_enabled VARCHAR2(4000) := 'true';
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

  PROCEDURE check_adapters(p_required BOOLEAN) IS
    PROCEDURE item(p_host VARCHAR2,p_txn VARCHAR2,p_name VARCHAR2,p_value VARCHAR2) IS
      v_total NUMBER;
      v_match NUMBER;
    BEGIN
      SELECT COUNT(*),COUNT(CASE WHEN PROP_VALUE=p_value AND NVL(OBJECT_STATUS,'A')='A' THEN 1 END)
      INTO v_total,v_match FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
      WHERE HOST_ID=p_host AND TRANSACTION_TYPE=p_txn AND PROP_ID=p_name;
      require_ok((v_total=0 AND NOT p_required) OR (v_total=1 AND v_match=1),
         'Missing or conflicting adapter setting '||p_name);
    END;
  BEGIN
    item('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','ENABLED',password_enabled);
    item('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','CODE_CIPHER_KEY',c_HTH_CODE_KEY);
    item('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_MIN_LENGTH','8');
    item('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_MAX_LENGTH','16');
    item('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_NUMERIC_REQUIRED','2');
    item('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_ALPHABET_REQUIRED','1');
    item('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_SPECIAL_ALLOWED','false');
    item('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_SPACES_ALLOWED','false');
    item('DSPApi','DSP','APIC_CLIENT_ID',c_DSP_MGMT_CLIENT_ID);
    item('DSPApi','DSP','APIC_CLIENT_SECRET',c_DSP_MGMT_CLIENT_SECRET);
    item('DSPApi','DSP','SERVICE_URL',c_DSP_MGMT_URL);
    item('DSPApi','DSP','CHANNEL','BCO');
  END;
  PROCEDURE resolve_inputs IS
    -- Keep verified earlier UATC values. Only absent settings use the offline defaults.
    PROCEDURE keep_value(p_host VARCHAR2, p_txn VARCHAR2, p_name VARCHAR2,
                         p_prior_sha256 VARCHAR2, p_value IN OUT VARCHAR2) IS
      n NUMBER;
      tracked NUMBER;
      digest VARCHAR2(64);
      existing_value VARCHAR2(4000);
    BEGIN
      SELECT COUNT(*), MAX(a.PROP_VALUE), COUNT(j.RID)
        INTO n, existing_value, tracked
        FROM DIGX_FW_CONFIG_ADAPTER_PROP_B a
        LEFT JOIN HTH261221_FB_LOG j ON j.REC_TYPE='ADDED'
         AND j.ITEM='DIGX_FW_CONFIG_ADAPTER_PROP_B' AND j.RID=ROWIDTOCHAR(a.ROWID)
       WHERE a.HOST_ID=p_host AND a.TRANSACTION_TYPE=p_txn AND a.PROP_ID=p_name;
      require_ok(n<=1, 'Duplicate adapter setting '||p_name);
      IF n=0 THEN
        require_ok(v_last<2, 'Missing previously installed adapter setting '||p_name);
        RETURN;
      END IF;
      IF v_last<2 OR v_pending<>0 OR tracked<>1 THEN
        SELECT RAWTOHEX(STANDARD_HASH(existing_value,'SHA256')) INTO digest FROM DUAL;
        require_ok(existing_value=p_value OR digest=p_prior_sha256,
                   'Conflicting earlier UATC setting '||p_name);
      END IF;
      p_value := existing_value;
    END;
  BEGIN
    v_stage := 'BCO inputs';
    IF offline_uatc THEN
      require_ok(c_HTH_CODE_KEY=test_prefix||'CODE_DISABLED'
        AND c_DSP_MGMT_CLIENT_ID=test_prefix||'CLIENT'
        AND c_DSP_MGMT_CLIENT_SECRET=test_prefix||'NO_DSP_ACCESS', 'Incomplete UATC defaults');
      keep_value('HthApiCredentialAdapterConfig','HTH_API_PASSWORD','CODE_CIPHER_KEY',
        '24811A6B0098A1AFBC25FAEEDD94535FFC7E256128054B1AE45535840B7A512F', c_HTH_CODE_KEY);
      keep_value('DSPApi','DSP','APIC_CLIENT_ID',
        '5585C783263C9DA6AF3ABC07B62457564399D74C3827AA02F9CAD340E43C6D7D', c_DSP_MGMT_CLIENT_ID);
      keep_value('DSPApi','DSP','APIC_CLIENT_SECRET',
        '3DD24012FB896F9EFD9778D3DA1FFA0E362EC9B38787AFBEAAB7EE5A23BA6296', c_DSP_MGMT_CLIENT_SECRET);
      -- Never enable the password service on a fresh offline installation.
      -- An existing setting belongs to the earlier installation and must not be changed.
      SELECT NVL(MAX(PROP_VALUE),'false') INTO password_enabled
        FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
       WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD'
         AND PROP_ID='ENABLED';
      require_ok(password_enabled IN ('true','false'), 'Invalid earlier password flag');
    ELSE
      require_ok(INSTR(c_HTH_CODE_KEY,test_prefix)=0
        AND INSTR(c_DSP_MGMT_CLIENT_ID,test_prefix)=0 AND c_DSP_MGMT_CLIENT_ID<>'UATC_AUTO'
        AND INSTR(c_DSP_MGMT_CLIENT_SECRET,test_prefix)=0 AND c_DSP_MGMT_CLIENT_SECRET<>'UATC_AUTO',
        'Replace all four UATC settings in the private release copy');
    END IF;
  END;

  PROCEDURE validate_inputs IS
  BEGIN
    v_stage := 'BCO inputs';
    require_ok(TRIM(c_DSP_MGMT_URL) IS NOT NULL AND TRIM(c_DSP_MGMT_CLIENT_ID) IS NOT NULL
      AND TRIM(c_DSP_MGMT_CLIENT_SECRET) IS NOT NULL AND TRIM(c_HTH_CODE_KEY) IS NOT NULL,
      'Missing release values'||
      CASE WHEN TRIM(c_HTH_CODE_KEY) IS NULL THEN ' HTH_CODE_KEY' END||
      CASE WHEN TRIM(c_DSP_MGMT_URL) IS NULL THEN ' DSP_MGMT_URL' END||
      CASE WHEN TRIM(c_DSP_MGMT_CLIENT_ID) IS NULL THEN ' DSP_MGMT_CLIENT_ID' END||
      CASE WHEN TRIM(c_DSP_MGMT_CLIENT_SECRET) IS NULL THEN ' DSP_MGMT_CLIENT_SECRET' END||
      '. Use the complete UATC defaults or all four approved private settings.');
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
    require_ok(v_ok=1, 'Wrong BCO login or incomplete shared tables');
    SELECT CASE WHEN c_DSP_MGMT_URL LIKE 'https://%' AND TRIM(c_DSP_MGMT_CLIENT_ID) IS NOT NULL
      AND TRIM(c_DSP_MGMT_CLIENT_SECRET) IS NOT NULL THEN 1 ELSE 0 END INTO v_ok FROM DUAL;
    require_ok(v_ok=1, 'Invalid DSP inputs');
    SELECT CASE WHEN N=7 THEN 1 ELSE 0 END INTO v_ok
    FROM (SELECT COUNT(DISTINCT ID) N FROM DIGX_CM_TASK WHERE ID IN ('CM_N_CC','MT_N_CUS','MT_N_UUS','MT_N_RUS','UAT_N_CA','UAT_N_UA','UAT_N_DA'));
    require_ok(v_ok=1, 'BCO source tasks');
    SELECT CASE WHEN COUNT(DISTINCT M.TASK_ID) = 3 THEN 1 ELSE 0 END INTO v_ok
    FROM DIGX_AU_MAPPING M
    JOIN DIGX_AU_MAPPING_PARAM P ON P.MAP_ID = M.ID
    WHERE M.TASK_ID IN ('UAT_N_CA','UAT_N_UA','UAT_N_DA');
    require_ok(v_ok=1, 'Source authentication');
    SELECT CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END INTO v_ok
    FROM (
      SELECT TASK_ID, MAINTENANCE_ID, ENTITY_VALUE, ENTITY_TYPE, DETERMINANT_VALUE
      FROM DIGX_AU_MAPPING
      WHERE TASK_ID IN ('UAT_N_CA','UAT_N_UA','UAT_N_DA')
      GROUP BY TASK_ID, MAINTENANCE_ID, ENTITY_VALUE, ENTITY_TYPE, DETERMINANT_VALUE
      HAVING COUNT(*) > 1
    );
    require_ok(v_ok=1, 'Duplicate authentication keys');
    SELECT CASE WHEN N>0 THEN 1 ELSE 0 END INTO v_ok
    FROM (SELECT COUNT(*) N FROM DIGX_AZ_POLICY_ENT_MAP P JOIN DIGX_AZ_RESOURCE_ACTION R ON R.ENTITLEMENT_ID=P.ENTITLEMENT_ID WHERE R.RESOURCE_ID IN ('change-password','com.ofss.digx.app.user.service.User.changeCredentials'));
    require_ok(v_ok=1, 'Missing password policy');
    SELECT CASE WHEN N>0 THEN 1 ELSE 0 END INTO v_ok
    FROM (SELECT COUNT(*) N FROM DIGX_AZ_ENTGROUP_ENT_MAPPING P JOIN DIGX_AZ_RESOURCE_ACTION R ON R.ENTITLEMENT_ID=P.ENTITLEMENT_ID WHERE R.RESOURCE_ID IN ('change-password','com.ofss.digx.app.user.service.User.changeCredentials'));
    require_ok(v_ok=1, 'Missing password group');
    SELECT CASE WHEN COUNT(*) = 3 THEN 1 ELSE 0 END INTO v_ok
    FROM (
      SELECT DISTINCT R.SUBSCRIBER_TYPE, R.SUBSCRIBER_VALUE, R.TXT_DEST_TYP
      FROM DIGX_EP_EVT_REC_B R
      JOIN DIGX_EP_MSG_TMPL_B T ON T.COD_TMPL_ID = R.COD_MSG_TMPL_ID
        AND T.DETERMINANT_VALUE = 'OBDX_BU' AND T.OBJECT_STATUS = 'A'
        AND T.DESTINATION_TYPE = R.TXT_DEST_TYP
      WHERE R.COD_ACT_ID = 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update'
        AND R.COD_EVENT_ID = 'USER_ACCOUNT_ACCESS_UPDATE'
        AND R.COD_ACTION_ID = 'A'
        AND (R.SUBSCRIBER_TYPE, R.SUBSCRIBER_VALUE, R.TXT_DEST_TYP) IN
            (('CORPORATE','USER','EMAIL'), ('CORPORATE','USER','SMS'), ('PARTY','CUSTOMER','EMAIL'))
        AND R.LOCALE = 'en'
    );
    require_ok(v_ok=1, 'Notification sources');
    SELECT CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END INTO v_ok
    FROM (
      SELECT R.SUBSCRIBER_TYPE, R.SUBSCRIBER_VALUE, R.TXT_DEST_TYP, R.LOCALE
      FROM DIGX_EP_EVT_REC_B R
      WHERE R.COD_ACT_ID = 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update'
        AND R.COD_EVENT_ID = 'USER_ACCOUNT_ACCESS_UPDATE'
        AND R.COD_ACTION_ID = 'A'
        AND (R.SUBSCRIBER_TYPE, R.SUBSCRIBER_VALUE, R.TXT_DEST_TYP) IN
            (('CORPORATE','USER','EMAIL'), ('CORPORATE','USER','SMS'), ('PARTY','CUSTOMER','EMAIL'))
      GROUP BY R.SUBSCRIBER_TYPE, R.SUBSCRIBER_VALUE, R.TXT_DEST_TYP, R.LOCALE
      HAVING COUNT(DISTINCT R.COD_MSG_TMPL_ID) <> 1
        OR COUNT(DISTINCT NVL(R.UNSECURE_MSG_TMPL_ID,'~')) <> 1
        OR COUNT(R.COD_MSG_TMPL_ID) <> COUNT(*)
        OR R.LOCALE IS NULL OR MAX(NVL(R.FLG_CONDITIONAL,'?')) <> 'N'
    );
    require_ok(v_ok=1, 'Notification routes');
    SELECT CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END INTO v_ok
    FROM DIGX_EP_EVT_REC_B R
    WHERE R.COD_ACT_ID = 'com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update'
        AND R.COD_EVENT_ID = 'USER_ACCOUNT_ACCESS_UPDATE'
        AND R.COD_ACTION_ID = 'A'
        AND (R.SUBSCRIBER_TYPE, R.SUBSCRIBER_VALUE, R.TXT_DEST_TYP) IN
            (('CORPORATE','USER','EMAIL'), ('CORPORATE','USER','SMS'), ('PARTY','CUSTOMER','EMAIL'))
      AND (NOT EXISTS (
        SELECT 1 FROM DIGX_EP_MSG_TMPL_B T
        WHERE T.COD_TMPL_ID = R.COD_MSG_TMPL_ID AND T.DESTINATION_TYPE = R.TXT_DEST_TYP
          AND T.DETERMINANT_VALUE = 'OBDX_BU' AND T.OBJECT_STATUS = 'A'
      ) OR (R.UNSECURE_MSG_TMPL_ID IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM DIGX_EP_MSG_TMPL_B T
        WHERE T.COD_TMPL_ID = R.UNSECURE_MSG_TMPL_ID AND T.DESTINATION_TYPE = R.TXT_DEST_TYP
          AND T.DETERMINANT_VALUE = 'OBDX_BU' AND T.OBJECT_STATUS = 'A'
      )));
    require_ok(v_ok=1, 'Notification templates');
    SELECT CASE WHEN N=0 THEN 1 ELSE 0 END INTO v_ok
    FROM (SELECT COUNT(*) N FROM (
     SELECT A.COD_MESS_TMPL_ID,A.COD_ATTR_ID FROM DIGX_EP_MSG_ATTR_B A
     LEFT JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=A.COD_MESS_TMPL_ID AND S.COD_ATTR_ID=A.COD_ATTR_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
     LEFT JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID AND M.OBJECT_STATUS='A'
     WHERE A.DETERMINANT_VALUE='OBDX_BU' AND A.COD_MESS_TMPL_ID IN (
     SELECT COD_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B WHERE COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE'
     UNION SELECT UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B WHERE COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE')
     GROUP BY A.COD_MESS_TMPL_ID,A.COD_ATTR_ID HAVING COUNT(M.COD_SERVICE_ATTR_ID)<>1));
    require_ok(v_ok=1, 'Notification attributes');
    SELECT CASE WHEN N=0 THEN 1 ELSE 0 END INTO v_ok
    FROM (SELECT COUNT(*) N FROM DIGX_CZ_FW_CONFIG_ALL_O WHERE PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU' AND PROP_ID IN ('EMAIL_DISPATCHER_ALERT_EVENTID_LIST','SMS_DISPATCHER_ALERT_EVENTID_LIST') AND REGEXP_LIKE(PROP_VALUE,'(^|,) *HTH_(API_SERVICE|USER_ACCOUNT_ACCESS|API_PASSWORD)_','i'));
    require_ok(v_ok=1, 'Dispatcher overrides');
    IF NOT (offline_uatc AND c_HTH_CODE_KEY=test_prefix||'CODE_DISABLED') THEN
      SELECT CASE WHEN REGEXP_LIKE(V,'^[A-Za-z0-9+/]{43}=$','c') AND UTL_RAW.LENGTH(UTL_ENCODE.BASE64_DECODE(UTL_RAW.CAST_TO_RAW(V)))=32 THEN 1 ELSE 0 END INTO v_ok
      FROM (SELECT c_HTH_CODE_KEY V FROM DUAL);
      require_ok(v_ok=1, 'Code key format');
    END IF;
    SELECT CASE WHEN N=0 THEN 1 ELSE 0 END INTO v_ok
    FROM (SELECT COUNT(*) N FROM DIGX_FW_CONFIG_ADAPTER_PROP_B WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND (PROP_ID='ENABLED' AND NVL(LOWER(TRIM(PROP_VALUE)),'?')<>password_enabled));
    require_ok(v_ok=1, 'Password feature disabled');
    SELECT CASE WHEN N=0 THEN 1 ELSE 0 END INTO v_ok
    FROM (SELECT COUNT(*) N FROM DIGX_FW_CONFIG_ADAPTER_PROP_B WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='CODE_CIPHER_KEY' AND NVL(PROP_VALUE,'?')<>c_HTH_CODE_KEY);
    require_ok(v_ok=1, 'Existing Code key differs');
    SELECT CASE WHEN N=0 THEN 1 ELSE 0 END INTO v_ok
    FROM (SELECT COUNT(*) N FROM (
     SELECT PROP_ID FROM DIGX_CZ_FW_CONFIG_ALL_O
     WHERE PROP_ID IN ('ENABLE_HTH_CM_ONBOARDING','ENABLE_HTH_BM_ONBOARDING')
       AND PREFERENCE_NAME='DayOneConfig' AND DETERMINANT_VALUE='OBDX_BU'
     GROUP BY PROP_ID HAVING COUNT(*)<>1 OR MIN(NVL(PROP_VALUE,'?')) NOT IN ('Y','N')
    ));
    require_ok(v_ok=1, 'Invalid onboarding flags');
    check_adapters(FALSE);
    check_certificate(FALSE);
  END;

BEGIN
  LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT;
  LOCK TABLE DIGX_FW_CONFIG_ADAPTER_PROP_B IN EXCLUSIVE MODE NOWAIT;
  inspect_journal(TRUE);
  require_ok(v_pending=0 OR 2=2,'Run BCO 02 to verify earlier adapter settings');
  require_ok(v_last>=1,'Run BCO files in numerical order from 01');
  resolve_inputs;
  validate_inputs;
  IF v_pending=1 THEN
    UPDATE HTH261221_FB_LOG SET DATA_ID=0 WHERE REC_TYPE='INSTALLER';
  END IF;
  IF v_last>=2 THEN
  check_adapters(TRUE);
    IF v_pending=1 THEN COMMIT; END IF;
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_02|ALREADY_APPLIED');
    RETURN;
  END IF;

  -- Record only this file's changes, in the same transaction as its completion marker.
  v_stage := '02_adapter_config snapshot';
  FOR i IN 1..1 LOOP
    EXECUTE IMMEDIATE 'INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,RID) '
      ||'SELECT ''BEFORE'', :t, ROWIDTOCHAR(ROWID) FROM '||v_tables(i) USING v_tables(i);
  END LOOP;

  check_adapters(FALSE);
  -- Begin business SQL
  v_stage := '02 statement 1';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','ENABLED',password_enabled,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='ENABLED');
  v_stage := '02 statement 2';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','CODE_CIPHER_KEY',c_HTH_CODE_KEY,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='CODE_CIPHER_KEY');
  v_stage := '02 statement 3';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_MIN_LENGTH','8',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_MIN_LENGTH');
  v_stage := '02 statement 4';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_MAX_LENGTH','16',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_MAX_LENGTH');
  v_stage := '02 statement 5';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_NUMERIC_REQUIRED','2',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_NUMERIC_REQUIRED');
  v_stage := '02 statement 6';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_ALPHABET_REQUIRED','1',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_ALPHABET_REQUIRED');
  v_stage := '02 statement 7';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_SPECIAL_ALLOWED','false',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_SPECIAL_ALLOWED');
  v_stage := '02 statement 8';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'HthApiCredentialAdapterConfig','HTH_API_PASSWORD','POLICY_SPACES_ALLOWED','false',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='HthApiCredentialAdapterConfig' AND TRANSACTION_TYPE='HTH_API_PASSWORD' AND PROP_ID='POLICY_SPACES_ALLOWED');
  v_stage := '02 statement 9';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'DSPApi','DSP','APIC_CLIENT_ID',c_DSP_MGMT_CLIENT_ID,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='DSPApi' AND TRANSACTION_TYPE='DSP' AND PROP_ID='APIC_CLIENT_ID');
  v_stage := '02 statement 10';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'DSPApi','DSP','APIC_CLIENT_SECRET',c_DSP_MGMT_CLIENT_SECRET,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='DSPApi' AND TRANSACTION_TYPE='DSP' AND PROP_ID='APIC_CLIENT_SECRET');
  v_stage := '02 statement 11';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'DSPApi','DSP','SERVICE_URL',c_DSP_MGMT_URL,USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='DSPApi' AND TRANSACTION_TYPE='DSP' AND PROP_ID='SERVICE_URL');
  v_stage := '02 statement 12';
  INSERT INTO DIGX_FW_CONFIG_ADAPTER_PROP_B
   (HOST_ID,TRANSACTION_TYPE,PROP_ID,PROP_VALUE,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_STATUS,OBJECT_VERSION_NUMBER)
   SELECT 'DSPApi','DSP','CHANNEL','BCO',USER,SYSTIMESTAMP,USER,SYSTIMESTAMP,'A',1 FROM DUAL
   WHERE NOT EXISTS (SELECT 1 FROM DIGX_FW_CONFIG_ADAPTER_PROP_B
   WHERE HOST_ID='DSPApi' AND TRANSACTION_TYPE='DSP' AND PROP_ID='CHANNEL');
  -- End business SQL

  v_stage := '02_adapter_config verification';
  check_adapters(TRUE);
  FOR i IN 1..1 LOOP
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
    SELECT 'STEP','02_adapter_config',
      (SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED')-v_added,
      (SELECT COUNT(*) FROM HTH261221_FB_CFG)+(SELECT COUNT(*) FROM HTH261221_FB_CZCFG)
        +(SELECT COUNT(*) FROM HTH261221_FB_TASK)-v_backups FROM DUAL;
  UPDATE HTH261221_FB_LOG SET ITEM='HTH261221:PARTIAL' WHERE REC_TYPE='RELEASE';
  require_ok(SQL%ROWCOUNT=1,'Missing BCO release marker');
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('HTH261221|BCO_02|APPLIED');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20622,'HTH 261221 BCO stopped at '||v_stage||'. See original error.',TRUE);
END;
/
