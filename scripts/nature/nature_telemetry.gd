class_name NatureTelemetry
extends RefCounted
## Research telemetry for the Natural History simulation (spec "Stability and Genetics"
## section 2.2). Reads the simulation's state, records and cumulative tally; never writes
## to the simulation and never draws from its random streams, so a run with telemetry is
## the same run as one without.
##
## Cadences: world + species samples every 5 days; region + food-web summaries every
## season; species annual reports every year. Census accounting and state invariants
## are checked at every 5-day sample.

const SAMPLE_DAYS := 5

var sim: NatureSim
var land: NatureLand
var S: int = 0
var NC: int = 0
var R: int = 0

# previous snapshots for differences
var _tal_sample: Dictionary = {}
var _tal_season: Dictionary = {}
var _tal_year: Dictionary = {}
var _living_prev := PackedInt32Array()
var _living_year0 := PackedInt32Array()
var _next_id_sample: int = 1
var _next_id_season: int = 1
var _next_id_year: int = 1

# per-year accumulators
var female_days := PackedFloat32Array()      # mature-female exposure (days), from 5-day samples
var founders := PackedInt32Array()
var peak := PackedInt32Array()
var low := PackedInt32Array()

# per-season accumulators from events
var reg_births := PackedInt32Array()         # [r * S + si]
var reg_deaths := PackedInt32Array()
var reg_entries := PackedInt32Array()        # [r] group entries ("moved" events)

# outputs (rows are Dictionaries; the runner serialises them)
var failures: Array = []                     # invariant failure strings
var history_events: Array = []               # transitions (extirpation, disappearance, ...)
var region_absent := {}                      # "r:si" -> seasons absent (local extirpation debounce)
var region_seen := {}                        # "r:si" -> true once occupied
var world_absent := PackedByteArray()
var capacity_censored: bool = false


func _init(p_sim: NatureSim) -> void:
	sim = p_sim
	land = sim.land
	S = sim.S
	NC = NatureSim.C.size()
	R = land.regions.size()
	sim._count_pop()
	_living_prev = sim.pop.duplicate()
	_living_year0 = sim.pop.duplicate()
	founders = sim.pop.duplicate()
	peak = sim.pop.duplicate()
	low = sim.pop.duplicate()
	_tal_sample = sim.tally.snapshot()
	_tal_season = _tal_sample.duplicate(true)
	_tal_year = _tal_sample.duplicate(true)
	_next_id_sample = sim.next_id
	_next_id_season = sim.next_id
	_next_id_year = sim.next_id
	female_days.resize(S)
	reg_births.resize(R * S)
	reg_deaths.resize(R * S)
	reg_entries.resize(R)
	world_absent.resize(S)
	for si in S:
		world_absent[si] = 1 if sim.pop[si] == 0 else 0


## Feed the events the simulation committed (the runner drains them once per day).
func ingest(evs: Array) -> void:
	for e in evs:
		match e["kind"]:
			"death":
				var id = int(e["ids"][0])
				var r = land.region[sim._tile(sim.r_dx[id], sim.r_dy[id])]
				reg_deaths[r * S + sim.r_sp[id]] += 1
			"birth":
				var si = int(e["sp"])
				for id in e["ids"]:
					if int(id) > 0 and sim.r_mother[int(id)] > 0 and sim.r_sp[int(id)] == si and sim.r_birth[int(id)] >= sim.day_f() - 1.5:
						var r = sim.r_region[int(id)]
						if r >= 0:
							reg_births[r * S + si] += 1
			"moved":
				if e["ids"].size() > 0:
					var s = sim.slot_of.get(int(e["ids"][0]), -1)
					if s >= 0:
						reg_entries[sim.a_region[s]] += 1
			"cap":
				capacity_censored = true
				history_events.append(_ev("cap_hit", e["text"], -1, -1))
			"drought", "rains", "lake_dry", "lake_low", "lake_recovered", "fire", "extinct", "arrival", "departure", "recolonize", "disappear", "variant", "first_variant":
				history_events.append({"day": float(e["t"]), "kind": e["kind"], "text": e["text"], "ids": e["ids"]})


func _ev(kind: String, text: String, si: int, r: int) -> Dictionary:
	return {"day": sim.day_f(), "kind": kind, "text": text, "sp": sim.keys[si] if si >= 0 else "", "region": r}


