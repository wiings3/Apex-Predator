#!/usr/bin/env python3
"""Writes resources/nature/species.tres: the Natural History Sandbox species table.

The 14 species of the river ecosystem keep their identity, glyph and food-web links:
who hunts whom is read from resources/balance/relationships.tres ("prey" and
"cond_prey" pairs; the river's "bigfish" is the sandbox's catfish), and land speeds
come from resources/species/*.tres. Fifteen new species extend the web into the new
biomes. All numbers are provisional design defaults, not playtested values.

Units: time in days (one year = 60 days), speed in tiles per tick (10 ticks/s at 1x),
mass in kg, intake in vegetation units per day (one fully grown grass tile = 1 unit).
"""
import os, re

ROOT = os.path.join(os.path.dirname(__file__), "..")
Y = 60  # days per year

# ---- reuse the river food web -------------------------------------------------------
rel = open(os.path.join(ROOT, "resources/balance/relationships.tres")).read()
RIVER_KEY = {"bigfish": "catfish"}
river_prey = {}
for a, b, flags in re.findall(r'"(\w+)>(\w+)": "([^"]*)"', rel):
    for f in flags.split("|"):
        if f == "prey" or f.startswith("cond_prey"):
            a2 = RIVER_KEY.get(a, a)
            b2 = RIVER_KEY.get(b, b)
            if a2 != b2:
                river_prey.setdefault(a2, {})[b2] = "" if f == "prey" else "cond"

def land_speed(name):
    p = os.path.join(ROOT, "resources/species/%s.tres" % name)
    if not os.path.exists(p):
        return None
    m = re.search(r"^land_speed = ([\d.]+)", open(p).read(), re.M)
    return float(m.group(1)) if m else None

# ---- table -----------------------------------------------------------------------------
# kind: grazer, browser, mixed, carnivore, scavenger, omnivore, fish, filter, insectivore
# habitat: land (walks, wades shallows, swims short deep crossings), water (wet tiles only),
#          amphibious (water and banks), air (flies anywhere, lands on non-deep tiles)
# biomes: founder placement and preferred range (weights by NatureLand.B name)
S = {}
def sp(key, name, glyph, kind, habitat, mass, sprint, life, mature, gest, litter, inter,
       founders, biomes, social="solitary", group=(1, 1), intake=0.0, thirst=0.25, sense=10,
       breed="wet", prey=None, scav=False, territorial=False, cost=0.08, juv_glyph="", wean=0.3,
       defense=0.0, think=5, cruise=0.35, ambush=False):
    S[key] = dict(key=key, name=name, glyph=glyph, juv_glyph=juv_glyph, kind=kind, habitat=habitat, mass=mass,
                  sprint=sprint, cruise=round(sprint * cruise, 4), life=life * Y, mature=mature * Y, gest=gest,
                  litter=list(litter), inter=inter, founders=founders, biomes=biomes, social=social, group=list(group),
                  intake=intake, thirst=thirst, sense=sense, breed=breed, prey=prey or {}, scav=scav,
                  territorial=territorial, cost=cost, wean=wean, defense=defense, think=think, ambush=ambush)

def spd(river_name, fallback):
    v = land_speed(river_name)
    return round(v * 0.003, 3) if v else fallback

