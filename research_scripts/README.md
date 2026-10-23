# Research scripts (verbatim, organised by role)

Unmodified copies of the original research scripts, grouped by purpose. Nothing here is imported by the
`ercaudit` package; it is kept because it documents *how the data behind the papers was collected and
post-processed*. A byte-identical copy of the whole original tree is in `../legacy/erc-classify-original/`.

| Folder | Contents | Superseded by |
|---|---|---|
| `core_original/` | `erc1155_safeBatchTransferFrom.py`, `erc1155_safeBatch_TXNanalysis.py`, `domain_separator_analyzer{,_corrected}.py` | `ercaudit/` (cleaned, regression-tested) |
| `data_collection/` | Etherscan V2 / BigQuery downloaders for bytecode, verified sources, EIP-matched deployments | - (needs API keys) |
| `spec_and_classification/` | selector/topic config builders (`GetSelectors*.py`), Rattle-based ERC classification, ground-truth builders | `ercaudit/spec/selectors.py` (Phase 1) |
| `analysis_and_plots/` | adoption-trend figures, result aggregation | `scripts/` |
| `survey_studies/` | developer-survey / interview analysis | - |
| `symbolic_and_poc/` | greed-based symbolic probes and the Sepolia signing experiment (`erc712-signature-test.py`; reads keys from a local `.env`, never commit one) | - |
| `misc/` | scratch crawlers and slide generators | - |

Several scripts contain absolute paths of the original machines (`<home>/...`, `<home>/...`);
they document the pipeline and are not meant to run unchanged.
