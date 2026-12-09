# BCOH2H-2706 AIO transaction history test plan

Run the single-account baseline and the 2-, 5-, 10- and 20-child AIO cases using Apache JMeter 5.6.3 and JDK 21. Each case uses one client thread. One journey starts without a cursor and follows the returned continuations to the final page.

## Run from the JMeter GUI

1. Copy the whole `bcoh2h-2706` folder, keeping `scripts/` beside `BCOH2H-2706.jmx`. Launch JMeter, choose **File → Open**, and select the JMX.
2. Open **User Defined Variables**. Set `scenario=SINGLE`, the gateway origin in `base_url`, the full inquiry path in `endpoint`, the ordinary test account in `single_account`, and `from_date` / `to_date` as `YYYY-MM-DD`. Set `account_type` and `currency` only when required for the dataset. Keep account numbers as text, including leading zeros.
3. Set `page_size` between 1 and 50. Choose a stable dataset with at least three pages. Enter an independently reconciled total in `single_expected` to detect missing or extra rows. A blank expected total permits an exploratory run. A terminal first page then leaves subsequent-page coverage empty.
4. Configure the same authentication as the working 2436 plan. For automatic login use `token_source=login`, the deployed `login_endpoint`, `client_id`, `login_close_id`, `login_audience`, `login_kid` and `private_key_file` (RSA PKCS#8 PEM). With the default `ES256`, set `login_assertion_key_file` to the assertion key. Set `login_salt` if required. For a registered `RS256` assertion using the gateway key, the same key file can serve both roles. For the signed gateway use `auth_mode=signed`. Set either signing path explicitly if it differs from the gateway-derived partner path. Use the existing `headers_file` for additional gateway headers. Start prompts for the logon password. Keys stay in local files.
5. Start with `warmup_journeys=0` and `measured_journeys=1`, then click **Start**. Open **Measured pages - Aggregate Report**. Verify that both **SINGLE First** and **SINGLE Subsequent** have samples and check their error counts.
6. For the full comparison, set `scenario=ALL` and fill the four AIO account fields below. Keep the date range, filters and page size comparable across groups. Set the number of journeys per group (the spike plan suggests 3 warm-up and 30 measured). Clear the previous GUI listener results before starting a new comparison.

| Selector | Account number field | Optional expected row count |
|---|---|---|
| SINGLE | `single_account` | `single_expected` |
| AIO-2 | `aio_2_account` | `aio_2_expected` |
| AIO-5 | `aio_5_account` | `aio_5_expected` |
| AIO-10 | `aio_10_account` | `aio_10_expected` |
| AIO-20 | `aio_20_account` | `aio_20_expected` |

For each AIO field, enter the **aggregate account number**. Confirm the number of eligible children for the caller and filters using the environment's membership data. The inquiry response cannot establish membership by itself. `ALL` runs the five rows in order, and each individual selector runs just that group.

## Page evidence and spike metrics

The plan writes **`results/run-*/page-metrics.csv`** on normal completion. Each run gets its own directory relative to the JMX unless `results_dir` is set to an absolute location. The JMeter log contains the exact output path. There are two rows per selected group.

| Column | Definition |
|---|---|
| `page_class` | `First` is the opening request of each measured journey. `Subsequent` pools page 2 through the terminal page. |
| `requests`, `successes`, `errors` | Actual measured HTTP samples. Transport, HTTP, business-response and pagination validation failures count against the page that received them. A failed journey stops fetching pages. The next journey starts from page 1. |
| `error_rate_pct` | 100 × failed samples / attempted samples in that row. Blank when there were no attempts. |
| `p95_success_ms` | Nearest-rank 95th percentile of JMeter HTTP elapsed milliseconds for successful samples in that row. Blank when there were no successes. |

Use the CSV for the spike report. The native Aggregate Report displays live counters and Error %, but its standard 95% Line includes elapsed times of failed samples. Login, warm-ups and control samplers are excluded from the measured page metrics. Raw per-page JTL evidence helps explain an outlier or failure. Check the JMeter log for setup errors if the run exits before the CSV is written.

The first request omits `cursor`. When `hasMoreData=true`, the next request sends the returned `nextCursor` as `cursor`, preserving its JSON value and type. The plan accepts reusable handles and uses `max_pages` to bound a stalled traversal. It checks page size, date range, descending transaction timestamps across page boundaries, requested currency and any configured expected total. Equal timestamps are allowed pending the Option 2 tie-breaker. Reconcile transaction identities against an independent list for a full missing/duplicate check.

## Run from Windows PowerShell

From the plan directory, copy `environment.example.properties` to `environment.local.properties` and fill in the same settings. CLI properties override the JMX variables. For unattended automatic login, supply `HTH_LOGIN_PASSWORD` in the process environment. An existing token can alternatively be supplied via `token_source=env` and `HTH_TOKEN`.

```powershell
$jmeter = 'C:/tools/apache-jmeter-5.6.3/bin/jmeter.bat'
$run = Get-Date -Format 'yyyyMMdd-HHmmss'
New-Item -ItemType Directory -Force results | Out-Null
& $jmeter -n -t BCOH2H-2706.jmx -q environment.local.properties -Jscenario=ALL -l "results/pages-$run.jtl" -j "results/jmeter-$run.log"
```

To repeat the loopback verification on macOS or Linux with Python 3, run `python3 verify_fixture.py --jmeter /path/to/apache-jmeter-5.6.3/bin/jmeter`. It exercises all five groups with synthetic data and recomputes every CSV metric from the real JMeter samples, including deliberately failed pages.
