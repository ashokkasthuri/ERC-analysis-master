# Correctness and artifact-readiness audit

Scope: `ERC-analysis-master/erc-classify` (the *original*, left untouched) checked against the two papers
(`docs/papers/`), for use as the basis of an ICSE tool paper. Everything below was verified by running code
on this machine (Python 3.9, 12 cores); commands are in `docs/ARTIFACT.md`. The original tree was **not
modified**; all fixes live in this copy.

## 1. What is solid

| Check | Result |
|---|---|
| Cleaned `ercaudit.batchaudit` vs. the original research code (original with finding F1 patched), 941 labelled contracts + 6 synthetic examples + 103 Avalanche contracts | **0 mismatches** in requirement flags, callee lists, verdicts (`tests/test_regression_against_original.py`) |
| Corpus sizes vs. BatchAudit Table IV "available code" | **exact**: 5,608 / 1,666 / 1,898 / 103 = 9,275 verified sources |
| Fresh run vs. stored per-chain result files (`results/paper/batchaudit`) | BNB **1,666/1,666**, Polygon **1,898/1,898**, Avalanche **103/103** identical; Ethereum **5,513/5,608 (98.31%)** (see F3) |
| Transaction validator on the 1,094 stored transactions | `unauthorized`, `zero_address`, `length_mismatch`, decoded from/to/ids **all identical** to the stored analysis |
| DomAudit Table II (adoption) rebuilt from `results/paper/adoption/*.csv` | 19 of 20 cells identical (F6) |
| Speed | 9,275 contracts: 19 s wall-clock with 8 workers, 65.6 s single-threaded (median 5.7 ms, p99 28.6 ms, max 117 ms per contract) |
| Secrets | none hard-coded in any Python file; `.env` (contains live keys) is git-ignored and was never committed; it was **not** copied |

## 2. Findings (ordered by impact on the tool paper)

**F1 - the shipped batch script cannot analyse ERC-1155 (High, fixed).** `extract_parameters_data_flow_analysis`
is defined twice in `erc1155_safeBatchTransferFrom.py` (line 190, batch; line 2615, ERC-20 `transferFrom`). The
later definition shadows the first, so `verify_erc1155_requirements` raises `KeyError: 'ids_param'` on every
contract. `load_api_key` calls `load_dotenv` which is never imported in that file, and `__main__` is wired to the
ERC-5267 experiment. *Fix:* separate `extract_batch_parameters` / `extract_transferFrom_parameters`; the analyzer is a
library with a CLI. The regression oracle re-binds the first definition.

**F2 - dead or wrong helpers in the extras (Low, documented).** `verify_erc2612_requirements` calls an undefined
`extract_parameters`; `extract_setApprovalForAll_parameters` returns `params[0]` for the operator when it has
>=2 params; `extract_addresses_from_csv` (TX script) has the precedence bug `if "dd62ed3e" and "095ea7b3" in code`;
`augment_with_contract_checks` sets `to_address_zero` on the *entire column*; the V1 Etherscan endpoints it uses are
deprecated; the fetch functions were hard-wired to `approve`/`transferFrom` from block 19,000,000 for ERC-20
experiments. *Fix:* placeholder / corrected versions in `ercaudit/extensions`, `ercaudit/txaudit`.

**F3 - three code versions are mixed up (High for reproducibility).**
* The current script reproduces the stored **BNB, Polygon, Avalanche** results exactly.
* The stored **Ethereum** results predate one block: for `require(to.code.length == 0 ? to != address(0) : ...)` the
  current code sets `to_isContract_check`/`on_received_check` *and clears* `zero_address_check`/`event_emission_order`.
  All 95 differing Ethereum contracts differ only in those flags. It is exposed as `--no-ternary-resets` (reproduces
  Ethereum within 14 files). Clearing `zero_address_check` for a guard that does test `to != address(0)` looks
  unintended; decide which behaviour is canonical.
* The `tool_results` inside the labelled ground truth (`data/ground_truth/batchaudit/ground_truth.json`) come from an
  older version again: re-running the current logic on the 941 sources changes 29 verdicts.

