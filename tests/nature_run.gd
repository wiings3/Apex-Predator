extends SceneTree
## Dev tool: run the Natural History simulation headless and report populations.
## godot --headless --script res://tests/nature_run.gd -- <seed> <days> [report_every_days] [map_dir]

func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var sd = a[0] if a.size() > 0 else "42"
	var days = int(a[1]) if a.size() > 1 else 30
	var every = int(a[2]) if a.size() > 2 else 15
	var cfg = load("res://resources/nature/nature.tres")
	var t0 = Time.get_ticks_msec()
	var sim = NatureSim.new(cfg, sd)
	sim.generate()
	sim.profile = "--profile" in a
	print("generate+populate ms ", Time.get_ticks_msec() - t0, "  animals ", sim.alive_count())
	_report(sim)
	var t1 = Time.get_ticks_msec()
	var sig = 0
	for d in range(1, days + 1):
		for k in cfg.ticks_per_day:
			sim.step()
		for e in sim.drain_events():
			if e["significant"]:
				sig += 1
				if e["kind"] != "moved":
					print("  [d%d] %s" % [int(e["t"]), e["text"]])
		if d % every == 0:
			print("day %d y%d %s  wet %d rain %.2f  alive %d  births %d deaths %d  ms/tick %.2f  causes %s" % [d, sim.land.year(), sim.land.season_name(), sim.land.wet_count(), sim.land.mean_rain_ratio(), sim.alive_count(), sim.births_total, sim.deaths_total,
				float(Time.get_ticks_msec() - t1) / (d * cfg.ticks_per_day), Array(sim.deaths_by)])
			_report(sim)
	print("digest ", sim.digest())
	var ks = sim.stat.keys()
	ks.sort()
	print("stats ", ", ".join(ks.map(func(k): return "%s=%d" % [k, sim.stat[k]])))
	if sim.profile:
		var tot = days * cfg.ticks_per_day
		for k in sim.prof:
			print("  prof %s %.2f ms/tick" % [k, sim.prof[k] / 1000.0 / tot])
	quit()

func _report(sim) -> void:
	sim._count_pop()
	var parts = []
	for si in sim.S:
		parts.append("%s %d" % [sim.keys[si], sim.pop[si]])
	print("   ", ", ".join(parts))
	if not "--diag" in OS.get_cmdline_user_args():
		return
	for si in sim.S:
		var e = 0.0
		var h = 0.0
		var hp = 0.0
		var c = 0
		var st = {}
		for s in sim.n:
			if sim.a_alive[s] == 1 and sim.a_sp[s] == si:
				c += 1
				e += sim.a_energy[s]
				h += sim.a_hydr[s]
				hp += sim.a_health[s]
				var w = sim.ST_WORD[sim.a_state[s]]
				st[w] = int(st.get(w, 0)) + 1
		if c > 0:
			print("     %-10s n=%3d energy %.2f hydr %.2f health %.2f  %s" % [sim.keys[si], c, e / c, h / c, hp / c, st])
