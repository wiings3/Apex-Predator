extends SceneTree
func _initialize(): _go.call_deferred()
func _go():
	var wc = WorldGenConfig.new()
	var wi = WorldInit.new("12345", true, wc, root, load("res://scenes/world/run_world.tscn"))
	var t0 = Time.get_ticks_msec()
	var st = wi.run_blocking()
	print("state ", st, " ms ", Time.get_ticks_msec() - t0)
	print(JSON.stringify(wi.report, "  "))
	if wi.world:
		var w = wi.world
		print("t ", w.sim_time, " tick ", w.tick_count, " player ", w.player.global_position, " ptime ", w.player_time(), " kills ", w.npc_kills, " meals ", w.npc_meals, " growth ", w.growth_events, " chronicle ", w.telemetry.chronicle.size())
	quit()
