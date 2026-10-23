# ERCAudit

**Specification-guided auditing of ERC implementations.** ERCAudit turns the *normative text* of Ethereum standards
into checkable source-level constraints and applies them at scale. It packages two analyzers that share one
lightweight Solidity front-end:

| Analyzer | Standard(s) | Question it answers | Study |
|---|---|---|---|
| **BatchAudit** | ERC-1155 (`safeBatchTransferFrom`) | Does a batch transfer enforce authorization, recipient validity, array integrity, atomicity, events and receiver acceptance? | *Large-Scale Security Analysis of Multi-Token Smart Contracts* (`docs/papers/BatchAudit_paper.pdf`) |
| **TxAudit** | same, on-chain | Do flagged contracts show zero-address transfers, length mismatches, unauthorised calls or cascading operator approvals in real transactions? | same |
| **DomAudit** | EIP-712, ERC-2612, ERC-1271, ERC-5267 | Does a verifier bind each signature to the chain, contract, freshness state and logical domain the signer intended? | *Correct Signer, Wrong Domain* (`docs/papers/DomAudit_paper.pdf`) |

Both static analyzers scale to millions of contracts: the 9,275 verified ERC-1155 sources behind the BatchAudit
study are analysed in **19 s** (8 workers, laptop CPU).

> **Status of this tree.** The original research code lives untouched in `../ERC-analysis-master/erc-classify`.
> This copy restructures it into a package and a reproducible artifact; `docs/AUDIT_REPORT.md` lists what was
> verified, what was fixed, and which published numbers cannot currently be regenerated. **Read it first.**

## Quick start (2 minutes)

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -e . -r requirements.txt       # pandas, requests, pytest, ...
make test                                  # 25 tests incl. regression against the original research code
make smoke                                 # analyse the synthetic examples
```

```console
$ ercaudit batch analyze examples/batch/vuln_missing_access_control.sol
examples/batch/vuln_missing_access_control.sol
  safeBatchTransferFrom() @ Line 826-1299: NON-COMPLIANT
    [!!] sender_check
    [!!] approval_check
    [ok] zero_address_check
    ...
    -> Missing Access Control (Critical)

$ ercaudit dom analyze examples/domain --output-json out.json --output-summary sum.json
```

## What is in the repository

```
ercaudit/                 the tool (importable package + CLI `ercaudit`)
  solidity.py             shared front-end: functions, signatures, call graph, require/if-revert predicates
  batchaudit/             constraints (Table I), analyzer (Alg. 1+2), taxonomy (6 classes), evaluation
  txaudit/                calldata decoding, transaction patterns, Etherscan V2 client
  domaudit/               DomAudit analyzer + mapping to the paper's rules R1-R8 / classes C1-C5
  spec/selectors.py       Phase 1: selector-based identification from bytecode
  extensions/             ERC-3643 / setApprovalForAll / ERC-2612 / ERC-5267 / transferFrom rule sets (unevaluated)
examples/                 synthetic contracts: 1 compliant + 5 single-defect ERC-1155 mutants; 2 permit verifiers
tests/                    unit tests, example oracle, regression against the original script, tx and DomAudit tests
scripts/                  reproduce_batchaudit.py, reproduce_txaudit.py, reproduce_domaudit.py
data/                     specifications, 941-contract ground truth + sources, tx samples, DomAudit samples, corpora.json
results/paper/            per-chain result files and adoption data as produced during the studies
results/rerun/            (generated) fresh results of this checkout
research_scripts/         all other original scripts, verbatim, grouped by role
legacy/                   byte-identical copy of the original tree (full corpora, all CSV/JSON)
docs/                     AUDIT_REPORT.md, ARTIFACT.md, the two papers, exploit diagrams
paper/                    ICSE tool-paper source (sigconf)
```

## Design in one page

```
 bytecode ──Phase 1──▶ selector match (0x2eb2c2d6, 0xd505accf, ...) ──▶ candidate contracts
 verified ──Phase 2──▶ functions + bounded call graph (ICFG approximation)
 source   ──Phase 3──▶ predicates: require(...) / if (...) revert   +  data-flow aliases (n = ids.length)
          ──Phase 4──▶ constraint checks  ─▶ 8 booleans (BatchAudit)  |  domain facts Φ ─▶ rules R1-R8 (DomAudit)
          ──Phase 5──▶ risk classes + severity + evidence  ─▶ JSON / CLI report
 flagged contracts ──▶ TxAudit: Etherscan txlist ─▶ decode calldata ─▶ zero-address / length mismatch /
                       unauthorised caller / approval chains ─▶ CSV
