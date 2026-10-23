#!/usr/bin/env bash
# Copies the 50 sampled R3 files (listed in files_from.txt) from the research server,
# keeping the <chain>/verified_sources/<year>/ layout under data/R3_review/files/.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p files
rsync -av --files-from=files_from.txt \
  "user@server:~/corpus/smart-contract-data-source/etherscan_verified_sources/" \
  files/
echo "copied: $(find files -name '*.sol' | wc -l | tr -d ' ') files"
