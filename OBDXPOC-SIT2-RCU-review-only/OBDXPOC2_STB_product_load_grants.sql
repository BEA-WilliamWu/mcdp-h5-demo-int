-- Standalone SQL*Plus script. Run in a fresh approved DBA session AFTER System Load.
-- All grants are to OBDXPOC2_STB, never the old prefix. No password goes in this file.
-- On error stop and review: Oracle GRANT commits and previous grants are not rolled back.
whenever oserror exit failure rollback
whenever sqlerror exit failure rollback
set define off
set verify off
set feedback on
set serveroutput on
set linesize 180

begin
  if nvl(upper(sys_context('USERENV','CON_NAME')),'?') <> 'OBDX_SIT2_PDB'
     or nvl(upper(sys_context('USERENV','SERVICE_NAME')),'?') <> 'OBDX_SIT2_SVC.HKG.HKBEA.COM' then
    raise_application_error(-20001,'Wrong PDB/service. Connect via the OBDX SIT2 service. No grants issued.');
  end if;
  dbms_output.put_line('PDB='||sys_context('USERENV','CON_NAME')||'  DBA login='||sys_context('USERENV','SESSION_USER'));
end;
/
-- Called by DBA phases AFTER system load: require exactly nine 14.1.2 owner mappings, all users OPEN.
declare
  n number; k number;
begin
  select count(*),count(distinct case when r.mrc_name='OBDXPOC2' and r.version='14.1.2.0.0' and u.account_status='OPEN'
   and r.comp_id in ('STB','IAU','IAU_APPEND','IAU_VIEWER','MDS','OPSS','UCSUMS','WLS','WLS_RUNTIME')
   and r.owner='OBDXPOC2_'||decode(r.comp_id,'UCSUMS','UMS',r.comp_id)
   and r.status in ('LOADED','VALID') then r.comp_id end)
   into n,k from system.schema_version_registry$ r left join dba_users u on u.username=r.owner
   where r.mrc_name='OBDXPOC2' or instr(r.owner,'OBDXPOC2_')=1;
  if n<>9 or k<>9 then raise_application_error(-20022,'New mapping/version/status/account mismatch. Inspect, do not replay.'); end if;
end;
/

prompt === BEFORE: keep this output for post-install privilege review ===
select granted_role,default_role from dba_role_privs where grantee='OBDXPOC2_STB' order by 1;
select privilege from dba_sys_privs where grantee='OBDXPOC2_STB' order by 1;
select owner,table_name,privilege from dba_tab_privs where grantee='OBDXPOC2_STB'
 and owner in ('SYS','SYSTEM') order by 1,2,3;

GRANT CREATE SESSION TO OBDXPOC2_STB;
GRANT REGISTRYACCESS, STBROLE TO OBDXPOC2_STB;
GRANT SELECT ON SYSTEM.SCHEMA_VERSION_REGISTRY TO OBDXPOC2_STB;
GRANT SELECT ON SYS.V_$INSTANCE TO OBDXPOC2_STB;
GRANT SELECT ON SYS.V_$DATABASE TO OBDXPOC2_STB;
GRANT SELECT ON SYS.V_$PARAMETER TO OBDXPOC2_STB;
GRANT SELECT ON SYS.V_$ASM_CLIENT TO OBDXPOC2_STB;
GRANT SELECT ON SYS.V_$ASM_DISKGROUP TO OBDXPOC2_STB;
GRANT SELECT ON SYS.GV_$INSTANCE TO OBDXPOC2_STB;
GRANT SELECT ON SYS.DBA_DATA_FILES TO OBDXPOC2_STB;
GRANT SELECT ON SYS.DBA_FREE_SPACE TO OBDXPOC2_STB;
GRANT SELECT ON SYS.DBA_TABLESPACES TO OBDXPOC2_STB;
GRANT SELECT ON SYS.DBA_TABLESPACE_GROUPS TO OBDXPOC2_STB;
GRANT SELECT ON SYS.DBA_TEMP_FILES TO OBDXPOC2_STB;
GRANT SELECT ON SYS.V_$TEMP_EXTENT_POOL TO OBDXPOC2_STB;
GRANT SELECT ON SYS.DBA_USERS TO OBDXPOC2_STB;
GRANT SELECT ON SYS.DBA_ROLE_PRIVS TO OBDXPOC2_STB;
GRANT SELECT ON SYS.DBA_TAB_COLUMNS TO OBDXPOC2_STB;

-- Verify direct grants in the current PDB. RCU should use a fresh Normal session.
declare
  nr number; ns number; no_read number;
begin
  select count(distinct granted_role) into nr from dba_role_privs
   where grantee='OBDXPOC2_STB' and granted_role in ('REGISTRYACCESS','STBROLE');
  select count(*) into ns from dba_sys_privs
   where grantee='OBDXPOC2_STB' and privilege='CREATE SESSION';
  select count(distinct owner||'.'||table_name) into no_read from dba_tab_privs
   where grantee='OBDXPOC2_STB' and privilege='SELECT' and (
    (owner='SYSTEM' and table_name='SCHEMA_VERSION_REGISTRY') or
    (owner='SYS' and table_name in (
      'V_$INSTANCE','V_$DATABASE','V_$PARAMETER','V_$ASM_CLIENT','V_$ASM_DISKGROUP',
      'GV_$INSTANCE','DBA_DATA_FILES','DBA_FREE_SPACE','DBA_TABLESPACES','DBA_TABLESPACE_GROUPS',
      'DBA_TEMP_FILES','V_$TEMP_EXTENT_POOL','DBA_USERS','DBA_ROLE_PRIVS','DBA_TAB_COLUMNS')));
  if nr<>2 or ns<1 or no_read<>16 then
    raise_application_error(-20003,'Direct grant verification failed. Check DBA_ROLE_PRIVS, DBA_SYS_PRIVS and DBA_TAB_PRIVS.');
  end if;
  dbms_output.put_line('PASS: OBDXPOC2_STB - CREATE SESSION, 2 roles, 16 object SELECT grants.');
end;
/
exit success
