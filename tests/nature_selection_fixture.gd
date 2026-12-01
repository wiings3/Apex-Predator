extends SceneTree
## DEV TEST FIXTURE (spec 8.2): can heritable drought tolerance change survival and
## reproduction under real water stress? Builds an empty world (no other animals), places
## 120 gazelles in two drought-tolerance bands (genotype 0.85 and 1.15 at the drought
## locus, every other locus 1.0) with balanced sex, age and location, then runs the
## production ecology for N years with or without a map-wide rainfall cut to 25%.
## Nothing forces any outcome: survival and births come from the simulation.
##
## godot --headless --script res://tests/nature_selection_fixture.gd -- <seed> <drought 0|1> <mutation 0|1> <years> <out.json>

const BANDS := [0.85, 1.15]


func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var sd = a[0]
	var drought = a[1] == "1"
	var mutation = a[2] == "1"
	var years = int(a[3])
	var out_path = a[4]
	var cfg: NatureConfig = load("res://resources/nature/nature.tres").duplicate()
	cfg.start_density = 0.0
	var sim = NatureSim.new(cfg, sd)
	sim.generate()
	sim.gen.mutation_on = mutation
	var L = sim.land
	var si = sim.keys.find("gazelle")
	# a savanna-like dry tile 8-14 tiles from permanent water, near the map centre
	var spot = Vector2i(-1, -1)
	for r in range(0, 120):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if spot.x >= 0 or maxi(absi(dx), absi(dy)) != r:
					continue
				var x = L.W / 2 + dx
				var y = L.H / 2 + dy
				if x < 10 or y < 10 or x >= L.W - 10 or y >= L.H - 10:
					continue
				var i = y * L.W + x
				if L.water[i] == 0 and L.near_d[i] >= 8 and L.near_d[i] <= 14 and L.tree[i] < 0.3 and L.grass[i] > 0.3 and L.elev[i] < L.mountain_e:
					spot = Vector2i(x, y)
	var r = RandomNumberGenerator.new()
	r.seed = hash("selection-fixture-" + sd)
	var ids = {0: [], 1: []}
	for k in 120:
		var band = k % 2
		var al := PackedFloat32Array()
		al.resize(NatureGenetics.A)
		al.fill(1.0)
		al[2 * NatureGenetics.DROUGHT] = BANDS[band]
		al[2 * NatureGenetics.DROUGHT + 1] = BANDS[band]
		var sex = (k / 2) % 2
		var age = sim.p_mature[si] * (1.2 + 0.1 * ((k / 4) % 10))
		var p = Vector2(spot.x + 0.5, spot.y + 0.5)
		for t in 20:
			var q = Vector2(spot.x + r.randf_range(-4, 4), spot.y + r.randf_range(-4, 4))
			if sim._valid_home(si, int(q.x), int(q.y)):
				p = q
				break
		var id = sim._spawn(si, p.x, p.y, sex, age, 0, 0, 0, 0, al, 0)
		sim.r_founder[id] = 1
		var s = sim.slot_of[id]
		sim.a_energy[s] = 0.8
		sim.a_hydr[s] = 0.9
		ids[band].append(id)
	sim._count_pop()
	sim._rebuild_grid()
	if drought:
		L.set_rain_mod("all", 0.25)
	var tpd = cfg.ticks_per_day
	var yearly = []
	for d in years * cfg.days_per_year:
		for k in tpd:
			sim.step()
		sim.drain_events()
		if (d + 1) % cfg.days_per_year == 0:
			yearly.append(_tally(sim, ids, si))
	var res = {"seed": sd, "drought": drought, "mutation": mutation, "years": years, "spot": [spot.x, spot.y], "yearly": yearly, "final": _tally(sim, ids, si)}
	var f = FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(res))
	f.close()
	print("SELECTION ", JSON.stringify(res["final"]))
	sim.dispose()
	quit()


## Founders alive per band, offspring per founder band (via either parent), and the
## drought genotype distribution of living animals born in the run.
func _tally(sim: NatureSim, ids: Dictionary, si: int) -> Dictionary:
	var out = {"day": sim.day_f(), "living_total": sim.pop[si]}
	var band_of = {}
	for b in ids:
		var alive = 0
		var deaths = {}
		for id in ids[b]:
			band_of[id] = b
			if sim.slot_of.has(id):
				alive += 1
			elif sim.r_death[id] >= 0.0:
				var c = NatureSim.CAUSE_WORD[sim.r_cause[id]]
				deaths[c] = int(deaths.get(c, 0)) + 1
		out["band_%s_alive" % BANDS[b]] = alive
		out["band_%s_deaths" % BANDS[b]] = deaths
	var kids_by = {0: 0, 1: 0}
	var born = []
	for id in range(1, sim.r_sp.size()):
		if sim.r_founder[id] != 0 or sim.r_sp[id] != si:
			continue
		for p in [sim.r_mother[id], sim.r_father[id]]:
			if band_of.has(p):
				kids_by[band_of[p]] += 1
		var g = NatureGenetics.genotype(sim.r_al, id * NatureGenetics.A, NatureGenetics.DROUGHT)
		born.append([g, sim.slot_of.has(id)])
	out["offspring_of_band_%s" % BANDS[0]] = kids_by[0]
	out["offspring_of_band_%s" % BANDS[1]] = kids_by[1]
	var n = born.size()
	var mean_all = 0.0
	var living = []
	for b in born:
		mean_all += b[0]
		if b[1]:
			living.append(b[0])
	out["born_n"] = n
	out["born_mean_drought"] = mean_all / n if n > 0 else null
	out["born_living_n"] = living.size()
	var ml = 0.0
	for v in living:
		ml += v
	out["born_living_mean_drought"] = ml / living.size() if living.size() > 0 else null
	return out
