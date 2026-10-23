# What is not in this repository

This repository holds the code, the analysis outputs, and the labelled samples behind the DomAudit study. A few things are left out on purpose.

| Withheld | Why |
|---|---|
| `results/onchain/` (per-contract on-chain verification records) | They list the addresses of contracts with confirmed defects. We release them after the maintainers have been notified. |
| Source and name of 26 contracts whose `permit` never verifies a signature | Anyone could set any holder's allowance on these tokens. Their addresses appear as `0xredacted...` in the result files and their sample files are removed. |
| `legacy/`, `baselines/venvs/`, `baselines/tools/` | Very large (about 2.7 GB). They hold the original research code, third-party tool environments, and old runs. |
| `results/old_v*/`, `results/rerun/` | Superseded intermediate runs. |
| Raw developer-survey responses and the paper sources under review | Participant data, and the manuscript under double-blind review. |
| `.env` and API keys | Secrets. Copy `.env.example` and add your own Etherscan and Allium keys. |

Local paths and usernames in scripts and manifests are replaced by placeholders such as `<repo>` and `<corpus-root>`.
