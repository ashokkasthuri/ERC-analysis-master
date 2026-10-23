"""Frozen-oracle regression: the cleaned package must equal the original research code.

Runs both implementations on the synthetic examples, the 941 labelled contracts and every ``*.sol`` under
``$ERCAUDIT_CORPUS`` (default: the Avalanche corpus of the legacy tree, 103 contracts), and
requires identical requirement flags, callee lists and verdicts.
"""
import os
from pathlib import Path

import pytest

from legacy_baseline import DEFAULT_LEGACY, legacy_analyze, load_legacy
from ercaudit.batchaudit.analyzer import analyze_source

ROOT = Path(__file__).resolve().parents[1]
CORPUS = Path(os.environ.get(
    "ERCAUDIT_CORPUS", ROOT / "legacy/erc-classify-original/DATA/ERC1155-avalanche/avalanche_ERC1155"))

pytestmark = pytest.mark.skipif(not DEFAULT_LEGACY.exists(), reason="legacy research script not present")


def _key(result):
    if "error" in result:
        return ("error", result["error"])
    return [(i["function"], i["implementation_location"], i["requirements"], i["internal_calls"],
             i["all_requirements_met"], i["some_requirements_met"]) for i in result["all_implementations"]]


GROUND_TRUTH_SOURCES = ROOT / "data/ground_truth/batchaudit/sources"


def _files():
    files = sorted((ROOT / "examples" / "batch").glob("*.sol"))
    for corpus in (CORPUS, GROUND_TRUTH_SOURCES):
        if corpus.exists():
            files += sorted(corpus.rglob("*.sol"))
    return files


def test_identical_to_original():
    module = load_legacy()
    files = _files()
    assert files
    mismatches = []
    for f in files:
        code = f.read_text(encoding="utf-8")
        if _key(legacy_analyze(module, code)) != _key(analyze_source(code)):
            mismatches.append(f.name)
    assert not mismatches, mismatches
