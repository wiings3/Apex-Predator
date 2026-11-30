#!/usr/bin/env python3
"""Species Instincts Spec: generates the editable species data for the trial roster.
Writes resources/species/<id>.tres (new species), adds capability fields to the four
existing profiles (their approved stats are untouched), the complete directed
relationship catalog resources/balance/relationships.tres, and one reusable scene per
new species. All numbers are PROPOSED TRIAL VALUES (not playtested, need approval
before standard runs). After generation, edit the .tres files in the editor."""
import os, json, re
R = os.path.join(os.path.dirname(__file__), "..")

def val(v):
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, list): return "PackedStringArray(%s)" % ", ".join(json.dumps(x) for x in v)
    if isinstance(v, tuple): return "Vector2i(%d, %d)" % v
    if isinstance(v, str):
        if v.startswith("&"): return '&"%s"' % v[1:]
        return json.dumps(v)
    if isinstance(v, float): return repr(v)
    return str(v)

# ---------------------------------------------------------------- capabilities
# existing animals: capability data only (approved stats stay as they are)
EXISTING = {
 "fish": dict(body="&fish", modes=["swim"], routine_terrain=["deep", "shallow"], emergency_terrain=[], diet=["aquatic"],
              escapes=["swim"], social="&school", group_size=(3, 8), danger_radius=60.0, color="&blue"),
 "gazelle": dict(body="&land", modes=["land", "wade"], routine_terrain=["land"], emergency_terrain=["shallow", "deep"], drinks=True,
              diet=["grass"], escapes=["run"], social="&herd", group_size=(2, 10), danger_radius=90.0, color="&tan", shallow_mult=0.7),
 "zebra": dict(body="&land", modes=["land", "wade"], routine_terrain=["land"], emergency_terrain=["shallow", "deep"], drinks=True,
              diet=["grass"], escapes=["run"], defenses=["kick"], social="&herd", group_size=(2, 7), danger_radius=80.0, color="&cream", shallow_mult=0.7),
 "rival_croc": dict(body="&croc", modes=["swim", "submerged", "land"], routine_terrain=["deep", "shallow", "land"], emergency_terrain=[],
              diet=[], carrion=["*"], strategies=["bank_ambush", "water_intercept", "scavenge"], escapes=["swim"], defenses=["bite_back"],
              social="&territorial", danger_radius=60.0, color="&olive"),
 "dominant_croc": dict(body="&croc", modes=["swim", "submerged", "land"], routine_terrain=["deep", "shallow", "land"], emergency_terrain=[],
              diet=[], carrion=["*"], strategies=["bank_ambush", "water_intercept", "scavenge"], escapes=["swim"], defenses=["bite_back"],
              social="&territorial", danger_radius=60.0, color="&olive"),
}

