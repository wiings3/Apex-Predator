#!/usr/bin/env python3
"""Generates the editable .tres data files from the spec tables. Re-run only to reset to spec baseline;
after that, edit the .tres files in the Godot editor."""
import os, json
ROOT = os.path.join(os.path.dirname(__file__), "..", "resources")

def val(v):
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, str):
        if v.startswith("&"): return '&"%s"' % v[1:]
        return json.dumps(v)
    if isinstance(v, tuple): return "Vector2i(%d, %d)" % v
    if isinstance(v, dict):
        return "{\n" + ",\n".join('"%s": %s' % (k, val(x)) for k, x in v.items()) + "\n}"
    if isinstance(v, float): return repr(v)
    return str(v)

def write(path, script, cls, props):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write('[gd_resource type="Resource" script_class="%s" load_steps=2 format=3]\n\n' % cls)
        f.write('[ext_resource type="Script" path="%s" id="1_s"]\n\n[resource]\nscript = ExtResource("1_s")\n' % script)
        for k, v in props.items():
            f.write("%s = %s\n" % (k, val(v)))

S = "res://scripts/data/species_profile.gd"
cols = ["max_hp","max_stamina","grip","resistance","bite_damage","water_speed","land_speed","acceleration","turn_rate","radius","snout_offset","bite_reach","stamina_regen","awareness"]
table = {
 "fish":    [8,35,0,8,0,72,0,500,900,3,0,0,12,48],
 "gazelle": [25,65,0,18,0,32,122,520,720,5,0,0,13,105],
 "zebra":   [54,95,0,68,0,27,85,340,480,8,0,0,14,72],
 "rival_croc":[100,110,78,80,20,82,48,340,480,9,13,12,16,92],
 "dominant_croc":[245,150,165,180,32,88,45,280,340,15,20,14,16,120],
}
food = {"fish":(5,3,8,0.5),"gazelle":(18,10,18,0.9),"zebra":(32,18,25,1.3),"rival_croc":(48,25,35,1.5),"dominant_croc":(48,25,35,1.5)}
names = {"fish":"Fish","gazelle":"Gazelle","zebra":"Zebra","rival_croc":"Rival crocodile","dominant_croc":"Dominant crocodile"}
for k, row in table.items():
    p = {"species": "&" + ("croc" if "croc" in k else k), "display_name": names[k]}
    for c, v in zip(cols, row): p[c] = float(v)
    x, hp, st, ft = food[k]
    p.update(food_xp=x, food_hp=float(hp), food_stamina=float(st), feed_time=ft)
    if k == "dominant_croc":
        p.update(is_boss=True, home_radius=135.0, telegraph_time=0.36, bite_windup=0.28, bite_recovery=0.55, miss_recovery=0.80,
                 counter_struggle_holder_drain=18.0, max_pursuit_from_home=190.0, max_pursuit_inland=35.0)
    elif k == "rival_croc":
        p.update(home_radius=110.0, telegraph_time=0.30, bite_windup=0.22, bite_recovery=0.38, miss_recovery=0.55,
                 counter_struggle_holder_drain=14.0, max_pursuit_from_home=160.0, max_pursuit_inland=45.0)
    write(os.path.join(ROOT, "species", k + ".tres"), S, "SpeciesProfile", p)

G = "res://scripts/data/growth_stage.gd"
gcols = ["xp_threshold","max_hp","max_stamina","grip","resistance","bite_damage","water_speed","land_speed","acceleration","turn_rate","radius","snout_offset","bite_reach","stamina_regen"]
stages = [("JUVENILE",[0,45,80,24,25,9,83,49,400,620,5,7,10,15],(18,8)),
          ("SUBADULT",[45,80,100,60,55,17,88,51,370,550,7,10,11,16],(24,10)),
          ("ADULT",[120,135,120,115,105,28,91,48,330,460,10,14,12,17],(34,14)),
          ("APEX",[210,195,140,175,155,39,89,45,300,390,13,18,13,18],(42,18))]
for i,(n,row,sz) in enumerate(stages):
    p = {"stage_name": n}
    for c, v in zip(gcols, row): p[c] = v if c == "xp_threshold" else float(v)
    p["sprite_size"] = sz
    write(os.path.join(ROOT, "growth", "%d_%s.tres" % (i, n.lower())), G, "GrowthStage", p)

A = "res://scripts/data/adaptation_data.gd"
ads = [
 ("crushing_jaws","Crushing Jaws","Bite damage +25% of stage base.\nAlso raises death roll damage.",{"bite_damage":0.25},{}),
 ("iron_grip","Iron Grip","Grip +35% of stage base.",{"grip":0.35},{}),
 ("explosive_lunge","Explosive Lunge","Lunge speed x2.75 -> x3.40.\nTradeoff: lunge cost 18 -> 22 stamina.",{},{"lunge_speed_mult":3.40,"lunge_cost":22.0}),
 ("silent_water","Silent Water","Submerged visibility to herbivores 0.22 -> 0.13.\nSubmerged speed x0.80 -> x0.90.",{},{"submerged_vis_herbivore":0.13,"submerged_speed_mult":0.90}),
 ("death_spiral","Death Spiral","Death roll damage x1.65 -> x2.05.\nRoll stamina damage 12 -> 18.",{},{"roll_damage_mult":2.05,"roll_stamina_damage":18.0}),
 ("plated_scales","Plated Scales","Incoming bite/kick/roll HP damage x0.80.\nTradeoff: water speed -8% of stage base.",{"water_speed":-0.08},{"incoming_hp_mult":0.80}),
 ("efficient_hold","Efficient Hold","Your stamina drain while holding prey x0.65\n(controlled and contested).",{},{"holder_drain_mult":0.65}),
 ("second_wind","Second Wind","Stamina regen +45% of stage base.\nRegen delay 0.50 s -> 0.30 s.",{"stamina_regen":0.45},{"regen_delay":0.30}),
 ("river_born","River Born","Water speed +18% of stage base.\nTradeoff: land speed -10% of stage base.",{"water_speed":0.18,"land_speed":-0.10},{}),
 ("opportunist","Opportunist","Food XP x1.25 (rounded down) per meal.\nFood HP restore x1.50 (rounded down).",{},{"food_xp_mult":1.25,"food_hp_mult":1.50}),
]
for i,(aid,n,d,sp,ac) in enumerate(ads):
    write(os.path.join(ROOT, "adaptations", "%02d_%s.tres" % (i, aid)), A, "AdaptationData",
          {"id":"&"+aid,"display_name":n,"description":d,"stat_pct":sp,"action":ac})

write(os.path.join(ROOT, "balance", "balance.tres"), "res://scripts/data/balance_config.gd", "BalanceConfig", {})
print("ok")
