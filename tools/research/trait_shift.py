#!/usr/bin/env python3
"""Mean genotype change (year 10 - year 1) per locus, pooled across seeds, for v1 vs
neutral runs; only species with n >= 30 living in both years of a seed.
usage: trait_shift.py V1_DIR NEUTRAL_DIR seeds..."""
import json, sys, statistics as st
LOCI = ["size", "speed", "drought", "fertility", "longevity", "aggression", "awareness", "camouflage", "metabolism"]
def shifts(d, seeds):
    out = {}
    for s in seeds:
        rows = {}
        for l in open(f"{d}/{s}/annual.jsonl"):
            r = json.loads(l); rows[(r["year"], r["sp"])] = r
        last = max(y for y, _ in rows)
        for (y, sp), r in rows.items():
            if y != 1: continue
            b = rows.get((last, sp))
            if not b or r["traits"]["size"]["n"] < 30 or b["traits"]["size"]["n"] < 30: continue
            for k in LOCI:
                out.setdefault(sp, {}).setdefault(k, []).append(b["traits"][k]["mean"] - r["traits"][k]["mean"])
    return out
v, n, seeds = sys.argv[1], sys.argv[2], sys.argv[3:]
A, B = shifts(v, seeds), shifts(n, seeds)
print("| locus | v1: mean shift (species x seeds) | v1: share positive | neutral: mean shift | neutral: share positive | v1 species with same-sign shift in every seed |")
print("|---|---:|---:|---:|---:|---|")
for k in LOCI:
    a = [x for sp in A for x in A[sp].get(k, [])]
    b = [x for sp in B for x in B[sp].get(k, [])]
    cons = [f"{sp} {st.mean(A[sp][k]):+.3f}" for sp in A if len(A[sp].get(k, [])) >= 4 and (all(x > 0 for x in A[sp][k]) or all(x < 0 for x in A[sp][k]))]
    print(f"| {k} | {st.mean(a):+.4f} (n {len(a)}) | {sum(1 for x in a if x>0)/len(a):.0%} | {st.mean(b):+.4f} (n {len(b)}) | {sum(1 for x in b if x>0)/len(b):.0%} | {', '.join(cons) or '-'} |")
