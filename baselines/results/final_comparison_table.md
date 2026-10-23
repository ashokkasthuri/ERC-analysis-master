# Final comparison table: DomAudit vs. baseline tools

Corpus: `data/ground_truth/domaudit/precision_sample_200` (200 files, stratified 40/class
C1-C5) unless noted. Generated 2026-09-28/29 on macOS, Python 3.9/3.10.
Raw data: `slither_vs_domaudit.json`, `siguard_vs_domaudit.json`, `gptscan_vs_domaudit.json`.

| Tool | Method | Files compiled/ran | Completed analysis | Real R1-R8 detections | Runtime | Status |
|---|---|---:|---:|---:|---|---|
| **DomAudit** | Spec-derived regex | 200/200 (100%) | 200 | **8/8 rules** | ~8 s | ✅ |
| **Slither** (Slither4SRV stand-in) | Static, 99 detectors | 30/200 (15%) | 30 | 0 | 45 min | ✅ |
| **SIGUARD** | Symbolic execution (Mythril fork) | 30/200 (15%) | 9/200 (4.5%) | 0 | 50 min | ⚠️ engine non-functional (see note) |
| **GPTScan** | GPT-4 + static IR pre-filter | 25/25 sampled | 25 | 0 | ~2 min | ✅ (out of scope by design) |
| **CrySol** | Dynamic fuzzing on historical chain state | — | — | — | — | 🛑 needs a mainnet archive node |
| **LASiR** | — | — | — | — | — | 🛑 repository not found |

**SIGUARD detail** (of the 30/200 that compiled): 21 timed out (45s budget), 9 completed with
0 issues, including on 7 files DomAudit had independently flagged. Additional sanity checks
(not part of the 200-file corpus): 0 issues on a synthetic contract that calls `ecrecover` on a
raw hash with *zero* domain separator (an unambiguous R1 violation designed to trigger SIGUARD's
own `UnseparatedSigningDomain` module), and 0 issues on an unprotected `selfdestruct()` — a
trivial classic bug any working Mythril-class tool detects instantly. The second result shows
the symbolic-execution engine itself does not function correctly in this environment,
independent of the vulnerability class being tested.

**Headline finding:** across every tool that could actually be executed, zero detected any of
DomAudit's five replay-risk classes (R1-R8). Two baselines (CrySol, LASiR) could not be
evaluated at all under normal research conditions (no archive node; no public artifact).
