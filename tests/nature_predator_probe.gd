extends SceneTree
## Dev probe (research): why do land predators starve? Every 5 days, for each hungry
## land carnivore (energy < hunt threshold), counts eligible prey within its detection
## radius, 2x and 4x that radius, and its home-range constraint. Read-only.
## godot --headless --script res://tests/nature_predator_probe.gd -- <seed> <days>

func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var cfg = load("res://resources/nature/nature.tres")
	var sim = NatureSim.new(cfg, a[0])
	sim.generate()
	var days = int(a[1])
	var keys = ["lion", "leopard", "cheetah", "hyena", "wilddog", "jackal"]
	var st = {}
	for k in keys:
		st[k] = {"samples": 0, "hungry": 0, "in_r": 0, "in_2r": 0, "in_4r": 0, "none_4r": 0, "hunting": 0, "far_home": 0, "starve_deaths": 0, "prey_in_4r_at_starve": 0}
	for d in days:
		for k in cfg.ticks_per_day:
			sim.step()
		for e in sim.drain_events():
			if e["kind"] == "death" and int(e["cause"]) == NatureSim.C.STARVATION:
				var id = int(e["ids"][0])
				var key = sim.keys[sim.r_sp[id]]
				if st.has(key):
					st[key]["starve_deaths"] += 1
					if _prey_within(sim, sim.r_sp[id], sim.r_dx[id], sim.r_dy[id], sim.p_sense[sim.r_sp[id]] * 4.0) > 0:
						st[key]["prey_in_4r_at_starve"] += 1
		if d % 5 != 0:
			continue
		for s in sim.n:
			if sim.a_alive[s] == 0:
				continue
			var si = sim.a_sp[s]
			var key = sim.keys[si]
			if not st.has(key) or sim._is_juvenile(s):
				continue
			var t = st[key]
			t["samples"] += 1
			if sim.a_state[s] == NatureSim.ST.HUNT or sim.a_state[s] == NatureSim.ST.STALK:
				t["hunting"] += 1
			if sim.a_energy[s] >= 0.5:
				continue
			t["hungry"] += 1
			var r = sim.p_sense[si]
			var n1 = _prey_within(sim, si, sim.a_x[s], sim.a_y[s], r)
			var n2 = _prey_within(sim, si, sim.a_x[s], sim.a_y[s], r * 2.0)
			var n4 = _prey_within(sim, si, sim.a_x[s], sim.a_y[s], r * 4.0)
			if n1 > 0:
				t["in_r"] += 1
				var sw = "st_" + NatureSim.ST_WORD[sim.a_state[s]]
				t[sw] = int(t.get(sw, 0)) + 1
				if sim.a_hydr[s] < 0.45: t["thirsty"] = int(t.get("thirsty", 0)) + 1
				if sim.a_carc[s] >= 0: t["has_carc"] = int(t.get("has_carc", 0)) + 1
				t["think_sum"] = int(t.get("think_sum", 0)) + sim.a_think[s]
				if sim.a_group[s] > 0 and sim.g_leader.get(sim.a_group[s], 0) != sim.a_id[s]: t["follower"] = int(t.get("follower", 0)) + 1
			if n2 > 0: t["in_2r"] += 1
			if n4 > 0: t["in_4r"] += 1
			else: t["none_4r"] += 1
			if sim.p_terr[si] > 0.0 and n1 == 0 and n4 > 0:
				t["far_home"] += 1
		if d % 60 == 0:
			print("day ", d, " ", JSON.stringify(st))
	print("FINAL ", JSON.stringify(st))
	quit()


func _prey_within(sim, si: int, x: float, y: float, r: float) -> int:
	var c = 0
	for o in sim._near(x, y, r):
		var e = sim.eats[si * sim.S + sim.a_sp[o]]
		if e == 0:
			continue
		if e == 2 and not sim._vulnerable(o):
			continue
		if sim.p_hab[sim.a_sp[o]] != NatureSim.HB.LAND and sim.p_hab[sim.a_sp[o]] != NatureSim.HB.AMPHI:
			continue
		c += 1
	return c
