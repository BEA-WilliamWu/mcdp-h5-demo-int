-- 261221 | HTH owner | Approved full recovery only | Remove HTH tables after the DBA has withdrawn external access and synonyms
-- Stop on the first failure. Keep application and batch writes suspended.
SET ECHO OFF
SET VERIFY OFF
SET DEFINE OFF
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
DECLARE
  action_name CONSTANT VARCHAR2(7) := 'CLEANUP';
  names SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'HTH_API_PASSWORD_CODE', 'HTH_USER_ACCESS_ACCOUNT_API', 'HTH_USER_ACCESS_ACCOUNT',
    'HTH_USER_PROFILE', 'HTH_CERTIFICATE_REQUEST', 'HTH_CERTIFICATE',
    'HTH_MANAGEMENT_REQUEST_API', 'HTH_MANAGEMENT_REQUEST', 'HTH_MANAGEMENT_API',
    'HTH_UAM_CLIENT_REGISTRY', 'HTH_MANAGEMENT', 'HTH_API_URI',
    'HTH_API_MASTER');
  v_ready NUMBER;
  v_preserve NUMBER := 0;
  v_complete BOOLEAN;
  v_ok NUMBER;
  v_stage VARCHAR2(140) := 'prerequisites';
  v_count NUMBER;
  v_phase VARCHAR2(30);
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

  -- Verify the catalogue against the same definitions used for inserts.
  -- SEED identifies owned rows. BASE_SEED identifies rows present without an ownership record.
  -- Check each table independently so an interrupted cleanup needs only remaining tables.
  PROCEDURE check_seed_content(t VARCHAR2) IS
    expected NUMBER;
    matched NUMBER;
    predicate VARCHAR2(4000);
  BEGIN
    IF t='HTH_API_MASTER' THEN predicate:=q'!OBJECT_STATUS='A' AND (
    (ID='HTH_API_ACCOUNT_ACTIVITY' AND API_CODE='ACCOUNT_ACTIVITY' AND API_NAME='Account Activity / Trans. Inquiry' AND DISPLAY_ORDER=10) OR
    (ID='HTH_API_BALANCE_INQUIRY' AND API_CODE='BALANCE_INQUIRY' AND API_NAME='Account available Balance / Net Balance Inquiry' AND DISPLAY_ORDER=20) OR
    (ID='HTH_API_DOWNLOAD_REPORT' AND API_CODE='DOWNLOAD_REPORT' AND API_NAME='Download Report' AND DISPLAY_ORDER=30) OR
    (ID='HTH_API_LOCAL_PAYMENT' AND API_CODE='LOCAL_PAYMENT_INQUIRY' AND API_NAME='Local Payment Inquiry' AND DISPLAY_ORDER=40) OR
    (ID='HTH_API_EXCHANGE_RATE' AND API_CODE='EXCHANGE_RATE_INQUIRY' AND API_NAME='Exchange rate Inquiry' AND DISPLAY_ORDER=50) OR
    (ID='HTH_API_FX_TRANSACTION' AND API_CODE='FX_TRANSACTION_INQUIRY' AND API_NAME='FX Transaction Inquiry' AND DISPLAY_ORDER=60) OR
    (ID='HTH_API_AUDIT_LOG' AND API_CODE='AUDIT_LOG' AND API_NAME='Audit Log' AND DISPLAY_ORDER=70))!';
    ELSIF t='HTH_API_URI' THEN predicate:=q'!OBJECT_STATUS='A' AND (
    (ID='55859ADBAD27D284E063525E810AEE6D' AND API_MASTER_ID='HTH_API_BALANCE_INQUIRY' AND API_URI='account/v1/balances/generic-enquiry' AND DISPLAY_ORDER=1) OR
    (ID='551F01330C9C0FEFE063525E810AD119' AND API_MASTER_ID='HTH_API_BALANCE_INQUIRY' AND API_URI='account/v1/balances/enquiry' AND DISPLAY_ORDER=1) OR
    (ID='551F01330C9D0FEFE063525E810AD119' AND API_MASTER_ID='HTH_API_AUDIT_LOG' AND API_URI='auditLog/v1/logs' AND DISPLAY_ORDER=1) OR
    (ID='551F01330C9E0FEFE063525E810AD119' AND API_MASTER_ID='HTH_API_EXCHANGE_RATE' AND API_URI='fx/v1/getFxRate' AND DISPLAY_ORDER=1))!';
    ELSE RAISE_APPLICATION_ERROR(-20621,'Unknown catalogue table');
    END IF;
    EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG
      WHERE REC_TYPE='SEED' AND ITEM=:name!' INTO expected USING t;
    -- Older journals have no recorded creation time. New ones also pin the exact second.
    EXECUTE IMMEDIATE 'SELECT COUNT(DISTINCT j.RID) FROM HTH261221_OBJ_LOG j JOIN '||t||
      q'! a ON j.RID=ROWIDTOCHAR(a.ROWID) WHERE j.REC_TYPE='SEED' AND j.ITEM=:name
        AND a.CREATED_BY='system' AND a.LAST_UPDATED_BY='system' AND a.OBJECT_VERSION_NUMBER=1
        AND a.CREATION_DATE=a.LAST_UPDATE_DATE
        AND (j.OBJ_ID IS NULL OR j.OBJ_ID=ROUND((a.CREATION_DATE-DATE '2000-01-01')*86400))
        AND !'||predicate INTO matched USING t;
    require_ok(matched=expected,'Changed or missing release data in '||t);
  END;
  PROCEDURE inspect_seeds(p_phase VARCHAR2, p_ready NUMBER, p_preserve OUT NUMBER) IS
    rows_found NUMBER;
    recorded NUMBER;
    protected_count NUMBER;
    saved_count NUMBER;
  BEGIN
    v_stage := 'API and URI recovery inventory';
    EXECUTE IMMEDIATE 'LOCK TABLE HTH_API_MASTER, HTH_API_URI IN EXCLUSIVE MODE NOWAIT';
    check_seed_content('HTH_API_MASTER');
    check_seed_content('HTH_API_URI');
    rows_found := scalar_count('SELECT (SELECT COUNT(*) FROM HTH_API_MASTER)
                       +(SELECT COUNT(*) FROM HTH_API_URI) FROM DUAL');
    require_ok(rows_found<=11 AND scalar_count(q'!SELECT COUNT(*) FROM (
  SELECT ID FROM HTH_API_MASTER WHERE OBJECT_STATUS='A' AND (
    (ID='HTH_API_ACCOUNT_ACTIVITY' AND API_CODE='ACCOUNT_ACTIVITY' AND API_NAME='Account Activity / Trans. Inquiry' AND DISPLAY_ORDER=10) OR
    (ID='HTH_API_BALANCE_INQUIRY' AND API_CODE='BALANCE_INQUIRY' AND API_NAME='Account available Balance / Net Balance Inquiry' AND DISPLAY_ORDER=20) OR
    (ID='HTH_API_DOWNLOAD_REPORT' AND API_CODE='DOWNLOAD_REPORT' AND API_NAME='Download Report' AND DISPLAY_ORDER=30) OR
    (ID='HTH_API_LOCAL_PAYMENT' AND API_CODE='LOCAL_PAYMENT_INQUIRY' AND API_NAME='Local Payment Inquiry' AND DISPLAY_ORDER=40) OR
    (ID='HTH_API_EXCHANGE_RATE' AND API_CODE='EXCHANGE_RATE_INQUIRY' AND API_NAME='Exchange rate Inquiry' AND DISPLAY_ORDER=50) OR
    (ID='HTH_API_FX_TRANSACTION' AND API_CODE='FX_TRANSACTION_INQUIRY' AND API_NAME='FX Transaction Inquiry' AND DISPLAY_ORDER=60) OR
    (ID='HTH_API_AUDIT_LOG' AND API_CODE='AUDIT_LOG' AND API_NAME='Audit Log' AND DISPLAY_ORDER=70))
  UNION ALL SELECT ID FROM HTH_API_URI WHERE OBJECT_STATUS='A' AND (
    (ID='55859ADBAD27D284E063525E810AEE6D' AND API_MASTER_ID='HTH_API_BALANCE_INQUIRY' AND API_URI='account/v1/balances/generic-enquiry' AND DISPLAY_ORDER=1) OR
    (ID='551F01330C9C0FEFE063525E810AD119' AND API_MASTER_ID='HTH_API_BALANCE_INQUIRY' AND API_URI='account/v1/balances/enquiry' AND DISPLAY_ORDER=1) OR
    (ID='551F01330C9D0FEFE063525E810AD119' AND API_MASTER_ID='HTH_API_AUDIT_LOG' AND API_URI='auditLog/v1/logs' AND DISPLAY_ORDER=1) OR
    (ID='551F01330C9E0FEFE063525E810AD119' AND API_MASTER_ID='HTH_API_EXCHANGE_RATE' AND API_URI='fx/v1/getFxRate' AND DISPLAY_ORDER=1)))!')=rows_found,
      'Conflicting API or URI. No catalogue entries have been overwritten');
    EXECUTE IMMEDIATE q'!SELECT COUNT(*),COUNT(CASE WHEN REC_TYPE='BASE_SEED' THEN 1 END)
       FROM HTH261221_OBJ_LOG WHERE REC_TYPE IN ('SEED','BASE_SEED')!' INTO recorded,protected_count;
    EXECUTE IMMEDIATE q'!SELECT MAX(OBJ_ID) FROM HTH261221_OBJ_LOG
       WHERE REC_TYPE='STEP' AND ITEM='TABLES_READY'!' INTO saved_count;
    require_ok(p_ready IN (0,1) AND NVL(saved_count,0)=protected_count,
      'Inconsistent catalogue baseline');
    require_ok(recorded=scalar_count(q'!SELECT COUNT(*) FROM (
        SELECT DISTINCT j.ITEM,j.RID FROM HTH261221_OBJ_LOG j
          JOIN HTH_API_MASTER t ON j.RID=ROWIDTOCHAR(t.ROWID)
          WHERE j.REC_TYPE IN ('SEED','BASE_SEED') AND j.ITEM='HTH_API_MASTER'
        UNION ALL
        SELECT DISTINCT j.ITEM,j.RID FROM HTH261221_OBJ_LOG j
          JOIN HTH_API_URI t ON j.RID=ROWIDTOCHAR(t.ROWID)
          WHERE j.REC_TYPE IN ('SEED','BASE_SEED') AND j.ITEM='HTH_API_URI')!'),
      'Duplicate, missing or replaced catalogue row');
    IF p_phase='HTH261221:DDL' AND recorded=0 AND saved_count IS NULL THEN
      -- A previous run committed matching rows before recording their origin.
      -- Preserve those rows and the original table set on recovery.
      p_preserve := rows_found;
    ELSE
      require_ok(recorded=rows_found,'Unrecorded API or URI change');
      p_preserve := protected_count;
    END IF;
    IF p_phase='HTH261221:APPLIED' AND p_ready=1 THEN
      require_ok(rows_found=11,'Incomplete applied catalogue');
    END IF;
  END;
  FUNCTION table_id(t VARCHAR2) RETURN NUMBER IS
    id_found NUMBER;
    n NUMBER;
  BEGIN
    SELECT COUNT(*),MAX(CASE WHEN OBJECT_TYPE='TABLE' THEN OBJECT_ID END) INTO n,id_found
      FROM USER_OBJECTS WHERE OBJECT_NAME=t;
    require_ok(n=0 OR (n=1 AND id_found IS NOT NULL),'Unexpected local object '||t);
    RETURN id_found;
  END;
  PROCEDURE check_journal IS
  BEGIN
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG j JOIN USER_OBJECTS o
      ON j.OBJ_ID=o.OBJECT_ID AND o.OBJECT_NAME=j.ITEM AND o.OBJECT_TYPE='TABLE'
      WHERE j.REC_TYPE='OWN_LOG' AND j.ITEM='HTH261221_OBJ_LOG'!')=1,
      'Unrecorded or replaced HTH journal');
  END;

  PROCEDURE check_table(t VARCHAR2) IS
    id_found NUMBER := table_id(t);
    recorded NUMBER;
    n NUMBER;
    row_total NUMBER;
    owned NUMBER;
  BEGIN
    EXECUTE IMMEDIATE q'!SELECT COUNT(*),MAX(OBJ_ID) FROM HTH261221_OBJ_LOG
      WHERE REC_TYPE='OWN_HTH' AND ITEM=:name!' INTO n,recorded USING t;
    IF id_found IS NULL THEN
      require_ok(v_phase='HTH261221:CLEANUP' OR (n=0 AND NOT v_complete),
        'Missing release table '||t);
      RETURN;
    END IF;
    require_ok(n=1 AND recorded=id_found,'Unrecorded or replaced table '||t);
    EXECUTE IMMEDIATE 'LOCK TABLE '||t||' IN EXCLUSIVE MODE NOWAIT';
    IF action_name='CLEANUP' THEN
      SELECT COUNT(*) INTO n FROM USER_TAB_PRIVS_MADE WHERE TABLE_NAME=t;
      require_ok(n=0,'Withdraw external table access through the DBA ticket before cleanup of '||t);
    END IF;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM '||t INTO row_total;
    IF t IN ('HTH_API_MASTER','HTH_API_URI') THEN
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG
        WHERE REC_TYPE='SEED' AND ITEM=:name!' INTO owned USING t;
      IF v_phase='HTH261221:CLEANUP' OR NOT v_complete OR v_preserve=0 THEN
        require_ok(row_total=owned,'Business or unexpected catalogue data in '||t);
      END IF;
      check_seed_content(t);
    ELSE
      require_ok(row_total=0,'Business or unexpected catalogue data in '||t);
    END IF;
  END;

  PROCEDURE remove_additions(t VARCHAR2) IS
    n NUMBER;
  BEGIN
    EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG
       WHERE REC_TYPE='SEED' AND ITEM=:name!' INTO n USING t;
    EXECUTE IMMEDIATE 'DELETE FROM '||t||' s WHERE EXISTS (SELECT 1 FROM HTH261221_OBJ_LOG j '
      ||'WHERE j.REC_TYPE=''SEED'' AND j.ITEM=:name AND j.RID=ROWIDTOCHAR(s.ROWID))' USING t;
    require_ok(SQL%ROWCOUNT=n,'Changed seed count in '||t);
  END;
