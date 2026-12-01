extends SceneTree
## DEV FIXTURE (research): one predator group in a prey-rich patch. Empty world, N
## predators and M prey of one species placed on savanna near (8-14 tiles from) water,
## then the production ecology runs for D days. Reports each day the predators' energy,
## hunts, rushes, kills and where their time went. Nothing forces any outcome.
## godot --headless --script res://tests/nature_hunt_arena.gd -- <seed> <pred> <n_pred> <prey> <n_prey> <days>
func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var sd = a[0]
	var pk = a[1]
	var npk = int(a[2])
	var qk = a[3]
	var nq = int(a[4])
	var days = int(a[5])
	var cfg: NatureConfig = load("res://resources/nature/nature.tres").duplicate()
	cfg.start_density = 0.0
	var sim = NatureSim.new(cfg, sd)
	sim.generate()
	var L = sim.land
	var spot = Vector2i(-1, -1)
	for r in range(0, 120):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if spot.x >= 0 or maxi(absi(dx), absi(dy)) != r:
					continue
				var x = L.W / 2 + dx
				var y = L.H / 2 + dy
				if x < 20 or y < 20 or x >= L.W - 20 or y >= L.H - 20:
					continue
				var i = y * L.W + x
				if L.water[i] == 0 and L.near_d[i] >= 8 and L.near_d[i] <= 14 and L.tree[i] < 0.3 and L.grass[i] > 0.4 and L.elev[i] < L.mountain_e:
					spot = Vector2i(x, y)
	var rr = RandomNumberGenerator.new()
	rr.seed = hash("arena-" + sd)
	var pi = sim.keys.find(pk)
	var qi = sim.keys.find(qk)
	var al := PackedFloat32Array()
	al.resize(NatureGenetics.A)
	al.fill(1.0)
	var preds = []
	var gid = 0
	if sim.p_social[pi] == 2:
		gid = sim.next_group
		sim.next_group += 1
	for k in npk:
		var id = sim._spawn(pi, spot.x + 0.5 + rr.randf_range(-1, 1), spot.y + 0.5 + rr.randf_range(-1, 1), k % 2, sim.p_mature[pi] * 1.5, 0, 0, 0, gid, al, 0)
		sim.r_founder[id] = 1
		sim.a_energy[sim.slot_of[id]] = 0.45
		preds.append(id)
		if gid > 0 and k == 0:
			sim.g_leader[gid] = id
	var qg = sim.next_group
	sim.next_group += 1
	for k in nq:
		var p = Vector2(spot.x + rr.randf_range(-15, 15), spot.y + rr.randf_range(-15, 15))
		if not sim._valid_home(qi, int(p.x), int(p.y)):
			p = Vector2(spot.x + 0.5, spot.y + 0.5)
		var id = sim._spawn(qi, p.x, p.y, k % 2, sim.p_mature[qi] * 1.5, 0, 0, 0, qg if sim.p_social[qi] == 1 else 0, al, 0)
		sim.r_founder[id] = 1
		if k == 0 and sim.p_social[qi] == 1:
			sim.g_leader[qg] = id
	sim._count_pop()
	sim._rebuild_grid()
	var T = sim.tally
	print("spot ", spot, " pred ", pk, " x", npk, " prey ", qk, " x", nq)
	var st = {}
	for d in days:
		for t in cfg.ticks_per_day:
			sim.step()
			for id in preds:
				if sim.slot_of.has(id):
					var w = NatureSim.ST_WORD[sim.a_state[sim.slot_of[id]]]
					st[w] = int(st.get(w, 0)) + 1
		sim.drain_events()
		var es = []
		for id in preds:
			es.append("%.2f" % sim.a_energy[sim.slot_of[id]] if sim.slot_of.has(id) else "dead")
		print("day %2d E %s hunts %d rushes %d kills %d meat %.0f prey %d carc %d" % [d + 1, " ".join(es), T.hunt_start[pi], T.rush[pi], T.kill[pi], T.meat_eaten[pi], sim.pop[qi], sim.carc.size()])
	var ab = {}
	for r in NatureTally.AB_N:
		ab[NatureTally.AB_WORD[r]] = T.abandon[pi * NatureTally.AB_N + r]
	print("abandon ", ab)
	var tot = 0
	for v in st.values(): tot += v
	var ks = st.keys()
	ks.sort_custom(func(p, q): return st[p] > st[q])
	var sh = []
	for k in ks: sh.append("%s %d%%" % [k, roundi(100.0 * st[k] / tot)])
	print("time ", ", ".join(sh))
	sim.dispose()
	quit()
