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
  current_name VARCHAR2(128);
  object_id_after NUMBER;
  ddl_stamp VARCHAR2(14);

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
  IF missing=0 THEN
    DBMS_OUTPUT.PUT_LINE('HTH261221|SYN_SELF_UATC|ALREADY_APPLIED');
    RETURN;
  END IF;
  SELECT COUNT(*) INTO n FROM SESSION_PRIVS WHERE PRIVILEGE='CREATE SYNONYM';
  IF n=0 THEN
    RAISE_APPLICATION_ERROR(-20634,'CREATE SYNONYM unavailable. Use the separate DBA request');
  END IF;

  -- Keep the output from every attempt. Only CREATED entries are candidates for reversal.
  FOR i IN 1..names.COUNT LOOP
    current_name := names(i);
    IF needs_creation(current_name) THEN
      EXECUTE IMMEDIATE 'CREATE SYNONYM '||current_name||' FOR '||c_owner||'.'||current_name;
      SELECT o.OBJECT_ID, TO_CHAR(o.LAST_DDL_TIME,'YYYYMMDDHH24MISS')
        INTO object_id_after,ddl_stamp
        FROM USER_OBJECTS o JOIN USER_SYNONYMS s ON s.SYNONYM_NAME=o.OBJECT_NAME
       WHERE o.OBJECT_TYPE='SYNONYM' AND o.OBJECT_NAME=current_name
         AND s.TABLE_OWNER=c_owner AND s.TABLE_NAME=current_name AND s.DB_LINK IS NULL;
      DBMS_OUTPUT.PUT_LINE('HTH261221_SYN|CREATED|'||SYS_CONTEXT('USERENV','CON_NAME')||'|'||
        USER||'|'||current_name||'|'||c_owner||'|'||object_id_after||'|'||ddl_stamp);
    END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('HTH261221|SYN_SELF_UATC|APPLIED');
END;
/
