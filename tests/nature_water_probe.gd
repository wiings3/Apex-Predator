extends SceneTree
## Who is standing in deep water, and why? Runs the production sim for N days and,
## every day, counts land and air animals on deep-water tiles by species and state.
## godot --headless --script res://tests/nature_water_probe.gd -- <seed> <days>
func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var sd = a[0] if a.size() > 0 else "42"
	var days = int(a[1]) if a.size() > 1 else 60
	var cfg: NatureConfig = load("res://resources/nature/nature.tres")
	var sim = NatureSim.new(cfg, sd)
	sim.generate()
	var L = sim.land
	var tot_land = 0
	var tot_deep = 0
	var far = 0
	var by = {}
	var dry_far = {}
	var out3 = 0
	var by3 = {}
	for d in days:
		for k in cfg.ticks_per_day:
			sim.step()
		sim.drain_events()
		for s in sim.n:
			if sim.a_alive[s] != 1:
				continue
			var si = sim.a_sp[s]
			var h = sim.p_hab[si]
			if h != NatureSim.HB.LAND and h != NatureSim.HB.AIR:
				continue
			tot_land += 1
			var i = sim._tile(sim.a_x[s], sim.a_y[s])
			if L.water[i] == 0:
				continue
			if h == NatureSim.HB.LAND:
				var cd = _cheb_dry(sim, int(sim.a_x[s]), int(sim.a_y[s]))
				if cd >= 3:
					out3 += 1
					var k3 = sim.keys[si] + "/" + NatureSim.ST_WORD[sim.a_state[s]]
					by3[k3] = int(by3.get(k3, 0)) + 1
			var jd = sim._nearest_not_deep(int(sim.a_x[s]), int(sim.a_y[s]), 128, 0)
			var dd = 0.0
			if jd >= 0:
				dd = Vector2(jd % L.W + 0.5, jd / L.W + 0.5).distance_to(Vector2(sim.a_x[s], sim.a_y[s]))
			if dd > 3.0 and not (h == NatureSim.HB.AIR and sim._airborne(s)):
				var kk = "%s/%s/w%d" % [sim.keys[si], NatureSim.ST_WORD[sim.a_state[s]], L.water[i]]
				dry_far[kk] = int(dry_far.get(kk, 0)) + 1
			if L.water[i] != 2:
				continue
			# flying birds over water are fine
			if h == NatureSim.HB.AIR and sim._airborne(s):
				continue
			tot_deep += 1
			var j = sim._nearest_not_deep(int(sim.a_x[s]), int(sim.a_y[s]), 128)
			var dist = 0.0
			if j >= 0:
				dist = Vector2(j % L.W + 0.5, j / L.W + 0.5).distance_to(Vector2(sim.a_x[s], sim.a_y[s]))
			if dist > 3.0:
				far += 1
			var key = "%s/%s%s" % [sim.keys[si], NatureSim.ST_WORD[sim.a_state[s]], "/far" if dist > 3.0 else ""]
			by[key] = int(by.get(key, 0)) + 1
	print("seed %s days %d: land/air animal-days %d, in deep water %d (%.3f%%), >3 tiles from edge %d" % [sd, days, tot_land, tot_deep, 100.0 * tot_deep / maxf(1, tot_land), far])
	var ks = by.keys()
	ks.sort_custom(func(p, q): return by[p] > by[q])
	for k in ks.slice(0, 25):
		print("  ", k, " ", by[k])
	print("LAND animal-days 3+ tiles (ring) from dry ground: ", out3, " ", by3)
	print(" >3 tiles from dry ground (any water):")
	var k2 = dry_far.keys()
	k2.sort_custom(func(p, q): return dry_far[p] > dry_far[q])
	for k in k2.slice(0, 25):
		print("  ", k, " ", dry_far[k])
	sim.dispose()
	quit()


func _cheb_dry(sim, x, y):
	for r in range(1, 9):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and sim.land.inside(x + dx, y + dy) and sim.land.water[(y + dy) * sim.land.W + x + dx] == 0:
					return r
	return 9