| Version | TP | FP | FN | Precision | Recall |
|---|---:|---:|---:|---:|---:|
| Paper (37/46, 37/41) | 37 | 9 | 4 | 0.804 | 0.902 |
| Stored labelling-time verdicts in the GT file | 37 | 20 | 4 | 0.649 | 0.902 |
| Fresh run, current logic (this artifact, default) | 32 | 41 | 9 | 0.438 | 0.780 |
| Fresh run, `--no-ternary-resets` | 31 | 30 | 10 | 0.508 | 0.756 |

The 11 extra flagged entries in the GT file carry the manual note "compliant" only (no FP annotation); the paper's
46 flagged appears to count 37 + 9 annotated FPs. **The 0.804/0.902 in the paper is therefore not reproducible with
either the stored file or the current script.** Several stored "TP sender_check_failed" labels are for contracts whose
guard `if (!(from == _msgSender() || isApprovedForAll(from, _msgSender()))) revert` is in fact correct (e.g.
`ERC1155_0x3f3b92b3...`); the labels look like annotations of the tool's output rather than independent judgements.

**F4 - numbers in the BatchAudit paper to reconcile (High for a tool paper that cites them).**
1. 35,604 (abstract, Sec. IV-A, Sec. V-B) vs. 35,406 (Sec. I, Sec. V-C); Table IV rows sum to **35,406**.
2. "915 contracts" is the *sum of per-class counts* in Table V (35+143+... = 915), not unique contracts. A fresh run yields
   **485 unique flagged contracts among 8,302 analysable** (5.8%), and 910 class-level findings excluding gas.
3. Of the 9,275 verified sources only **8,302** contain an analysable `safeBatchTransferFrom` (973 excluded: 905 no matching
   signature, 49 body without callees - F5, 19 assembly entry point).
4. Table V per-class cells reproduce only partly (fresh / paper): access control 33/35, 8/9, 3/3, 0/0; array length 92/105,
   13/13, 54/55, 2/2; address validation 170/143, 21/21, 79/48, 1/1; events 122/163, 2/0, 36/5, 1/0; interface 171/146,
   57/36, 44/44, 1/2. The Gas class (84) is not produced by any script in the repo (the `gas_family_errors` code is
   commented out; the paper values came from manual triage).
5. `0x4e2312e0` is the ERC-165 *interface id* of `IERC1155Receiver` (`onERC1155Received ^ onERC1155BatchReceived`); the
   acceptance magic values are `0xf23a6e61` and `0xbc197c81` (verified with keccak-256 in `tests/test_spec_selectors.py`).
6. The 68 secondary-approval instances and the 10,819 transactions rest on data that is not in the repo (only 1,094
   transactions / 10 contracts are stored); the 12% receiver-hook figure (6/50) is a manual inspection.

**F5 - behaviours of the research logic that the results depend on (preserved, now documented).** A target function
with no in-contract callees is reported as an error (`for f in None`), 49 contracts / 0.5%; switch
`--include-leaf`. Inline assembly in the entry point skips the contract. `on_received_check` is evaluated only after a
`TransferBatch` event is found, so omitting the event also reports a missing-interface finding. "Attempt 2" of the
receiver-argument matching is dead code (string literals are concatenated before `* 4`). Helper *names*
(`_msgSender`, `isApprovedForAll`, `isContract`, ...) credit the corresponding requirement. Member calls are resolved
by bare name (`x.get(...)` matches an in-contract `get`). `implementation_location` holds character offsets labelled
"Line" (true lines added as `line_start`/`line_end`). The transaction validator accepts a caller if *any* approval names
the caller or `from` as operator and ignores block order (under-reports `unauthorized`); `--strict` is provided.

**F6 - DomAudit corpus-level tables: mechanism now confirmed, two source files still missing (was High, now Medium).**
`DOMAUDIT-main/README.md` (added 2026-09-24) states explicitly what earlier had to be inferred: Table III's 26,478
"replay-risk candidates" are raw files with >=1 hit from any of the analyzer's twelve internal categories; Table IV's
11,447 "observations" are obtained by taking, **per class, the count of distinct files hit by any rule in that class**
(not a sum of rule hits), and the five class totals are **spliced from three different result-file runs**: C1 from
`t1_rerun_corrected.json` (not present in the upload), C2-C4 from
`domain_taxonomy_all_chains_corrected_20260618_153701.json` (its summary *is* present), C5 from
`domain_taxonomy_all_chains.json` (its summary is the June-11 file already in this checkout,
`results/paper/domaudit/summary_2026-06-11_10rule_version.json`). This is not a labeling error; it is an
undocumented-until-now manual aggregation step across incompatible analyzer snapshots.

