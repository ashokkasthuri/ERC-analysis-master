# Regex review set: R2/R3 (chain binding) and R4/R5 (verifier binding)

Pulled from `data/ground_truth/domaudit/precision_sample_200/manifest.csv`, same local
corpus used for the baseline comparison — no server access needed.

Rule mapping (from `ercaudit/domaudit/rules.py`):
- R2 = `missing_chainId`, R3 = `hardcoded_chainId` (class C2, chain binding)
- R4 = `missing_verifyingContract`, R5 = `incorrect_verifyingContract` / `hardcoded_verifier` (class C3, verifier binding)

Where to look in VS Code:
- Regex patterns: `ercaudit/domaudit/analyzer.py` — chain-binding checks around lines 807-823,
  verifier-binding checks around lines 813-834.
- Rule-name mapping: `ercaudit/domaudit/rules.py` (`CATEGORY_TO_PAPER`).

To re-check any file after editing the regex:
```python
from ercaudit.domaudit.analyzer import analyze_domain_separator_construction
from ercaudit.domaudit.rules import paper_rules
r = analyze_domain_separator_construction(open("data/regex_review/C2_chain_binding_R2_R3/<file>.sol").read())
print(paper_rules(r), r["risk_category"])
```

## Fixes applied this session (all in `ercaudit/domaudit/analyzer.py`)

1. **EIP-191 prefix, numeric-literal form** — added `uint16\s*\(\s*0x1901\s*\)` alternative to
   `has_eip191_prefix` (Syncus.sol used `uint16(0x1901)` instead of `\x19\x01`).
2. **Constructor calling a generic domain-builder helper** — `extract_domain_construction_contexts`
   now also accepts a constructor body when it calls `computeDomainSeparator`/`buildDomainSeparator`/
   `hashEIP712Domain`/`_domainSeparatorV4`/`domainSeparator`, not just when `"keccak256"` appears
   literally in the constructor text (RebateDistributor.sol delegates to an external library).
3. **`Seperator` misspelling** — `is_domain_separator_function_name` now also matches the common
   misspelling `domainseperator`, so functions like `_setDomainSeperator` get their bodies collected.
4. **Salt-encodes-chainId pattern** — added `salt_bound_to_chain` exception to the R2 check: when
   the typehash uses a `bytes32 salt` field (no dedicated `chainId` field) and that salt is built
   from a dynamic chain id, R2 no longer fires (StakingRewards.sol's Polygon/Matic-style
   `EIP712Base` with `salt = bytes32(getChainId())`).
5. **Assembly-opcode dynamic binding** — added `has_assembly_dynamic_domain_construction()`: the
   OZ-typehash branch's dynamic-binding check now also accepts bare assembly `chainid()`/`address()`
   opcodes co-occurring with `mstore(` in the same assembly block, not just Solidity-level
   `block.chainid`/`address(this)` text (SimpleFactory.sol builds its domain hash in raw assembly).
6. **`has_permit_implementation` required a non-empty body** — previously matched any
   `function permit(...) { ... }` including empty-bodied ABI stubs (`{}`); now extracts the inner
   block and requires actual content. (First attempt had a bug — `extract_balanced_block` returns
   the whole `function ... { }` text, not just the inner body, so the naive brace-strip check was
   always non-empty; fixed by slicing from the first `{` to the matching `}`.)
7. **`has_hex1901_assembly_digest` broadened** — now also accepts the EIP-191 header as a
   left-aligned 32-byte word (`mstore(ptr, 0x1901000...000)`), not just `hex"1901"`, and accepts
   decimal offsets (`2`, `34`, `66`) alongside hex (`0x02`, `0x22`, `0x42`) — Dollar.sol's
   `hashEIP712Message` used the padded-word/decimal-offset form.

## C2_chain_binding_R2_R3/ (10 files) — current live results

