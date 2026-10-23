"""LLM-assisted second opinion on domain-construction facts (R1-R8).

The regex analyzer (:mod:`ercaudit.domaudit.analyzer`) extracts domain-construction facts with
patterns over the raw source text. This module asks an LLM to extract the *same* eight facts
independently, from the specification rather than from the regex, and reports where the two
signals agree or disagree. It is a validation aid, not a replacement: a disagreement is a
candidate for manual review, not automatically "the LLM is right."

Design goals, given this is an additive check rather than the primary detector:
  - No new hard dependency: a single POST via ``requests`` to whichever provider is configured.
  - Opt-in and side-effect-free until called: no network access happens by importing this module.
  - Deterministic-ish and auditable: the prompt embeds the same rule text as Table I of the paper,
    the model is asked for strict JSON, and every verdict must carry a short quote of evidence.
  - Cheap by default: truncates very large flattened sources to the parts likely to matter
    (domain/permit/constructor/initializer regions) before sending them to the API.

Usage::

    from ercaudit.domaudit.llm_verifier import cross_check_file
    report = cross_check_file(Path("Token.sol"))
    print(report["agreement_pct"], report["disagreements"])

Environment variables:
    LLM_PROVIDER        "anthropic" (default) or "openai"
    LLM_MODEL           model id; default is provider-specific (see PROVIDER_DEFAULTS)
    ANTHROPIC_API_KEY / OPENAI_API_KEY
"""
from __future__ import annotations

import json
import os
import re
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Dict, List, Optional

from .analyzer import analyze_domain_separator_construction
from .rules import CATEGORY_TO_PAPER, PAPER_RULES

# --------------------------------------------------------------------------
# The eight rules, restated for the LLM exactly as Table I of the paper defines them.
# Keeping this text next to CATEGORY_TO_PAPER (the regex side) is deliberate: if one is edited,
# a reviewer diffing the file sees both definitions together.
# --------------------------------------------------------------------------

RULE_DEFINITIONS: Dict[str, str] = {
    "R1": "Missing Domain Separator: the digest checked by ecrecover is not bound to an EIP-712 "
          "domain separator or EIP712Domain typehash at all (no DOMAIN_SEPARATOR, no \\x19\\x01 framing).",
    "R2": "Missing chainId: the domain construction does not include a chain identifier, even though "
          "the protocol appears to intend chain-bound signatures.",
    "R3": "Incorrect/Hardcoded chainId: the domain uses a literal/constant chain id instead of "
          "block.chainid or chainid(), and nothing suggests this is an intentional fixed-chain design.",
    "R4": "Missing verifyingContract: the domain construction does not include a verifier/contract "
          "identity field at all.",
    "R5": "Incorrect/Hardcoded verifyingContract: the domain binds to an address other than the "
          "effective verifier (not address(this), and not an intentionally documented external verifier "
          "or proxy pattern).",
    "R6": "Stale Domain Freshness: a domain separator is computed once (e.g. in a constructor or "
          "initializer) and cached, and permit()/signature verification uses the cached value directly "
          "without recomputing or invalidating it after a chain/verifier context change.",
    "R7": "Missing Logical Disambiguator: the contract appears to manage multiple independent "
          "authorization subdomains (pools, vaults, markets, modules) but the signed message/domain does "
          "not include a field that distinguishes them.",
    "R8": "Ineffective Salt: the domain uses a salt field for logical-domain separation, but the salt is "
          "zero, a hardcoded constant, or otherwise not unique per logical domain.",
}

PROVIDER_DEFAULTS = {
    "anthropic": {"model": "claude-haiku-4-5-20251001", "url": "https://api.anthropic.com/v1/messages"},
    "openai": {"model": "gpt-4o-mini", "url": "https://api.openai.com/v1/chat/completions"},
}

MAX_SOURCE_CHARS = 12_000  # keep prompts small and cheap; see _select_relevant_regions


# --------------------------------------------------------------------------
# Prompting
# --------------------------------------------------------------------------

def _select_relevant_regions(source: str, max_chars: int = MAX_SOURCE_CHARS) -> str:
    """Keep the whole file if it is small; otherwise keep permit/domain/constructor regions.

    Etherscan sources are sometimes hundreds of KB of flattened OpenZeppelin boilerplate. Sending
    all of it wastes tokens without adding signal; the domain-relevant code is always near a
    ``DOMAIN_SEPARATOR``, ``EIP712Domain``, ``permit``, ``constructor`` or ``initialize`` keyword.
    """
    if len(source) <= max_chars:
        return source

    keywords = ("DOMAIN_SEPARATOR", "EIP712Domain", "permit", "constructor", "initialize",
                "eip712Domain", "chainid", "verifyingContract", "salt")
    keep: List[str] = []
    used = 0
    for m in re.finditer("|".join(re.escape(k) for k in keywords), source, re.IGNORECASE):
        start, end = max(0, m.start() - 400), min(len(source), m.end() + 400)
        snippet = source[start:end]
        if used + len(snippet) > max_chars:
            break
        keep.append(snippet)
        used += len(snippet)
    return "\n/* ... elided ... */\n".join(keep) if keep else source[:max_chars]


