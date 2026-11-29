extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w = load("res://scenes/world/run_world.tscn").instantiate()
	root.add_child(w)
	var seed = int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 3
	w.start_run(seed)
	w.running = false
	w.player_ctrl.scripted = true
	w.player.damaged.connect(func(_a, amt, att, kind): print("%.2f player hit %.1f by %s kind=%s ai=%s reason=%s act=%s dist_home=%.0f" % [w.sim_time, amt, att.name if att else "-", kind, att.controller.state_name() if att and att.controller else "", att.controller.get("duel_reason") if att and att.controller else "", att.action_name() if att else "", att.global_position.distance_to(att.home) if att is Crocodile else 0]))
	for i in 60 * 60:
		w.step(1.0 / 60.0)
		if w.frozen:
			break
	quit()
