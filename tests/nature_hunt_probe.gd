extends SceneTree
## Dev probe (research): where does a land predator's day go, and how do its hunts end?
## Runs the production sim for N days and reports, per predator species: population,
## hunt starts, rushes, kills and why hunts were abandoned (from the write-only tally),
## deaths by cause, and the states hungry adults were sampled in. Read-only.
## godot --headless --script res://tests/nature_hunt_probe.gd -- <seed> <days>
const KEYS := ["lion", "leopard", "cheetah", "hyena", "wilddog", "jackal", "heron", "monitor"]

func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var cfg = load("res://resources/nature/nature.tres")
	var sim = NatureSim.new(cfg, a[0])
	sim.generate()
	var days = int(a[1])
	var states = {}
	var energy = {}
	var start_pop = {}
	for k in KEYS:
		states[k] = {}
		energy[k] = [0.0, 0]
		start_pop[k] = sim.pop[sim.keys.find(k)]
	for d in days:
		for t in sim.cfg.ticks_per_day:
			sim.step()
			if t % 10 != 0:
				continue
			for s in sim.n:
				if sim.a_alive[s] == 0:
					continue
				var key = sim.keys[sim.a_sp[s]]
				if not states.has(key) or sim._is_juvenile(s):
					continue
				energy[key][0] += sim.a_energy[s]
				energy[key][1] += 1
				var hungry = "hungry" if sim.a_energy[s] < sim.p_hthr[sim.a_sp[s]] else "fed"
				var w = hungry + "/" + NatureSim.ST_WORD[sim.a_state[s]]
				states[key][w] = int(states[key].get(w, 0)) + 1
		sim.drain_events()
	var T = sim.tally
	for k in KEYS:
		var si = sim.keys.find(k)
		var ab = {}
		for r in NatureTally.AB_N:
			ab[NatureTally.AB_WORD[r]] = T.abandon[si * NatureTally.AB_N + r]
		var causes = {}
		for c in T.NC:
			if T.cause[si * T.NC + c] > 0:
				causes[NatureSim.CAUSE_WORD[c]] = T.cause[si * T.NC + c]
		var st = states[k]
		var tot = 0
		for v in st.values():
			tot += v
		var top = st.keys()
		top.sort_custom(func(p, q): return st[p] > st[q])
		var sh = []
		for w in top.slice(0, 10):
			sh.append("%s %d%%" % [w, roundi(100.0 * st[w] / maxf(1, tot))])
		print("== %s  pop %d -> %d  births %d  mean adult energy %.2f" % [k, start_pop[k], sim.pop[si], T.births[si], energy[k][0] / maxf(1, energy[k][1])])
		print("   hunts %d  rushes %d  kills %d  meat eaten %.0f  abandon %s" % [T.hunt_start[si], T.rush[si], T.kill[si], T.meat_eaten[si], JSON.stringify(ab)])
		print("   deaths %s" % JSON.stringify(causes))
		print("   time: %s" % ", ".join(sh))
	if "dbg" in sim:
		var ks = sim.dbg.keys()
		ks.sort()
		for k in ks:
			print("DBG ", k, " ", sim.dbg[k])
	sim.dispose()
	quit()
