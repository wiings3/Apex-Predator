class_name BalanceConfig
extends Resource
## Global combat/world constants (spec 3, 4, 5, 6, 8). Edit balance.tres, not code.

@export_group("World")
@export var world_size: Vector2 = Vector2(1280, 896)
@export var river_points: PackedVector2Array = PackedVector2Array([Vector2(620,0),Vector2(608,128),Vector2(544,256),Vector2(608,384),Vector2(736,512),Vector2(704,640),Vector2(640,768),Vector2(672,896)])
@export var deep_half_width: float = 74.0
@export var shallow_half_width: float = 98.0
@export var tile_size: int = 8
@export var player_start: Vector2 = Vector2(600, 144)
@export var boss_home: Vector2 = Vector2(656, 776)
@export var rival_homes: PackedVector2Array = PackedVector2Array([Vector2(567,280),Vector2(700,512),Vector2(640,640)])
@export var reed_ys: PackedFloat32Array = PackedFloat32Array([100,220,340,465,590,690])
@export var reed_size: Vector2 = Vector2(24, 16)
@export var reed_visibility: float = 0.75
@export var reed_speed_fraction: float = 0.35
@export var boss_territory_hint_radius: float = 150.0

@export_group("Population")
@export var fish_target: int = 28
@export var gazelle_target: int = 14
@export var zebra_target: int = 8
@export var fish_school_ys: PackedFloat32Array = PackedFloat32Array([100,200,300,420,540,650,760])
@export var gazelle_homes: PackedVector2Array = PackedVector2Array([Vector2(310,180),Vector2(920,380)])
@export var zebra_homes: PackedVector2Array = PackedVector2Array([Vector2(300,560),Vector2(1000,680)])
@export var replace_interval: float = 4.0
@export var replace_min_player_dist: float = 160.0
@export var replace_min_predator_dist: float = 30.0
@export var replace_attempts: int = 16
@export var carcass_lifetime: float = 35.0

@export_group("Movement")
@export var decel_factor: float = 1.4
@export var submerged_speed_mult: float = 0.80
@export var recovery_move_mult: float = 0.45
@export var recovery_turn_mult: float = 0.60
@export var windup_move_mult: float = 0.30
@export var herbivore_shallow_mult: float = 0.70
@export var routine_speed_mult: float = 0.45
@export var fish_routine_mult: float = 0.50
@export var croc_patrol_mult: float = 0.55

@export_group("Lunge")
@export var lunge_cost: float = 18.0
@export var lunge_duration: float = 0.20
@export var lunge_speed_mult: float = 2.75
@export var lunge_recovery: float = 0.22
@export var lunge_cooldown: float = 0.85
@export var npc_lunge_bite_fraction: float = 0.60

@export_group("Bite")
@export var bite_cost: float = 6.0
@export var player_bite_windup: float = 0.10
@export var player_bite_recovery: float = 0.38
@export var bite_arc_deg: float = 75.0
@export var flank_vulnerability: float = 1.25
@export var flank_angle_deg: float = 65.0
@export var frontal_arc_deg: float = 60.0
@export var frontal_protection: float = 0.75
@export var holder_release_recovery: float = 0.28
@export var victim_release_recovery: float = 0.18

@export_group("Grapple")
@export var grapple_fail_ratio: float = 0.65
@export var grapple_control_ratio: float = 1.20
@export var grapple_break_ratio: float = 0.50
@export var grapple_break_time: float = 0.25
@export var holder_speed_controlled: float = 0.62
@export var holder_speed_contested: float = 0.34
@export var contest_escape_factor: float = 0.20
@export var contest_speed_cap: float = 0.45
@export var holder_drain_controlled: float = 5.0
@export var holder_drain_contested: float = 11.0
@export var victim_drain_controlled: float = 4.0
@export var victim_drain_contested: float = 9.0
@export var fish_victim_drain: float = 6.0
@export var drown_delay: float = 0.75
@export var drown_stamina: float = 10.0
@export var drown_hp: float = 4.0
@export var fish_land_hp: float = 8.0
@export var fish_flop_speed: float = 15.0

@export_group("Death roll")
@export var roll_cost: float = 20.0
@export var roll_cooldown: float = 1.0
@export var roll_impact: float = 0.14
@export var roll_duration: float = 0.32
@export var roll_damage_mult: float = 1.65
@export var roll_stamina_damage: float = 12.0

@export_group("Counters")
@export var zebra_kick_first: float = 0.70
@export var zebra_kick_interval: float = 1.45
@export var zebra_kick_windup: float = 0.22
@export var zebra_kick_damage: float = 9.0
@export var zebra_kick_shallow_damage: float = 6.0
@export var zebra_kick_stamina: float = 8.0
@export var zebra_kick_cost: float = 10.0
@export var zebra_cornered_windup: float = 0.35
@export var zebra_cornered_range: float = 14.0
@export var zebra_cornered_cooldown: float = 2.0
@export var croc_struggle_first: float = 0.65
@export var croc_struggle_interval: float = 1.25
@export var croc_struggle_cost: float = 12.0
@export var croc_struggle_telegraph: float = 0.18
@export var player_struggle_cooldown: float = 0.8

@export_group("Stamina")
@export var regen_delay: float = 0.50
@export var flee_cost_herbivore: float = 3.0
@export var flee_cost_fish: float = 4.0
@export var exhausted_flee_mult: float = 0.80
@export var exhausted_recover_threshold: float = 15.0

@export_group("Feeding")
@export var feed_range_bonus: float = 14.0

@export_group("AI")
## Spec 7.4: "Rival may attack a smaller croc outside home if viable prey".
@export var rivals_hunt_smaller_crocs: bool = true
## Interpretation flag: only hunt a smaller croc when no viable fish/herbivore is remembered.
@export var croc_prey_last_resort: bool = true

@export_group("Perception")
@export var perception_interval: float = 0.2
@export var scan_factor: float = 1.30
@export var fast_visibility: float = 1.20
@export var fast_fraction: float = 0.70
@export var slow_visibility: float = 0.80
@export var slow_fraction: float = 0.10
@export var submerged_vis_herbivore: float = 0.22
@export var submerged_vis_fish: float = 0.72
@export var submerged_vis_croc: float = 0.80
@export var rear_angle_deg: float = 100.0
@export var rear_modifier: float = 0.75
@export var min_detect_range: float = 12.0
@export var memory_time: float = 1.5
@export var attacked_memory_time: float = 2.5

@export_group("Progression")
@export var adaptation_milestones: PackedInt32Array = PackedInt32Array([25,65,105,155,210])
@export var adaptation_offer_count: int = 3

@export_group("UI")
@export var fail_text_time: float = 0.7
@export var fail_text_rate: float = 0.75
@export var damage_number_time: float = 0.65
@export var npc_bar_time: float = 3.0
@export var boss_bar_range: float = 220.0
@export var controls_visible_time: float = 45.0
