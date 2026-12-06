#!/usr/bin/env python3
"""Run three independent silent sessions against each edition and record the results."""
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[2]
work = root / ".work"
reports = root / "verification"
temp = work / "qa-tmp"
temp.mkdir(parents=True, exist_ok=True)
reports.mkdir(exist_ok=True)
environment = dict(os.environ, DUO_SILENT="1", TMPDIR=str(temp))
rounds = []
for number in range(1, 4):
    results = {}
    for edition in ("boxhead", "fombies"):
        with (work / f"audit-{number}-{edition}.log").open("w") as log:
            subprocess.run(["node", f"scripts/qa/{edition}.cjs"], cwd=root,
                           env=environment, stdout=log, stderr=subprocess.STDOUT, check=True)
        report = json.loads((reports / f"{edition}.json").read_text())
        session = report["before"] if edition == "boxhead" else report["start"]
        assert report["errors"] == [] and report.get("loads", report.get("loadCount")) == 1
        results[edition] = dict(token=session["token"], loads=1, errors=[],
                                stages=report["stagesChecked"])
    run = subprocess.run([root / ".build/release/duo-zombie-heroes", "audit"],
                         cwd=root, env=environment, text=True, capture_output=True, check=True)
    report = json.loads(run.stdout)
    assert report["native"]["finalState"] == "rescued" and report["native"]["bothFired"]
    for edition in ("boxhead", "fombies"):
        assert report[edition]["errors"] == [] and report[edition]["loads"] == 1
    (reports / "native.json").write_text(run.stdout)
    results["native"] = report["native"]
    results["webkit"] = {e: report[e]["loads"] for e in ("boxhead", "fombies")}
    rounds.append(dict(round=number, completedUTC=datetime.now(timezone.utc).isoformat(), results=results))
    print(f"Round {number} passed", flush=True)
for edition in ("boxhead", "fombies"):
    assert len({r["results"][edition]["token"] for r in rounds}) == len(rounds)
(reports / "rounds.json").write_text(json.dumps(rounds, indent=2) + "\n")
