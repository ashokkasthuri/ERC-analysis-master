#!/usr/bin/env python3
"""External launcher for GPTScan: fixes its broken -k wiring at runtime, without touching
any file inside baselines/tools/GPTScan. GPTScan's chatgpt_api.py does
`from config import ... GPT4_API` and then `openai.api_key = GPT4_API` -- it never reads the
OPENAI_API_KEY environment variable that its own -k flag sets (tasks.py sets os.environ but
chatgpt_api.py never looks at it). We patch config.GPT4_API / config.OPENAI_API_KEY here,
before tasks.simple_cli() lazily imports chatgpt_api, so our patched value is what gets bound.

Usage: baselines/venvs/gptscan/bin/python baselines/scripts/gptscan_launcher.py \
       -s <single .sol file or a real Hardhat/Truffle/Brownie project dir> -o <output.json>

Needs ANTHROPIC_API_KEY... no: OPENAI_API_KEY or OPENAI_API_TOKEN in the project's .env.
GPTScan only supports "Single file" or a real framework project for multi-file input -- an
arbitrary directory of unrelated flattened .sol files will fail to compile via crytic-compile;
run it one file at a time (see reproduce_gptscan_baseline.py).
"""
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from baseline_config import GPTSCAN_DIR, PROJECT_ROOT


def main():
    try:
        from dotenv import load_dotenv
        load_dotenv(PROJECT_ROOT / ".env")
    except ImportError:
        pass
    key = os.getenv("OPENAI_API_KEY") or os.getenv("OPENAI_API_TOKEN")
    if not key:
        print("No OPENAI_API_KEY/OPENAI_API_TOKEN found in environment/.env", file=sys.stderr)
        sys.exit(1)

    sys.path.insert(0, str(GPTSCAN_DIR))
    os.chdir(GPTSCAN_DIR)  # GPTScan's rule/jar loading uses relative paths

    import config
    config.GPT4_API = key
    config.OPENAI_API_KEY = key
    config.OPENAI_APIS = [key]

    # argv[1:] are passed straight to GPTScan's own argparse: -s <source> -o <output>.
    # We always append a dummy -k (required by argparse, but never actually read -- see above).
    sys.argv = ["main.py"] + sys.argv[1:] + ["-k", "unused-see-config-patch-above"]

    import tasks
    tasks.simple_cli()


if __name__ == "__main__":
    main()
