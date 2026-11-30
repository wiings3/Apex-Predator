extends SceneTree
## Frame/physics timing with the experience layer on vs absent (Addendum 11 / P30).
## Usage: xvfb-run godot --rendering-driver opengl3 --script res://tests/presentation_perf.gd -- on|off [seconds]

var main


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	var on = args.size() == 0 or args[0] != "off"
	var secs = float(args[1]) if args.size() > 1 else 30.0
	PresentationSettings._loaded = true
	PresentationSettings.cues = PresentationSettings.Cues.ALL
	main = load("res://scenes/main.tscn").instantiate()
	main.presentation_enabled = on
	root.add_child(main)
	await process_frame
	main.forced_seed = 4242
	main.start_run(); main.finish_loading()
	var w = main.world
	w.player_ctrl.scripted = true
	w.player.global_position = w.habitat.drinks[2].pos + Vector2(-70, 40)
	var deltas = []
	var phys = []
	var t0 = Time.get_ticks_usec()
	var last = t0
	while Time.get_ticks_usec() - t0 < secs * 1e6:
		await process_frame
		var now = Time.get_ticks_usec()
		deltas.append((now - last) / 1000.0)
		last = now
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	deltas.sort()
	phys.sort()
	var avg = 0.0
	for d in deltas: avg += d
	avg /= deltas.size()
	var p95 = deltas[int(deltas.size() * 0.95)]
	var pavg = 0.0
	for d in phys: pavg += d
	pavg /= phys.size()
	print("PERF presentation=%s frames=%d avg_ms=%.2f p95_ms=%.2f physics_avg_ms=%.2f physics_p95_ms=%.2f mem_mb=%.1f living=%d traces=%d" % [str(on), deltas.size(), avg, p95, pavg, phys[int(phys.size() * 0.95)], Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, w.animals.size(), w.traces.total()])
	quit()
