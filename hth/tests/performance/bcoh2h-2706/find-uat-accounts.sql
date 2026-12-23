-- BCOH2H-2706 | Oracle UAT | Run this statement once in DBeaver.
-- Read-only. The two SHA-256 fingerprints identify the existing UAT test login.
-- No token, password, account number, party ID or date needs to be supplied.
-- Counts cover batch history only. BG3 serves the two most recent days.
WITH host_config AS (
    SELECT COUNT(*) AS config_rows, MAX(TRIM(prop_value)) AS host_date
    FROM digx_cz_fw_config_all_o
    WHERE prop_id = 'HTH_Host_Date'
), business_clock AS (
    SELECT CASE WHEN config_rows > 1 THEN NULL
                WHEN host_date IS NULL THEN TRUNC(CAST(SYSTIMESTAMP AT TIME ZONE 'Asia/Hong_Kong' AS DATE))
                ELSE TO_DATE(host_date DEFAULT NULL ON CONVERSION ERROR, 'FXYYYYMMDD')
           END AS business_day,
           CASE WHEN config_rows > 1 THEN 'MULTIPLE_CONFIG_ROWS'
                WHEN host_date IS NULL THEN 'HK_CLOCK_FALLBACK'
                ELSE 'HTH_Host_Date' END AS date_source
    FROM host_config
), test_grants AS (
    SELECT g.id, g.party_id, REPLACE(g.account_number_formatted, '-', '') AS external_account
    FROM hth_bea.hth_user_access_account g
    WHERE g.object_status = 'A'
      AND STANDARD_HASH(g.close_id, 'SHA256') =
          HEXTORAW('9e17742946a2ec2189ad80e86739bc365f7ccd43f5c49125a75587b1ea8a2127')
), client_party AS (
    SELECT DISTINCT m.party_id
    FROM hth_bea.hth_management m
    WHERE m.hth_status = 'ENABLE' AND m.object_status = 'A'
      AND STANDARD_HASH(m.uam_client_id, 'SHA256') =
          HEXTORAW('c20208037d863540c3527da3d19e1940d6e0351db3b380116695a1a935f413f5')
), login_party AS (
    SELECT party_id, 'UAM_CLIENT_ID' AS party_source FROM client_party
    UNION ALL
    -- If the UAM client was rotated, show the same operator's enabled party for review.
    SELECT DISTINCT m.party_id, 'CLOSE_ID_ONLY' AS party_source
    FROM hth_bea.hth_management m
    JOIN test_grants g ON g.party_id = m.party_id
    WHERE m.hth_status = 'ENABLE' AND m.object_status = 'A'
      AND NOT EXISTS (SELECT 1 FROM client_party)
), operator_accounts AS (
    SELECT g.party_id, g.external_account,
           MAX(CASE WHEN u.api_master_id IS NOT NULL THEN 'Y' ELSE 'N' END) AS inquiry_grant
    FROM login_party p
    JOIN test_grants g ON g.party_id = p.party_id
    LEFT JOIN hth_bea.hth_user_access_account_api ag
      ON ag.hth_user_access_account_id = g.id AND ag.object_status = 'A'
    LEFT JOIN hth_bea.hth_api_uri u
      ON u.api_master_id = ag.api_master_id AND u.object_status = 'A'
     AND LTRIM(u.api_uri, '/') IN ('account/v1/transaction-inquiry', 'hth/api/account/v1/transaction-inquiry')
    GROUP BY g.party_id, g.external_account
), mapped AS (
    SELECT DISTINCT o.party_id, o.external_account,
           SUBSTR(a.account_number, 1, INSTR(a.account_number, '~') - 1) AS internal_id,
           CASE WHEN a.parent_party_id = o.party_id THEN 1 ELSE 2 END AS map_priority
    FROM operator_accounts o
    JOIN digx_pi_party_accounts a
      ON (a.parent_party_id = o.party_id OR a.partyid = o.party_id)
     AND REPLACE(a.account_number_formatted, '-', '') = o.external_account
    JOIN digx_cz_product_details p
      ON p.product_code = a.product_code AND p.account_type_mapping = a.account_type
    WHERE a.account_type = 'CSA' AND a.status <> 'CLOSED'
      AND a.product_code <> '6800' AND INSTR(a.account_number, '~') > 1
), members AS (
    -- Prefer the current mapper. Never add legacy rows to a parent-based group.
    SELECT party_id, external_account, internal_id, map_priority
    FROM (SELECT m.*, MIN(map_priority) OVER (PARTITION BY party_id, external_account) AS best_map
          FROM mapped m)
    WHERE map_priority = best_map
), membership AS (
    SELECT party_id, external_account, COUNT(*) AS mapped_children,
           CASE MIN(map_priority) WHEN 1 THEN 'PARENT_PARTY_ID' ELSE 'PARTYID_FALLBACK' END AS mapping_source
    FROM members
    GROUP BY party_id, external_account
), daily AS (
    SELECT m.party_id, m.external_account, m.internal_id, TRUNC(h.txn_date) AS txn_day, COUNT(*) AS n
    FROM members m
    JOIN digx_cz_batch_acct_hist_casa h ON h.txn_acc_no = m.internal_id
    CROSS JOIN business_clock b
    WHERE h.txn_date >= ADD_MONTHS(b.business_day, -24)
      AND h.txn_date < b.business_day - 1
    GROUP BY m.party_id, m.external_account, m.internal_id, TRUNC(h.txn_date)
), windows_by_account AS (
    -- A rolling window prevents a month boundary from splitting a usable dataset.
    SELECT e.party_id, e.external_account, MIN(d.txn_day) AS first_day, e.txn_day AS last_day,
           COUNT(DISTINCT d.internal_id) AS children_with_txns, SUM(d.n) AS txn_count
    FROM (SELECT DISTINCT party_id, external_account, txn_day FROM daily) e
    JOIN daily d ON d.party_id = e.party_id AND d.external_account = e.external_account
                AND d.txn_day BETWEEN e.txn_day - 59 AND e.txn_day
    GROUP BY e.party_id, e.external_account, e.txn_day
), ranked AS (
    SELECT w.*, ROW_NUMBER() OVER (
        PARTITION BY party_id, external_account
        ORDER BY CASE WHEN txn_count >= 3 AND children_with_txns >= 2 THEN 1
                      WHEN txn_count >= 3 THEN 2 ELSE 3 END,
                 children_with_txns DESC, txn_count DESC, last_day DESC
    ) AS window_rank
    FROM windows_by_account w
), candidates AS (
    SELECT p.party_id, p.party_source, o.external_account, o.inquiry_grant, b.business_day, b.date_source,
           m.mapping_source, m.mapped_children, NVL(r.children_with_txns, 0) AS children_with_txns,
           NVL(r.txn_count, 0) AS txn_count, r.first_day, r.last_day
    FROM business_clock b
    LEFT JOIN login_party p ON 1 = 1
    LEFT JOIN operator_accounts o ON o.party_id = p.party_id
    LEFT JOIN membership m ON m.party_id = o.party_id AND m.external_account = o.external_account
    LEFT JOIN ranked r ON r.party_id = o.party_id AND r.external_account = o.external_account
                      AND r.window_rank = 1
)
SELECT party_id, external_account,
       CASE WHEN party_id IS NULL THEN 'NO_ENABLED_CLIENT'
            WHEN party_source = 'CLOSE_ID_ONLY' THEN 'CHECK_CLIENT_MAPPING'
            WHEN external_account IS NULL THEN 'NO_ACTIVE_ACCOUNT_GRANT'
            WHEN business_day IS NULL THEN 'CHECK_HOST_DATE'
            WHEN mapped_children IS NULL THEN 'NO_CSA_MAPPING'
            WHEN txn_count = 0 THEN 'NO_BATCH_HISTORY'
            WHEN inquiry_grant <> 'Y' THEN 'CHECK_INQUIRY_GRANT'
            WHEN mapping_source = 'PARTYID_FALLBACK' THEN 'CHECK_DEPLOYED_MAPPER'
            WHEN txn_count <= 2 THEN 'FIRST_PAGE_ONLY'
            WHEN mapped_children > 1 AND children_with_txns = 1 THEN 'ONE_CHILD_WITH_TXNS'
            ELSE 'PAGING_CANDIDATE' END AS test_status,
       mapped_children, children_with_txns, txn_count,
       TO_CHAR(first_day, 'YYYY-MM-DD') AS from_date, TO_CHAR(last_day, 'YYYY-MM-DD') AS to_date,
       2 AS page_size, CEIL(txn_count / 2) AS estimated_pages, inquiry_grant,
       TO_CHAR(business_day, 'YYYY-MM-DD') AS business_date, date_source, mapping_source, party_source,
       CASE WHEN txn_count > 0 AND inquiry_grant = 'Y' AND party_source = 'UAM_CLIENT_ID' THEN
           JSON_OBJECT('accountNumber' VALUE external_account,
                       'fromDate' VALUE TO_CHAR(first_day, 'YYYY-MM-DD'),
                       'toDate' VALUE TO_CHAR(last_day, 'YYYY-MM-DD'),
                       'pageSize' VALUE 2)
       END AS first_page_body
