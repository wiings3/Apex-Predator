extends SceneTree
## Quick headless smoke: build a run, simulate N seconds, print ecosystem stats.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scn: PackedScene = load("res://scenes/world/run_world.tscn")
	var w = scn.instantiate()
	root.add_child(w)
	w.start_run(4)
	w.running = false
	w.player_ctrl.scripted = true
	if OS.get_cmdline_user_args().has("park"):
		w.player.global_position = Vector2(1200, 40)
	var dt = 1.0 / 60.0
	for i in 60 * 120:
		w.step(dt)
		if w.frozen:
			break
	var counts = {}
	for a in w.animals:
		counts[a.species] = counts.get(a.species, 0) + 1
	print("t=", w.sim_time, " counts=", counts, " npc_kills=", w.npc_kills, " npc_meals=", w.npc_meals, " carcasses=", w.carcasses.size(), " player_hp=", w.player.hp, " frozen=", w.frozen, " cause=", w.death_cause)
	quit()
