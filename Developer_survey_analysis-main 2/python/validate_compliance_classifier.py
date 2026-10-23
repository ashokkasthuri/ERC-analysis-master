"""Validate the substring-based ERC classifier (ERCclassification copy.py logic)
against an opcode-aligned disassembly of the dispatcher."""
import sys, json, glob, os
from math import sqrt
from collections import Counter, defaultdict
import pandas as pd

ROOT = sys.argv[1]
SO = f"{ROOT}/legacy/erc-classify-original/server_output"
files = {
 "ethereum": [f"{SO}/top50_processed_ethereum_deduplicated_results.csv", f"{SO}/top10_processed_ethereum_deduplicated_results.csv",
              f"{ROOT}/Developer_survey_analysis-main 2/Data/erc_classification_results.csv"],
 "bnb": [f"{SO}/top10_processed_binance_deduplicated_results.csv"],
 "polygon": [f"{SO}/top50_processed_deduplicated_polygon.csv", f"{SO}/top10_processed_deduplicated_polygon.csv"],
 "avalanche": [f"{SO}/top10_processed_deduplicated_avalanche.csv"],
}
cfg = json.load(open(f"{ROOT}/Developer_survey_analysis-main 2/Json/erc_config_top50.json"))

rows, seen = [], set()
for chain, fs in files.items():
    for f in fs:
        df = pd.read_csv(f, usecols=["address", "bytecode"])
        for a, b in zip(df.address, df.bytecode):
            if not isinstance(b, str) or len(b) < 10 or b in seen: continue
            seen.add(b); rows.append((chain, a, b.lower()))
print("unique bytecodes:", len(rows), Counter(c for c, _, _ in rows))

def pct(code, sels):            # original pipeline: hex substring search
    if not sels: return 0
    return 100 * sum(s.lower() in code for s in sels) / len(sels)

def disasm(code):               # reference: opcode-aligned dispatcher selectors
    b = bytes.fromhex(code[2:] if code.startswith("0x") else code)
    ops, i = [], 0
    while i < len(b):
        op = b[i]
        if 0x60 <= op <= 0x7f:
            n = op - 0x5f; ops.append((op, b[i+1:i+1+n])); i += 1 + n
        else:
            ops.append((op, None)); i += 1
    sels = set()
    for k, (op, arg) in enumerate(ops):
        if 0x60 <= op <= 0x63 and arg:                       # PUSH1..PUSH4
            if 0x14 in [o for o, _ in ops[k+1:k+4]]:         # followed by EQ
                sels.add(arg.rjust(4, b"\0").hex())
    return sels

def wilson(x, n, z=1.959964):
    if n == 0: return (0, 0)
    p = x/n; d = 1+z*z/n; c = (p+z*z/(2*n))/d; h = z*sqrt(p*(1-p)/n+z*z/(4*n*n))/d
    return round(100*(c-h), 1), round(100*(c+h), 1)

def classify(code, thr):
    flags = {}
    for erc, c in cfg.items():
        s = c.get("selectors", [])
        p = pct(code, s)
        if p == 100: continue
        if p > thr: flags[erc] = [x for x in s if x.lower() not in code]
    return flags

# --- main run at 70% ---
tp = fp = 0; fp_reasons = Counter(); pair_tp = pair_fp = 0
flag_contracts = 0; per_chain = defaultdict(lambda: [0, 0, 0])   # n, flagged, falseflag
leading_zero_fp = Counter()
for chain, addr, code in rows:
    per_chain[chain][0] += 1
    fl = classify(code, 70)
    if not fl: continue
    flag_contracts += 1; per_chain[chain][1] += 1
    ref = disasm(code)
    confirmed = False
    for erc, missing in fl.items():
        truly_missing = [m for m in missing if m.lower() not in ref]
        if truly_missing:
            pair_tp += 1; confirmed = True
        else:
            pair_fp += 1
            for m in missing:
                leading_zero_fp[(erc, m)] += 1
    if confirmed: tp += 1
    else: fp += 1; per_chain[chain][2] += 1

n = tp + fp
print(f"\nflagged contracts: {n}  confirmed: {tp}  false flags: {fp}")
print(f"contract-level precision: {100*tp/n:.1f}%  Wilson95: {wilson(tp, n)}")
print(f"(contract,ERC) pairs: confirmed {pair_tp}, false {pair_fp}, precision {100*pair_tp/(pair_tp+pair_fp):.1f}% {wilson(pair_tp, pair_tp+pair_fp)}")
print("per chain [n, flagged, false]:", dict(per_chain))
print("false-flag selectors:", leading_zero_fp.most_common(10))