def build_prompt(source: str) -> str:
    rules_text = "\n".join(f"- {rid}: {desc}" for rid, desc in RULE_DEFINITIONS.items())
    code = _select_relevant_regions(source)
    return f"""You are auditing a Solidity smart contract for EIP-712 / ERC-2612 signature-domain
construction correctness. For each of the eight rules below, decide whether the contract's source
VIOLATES it. Base your answer only on the code shown; if a fact is not decidable from this excerpt,
answer "unknown" rather than guessing.

Rules:
{rules_text}

Respond with ONLY a JSON object, no prose, no markdown fences, with this exact shape:
{{"R1": {{"violated": true|false|"unknown", "evidence": "short quote or paraphrase, <=25 words"}},
  "R2": {{...}}, "R3": {{...}}, "R4": {{...}}, "R5": {{...}}, "R6": {{...}}, "R7": {{...}}, "R8": {{...}}}}

Contract source (possibly excerpted):
```solidity
{code}
```"""


# --------------------------------------------------------------------------
# Provider calls
# --------------------------------------------------------------------------

class LLMError(RuntimeError):
    """Raised when the LLM call fails or returns unusable output."""


def _call_anthropic(prompt: str, model: str, api_key: str, timeout: float) -> str:
    import requests

    resp = requests.post(
        PROVIDER_DEFAULTS["anthropic"]["url"],
        headers={"x-api-key": api_key, "anthropic-version": "2023-06-01", "content-type": "application/json"},
        json={"model": model, "max_tokens": 1024, "messages": [{"role": "user", "content": prompt}]},
        timeout=timeout,
    )
    resp.raise_for_status()
    data = resp.json()
    return "".join(block.get("text", "") for block in data.get("content", []))


def _call_openai(prompt: str, model: str, api_key: str, timeout: float) -> str:
    import requests

    resp = requests.post(
        PROVIDER_DEFAULTS["openai"]["url"],
        headers={"Authorization": f"Bearer {api_key}", "content-type": "application/json"},
        json={"model": model, "messages": [{"role": "user", "content": prompt}], "temperature": 0},
        timeout=timeout,
    )
    resp.raise_for_status()
    data = resp.json()
    return data["choices"][0]["message"]["content"]


#: Swappable for tests: replace with a stub ``lambda prompt, model, api_key, timeout: "...json..."``.
LLMClient = None  # type: Optional[Any]


def call_llm(prompt: str, *, provider: Optional[str] = None, model: Optional[str] = None,
             timeout: float = 60.0) -> str:
    """Call the configured LLM provider and return its raw text response."""
    if LLMClient is not None:  # test/dry-run hook
        return LLMClient(prompt, model, None, timeout)

    try:
        from dotenv import load_dotenv
        load_dotenv()
    except ImportError:
        pass

    provider = provider or os.getenv("LLM_PROVIDER", "anthropic")
    if provider not in PROVIDER_DEFAULTS:
        raise LLMError(f"unknown LLM_PROVIDER {provider!r}; use 'anthropic' or 'openai'")
    model = model or os.getenv("LLM_MODEL", PROVIDER_DEFAULTS[provider]["model"])
    # OPENAI_API_TOKEN is this project's older convention (see legacy .env); accept either name.
    key_envs = ["ANTHROPIC_API_KEY"] if provider == "anthropic" else ["OPENAI_API_KEY", "OPENAI_API_TOKEN"]
    api_key = next((os.getenv(e) for e in key_envs if os.getenv(e)), None)
    if not api_key:
        raise LLMError(f"none of {key_envs} is set. Add one to .env or the environment.")

    caller = _call_anthropic if provider == "anthropic" else _call_openai
    try:
        return caller(prompt, model, api_key, timeout)
    except Exception as exc:  # noqa: BLE001 - surfaced as a typed, catchable error
        raise LLMError(f"{provider} call failed: {exc}") from exc


_INVALID_JSON_ESCAPE = re.compile(r'\\(?!["\\/bfnrtu])')


def _repair_invalid_escapes(json_text: str) -> str:
    """Models sometimes write evidence like "uses \\x19\\x01 prefix"; \\x is not a valid JSON
    escape, so double the backslash to make it a literal one instead of failing to parse."""
    return _INVALID_JSON_ESCAPE.sub(r"\\\\", json_text)


