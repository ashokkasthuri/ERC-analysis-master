#!/usr/bin/env python3
"""Run Slither across a real corpus and compare its findings with DomAudit's R1-R8.

Per file: detect a pragma-compatible solc version from a shortlist (fast `solc --bin` probe
before the slower slither pass), run slither with a timeout, categorize its detector output,
and cross-reference against DomAudit's own analyzer result for the same file.

Usage:
    baselines/venvs/solc/bin/python baselines/scripts/reproduce_slither_baseline.py \
        [corpus_dir] [max_files]

Requires: `pip install slither-analyzer` inside baselines/venvs/solc (see baselines/setup.sh).
Findings (2026-09-28, N=200, data/ground_truth/domaudit/precision_sample_200): 30/200 (15%)
compiled; 0 files triggered `domain-separator-collision` or `arbitrary-send-erc20-permit`
(Slither's only two signature/domain-adjacent detectors of 99 total).
"""
import json
import subprocess
import os
import sys
import time
from pathlib import Path
from typing import Optional

sys.path.insert(0, str(Path(__file__).resolve().parent))
from baseline_config import PROJECT_ROOT, RESULTS_DIR, SOLC_BIN_DIR, SOLC_CANDIDATES, SOLC_SELECT, DEFAULT_DOMAUDIT_CORPUS

sys.path.insert(0, str(PROJECT_ROOT))
from ercaudit.domaudit.analyzer import analyze_domain_separator_construction  # noqa: E402
from ercaudit.domaudit.rules import paper_rules  # noqa: E402

# Slither detectors even tangentially related to signatures/domains (from --list-detectors,
# slither-analyzer 0.11.4). Neither actually checks chain/verifier/freshness/salt binding.
RELATED_DETECTORS = {"domain-separator-collision", "arbitrary-send-erc20-permit"}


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


def run_slither(file_path: Path, solc_version: str, timeout: int = 90) -> dict:
    subprocess.run([str(SOLC_SELECT), "use", solc_version], capture_output=True, text=True)
    out_json = file_path.with_suffix(".slither.json")
    try:
        subprocess.run([str(SOLC_BIN_DIR / "slither"), str(file_path), "--json", str(out_json)],
                        capture_output=True, text=True, timeout=timeout, env=_solc_env())
    except subprocess.TimeoutExpired:
        return {"status": "timeout"}
    if not out_json.exists():
        return {"status": "no_output"}
    try:
        data = json.loads(out_json.read_text())
    except json.JSONDecodeError:
        return {"status": "bad_json"}
    finally:
        out_json.unlink(missing_ok=True)
    results = data.get("results", {}).get("detectors", [])
    checks = sorted({r.get("check") for r in results})
    return {"status": "ok", "num_findings": len(results), "checks": checks,
            "related_hits": sorted(set(checks) & RELATED_DETECTORS)}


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
            entry["slither"] = {"status": "no_compiling_solc_version_found"}
        else:
            entry["solc_version"] = solc_v
            entry["slither"] = run_slither(f, solc_v)
        report.append(entry)
        print(f"[{i}/{len(files)}] {f.name[:60]:60s} dom={dom_rules} "
              f"slither={entry['slither'].get('status')} "
              f"related={entry['slither'].get('related_hits', [])}", flush=True)

    elapsed = time.time() - t0
    out_path = RESULTS_DIR / "slither_vs_domaudit.json"
    json.dump({"elapsed_s": elapsed, "files": len(files), "report": report}, open(out_path, "w"), indent=2)
    print(f"\ndone in {elapsed:.1f}s, wrote {out_path}")


if __name__ == "__main__":
    main()
