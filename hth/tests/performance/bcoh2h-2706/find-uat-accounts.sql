-- BCOH2H-2706 | Oracle UAT | Run each SELECT separately in DBeaver.
-- 1. Check the configured date (YYYYMMDD). Confirm that tran.dateFlag is
--    enabled on the deployed service and verify the actual API date boundary.
SELECT prop_id, prop_value
FROM digx_cz_fw_config_all_o
WHERE prop_id = 'HTH_Host_Date';

-- 2. Bind the UAM client ID used for login, not the API gateway client ID.
--    Skip this statement if the test party ID is already known.
SELECT DISTINCT party_id
FROM hth_bea.hth_management
WHERE uam_client_id = :uam_client_id
  AND hth_status = 'ENABLE'
  AND object_status = 'A';

-- 3. Bind :party_id from step 2 and :business_date as YYYY-MM-DD.
--    This version follows CProj/hth-dsp. If the deployed selectAccountInfo
--    filters on a.partyid, use a.partyid in place of a.parent_party_id here
--    and in step 4. Check the caller's API entitlement before using a candidate.
--    D-2 and earlier use the batch history branch. Recent BG3 rows are separate.
--    Count mapped children separately so children without postings count too.
WITH params AS (
    SELECT TO_DATE(:business_date, 'YYYY-MM-DD') AS business_day FROM dual
), members AS (
    SELECT DISTINCT REPLACE(a.account_number_formatted, '-', '') AS external_account,
           SUBSTR(a.account_number, 1, INSTR(a.account_number, '~') - 1) AS internal_id
    FROM digx_pi_party_accounts a
    JOIN digx_cz_product_details p
      ON p.product_code = a.product_code AND p.account_type_mapping = a.account_type
    WHERE a.parent_party_id = :party_id
      AND a.account_type = 'CSA'
      AND a.status <> 'CLOSED'
      AND a.product_code <> '6800'
      AND INSTR(a.account_number, '~') > 1
), membership AS (
    SELECT external_account, COUNT(*) AS mapped_children
    FROM members
    GROUP BY external_account
), monthly AS (
    SELECT m.external_account, TRUNC(h.txn_date, 'MM') AS txn_month,
           COUNT(DISTINCT m.internal_id) AS children_with_txns,
           COUNT(*) AS txn_count,
           MIN(h.txn_date) AS first_day, MAX(h.txn_date) AS last_day
    FROM members m
    JOIN digx_cz_batch_acct_hist_casa h ON h.txn_acc_no = m.internal_id
    CROSS JOIN params d
    WHERE h.txn_date >= ADD_MONTHS(d.business_day, -24)
      AND h.txn_date < d.business_day - 1
    GROUP BY m.external_account, TRUNC(h.txn_date, 'MM')
)
SELECT m.external_account, m.mapped_children,
       NVL(t.children_with_txns, 0) AS children_with_txns,
       NVL(t.txn_count, 0) AS txn_count,
       TO_CHAR(first_day, 'YYYY-MM-DD') AS from_date,
       TO_CHAR(last_day, 'YYYY-MM-DD') AS to_date
FROM membership m
LEFT JOIN monthly t ON t.external_account = m.external_account
ORDER BY m.mapped_children, children_with_txns DESC, txn_count DESC, t.last_day DESC;

-- 4. Check one authorized historical window. Bind dates as YYYY-MM-DD.
--    Supply :external_account as text with leading zeroes. If the API applies
--    a currency/product filter, apply the same filter before reconciling.
--    The child label distinguishes sources without displaying internal IDs.
--    Tie ordering below is for inspection. Confirm Option 2's tie-breaker separately.
WITH members AS (
    SELECT DISTINCT SUBSTR(a.account_number, 1, INSTR(a.account_number, '~') - 1) AS internal_id
    FROM digx_pi_party_accounts a
    JOIN digx_cz_product_details p
      ON p.product_code = a.product_code AND p.account_type_mapping = a.account_type
    WHERE a.parent_party_id = :party_id
      AND REPLACE(a.account_number_formatted, '-', '') = :external_account
      AND a.account_type = 'CSA'
      AND a.status <> 'CLOSED'
      AND a.product_code <> '6800'
      AND INSTR(a.account_number, '~') > 1
)
SELECT DENSE_RANK() OVER (ORDER BY m.internal_id) AS child_label,
       TO_CHAR(h.txn_date, 'YYYY-MM-DD') AS txn_day,
       LPAD(h.txn_time, 6, '0') AS txn_time,
       h.alnova_txn_ref_no, h.curr_code, h.cd_txn_ind, h.txn_amt
FROM members m
JOIN digx_cz_batch_acct_hist_casa h ON h.txn_acc_no = m.internal_id
WHERE h.txn_date BETWEEN TO_DATE(:from_date, 'YYYY-MM-DD')
                     AND TO_DATE(:to_date, 'YYYY-MM-DD')
ORDER BY h.txn_date DESC, LPAD(h.txn_time, 6, '0') DESC, m.internal_id, h.alnova_txn_ref_no DESC;
