# Baseline comparison: DomAudit vs. Slither, SIGUARD, GPTScan, CrySol

Reproducible harness comparing DomAudit's 5 replay-risk classes (R1-R8) against every
signature/domain-adjacent tool we could actually obtain and run. Built 2026-09-28/29.
**Result: none of the runnable baselines detect any of the classes DomAudit checks** — see
`results/final_comparison_table.md` for the citable summary and `docs/AUDIT_REPORT.md` §
"Comparative evaluation" in the parent project for the full write-up.

## Layout

```
baselines/
  tools/          vendored tool source, unmodified (see per-tool notes below)
    Siguard/      https://github.com/Siguard-Tool/Siguard (Mythril fork)
    GPTScan/      https://github.com/MetaTrustLabs/GPTScan
    CrySol/       CrySol/ subfolder only (Dataset/ excluded, ~1.7GB, not needed -- see below)
  venvs/          per-tool virtualenvs, gitignored -- rebuild with `bash setup.sh`
  scripts/        orchestration: reproduce_<tool>_baseline.py + shared baseline_config.py
  results/        output JSON per tool + the final comparison table
  examples/       two synthetic test files used as sanity checks (see below)
```

## Setup (once)

```bash
cd /path/to/ERC-analysis-master-ICSE-Tool
bash baselines/setup.sh
```

Needs `python3.10+` on PATH for GPTScan (`brew install python@3.10` if missing) and Java for
GPTScan's antlr4 parser (`brew install openjdk`). Everything else is pip-installed into
isolated venvs under `baselines/venvs/`.