BEGIN
  IF SYS_CONTEXT('USERENV','CURRENT_SCHEMA')<>SYS_CONTEXT('USERENV','SESSION_USER')
     OR USER IN ('SYS','SYSTEM') THEN
    RAISE_APPLICATION_ERROR(-20621,'Connect directly as the HTH table owner');
  END IF;
  SELECT COUNT(*) INTO v_count FROM USER_TABLES
    WHERE TABLE_NAME IN ('DIGX_FW_CONFIG_ALL_O','DIGX_CZ_FW_CONFIG_ALL_O','DIGX_CM_TASK','HTH261221_FB_LOG');
  IF v_count<>0 THEN
    RAISE_APPLICATION_ERROR(-20621,'BCO tables found. Connect as the HTH table owner');
  END IF;
  IF table_id('HTH261221_OBJ_LOG') IS NULL THEN
    SELECT COUNT(*) INTO v_count FROM USER_OBJECTS WHERE OBJECT_NAME IN (SELECT COLUMN_VALUE FROM TABLE(names));
    require_ok(v_count=0,'Missing HTH journal with release objects present');
    DBMS_OUTPUT.PUT_LINE('HTH261221|HTH_FALLBACK|ALREADY_CLEAN');
    RETURN;
  END IF;
    EXECUTE IMMEDIATE 'LOCK TABLE HTH261221_OBJ_LOG IN EXCLUSIVE MODE NOWAIT';
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG j JOIN USER_OBJECTS o
      ON j.OBJ_ID=o.OBJECT_ID AND o.OBJECT_NAME=j.ITEM AND o.OBJECT_TYPE='TABLE'
      WHERE j.REC_TYPE='OWN_LOG' AND j.ITEM='HTH261221_OBJ_LOG'!')=1,'Unverified journal');
    EXECUTE IMMEDIATE q'!SELECT ITEM FROM HTH261221_OBJ_LOG WHERE REC_TYPE='RELEASE'!' INTO v_phase;
  require_ok(v_phase IN ('HTH261221:DDL','HTH261221:APPLIED','HTH261221:CLEANUP'),
    'Invalid HTH release phase');
  require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG WHERE REC_TYPE='OWN_SYN'!')=0,
    'Run the DBA private synonym fallback before HTH table cleanup');
  require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG WHERE REC_TYPE IS NULL OR
    REC_TYPE NOT IN ('RELEASE','OWN_LOG','OWN_HTH','DDL_BUILD','DDL_INDEX','STEP','SEED','BASE_SEED')!')=0,
    'Unexpected recovery record. Keep the HTH journal');
  v_ready:=scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG WHERE REC_TYPE='STEP'
    AND ITEM='TABLES_READY'!');
  require_ok(v_ready<=1 AND v_ready=scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG
    WHERE REC_TYPE='STEP'!'),'Unexpected HTH step inventory');
  v_complete:=v_ready=1 OR v_phase='HTH261221:APPLIED' OR
    scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG WHERE REC_TYPE='OWN_HTH'!')=13;
  IF v_phase='HTH261221:CLEANUP' THEN
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG WHERE REC_TYPE='BASE_SEED'!')=0,
      'Cannot drop protected catalogue data');
  ELSE
    IF v_complete THEN
      inspect_seeds(v_phase,v_ready,v_preserve);
    ELSE
      require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_OBJ_LOG
        WHERE REC_TYPE IN ('SEED','BASE_SEED')!')=0,'Unexpected partial table inventory');
    END IF;
  END IF;
  v_stage:='HTH recovery';
  FOR i IN 1..names.COUNT LOOP check_table(names(i)); END LOOP;
  IF v_preserve>0 THEN
    -- Matching rows without release ownership existed before 02. Keep their tables and journal.
    IF v_phase='HTH261221:DDL' THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('HTH261221|HTH_FALLBACK|BASELINE_RETAINED');
      RETURN;
    END IF;
    remove_additions('HTH_API_URI');
    remove_additions('HTH_API_MASTER');
    EXECUTE IMMEDIATE q'!DELETE FROM HTH261221_OBJ_LOG WHERE REC_TYPE='SEED'!';
    EXECUTE IMMEDIATE q'!UPDATE HTH261221_OBJ_LOG SET ITEM='HTH261221:DDL' WHERE REC_TYPE='RELEASE'!';
    inspect_seeds('HTH261221:DDL',v_ready,v_preserve);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('HTH261221|HTH_FALLBACK|BASELINE_RETAINED');
    RETURN;
  END IF;
  -- Each DROP commits independently. Recheck the recorded identity before every drop.
  IF v_phase<>'HTH261221:CLEANUP' THEN
    EXECUTE IMMEDIATE q'!UPDATE HTH261221_OBJ_LOG SET ITEM='HTH261221:CLEANUP',OBJ_ID=NULL
      WHERE REC_TYPE='RELEASE'!';
    COMMIT;
    v_phase:='HTH261221:CLEANUP';
  END IF;
  FOR i IN 1..names.COUNT LOOP
    check_journal;
    check_table(names(i));
    IF table_id(names(i)) IS NOT NULL THEN
      EXECUTE IMMEDIATE 'DROP TABLE '||names(i);
    END IF;
  END LOOP;
  SELECT COUNT(*) INTO v_count FROM USER_OBJECTS WHERE OBJECT_NAME IN (SELECT COLUMN_VALUE FROM TABLE(names));
  require_ok(v_count=0,'Release objects remain. Keep the HTH journal');
  check_journal;
  EXECUTE IMMEDIATE 'DROP TABLE HTH261221_OBJ_LOG';
  DBMS_OUTPUT.PUT_LINE('HTH261221|HTH_FALLBACK|CLEANED');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
