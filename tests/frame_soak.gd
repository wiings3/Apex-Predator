extends SceneTree
## Runs the real game across real engine frames (so queue_free / deferred calls
## actually happen between ticks), at accelerated time scale. Check the log for
## "SCRIPT ERROR" / "ERROR". Usage: godot --headless --script res://tests/frame_soak.gd -- <frames>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var n = int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 6000
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.forced_seed = 777
	main.start_run(); main.finish_loading()
	main.world.player_ctrl.scripted = true
	main.world.player.global_position = Vector2(1240, 40)
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 16
	for i in n:
		await physics_frame
		if main.world.growth.pending_picks > 0 or main.state != main.RunState.RUNNING:
			break
	print("SOAK_DONE sim_time=%.1f npc_kills=%d npc_meals=%d graveyard=%d" % [main.world.sim_time, main.world.npc_kills, main.world.npc_meals, main.world.graveyard.size()])
	quit()
