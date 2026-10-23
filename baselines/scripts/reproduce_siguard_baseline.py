#!/usr/bin/env python3
"""Run SIGUARD across a real corpus and compare its findings with DomAudit's R1-R8.

Usage:
    baselines/venvs/solc/bin/python baselines/scripts/reproduce_siguard_baseline.py \
        [corpus_dir] [max_files]

Requires baselines/venvs/siguard (`pip install -e baselines/tools/Siguard`, see setup.sh) and
baselines/venvs/solc for the solc-version probing (kept in a SEPARATE venv from siguard/mythril
-- installing mythril alongside solc-select in one venv corrupts solc-select's pycryptodome
dependency; see README "Gotchas").

Two bugs to avoid when re-running this (both already fixed here, kept as comments as a warning):
  1. Pass ABSOLUTE file paths to `sigu analyze` -- it is invoked with cwd=Siguard's own
     directory, so a relative corpus path resolves against the wrong directory and silently
     logs a "file not found" [ERROR] that looks like a normal run unless you check for "[ERROR]".
  2. Detect "[ERROR]"/"fatal error" in stdout+stderr as failure, not just Python tracebacks --
     SIGUARD's own CLI logs errors through its logger, not a raw traceback.

Findings (2026-09-29, N=200, data/ground_truth/domaudit/precision_sample_200): 170/200 (85%)
did not compile with the 10-version solc shortlist, 21/200 (10.5%) compiled but timed out
(45s budget), 9/200 (4.5%) completed -- 0 real issues found, including on 7 files DomAudit
had flagged. SIGUARD's own `UnseparatedSigningDomain` module (SWC-003) never fired in any run,
including on a synthetic "raw ecrecover, no domain separator" test and a trivial unprotected
`selfdestruct()` sanity check -- see baselines/examples/.
"""
import json
import subprocess
import os
import sys
import time
from pathlib import Path
from typing import Optional

sys.path.insert(0, str(Path(__file__).resolve().parent))
from baseline_config import (PROJECT_ROOT, RESULTS_DIR, SIGUARD_DIR, SIGUARD_PYTHON, SIGUARD_SCRIPT,
                             SOLC_BIN_DIR, SOLC_CANDIDATES, SOLC_SELECT, DEFAULT_DOMAUDIT_CORPUS)

sys.path.insert(0, str(PROJECT_ROOT))
from ercaudit.domaudit.analyzer import analyze_domain_separator_construction  # noqa: E402
from ercaudit.domaudit.rules import paper_rules  # noqa: E402


def _solc_env() -> dict:
    """Ensure the plain `solc` subprocess call resolves to solc-select's shim, regardless of
    the caller's own PATH (this bit us once already -- see README "Gotchas")."""
    env = os.environ.copy()
    env["PATH"] = f"{SOLC_BIN_DIR}{os.pathsep}{env.get('PATH', '')}"
    return env


def pick_solc(file_path: Path, tried_cache: dict) -> Optional[str]:
    for v in SOLC_CANDIDATES:
        if v not in tried_cache:
            subprocess.run([str(SOLC_SELECT), "install", v], capture_output=True, text=True)
            tried_cache[v] = True
        subprocess.run([str(SOLC_SELECT), "use", v], capture_output=True, text=True)
        probe = subprocess.run(["solc", "--bin", str(file_path)], capture_output=True, text=True, timeout=30,
                               env=_solc_env())
        if probe.returncode == 0:
            return v
    return None


def run_siguard(file_path: Path, solc_version: str, timeout: int = 45) -> dict:
    subprocess.run([str(SOLC_SELECT), "use", solc_version], capture_output=True, text=True)
    abs_path = str(file_path.resolve())  # see docstring gotcha #1
    try:
        proc = subprocess.run(
            [str(SIGUARD_PYTHON), str(SIGUARD_SCRIPT), "analyze", abs_path,
             "--solv", solc_version, "--execution-timeout", "30", "-t", "2"],
            capture_output=True, text=True, timeout=timeout, cwd=str(SIGUARD_DIR),
        )
    except subprocess.TimeoutExpired:
        return {"status": "timeout"}
    out = proc.stdout + proc.stderr
    if "No issues were detected" in out:
        return {"status": "ok", "issues": 0}
    if "Traceback" in out or "[ERROR]" in out or "fatal error" in out.lower() or proc.returncode != 0:
        return {"status": "error", "tail": out[-400:]}  # see docstring gotcha #2
    return {"status": "ok", "issues": 1, "raw_tail": out[-800:]}


def main():
    corpus_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_DOMAUDIT_CORPUS
    limit = int(sys.argv[2]) if len(sys.argv) > 2 else None
    files = sorted(corpus_dir.rglob("*.sol"))
    if limit:
        files = files[:limit]

    tried_cache = {}
    report = []
    t0 = time.time()
    for i, f in enumerate(files, 1):
        dom = analyze_domain_separator_construction(f.read_text(encoding="utf-8", errors="ignore"))
        dom_rules = paper_rules(dom)
        entry = {"file": f.name, "domaudit_rules": dom_rules}

        solc_v = pick_solc(f, tried_cache)
        if not solc_v:
            entry["siguard"] = {"status": "no_compiling_solc_version_found"}
        else:
            entry["solc_version"] = solc_v
            entry["siguard"] = run_siguard(f, solc_v)
        report.append(entry)
        print(f"[{i}/{len(files)}] {f.name[:55]:55s} dom={dom_rules} siguard={entry['siguard'].get('status')} "
              f"issues={entry['siguard'].get('issues')}", flush=True)

    elapsed = time.time() - t0
    out_path = RESULTS_DIR / "siguard_vs_domaudit.json"
    json.dump({"elapsed_s": elapsed, "files": len(files), "report": report}, open(out_path, "w"), indent=2)
    print(f"\ndone in {elapsed:.1f}s, wrote {out_path}")


if __name__ == "__main__":
    main()