# =====================================================================================
# 5-day samples
# =====================================================================================
## Returns {world: Dictionary, species: Array[Dictionary]} and checks invariants.
func sample() -> Dictionary:
	var day = sim.day_f()
	var tal = sim.tally.snapshot()
	var dt = NatureTally.diff(_tal_sample, tal)
	# living counts from the slots themselves
	var living := PackedInt32Array()
	living.resize(S)
	var juv := PackedInt32Array()
	juv.resize(S)
	var rf := PackedInt32Array()
	rf.resize(S)
	var rm := PackedInt32Array()
	rm.resize(S)
	var preg := PackedInt32Array()
	preg.resize(S)
	var se := PackedFloat32Array()
	se.resize(S)
	var sh := PackedFloat32Array()
	sh.resize(S)
	var shl := PackedFloat32Array()
	shl.resize(S)
	var mature_f := PackedInt32Array()
	mature_f.resize(S)
	var bad_num = 0
	var bad_pos = 0
	var bad_deep = 0
	for s in sim.n:
		if sim.a_alive[s] == 0:
			continue
		var si = sim.a_sp[s]
		living[si] += 1
		var e = sim.a_energy[s]
		var hy = sim.a_hydr[s]
		var he = sim.a_health[s]
		if is_nan(e) or is_nan(hy) or is_nan(he) or is_nan(sim.a_x[s]) or is_nan(sim.a_y[s]) or is_inf(sim.a_x[s]) or is_inf(sim.a_y[s]):
			bad_num += 1
			continue
		if sim.a_x[s] < 0.0 or sim.a_y[s] < 0.0 or sim.a_x[s] >= land.W or sim.a_y[s] >= land.H:
			bad_pos += 1
		se[si] += e
		sh[si] += hy
		shl[si] += he
		var j = sim._is_juvenile(s)
		if j:
			juv[si] += 1
		else:
			if sim.a_sex[s] == 0:
				mature_f[si] += 1
			if he >= 0.6 and e >= 0.6:
				if sim.a_sex[s] == 0 and sim.a_preg[s] < 0.0:
					rf[si] += 1
				elif sim.a_sex[s] == 1:
					rm[si] += 1
		if sim.a_preg[s] >= 0.0:
			preg[si] += 1
		var hab = sim.p_hab[si]
		var st = sim.a_state[s]
		if (hab == NatureSim.HB.LAND or hab == NatureSim.HB.AIR) and land.water[sim._tile(sim.a_x[s], sim.a_y[s])] == 2 \
				and (st == NatureSim.ST.REST or st == NatureSim.ST.GRAZE or st == NatureSim.ST.DRINK):
			bad_deep += 1
	if bad_num > 0:
		_fail(day, "%d living animals with NaN/inf state" % bad_num)
	if bad_pos > 0:
		_fail(day, "%d living animals outside the map" % bad_pos)
	if bad_deep > 0:
		# an impossible-terrain state (land animal resting in deep water)
		_fail(day, "%d land animals/birds resting, grazing or drinking in deep water" % bad_deep)
	# census accounting per species and world
	var tot_start = 0
	var tot_end = 0
	var tot_flow = 0
	for si in S:
		var flow = dt["births"][si] + dt["arrivals"][si] - dt["deaths"][si] - dt["departures"][si]
		if _living_prev[si] + flow != living[si]:
			_fail(day, "census %s: start %d + births %d + arrivals %d - deaths %d - departures %d != end %d" % [sim.keys[si], _living_prev[si],
				dt["births"][si], dt["arrivals"][si], dt["deaths"][si], dt["departures"][si], living[si]])
		if sim.pop[si] != living[si]:
			_fail(day, "pop counter %s %d != living slots %d" % [sim.keys[si], sim.pop[si], living[si]])
		tot_start += _living_prev[si]
		tot_end += living[si]
		tot_flow += flow
	if tot_start + tot_flow != tot_end:
		_fail(day, "world census: %d + %d != %d" % [tot_start, tot_flow, tot_end])
	if tot_end != sim.slot_of.size():
		_fail(day, "slot_of has %d entries, %d living slots" % [sim.slot_of.size(), tot_end])
	_check_records(day)
	# world row
	var wet = 0
	var river = 0
	var lake = 0
	var moist = 0.0
	var grass = 0.0
	var tree = 0.0
	var gmin = 0.0
	for i in land.N:
		var w = land.water[i]
		if w > 0:
			wet += 1
			if land.lake[i] >= 0:
				lake += 1
			else:
				river += 1
		moist += land.moist[i]
		grass += land.grass[i]
		tree += land.tree[i]
		gmin = minf(gmin, minf(land.grass[i], land.tree[i]))
	if gmin < 0.0:
		_fail(day, "negative vegetation stock %.4f" % gmin)
	for c in sim.carc:
		if float(c["meat"]) < -1e-4:
			_fail(day, "negative carcass meat")
			break
	var tb = 0
	var td = 0
	var ta = 0
	var tdp = 0
	for si in S:
		tb += dt["births"][si]
		td += dt["deaths"][si]
		ta += dt["arrivals"][si]
		tdp += dt["departures"][si]
	var world = {"day": day, "year": land.year(), "season": land.season_name(), "living": tot_end, "births": tb, "deaths": td,
		"arrivals": ta, "departures": tdp, "wet": wet, "river": river, "lake": lake, "moist": moist / land.N,
		"grass": grass, "tree": tree, "fire": land.fires.size(), "rain60": land.mean_rain_ratio(), "archive": sim.r_sp.size() - 1,
		"carcasses": sim.carc.size(), "cap_blocked": _sum(dt["cap_blocked"])}
	var rows: Array = []
	for si in S:
		var c = living[si]
		var row = {"day": day, "sp": sim.keys[si], "n": c, "juv": juv[si], "adult": c - juv[si], "rep_f": rf[si], "rep_m": rm[si], "preg": preg[si],
			"energy": se[si] / maxf(1, c), "hydr": sh[si] / maxf(1, c), "health": shl[si] / maxf(1, c),
			"births": dt["births"][si], "deaths": dt["deaths"][si], "arrivals": dt["arrivals"][si], "departures": dt["departures"][si],
			"conceptions": dt["conceptions"][si], "miscarriages": dt["miscarriages"][si], "cap_blocked": dt["cap_blocked"][si]}
		for k in range(1, NC):
			row["d_" + _cause_key(k)] = dt["cause"][si * NC + k]
		rows.append(row)
		female_days[si] += mature_f[si] * SAMPLE_DAYS
		peak[si] = maxi(peak[si], c)
		low[si] = mini(low[si], c)
		# world disappearance / return
		if c == 0 and world_absent[si] == 0:
			world_absent[si] = 1
			history_events.append(_ev("world_disappearance", "No living %s on the map" % sim.keys[si], si, -1))
		elif c > 0 and world_absent[si] == 1:
			world_absent[si] = 0
			history_events.append(_ev("recolonization", "%s present on the map again" % sim.keys[si], si, -1))
	_living_prev = living
	_tal_sample = tal
	_next_id_sample = sim.next_id
	return {"world": world, "species": rows}