**Why three separate venvs, not one.** Installing Mythril/SIGUARD (which pin an old
`py-solc-x` + `pycryptodome` combo) into the same venv as `solc-select` breaks
`solc-select`'s own `pycryptodome` import (`ImportError: cannot import name 'keccak' from
'Crypto.Hash'`) — it happened once already during this comparison and produced a false "0%
compile rate" for an entire run before being caught. If `solc-select use X; solc --version`
ever silently stops changing the printed version, suspect this.

## Running

```bash
S=baselines/venvs
$S/solc/bin/python baselines/scripts/reproduce_slither_baseline.py [corpus_dir] [max_files]
$S/solc/bin/python baselines/scripts/reproduce_siguard_baseline.py [corpus_dir] [max_files]
$S/solc/bin/python baselines/scripts/reproduce_gptscan_baseline.py [corpus_dir] [per_class]
```

(Slither and SIGUARD both drive `solc-select`, so both scripts run under the `solc` venv's
Python and shell out to the tool-specific venv only for the tool binary itself; GPTScan's
driver does the same.) Default corpus is `data/ground_truth/domaudit/precision_sample_200`
(200 files, stratified 40/class C1-C5). Results overwrite the matching file in `results/`.

Mythril itself (not a "signature tool" per se, but the engine SIGUARD forks) was run manually,
not via a script here — see the two ad hoc case studies in the parent project's audit trail:
0 issues on a compliant example, 1 unrelated issue (SWC-116 timestamp) on a deliberately
misconfigured one, 0 issues on a real R6-confirmed contract (185s), and a timeout on a real
~1,300-line contract (240s).

## Per-tool notes

**Slither** (`slither-analyzer==0.11.4`, no fork needed — this stands in for the requested
"Slither4SRV," which we could not locate as a public repo). Only 2 of its 99 detectors even
mention signatures/domains (`domain-separator-collision`: ERC-2612 selector-collision, a
different bug; `arbitrary-send-erc20-permit`: a caller-side integration bug). Neither fired on
any of the 30/200 files that compiled.

**SIGUARD** (fork of an old Mythril; `pip install -e tools/Siguard`, entry point is the
`sigu` script in its repo root, *not* the `myth` console-script setup.py defines — the README's
own `sigu analyze` example is correct, ignore `myth`). It ships a module literally named
`UnseparatedSigningDomain` (SWC-003, in
`siguard/analysis/module/modules/UnseparatedSigningDomain.py`) that inspects the memory
argument passed to the `ecrecover` precompile for EIP-712-tagged or address-like data — the
closest thing to R1 in any tool we found. It never fired: not on 200 real files (9 completed
analyses, 21 timeouts, 170 uncompilable), not on `examples/raw_ecrecover_r1.sol` (a
minimal contract that calls `ecrecover` on a raw hash with **zero** domain separator — an
unambiguous, deliberately trivial R1 violation), and not even on
`examples/sanity_suicidal.sol` (an unprotected `selfdestruct()`, a textbook one-line bug any
working Mythril-class tool catches in under a second). That last result is the important one:
**it establishes the engine itself is non-functional in a modern environment**, independent of
our test cases, so "0 findings" should be read as "tool broken here," not "no vulnerabilities."
Its own module-name filter (`-m`) matches on the Python **class** name (`type(module).__name__`,
see `siguard/analysis/module/loader.py`), not the `.name` display attribute — and
`UnseparatedSigningDomain`'s `.name` attribute is a copy-paste duplicate of
`StatelessSignatureVerification`'s, `"Stateless Signature Verification"`, which will confuse
`-m` filtering by display name.

**GPTScan** (`pip install -r requirements.txt` into a **python3.10+** venv;
`falcon-analyzer` pulls in a real dependency on `pkg_resources`, which needs
`setuptools<81` — 81+ dropped it). Its `-k`/`--gptkey` CLI flag is dead code: `tasks.py` sets
`os.environ["OPENAI_API_KEY"]` from it, but `chatgpt_api.py` reads `config.GPT4_API` directly
and never looks at the environment. `scripts/gptscan_launcher.py` works around this by
monkey-patching `config.GPT4_API`/`config.OPENAI_API_KEY` at runtime, before `tasks.simple_cli()`
lazily imports `chatgpt_api` — no file inside `tools/GPTScan` is modified. **Before you patch
this yourself**: the copy of GPTScan we first downloaded had the *original authors'* real,
live-looking OpenAI key committed in `src/config.py` (a leak on their end, now on our disk in
git history if you're not careful) — we never used it; a later download had it replaced with
`"NOT NEEDED"` placeholders. Check `tools/GPTScan/src/config.py` before publishing this
directory anywhere public. GPTScan's own rule catalog (`tools/GPTScan/src/rules/*.yml`, 10
files) is exclusively DeFi economic-logic patterns (`Flashloan_*`, `FrontRun`, `Slippage`,
`ApprovalNotClear`, `WrongOrder_*`); none pre-filter-match signature/domain code, so 0 GPT API
calls are ever made on our corpus (confirmed: `$0.00` cost every run) — it is out of scope by
construction, not a missed detection.

**CrySol** is a **dynamic fuzzer**, not a static analyzer — its own README
(`tools/CrySol/TOP_LEVEL_README.md`) requires a fully synced Ethereum mainnet archive node
(Geth+Prysm) plus historical transaction "substates" recorded via `record-replay`; it fuzzes by
replaying real historical transactions against that recorded state and has no code path for
analysing an arbitrary offline `.sol` file. This is infeasible on a laptop (multi-TB, days to
sync) and not just a local limitation — we vendor only its `CrySol/` source subfolder (45MB;
`Dataset/` and `Experiments/` were excluded, ~1.7GB combined) for reference, and did not run it.

**LASiR**: no public repository located under that name; not vendored.

## Extending: adding another tool (e.g. BatchAudit self-check, or a new baseline)

1. Add the tool under `tools/<Name>/` (vendor unmodified source).
2. Add its venv-build steps to `setup.sh`.
3. Add its fixed paths to `scripts/baseline_config.py`.
4. Copy `scripts/reproduce_slither_baseline.py` as a template: keep the `pick_solc` /
   corpus-iteration / DomAudit cross-reference pattern, swap in the new tool's own CLI
   invocation and output parsing.
5. **Test the parser against a raw output file before trusting a batch run.** Every bug we
   hit in this harness (venv corruption -> false 0% compile rate; relative-path bug -> false
   positives read as real findings; `len(dict)` instead of `len(dict["results"])` -> false
   "1 finding" on every file) was a *harness* bug, not a tool bug, and each one silently
   produced plausible-looking wrong numbers until spot-checked against one real output file.
6. Save the run to `results/<tool>_vs_domaudit.json` and update
   `results/final_comparison_table.md` (and the `.tex` copy) by hand.
