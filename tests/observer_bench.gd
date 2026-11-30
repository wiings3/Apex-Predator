extends SceneTree
## Acceptance 11 (stress): the render-only fixture from the visual spec. 256x256 tiles,
## 2,000 synthetic entities moved every frame, through the real observer scene.
## Usage: xvfb-run godot --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/observer_bench.gd -- [frames] [out.json]
## Reports median / p95 frame time per zoom level, drawn glyphs and memory.

const SCN := "res://scenes/observer/observer.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _pct(a: Array, p: float) -> float:
	var s = a.duplicate()
	s.sort()
	return s[clampi(int(round(p * (s.size() - 1))), 0, s.size() - 1)]


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	var frames = int(args[0]) if args.size() > 0 else 300
	var out_path = args[1] if args.size() > 1 else "user://observer_bench.json"
	root.size = Vector2i(1920, 1080)
	var o = load(SCN).instantiate()
	o.set_meta("fixture", true)
	root.add_child(o)
	while o.world == null or o._initial_zoom:
		await process_frame
	var f: SyntheticWorld = o.world
	var m: GlyphMap = o.map
	o.set_paused(true)
	var report = {"resolution": "1920x1080", "tiles": "%dx%d" % [f.w, f.h], "entities": f.e_id.size(), "frames_per_case": frames,
		"renderer": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_video_adapter_vendor(),
		"cpu": OS.get_processor_name(), "cores": OS.get_processor_count(), "godot": Engine.get_version_info()["string"], "cases": []}
	var cases = [["aggregate, wildlife on", 0, true], ["1x", 1, true], ["2x", 2, true], ["4x", 4, true], ["baseline: map hidden, UI only", 2, true]]
	for c in cases:
		m.set_zoom_level(c[1], m.view_size * 0.5)
		m.show_wildlife_in_aggregate = c[2]
		m.visible = not String(c[0]).begins_with("baseline")
		for i in 30:
			await process_frame
		var times = []
		var cpu = []
		var drawn = 0
		m.drawn_entities = 0
		var t_prev = Time.get_ticks_usec()
		for i in frames:
			var tm = Time.get_ticks_usec()
			f._move_entities()            # every entity gets a chance to move every frame
			var move_ms = (Time.get_ticks_usec() - tm) / 1000.0
			await process_frame
			cpu.append(move_ms + (o.frame_ms[-1] if o.frame_ms.size() > 0 else 0.0) + Performance.get_monitor(Performance.TIME_PROCESS) * 0.0)
			var now = Time.get_ticks_usec()
			times.append((now - t_prev) / 1000.0)
			t_prev = now
			drawn = maxi(drawn, m.drawn_entities)
		var vis_cells = int(m.view_size.x / m.cell_px()) * int(m.view_size.y / m.cell_px())
		var row = {"case": c[0], "cell_px": m.cell_px(), "tiles_per_cell": m.agg_k, "median_ms": snappedf(_pct(times, 0.5), 0.01),
			"p95_ms": snappedf(_pct(times, 0.95), 0.01), "fps_median": snappedf(1000.0 / maxf(0.001, _pct(times, 0.5)), 0.1),
			"script_cpu_median_ms": snappedf(_pct(cpu, 0.5), 0.01), "script_cpu_p95_ms": snappedf(_pct(cpu, 0.95), 0.01),
			"visible_cells": vis_cells, "entity_glyphs_drawn": drawn}
		report["cases"].append(row)
		print(JSON.stringify(row))
	report["memory_static_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)
	report["video_mem_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)
	report["objects"] = Performance.get_monitor(Performance.OBJECT_COUNT)
	report["nodes"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	# simulation cost of the fixture itself (not the renderer)
	var t0 = Time.get_ticks_usec()
	f.advance(100)
	report["fixture_tick_ms"] = snappedf((Time.get_ticks_usec() - t0) / 100000.0, 0.01)
	print(JSON.stringify(report))
	var fh = FileAccess.open(out_path, FileAccess.WRITE)
	fh.store_string(JSON.stringify(report, "  "))
	fh.close()
	quit()
