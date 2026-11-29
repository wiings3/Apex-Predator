extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w = load("res://scenes/world/run_world.tscn").instantiate()
	root.add_child(w)
	w.start_run(12345)
	w.running = false
	w.player_ctrl.scripted = true
	w.player.global_position = Vector2(1200, 40)  # park player far away on land
	for a in w.animals:
		a.died.connect(func(x): print("%.2f died %s id=%d cause=%s kind=%s pos=%s terr=%d" % [w.sim_time, x.species, x.entity_id, x.last_damage_species, x.last_damage_kind, x.global_position.round(), x.terrain]))
	for i in 60 * 30:
		w.step(1.0 / 60.0)
	quit()
