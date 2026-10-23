# Artifact description (ICSE-style)

**Title.** ERCAudit: specification-guided auditing of ERC implementations (BatchAudit, TxAudit, DomAudit).
**Badges targeted.** Available (after archiving + licence), Functional, Reusable.

## 1. Purpose

Reproduce the tool behaviour behind the BatchAudit and DomAudit studies and let others (a) audit their own
contracts, (b) extend the constraint model to another ERC. The artifact separates **tool output** (regenerated
here) from **manual data** (labels, gas triage, exploit demos - shipped as data, see `AUDIT_REPORT.md`).

## 2. Provenance

| Part | Source | Modification |
|---|---|---|
| `ercaudit/solidity.py`, `batchaudit/`, `txaudit/` | `erc1155_safeBatchTransferFrom.py`, `erc1155_safeBatch_TXNanalysis.py` | restructured; logic unchanged (regression-tested); findings F1, F2 fixed |
| `ercaudit/domaudit/analyzer.py` | `domain_separator_analyzer_corrected.py` (June 19) | CLI entry made importable only |
| `data/`, `results/paper/` | `legacy/erc-classify-original/{JSON,CSV,DATA,python}` | copied, renamed |
| `examples/` | written for the artifact (single-defect mutants of the paper's Listing 1; a Listing-1-style permit) | new, **synthetic** |

## 3. Requirements

Python >= 3.9, ~2.3 GB disk (of which `legacy/` is ~2.1 GB and optional), no GPU, no network for everything except
`tx fetch` / receiver checks (Etherscan V2 key). Tested on macOS 15.6, Intel i7-9750H (12 threads), 32 GB RAM, Python 3.9.

## 4. Step-by-step

```bash
python3 -m venv .venv && source .venv/bin/activate && pip install -e . -r requirements.txt
make test                    # 25 passed (~10 s)
make smoke                   # examples: compliant.sol passes 8/8; each mutant violates exactly its constraint
make reproduce-batch         # ~1.5 min
make reproduce-groundtruth   # ~10 s
make reproduce-tx            # ~2 s
make reproduce-dom           # ~30 s
```

Expected key outputs of `make reproduce-batch` (this checkout, jobs=8):

| Chain | sources | analysable | flagged (unique) | agreement with stored file |
|---|---:|---:|---:|---:|
| Ethereum | 5,608 | 4,921 | 303 | 5,513 (98.31%) |
| BNB Chain | 1,666 | 1,503 | 73 | 1,666 (100%) |
| Polygon | 1,898 | 1,790 | 105 | 1,898 (100%) |
| Avalanche | 103 | 88 | 4 | 103 (100%) |
| **Total** | **9,275** | **8,302** | **485** | |

`--no-ternary-resets` (Ethereum-era logic) flags 212 unique Ethereum contracts and reproduces the stored file to within
14 contracts. Runtime (`--timing`): 65.6 s single-threaded for all 9,275 (median 5.7 ms, p99 28.6 ms).

## 5. Result files

`results/rerun/batchaudit_<chain>.json` - list of `{file, all_implementations[{function, requirements{8 flags},
internal_calls, all_requirements_met, line_start, line_end, ...}], summary}` or `{file, error}`.
`results/tables/*.md` - the tables above. `ercaudit batch summarize` aggregates any such file.

## 6. Extending

1. Write `verify_<erc>_requirements(target_func, internal_functions) -> Dict[str,bool]` using
   `ercaudit.solidity.collect_conditions` for predicates (see `extensions/legacy_rulesets.py`).
2. Map failed flags to classes in a `taxonomy`-style table.
3. Add an example pair (compliant / one-defect mutant) and a test in `tests/test_batchaudit_examples.py`.

## 7. Known limitations

See `README.md` ("Scope and limitations") and `AUDIT_REPORT.md` (F3-F8): the ground-truth precision/recall of the
paper is not reproduced by the shipped logic; DomAudit's corpus-level tables need the 148,517-file corpus and the final
analyzer revision; exploit demonstrations are not included.

## 8. Release checklist (before the artifact is made public)

- [ ] Add a licence file (open-source licence for the code; data licence for the corpora).
- [ ] **Redact or embargo addresses** of contracts with unpatched high-severity findings. `data/ground_truth/batchaudit/`,
      `results/paper/batchaudit/*.json`, `data/transactions/` and `legacy/.../DATA` are keyed by contract address; the BatchAudit
      study states that unpatched addresses were redacted in its public release. Public source files themselves are not secret,
      but a list of *flagged* addresses is.
- [ ] Reconcile the numbers listed in `AUDIT_REPORT.md` (F3, F4, F6, F7) or keep the ledger in the paper.
- [ ] Archive the exploit PoCs (F8) and the final DomAudit analyzer revision and corpus manifest (F6).
- [ ] Confirm `.env`, `sepolia-testnet-deployment/.env` and keys are not part of the archive (they were not copied here).
- [ ] Tag a release and mint a DOI (Zenodo) for the *Available* badge; replace `\artifacturl` in `paper/`.
