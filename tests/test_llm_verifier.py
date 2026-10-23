"""Tests for the LLM cross-check layer, using a stub client (no network, no API key needed).

A real API call is exercised only if ANTHROPIC_API_KEY or OPENAI_API_KEY is set in the
environment; that one test is skipped otherwise, so `make test` stays offline and free.
"""
import json
import os

import pytest

from ercaudit.domaudit import llm_verifier as lv

PERMIT_REPLAYABLE = (
    "<repo>/examples/domain/permit_replayable.sol"
)
PERMIT_SAFE = "<repo>/examples/domain/permit_safe.sol"


def _stub_json(overrides=None):
    verdict = {r: {"violated": False, "evidence": ""} for r in lv.PAPER_RULES}
    verdict.update(overrides or {})
    return json.dumps(verdict)


def test_prompt_contains_all_rule_definitions_and_truncates_large_sources():
    prompt = lv.build_prompt("contract C { function permit() public {} }")
    for rule in lv.PAPER_RULES:
        assert rule in prompt
    huge = "// filler\n" * 5000 + "function permit() public { DOMAIN_SEPARATOR; }"
    truncated = lv._select_relevant_regions(huge, max_chars=500)
    assert len(truncated) < len(huge)
    assert "permit" in truncated


def test_parse_llm_verdict_fills_missing_rules_and_tolerates_prose_wrapping():
    text = "Here you go:\n```json\n" + _stub_json({"R3": {"violated": True, "evidence": "chainid=1"}}) + "\n```"
    parsed = lv.parse_llm_verdict(text)
    assert parsed["R3"]["violated"] is True
    assert set(parsed) == set(lv.PAPER_RULES)


def test_parse_llm_verdict_raises_llmerror_on_garbage():
    with pytest.raises(lv.LLMError):
        lv.parse_llm_verdict("no json here at all")


def test_parse_llm_verdict_repairs_invalid_backslash_escapes():
    # real models sometimes write \x19\x01 in prose evidence, which is not valid JSON
    text = '{"R1": {"violated": true, "evidence": "digest uses \\x19\\x01 framing"}}'
    parsed = lv.parse_llm_verdict(text)
    assert parsed["R1"]["violated"] is True
    assert "x19" in parsed["R1"]["evidence"]


def test_regex_rule_flags_matches_analyzer_categories():
    from ercaudit.domaudit.analyzer import analyze_domain_separator_construction

    result = analyze_domain_separator_construction(open(PERMIT_REPLAYABLE).read())
    flags = lv.regex_rule_flags(result)
    assert flags["R3"] and flags["R5"] and flags["R6"]  # matches the earlier documented example
    assert not flags["R1"]


def test_cross_check_reports_agreement_and_disagreement(monkeypatch):
    # LLM agrees with the regex layer on R3/R5/R6, disagrees on R1, and is unsure on R7.
    def fake_client(prompt, model, api_key, timeout):
        return _stub_json({
            "R1": {"violated": True, "evidence": "no domain separator visible to me"},
            "R3": {"violated": True, "evidence": "chainId is a literal"},
            "R5": {"violated": True, "evidence": "verifier != address(this)"},
            "R6": {"violated": True, "evidence": "cached in constructor"},
            "R7": {"violated": "unknown", "evidence": "cannot tell from this excerpt"},
        })

    monkeypatch.setattr(lv, "LLMClient", fake_client)
    report = lv.cross_check_file(PERMIT_REPLAYABLE)
    assert report["file"].endswith("permit_replayable.sol")
    assert {"R3", "R5", "R6"} <= set(report["agreements"])
    assert any(d["rule"] == "R1" for d in report["disagreements"])
    assert "R7" in report["unknowns"]
    assert 0.0 <= report["agreement_rate"] <= 1.0


def test_cross_check_directory_and_summary(monkeypatch):
    monkeypatch.setattr(lv, "LLMClient", lambda *a, **k: _stub_json())
    domain_dir = "<repo>/examples/domain"
    reports = lv.cross_check_directory(domain_dir)
    assert len(reports) == 2
    summary = lv.summarize_cross_check(reports)
    assert summary["files"] == 2
    assert set(summary["per_rule"]) == set(lv.PAPER_RULES)


def test_call_llm_without_api_key_raises_clear_error(monkeypatch):
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
    monkeypatch.delenv("OPENAI_API_KEY", raising=False)
    monkeypatch.setattr(lv, "LLMClient", None)
    with pytest.raises(lv.LLMError, match="ANTHROPIC_API_KEY"):
        lv.call_llm("hello", provider="anthropic")


@pytest.mark.skipif(
    not (os.getenv("ANTHROPIC_API_KEY") or os.getenv("OPENAI_API_KEY")),
    reason="no LLM API key set; this test makes a real network call",
)
def test_real_llm_call_smoke():
    report = lv.cross_check_file(PERMIT_SAFE)
    assert set(report["regex_rules"]) == set(lv.PAPER_RULES)