SAV = {"SAVANNA": 3, "WOODLAND": 1, "WETLAND": 0.5}
# herbivores
sp("gazelle", "Gazelle", "gazelle", "grazer", "land", 25, spd("gazelle", 0.37), 6, 1.0, 20, (1, 1), 28, 200, SAV, "herd", (4, 14), 0.05, 0.12, 9, defense=0.0)
sp("zebra", "Zebra", "zebra", "grazer", "land", 250, spd("zebra", 0.26), 9, 2.0, 45, (1, 1), 70, 90, {"SAVANNA": 3, "WOODLAND": 1.5, "WETLAND": 1}, "herd", (4, 12), 0.12, 0.16, 9, defense=0.25)
sp("wildebeest", "Wildebeest", "wildebeest", "grazer", "land", 200, 0.27, 8, 1.5, 35, (1, 1), 60, 120, {"SAVANNA": 3, "WETLAND": 1}, "herd", (6, 20), 0.1, 0.16, 9, breed="rains", defense=0.15)
sp("buffalo", "Buffalo", "buffalo", "grazer", "land", 600, 0.2, 10, 2.5, 45, (1, 1), 80, 50, {"WOODLAND": 2, "WETLAND": 2, "SAVANNA": 1}, "herd", (5, 15), 0.2, 0.18, 8, defense=0.6)
sp("warthog", "Warthog", "warthog", "grazer", "land", 70, spd("warthog", 0.29), 6, 1.0, 25, (1, 3), 80, 50, {"SAVANNA": 2, "WOODLAND": 2}, "herd", (2, 5), 0.05, 0.14, 7, defense=0.3)
sp("oryx", "Oryx", "oryx", "grazer", "land", 190, 0.3, 8, 1.5, 35, (1, 1), 60, 34, {"DESERT": 4, "SAVANNA": 1}, "herd", (3, 8), 0.06, 0.04, 10, breed="any", defense=0.35)
sp("ibex", "Ibex", "ibex", "grazer", "land", 70, 0.26, 8, 1.5, 25, (1, 2), 60, 34, {"HIGHLAND": 3, "MOUNTAIN": 3}, "herd", (3, 8), 0.05, 0.1, 9, breed="any", defense=0.2)
sp("hippo", "Hippo", "hippo", "grazer", "amphibious", 1500, spd("hippo", 0.12), 14, 3.5, 40, (1, 1), 110, 30, {"LAKE": 3, "RIVER": 3, "WETLAND": 2}, "herd", (3, 10), 0.3, 0.0, 6, defense=0.9)
sp("elephant", "Elephant", "elephant", "mixed", "land", 4000, 0.16, 18, 5.0, 80, (1, 1), 160, 24, {"WOODLAND": 3, "SAVANNA": 2, "WETLAND": 1}, "herd", (4, 12), 0.5, 0.18, 12, defense=1.0)
sp("giraffe", "Giraffe", "giraffe", "browser", "land", 900, 0.24, 11, 3.0, 60, (1, 1), 100, 30, {"WOODLAND": 3, "SAVANNA": 2}, "herd", (2, 6), 0.2, 0.1, 14, defense=0.5)
sp("baboon", "Baboon", "baboon", "omnivore", "land", 25, 0.24, 10, 3.0, 25, (1, 1), 80, 44, {"WOODLAND": 3, "SAVANNA": 1, "HIGHLAND": 1}, "herd", (6, 20), 0.05, 0.14, 9, breed="any",
   prey={"gazelle": "juv"}, defense=0.3)
sp("colobus", "Colobus", "colobus", "browser", "land", 10, 0.2, 10, 3.0, 25, (1, 1), 90, 44, {"JUNGLE": 4, "WOODLAND": 0.5}, "herd", (4, 10), 0.03, 0.06, 7, breed="any")
sp("ostrich", "Ostrich", "ostrich", "mixed", "land", 110, 0.36, 12, 2.0, 12, (2, 5), 60, 24, {"SAVANNA": 2, "DESERT": 2}, "herd", (2, 6), 0.06, 0.06, 12, defense=0.3)
# predators
sp("lion", "Lion", "lion", "carnivore", "land", 190, spd("lion", 0.34), 9, 2.5, 15, (1, 4), 90, 18, {"SAVANNA": 3, "WOODLAND": 1.5}, "pack", (2, 6), thirst=0.14, sense=18, breed="any",
   prey={"gazelle": "", "zebra": "", "wildebeest": "", "buffalo": "", "warthog": "", "giraffe": "juv", "oryx": "", "baboon": "", "hippo": "juv", "elephant": "juv", "ostrich": "", "hyena": "juv"},
   scav=True, territorial=True, cost=0.1)
sp("leopard", "Leopard", "leopard", "carnivore", "land", 60, 0.32, 9, 2.0, 15, (1, 3), 90, 12, {"WOODLAND": 3, "JUNGLE": 2, "HIGHLAND": 2}, "solitary", (1, 1), thirst=0.1, sense=12, breed="any",
   prey={"gazelle": "", "warthog": "", "baboon": "", "colobus": "", "ibex": "", "jackal": "", "oryx": "juv", "wildebeest": "juv", "ostrich": "juv"}, scav=True, territorial=True, cost=0.09)
