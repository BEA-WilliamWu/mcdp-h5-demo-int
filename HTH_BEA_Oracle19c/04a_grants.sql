-- Run as HTH_BEA after table creation. Repeat after adding tables.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET DEFINE OFF

BEGIN
  FOR r IN (
    SELECT table_name FROM user_tables
    WHERE NVL(dropped,'NO') = 'NO' AND nested = 'NO'
      AND NVL(secondary,'N') = 'N' AND (iot_type IS NULL OR iot_type = 'IOT')
  ) LOOP
    EXECUTE IMMEDIATE 'GRANT SELECT, INSERT, UPDATE, DELETE, ALTER ON HTH_BEA.' ||
      DBMS_ASSERT.ENQUOTE_NAME(r.table_name, FALSE) || ' TO OBDX_BEAPROD';
  END LOOP;
END;
/
