extends SceneTree
## Dev probe (research): follows every adult of one predator species through a run and
## prints, per animal: days alive in the run, kills, carcass meals, mean energy, time
## spent hungry, and how it ended. Read-only.
## godot --headless --script res://tests/nature_pred_trace.gd -- <seed> <days> <species>
func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var cfg = load("res://resources/nature/nature.tres")
	var sim = NatureSim.new(cfg, a[0])
	sim.generate()
	var days = int(a[1])
	var sp = a[2]
	var si = sim.keys.find(sp)
	var info = {}
	var k0 = sim.tally.kill[si]
	for d in days:
		for t in cfg.ticks_per_day:
			sim.step()
			if t % 4 != 0:
				continue
			for s in sim.n:
				if sim.a_alive[s] == 0 or sim.a_sp[s] != si or sim._is_juvenile(s):
					continue
				var id = sim.a_id[s]
				if not info.has(id):
					info[id] = {"sex": sim.a_sex[s], "n": 0, "e": 0.0, "hungry": 0, "starving": 0, "st": {}, "first": d, "last": d, "eat": 0, "dmin": 1e9}
				var r = info[id]
				r["n"] += 1
				r["e"] += sim.a_energy[s]
				r["last"] = d
				if sim.a_energy[s] < 0.5: r["hungry"] += 1
				if sim.a_energy[s] <= 0.0: r["starving"] += 1
				if sim.a_state[s] == NatureSim.ST.EAT: r["eat"] += 1
				var w = NatureSim.ST_WORD[sim.a_state[s]]
				r["st"][w] = int(r["st"].get(w, 0)) + 1
		for e in sim.drain_events():
			if e["kind"] == "death":
				var ids = e["ids"]
				if ids.size() > 1 and info.has(int(ids[1])):
					info[int(ids[1])]["kills"] = int(info[int(ids[1])].get("kills", 0)) + 1
				if info.has(int(ids[0])):
					info[int(ids[0])]["end"] = NatureSim.CAUSE_WORD[e["cause"]] + " d%d" % d
	print("kills total ", sim.tally.kill[si] - k0)
	for id in info:
		var r = info[id]
		var st = r["st"]
		var top = st.keys()
		top.sort_custom(func(p, q): return st[p] > st[q])
		var sh = []
		for w in top.slice(0, 5):
			sh.append("%s %d%%" % [w, roundi(100.0 * st[w] / r["n"])])
		print("#%d %s days %d-%d kills %d meanE %.2f hungry %d%% starving %d%% end %s | %s" % [id, "M" if r["sex"] == 1 else "F", r["first"], r["last"], r.get("kills", 0), r["e"] / r["n"], 100 * r["hungry"] / r["n"], 100 * r["starving"] / r["n"], r.get("end", "alive"), ", ".join(sh)])
	sim.dispose()
	quit()