MAMMAL_BODIES = ["gazelle", "zebra", "warthog", "hyena", "lion", "hippo"]
CROCS = ["croc_juvenile", "croc_subadult", "croc_adult", "croc_large"]
# new species (trial). Comparative anchors: gazelle 25 hp / 122 land; zebra 54 hp;
# adult rival croc 100 hp, bite 20, grip 78; juvenile player croc 45 hp, radius 5.
NEW = {
 "heron": dict(display_name="Heron", max_hp=14.0, max_stamina=40.0, resistance=12.0, water_speed=0.0, land_speed=28.0, air_speed=88.0,
     acceleration=260.0, turn_rate=540.0, radius=4.0, awareness=95.0, stamina_regen=12.0,
     body="&bird", modes=["land", "wade", "flight"], routine_terrain=["land", "shallow"], emergency_terrain=[], max_shore_dist=20.0,
     diet=[], carrion=[], strategies=["wade_strike"], escapes=["fly"], social="&loose", danger_radius=70.0,
     attack_damage=9.0, attack_reach=11.0, attack_windup=0.18, attack_recovery=0.35, attack_cooldown=1.2, attack_stamina=4.0, chase_limit=0.0,
     shallow_mult=1.0, takeoff_time=0.25, landing_time=0.35, color="&cream", carcass_sight=40.0),
 "bigfish": dict(display_name="Tigerfish", max_hp=22.0, max_stamina=60.0, resistance=20.0, water_speed=80.0, land_speed=0.0,
     acceleration=420.0, turn_rate=520.0, radius=5.0, awareness=72.0, stamina_regen=12.0,
     body="&bigfish", modes=["swim"], routine_terrain=["deep", "shallow"], emergency_terrain=[],
     strategies=["aquatic_pursuit"], escapes=["swim"], social="&solitary", danger_radius=55.0,
     attack_damage=9.0, attack_reach=6.0, attack_windup=0.12, attack_recovery=0.4, attack_cooldown=1.0, attack_stamina=8.0, chase_limit=4.0,
     color="&blue", carcass_sight=40.0),
 "vulture": dict(display_name="Vulture", max_hp=18.0, max_stamina=50.0, resistance=16.0, water_speed=0.0, land_speed=26.0, air_speed=80.0,
     acceleration=200.0, turn_rate=360.0, radius=5.0, awareness=120.0, stamina_regen=12.0,
     body="&bird", modes=["land", "flight"], routine_terrain=["land"], emergency_terrain=[], diet=[],
     carrion=["fish", "bigfish", "gazelle", "zebra", "warthog", "hyena", "lion", "hippo", "heron", "turtle", "monitor"] + CROCS,
     strategies=["scavenge"], escapes=["fly"], social="&loose", danger_radius=50.0, takeoff_time=0.25, landing_time=0.35,
     color="&muted", carcass_sight=48.0, carcass_sight_air=96.0),
 "hyena": dict(display_name="Hyena", max_hp=45.0, max_stamina=110.0, resistance=40.0, water_speed=24.0, land_speed=100.0,
     acceleration=360.0, turn_rate=560.0, radius=6.0, awareness=100.0, stamina_regen=13.0,
     body="&land", modes=["land", "wade"], routine_terrain=["land", "shallow"], emergency_terrain=[], drinks=True, shallow_mult=0.6,
     carrion=["fish", "bigfish", "gazelle", "zebra", "warthog", "hyena", "lion", "hippo", "heron", "vulture", "turtle", "monitor"] + CROCS,
     strategies=["short_pursuit", "group_pursuit", "scavenge"], escapes=["run"], defenses=["bite_back"], social="&clan", group_size=(2, 4),
     danger_radius=70.0, boldness=1.1, attack_damage=8.0, attack_reach=8.0, attack_windup=0.2, attack_recovery=0.35, attack_cooldown=0.9,
     attack_stamina=8.0, chase_limit=8.0, color="&tan", carcass_sight=80.0),
 "lion": dict(display_name="Lion", max_hp=90.0, max_stamina=100.0, resistance=75.0, water_speed=22.0, land_speed=112.0,
     acceleration=420.0, turn_rate=520.0, radius=8.0, awareness=110.0, stamina_regen=11.0,
     body="&land", modes=["land", "wade"], routine_terrain=["land", "shallow"], emergency_terrain=[], drinks=True, shallow_mult=0.6,
     carrion=["gazelle", "zebra", "warthog", "hyena", "hippo"] + CROCS,
     strategies=["stalk", "scavenge"], escapes=["run"], defenses=["bite_back"], social="&pride", group_size=(1, 3), danger_radius=60.0,
     boldness=1.2, attack_damage=16.0, attack_reach=10.0, attack_windup=0.25, attack_recovery=0.5, attack_cooldown=1.0, attack_stamina=12.0,
     chase_limit=6.0, color="&amber", carcass_sight=90.0),
 "hippo": dict(display_name="Hippo", max_hp=260.0, max_stamina=140.0, resistance=220.0, water_speed=45.0, land_speed=40.0,
     acceleration=160.0, turn_rate=220.0, radius=13.0, awareness=80.0, stamina_regen=14.0,
     body="&hippo", modes=["aquatic_walk", "land"], routine_terrain=["deep", "shallow", "land"], emergency_terrain=[], max_shore_dist=140.0,
     diet=["grass"], escapes=["swim"], defenses=["charge"], social="&solitary", danger_radius=40.0, shallow_mult=1.0,
     attack_damage=18.0, attack_reach=10.0, attack_windup=0.3, attack_recovery=0.7, attack_cooldown=2.0, attack_stamina=15.0, chase_limit=1.0,
     warn_radius=24.0, defend_radius=10.0, defend_zone=40.0, display_time=0.6, color="&muted"),
 "frog": dict(display_name="Frog", max_hp=3.0, max_stamina=25.0, resistance=3.0, water_speed=30.0, land_speed=42.0,
     acceleration=600.0, turn_rate=900.0, radius=2.0, awareness=55.0, stamina_regen=10.0,
     body="&amphibian", modes=["land", "swim"], routine_terrain=["land", "shallow"], emergency_terrain=["deep"], max_shore_dist=16.0,
     diet=["insects"], escapes=["hop", "dive"], social="&loose", danger_radius=40.0, insect_relief=8.0, shallow_mult=1.0, color="&olive"),
 "turtle": dict(display_name="Turtle", max_hp=30.0, max_stamina=60.0, resistance=45.0, water_speed=22.0, land_speed=12.0,
     acceleration=120.0, turn_rate=260.0, radius=4.0, awareness=60.0, stamina_regen=10.0,
     body="&amphibian", modes=["swim", "land"], routine_terrain=["deep", "shallow", "land"], emergency_terrain=[], max_shore_dist=12.0,
     diet=["aquatic"], escapes=["shell", "dive"], social="&loose", danger_radius=45.0, shallow_mult=1.0, color="&olive"),
 "warthog": dict(display_name="Warthog", max_hp=38.0, max_stamina=80.0, resistance=40.0, water_speed=22.0, land_speed=95.0,
     acceleration=420.0, turn_rate=620.0, radius=5.0, awareness=85.0, stamina_regen=12.0,
     body="&land", modes=["land", "wade"], routine_terrain=["land"], emergency_terrain=["shallow"], drinks=True, shallow_mult=0.7,
     diet=["grass", "insects"], escapes=["run"], defenses=["tusk"], social="&herd", group_size=(2, 4), danger_radius=80.0,
     attack_damage=8.0, attack_reach=8.0, attack_windup=0.3, attack_recovery=0.5, attack_cooldown=1.6, attack_stamina=10.0,
     insect_relief=4.0, color="&muted"),
 "monitor": dict(display_name="Monitor lizard", max_hp=26.0, max_stamina=60.0, resistance=28.0, water_speed=35.0, land_speed=60.0,
     acceleration=360.0, turn_rate=600.0, radius=4.0, awareness=75.0, stamina_regen=11.0,
     body="&amphibian", modes=["land", "swim"], routine_terrain=["land", "shallow"], emergency_terrain=["deep"], max_shore_dist=60.0,
     diet=["insects"], strategies=["hop_strike"], escapes=["run", "swim"], social="&solitary", danger_radius=60.0, shallow_mult=1.0,
     attack_damage=6.0, attack_reach=7.0, attack_windup=0.2, attack_recovery=0.4, attack_cooldown=1.0, attack_stamina=6.0, chase_limit=3.0,
     insect_relief=4.0, color="&olive"),
}

