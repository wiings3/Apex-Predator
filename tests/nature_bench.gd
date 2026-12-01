extends SceneTree
## Headless Natural History benchmark (spec 7 / N35). Same script runs on older builds.
## godot --headless --script res://tests/nature_bench.gd -- <seed> <days> [boundary]
## Prints one JSON line: tick median / p95 / max (ms), ticks per second, live animals,
## archive records and static memory, plus memory growth per 10,000 records.

func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var sd = a[0] if a.size() > 0 else "42"
	var days = int(a[1]) if a.size() > 1 else 120
	var cfg = load("res://resources/nature/nature.tres")
	if a.size() > 2 and "boundary_mode" in cfg:
		cfg.boundary_mode = a[2]
	var t0 = Time.get_ticks_msec()
	var sim = NatureSim.new(cfg, sd)
	sim.generate()
	var gen_ms = Time.get_ticks_msec() - t0
	var mem0 = OS.get_static_memory_usage()
	var rec0 = sim.r_sp.size()
	var us := PackedInt32Array()
	var live := PackedInt32Array()
	var tpd = cfg.ticks_per_day
	var w0 = Time.get_ticks_msec()
	for d in days:
		for k in tpd:
			var t1 = Time.get_ticks_usec()
			sim.step()
			us.append(Time.get_ticks_usec() - t1)
		live.append(sim.alive_count())
		if sim.has_method("drain_events"):
			sim.drain_events()
	var wall = (Time.get_ticks_msec() - w0) / 1000.0
	var mem1 = OS.get_static_memory_usage()
	var rec1 = sim.r_sp.size()
	var sorted = us.duplicate()
	sorted.sort()
	var n = sorted.size()
	var live_sorted = live.duplicate()
	live_sorted.sort()
	var out = {"seed": sd, "days": days, "ticks": n, "gen_ms": gen_ms, "median_ms": sorted[n / 2] / 1000.0, "p95_ms": sorted[int(n * 0.95)] / 1000.0,
		"max_ms": sorted[n - 1] / 1000.0, "ticks_per_s": n / maxf(0.001, wall), "live_median": live_sorted[live_sorted.size() / 2], "live_end": sim.alive_count(),
		"records_start": rec0, "records_end": rec1, "mem_start": mem0, "mem_end": mem1,
		"bytes_per_10k_records": (mem1 - mem0) / maxf(1.0, rec1 - rec0) * 10000.0}
	print("BENCH ", JSON.stringify(out))
	if sim.has_method("dispose"):
		sim.dispose()
	quit()