We verified the mechanism directly: the June-18 "corrected" summary's `taxonomy_counts` give
`T2_CROSS_CHAIN_REPLAY=880`, `T3_CROSS_CONTRACT_REPLAY=829`, and (analyzer's mislabeled) `T4_LOGICAL_DOMAIN_REPLAY=7005`
- **exact matches** to Table IV's C2, C3, C4 totals (880, 829, 7,005). The June-11 summary's
`T4_CROSS_PROJECT_LOGICAL_REPLAY=322` is an **exact match** to Table IV's C5 total (54+268=322), and its
`missing_logical_domain_disambiguator=54` exactly matches R7=54. Four of five class totals (C2, C3, C4, C5) are now
independently confirmed from files that exist in this checkout or the upload. C1 (2,411) still cannot be verified: its
source file, `t1_rerun_corrected.json`/`_summary.json`, is referenced by the README but not included in either upload.
`ercaudit/domaudit/rules.summarize_paper_view` already implements the same per-class-per-file dedup (`paper_classes`
returns a *set* per file), so `ercaudit dom analyze`/`summarize` on a fresh full-corpus run should be compared against
Table IV's per-class totals directly, not against a sum of rule-level hits.

Still open: the 148,517-file corpus itself, `t1_rerun_corrected*.json`, the raw (non-summary) files behind the C2-C5
splice, and the 400 manual-validation source files (`data/manual_validation/*.tar.gz` in the upload's README is
referenced but the tarballs are not present in what was added) are not in either the original tree or the upload.

**F6b - DOMAUDIT-main upload is a partial mirror.** Only `python/` (5 scripts, byte-identical to `legacy/erc-classify-original/python/`),
`final_results/` (12 unrelated BatchAudit/spec JSON files, not the DomAudit result files its own README lists),
`Allium_trends_figures/`, and the exploit `.drawio` diagram were added; `JSON/`, `CSV/`, `data/manual_validation/` named
in its README are absent. `DATA` is a 1-byte placeholder file, not a directory.

**F8-update - the Sepolia PoC is a synthetic demonstration, not a real deployed contract (resolves part of F8).**
`Domain_explot_demonstration.drawio.html` (present in the upload) embeds concrete PoC data: Contract A =
"SecurePermitTokenA" @ `0xF5aF24EBb27768C58e035100f82f189248fDcF6A`, Contract B = "VulnerablePermitTokenB" @
`0xeA0603BbcE074F2702d2F9c472B5c01afFc9eBa1`, `DOMAIN_SEPARATOR(A) = 0x65b1...8c02`, `nonces(P1) = 0`, replay tx
`0x9e5675fc...7b94a8`, titled "Replay Attack Demonstration in Remix + MetaMask on Sepolia". The names and the paper's
own Sec. VI-E text ("We deploy two permit contracts... The target contract $C_B$ is intentionally misconfigured to
recreate $C_A$'s signing domain") confirm these are two contracts **written and deployed by the authors for the
demonstration**, not a discovered real-world victim contract; they hold no real assets and were never claimed to. Only
the underlying replay *pattern* is reproduced, on Sepolia testnet, deliberately. The full addresses/tx hash are
truncated in the diagram (`...`), so they cannot be independently verified on Etherscan from this artifact alone.

**F2b - DomAudit's structural coverage is file-scoped regex, not a compiler-level model (clarifies scope for reviewers).**
`ercaudit/domaudit/analyzer.py` operates on the entire source **file** as one string (whatever Etherscan returned,
already flattened/concatenated across inherited/library files by Etherscan itself); it does not parse `contract X is Y`,
does not resolve library-qualified calls, and does not build a call graph (unlike BatchAudit's
`get_all_internal_calls`). Concretely: (i) *inheritance* - if a base contract's `permit()`/`DOMAIN_SEPARATOR()` is
textually present in the same flattened file, the regexes find it; if Etherscan stored the base contract as a separate
un-flattened file, DomAudit will not see it. (ii) *Modifiers* are not extracted or reasoned about. (iii) *Libraries* are
only visible if their code appears in the same file; `using L for T` is not modeled. (iv) *Initializers/constructors*:
explicitly handled (`extract_constructor_and_initializer_bodies` matches `constructor`, `initialize`, `init`,
`__*init*`). (v) *Proxies*: detected by keyword search only (`detect_proxy_or_upgradeable`: `initializer`,
`Initializable`, `Upgradeable`, `UUPS`, `TransparentUpgradeableProxy`, `ERC1967`, `delegatecall`, `proxy`) - it flags
that a contract *looks* upgradeable, it does not resolve which implementation a proxy delegates to. (vi) *Inter-contract
/ dynamic external calls*: `has_external_permit_call` explicitly excludes `token.permit(...)`-style external calls from
counting as a local permit implementation, and there is no data-flow into a delegatecall or external-call target.
(vii) *Inline assembly*: two narrow positive detectors exist for EIP-712 digests built in assembly
(`has_hex1901_assembly_digest`, `has_eip712_assembly_digest`); there is no general assembly parser, and (unlike
BatchAudit, which skips a target function containing assembly) DomAudit does not skip or flag assembly-heavy files as
lower-confidence - a domain built in assembly through a path the two detectors miss would silently read as "no
finding," a false negative.

**F7 - manual validation labels are absent (Medium).** `manual_label_TP_FP_FN_TN` is empty for all 200 precision-sample
rows and `manual_label_TN_or_FN` for all 200 recall-sample rows (paper: 164 TP / 36 FP; 120 recall files). Manifest class
ids follow the analyzer's numbering (C4 = logical domain, C5 = freshness) - opposite to Table I/V of the paper.

**F8 - exploit demonstrations are not reproducible from the repo (Medium).** No Sepolia contract, address or transaction
hash for the batch attacks or the DomAudit replay; `sepolia-testnet-deployment` is a Hardhat "HelloWorld" scaffold
(its `.env` holds a private key; untracked). Only draw.io diagrams exist (`docs/figures/exploit_demonstrations`). The
synthetic examples in `examples/` are analyzer test inputs, **not** deployed exploits.

**F9 - hygiene (Low/Medium).** `<home>/...` appears 24x in the batch script; system Python's pandas is broken
(numpy ABI) - use a venv; `ERCclassification.py` imports Rattle from the parent directory (AGPLv3, Trail of Bits) whereas
the new package needs no Rattle; the original repo is 2.4 GB (700 MB of JSON, 263 MB `node_modules`); no license file
for `erc-classify` (the parent `LICENSE` is Rattle's) - choose one before release (an open licence is required for the
ACM "Available"/"Reusable" badges).

**F10 - responsible-disclosure exposure of the copy (Medium).** This artifact tree contains contract *addresses* of
flagged contracts (file names of the corpora, ground truth and result files). The BatchAudit study says it redacted
unpatched addresses in its public release; do the same (or embargo) before publishing this tree - see the release checklist
in `docs/ARTIFACT.md`.

## 3. What changed in this copy

`ERC-analysis-master-ICSE-Tool/` contains (a) the clean `ercaudit` package (original logic, restructured, plus
`--jobs`, `--timeout`, JSON/CLI, tests), (b) curated `data/` and `results/paper/` subsets, (c) `scripts/`, `examples/`,
`tests/`, (d) `research_scripts/` (verbatim, organised by role), (e) `legacy/erc-classify-original/` (byte-identical copy of
every original file except `node_modules`, caches and `.env`), (f) `paper/` (the tool paper). Deviations from the original
logic are limited to: F1 (unbreak), the `--no-ternary-resets`, `--include-leaf`, `--strict` options (defaults reproduce the
original), and the additive fields `line_start`, `line_end`, `gas_iet_safetransferfrom_in_batch`, `error_kind`.

## 4. Decisions needed from the authors before submission

1. Which Ethereum logic is canonical (F3), and re-run the labelled set with it.
2. Reconcile precision/recall (F3) and the 915 / 35,604 statements (F4); the tool paper reports them as *published figures*
   and states what the artifact reproduces.
3. Provide the DomAudit final analyzer revision + corpus manifest (F6) and the labelled manifests (F7).
4. Archive the exploit PoCs (F8) and add a licence (F9).
