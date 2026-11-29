extends Camera2D
## Follows the player with no smoothing; limits keep the view inside the world (spec 3.1).

var target: Node2D


func _ready() -> void:
	position_smoothing_enabled = false
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	make_current()


func _physics_process(_d: float) -> void:
	if target == null:
		var eco = get_parent()
		if eco and eco.get("player"):
			target = eco.player
	if target:
		global_position = target.global_position.round()
