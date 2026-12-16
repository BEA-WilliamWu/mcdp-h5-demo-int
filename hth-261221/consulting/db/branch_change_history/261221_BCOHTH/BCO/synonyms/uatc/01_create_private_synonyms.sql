-- 261221 | UATC | OPTIONAL | BCO login only | private synonyms for BEA_HTHUAT after table access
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
  c_owner CONSTANT VARCHAR2(30) := 'BEA_HTHUAT';
  names SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'HTH_API_MASTER', 'HTH_API_URI', 'HTH_MANAGEMENT',
    'HTH_UAM_CLIENT_REGISTRY', 'HTH_MANAGEMENT_API', 'HTH_MANAGEMENT_REQUEST',
    'HTH_MANAGEMENT_REQUEST_API', 'HTH_CERTIFICATE', 'HTH_CERTIFICATE_REQUEST',
    'HTH_USER_PROFILE', 'HTH_USER_ACCESS_ACCOUNT', 'HTH_USER_ACCESS_ACCOUNT_API',
    'HTH_API_PASSWORD_CODE');
  n NUMBER;
  missing NUMBER := 0;
  waiting NUMBER := 0;
  current_name VARCHAR2(128);
  object_id_after NUMBER;
  ddl_stamp VARCHAR2(14);
  -- Record only the names missing from this BCO login. Existing DBA mappings stay external.
  v_state VARCHAR2(12);
  v_target VARCHAR2(30);
  v_planned NUMBER;
  v_kind VARCHAR2(12);

  PROCEDURE check_mapping(t VARCHAR2, kind OUT VARCHAR2) IS
    expected_id NUMBER;
    expected_stamp NUMBER;
    found NUMBER;
    matches NUMBER;
  BEGIN
    EXECUTE IMMEDIATE q'!SELECT COUNT(*),MAX(REC_TYPE),MAX(OBJ_ID),MAX(DATA_ID) FROM HTH261221_FB_LOG
      WHERE REC_TYPE IN ('SYN_WAIT','SYN_NEW','SYN_KEEP') AND ITEM=:t!'
      INTO found,kind,expected_id,expected_stamp USING t;
    IF found=0 THEN RETURN; END IF;
    IF found<>1 THEN RAISE_APPLICATION_ERROR(-20636,'Duplicate synonym record '||t); END IF;
    IF kind<>'SYN_NEW' THEN RETURN; END IF;
    SELECT COUNT(*),COUNT(CASE WHEN o.OBJECT_TYPE='SYNONYM' AND s.TABLE_OWNER=v_target
        AND s.TABLE_NAME=t AND s.DB_LINK IS NULL AND o.OBJECT_ID=expected_id
        AND TO_NUMBER(TO_CHAR(o.LAST_DDL_TIME,'YYYYMMDDHH24MISS'))=expected_stamp THEN 1 END)
      INTO found,matches
      FROM USER_OBJECTS o LEFT JOIN USER_SYNONYMS s ON s.SYNONYM_NAME=o.OBJECT_NAME
     WHERE o.OBJECT_NAME=t;
    IF v_state='SYN_UNDO' AND found=0 THEN RETURN; END IF;
    IF found<>1 OR matches<>1 THEN
      RAISE_APPLICATION_ERROR(-20637,'Missing or changed private synonym '||t);
    END IF;
  END;

  PROCEDURE inspect_plan IS
    n NUMBER;
    total NUMBER := 0;
    kind VARCHAR2(12);
  BEGIN
    EXECUTE IMMEDIATE 'LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT';
    EXECUTE IMMEDIATE q'!SELECT COUNT(*),MAX(REC_TYPE),MAX(ITEM),MAX(OBJ_ID)
      FROM HTH261221_FB_LOG WHERE REC_TYPE IN ('SYN_PLAN','SYN_UNDO')!'
      INTO n,v_state,v_target,v_planned;
    IF n>1 OR (n=1 AND (v_target IS NULL OR v_target NOT IN ('BEA_HTHUAT','HTH_BEA')
        OR v_planned IS NULL OR v_planned NOT BETWEEN 1 AND 13)) THEN
      RAISE_APPLICATION_ERROR(-20636,'Unexpected private synonym plan');
    END IF;
    EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
       WHERE REC_TYPE IN ('SYN_WAIT','SYN_NEW','SYN_KEEP')!' INTO n;
    IF NVL(v_planned,0)<>n THEN RAISE_APPLICATION_ERROR(-20636,'Incomplete private synonym records'); END IF;
    IF v_state IS NULL THEN RETURN; END IF;
    FOR i IN 1..names.COUNT LOOP
      check_mapping(names(i),kind);
      IF kind IS NOT NULL THEN total:=total+1; END IF;
    END LOOP;
    IF total<>v_planned THEN RAISE_APPLICATION_ERROR(-20636,'Unexpected private synonym name'); END IF;
  END;

  -- Only exact, local, same-name private synonyms can be reused.
  FUNCTION needs_creation(t VARCHAR2) RETURN BOOLEAN IS
    objects_found NUMBER;
    matches NUMBER;
  BEGIN
    SELECT COUNT(*), COUNT(CASE WHEN o.OBJECT_TYPE='SYNONYM' AND s.TABLE_OWNER=c_owner
        AND s.TABLE_NAME=t AND s.DB_LINK IS NULL THEN 1 END)
      INTO objects_found,matches
      FROM USER_OBJECTS o LEFT JOIN USER_SYNONYMS s ON s.SYNONYM_NAME=o.OBJECT_NAME
     WHERE o.OBJECT_NAME=t;
    IF objects_found=1 AND matches=1 THEN RETURN FALSE; END IF;
    IF objects_found>0 THEN
      RAISE_APPLICATION_ERROR(-20631,'Conflicting local object or synonym for '||t);
    END IF;
    SELECT COUNT(*) INTO matches FROM ALL_SYNONYMS WHERE OWNER='PUBLIC' AND SYNONYM_NAME=t;
    IF matches>0 THEN
      RAISE_APPLICATION_ERROR(-20632,'Review existing public synonym for '||t);
    END IF;
    RETURN TRUE;
  END;
