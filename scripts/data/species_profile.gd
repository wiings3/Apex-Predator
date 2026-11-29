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
