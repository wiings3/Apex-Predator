extends SceneTree
## Dev probe: counts habitat / capability violations per species over N days.
## godot --headless --script res://tests/nature_habitat_probe.gd -- <seed> <days>

func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var cfg = load("res://resources/nature/nature.tres")
	var sim = NatureSim.new(cfg, a[0])
	sim.generate()
	var days = int(a[1])
	var bad = {}
	var ST = NatureSim.ST
	for d in days:
		for k in cfg.ticks_per_day:
			sim.step()
			for s in sim.n:
				if sim.a_alive[s] == 0:
					continue
				var si = sim.a_sp[s]
				var key = sim.keys[si]
				var i = sim._tile(sim.a_x[s], sim.a_y[s])
				var w = sim.land.water[i]
				var st = sim.a_state[s]
				var hab = sim.p_hab[si]
				var tag = ""
				if hab == NatureSim.HB.LAND and w == 2 and st != ST.FLEE and st != ST.TRAVEL and st != ST.FOLLOW:
					tag = "land_in_deep:" + NatureSim.ST_WORD[st]
				elif hab == NatureSim.HB.LAND and w > 0 and (st == ST.HUNT or st == ST.STALK):
					tag = "land_hunting_in_water"
				elif hab == NatureSim.HB.LAND and w == 1 and (st == ST.REST or st == ST.IDLE or st == ST.GRAZE):
					tag = "land_resting_in_shallows:" + NatureSim.ST_WORD[st]
				elif hab == NatureSim.HB.WATER and w == 0:
					tag = "aquatic_on_land"
				elif hab == NatureSim.HB.AIR and w == 2 and st != ST.SOAR and st != ST.TRAVEL and st != ST.FLEE and st != ST.WANDER and st != ST.FOLLOW and st != ST.HUNT and st != ST.STALK:
					tag = "bird_standing_in_deep:" + NatureSim.ST_WORD[st]
				elif st == ST.GRAZE and w == 2 and hab == NatureSim.HB.LAND:
					tag = "grazing_in_deep"
				if tag != "":
					var kk = key + " " + tag
					bad[kk] = int(bad.get(kk, 0)) + 1
		for e in sim.drain_events():
			if e["kind"] == "death" and e["cause"] == NatureSim.C.PREDATION and e["ids"].size() > 1:
				var killer = e["ids"][1]
				var ksi = sim.r_sp[killer]
				var fs = sim.final_state.get(e["ids"][0], {})
				var ti = sim._tile(float(fs.get("x", 0)), float(fs.get("y", 0)))
				if sim.p_hab[ksi] == NatureSim.HB.LAND and sim.land.water[ti] > 0:
					var kk = sim.keys[ksi] + " killed " + sim.keys[sim.r_sp[e["ids"][0]]] + " in water"
					bad[kk] = int(bad.get(kk, 0)) + 1
	var ks = bad.keys()
	ks.sort_custom(func(x, y): return bad[x] > bad[y])
	for k in ks:
		print("%7d  %s" % [bad[k], k])
	print("done")
	quit()