BEGIN
  -- Connect directly as the actual datasource login. Never switch schemas.
  IF USER IN ('SYS','SYSTEM',c_owner,'HTH_BEA')
     OR SYS_CONTEXT('USERENV','ISDBA')='TRUE'
     OR SYS_CONTEXT('USERENV','SESSION_USER')<>USER
     OR SYS_CONTEXT('USERENV','CURRENT_SCHEMA')<>USER THEN
    RAISE_APPLICATION_ERROR(-20630,'Use the application login with its own current schema');
  END IF;
  SELECT COUNT(*) INTO n FROM USER_TABLES
   WHERE TABLE_NAME IN ('DIGX_CM_TASK','DIGX_FW_CONFIG_ALL_O','DIGX_CZ_FW_CONFIG_ALL_O');
  IF n<>3 THEN
    RAISE_APPLICATION_ERROR(-20635,'Use the BCO datasource owner with its own schema');
  END IF;
  -- Verify the entire set before the first implicit DDL commit. Access is arranged separately.
  FOR i IN 1..names.COUNT LOOP
    current_name := names(i);
    SELECT COUNT(*) INTO n FROM ALL_TABLES WHERE OWNER=c_owner AND TABLE_NAME=current_name;
    IF n<>1 THEN
      RAISE_APPLICATION_ERROR(-20633,'Table absent or inaccessible: '||c_owner||'.'||current_name);
    END IF;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM '||c_owner||'.'||current_name||' WHERE 1=0' INTO n;
    IF needs_creation(current_name) THEN missing := missing+1; END IF;
  END LOOP;
  SELECT COUNT(*) INTO n FROM USER_TABLES WHERE TABLE_NAME='HTH261221_FB_LOG';
  IF n=1 THEN inspect_plan; END IF;
  IF v_state='SYN_UNDO' OR v_target<>c_owner THEN
    RAISE_APPLICATION_ERROR(-20636,'Different or reversing private synonym plan');
  END IF;
  IF v_state IS NOT NULL THEN
    EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SYN_WAIT'!' INTO waiting;
  END IF;
  IF missing=0 AND waiting=0 THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('HTH261221|SYN_SELF_UATC|ALREADY_APPLIED');
    RETURN;
  END IF;
  IF n<>1 THEN RAISE_APPLICATION_ERROR(-20636,'Complete BCO 01 to 07 first'); END IF;
  EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG j JOIN USER_OBJECTS o
    ON j.ITEM=o.OBJECT_NAME AND j.OBJ_ID=o.OBJECT_ID AND o.OBJECT_TYPE='TABLE'
    WHERE j.REC_TYPE='OWN_AUX' AND j.ITEM='HTH261221_FB_LOG'
      AND (SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3')=1
      AND (SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE' AND ITEM='HTH261221:APPLIED')=1!'
    INTO n;
  IF n<>1 THEN RAISE_APPLICATION_ERROR(-20636,'Complete BCO 01 to 07 first'); END IF;
  IF missing>0 THEN
    SELECT COUNT(*) INTO n FROM SESSION_PRIVS WHERE PRIVILEGE='CREATE SYNONYM';
    IF n=0 THEN
      RAISE_APPLICATION_ERROR(-20634,'CREATE SYNONYM unavailable. Use the separate DBA request');
    END IF;
  END IF;
  IF v_state IS NULL THEN
    EXECUTE IMMEDIATE q'!INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM,OBJ_ID)
      VALUES ('SYN_PLAN',:target,:n)!' USING c_owner,missing;
    FOR i IN 1..names.COUNT LOOP
      IF needs_creation(names(i)) THEN
        EXECUTE IMMEDIATE q'!INSERT INTO HTH261221_FB_LOG(REC_TYPE,ITEM)
          VALUES ('SYN_WAIT',:t)!' USING names(i);
      END IF;
    END LOOP;
    inspect_plan;
    COMMIT;
  END IF;
  FOR i IN 1..names.COUNT LOOP
    check_mapping(names(i),v_kind);
    IF needs_creation(names(i)) AND NVL(v_kind,'?')<>'SYN_WAIT' THEN
      RAISE_APPLICATION_ERROR(-20637,'Pre-existing mapping disappeared '||names(i));
    END IF;
  END LOOP;
  FOR i IN 1..names.COUNT LOOP
    current_name := names(i);
    check_mapping(current_name,v_kind);
    IF NVL(v_kind,'?')<>'SYN_WAIT' THEN CONTINUE; END IF;
    IF needs_creation(current_name) THEN
      EXECUTE IMMEDIATE 'CREATE SYNONYM '||current_name||' FOR '||c_owner||'.'||current_name;
      SELECT o.OBJECT_ID, TO_CHAR(o.LAST_DDL_TIME,'YYYYMMDDHH24MISS')
        INTO object_id_after,ddl_stamp
        FROM USER_OBJECTS o JOIN USER_SYNONYMS s ON s.SYNONYM_NAME=o.OBJECT_NAME
       WHERE o.OBJECT_TYPE='SYNONYM' AND o.OBJECT_NAME=current_name
         AND s.TABLE_OWNER=c_owner AND s.TABLE_NAME=current_name AND s.DB_LINK IS NULL;
      EXECUTE IMMEDIATE q'!UPDATE HTH261221_FB_LOG SET REC_TYPE='SYN_NEW',OBJ_ID=:id,DATA_ID=:stamp
        WHERE REC_TYPE='SYN_WAIT' AND ITEM=:t!' USING object_id_after,TO_NUMBER(ddl_stamp),current_name;
      IF SQL%ROWCOUNT<>1 THEN RAISE_APPLICATION_ERROR(-20636,'Synonym plan changed'); END IF;
      COMMIT;
      DBMS_OUTPUT.PUT_LINE('HTH261221_SYN|CREATED|'||SYS_CONTEXT('USERENV','CON_NAME')||'|'||
        USER||'|'||current_name||'|'||c_owner||'|'||object_id_after||'|'||ddl_stamp);
    ELSE
      -- A matching name appeared without a committed ID. Never claim or remove it.
      EXECUTE IMMEDIATE q'!UPDATE HTH261221_FB_LOG SET REC_TYPE='SYN_KEEP'
        WHERE REC_TYPE='SYN_WAIT' AND ITEM=:t!' USING current_name;
      COMMIT;
    END IF;
  END LOOP;
  -- Oracle can reuse the object ID and reports LAST_DDL_TIME only to the second.
  -- Finish this batch in a later second before handing the schema to the next job.
  IF missing>0 THEN DBMS_SESSION.SLEEP(1); END IF;
  inspect_plan;
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('HTH261221|SYN_SELF_UATC|APPLIED');
EXCEPTION
  WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
