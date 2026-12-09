# BCOH2H-2706 Spike Design and Test Plan for AIO Transaction History

**Status — Draft for review.** An Aggregate Account (AIO) represents several underlying accounts. Alnova requires a separate history inquiry for each sub-account, while the client expects one list ordered by transaction time. This spike asks two questions. Can a client page through that list without losing or repeating transactions? How much latency does each additional group of sub-accounts introduce on the first page and on later pages? [BCOH2H-2706](https://lapxdo13p.intranet.hkbea.com/browse/BCOH2H-2706)

## OBJ1 — Proposed multi-cursor pagination

The story calls the multi-cursor approach **Option 2**. The flow below is a proposal for review. The cursor format, state storage and other decisions listed below still need confirmation against the referenced design. [AIO Account Cursor](https://lapxdo14p.intranet.hkbea.com/display/~LEDP197/AIO+Account+Cursor)

| Step | Client | Inquiry service |
|---|---|---|
| 1. Open the inquiry | Send the AIO account, date range, applicable filters and page size. Omit `cursor`. | Resolve the eligible sub-accounts. Read each separately and obtain its newest candidate transaction or establish that it is empty. |
| 2. Build the first page | Receive one consolidated list. | Compare the newest available row from each sub-account. Emit the newest overall, then advance that sub-account. Repeat until the page is full or all sources are exhausted. Use a stable tie-breaker for equal transaction times. |
| 3. Issue a continuation | If `hasMoreData=true`, retain the returned `nextCursor`. | Preserve each sub-account's progress, including rows fetched but not yet returned. Return a continuation when at least one row remains. A full page alone does not establish that another row exists. |
| 4. Retrieve later pages | Repeat the same query, passing the previous response's `nextCursor` unchanged as `cursor`. | Restore the individual positions and any pending rows. Resume the merge, fetching more from a sub-account as needed. Each new page starts immediately after the last emitted row in the consolidated order. |
| 5. Finish | Stop when `hasMoreData=false`. | Finish when all sub-accounts are exhausted and no pending rows remain. The proposed terminal response has `nextCursor=null`. |

### Worked example at a page boundary

For a page size of **3**, sub-account A has A1 at 10:05, A2 at 10:03 and A3 at 10:01. Sub-account B has B1 at 10:04 and B2 at 10:02. All five transactions fall on the same day.

| Request | Rows in response order | What the continuation must preserve |
|---|---|---|
| First page, no cursor | A1, B1, A2 | Two A rows and one B row have been delivered. B2 and A3 are still due, even if the service already fetched them. |
| Second page, using the returned cursor | B2, A3 | Both sources are exhausted. Returning five distinct rows over the two pages completes the inquiry. |

### Option 2 decisions awaiting confirmation

| Open decision | Proposed treatment or question for review |
|---|---|
| Client cursor and backend state | Treat the response cursor as opaque to the client. Confirm whether it references server-side state or carries protected state itself. Identify where the query identity, eligible sub-accounts, each source's resume position and exhaustion status live. |
| Rows read ahead | If the backend saves a source cursor after a batch read, it must retain the unreturned rows as well. An alternative is to re-read from the last delivered position if the source supports exact resumption. Confirm which approach Option 2 uses and whether each source supplies a stable ordered stream. |
| Ordering and consistency | Confirm the ordering direction, precision and stable key for equal timestamps across accounts. Define whether new postings or changes in sub-account membership can affect an inquiry already in progress. The worked example assumes newest first and a fixed dataset. |
| Replay, expiry and failure | Confirm cursor lifetime, query and caller binding, replay behaviour, and recovery when one sub-account times out. Define how the client distinguishes a failed child lookup from a genuinely complete last page. |
| Supported scale and build | Confirm the supported maximum with the AIO owner and identify the build implementing Option 2. Jira gives 2, 5, 10 and 20 as examples. Record a run on an earlier implementation as a current-behaviour measurement. |

## OBJ2 — Performance test procedure

### Prepare comparable datasets

1. Select one ordinary account and four AIO accounts resolving to **2, 5, 10 and 20** eligible sub-accounts. Verify membership for the chosen caller and filters. Record how many children actually have transactions.
2. Choose a stable date window with interleaved transactions and at least three pages per group so both intermediate and terminal pages can be observed. Use the same page size, gateway, date window and applicable filters across groups. Match total transaction volumes as closely as practical and record the actual distribution.
3. Build an independent expected list from reconciled source records or verified individual sub-account extracts. Capture a stable transaction identity, source account and transaction timestamp. Confirm the identity used for reconciliation when a reference can repeat across accounts.
4. Record the environment, build, business date, data source path and test window. Record unavailable account sizes as **Not run** with a reason. If a fixture or prototype is used, identify it in the results.

### Run each account group

Run the five groups with **one client thread** to isolate sub-account count. Start every measured journey without a cursor and continue through its final page. Keep authentication, signing setup and warm-up samples outside the latency report. As a starting configuration, use 3 warm-up journeys and 30 measured journeys per group. Record actual samples and repeat counts, especially when interpreting P95.

| Account group | First-page step | Subsequent-page steps |
|---|---|---|
| Single account | Query the ordinary account without a cursor. Record first-page latency and compare its rows with the expected first slice. | Follow every continuation. Record page 2 through the terminal page and reconcile the full list. Use these samples as the subsequent-page baseline. |
| AIO with 2 children | Verify that two children resolve. Choose interleaved postings and check the merged first page against both sources. | Follow the returned cursor. Verify the first row on page 2 and all remaining rows against both sources, including a row fetched from a child but due on the next page. |
| AIO with 5 children | Verify five children resolve. Time the first page and check it against the sorted union of all five histories. | Follow every cursor. Include a child that runs out early and verify its final row appears exactly once while the other children continue. |
| AIO with 10 children | Verify ten children resolve. Time the first page and record how many contribute to that page. | Time each later page. Where timestamps tie at a boundary, check the agreed tie-breaker and reconcile the rows on both sides. |
| AIO with 20 children | Verify twenty children resolve. Record first-page latency, active child count and any downstream timeout. | Follow every cursor through the final page. Compare later-page latency with the baseline and verify that even a child with only one qualifying row is represented in the full result. |

For each journey, check transaction order within and across pages, exact agreement with the expected transaction identities and counts, cursor progress, and the terminal response. A timeout, a partial response or a prematurely terminated journey is a reportable outcome. Keep its error and trace reference even if a later retry succeeds.

**JMeter adaptation for execution.** The 2436 plan can supply login, signing and the page loop. Use separate sample labels for the account group and page class, such as `AIO-5 First` and `AIO-5 Subsequent`, and retain the page index. The existing checks assume a nine-digit cursor and compare dates only. Use the confirmed Option 2 cursor contract, full transaction timestamps and the independent expected list for this spike.

## Results templates

**Run record.** Environment and build ___ · Pagination design/version ___ · Business date and query window ___ · Page size and filters ___ · Threads ___ · Warm-up / measured journeys ___ · Gateway and timeout setting ___ · Dataset and JMeter evidence links ___.

### Page latency

Enter successful request latency in milliseconds. Count all measured requests, including failures, in **Requests**. **Errors** includes timeouts and failed assertions. **Timeouts** is the timeout subset. Compare each P95 with the single-account P95 for the same page class. Pool pages 2 to the terminal page under **Subsequent** and retain the page-level evidence so that page 2 or an unusually slow final page can be examined separately.

| Group | Page class | Requests | P50 ms | P95 ms | Errors / timeouts | P95 ÷ baseline |
|---|---|---:|---:|---:|---|---:|
| Single account | First | — | — | — | — | — |
| Single account | Subsequent | — | — | — | — | — |
| AIO-2 | First | — | — | — | — | — |
| AIO-2 | Subsequent | — | — | — | — | — |
| AIO-5 | First | — | — | — | — | — |
| AIO-5 | Subsequent | — | — | — | — | — |
| AIO-10 | First | — | — | — | — | — |
| AIO-10 | Subsequent | — | — | — | — | — |
| AIO-20 | First | — | — | — | — | — |
| AIO-20 | Subsequent | — | — | — | — | — |

### Completeness and supporting evidence

Use counts from one complete journey per group and record the number of successful journeys across all measured repetitions. Link the reconciliation output, JMeter results and available service traces. Useful server measurements include downstream call count and time per page, CPU, memory and cursor-state size or cache use.

| Group | Active / resolved accounts | Expected / returned rows | Missing / duplicate / out-of-order rows | Complete journeys / attempted | Evidence or limitation |
|---|---|---|---|---|---|
| Single account | — | — | — | — | — |
| AIO-2 | — | — | — | — | — |
| AIO-5 | — | — | — | — | — |
| AIO-10 | — | — | — | — | — |
| AIO-20 | — | — | — | — | — |

**Spike conclusion template.** On build ___, the largest reconciled AIO had ___ children. First-page P95 changed from ___ ms for one account to ___ ms at that scale. Subsequent-page P95 changed from ___ ms to ___ ms. The run recorded ___ timeouts in ___ requests. The traces showed ___. Remaining coverage gaps or Option 2 decisions are ___. Jira specifies no numerical latency threshold. Record any separately agreed target and its owner before rating performance against it.