sp("cheetah", "Cheetah", "cheetah", "carnivore", "land", 50, 0.46, 7, 1.5, 15, (2, 5), 80, 12, {"SAVANNA": 4, "DESERT": 1}, "solitary", (1, 1), thirst=0.1, sense=16, breed="any",
   prey={"gazelle": "", "warthog": "", "oryx": "juv", "wildebeest": "juv", "ostrich": "juv", "ibex": "", "jackal": "", "baboon": "juv"}, cost=0.1)
sp("hyena", "Hyena", "hyena", "carnivore", "land", 60, spd("hyena", 0.3), 9, 2.0, 18, (1, 3), 80, 26, {"SAVANNA": 3, "WOODLAND": 1, "DESERT": 0.5}, "pack", (3, 8), thirst=0.12, sense=13, breed="any",
   prey={"gazelle": "", "zebra": "", "wildebeest": "", "warthog": "", "oryx": "", "buffalo": "juv", "ostrich": "juv"}, scav=True, cost=0.09)
sp("wilddog", "Wild dog", "wilddog", "carnivore", "land", 25, 0.36, 6, 1.2, 12, (2, 7), 70, 16, {"SAVANNA": 2, "WOODLAND": 2}, "pack", (4, 10), thirst=0.12, sense=13, breed="any",
   prey={"gazelle": "", "wildebeest": "", "zebra": "juv", "warthog": "", "oryx": "", "ibex": ""}, cost=0.11)
sp("jackal", "Jackal", "jackal", "omnivore", "land", 10, 0.3, 5, 1.0, 10, (2, 5), 60, 22, {"SAVANNA": 2, "DESERT": 2, "WOODLAND": 1}, "pair", (1, 2), 0.02, 0.1, 11, breed="any",
   prey={"gazelle": "juv", "ostrich": "juv", "frog": "", "flamingo": "juv"}, scav=True, cost=0.09)
# water and shore
sp("croc", "Crocodile", "croc", "carnivore", "amphibious", 400, 0.12, 20, 5.0, 15, (4, 9), 120, 32, {"RIVER": 3, "LAKE": 3, "WETLAND": 2}, "solitary", (1, 1), thirst=0.0, sense=6, breed="any",
   prey={}, scav=True, territorial=True, cost=0.02, juv_glyph="croc_juvenile", wean=0.05, think=6)
sp("monitor", "Monitor lizard", "monitor", "carnivore", "amphibious", 20, spd("monitor", 0.18), 8, 1.5, 15, (3, 7), 80, 16, {"WETLAND": 3, "RIVER": 2, "WOODLAND": 1}, "solitary", (1, 1), thirst=0.05, sense=7, breed="any",
   prey={"frog": "", "turtle": "juv"}, scav=True, cost=0.03, wean=0.05)
sp("fish", "Fish", "fish", "fish", "water", 1, 0.2, 3, 0.5, 6, (3, 8), 40, 300, {"LAKE": 3, "RIVER": 3}, "school", (4, 10), 0.0, 0.0, 4, breed="wet", cost=0.12, wean=0.0, think=8)
sp("catfish", "Catfish", "catfish", "carnivore", "water", 8, 0.22, 6, 1.2, 8, (1, 3), 60, 50, {"LAKE": 3, "RIVER": 2}, "solitary", (1, 1), 0.0, 0.0, 5, breed="wet",
   prey={}, scav=True, cost=0.045, wean=0.0, think=6)
sp("turtle", "Turtle", "turtle", "fish", "amphibious", 8, 0.06, 20, 4.0, 12, (3, 7), 120, 30, {"LAKE": 2, "RIVER": 2, "WETLAND": 3}, "solitary", (1, 1), 0.0, 0.0, 4, breed="wet", cost=0.04, wean=0.0, think=8)
sp("frog", "Frog", "frog", "insectivore", "amphibious", 0.2, 0.12, 3, 0.4, 4, (3, 9), 30, 90, {"WETLAND": 4, "RIVER": 1, "JUNGLE": 1}, "solitary", (1, 1), 0.0, 0.05, 4, breed="wet", cost=0.1, wean=0.0, think=8)
sp("heron", "Heron", "heron", "carnivore", "air", 2, 0.4, 8, 1.0, 12, (2, 4), 60, 30, {"WETLAND": 3, "RIVER": 2, "LAKE": 2}, "solitary", (1, 1), thirst=0.05, sense=8, breed="wet",
   prey={}, cost=0.08)