| File | Sample | Chain | Rules now | Verdict |
|---|---|---|---|---|
| 041_..._Coco.sol | S041 | Ethereum | R3, R6 | unreviewed |
| 047_..._Erc20Token.sol | S047 | Ethereum | R3, R6 | unreviewed |
| 049_..._Hay.sol | S049 | Binance | R3, R6 | unreviewed |
| 050_..._OfficialTokenBridge.sol | S050 | Binance | R2, R3, R4 | unreviewed (triple overlap — stress test) |
| 052_..._AiDatify.sol | S052 | Binance | R3, R7 | unreviewed |
| **058_..._RebateDistributor.sol** | S058 | Avalanche | **none** | **fixed** — `block.chainid`/`address(this)` correctly passed to `SignatureVerifier.computeDomainSeparator(...)` in the constructor; was R3+R5 (fix #2) |
| **059_..._StakingRewards.sol** | S059 | Polygon | **none** | **fixed** — legit Polygon/Matic `EIP712Base`, chainId carried in the `salt` field via `bytes32(getChainId())`; was R2 (fixes #3+#4) |
| 063_..._CARouter.sol | S063 | Polygon | R2 | unreviewed |
| 077_..._RouterPayToken.sol | S077 | Polygon | R3, R6 | unreviewed |
| 170_..._SwapContract.sol | S170 | Binance (C5) | R2, R3, R6, R7 | unreviewed (heaviest overlap in the sample) |

## C3_verifier_binding_R4_R5/ (10 files) — current live results

| File | Sample | Chain | Rules now | Verdict |
|---|---|---|---|---|
| **081_..._SimpleFactory.sol** | S081 | Ethereum | **none** | **fixed** — domain hash built in inline assembly via `mstore(..., chainid())`/`mstore(..., address())`; `permit` is an empty ABI stub, not a real implementation; was R1+R5 (fixes #5+#6) |
| 084_..._SafetyModuleV2.sol | S084 | Ethereum | R5 | unreviewed |
| **085_..._Dollar.sol** | S085 | Ethereum | **none** | **fixed** — `LibEIP712.hashEIP712Domain(name(), EIP712_VERSION, Constants.getChainId(), address(this))` correctly binds verifyingContract (fix #2); EIP-191 header is a padded-word `mstore` with decimal offsets in `hashEIP712Message` (fix #7); was R5+R1 |
| **086_..._Ethereum_SpokePool.sol** | S086 | Ethereum | R4 | **confirmed TP, by design** — `EIP712CrossChainUpgradeable._domainSeparatorV4(originChainId)`/`_hashTypedDataV4` are actively called from `SpokePool` (lines 5685, 5718) for cross-chain relay-signature verification; the typehash deliberately omits `verifyingContract` so the domain stays valid across per-chain SpokePool deployments. Not a permit flow, not dead vendored code, not a regex bug — genuinely missing verifier binding, whether that's an intentional Across Protocol tradeoff or a real risk is a judgment call for the paper, not the tool. |
| 088_..._ExchangeBlocks.sol | S088 | Ethereum | R5 | **suspected FP** — correctly calls a generic `EIP712.hash(EIP712.Domain(..., address(this)))` library; analyzer likely flagged the library definition, not the call site (same shape as fix #2, but the library's own name doesn't match the domain-builder pattern — not yet fixed) |
| 089_..._SimonsCat.sol | S089 | Ethereum | R5 | unreviewed |
| 093_..._LimitOrderFacet.sol | S093 | Binance | R3, R5 | unreviewed (cross-check vs. C2 set) |
| 096_..._SwapERC20.sol | S096 | Avalanche | R5, R6 | unreviewed |
| 105_..._NibblVault.sol | S105 | Polygon | R5 | unreviewed |
| 161_..._FacetEtherBridgeV6.sol | S161 | Ethereum (C5) | R8 | unreviewed — was R8+R2+R4, now only R8 (R2/R4 cleared as a side effect of fixes #2/#3, not yet manually verified) |

**Not yet fixed, same root cause as 058/085**: `088_ExchangeBlocks.sol` uses a generic
`EIP712.hash(...)` library call analogous to `LibEIP712.hashEIP712Domain(...)`, but the library
function's own name doesn't match `computeDomainSeparator`/`buildDomainSeparator`/`hashEIP712Domain`/
`_domainSeparatorV4`/`domainSeparator`, so fix #2's constructor-chunk broadening doesn't pick up its
call site. Also relevant to three other `Dollar.sol` addresses not copied here:
`0x605d26fbd5be761089281d5cec2ce86eea667109` (S087) and `0xafa3c44fb3d05181aa1e3cea7434f079ffaaae4f`
(S091) — same `LibEIP712.hashEIP712Domain(..., address(this))` pattern as S085, should now also be
fixed by #2/#7 if re-checked.

## How `manual_rule` / `manual_label_TP_FP_FN_TN` columns work

`manifest.csv` has empty `manual_label_TP_FP_FN_TN` / `false_positive_reason` columns for
every row above. As you review each remaining file, consider filling those columns in the
manifest (or a copy of it) so the corrections feed back into the precision numbers, not just
the regex.
