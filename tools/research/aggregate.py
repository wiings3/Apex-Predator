#!/usr/bin/env python3
"""Aggregate Natural History research runs (tests/nature_research.gd output).

usage: aggregate.py RUN_DIR [RUN_DIR ...] [--md out.md] [--json out.json]
Prints a per-species table across runs: founders, end-of-run counts per seed, mean
births per female-year, conception success, no-partner rate, death causes and diet.
"""
import json, sys, os, statistics as st
from collections import defaultdict

def load(d):
    rows = [json.loads(l) for l in open(os.path.join(d, "annual.jsonl")) if l.strip()]
    meta = json.load(open(os.path.join(d, "meta.json")))
    return meta, rows

def main():
    args = sys.argv[1:]
    md = None; js = None
    if "--md" in args:
        i = args.index("--md"); md = args[i+1]; del args[i:i+2]
    if "--json" in args:
        i = args.index("--json"); js = args[i+1]; del args[i:i+2]
    runs = [load(d) for d in args]
    sp_order = []
    for r in runs[0][1]:
        if r["sp"] not in sp_order:
            sp_order.append(r["sp"])
    out = {}
    lines = []
    seeds = [m["seed"] for m, _ in runs]
    years = [int(m["days_done"]) // int(m["days_per_year"]) for m, _ in runs]
    lines.append("Runs: " + ", ".join("%s (%d y%s)" % (s, y, "" if m["completed"] else ", PARTIAL") for s, y, (m, _) in zip(seeds, years, runs)))
    lines.append("")
    lines.append("| species | founders | end by seed | births/F-yr | conceptions | no-partner | miscarriages | deaths by cause (all years, all seeds) | diet (mean energy share) | kills |")
    lines.append("|---|---:|---|---:|---:|---:|---:|---|---|---:|")
    for sp in sp_order:
        ends = []; bpf = []; conc = 0; nop = 0; mis = 0; kills = 0
        causes = defaultdict(int); diet = defaultdict(list); founders = None
        for (m, rows) in runs:
            mine = [r for r in rows if r["sp"] == sp]
            if not mine:
                ends.append("-"); continue
            founders = mine[0]["founders"]
            ends.append(str(mine[-1]["end"]))
            for r in mine:
                if r.get("births_per_female_year") is not None and r["female_years"] >= 1:
                    bpf.append(r["births_per_female_year"])
                conc += r["conceptions"]; nop += r["no_partner"]; mis += r["miscarriages"]; kills += r["kills"]
                for k, v in r["death_causes"].items():
                    causes[k] += v
                for k, v in r["diet_energy_share"].items():
                    diet[k].append(v)
        tot = sum(causes.values()) or 1
        cs = ", ".join("%s %d%%" % (k, round(100*v/tot)) for k, v in sorted(causes.items(), key=lambda kv: -kv[1])[:4])
        nyr = sum(1 for (m, rows) in runs for r in rows if r["sp"] == sp) or 1
        dm = {k: sum(v)/nyr for k, v in diet.items()}
        ds = ", ".join("%s %d%%" % (k.replace("carcass:", ""), round(100*v)) for k, v in sorted(dm.items(), key=lambda kv: -kv[1])[:4])
        b = st.mean(bpf) if bpf else float("nan")
        lines.append("| %s | %s | %s | %.2f | %d | %d | %d | %s | %s | %d |" % (sp, founders, " / ".join(ends), b, conc, nop, mis, cs, ds, kills))
        out[sp] = {"founders": founders, "end": ends, "births_per_female_year": b, "conceptions": conc, "no_partner": nop,
                   "miscarriages": mis, "causes": dict(causes), "diet": dm, "kills": kills}
    txt = "\n".join(lines)
    print(txt)
    if md:
        open(md, "w").write(txt + "\n")
    if js:
        json.dump(out, open(js, "w"), indent=1)

main()