func _sum(a: PackedInt32Array) -> int:
	var t = 0
	for v in a:
		t += v
	return t


func _cause_key(k: int) -> String:
	return NatureSim.CAUSE_WORD[k].get_slice(" ", 0)


func _fail(day: float, msg: String) -> void:
	if failures.size() < 200:
		failures.append("day %.1f: %s" % [day, msg])


## Records created since the last sample: ids are contiguous, species valid, parents
## older than their children, each child listed once by each known parent, dead records
## closed once.
func _check_records(day: float) -> void:
	if sim.r_sp.size() != sim.next_id:
		_fail(day, "record arrays %d != next_id %d" % [sim.r_sp.size(), sim.next_id])
	for id in range(_next_id_sample, sim.next_id):
		var m = sim.r_mother[id]
		var f = sim.r_father[id]
		if m > 0:
			if m >= id or sim.r_sp[m] != sim.r_sp[id] or sim.r_sex[m] != 0:
				_fail(day, "bad mother link #%d -> #%d" % [id, m])
			elif sim.kids.get(m, []).count(id) != 1:
				_fail(day, "mother #%d lists child #%d %d times" % [m, id, sim.kids.get(m, []).count(id)])
			if sim.r_gen[id] != maxi(sim.r_gen[m], sim.r_gen[f] if f > 0 else 0) + 1:
				_fail(day, "generation of #%d inconsistent" % id)
		if f > 0:
			if f >= id or sim.r_sp[f] != sim.r_sp[id] or sim.r_sex[f] != 1:
				_fail(day, "bad father link #%d -> #%d" % [id, f])
			elif sim.kids.get(f, []).count(id) != 1:
				_fail(day, "father #%d lists child #%d %d times" % [f, id, sim.kids.get(f, []).count(id)])
		if sim.slot_of.has(id) and sim.r_death[id] >= 0.0:
			_fail(day, "#%d is alive with a death record" % id)


