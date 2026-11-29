class_name GrowthStage
extends Resource
## Player growth stage base values (spec 4.3).

@export var stage_name: String = "JUVENILE"
@export var xp_threshold: int = 0
@export var max_hp: float = 45.0
@export var max_stamina: float = 80.0
@export var grip: float = 24.0
@export var resistance: float = 25.0
@export var bite_damage: float = 9.0
@export var water_speed: float = 83.0
@export var land_speed: float = 49.0
@export var acceleration: float = 400.0
@export var turn_rate: float = 620.0
@export var radius: float = 5.0
@export var snout_offset: float = 7.0
@export var bite_reach: float = 10.0
@export var stamina_regen: float = 15.0
@export var sprite_size: Vector2i = Vector2i(18, 8)