def parse_llm_verdict(text: str) -> Dict[str, Dict[str, Any]]:
    """Extract the JSON object from the model's response (tolerates stray text/fences/bad escapes)."""
    match = re.search(r"\{.*\}", text, re.DOTALL)
    if not match:
        raise LLMError(f"no JSON object found in LLM response: {text[:200]!r}")
    raw = match.group(0)
    try:
        data = json.loads(raw)
    except json.JSONDecodeError:
        try:
            data = json.loads(_repair_invalid_escapes(raw))
        except json.JSONDecodeError as exc:
            raise LLMError(f"could not parse LLM JSON ({exc}): {raw[:300]!r}") from exc
    for rule in PAPER_RULES:
        data.setdefault(rule, {"violated": "unknown", "evidence": ""})
    return data


# --------------------------------------------------------------------------
# Cross-checking against the regex analyzer
# --------------------------------------------------------------------------

def regex_rule_flags(regex_result: Dict[str, Any]) -> Dict[str, bool]:
    """Which of R1-R8 the regex analyzer's ``risk_category`` list implies (paper rule ids)."""
    fired = {CATEGORY_TO_PAPER[c][0] for c in regex_result.get("risk_category", []) if c in CATEGORY_TO_PAPER}
    return {rule: rule in fired for rule in PAPER_RULES}


@dataclass
class CrossCheckReport:
    file: str
    regex_rules: Dict[str, bool]
    llm_rules: Dict[str, Any]
    agreements: List[str] = field(default_factory=list)
    disagreements: List[Dict[str, Any]] = field(default_factory=list)
    unknowns: List[str] = field(default_factory=list)

    def as_dict(self) -> Dict[str, Any]:
        return {
            "file": self.file, "regex_rules": self.regex_rules, "llm_rules": self.llm_rules,
            "agreements": self.agreements, "disagreements": self.disagreements, "unknowns": self.unknowns,
            "agreement_rate": round(len(self.agreements) / max(1, len(self.agreements) + len(self.disagreements)), 3),
        }


def cross_check(source: str, file_label: str = "<source>", **llm_kwargs) -> CrossCheckReport:
    """Run the regex analyzer and the LLM extractor on the same source and diff their rule verdicts."""
    regex_result = analyze_domain_separator_construction(source)
    regex_rules = regex_rule_flags(regex_result)

    llm_rules = parse_llm_verdict(call_llm(build_prompt(source), **llm_kwargs))

    report = CrossCheckReport(file=file_label, regex_rules=regex_rules, llm_rules=llm_rules)
    for rule in PAPER_RULES:
        llm_verdict = llm_rules.get(rule, {}).get("violated")
        regex_verdict = regex_rules[rule]
        if llm_verdict == "unknown":
            report.unknowns.append(rule)
        elif bool(llm_verdict) == regex_verdict:
            report.agreements.append(rule)
        else:
            report.disagreements.append({
                "rule": rule, "regex": regex_verdict, "llm": llm_verdict,
                "llm_evidence": llm_rules.get(rule, {}).get("evidence", ""),
            })
    return report


def cross_check_file(path: Path, **llm_kwargs) -> Dict[str, Any]:
    source = Path(path).read_text(encoding="utf-8", errors="ignore")
    return cross_check(source, file_label=str(path), **llm_kwargs).as_dict()


def cross_check_directory(directory: Path, max_files: Optional[int] = None, **llm_kwargs) -> List[Dict[str, Any]]:
    """Run :func:`cross_check_file` over every ``*.sol`` under ``directory`` (sequential; LLM-rate-limited)."""
    files = sorted(Path(directory).rglob("*.sol"))
    if max_files:
        files = files[:max_files]
    reports = []
    for f in files:
        try:
            reports.append(cross_check_file(f, **llm_kwargs))
        except LLMError as exc:
            reports.append({"file": str(f), "error": str(exc)})
    return reports


def summarize_cross_check(reports: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Per-rule agreement rate and overall counts, for a paper table or an ablation appendix."""
    per_rule = {rule: {"agree": 0, "disagree": 0, "unknown": 0} for rule in PAPER_RULES}
    errors = 0
    for r in reports:
        if "error" in r:
            errors += 1
            continue
        for rule in r["agreements"]:
            per_rule[rule]["agree"] += 1
        for rule in r["unknowns"]:
            per_rule[rule]["unknown"] += 1
        for d in r["disagreements"]:
            per_rule[d["rule"]]["disagree"] += 1
    total_agree = sum(v["agree"] for v in per_rule.values())
    total_disagree = sum(v["disagree"] for v in per_rule.values())
    return {
        "files": len(reports), "errors": errors,
        "overall_agreement_rate": round(total_agree / max(1, total_agree + total_disagree), 3),
        "per_rule": per_rule,
    }