# =====================================================================================
# seasonal: regions and food web
# =====================================================================================
func season() -> Dictionary:
	var day = sim.day_f()
	var tal = sim.tally.snapshot()
	var dt = NatureTally.diff(_tal_season, tal)
	var counts := PackedInt32Array()
	counts.resize(R * S)
	var demand := PackedFloat32Array()
	demand.resize(R)
	for s in sim.n:
		if sim.a_alive[s] == 1:
			var r = land.region[sim._tile(sim.a_x[s], sim.a_y[s])]
			counts[r * S + sim.a_sp[s]] += 1
			demand[r] += sim.p_cost[sim.a_sp[s]] * sim.a_cf[s]
	var wet := PackedInt32Array()
	wet.resize(R)
	var veg := PackedFloat32Array()
	veg.resize(R)
	var area := PackedInt32Array()
	area.resize(R)
	for i in land.N:
		var r = land.region[i]
		area[r] += 1
		if land.water[i] > 0:
			wet[r] += 1
		veg[r] += land.grass[i] + land.tree[i]
	var regions: Array = []
	for r in R:
		var rg = land.regions[r]
		var b = (int(rg["cy"]) / NatureLand.WB) * land.BW + int(rg["cx"]) / NatureLand.WB
		var animals = {}
		for si in S:
			var c = counts[r * S + si]
			if c > 0:
				animals[sim.keys[si]] = c
			var key = "%d:%d" % [r, si]
			if c > 0:
				region_seen[key] = true
				region_absent.erase(key)
			elif region_seen.has(key):
				var k = int(region_absent.get(key, 0)) + 1
				region_absent[key] = k
				if k == 1:
					# absent for an entire season after having been present
					history_events.append(_ev("local_extirpation", "%s gone from %s for a full season" % [sim.keys[si], rg["name"]], si, r))
		var births = {}
		var deaths = {}
		for si in S:
			if reg_births[r * S + si] > 0:
				births[sim.keys[si]] = reg_births[r * S + si]
			if reg_deaths[r * S + si] > 0:
				deaths[sim.keys[si]] = reg_deaths[r * S + si]
		regions.append({"day": day, "region": r, "name": rg["name"], "biome": NatureLand.BIOME_NAME[int(rg["biome"])], "area": area[r],
			"wet": wet[r], "veg": veg[r] / maxf(1, area[r]), "rain60": land.blk_60[b], "drought": land.region_drought[r] if r < land.region_drought.size() else 0,
			"animals": animals, "demand": demand[r], "births": births, "deaths": deaths, "group_entries": reg_entries[r]})
	reg_births.fill(0)
	reg_deaths.fill(0)
	reg_entries.fill(0)
	# food web
	var links: Array = []
	for p in S:
		for q in S:
			var a = dt["pp_attempt"][p * S + q]
			var k = dt["pp_kill"][p * S + q]
			if a > 0 or k > 0:
				links.append({"pred": sim.keys[p], "prey": sim.keys[q], "rushes": a, "kills": k})
	var abandons = {}
	for p in S:
		var row = {}
		for r in NatureTally.AB_N:
			var v = dt["abandon"][p * NatureTally.AB_N + r]
			if v > 0:
				row[NatureTally.AB_WORD[r]] = v
		if not row.is_empty():
			abandons[sim.keys[p]] = row
	var hunts = {}
	for p in S:
		if dt["hunt_start"][p] > 0 or dt["kill"][p] > 0:
			hunts[sim.keys[p]] = {"started": dt["hunt_start"][p], "rushes": dt["rush"][p], "kills": dt["kill"][p], "meat_kg": snappedf(dt["meat_eaten"][p], 0.01)}
	var fw = {"day": day, "season": land.season_name(), "links": links, "hunts": hunts, "abandoned": abandons,
		"carcass_created_kg": snappedf(dt["carc_created"], 0.1), "carcass_eaten_kg": snappedf(dt["carc_eaten"], 0.1),
		"carcass_decayed_kg": snappedf(dt["carc_decayed"], 0.1), "carcasses_new": dt["carc_n"]}
	_tal_season = tal
	return {"regions": regions, "foodweb": fw}


