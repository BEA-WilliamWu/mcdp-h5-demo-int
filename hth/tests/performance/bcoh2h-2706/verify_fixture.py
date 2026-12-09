"""Run the real JMX against synthetic loopback data and reconcile its report with JTL."""
import argparse
import csv
from collections import Counter
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import math
import os
from pathlib import Path
import subprocess
import tempfile
from threading import Thread


PLAN = Path(__file__).with_name("BCOH2H-2706.jmx").resolve()
GROUPS = ["SINGLE", "AIO-2", "AIO-5", "AIO-10", "AIO-20"]
ACCOUNTS = {f"{i:015d}": g for i, g in enumerate(GROUPS, start=1)}


class Fixture(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def respond(self, status, data):
        payload = json.dumps(data).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        account = request["accountNumber"]
        group = ACCOUNTS[account]
        if "cursor" not in request:
            self.server.journeys[group] += 1
            page = 1
        else:
            page = self.server.page[group] + 1
            if request["cursor"] != self.server.continuations[group]:
                self.server.violations.append(f"{group} cursor changed on page {page}")
                self.respond(400, {})
                return
        self.server.page[group] = page
        journey = self.server.journeys[group]
        faults = self.server.faults
        if faults and journey == 2:
            if (group, page) == ("AIO-2", 1):
                self.respond(503, {})
                return
            if (group, page) == ("AIO-5", 2):
                self.respond(200, {"responseCode": "999"})
                return
        more = page < 3
        if faults and group == "AIO-10" and journey == 2:
            more = False  # Premature end: fewer rows than independently expected.
        if faults and group == "AIO-20" and journey == 2:
            more = True  # Never-ending traversal, stopped by the max_pages guard.
        tokens = {"SINGLE": {"positions": [page, 0], "more": True},
                  "AIO-2": "opaque/ +==客户." + str(page), "AIO-5": [0, {"p": page}],
                  "AIO-10": 0, "AIO-20": "stable handle"}
        token = tokens[group] if more else None
        self.server.continuations[group] = token
        self.respond(200, {"responseCode": "000", "accountNumber": account, "pagination": {
            "hasMoreData": more, "nextCursor": token, "pageSize": 1,
            "transactions": [{"date": "2042-01-13", "time": f"10:00:0{6-page}"}]}})


def run(jmeter, root, faults):
    with HTTPServer(("127.0.0.1", 0), Fixture) as server:
        server.faults = faults
        server.journeys, server.page = Counter(), {}
        server.continuations, server.violations = {}, []
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        args = {"scenario": "ALL", "base_url": f"http://127.0.0.1:{server.server_port}",
                "from_date": "2042-01-13", "to_date": "2042-01-13", "page_size": 1,
                "warmup_journeys": 1, "measured_journeys": 2, "max_pages": 3,
                "results_dir": root, "token_source": "env", "auth_mode": "token",
                "jmeterengine.nongui.port": 0}
        for account, group in ACCOUNTS.items():
            key = group.lower().replace("-", "_")
            args[key + "_account"] = account
            args[key + "_expected"] = 3
        try:
            subprocess.run([jmeter, "-n", "-t", str(PLAN), "-j", str(root/"jmeter.log"),
                            "-l", str(root/"pages.jtl"), *(f"-J{k}={v}" for k, v in args.items())],
                           env={**os.environ, "HTH_TOKEN": "fixture"}, cwd=root, check=True, timeout=120)
        finally:
            server.shutdown()
            thread.join()
        assert not server.violations, server.violations
        assert server.journeys == dict.fromkeys(GROUPS, 3), server.journeys
    with (root/"pages.jtl").open(newline="") as source:
        pages = list(csv.DictReader(source))
    with next(root.glob("run-*/page-metrics.csv")).open(newline="") as source:
        metrics = list(csv.DictReader(source))
    assert len(metrics) == 10
    labels = {g + " " + p for g in GROUPS for p in ("First", "Subsequent")}
    assert {p["label"] for p in pages} == labels, {p["label"] for p in pages}
    assert {(r["group"] + " " + r["page_class"]) for r in metrics} == labels
    for row in metrics:
        group, phase = row["group"], row["page_class"]
        samples = [p for p in pages if p["label"] == group + " " + phase]
        elapsed = sorted(int(p["elapsed"]) for p in samples if p["success"] == "true")
        attempted = 2 if phase == "First" else 4
        if faults and phase == "Subsequent":
            attempted -= {"AIO-2": 2, "AIO-5": 1, "AIO-10": 2}.get(group, 0)
        expected_errors = int(faults and (group, phase) in {
            ("AIO-2", "First"), ("AIO-5", "Subsequent"), ("AIO-10", "First"), ("AIO-20", "Subsequent")})
        assert int(row["requests"]) == len(samples) == attempted, row
        assert int(row["successes"]) == len(elapsed) == attempted - expected_errors, row
        assert int(row["errors"]) == expected_errors, row
        assert float(row["error_rate_pct"]) == round(100 * expected_errors / attempted, 2), row
        assert int(row["p95_success_ms"]) == elapsed[math.ceil(.95 * len(elapsed))-1], row
    print(f"Verified {len(metrics)} metric rows and {len(pages)} measured requests (faults={faults})", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--jmeter", required=True, help="Path to the JMeter launcher")
    parsed = parser.parse_args()
    for inject_faults in (False, True):
        with tempfile.TemporaryDirectory(prefix="bcoh2h2706-") as directory:
            run(parsed.jmeter, Path(directory), inject_faults)
