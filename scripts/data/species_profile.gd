class_name SpeciesProfile
extends Resource
## Immutable per-species NPC profile (spec 6.1). Never modified at runtime.

@export var species: StringName = &"fish"   # fish, gazelle, zebra, croc
@export var display_name: String = ""
@export var max_hp: float = 1.0
@export var max_stamina: float = 1.0
@export var grip: float = 0.0
@export var resistance: float = 1.0
@export var bite_damage: float = 0.0
@export var water_speed: float = 0.0
@export var land_speed: float = 0.0
@export var acceleration: float = 100.0
@export var turn_rate: float = 360.0
@export var radius: float = 3.0
@export var snout_offset: float = 0.0
@export var bite_reach: float = 0.0
@export var stamina_regen: float = 10.0
@export var awareness: float = 50.0
## Crocodile-only behaviour knobs (spec 5.2/5.3/7.4/7.5)
@export var is_boss: bool = false
@export var home_radius: float = 110.0
@export var telegraph_time: float = 0.30
@export var bite_windup: float = 0.22
@export var bite_recovery: float = 0.38
@export var miss_recovery: float = 0.55
@export var counter_struggle_holder_drain: float = 14.0
@export var max_pursuit_from_home: float = 160.0
@export var max_pursuit_inland: float = 45.0
## Carcass food values (spec 5.7)
@export var food_xp: int = 0
@export var food_hp: float = 0.0
@export var food_stamina: float = 0.0
@export var feed_time: float = 1.0

## ---------------------------------------------------------------------------------
## Species Instincts Spec 1.1: capabilities, instincts and habitat. Unsupported actions
## default to unavailable (empty lists), never free. Validated at load (SpeciesCatalog).
@export_group("Body and movement")
## fish (small aquatic), bigfish (large aquatic), land (terrestrial mammal: drowns in
## deep water), croc, bird, amphibian (frog/turtle/monitor), hippo
@export var body: StringName = &""
## movement modes: land, wade, swim, submerged, flight, aquatic_walk
@export var modes: PackedStringArray = PackedStringArray()
## terrain cells allowed for routine movement / emergency escape (land, shallow, deep)
@export var routine_terrain: PackedStringArray = PackedStringArray()
@export var emergency_terrain: PackedStringArray = PackedStringArray()
## max routine distance from the wet edge (px, -1 = unrestricted); min inland distance
@export var max_shore_dist: float = -1.0
@export var air_speed: float = 0.0
@export var shallow_mult: float = 1.0
@export var takeoff_time: float = 0.25
@export var landing_time: float = 0.35
@export var drinks: bool = false
@export_group("Diet and food")
## resource diets: grass, aquatic, insects; live/carrion handled by the relationship catalog
@export var diet: PackedStringArray = PackedStringArray()
## carcass table keys this species may feed on (empty = no carrion)
@export var carrion: PackedStringArray = PackedStringArray()
## hunger relief per unit of insects (frog 8, others 4: Species Spec 7)
@export var insect_relief: float = 4.0
## local carcass detection range (grounded; flying birds use carcass_sight_air)
@export var carcass_sight: float = 80.0
@export var carcass_sight_air: float = 96.0
@export_group("Instincts")
## hunting strategies: bank_ambush, water_intercept, wade_strike, aquatic_pursuit,
## short_pursuit, group_pursuit, stalk, scavenge, hop_strike
@export var strategies: PackedStringArray = PackedStringArray()
## escapes: run, swim, fly, dive, shell, hop
@export var escapes: PackedStringArray = PackedStringArray()
## defensive actions: kick, tusk, charge, bite_back
@export var defenses: PackedStringArray = PackedStringArray()
## social organization: solitary, school, herd, clan, pride, loose, territorial
@export var social: StringName = &"solitary"
@export var group_size: Vector2i = Vector2i(1, 1)
## threat distance that interrupts routine activity
@export var danger_radius: float = 60.0
@export var boldness: float = 1.0
@export_group("Attack (trial values: need approval before standard runs)")
@export var chase_limit: float = 0.0
@export var attack_damage: float = 0.0
@export var attack_reach: float = 0.0
@export var attack_windup: float = 0.25
@export var attack_recovery: float = 0.4
@export var attack_cooldown: float = 1.0
@export var attack_stamina: float = 10.0
## hippo-style local defense: warning radius, defense radius, zone the intruder must leave
@export var warn_radius: float = 0.0
@export var defend_radius: float = 0.0
@export var defend_zone: float = 0.0
@export var display_time: float = 0.6
@export_group("Presentation")
## palette entry name used to tint the 1-bit silhouette
@export var color: StringName = &""