# =====================================================================================
# annual
# =====================================================================================
func annual() -> Array:
	var day = sim.day_f()
	var year = int(round(day / sim.cfg.days_per_year))
	var tal = sim.tally.snapshot()
	var dt = NatureTally.diff(_tal_year, tal)
	var out: Array = []
	# ages at death this year (median lifespan of deaths), from the records
	var ages: Array = []
	for si in S:
		ages.append([])
	var y0 = day - sim.cfg.days_per_year
	for id in range(1, sim.next_id):
		var dd = sim.r_death[id]
		if dd >= y0 and dd < day + 0.001:
			ages[sim.r_sp[id]].append(dd - sim.r_birth[id])
	# living traits, ages and regions
	var tnames: Array = sim.trait_names()
	var traits: Array = []                       # [si][k] -> PackedFloat32Array
	var ages_alive: Array = []
	var regs: Array = []
	for si in S:
		var row = []
		for k in tnames.size():
			row.append(PackedFloat32Array())
		traits.append(row)
		ages_alive.append(PackedFloat32Array())
		regs.append({})
	var reg_sex := {}                             # "si:r" -> [mature f, mature m]
	var adults: Array = []                        # [si][k] genotype of mature animals (eligible breeders)
	var alleles: Array = []                       # [si][k] every allele of living animals
	var colors: Array = []                        # [si] -> {albino, melanistic, alb_alleles, mel_alleles}
	for si in S:
		var ra = []
		var rl = []
		for k in tnames.size():
			ra.append(PackedFloat32Array())
			rl.append(PackedFloat32Array())
		adults.append(ra)
		alleles.append(rl)
		colors.append({"albino": 0, "melanistic": 0, "alb_alleles": 0, "mel_alleles": 0, "n": 0})
	for s in sim.n:
		if sim.a_alive[s] == 0:
			continue
		var si = sim.a_sp[s]
		var id = sim.a_id[s]
		var mature = not sim._is_juvenile(s)
		for k in tnames.size():
			var g = sim.trait_of_slot(s, k)
			traits[si][k].append(g)
			if mature:
				adults[si][k].append(g)
			var av = sim.alleles_of(id, k)
			alleles[si][k].append(av.x)
			alleles[si][k].append(av.y)
		var c = sim.r_cos[id]
		var col = NatureGenetics.color_of(c)
		var cr = colors[si]
		cr["n"] += 1
		if col == NatureGenetics.COLOR_ALBINO:
			cr["albino"] += 1
		elif col == NatureGenetics.COLOR_MELANIC:
			cr["melanistic"] += 1
		cr["alb_alleles"] += int((c & NatureGenetics.ALB_1) != 0) + int((c & NatureGenetics.ALB_2) != 0)
		cr["mel_alleles"] += int((c & NatureGenetics.MEL_1) != 0) + int((c & NatureGenetics.MEL_2) != 0)
		ages_alive[si].append(sim.a_age[s])
		var r = sim.a_region[s]
		regs[si][r] = int(regs[si].get(r, 0)) + 1
		if not sim._is_juvenile(s):
			var key = "%d:%d" % [si, r]
			if not reg_sex.has(key):
				reg_sex[key] = [0, 0]
			reg_sex[key][sim.a_sex[s]] += 1
	var viable := PackedInt32Array()
	viable.resize(S)
	for key in reg_sex:
		var v = reg_sex[key]
		if v[0] > 0 and v[1] > 0:
			viable[int(key.get_slice(":", 0))] += v[0] + v[1]
	# breeders this year (parents of children born this year) vs eligible adults
	var breeder_ids: Array = []
	var offspring_ids: Array = []
	for si in S:
		breeder_ids.append({})
		offspring_ids.append([])
	for id in range(_next_id_year, sim.next_id):
		if sim.r_mother[id] > 0:
			var si = sim.r_sp[id]
			offspring_ids[si].append(id)
			breeder_ids[si][sim.r_mother[id]] = true
			if sim.r_father[id] > 0:
				breeder_ids[si][sim.r_father[id]] = true
	for si in S:
		var dcol = NatureTally.DIET_X + S
		var diet = {}
		var tot = 0.0
		for c in dcol:
			tot += dt["diet"][si * dcol + c]
		if tot > 0.0:
			var names = ["plants", "aquatic", "insects", "filter", "milk"]
			for c in dcol:
				var v = dt["diet"][si * dcol + c]
				if v > 0.0 and v / tot >= 0.005:
					diet[names[c] if c < NatureTally.DIET_X else "carcass:" + sim.keys[c - NatureTally.DIET_X]] = snappedf(v / tot, 0.001)
		var a: Array = ages[si]
		a.sort()
		var trait_stats = {}
		var adult_stats = {}
		var allele_var = {}
		for k in tnames.size():
			trait_stats[tnames[k]] = _stats(traits[si][k])
			adult_stats[tnames[k]] = _stats(adults[si][k])
			var st = _stats(alleles[si][k])
			allele_var[tnames[k]] = snappedf(st["sd"] * st["sd"], 0.000001) if st["n"] > 1 else null
		var br = {}
		var of = {}
		for k in tnames.size():
			var bv := PackedFloat32Array()
			for id in breeder_ids[si]:
				bv.append(sim.trait_of_record(id, k))
			var ov := PackedFloat32Array()
			for id in offspring_ids[si]:
				ov.append(sim.trait_of_record(id, k))
			br[tnames[k]] = _stats(bv)
			of[tnames[k]] = _stats(ov)
		var top = []
		var rk = regs[si].keys()
		rk.sort_custom(func(p, q): return regs[si][p] > regs[si][q])
		for r in rk.slice(0, 6):
			top.append({"region": land.regions[r]["name"], "n": regs[si][r]})
		var fy = female_days[si] / sim.cfg.days_per_year
		var aa: PackedFloat32Array = ages_alive[si]
		var row = {"year": year, "day": day, "sp": sim.keys[si], "founders": founders[si], "start": _living_year0[si], "end": sim.pop[si],
			"peak": peak[si], "low": low[si], "viable_breeders": viable[si],
			"births": dt["births"][si], "litters": dt["litters"][si], "deaths": dt["deaths"][si], "arrivals": dt["arrivals"][si], "departures": dt["departures"][si],
			"conceptions": dt["conceptions"][si], "miscarriages": dt["miscarriages"][si], "no_partner": dt["mate_no_partner"][si], "mate_approach": dt["mate_approach"][si], "cap_blocked": dt["cap_blocked"][si],
			"female_years": snappedf(fy, 0.01), "births_per_female_year": snappedf(dt["births"][si] / fy, 0.001) if fy > 0.0 else null,
			"median_age_at_death_days": a[a.size() / 2] if a.size() > 0 else null, "deaths_n": a.size(),
			"hunt_started": dt["hunt_start"][si], "rushes": dt["rush"][si], "kills": dt["kill"][si], "meat_kg": snappedf(dt["meat_eaten"][si], 0.1),
			"diet_energy_share": diet, "traits": trait_stats, "adult_traits": adult_stats, "allele_variance": allele_var, "colors": colors[si],
			"breeders": breeder_ids[si].size(), "breeder_traits": br, "offspring_traits": of,
			"age_days": _stats(aa), "regions": top}
		var causes = {}
		for k in range(1, NC):
			var v = dt["cause"][si * NC + k]
			if v > 0:
				causes[_cause_key(k)] = v
		row["death_causes"] = causes
		out.append(row)
	_tal_year = tal
	_living_year0 = sim.pop.duplicate()
	_next_id_year = sim.next_id
	female_days.fill(0.0)
	for si in S:
		peak[si] = sim.pop[si]
		low[si] = sim.pop[si]
	return out


static func _stats(v: PackedFloat32Array) -> Dictionary:
	var n = v.size()
	if n == 0:
		return {"n": 0}
	var a = Array(v)
	a.sort()
	var m = 0.0
	for x in a:
		m += x
	m /= n
	var var_ = 0.0
	for x in a:
		var_ += (x - m) * (x - m)
	var_ /= maxf(1, n - 1)
	return {"n": n, "mean": snappedf(m, 0.0001), "sd": snappedf(sqrt(var_), 0.0001), "p10": snappedf(a[int(n * 0.1)], 0.0001),
		"p50": snappedf(a[n / 2], 0.0001), "p90": snappedf(a[mini(n - 1, int(n * 0.9))], 0.0001)}
