"""Shared paths for the baseline-comparison scripts.

Layout assumed (all relative to this file's parent's parent, i.e. ``baselines/``):

    baselines/
      tools/{Siguard,GPTScan,CrySol}/   vendored tool source (unmodified)
      venvs/{siguard,gptscan,solc}/     per-tool virtualenvs (created by setup.sh, gitignored)
      scripts/                          this file and the reproduce_*.py drivers
      results/                          output JSONs

Run ``bash baselines/setup.sh`` once to create the three venvs before using these scripts.
See ``baselines/README.md`` for exact versions and the reasons each tool needs its own venv.
"""
from pathlib import Path

BASELINES_DIR = Path(__file__).resolve().parents[1]
PROJECT_ROOT = BASELINES_DIR.parent

TOOLS_DIR = BASELINES_DIR / "tools"
VENVS_DIR = BASELINES_DIR / "venvs"
RESULTS_DIR = BASELINES_DIR / "results"

SIGUARD_DIR = TOOLS_DIR / "Siguard"
SIGUARD_SCRIPT = SIGUARD_DIR / "sigu"
SIGUARD_PYTHON = VENVS_DIR / "siguard" / "bin" / "python"

GPTSCAN_DIR = TOOLS_DIR / "GPTScan" / "src"
GPTSCAN_PYTHON = VENVS_DIR / "gptscan" / "bin" / "python"

SOLC_SELECT = VENVS_DIR / "solc" / "bin" / "solc-select"
SOLC_BIN_DIR = VENVS_DIR / "solc" / "bin"

# The 941-contract labelled corpus this artifact ships (see data/ground_truth/batchaudit and
# data/ground_truth/domaudit). Point CORPUS_DIR at whichever one you're comparing against.
DEFAULT_DOMAUDIT_CORPUS = PROJECT_ROOT / "data/ground_truth/domaudit/precision_sample_200/files"

SOLC_CANDIDATES = ["0.8.20", "0.8.17", "0.8.9", "0.8.24", "0.7.6", "0.6.12", "0.5.17", "0.4.24", "0.8.26", "0.8.4"]
