# BCOH2H-2436 — Account Transaction History Inquiry performance assessment

**Decision: keep the high-volume assessment open.** On 3 December 2026, standalone Apache JMeter reached UAT and exercised all six Jira scenarios on the designated CASA account. The latest two dates returned one transaction combined. A separate five-day comparison reproduced an early end to pagination. A client can receive HTTP 200 and business code 000 while retrieving fewer transactions than the same query returns with a larger page size.

## Results against the story

Transaction dates below are in 2042. The working UAT business date supplied for the test was 8 March. Every JMeter query ended on or before 7 March. The story refers to both calendar and business days. This run used the two calendar dates immediately before 8 March. The UAT business calendar and source-ledger totals were unavailable.

| Scenario | UAT evidence | Assessment |
| --- | --- | --- |
| S1 · One day, over 100 transactions | For 6 March, Apifox and JMeter each returned 1 transaction. JMeter took 894 ms. A separate 7 March query returned 0. | Required daily volume unverified. |
| S2 · Latest two days, over 200 combined | The 6–7 March query returned 1 transaction dated 6 March, in 1,204 ms. The API signalled the end on page one. | The observed two-day workload falls below the required volume. |
| S3 · Maximum page size | With a requested page size of 50, the 7 January–7 March query returned exactly 50 in 923 ms. An earlier subrange exposed another 50 transactions on a date absent from that page. | Maximum-size response observed. The wide query stopped early. |
| S4 · Retrieve all pages for five days | For 3–7 March, page size 50 returned 5 rows twice. Page size 2 returned 2 rows twice. All four responses declared the first page final. | **Failed.** The smaller page setting left at least 3 observable rows unreachable by following the API contract. |
| S5 · Five concurrent users | Five overlapping inquiries, one row each. Page P95 **890 ms**, throughput **5.62 requests/s**, errors **0/5**. | Five-user burst executed on the available low-volume dataset. |
| S6 · Ten concurrent users | Ten overlapping inquiries, one row each. Page P95 **1,212 ms**, throughput **8.25 requests/s**, errors **0/10**. | Ten-user burst executed. Sustained high-volume capacity remains unmeasured. |

## Local test volumes

A separate JMeter run used synthetic transactions and the inquiry service at commit `dd5bdf9`, with the host date set to 13 January 2042.

| Scenario | Transactions retrieved |
| --- | --- |
| S1 · Single day, 10 January | 116 |
| S2 · Latest two days, 12–13 January | 255 (123 on 12 January and 132 on 13 January) |
| S3 · Maximum page size | 50 per full page |
| S4 · All pages, 9–13 January | 407 across 9 pages at page size 50 |
| S5 · Five concurrent users | 255 per user |
| S6 · Ten concurrent users | 255 per user |

The 10 January historical control returned all 116 expected transactions. The single-day checks for 12 and 13 January failed because they also returned transactions from the adjacent date.

## Pagination evidence

The S4 control and reduced-page runs used the same account, date range, token and optional filters. The client omitted the cursor on page one and was configured to follow each returned continuation. The four successful responses all returned `hasMoreData=false`.

| Page size | First observation | Repeat | Transaction dates returned per observation |
| ---: | --- | --- | --- |
| 50 | 5 rows in 758 ms | 5 rows in 764 ms | 6 March × 1, 3 March × 4 |
| 2 | 2 rows in 622 ms | 2 rows in 820 ms | 6 March × 1, 3 March × 1 |

A subsequent Apifox check omitted the `cursor` key entirely and requested two rows for 3–7 March. UAT again returned HTTP 200, business code `000`, `pagination.pageSize=2`, `hasMoreData=false` and `nextCursor=null`. Returning two rows was consistent with the requested limit. The missing continuation prevented the client from retrieving the other three rows observed in the control.

The S3 comparison also reached the 50-row limit. Every row in the 7 January–7 March response was dated 11 February or later. Narrowing the end date to 10 February returned 50 rows dated 6 February. Both calls reported a final page. The non-overlapping transaction dates establish a lower bound of 100 observable rows across the two responses, assuming a stable historical dataset during the roughly 95 seconds between calls. An independent ledger extract is still needed for the exact total.

## Performance interpretation

S5 and S6 used the same account, token, dates and page size. Each user made one measured inquiry with zero ramp-up and no warm-up. Request timestamps confirm that all five requests overlapped in S5 and all ten overlapped in S6. Increasing the burst from five to ten users raised the observed P95 by 322 ms. With five and ten samples, the reported P95 is the slowest sample in each burst. The story supplies no numeric latency or throughput target.

The dashboard covers **19 primary inquiry requests**. It excludes authentication, the initial authentication-format error, setup, journey-summary samples and diagnostic reruns. The two concurrency rates use their respective active request windows. The dashboard’s overall throughput spans gaps between scenarios. A green HTTP/page result records a successful request and page checks. S4 completeness was assessed by comparing the four responses above.

![Apache JMeter UAT dashboard for S1 through S6](assets/bcoh2h-2436/jmeter-uat-s1-s6.png)

## Follow-up before production sign-off

1. Investigate the premature final-page flag using the S4 request IDs and timestamps in the evidence bundle. After correction, repeat both page sizes on a stable source set. Both traversals should return the same transactions, and page size 2 should require at least three data pages for the five observed rows.
2. Obtain a source-reconciled CASA dataset with more than 100 transactions on each of the agreed latest two dates. Record its five-day totals and cutoff, then repeat the single-user and concurrent journeys. This permits separate measurement of first page, continuation pages and whole retrieval.
3. Correlate the recorded message IDs with UAT application traces, BG3 timings, SQL execution statistics and application CPU, memory and pool waits. The client measurements include the external proxy and gateway. They cannot locate a backend bottleneck. Repeat the concurrency measurements over a sustained interval once retrieval is complete.

[Detailed JMeter results and concurrency screenshot](BCOH2H-2436-JMeter-Results.md) · [UAT execution record](BCOH2H-2436-Execution-Record.md) · [Download the native HTML dashboard and test evidence](assets/bcoh2h-2436/jmeter-uat-dashboard.zip)
