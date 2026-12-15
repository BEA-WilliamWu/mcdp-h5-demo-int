-- HTH 261221 fallback. Run as the original BCO owner before reopening traffic.
-- Reverses the main installation and any flags added by BCOHTH_ONBOARDING_UI_TOGGLES.sql.
-- Existing business rows or later configuration changes stop recovery for DBA review.

DECLARE
  aux SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST('HTH261221_FB_CFG', 'HTH261221_FB_CZCFG', 'HTH261221_FB_TASK');
  hth SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
      'HTH_API_PASSWORD_CODE', 'HTH_USER_ACCESS_ACCOUNT_API', 'HTH_USER_ACCESS_ACCOUNT',
      'HTH_USER_PROFILE', 'HTH_CERTIFICATE_REQUEST', 'HTH_CERTIFICATE',
      'HTH_MANAGEMENT_REQUEST_API', 'HTH_MANAGEMENT_REQUEST', 'HTH_MANAGEMENT_API',
      'HTH_UAM_CLIENT_REGISTRY', 'HTH_MANAGEMENT', 'HTH_API_URI',
      'HTH_API_MASTER');
  -- Children before parents for the baseline authorization, task and notification tables.
  shared SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
      'DIGX_EP_EVT_REC_B', 'DIGX_EP_MSG_SRC_B', 'DIGX_EP_ACT_EVT_ACN_B',
      'DIGX_EP_MSG_TMPL_B', 'DIGX_EP_ACT_EVT_B', 'DIGX_PM_EVENT_ALL_B',
      'DIGX_EP_ACT_B', 'DIGX_AU_MAPPING_PARAM', 'DIGX_AU_MAPPING',
      'DIGX_AZ_POLICY_ENT_MAP', 'DIGX_AZ_ENTGROUP_ENT_MAPPING', 'DIGX_AZ_RESOURCE_ACTION',
      'DIGX_CM_RESOURCE_TASK_REL', 'DIGX_CM_TASK_ASPECTS', 'DIGX_MD_SERVICE_ATTR',
      'DIGX_AZ_ENTITLEMENT', 'DIGX_AZ_RESOURCE', 'DIGX_CM_TASK',
      'DIGX_FW_ERROR_MESSAGES', 'DIGX_FW_CONFIG_ADAPTER_PROP_B', 'DIGX_CZ_FW_CONFIG_ALL_O',
      'DIGX_FW_CONFIG_ALL_O', 'DIGX_FW_CONFIG_ALL_B');
  phase VARCHAR2(30);
  cutoff NUMBER;
  ui_cutoff NUMBER;
  n NUMBER;
  obj NUMBER;
  own VARCHAR2(128) := SYS_CONTEXT('USERENV','CURRENT_SCHEMA');
  PROCEDURE stop_run(msg VARCHAR2) IS
  BEGIN RAISE_APPLICATION_ERROR(-20074, msg); END;
  FUNCTION table_id(owner_name VARCHAR2, table_name VARCHAR2) RETURN NUMBER IS
    found NUMBER;
  BEGIN
    SELECT MAX(OBJECT_ID) INTO found FROM ALL_OBJECTS
      WHERE OWNER=owner_name AND OBJECT_NAME=table_name AND OBJECT_TYPE='TABLE';
    RETURN found;
  END;
  -- Other shared tables and seeded HTH rows retain the main installation cutoff.
  FUNCTION row_cutoff(target VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF target='DIGX_CZ_FW_CONFIG_ALL_O' AND ui_cutoff IS NOT NULL THEN RETURN ui_cutoff; END IF;
    RETURN cutoff;
  END;
  -- An object in the DDL/ownership-record interruption gap is intentionally left to the DBA.
  PROCEDURE check_owner(owner_name VARCHAR2, table_name VARCHAR2, kind VARCHAR2) IS
    actual NUMBER := table_id(owner_name,table_name);
    expected NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT MAX(OBJ_ID) FROM HTH261221_FB_LOG WHERE REC_TYPE=:k AND ITEM=:t'
      INTO expected USING kind,table_name;
    IF actual IS NOT NULL AND (expected IS NULL OR actual <> expected) THEN
      stop_run('Unrecorded or replaced table: '||owner_name||'.'||table_name);
    ELSIF actual IS NULL AND (phase='HTH261221:APPLIED' OR
          (expected IS NOT NULL AND phase<>'HTH261221:RESTORED')) THEN
      stop_run('Missing release table: '||owner_name||'.'||table_name);
    END IF;
  END;
  -- Verify added/seeded rows still have their recorded ROWIDs and no later committed change.
  -- A block-level ORA_ROWSCN can conservatively stop on a later neighbouring-row update.
  PROCEDURE check_rows(table_expr VARCHAR2, item VARCHAR2, kind VARCHAR2) IS
    bad NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM HTH261221_FB_LOG j WHERE j.REC_TYPE=:k AND j.ITEM=:i '
      || 'AND NOT EXISTS (SELECT 1 FROM '||table_expr||' t WHERE t.ROWID=CHARTOROWID(j.RID) '
      || 'AND t.ORA_ROWSCN <= :scn)' INTO bad USING kind,item,row_cutoff(table_expr);
    IF bad>0 THEN stop_run('Saved row missing or later modified: '||table_expr); END IF;
  END;
  PROCEDURE check_business(t VARCHAR2) IS
    amt NUMBER;
    expected NUMBER := 0;
  BEGIN
    check_owner('BEA_HTHUAT',t,'OWN_HTH');
    IF table_id('BEA_HTHUAT',t) IS NULL THEN RETURN; END IF;
    IF t IN ('HTH_API_MASTER','HTH_API_URI') AND cutoff IS NOT NULL THEN
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE=''SEED'' AND ITEM=:t'
        INTO expected USING t;
      check_rows('BEA_HTHUAT.'||t,t,'SEED');
    END IF;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM BEA_HTHUAT.'||t INTO amt;
    IF amt<>expected THEN stop_run('Business or unexpected catalogue data in BEA_HTHUAT.'||t); END IF;
  END;
  PROCEDURE restore_rows(target VARCHAR2, backup VARCHAR2, cols VARCHAR2) IS
    bad NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM '||backup||' b WHERE NOT EXISTS (SELECT 1 FROM '
      ||target||' t WHERE t.ROWID=CHARTOROWID(b.RID) AND t.ORA_ROWSCN<=:scn)'
      INTO bad USING row_cutoff(target);
    IF bad>0 THEN stop_run('Cannot restore missing or later modified key in '||target); END IF;
    EXECUTE IMMEDIATE 'UPDATE '||target||' t SET ('||cols||')=(SELECT '||cols||' FROM '
      ||backup||' b WHERE b.RID=ROWIDTOCHAR(t.ROWID)) WHERE EXISTS (SELECT 1 FROM '
      ||backup||' b WHERE b.RID=ROWIDTOCHAR(t.ROWID))';
  END;
BEGIN
  IF own<>SYS_CONTEXT('USERENV','SESSION_USER') THEN stop_run('Use the original BCO owner.'); END IF;
  IF table_id(own,'HTH261221_FB_LOG') IS NULL THEN
    SELECT COUNT(*) INTO n FROM ALL_OBJECTS WHERE (OWNER=own AND OBJECT_NAME IN (
      'HTH261221_FB_LOG', 'HTH261221_FB_CFG', 'HTH261221_FB_CZCFG',
      'HTH261221_FB_TASK')) OR (OWNER='BEA_HTHUAT' AND OBJECT_NAME IN (
      'HTH_API_PASSWORD_CODE', 'HTH_USER_ACCESS_ACCOUNT_API', 'HTH_USER_ACCESS_ACCOUNT',
      'HTH_USER_PROFILE', 'HTH_CERTIFICATE_REQUEST', 'HTH_CERTIFICATE',
      'HTH_MANAGEMENT_REQUEST_API', 'HTH_MANAGEMENT_REQUEST', 'HTH_MANAGEMENT_API',
      'HTH_UAM_CLIENT_REGISTRY', 'HTH_MANAGEMENT', 'HTH_API_URI',
      'HTH_API_MASTER'));
    IF n>0 THEN stop_run('Missing HTH 261221 journal with objects still present.'); END IF;
    RETURN;
  END IF;
  EXECUTE IMMEDIATE 'LOCK TABLE HTH261221_FB_LOG IN EXCLUSIVE MODE NOWAIT';
  -- For APPLIED, the journal row and all business/config DML shared exactly one final commit.
  EXECUTE IMMEDIATE 'SELECT ITEM, CASE WHEN ITEM=''HTH261221:APPLIED'' THEN ORA_ROWSCN ELSE OBJ_ID END '
    ||'FROM HTH261221_FB_LOG WHERE REC_TYPE=''RELEASE''' INTO phase,cutoff;
  IF phase NOT IN ('HTH261221:DDL','HTH261221:APPLIED','HTH261221:RESTORED') OR phase IS NULL THEN
    stop_run('Unrecognized HTH 261221 release marker.');
  END IF;
  check_owner(own,'HTH261221_FB_LOG','OWN_AUX');
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM HTH261221_FB_LOG WHERE REC_TYPE=''UI_PENDING''' INTO n;
  IF n<>0 THEN stop_run('Incomplete UI flag step was committed. Review the journal before fallback.'); END IF;
  FOR i IN 1..aux.COUNT LOOP check_owner(own,aux(i),'OWN_AUX'); END LOOP;
  FOR i IN 1..hth.COUNT LOOP check_business(hth(i)); END LOOP;
  IF phase='HTH261221:APPLIED' THEN
    IF cutoff IS NULL THEN stop_run('Missing HTH installation commit SCN.'); END IF;
    EXECUTE IMMEDIATE 'SELECT MAX(ORA_ROWSCN) FROM HTH261221_FB_LOG WHERE REC_TYPE=''UI_FLAGS'' AND ITEM=''DIGX_CZ_FW_CONFIG_ALL_O'''
      INTO ui_cutoff;
    FOR i IN 1..shared.COUNT LOOP
      EXECUTE IMMEDIATE 'LOCK TABLE '||shared(i)||' IN EXCLUSIVE MODE NOWAIT';
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM HTH261221_FB_LOG j JOIN USER_OBJECTS o '
        ||'ON o.OBJECT_ID=j.OBJ_ID AND o.OBJECT_NAME=j.ITEM AND o.OBJECT_TYPE=''TABLE'' '
        ||'WHERE j.REC_TYPE=''SHARED'' AND j.ITEM=:t AND NVL(j.DATA_ID,-1)=NVL(o.DATA_OBJECT_ID,-1)'
        INTO n USING shared(i);
      IF n<>1 THEN stop_run('Unrecorded, replaced or moved table: '||shared(i)); END IF;
      check_rows(shared(i),shared(i),'ADDED');
    END LOOP;
    restore_rows('DIGX_FW_CONFIG_ALL_O', 'HTH261221_FB_CFG',
      'PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE');
    restore_rows('DIGX_CZ_FW_CONFIG_ALL_O', 'HTH261221_FB_CZCFG',
      'PROP_VALUE, LAST_UPDATED_BY, LAST_UPDATED_DATE');
    restore_rows('DIGX_CM_TASK', 'HTH261221_FB_TASK',
      'NAME, PARENT_ID, EXECUTABLE, TASK_TYPE, MODULE_TYPE, OBJECT_STATUS, LAST_UPDATED_BY, LAST_UPDATED_DATE, OBJECT_VERSION_NUMBER');
    FOR i IN 1..shared.COUNT LOOP
      EXECUTE IMMEDIATE 'DELETE FROM '||shared(i)||' t WHERE t.ROWID IN (SELECT CHARTOROWID(RID) '
        ||'FROM HTH261221_FB_LOG WHERE REC_TYPE=''ADDED'' AND ITEM=:t)' USING shared(i);
    END LOOP;
  END IF;
  -- Mark the completed DML reversal before DROP (Oracle DDL commits implicitly).
  IF phase <> 'HTH261221:RESTORED' THEN
    EXECUTE IMMEDIATE 'UPDATE HTH261221_FB_LOG SET ITEM=''HTH261221:RESTORED'', OBJ_ID=:cut '
      || 'WHERE REC_TYPE=''RELEASE''' USING cutoff;
    COMMIT;
    phase := 'HTH261221:RESTORED';
  END IF;
  -- Existing foreign keys outside this release will stop a DROP. Never cascade or purge.
  FOR i IN 1..hth.COUNT LOOP
    check_business(hth(i));
    IF table_id('BEA_HTHUAT',hth(i)) IS NOT NULL THEN
      EXECUTE IMMEDIATE 'DROP TABLE BEA_HTHUAT.'||hth(i);
    END IF;
  END LOOP;
  FOR i IN 1..aux.COUNT LOOP
    check_owner(own,aux(i),'OWN_AUX');
    IF table_id(own,aux(i)) IS NOT NULL THEN EXECUTE IMMEDIATE 'DROP TABLE '||aux(i); END IF;
  END LOOP;
  check_owner(own,'HTH261221_FB_LOG','OWN_AUX');
  EXECUTE IMMEDIATE 'DROP TABLE HTH261221_FB_LOG';
END;
/
