# BCOH2H-2436 · Transaction history inquiry performance for high-volume CASA accounts

3 December 2026 · `POST /hth/api/account/v1/transaction-inquiry` · [中文版](BCOH2H-2436-Spike-Report.md)

**S2–S6 passed locally. S1 partially passed.** The local service retrieved all **255 transactions** for the latest two days and all **407 transactions** for the five-day range. At both five and ten concurrent users, every user retrieved all 255 transactions. Single-day queries exposed a date-boundary defect. In UAT, a standard client stopped after 50 transactions in a five-day range containing 220 observable transactions. Production capacity remains unverified.

## Results against the story

The table reports local JMeter runs against service revision `dd5bdf9`, with the host business date fixed at **13 January 2042**. Test doubles supplied BG3, historical database and other external dependencies. A known synthetic dataset supplied the expected counts and transaction IDs.

| Scenario | Local result | Evidence |
| --- | --- | --- |
| S1 · One day with over 100 transactions | **Partial pass** | The 10 January query retrieved all 116 transactions in 3 pages. Separate queries for 12 and 13 January each included transactions from the adjacent date. Page 3 of the 13 January query included 18 transactions dated 12 January. |
| S2 · Latest two days with over 200 transactions combined | **Pass** | There were 123 transactions on 12 January and 132 on 13 January. Both days exceeded 100. The combined query returned all 255 expected transaction IDs in 6 pages. |
| S3 · Maximum supported page size | **Pass** | With a requested page size of 50, the first 8 pages each contained 50 transactions. The final page contained 7. |
| S4 · All pages in a five-day range | **Pass** | The 9–13 January query took 9 pages at size 50 and 24 pages at size 17. Both runs returned the same 407 expected transaction IDs. |
| S5 · Five concurrent users | **Pass** | Each of 5 users retrieved 255 transactions in 6 pages. All 30 page requests succeeded. |
| S6 · Ten concurrent users | **Pass** | Each of 10 users retrieved 255 transactions in 6 pages. All 60 page requests succeeded. |

The Statistics table counts page requests. S2 used 6 requests for 255 transactions and S3 used 9 for 407. The two S1 failures are the single-day date checks.

![Local JMeter page request statistics for S1–S6](assets/bcoh2h-2436-jan13/local-s1-s6-jmeter.png)

## Pagination completeness and response time in UAT

The retest used **13 January 2042 as the reference date for queries**. The shared UAT host date, deployed revision and source-ledger totals still require confirmation. The 12–13 January window contained 67 observable transactions, below the S2 volume requirement. The 9–13 January window contained 220 observable transactions, with 153 on 9 January and 67 on 13 January.

**The pagination failure was reproducible.** At page sizes 50 and 2, a standard client retrieved only 50 and 2 transactions respectively for the five-day range. In both cases the API returned `hasMoreData=false` and `nextCursor=null`. A diagnostic client supplied its own continuation cursors and retrieved the same 220 transactions at page sizes 50 and 25. An earlier UAT control for 3–7 March showed the same behaviour. Page size 50 returned 5 transactions, while page size 2 stopped after 2.

| Client and transactions retrieved per user | Users | Page requests | Page P95 | Throughput (req/s) | Elapsed inquiry P95 | Failed requests |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Standard · stopped early at 50 | 5 | 5 | 1,138 ms | 4.39 | 1.225 s | 0/5 |
| Standard · stopped early at 50 | 10 | 10 | 1,340 ms | 7.46 | 1.432 s | 0/10 |
| Diagnostic · retrieved 220 | 5 | 25 | 1,206.80 ms | 5.96 | 4.285 s | 0/25 |
| Diagnostic · retrieved 220 | 10 | 50 | 1,394.15 ms | 9.84 | 5.171 s | 0/50 |

The standard client queried 12–13 January and the diagnostic client queried 9–13 January. Each group used one test account. Users started together and each ran one measured inquiry without a warm-up. Failures in the table count page requests. A separate completeness check detected the early stop. With diagnostic continuation, P95 for retrieving all 220 transactions rose from **4.285 seconds** at five users to **5.171 seconds** at ten. The story defines no numerical response-time or throughput threshold.

The dashboard below covers the UAT diagnostic client, which supplied its own cursors for S1, S4, S5 and S6. The [standard UAT client dashboard for S1–S6](assets/bcoh2h-2436-jan13/standard-jmeter.png) includes S2 and S3.

![Native JMeter report for diagnostic five-day page requests in UAT](assets/bcoh2h-2436-jan13/diagnostic-jmeter.png)

## Checks before production sign-off

1. **Cursor and date handling.** The pagination fix is in local revision `5411eda`. Confirm the deployed UAT revision and business date, repeat S4 with both page sizes using a standard client, and verify that separate queries for today and yesterday return only the requested date.
2. **Data completeness.** Agree the latest two dates with the business team. Prepare one UAT CASA account with over 100 transactions on each date and reconcile the five-day total and cutoff against the source ledger. Each concurrent user should retrieve all expected transaction IDs.
3. **Sustained load and backend timings.** Once full retrieval works, run a sustained workload and correlate request IDs with BG3 calls, SQL timings, CPU, memory and connection-pool waits. The current client timings include the proxy and gateway. Backend bottlenecks remain unconfirmed.

[Download the test evidence, including local and UAT JMeter samples, native dashboards and run settings](assets/bcoh2h-2436-jan13/BCOH2H-2436-Jan13-Evidence.zip)
