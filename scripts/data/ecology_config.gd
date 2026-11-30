class_name EcologyConfig
extends Resource
## Living-ecosystem tuning (Ecosystem Spec v1.0). Every value here is an explicit
## initial design rule, not a measured fact. Edit ecology.tres, never code.
## Per-species tables are Dictionaries keyed by species name so they stay editable
## in the inspector.

@export_group("Clocks")
@export var need_interval: float = 1.0
@export var migration_interval: float = 5.0
@export var territory_interval: float = 2.0
@export var group_interval: float = 1.0
@export var snapshot_interval: float = 5.0

@export_group("Habitat")
@export var segment_height: float = 150.0
@export var grass_radius: float = 32.0
@export var grass_shore_min: float = 35.0
@export var rest_radius: float = 24.0
@export var rest_inland_min: float = 55.0
@export var drink_radius: float = 12.0
@export var aquatic_radius: float = 28.0
@export var deep_anchor_radius: float = 18.0
@export var grass_capacity: float = 100.0
@export var grass_start_min: float = 70.0
@export var grass_regen: float = 0.40
@export var aquatic_capacity: float = 65.0
@export var aquatic_start_min: float = 45.0
@export var aquatic_regen: float = 0.50
@export var patch_min_units: float = 5.0
## units consumed per second while actually feeding at a patch
@export var consume_rate: Dictionary = {"gazelle": 2.0, "zebra": 3.0, "fish": 1.0,
	"hippo": 3.0, "warthog": 1.5, "turtle": 0.6, "frog": 1.0, "monitor": 1.0}
## Insect patches (Species Spec 7): renewable local resource, not individual NPCs.
## 12 patches on grass/reed/shallow anchors; forage 0.5 units per 0.5 s (1 unit/s).
@export var insect_patches: int = 12
@export var insect_capacity: float = 12.0
@export var insect_start: Vector2 = Vector2(6.0, 12.0)
@export var insect_regen: float = 0.08
@export var insect_radius: float = 10.0
@export var drink_slots: int = 3
@export var drink_slot_spacing: float = 8.0
@export var slot_arrival_timeout: float = 10.0
## initial knowledge radius around a group's home/arrival point
@export var known_site_radius: float = 260.0
@export var discover_radius: float = 60.0

@export_group("Needs")
## species -> [hunger+/s, thirst+/s, fatigue+/s awake, rest fatigue-/s, hunger relief per food unit]
@export var need_rates: Dictionary = {
	"fish": [0.20, 0.0, 0.16, 3.0, 9.0],
	"gazelle": [0.28, 0.60, 0.20, 4.0, 6.0],
	"zebra": [0.32, 0.48, 0.18, 4.0, 5.0],
	"croc": [0.34, 0.0, 0.12, 3.0, 0.0],
	"boss": [0.25, 0.0, 0.10, 3.0, 0.0],
	# trial species (Species Spec 7; proposed values, need approval for standard runs)
	"heron": [0.18, 0.0, 0.14, 3.0, 0.0],
	"bigfish": [0.24, 0.0, 0.14, 3.0, 0.0],
	"vulture": [0.045, 0.0, 0.10, 3.0, 0.0],   # vultures fast for days between carcasses
	"hyena": [0.30, 0.35, 0.16, 3.5, 0.0],
	"lion": [0.26, 0.30, 0.20, 3.5, 0.0],
	"hippo": [0.22, 0.0, 0.12, 3.0, 4.0],
	"frog": [0.22, 0.0, 0.14, 3.0, 8.0],
	"turtle": [0.16, 0.0, 0.10, 3.0, 5.0],
	"warthog": [0.28, 0.45, 0.18, 4.0, 5.0],
	"monitor": [0.16, 0.0, 0.14, 3.0, 4.0],
}
@export var drink_rate: Dictionary = {"gazelle": 18.0, "zebra": 14.0, "hyena": 16.0, "lion": 14.0, "warthog": 16.0}
@export var exertion_fatigue: float = 0.8
@export var need_eligible: float = 35.0
@export var need_search: float = 55.0
@export var need_urgent: float = 80.0
@export var need_satisfied: float = 20.0
@export var rest_eligible: float = 50.0
@export var rest_after_escape: float = 35.0
@export var starve_delay: float = 20.0
@export var starve_hp: float = 0.35
@export var dehydrate_hp: float = 0.55
@export var herd_need_spread: float = 12.0

@export_group("Traits")
@export var trait_min: float = 0.8
@export var trait_max: float = 1.2

