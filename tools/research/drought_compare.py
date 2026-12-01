#!/usr/bin/env python3
"""Compare a drought-intervention run with its same-seed control (spec 8.1).
usage: drought_compare.py TREAT_DIR CONTROL_DIR [--years N] [--species fish,croc,gazelle]"""
import csv, json, sys

def world(d):
    return list(csv.DictReader(open(f"{d}/world.csv")))

def annual(d):
    out = {}
    for l in open(f"{d}/annual.jsonl"):
        r = json.loads(l)
        out[(r["year"], r["sp"])] = r
    return out

def yearly_world(rows, key, years):
    res = []
    for y in range(1, years + 1):
        v = [float(r[key]) for r in rows if int(float(r["day"])) > (y - 1) * 60 and int(float(r["day"])) <= y * 60]
        res.append(sum(v) / len(v) if v else None)
    return res

def main():
    t, c = sys.argv[1], sys.argv[2]
    years = 8
    sp = ["fish", "croc", "gazelle", "catfish", "zebra", "wildebeest"]
    for i, a in enumerate(sys.argv):
        if a == "--years": years = int(sys.argv[i + 1])
        if a == "--species": sp = sys.argv[i + 1].split(",")
    wt, wc = world(t), world(c)
    at, ac = annual(t), annual(c)
    print("| year | " + " | ".join(["rain60 T/C", "wet tiles T/C", "soil moisture T/C"] + [f"{s} end T/C" for s in sp]) + " |")
    print("|" + "---|" * (4 + len(sp)))
    cols = [yearly_world(wt, "rain60_ratio", years), yearly_world(wc, "rain60_ratio", years), yearly_world(wt, "wet_tiles", years), yearly_world(wc, "wet_tiles", years),
            yearly_world(wt, "mean_moisture", years), yearly_world(wc, "mean_moisture", years)]
    for y in range(1, years + 1):
        cells = [f"{cols[0][y-1]:.2f} / {cols[1][y-1]:.2f}", f"{cols[2][y-1]:.0f} / {cols[3][y-1]:.0f}", f"{cols[4][y-1]:.3f} / {cols[5][y-1]:.3f}"]
        for s in sp:
            a = at.get((y, s)); b = ac.get((y, s))
            cells.append(f"{a['end'] if a else '-'} / {b['end'] if b else '-'}")
        print(f"| {y} | " + " | ".join(cells) + " |")
    print()
    print("Deaths by cause, drought years 2-3 (treatment / control):")
    for s in sp:
        ct, cc = {}, {}
        for y in (2, 3):
            for src, dst in ((at, ct), (ac, cc)):
                r = src.get((y, s))
                if r:
                    for k, v in r["death_causes"].items(): dst[k] = dst.get(k, 0) + v
        keys = sorted(set(ct) | set(cc), key=lambda k: -(ct.get(k, 0) + cc.get(k, 0)))[:5]
        print(f"- {s}: " + ", ".join(f"{k} {ct.get(k,0)}/{cc.get(k,0)}" for k in keys))
    print()
    print("Births, years 2-3 (treatment / control): " + ", ".join(
        f"{s} {sum(at.get((y,s),{}).get('births',0) for y in (2,3))}/{sum(ac.get((y,s),{}).get('births',0) for y in (2,3))}" for s in sp))
    dt = {y: at.get((y, "croc"), {}).get("diet_energy_share", {}) for y in (1, 2, 3, 4)}
    print("Croc diet shares by year (treatment): " + "; ".join(f"Y{y} " + ", ".join(f"{k} {v:.0%}" for k, v in sorted(d.items(), key=lambda kv: -kv[1])[:3]) for y, d in dt.items() if d))

main()
