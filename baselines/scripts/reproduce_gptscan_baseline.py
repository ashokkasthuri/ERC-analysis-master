#!/usr/bin/env python3
"""Run GPTScan (via gptscan_launcher.py) one file at a time over a stratified sample of the
DomAudit corpus, and compare its findings with DomAudit's R1-R8.

GPTScan's multi-file directory mode needs a real Hardhat/Truffle/Brownie project, which our
flattened Etherscan sources are not, so files are analysed individually.

Usage:
    baselines/venvs/solc/bin/python baselines/scripts/reproduce_gptscan_baseline.py \
        [corpus_dir] [per_class]

Gotcha (already fixed here): GPTScan's own output.json is `{"results": [...]}`, a dict --
`len(json.load(...))` on the dict itself always returns a small nonzero number (its key count),
which looks like "found something" even when "results" is empty. Read `.get("results", [])`.

Findings (2026-09-29, N=25, 5 per class C1-C5 of data/ground_truth/domaudit/precision_sample_200):
0/25 findings. GPTScan's rule catalog (baselines/tools/GPTScan/src/rules/*.yml) has exactly 10
templates -- Flashloan_*, FrontRun, Slippage, ApprovalNotClear, WrongOrder_*, etc. -- all DeFi
economic-logic patterns; none pre-filter-match anything related to signatures or domain
construction, so no candidate function is ever sent to the LLM (confirmed $0 API cost).
"""
import json
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from baseline_config import GPTSCAN_PYTHON, PROJECT_ROOT, RESULTS_DIR, DEFAULT_DOMAUDIT_CORPUS

sys.path.insert(0, str(PROJECT_ROOT))
from ercaudit.domaudit.analyzer import analyze_domain_separator_construction  # noqa: E402
from ercaudit.domaudit.rules import paper_rules  # noqa: E402

LAUNCHER = Path(__file__).resolve().parent / "gptscan_launcher.py"
PER_FILE_OUT_DIR = RESULTS_DIR / "gptscan_per_file"


def run_one(file_path: Path, out_json: Path, timeout: int = 90) -> dict:
    try:
        proc = subprocess.run(
            [str(GPTSCAN_PYTHON), str(LAUNCHER), "-s", str(file_path.resolve()), "-o", str(out_json)],
            capture_output=True, text=True, timeout=timeout,
        )
    except subprocess.TimeoutExpired:
        return {"status": "timeout", "findings": 0}
    findings = 0
    if out_json.exists():
        try:
            data = json.loads(out_json.read_text())
            findings = len(data.get("results", [])) if isinstance(data, dict) else 0
        except json.JSONDecodeError:
            pass
    return {"status": "ok" if proc.returncode == 0 else "error", "findings": findings,
            "tail": (proc.stdout + proc.stderr)[-300:] if proc.returncode != 0 else None}


def main():
    corpus_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_DOMAUDIT_CORPUS
    per_class = int(sys.argv[2]) if len(sys.argv) > 2 else 5
    PER_FILE_OUT_DIR.mkdir(parents=True, exist_ok=True)

    report = []
    for cls_dir in sorted(corpus_dir.glob("C*")):
        files = sorted(cls_dir.rglob("*.sol"))[:per_class]
        for f in files:
            dom = analyze_domain_separator_construction(f.read_text(encoding="utf-8", errors="ignore"))
            dom_rules = paper_rules(dom)
            result = run_one(f, PER_FILE_OUT_DIR / f"{f.stem}.json")
            report.append({"file": f.name, "class": cls_dir.name, "domaudit_rules": dom_rules, "gptscan": result})
            print(f"[{cls_dir.name}] {f.name[:50]:50s} dom={dom_rules} gptscan={result['status']} "
                  f"findings={result['findings']}", flush=True)

    out_path = RESULTS_DIR / "gptscan_vs_domaudit.json"
    json.dump(report, open(out_path, "w"), indent=2)
    print(f"done, wrote {out_path}")


if __name__ == "__main__":
    main()