# ---------------------------------------------------------------- directed relationships
ALL = ["fish", "bigfish", "gazelle", "zebra", "croc", "heron", "vulture", "hyena", "lion", "hippo", "frog", "turtle", "warthog", "monitor"]
REL = {
 "fish":    {"croc": "threat", "bigfish": "threat", "heron": "threat_near", "monitor": "threat_near", "fish": "social|comp", "turtle": "comp"},
 "bigfish": {"fish": "prey", "frog": "cond_prey:in_water", "croc": "threat_bigger|comp", "heron": "threat_near|comp", "hippo": "threat_near",
             "bigfish": "comp"},
 "gazelle": {"lion": "threat", "hyena": "threat", "croc": "threat", "gazelle": "social|comp", "zebra": "comp", "hippo": "comp|threat_near",
             "warthog": "comp"},
 "zebra":   {"lion": "threat", "hyena": "threat", "croc": "threat", "zebra": "social|comp", "gazelle": "comp", "hippo": "comp|threat_near",
             "warthog": "comp"},
 "croc":    {"fish": "prey", "bigfish": "prey|comp", "gazelle": "prey", "zebra": "prey", "croc": "comp|cond_prey:smaller|threat_bigger",
             "heron": "comp|cond_prey:grounded,near_water", "vulture": "cond_prey:grounded,near_water", "frog": "cond_prey:near_water",
             "turtle": "cond_prey:near_water", "monitor": "cond_prey:near_water", "warthog": "cond_prey:near_water",
             "hyena": "cond_prey:vulnerable,near_water", "lion": "cond_prey:vulnerable,near_water", "hippo": "threat_near"},
 "heron":   {"fish": "prey", "frog": "prey", "croc": "threat", "hyena": "threat", "lion": "threat", "monitor": "threat_near",
             "heron": "comp", "bigfish": "comp"},
 "vulture": {"croc": "threat_water", "hyena": "threat_near|comp", "lion": "threat|comp", "hippo": "threat_near", "vulture": "comp",
             "monitor": "comp"},
 "hyena":   {"gazelle": "prey", "zebra": "cond_prey:group,vulnerable", "warthog": "cond_prey:vulnerable", "heron": "cond_prey:grounded,close",
             "croc": "threat_water", "lion": "threat|comp", "hippo": "threat_near", "hyena": "social|comp", "vulture": "comp"},
 "lion":    {"gazelle": "prey", "zebra": "prey", "warthog": "cond_prey:vulnerable", "hyena": "comp|cond_prey:vulnerable",
             "croc": "threat_water", "hippo": "threat_near", "lion": "social|comp", "vulture": "comp"},
 "hippo":   {"croc": "defend", "hyena": "defend", "lion": "defend", "hippo": "comp", "gazelle": "comp", "zebra": "comp", "warthog": "comp"},
 "frog":    {"heron": "threat", "bigfish": "threat_water", "croc": "threat_near", "monitor": "threat", "frog": "comp"},
 "turtle":  {"croc": "threat_near", "monitor": "threat_near", "turtle": "comp", "fish": "comp", "hippo": "threat_near"},
 "warthog": {"lion": "threat", "hyena": "threat", "croc": "threat_water", "warthog": "social|comp", "gazelle": "comp", "zebra": "comp",
             "hippo": "comp|threat_near"},
 "monitor": {"frog": "prey", "lion": "threat", "hyena": "threat", "croc": "threat_bigger", "monitor": "comp", "heron": "comp"},
}