@export_group("Memory and signals")
@export var max_threats: int = 8
@export var max_sites: int = 8
@export var max_carcass_mem: int = 4
@export var max_contacts: int = 4
@export var conf_direct: float = 1.0
@export var conf_alarm: float = 0.65
@export var conf_splash: float = 0.35
@export var decay_direct: float = 35.0
@export var decay_alarm: float = 20.0
@export var decay_splash: float = 8.0
@export var kill_site_radius: float = 65.0
@export var kill_site_decay: float = 70.0
@export var risk_radius: float = 65.0
@export var fear_direct: float = 85.0
@export var fear_alarm: float = 65.0
@export var fear_disturbance: float = 45.0
@export var fear_decay: float = 8.0
@export var cue_splash_range: float = 55.0
@export var cue_struggle_range: float = 45.0
@export var cue_alarm_range: float = 85.0
@export var observe_patch_range: float = 25.0
@export var alarm_cooldown: float = 4.0
@export var croc_carcass_sight: float = 80.0
@export var max_cues: int = 256

@export_group("Decisions")
@export var min_commit: float = 1.2
@export var switch_margin: float = 10.0
@export var urgency_bonus: float = 20.0
@export var risk_weight: float = 55.0
@export var no_progress_time: float = 3.0
@export var no_progress_dist: float = 4.0
@export var blacklist_time: float = 6.0
@export var hunt_blacklist_time: float = 5.0
@export var hunt_timeout: float = 8.0
@export var search_timeout: float = 2.0
@export var ambush_wait: float = 8.0
@export var flee_stop_gazelle: float = 1.5
@export var flee_stop_zebra: float = 1.8
@export var follow_dist_fish: float = 35.0
@export var follow_dist_land: float = 55.0

@export_group("Social groups")
@export var leader_sep_replace: float = 120.0
@export var leader_sep_time: float = 10.0
@export var adopt_sep: float = 140.0
@export var adopt_time: float = 20.0
@export var adopt_range: float = 90.0
@export var max_group: Dictionary = {"gazelle": 10, "zebra": 7, "fish": 8, "hyena": 4, "lion": 3, "warthog": 4}
@export var leader_share_thirst: float = 50.0
@export var follower_thirst: float = 35.0

@export_group("NPC crocodile growth")
## Ordinary-croc stage table (spec 7.3). Index 2 (adult, 120 XP) reproduces the original rival.
@export var npc_stage_names: PackedStringArray = PackedStringArray(["juvenile", "subadult", "adult", "large"])
@export var npc_thresholds: PackedInt32Array = PackedInt32Array([0, 45, 120, 210])
@export var npc_stats: Dictionary = {
	"max_hp": [45.0, 72.0, 100.0, 160.0],
	"max_stamina": [80.0, 95.0, 110.0, 130.0],
	"grip": [24.0, 48.0, 78.0, 135.0],
	"resistance": [25.0, 50.0, 80.0, 140.0],
	"bite_damage": [9.0, 14.0, 20.0, 28.0],
	"water_speed": [83.0, 84.0, 82.0, 84.0],
	"land_speed": [49.0, 50.0, 48.0, 45.0],
	"acceleration": [400.0, 365.0, 340.0, 310.0],
	"turn_rate": [620.0, 550.0, 480.0, 410.0],
	"radius": [5.0, 7.0, 9.0, 12.0],
	"snout_offset": [7.0, 10.0, 13.0, 17.0],
	"bite_reach": [10.0, 11.0, 12.0, 13.0],
	"stamina_regen": [15.0, 15.0, 16.0, 17.0],
	"awareness": [75.0, 83.0, 92.0, 105.0],
}
@export var initial_rival_xp: int = 120

