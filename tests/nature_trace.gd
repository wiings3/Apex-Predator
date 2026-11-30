extends SceneTree
## Dev tool: follow a few animals of one species day by day.
## godot --headless --script res://tests/nature_trace.gd -- <seed> <species> <days> [count]

func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var cfg = load("res://resources/nature/nature.tres")
	var sim = NatureSim.new(cfg, a[0])
	sim.generate()
	var si = sim.keys.find(a[1])
	var days = int(a[2])
	var want = int(a[3]) if a.size() > 3 else 3
	var ids = []
	for s in sim.n:
		if sim.a_alive[s] == 1 and sim.a_sp[s] == si and ids.size() < want:
			ids.append(sim.a_id[s])
	for d in days:
		var states = {}
		for k in cfg.ticks_per_day:
			sim.step()
			for id in ids:
				var s = sim.slot_of.get(id, -1)
				if s >= 0:
					var w = sim.ST_WORD[sim.a_state[s]]
					states[id] = states.get(id, {})
					states[id][w] = int(states[id].get(w, 0)) + 1
		for e in sim.drain_events():
			for id in ids:
				if id in e["ids"] and e["kind"] != "moved":
					print("   d%d %s" % [d, e["text"]])
		for id in ids:
			var s = sim.slot_of.get(id, -1)
			if s < 0:
				continue
			var ti = sim._tile(sim.a_x[s], sim.a_y[s])
			print("d%d #%d e%.2f h%.2f hp%.2f pos %d,%d water %d near %d grass %.2f moist %.2f %s" % [d, id, sim.a_energy[s], sim.a_hydr[s], sim.a_health[s], int(sim.a_x[s]), int(sim.a_y[s]), sim.land.water[ti], sim.land.near_d[ti], sim.land.grass[ti], sim.land.moist[ti], states.get(id, {})])
	quit()