def write_profile(path, props):
    with open(path, "w") as f:
        f.write('[gd_resource type="Resource" script_class="SpeciesProfile" load_steps=2 format=3]\n\n')
        f.write('[ext_resource type="Script" path="res://scripts/data/species_profile.gd" id="1_s"]\n\n[resource]\nscript = ExtResource("1_s")\n')
        for k, v in props.items():
            f.write("%s = %s\n" % (k, val(v)))

def patch_existing(name, extra):
    path = os.path.join(R, "resources", "species", name + ".tres")
    s = open(path).read()
    keep = []
    for line in s.splitlines():
        k = line.split(" = ")[0]
        if k in extra:
            continue
        keep.append(line)
    s = "\n".join(keep).rstrip("\n") + "\n"
    for k, v in extra.items():
        s += "%s = %s\n" % (k, val(v))
    open(path, "w").write(s)

for n, ex in EXISTING.items():
    patch_existing(n, ex)
for n, d in NEW.items():
    props = {"species": "&" + n}
    props.update(d)
    write_profile(os.path.join(R, "resources", "species", n + ".tres"), props)

pairs = {}
for o in ALL:
    for t in ALL:
        pairs["%s>%s" % (o, t)] = REL.get(o, {}).get(t, "neutral")
with open(os.path.join(R, "resources", "balance", "relationships.tres"), "w") as f:
    f.write('[gd_resource type="Resource" script_class="RelationshipCatalog" load_steps=2 format=3]\n\n')
    f.write('[ext_resource type="Script" path="res://scripts/data/relationship_catalog.gd" id="1_s"]\n\n[resource]\nscript = ExtResource("1_s")\n')
    f.write("species = %s\n" % val(ALL))
    f.write("pairs = {\n" + ",\n".join('"%s": "%s"' % (k, v) for k, v in pairs.items()) + "\n}\n")

FRAMES = {"heron": 4, "bigfish": 2, "vulture": 4, "hyena": 4, "lion": 4, "hippo": 4, "frog": 3, "turtle": 3, "warthog": 4, "monitor": 3}
for n, fr in FRAMES.items():
    with open(os.path.join(R, "scenes", "animals", n + ".tscn"), "w") as f:
        f.write('[gd_scene load_steps=4 format=3]\n\n')
        f.write('[ext_resource type="Script" path="res://scripts/animals/animal.gd" id="1_s"]\n')
        f.write('[ext_resource type="Texture2D" path="res://art/%s.png" id="2_t"]\n' % n)
        f.write('[ext_resource type="Script" path="res://scripts/animals/animal_overlay.gd" id="3_o"]\n\n')
        f.write('[node name="%s" type="CharacterBody2D"]\ncollision_layer = 2\ncollision_mask = 1\nmotion_mode = 1\nscript = ExtResource("1_s")\n\n' % n.capitalize())
        f.write('[node name="Sprite" type="Sprite2D" parent="."]\ntexture = ExtResource("2_t")\nhframes = %d\n\n' % fr)
        f.write('[node name="Overlay" type="Node2D" parent="."]\nz_index = 5\nscript = ExtResource("3_o")\n')
print("species ok", len(pairs), "pairs")
