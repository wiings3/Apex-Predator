#!/usr/bin/env python3
"""Writes resources/observer/glyph_catalog.tres (Natural History Sandbox visual spec v1.0).

Terrain and wildlife masks for the spec's own atlas (FIG 02 / FIG 03) were sampled
1:1 from the spec's enlarged 8x8 masks. Turtle, warthog, monitor, the juvenile
crocodile, exposed bank, remains, track and the debug fallback are new masks drawn
in the same grammar (the spec atlas has no entry for them). Edit the .tres in the
Godot inspector afterwards, or edit this file and re-run it.
"""
import os

PALETTE = {
    "background": "#000000", "grass": "#555E36", "forest": "#41623B", "canopy": "#91A95E",
    "dry": "#927849", "deep": "#365C73", "shallows": "#65A5BC", "rock": "#92948A",
    "croc": "#A1BA68", "herbivore": "#D6B477", "aquatic": "#B2D0D4", "predator": "#DF9251",
    "light": "#E4E2D5", "alert": "#BA6858", "reeds": "#466D3A", "water_backing": "#19313E",
}

G = {}
def g(key, color, rows, note=""):
    assert len(rows) == 8 and all(len(r) == 8 for r in rows), key
    G[key] = (color, rows, note)

# ---- terrain (FIG 02)
g("ground", "grass", ["........", "........", "........", "........", "...#....", "........", "........", "........"], "spec GRASS dot: open ground")
g("grass_sparse", "grass", ["........", "........", "........", "...#....", "...#....", "........", "........", "........"], "new: sparse grass tick (reference map)")
g("plant", "canopy", ["........", "...#....", "...#.#..", ".#.#.#..", "..###...", "...#....", "........", "........"], "spec PLANT")
g("dry", "dry", ["........", "........", "........", "...#....", "........", "...#....", "........", "........"], "spec DRY")
g("wood", "forest", ["........", "...##...", "..####..", ".######.", "...##...", "...##...", "........", "........"], "spec WOOD")
g("jungle", "canopy", ["...##...", "..####..", ".######.", "########", "..####..", "...##...", "...##...", "........"], "spec JUNGLE")
g("shallow", "shallows", ["........", "........", "........", ".##...#.", "#..###..", "........", "........", "........"], "spec WATER, shallow tier")
g("deep", "deep", ["........", "........", "........", ".##...#.", "#..###..", "........", "........", "........"], "spec WATER, deep tier")
g("rock", "rock", ["........", "...#....", "..#.#...", ".#...#..", "#.....#.", "........", "........", "........"], "spec MOUNTAIN")
g("reeds", "reeds", ["........", ".#...#..", ".#.#.#..", ".#.#.#..", "..###...", "...#....", "........", "........"], "spec REEDS")
g("sand", "dry", ["........", "........", "........", "..####..", "........", ".....#..", "........", "........"], "spec SAND")
g("bank", "dry", ["........", "........", "........", "........", ".#.#.#..", "........", "........", "........"], "new: exposed bank (former water)")
# ---- evidence (separate layer)
g("carcass", "alert", ["........", "........", ".######.", "..#.#...", ".######.", "..#.#...", "........", "........"], "spec CARCASS")
g("remains", "alert", ["........", "........", "........", "..#.#...", "...#....", "..#.#...", "........", "........"], "new: depleted remains trace")
g("track", "dry", ["........", "........", ".#......", "........", "....#...", "........", "........", "........"], "new: footprints trace")
# ---- wildlife (FIG 03), facing right; mirrored copies are generated at runtime
g("croc", "croc", ["........", "..#..#..", "..#..#..", "########", ".######.", "..#..#..", "..#..#..", "........"], "spec CROC")
g("croc_juvenile", "croc", ["........", "........", "...#.#..", ".######.", "..####..", "...#.#..", "........", "........"], "new: juvenile crocodile, simpler mask")
g("gazelle", "herbivore", ["........", "......#.", ".....##.", "#####.#.", ".####...", ".#..#...", ".#..#...", "........"], "spec GAZELLE")
g("zebra", "light", ["........", ".....##.", ".....###", "##.####.", "##.##...", ".#..#...", ".#..#...", "........"], "spec ZEBRA")
g("fish", "aquatic", ["........", "........", ".....#..", ".#####..", "######.#", ".#####..", ".....#..", "........"], "spec FISH")
g("catfish", "shallows", ["........", "........", "..####..", "######.#", ".######.", "..####..", ".#....#.", "........"], "spec CATFISH (sim: bigfish)")
g("lion", "predator", ["........", ".....##.", "....####", "#.######", ".#####..", ".#..#...", ".#..#...", "........"], "spec LION")
g("hyena", "herbivore", ["........", ".....#.#", "...#####", "..#####.", "####....", ".#..#...", ".#..#...", "........"], "spec HYENA")
g("hippo", "rock", ["........", ".....##.", ".#######", "########", "#######.", ".#...#..", ".#...#..", "........"], "spec HIPPO")
g("heron", "light", [".....##.", "....#..#", "....#...", "...##...", ".####...", "..##....", "..#.#...", "..#.#..."], "spec HERON")
g("vulture", "rock", ["........", "#......#", "##....##", ".######.", "..####..", "...##...", "........", "........"], "spec VULTURE")
g("frog", "croc", ["........", "..#..#..", "..####..", ".######.", "########", ".#....#.", "........", "........"], "spec FROG")
g("turtle", "aquatic", ["........", "........", "..###...", ".#####..", "#######.", ".#...###", "........", "........"], "new: turtle, domed shell")
g("warthog", "herbivore", ["........", "........", "#.......", ".######.", ".#######", ".#####.#", ".#..#...", "........"], "new: warthog, low body + tusk")
g("monitor", "predator", ["........", "........", ".....###", "#.######", ".######.", "..#..#..", "........", "........"], "new: monitor lizard, long tail")
# ---- Natural History world: new terrain and species (same grammar, fixed palette)
g("burnt", "rock", ["........", "........", ".#...#..", "..#...#.", "........", "...#....", "....#...", "........"], "new: burnt ground after a fire")
g("elephant", "rock", ["........", "..####..", ".######.", "########", "#######.", ".#..#.#.", ".#..#.#.", "........"], "new: elephant, trunk down")
g("giraffe", "herbivore", ["......##", "......#.", ".....#..", "....#...", "#####...", ".####...", ".#..#...", ".#..#..."], "new: giraffe, long neck")
g("wildebeest", "rock", ["........", ".....#.#", "..##.##.", ".######.", "######..", ".#...#..", ".#...#..", "........"], "new: wildebeest, humped back, horns")
g("buffalo", "rock", ["........", ".....#.#", ".....###", "#######.", "#######.", ".#...#..", ".#...#..", "........"], "new: buffalo, heavy body, boss horns")
g("oryx", "light", ["....#...", ".....#..", "......#.", "......##", "#####.#.", ".####...", ".#..#...", ".#..#..."], "new: oryx, long straight horns")
g("ibex", "herbivore", ["....##..", "...#..#.", "......##", "#####.#.", ".####...", ".#..#...", ".#..#...", "........"], "new: ibex, curved horns")
g("baboon", "herbivore", ["........", "....##..", "....###.", "..####..", ".#####..", "#.#..#..", "#.#..#..", "........"], "new: baboon, hunched, tail")
g("colobus", "light", ["....##..", "...####.", "...###..", "..####..", "..#..#..", ".#......", ".#......", "#......."], "new: colobus monkey, hanging tail")
g("ostrich", "light", [".....##.", ".....#..", ".....#..", ".####...", "######..", "..#.#...", "..#.#...", ".##.##.."], "new: ostrich, long neck and legs")
g("leopard", "predator", ["........", "......##", "#....###", ".######.", "..#####.", "..#..#..", "..#..#..", "........"], "new: leopard, raised tail")
g("cheetah", "predator", ["........", "......#.", "......##", "#######.", ".#####..", ".#...#..", "#.....#.", "........"], "new: cheetah, running stride")
g("wilddog", "herbivore", ["....#.#.", "....###.", "#...####", ".#####..", ".#####..", ".#...#..", ".#...#..", "........"], "new: wild dog, round ears")
g("jackal", "dry", ["........", "........", "......#.", ".....###", "#.####..", ".####...", ".#..#...", "........"], "new: jackal, small, pointed ears")
g("fisheagle", "light", ["........", "...##...", "#..##..#", "########", "..####..", "...##...", "........", "........"], "new: fish eagle, wings spread")
g("flamingo", "light", ["...##...", "..#..#..", ".....#..", "....#...", "..####..", ".#####..", "...#....", "...#...."], "new: flamingo, one leg")
g("fallback", "alert", ["..####..", ".#....#.", ".....#..", "....#...", "....#...", "........", "....#...", "........"], "debug fallback for a missing symbol")

def col(h):
    h = h.lstrip("#")
    r, g_, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return "Color(%.6g, %.6g, %.6g, 1)" % (r, g_, b)

out = ['[gd_resource type="Resource" script_class="GlyphCatalog" load_steps=2 format=3]', "",
       '[ext_resource type="Script" path="res://scripts/observer/glyph_catalog.gd" id="1_cat"]', "", "[resource]",
       'script = ExtResource("1_cat")', "cell = 10", "mask_size = 8", "palette = {"]
out.append(",\n".join('"%s": %s' % (k, col(v)) for k, v in PALETTE.items()))
out.append("}")
out.append("glyphs = {")
items = []
for k, (c, rows, note) in G.items():
    items.append('"%s": {\n"color": "%s",\n"mask": PackedStringArray(%s),\n"note": "%s"\n}' % (k, c, ", ".join('"%s"' % r for r in rows), note))
out.append(",\n".join(items))
out.append("}")
p = os.path.join(os.path.dirname(__file__), "..", "resources", "observer", "glyph_catalog.tres")
open(p, "w").write("\n".join(out) + "\n")
print("wrote", os.path.normpath(p), len(G), "glyphs")