@export_group("Carcasses")
## key -> [portions, total XP, total HP, total stamina, hunger relief per portion, seconds per portion]
@export var carcass_table: Dictionary = {
	"fish": [1, 5, 3.0, 8.0, 18.0, 0.50],
	"gazelle": [2, 18, 10.0, 18.0, 26.0, 0.45],
	"zebra": [4, 32, 18.0, 25.0, 26.0, 0.325],
	"croc_juvenile": [2, 12, 8.0, 12.0, 24.0, 0.50],
	"croc_subadult": [4, 28, 16.0, 24.0, 24.0, 0.375],
	"croc_adult": [4, 48, 25.0, 35.0, 30.0, 0.375],
	"croc_large": [4, 64, 32.0, 44.0, 32.0, 0.45],
	# trial species: player XP here is PROPOSED and needs approval (Species Spec 1)
	"heron": [1, 8, 4.0, 8.0, 20.0, 0.50],
	"bigfish": [1, 9, 5.0, 10.0, 22.0, 0.50],
	"vulture": [1, 8, 4.0, 8.0, 20.0, 0.50],
	"hyena": [3, 24, 12.0, 18.0, 24.0, 0.40],
	"lion": [4, 36, 20.0, 26.0, 26.0, 0.40],
	"hippo": [6, 80, 40.0, 50.0, 30.0, 0.45],
	"frog": [1, 2, 1.0, 3.0, 10.0, 0.30],
	"turtle": [1, 10, 6.0, 10.0, 22.0, 0.60],
	"warthog": [2, 16, 9.0, 15.0, 24.0, 0.45],
	"monitor": [1, 9, 5.0, 9.0, 20.0, 0.50],
}
@export var decay_start: float = 60.0
@export var decay_interval: float = 15.0
@export var decay_expire: float = 120.0
@export var contest_hunger: float = 55.0
@export var contest_ratio: float = 0.8

@export_group("Territory")
@export var claim_radius: float = 110.0
@export var intrusion_radius: float = 80.0
@export var candidate_range: float = 180.0
@export var boss_exclusion: float = 135.0
@export var claim_arrive: float = 15.0
@export var claim_settle: float = 3.0
@export var unsafe_risk: float = 0.7
@export var unsafe_time: float = 12.0
@export var unproductive_time: float = 25.0
@export var better_margin: float = 20.0
@export var better_time: float = 10.0
@export var relocate_utility: float = 70.0
@export var abandon_extra: float = 80.0
@export var abandon_time: float = 20.0
@export var food_obs_expire: float = 40.0

@export_group("Population")
## species -> [initial, low band, desired, hard cap]
@export var bands: Dictionary = {
	"fish": [28, 18, 28, 42],
	"gazelle": [14, 8, 14, 20],
	"zebra": [8, 5, 8, 12],
	"croc": [3, 2, 3, 5],
	"heron": [2, 1, 2, 3],
	"bigfish": [2, 1, 2, 4],
	"vulture": [2, 0, 2, 3],
	"hyena": [3, 2, 3, 4],
	"lion": [2, 1, 2, 3],
	"hippo": [1, 1, 1, 2],
	"frog": [3, 2, 3, 6],
	"turtle": [2, 1, 2, 4],
	"warthog": [2, 1, 2, 4],
	"monitor": [1, 0, 1, 3],
}
@export var global_cap: int = 80
## species -> [budget replenish /s, budget cap, group min, group max, min seconds between group starts, initial budget]
@export var immigration: Dictionary = {
	"fish": [0.16, 10.0, 3, 5, 15.0, 4.0],
	"gazelle": [0.055, 6.0, 2, 4, 30.0, 3.0],
	"zebra": [0.033, 4.0, 2, 3, 40.0, 2.0],
	"croc": [0.010, 2.0, 1, 1, 75.0, 1.0],
	"heron": [0.006, 1.0, 1, 1, 90.0, 0.0],
	"bigfish": [0.008, 1.0, 1, 1, 90.0, 0.0],
	"vulture": [0.006, 1.0, 1, 2, 120.0, 0.0],
	"hyena": [0.005, 2.0, 1, 2, 150.0, 0.0],
	"lion": [0.003, 1.0, 1, 1, 180.0, 0.0],
	"hippo": [0.002, 1.0, 1, 1, 240.0, 0.0],
	"frog": [0.010, 2.0, 1, 2, 60.0, 0.0],
	"turtle": [0.005, 1.0, 1, 1, 120.0, 0.0],
	"warthog": [0.005, 2.0, 1, 2, 120.0, 0.0],
	"monitor": [0.004, 1.0, 1, 1, 150.0, 0.0],
}
@export var habitat_food_min: float = 0.25
@export var croc_habitat_min: float = 0.55
@export var croc_arrival_stage_p: PackedFloat32Array = PackedFloat32Array([0.65, 0.30, 0.05])
@export var gate_clear_radius: float = 35.0
@export var arrival_stagger: float = 0.8
@export var arrival_cancel: float = 10.0
@export var emigrate_food_fail: float = 25.0
@export var emigrate_danger: float = 30.0
@export var crowd_time: float = 20.0
@export var crowd_radius: float = 100.0
@export var crowd_resource: float = 0.35
@export var roam_leave_time: float = 30.0
@export var gate_exit_dist: float = 6.0
@export var gate_threat_block: float = 50.0
@export var migrate_retry: float = 20.0

@export_group("Telemetry")
@export var event_ring: int = 1000