FROM candidates
ORDER BY CASE WHEN inquiry_grant = 'Y' AND txn_count >= 3 THEN 1 WHEN txn_count > 0 THEN 2 ELSE 3 END,
         CASE WHEN mapped_children IN (1, 2, 5, 10, 20) THEN 0 ELSE 1 END,
         mapped_children, children_with_txns DESC, txn_count DESC, external_account;

/*
Optional reconciliation projection for the same WITH clause, in place of the final SELECT.
The default query above needs no edits. Counts are candidates until checked against BG3
currency selection and the deployed mapper. A single mapping alone cannot prove non-AIO.
SELECT c.party_id, c.external_account,
       DENSE_RANK() OVER (PARTITION BY c.party_id, c.external_account ORDER BY m.internal_id) AS child_label,
       TO_CHAR(h.txn_date, 'YYYY-MM-DD') AS txn_day, LPAD(h.txn_time, 6, '0') AS txn_time,
       h.alnova_txn_ref_no, h.curr_code, h.cd_txn_ind, h.txn_amt
FROM candidates c
JOIN members m ON m.party_id = c.party_id AND m.external_account = c.external_account
JOIN digx_cz_batch_acct_hist_casa h ON h.txn_acc_no = m.internal_id
WHERE c.party_source = 'UAM_CLIENT_ID' AND c.inquiry_grant = 'Y'
  AND h.txn_date >= c.first_day AND h.txn_date < c.last_day + 1
ORDER BY c.external_account, h.txn_date DESC, LPAD(h.txn_time, 6, '0') DESC,
         m.internal_id, h.alnova_txn_ref_no DESC
*/
