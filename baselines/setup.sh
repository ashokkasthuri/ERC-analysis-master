#!/usr/bin/env bash
# Creates the three isolated virtualenvs the baseline scripts need, under baselines/venvs/
# (gitignored -- rebuild anytime with this script). Each tool gets its OWN venv: installing
# Mythril/SIGUARD (which vendor an old py-solc-x + pycryptodome combo) into the same venv as
# solc-select breaks solc-select's own pycryptodome import. Ask "why isn't SIGUARD finding
# anything" before you ask "why can't solc-select switch versions" if you skip this.
#
# Usage: bash baselines/setup.sh
set -euo pipefail
cd "$(dirname "$0")"

echo "== solc venv (Slither + solc-select) =="
python3 -m venv venvs/solc
venvs/solc/bin/pip install -q --upgrade pip
venvs/solc/bin/pip install -q slither-analyzer solc-select
venvs/solc/bin/solc-select install 0.8.20 0.8.17 0.8.9 0.8.24 0.7.6 0.6.12 0.5.17 0.4.24 0.8.26 0.8.4
venvs/solc/bin/solc-select use 0.8.20

echo "== siguard venv =="
python3 -m venv venvs/siguard
venvs/siguard/bin/pip install -q --upgrade pip
venvs/siguard/bin/pip install -q -e tools/Siguard

echo "== gptscan venv (needs python3.10+; brew install python@3.10 if missing) =="
PY310="$(command -v python3.10 || true)"
if [ -z "$PY310" ]; then
  echo "python3.10 not found on PATH -- install it first (e.g. brew install python@3.10)"; exit 1
fi
"$PY310" -m venv venvs/gptscan
venvs/gptscan/bin/pip install -q --upgrade pip
venvs/gptscan/bin/pip install -q "setuptools<81"          # falcon-analyzer needs pkg_resources; setuptools>=81 dropped it
venvs/gptscan/bin/pip install -q -r tools/GPTScan/requirements.txt
venvs/gptscan/bin/pip install -q python-dotenv

echo
echo "Done. Sanity check:"
venvs/solc/bin/slither --version
venvs/siguard/bin/python tools/Siguard/sigu --help > /dev/null && echo "siguard: ok"
venvs/gptscan/bin/python -c "import openai, falcon; print('gptscan deps: ok')"
