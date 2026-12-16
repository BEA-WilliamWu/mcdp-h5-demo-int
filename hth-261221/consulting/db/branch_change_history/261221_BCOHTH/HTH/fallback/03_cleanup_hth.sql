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
  action_name VARCHAR2(20) := 'CLEANUP';
  names SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'HTH_API_PASSWORD_CODE', 'HTH_USER_ACCESS_ACCOUNT_API', 'HTH_USER_ACCESS_ACCOUNT',
    'HTH_USER_PROFILE', 'HTH_CERTIFICATE_REQUEST', 'HTH_CERTIFICATE',
    'HTH_MANAGEMENT_REQUEST_API', 'HTH_MANAGEMENT_REQUEST', 'HTH_MANAGEMENT_API',
    'HTH_UAM_CLIENT_REGISTRY', 'HTH_MANAGEMENT', 'HTH_API_URI',
    'HTH_API_MASTER'
  );
  phase VARCHAR2(30);
  cutoff NUMBER;
  n NUMBER;

  PROCEDURE stop_run(msg VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(-20074, msg);
  END;

  FUNCTION table_id(t VARCHAR2) RETURN NUMBER IS
    found NUMBER;
  BEGIN
    SELECT MAX(OBJECT_ID) INTO found FROM USER_OBJECTS
    WHERE OBJECT_TYPE='TABLE' AND OBJECT_NAME=t;
    RETURN found;
  END;

  -- Object names come only from the fixed list above. Never drop a replacement.
  PROCEDURE check_table(t VARCHAR2) IS
    actual NUMBER := table_id(t);
    recorded NUMBER;
    expected NUMBER := 0;
    cnt NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT MAX(OBJ_ID) FROM HTH261221_OBJ_LOG WHERE REC_TYPE=''OWN_HTH'' AND ITEM=:t'
      INTO recorded USING t;
    IF actual IS NULL THEN
      IF phase='HTH261221:APPLIED' OR (recorded IS NOT NULL AND phase<>'HTH261221:CLEANUP') THEN
        stop_run('Missing release table: '||t);
      END IF;
      RETURN;
    END IF;
    IF recorded IS NULL OR actual<>recorded THEN
      stop_run('Unrecorded or replaced table: '||t);
    END IF;
    IF action_name='CLEANUP' THEN
      EXECUTE IMMEDIATE 'LOCK TABLE '||t||' IN EXCLUSIVE MODE NOWAIT';
    END IF;
    IF t IN ('HTH_API_MASTER','HTH_API_URI') AND cutoff IS NOT NULL THEN
      expected := CASE WHEN t='HTH_API_MASTER' THEN 7 ELSE 4 END;
      EXECUTE IMMEDIATE 'SELECT COUNT(DISTINCT j.RID) FROM HTH261221_OBJ_LOG j '
        ||'WHERE j.REC_TYPE=''SEED'' AND j.ITEM=:t AND EXISTS (SELECT 1 FROM '||t
        ||' s WHERE s.ROWID=CHARTOROWID(j.RID) AND s.ORA_ROWSCN<=:scn)'
        INTO cnt USING t,cutoff;
      IF cnt<>expected THEN stop_run('Changed or missing release data in '||t); END IF;
    END IF;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM '||t INTO cnt;
    IF cnt<>expected THEN stop_run('Business or unexpected catalogue data in '||t); END IF;
  END;

  PROCEDURE check_journal IS
    recorded NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT MAX(OBJ_ID) FROM HTH261221_OBJ_LOG WHERE REC_TYPE=''OWN_LOG'' AND ITEM=''HTH261221_OBJ_LOG'''
      INTO recorded;
    IF recorded IS NULL OR table_id('HTH261221_OBJ_LOG') IS NULL
       OR recorded<>table_id('HTH261221_OBJ_LOG') THEN
      stop_run('Unrecorded or replaced HTH journal.');
    END IF;
  END;
BEGIN
  IF action_name IS NULL OR action_name NOT IN ('CHECK','CLEANUP') THEN
    stop_run('Set HTH_FALLBACK_MODE to CHECK or CLEANUP.');
  END IF;
  IF SYS_CONTEXT('USERENV','CURRENT_SCHEMA')<>SYS_CONTEXT('USERENV','SESSION_USER')
     OR USER IN ('SYS','SYSTEM') THEN
    RAISE_APPLICATION_ERROR(-20621,'Connect directly as the HTH table owner');
  END IF;
  SELECT COUNT(*) INTO n FROM USER_TABLES
    WHERE TABLE_NAME IN ('DIGX_FW_CONFIG_ALL_O','DIGX_CZ_FW_CONFIG_ALL_O','DIGX_CM_TASK','HTH261221_FB_LOG');
  IF n<>0 THEN
    RAISE_APPLICATION_ERROR(-20621,'BCO tables found. Connect as the HTH table owner');
  END IF;
  IF table_id('HTH261221_OBJ_LOG') IS NULL THEN
    SELECT COUNT(*) INTO n FROM USER_OBJECTS
      WHERE OBJECT_NAME='HTH261221_OBJ_LOG' OR OBJECT_NAME IN (SELECT COLUMN_VALUE FROM TABLE(names));
    IF n<>0 THEN stop_run('Missing HTH journal with release objects present.'); END IF;
    DBMS_OUTPUT.PUT_LINE('HTH261221|HTH_FALLBACK|ALREADY_CLEAN');
    RETURN;
  END IF;
  IF action_name='CLEANUP' THEN
    EXECUTE IMMEDIATE 'LOCK TABLE HTH261221_OBJ_LOG IN EXCLUSIVE MODE NOWAIT';
  END IF;
  check_journal;
  IF action_name='CLEANUP' THEN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM HTH261221_OBJ_LOG WHERE REC_TYPE=''OWN_SYN''' INTO n;
    IF n<>0 THEN stop_run('Run the DBA private synonym fallback before HTH table cleanup.'); END IF;
  END IF;
  EXECUTE IMMEDIATE 'SELECT ITEM, CASE WHEN ITEM=''HTH261221:APPLIED'' THEN ORA_ROWSCN ELSE OBJ_ID END '
    ||'FROM HTH261221_OBJ_LOG WHERE REC_TYPE=''RELEASE''' INTO phase,cutoff;
  IF phase IS NULL OR phase NOT IN ('HTH261221:DDL','HTH261221:APPLIED','HTH261221:CLEANUP')
     OR (phase='HTH261221:APPLIED' AND cutoff IS NULL) THEN
    stop_run('Invalid HTH release phase or commit marker.');
  END IF;
  FOR i IN 1..names.COUNT LOOP check_table(names(i)); END LOOP;
  IF action_name='CHECK' THEN DBMS_OUTPUT.PUT_LINE('HTH261221|HTH_FALLBACK|CHECKED'); RETURN; END IF;

  -- Save the catalogue SCN across Oracle implicit commits so an interrupted drop can resume.
  IF phase<>'HTH261221:CLEANUP' THEN
    EXECUTE IMMEDIATE 'UPDATE HTH261221_OBJ_LOG SET ITEM=''HTH261221:CLEANUP'', OBJ_ID=:scn '
      ||'WHERE REC_TYPE=''RELEASE''' USING cutoff;
    COMMIT;
    phase := 'HTH261221:CLEANUP';
  END IF;
  FOR i IN 1..names.COUNT LOOP
    check_table(names(i));
    IF table_id(names(i)) IS NOT NULL THEN
      EXECUTE IMMEDIATE 'DROP TABLE '||names(i);
    END IF;
  END LOOP;
  check_journal;
  EXECUTE IMMEDIATE 'DROP TABLE HTH261221_OBJ_LOG';
  DBMS_OUTPUT.PUT_LINE('HTH261221|HTH_FALLBACK|CLEANED');
END;
/