sp("fisheagle", "Fish eagle", "fisheagle", "carnivore", "air", 3, 0.5, 12, 2.0, 18, (1, 2), 120, 12, {"LAKE": 3, "RIVER": 3}, "pair", (1, 2), thirst=0.05, sense=14, breed="any",
   prey={"fish": "", "catfish": "juv", "flamingo": "juv", "frog": ""}, scav=True, territorial=True, cost=0.07)
sp("flamingo", "Flamingo", "flamingo", "filter", "air", 3, 0.4, 14, 2.0, 12, (1, 1), 120, 50, {"LAKE": 4, "WETLAND": 1}, "herd", (8, 24), 0.0, 0.05, 9, breed="wet", cost=0.08, think=7)
sp("vulture", "Vulture", "vulture", "scavenger", "air", 7, 0.5, 14, 3.0, 25, (1, 1), 120, 22, {"SAVANNA": 3, "MOUNTAIN": 1, "HIGHLAND": 1, "WOODLAND": 1}, "loose", (1, 1), thirst=0.04, sense=34, breed="any",
   scav=True, cost=0.03)

# energy budgets: bigger bodies carry larger reserves (cost = share of reserves per day);
# predators can go days between meals
for k, v in S.items():
    if v["kind"] in ("grazer", "browser", "mixed") and v["cost"] == 0.08:
        v["cost"] = round(0.11 * v["mass"] ** -0.12, 4)
for k in ["lion", "leopard", "cheetah", "hyena", "wilddog"]:
    S[k]["cost"] = round(S[k]["cost"] * 0.45, 4)
S["jackal"]["cost"] = round(S["jackal"]["cost"] * 0.65, 4)

# river food web pairs (existing species) merged into the table
for pred, preys in river_prey.items():
    if pred not in S:
        continue
    for prey, cond in preys.items():
        if prey not in S or prey in S[pred]["prey"]:
            continue
        # conditional river prey (vulnerable / near water) hunt juveniles and the weak only
        S[pred]["prey"][prey] = "" if cond == "" else "juv"
# the crocodile also takes the new grazers that come to drink
for p in ["wildebeest", "buffalo", "oryx", "baboon", "flamingo", "ostrich", "ibex"]:
    S["croc"]["prey"].setdefault(p, "" if p in ["wildebeest", "flamingo", "baboon", "ibex"] else "juv")
S["croc"]["prey"].setdefault("hippo", "juv")
S["croc"]["prey"].setdefault("croc", "juv")
S["catfish"]["prey"].setdefault("frog", "")
S["monitor"]["prey"].setdefault("croc", "juv")
S["monitor"]["prey"].setdefault("turtle", "juv")
S["monitor"]["prey"].setdefault("frog", "")
S["heron"]["prey"].setdefault("fish", "")
S["heron"]["prey"].setdefault("frog", "")
S["heron"]["prey"].setdefault("turtle", "juv")
S["heron"]["prey"].setdefault("croc", "juv")

# ---- write ------------------------------------------------------------------------------
def val(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, list):
        return "[" + ", ".join(val(x) for x in v) + "]"
    if isinstance(v, dict):
        return "{" + ", ".join('"%s": %s' % (k, val(x)) for k, x in v.items()) + "}"
    raise TypeError(v)

out = ['[gd_resource type="Resource" script_class="NatureSpeciesTable" load_steps=2 format=3]', "",
       '[ext_resource type="Script" path="res://scripts/nature/nature_species_table.gd" id="1_t"]', "", "[resource]",
       'script = ExtResource("1_t")', "order = PackedStringArray(%s)" % ", ".join('"%s"' % k for k in S), "table = {"]
out.append(",\n".join('"%s": %s' % (k, val(v)) for k, v in S.items()))
out.append("}")
p = os.path.join(ROOT, "resources", "nature", "species.tres")
open(p, "w").write("\n".join(out) + "\n")
print("wrote", os.path.normpath(p), len(S), "species")
for k, v in S.items():
    if v["prey"]:
        print(" ", k, "->", ", ".join(a + ("(juv)" if b else "") for a, b in v["prey"].items()))