```

The constraint set is the only ERC-specific part; the front-end, the driver (parallelism, timeouts, JSON schema)
and the reporting are shared. Adding a standard means adding a rule set (see `ercaudit/extensions`).

## Reproducing the evaluation

| Target | Command | Expected (this checkout) |
|---|---|---|
| tests | `make test` | 25 passed |
| BatchAudit Tables IV/V analogue | `make reproduce-batch` | 9,275 sources; 8,302 analysable; per-chain agreement with stored files 100% (BNB, Polygon, Avalanche), 98.31% (Ethereum); runtime table |
| ground-truth confusion matrix | `make reproduce-groundtruth` | prints stored labelling-time verdicts *and* a fresh run - **they differ from the paper, see `docs/AUDIT_REPORT.md` F3** |
| transaction validator | `make reproduce-tx` | 1,094 transactions; all derived columns identical to the stored analysis |
| DomAudit | `make reproduce-dom` | Table II rebuilt (19/20 cells identical); analyzer on the 200/200/180 samples |

## Using it on your own contracts

```bash
ercaudit batch analyze path/to/sources --jobs 8 --timeout 120 -o results.json
ercaudit batch summarize results.json
ercaudit dom   analyze path/to/sources --output-json d.json --output-summary d_sum.json
# on-chain validation (needs ETHERSCAN_API_KEY in .env)
ercaudit tx fetch --results results.json --chain ethereum -o raw.csv
ercaudit tx analyze raw.csv -o analysed.csv [--strict]
```

```python
from ercaudit.batchaudit.analyzer import analyze_source
from ercaudit.batchaudit.taxonomy import classify_file
report = analyze_source(open("Token.sol").read())
print(classify_file(report))          # e.g. ['missing_address_validation']
```

## Scope and limitations (be explicit)

* Source-level analysis of **verified Solidity only**; bytecode-only contracts are identified (Phase 1) but not checked.
* Regex/brace-matching front-end, not a full parser: inline assembly in the entry point, unusual formatting and
  heavy inheritance can cause misses or false positives (see the precision figures in the paper and `docs/AUDIT_REPORT.md`).
* Findings are **constraint violations / replay-risk conditions, not proven exploits**. Exploitability additionally
  needs a reachable state change (DomAudit) or a caller who benefits (BatchAudit).
* The Gas class of the BatchAudit paper and all manual-review numbers are data, not tool output.

## Citing / licence

Add the BibTeX of the two studies once they are public. **No licence file is included yet** (the parent directory's
`LICENSE` is Rattle's AGPL and does not apply); choose one before archiving the artifact.

## LLM cross-check (optional second signal for DomAudit)

`ercaudit dom llm-verify` asks an LLM to independently extract the same eight rule verdicts
(R1-R8) that the regex analyzer extracts, from the rule *text*, not the regex, and reports where
the two agree or disagree. It answers the "this is just pattern matching" review comment with a
second, independent signal rather than a rebuttal in prose. It is additive: nothing about the
regex analyzer changes, and it makes no network call unless you invoke it.

```bash
export ANTHROPIC_API_KEY=...          # or OPENAI_API_KEY with --provider openai
ercaudit dom llm-verify path/to/sources -o llm_report.json
```

Run it on your labelled samples (`data/ground_truth/domaudit/precision_sample_200`), not the full
corpus: it's the ablation reviewers want, and running an LLM over 148,517 files is neither
necessary nor cheap. See `ercaudit/domaudit/llm_verifier.py` for the prompt and the diffing logic,
and `tests/test_llm_verifier.py` for an offline test with a stub client (no API key needed).
