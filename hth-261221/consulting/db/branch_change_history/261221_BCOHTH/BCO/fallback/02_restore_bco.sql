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
  v_added NUMBER := 0;
  v_backups NUMBER := 0;
  -- Oracle can advance the whole block SCN when a UI switch changes. Compare the three
  -- configuration rows directly. Only the Y/N values of the two switches may differ.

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
  END;
  PROCEDURE inspect_journal(p_check_rows BOOLEAN) IS
    n NUMBER;
    touched NUMBER := 0;
    cutoff NUMBER;
    t VARCHAR2(30);
    backup VARCHAR2(30);
  BEGIN
    v_stage := 'BCO recovery journal';
    require_ok(USER=SYS_CONTEXT('USERENV','CURRENT_SCHEMA'),'Use the BCO owner directly');
    v_version := scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3'!');
    require_ok(v_version=1,'Older or incomplete installation. Stop and restore the approved baseline before a new install');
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
    v_added := scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED'!');
    v_backups := scalar_count('SELECT (SELECT COUNT(*) FROM HTH261221_FB_CFG)+
      (SELECT COUNT(*) FROM HTH261221_FB_CZCFG)+(SELECT COUNT(*) FROM HTH261221_FB_TASK) FROM DUAL');
    require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED'!')=touched
      AND scalar_count(q'!SELECT NVL(SUM(OBJ_ID),0) FROM HTH261221_FB_LOG WHERE REC_TYPE IN ('STEP','BM_ACCESS')!')=v_added
      AND scalar_count(q'!SELECT NVL(SUM(DATA_ID),0) FROM HTH261221_FB_LOG WHERE REC_TYPE='STEP'!')=v_backups
      AND scalar_count(q'!SELECT COUNT(*) FROM (SELECT DISTINCT ITEM,RID FROM HTH261221_FB_LOG
        WHERE REC_TYPE='ADDED' AND RID IS NOT NULL AND ITEM IN
        (SELECT ITEM FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED'))!')=v_added,'Incomplete recovery inventory');
    FOR i IN 1..touched LOOP
      t := v_tables(i);
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG j JOIN USER_OBJECTS o
        ON o.OBJECT_ID=j.OBJ_ID AND o.OBJECT_NAME=j.ITEM AND o.OBJECT_TYPE='TABLE'
        AND NVL(o.DATA_OBJECT_ID,-1)=NVL(j.DATA_ID,-1) WHERE j.REC_TYPE='SHARED' AND j.ITEM=:t!'
        INTO n USING t;
      require_ok(n=1,'Missing, moved or replaced '||t);
      IF p_check_rows AND t='DIGX_CZ_FW_CONFIG_ALL_O' THEN
        check_settings;
      ELSIF p_check_rows THEN
        EXECUTE IMMEDIATE q'!SELECT MAX(ORA_ROWSCN) FROM HTH261221_FB_LOG
          WHERE REC_TYPE IN ('SHARED','BM_ACCESS') AND ITEM=:t!' INTO cutoff USING t;
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM HTH261221_FB_LOG j WHERE j.REC_TYPE=''ADDED'' AND j.ITEM=:t '
          ||'AND NOT EXISTS (SELECT 1 FROM '||t||' s WHERE s.ROWID=CHARTOROWID(j.RID) AND s.ORA_ROWSCN<=:cut)'
          INTO n USING t,cutoff;
        require_ok(n=0,'Missing or modified release row in '||t);
        backup := CASE t WHEN 'DIGX_FW_CONFIG_ALL_O' THEN 'HTH261221_FB_CFG'
                         WHEN 'DIGX_CM_TASK' THEN 'HTH261221_FB_TASK' END;
        IF backup IS NOT NULL THEN
          EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM '||backup||' j WHERE NOT EXISTS (SELECT 1 FROM '
            ||t||' s WHERE s.ROWID=CHARTOROWID(j.RID) AND s.ORA_ROWSCN<=:cut)'
            INTO n USING cutoff;
          require_ok(n=0,'Changed original row in '||t);
        END IF;
      END IF;
    END LOOP;
  END;

  PROCEDURE restore_rows(target VARCHAR2, backup VARCHAR2, cols VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE 'UPDATE '||target||' t SET ('||cols||')=(SELECT '||cols||' FROM '
      ||backup||' b WHERE b.RID=ROWIDTOCHAR(t.ROWID)) WHERE EXISTS (SELECT 1 FROM '
      ||backup||' b WHERE b.RID=ROWIDTOCHAR(t.ROWID))';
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
  EXECUTE IMMEDIATE 'LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT';
  require_ok(scalar_count(q'!SELECT COUNT(*) FROM HTH261221_FB_LOG
    WHERE REC_TYPE='INSTALLER' AND ITEM='261221-V3'!')=1,'Use the recovery plan for the original installation');
  FOR i IN 1..aux.COUNT LOOP check_object(aux(i)); END LOOP;
  EXECUTE IMMEDIATE q'!SELECT ITEM FROM HTH261221_FB_LOG WHERE REC_TYPE='RELEASE'!' INTO v_phase;
  IF v_phase<>'HTH261221:RESTORED' OR v_phase IS NULL THEN
    -- A failed step rolled back its own changes. Only completed steps have SHARED entries.
    FOR i IN 1..children_first.COUNT LOOP
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='SHARED' AND ITEM=:t!'
        INTO v_count USING children_first(i);
      IF v_count=1 THEN
        EXECUTE IMMEDIATE 'LOCK TABLE '||children_first(i)||' IN EXCLUSIVE MODE NOWAIT';
      END IF;
    END LOOP;
    inspect_journal(TRUE);
    FOR i IN 1..children_first.COUNT LOOP
      EXECUTE IMMEDIATE q'!SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE='ADDED' AND ITEM=:t!'
        INTO v_count USING children_first(i);
      IF v_count>0 THEN
        EXECUTE IMMEDIATE 'DELETE FROM '||children_first(i)||' WHERE ROWID IN (SELECT CHARTOROWID(RID) '
          ||'FROM HTH261221_FB_LOG WHERE REC_TYPE=''ADDED'' AND ITEM=:t)' USING children_first(i);
        require_ok(SQL%ROWCOUNT=v_count,'Recovery row count differs for '||children_first(i));
      END IF;
    END LOOP;
    IF v_last>=5 THEN
      restore_rows('DIGX_FW_CONFIG_ALL_O','HTH261221_FB_CFG','PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE');
      restore_rows('DIGX_CZ_FW_CONFIG_ALL_O','HTH261221_FB_CZCFG','PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE');
    END IF;
    IF v_last>=3 THEN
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