# --- sensitivity ---
for thr in (60, 70, 80, 90):
    print(f"threshold {thr}%: flagged contracts =", sum(1 for _, _, c in rows if classify(c, thr)))

# --- known-compliant OpenZeppelin reference bytecode ---
GT = f"{ROOT}/legacy/erc-classify-original/DATA/OpenZepllin-erc_source_code_ground_truth"
print("\nOpenZeppelin reference contracts:")
for erc in ("ERC20", "ERC721", "ERC1155"):
    for f in glob.glob(f"{GT}/{erc}/*_bin_*") + glob.glob(f"{GT}/{erc}/*.hex"):
        code = open(f).read().strip().lower()
        s = cfg[erc]["selectors"]
        print(f"  {erc} {os.path.basename(f)[:40]}: substring={pct(code, s):.0f}%  disasm={100*sum(x in disasm(code) for x in s)/len(s):.0f}%",
              "missing(substr):", [x for x in s if x not in code])

print("\n--- flagged ERC distribution (70%) ---")
dist = Counter(); full = Counter(); nsel = {e: len(c.get("selectors", [])) for e, c in cfg.items()}
for _, _, code in rows:
    for e, c in cfg.items():
        p = pct(code, c.get("selectors", []))
        if p == 100: full[e] += 1
        elif p > 70: dist[e] += 1
for e, k in dist.most_common(12): print(f"  {e}: flagged {k}, full {full[e]}, #selectors {nsel[e]}")
print("full matches:", full.most_common(8))
# flagged for a standard the contract does not fully implement any base of
core = ["ERC20", "ERC721", "ERC1155"]
cf = Counter()
for _, _, code in rows:
    for e in core:
        p = pct(code, cfg[e]["selectors"])
        if 70 < p < 100: cf[e] += 1
print("core-standard flags:", cf, " of", len(rows))

print("\n=== CORE STANDARDS (paper Table: ERC-20/721/1155) ===")
for e in core:
    s = cfg[e]["selectors"]
    ident = flag = conf = 0; zero_byte = 0
    for _, _, code in rows:
        p = pct(code, s)
        if p > 70: ident += 1
        if 70 < p < 100:
            flag += 1
            ref = disasm(code)
            if any(m not in ref for m in s if m not in code): conf += 1
            else: zero_byte += 1
    print(f"{e}: identified {ident}, flagged {flag}, confirmed {conf}, false {zero_byte}",
          f"precision {100*conf/flag:.1f}% {wilson(conf, flag)}" if flag else "")
    lz = [x for x in s if x.startswith("00")]
    print("   selectors with leading zero byte:", lz)

print("\n=== EXTENSION FLAGS: is any extension-specific selector present? ===")
base = set().union(*(set(cfg[e]["selectors"]) for e in ("ERC20", "ERC721", "ERC1155", "ERC165") if e in cfg))
ext_flags = ext_spurious = 0
for _, _, code in rows:
    for e, c in cfg.items():
        if e in core: continue
        s = c.get("selectors", []); p = pct(code, s)
        if 70 < p < 100:
            own = [x for x in s if x not in base]
            ext_flags += 1
            if own and not any(x in code for x in own): ext_spurious += 1
print(f"extension flags {ext_flags}; with none of the extension's own selectors {ext_spurious} ({100*ext_spurious/ext_flags:.1f}%)")

# contract-level flags if a candidate must contain >=1 extension-specific selector
def classify_strict(code, thr=70):
    out = {}
    for e, c in cfg.items():
        s = c.get("selectors", []); p = pct(code, s)
        if thr < p < 100:
            own = [x for x in s if x not in base]
            if e in core or not own or any(x in code for x in own): out[e] = 1
    return out
strict = [classify_strict(c) for _, _, c in rows]
k = sum(1 for f in strict if f)
print(f"contracts flagged with distinguishing-selector rule: {k}/{len(rows)} ({100*k/len(rows):.1f}%)")

print("\n=== STRICT RULE: sensitivity and precision ===")
for thr in (60, 70, 80, 90):
    print(f"  threshold {thr}%: {sum(1 for _,_,c in rows if classify_strict(c, thr))}")
pairs = conf = 0; cont = cont_ok = 0
for _, _, code in rows:
    f = classify_strict(code)
    if not f: continue
    ref = disasm(code); cont += 1; ok = False
    for e in f:
        s = cfg[e]["selectors"]; pairs += 1
        if any(m not in ref for m in s if m not in code): conf += 1; ok = True
    cont_ok += ok
print(f"  pairs {pairs}, confirmed {conf}, precision {100*conf/pairs:.1f}% {wilson(conf,pairs)}")
print(f"  contracts {cont}, confirmed {cont_ok}, precision {100*cont_ok/cont:.1f}% {wilson(cont_ok,cont)}")
