"""Load the *original* research script as a frozen regression oracle.

The original ``erc1155_safeBatchTransferFrom.py`` cannot analyse ERC-1155 as
shipped: ``extract_parameters_data_flow_analysis`` is defined twice and the
later ERC-20 ``transferFrom`` definition (line ~2615) shadows the batch one
(line ~190), so ``verify_erc1155_requirements`` raises ``KeyError: 'ids_param'``.
The published results were produced while the batch definition was in effect.
We therefore re-bind the *first* definition after import; nothing else in the
original file is modified.
"""
from __future__ import annotations

import contextlib
import importlib.util
import io
import os
import re
from pathlib import Path
from types import ModuleType

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_LEGACY = ROOT / "legacy" / "erc-classify-original" / "python" / "erc1155_safeBatchTransferFrom.py"


def load_legacy(path: str | os.PathLike | None = None) -> ModuleType:
    path = Path(path or os.environ.get("ERCAUDIT_LEGACY_SCRIPT", DEFAULT_LEGACY))
    spec = importlib.util.spec_from_file_location("legacy_batch", path)
    module = importlib.util.module_from_spec(spec)
    with contextlib.redirect_stdout(io.StringIO()):
        spec.loader.exec_module(module)

    # restore the first (batch) definition of extract_parameters_data_flow_analysis
    source = path.read_text(encoding="utf-8")
    first = re.search(
        r"def extract_parameters_data_flow_analysis\(target_func: Dict\) -> Dict:\n(?:.*\n)*?    \}\n",
        source)
    exec(first.group(0), module.__dict__)  # noqa: S102 - trusted local research file
    return module


def legacy_analyze(module: ModuleType, code: str) -> dict:
    with contextlib.redirect_stdout(io.StringIO()):
        try:
            return module.analyze_safeBatchTransfer_interprocedural_analysis(
                code, module_sig())
        except Exception as exc:  # the original raised inside analyze_directory's try/except
            return {"error": f"Error processing file: {exc}"}


def module_sig() -> str:
    return ("safeBatchTransferFrom(address from, address to, uint256[] memory ids, "
            "uint256[] memory amounts, bytes memory data)")
