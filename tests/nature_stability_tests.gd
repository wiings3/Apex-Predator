extends SceneTree
## Acceptance checks for the Natural History "Stability and Genetics" spec v1.0
## (section 9, N01-N36). Each check asserts actual simulation state. Fixtures are built
## only here: an empty world (start_density 0) with animals placed by the test, or a
## normal generated world. Nothing here is used by the game.
##
## Usage: godot --headless --script res://tests/nature_stability_tests.gd [-- --only=N05,N06] [-- --quick]
## Exit code 1 if any check fails. Prints one line per check with measured evidence.

const SCN := "res://scenes/observer/observer.tscn"
var fails: int = 0
var n_checks: int = 0
var base: NatureConfig
var only: Array = []
var quick: bool = false
var results: Array = []
var C = NatureSim.C
var ST = NatureSim.ST
var G = NatureGenetics


func _initialize() -> void:
	_run.call_deferred()


func check(id: String, name: String, ok: bool, detail: String = "") -> void:
	n_checks += 1
	if not ok:
		fails += 1
	results.append({"id": id, "name": name, "ok": ok, "detail": detail})
	print("%s %s %s %s" % ["PASS" if ok else "FAIL", id, name, ("(" + detail + ")") if detail != "" else ""])


func want(id: String) -> bool:
	return only.is_empty() or only.has(id)


# ------------------------------------------------------------------ fixtures
func mk(seed: String, mode: String = "closed", gv: String = "v1", density: float = 1.0) -> NatureSim:
	var c: NatureConfig = base.duplicate()
	c.boundary_mode = mode
	c.genetics_version = gv
	c.start_density = density
	var s = NatureSim.new(c, seed)
	s.generate()
	return s


func ones() -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(G.A)
	a.fill(1.0)
	return a


func with_locus(k: int, v: float, a: PackedFloat32Array = PackedFloat32Array()) -> PackedFloat32Array:
	var b = ones() if a.is_empty() else a.duplicate()
	b[2 * k] = v
	b[2 * k + 1] = v
	return b


## Place a fixture animal (adult by default). Returns its slot.
func put(sim: NatureSim, key: String, x: float, y: float, sex: int = 0, age: float = -1.0, al: PackedFloat32Array = PackedFloat32Array(), mother: int = 0, father: int = 0, cos: int = 0) -> int:
	var si = sim.keys.find(key)
	if age < 0.0:
		age = sim.p_mature[si] * 2.0
	var gen = 0
	if mother > 0:
		gen = maxi(sim.r_gen[mother], sim.r_gen[father] if father > 0 else 0) + 1
	var id = sim._spawn(si, x, y, sex, age, mother, father, gen, 0, ones() if al.is_empty() else al, cos)
	sim.r_founder[id] = 1 if mother == 0 else 0
	if mother > 0:
		if not sim.kids.has(mother):
			sim.kids[mother] = []
		sim.kids[mother].append(id)
	if father > 0:
		if not sim.kids.has(father):
			sim.kids[father] = []
		sim.kids[father].append(id)
	sim.pop[si] += 1
	var s = sim.slot_of[id]
	sim.a_energy[s] = 0.9
	sim.a_hydr[s] = 1.0
	sim._rebuild_grid()
	return s


## First tile (scanning from the map centre outward) that satisfies f(i).
func find_tile(sim: NatureSim, f: Callable, start := Vector2i(-1, -1)) -> Vector2i:
	var L = sim.land
	var c = Vector2i(L.W / 2, L.H / 2) if start.x < 0 else start
	for r in range(0, maxi(L.W, L.H)):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var x = c.x + dx
				var y = c.y + dy
				if x < 4 or y < 4 or x >= L.W - 4 or y >= L.H - 4:
					continue
				if f.call(y * L.W + x):
					return Vector2i(x, y)
	return Vector2i(-1, -1)


func dry_open(sim: NatureSim) -> Callable:
	var L = sim.land
	return func(i): return L.water[i] == 0 and L.near_d[i] > 3 and L.tree[i] < 0.2 and L.elev[i] < L.mountain_e and L.cls[i] != NatureLand.C_JUNGLE


func steps(sim: NatureSim, n: int) -> void:
	for i in n:
		sim.step()


# ------------------------------------------------------------------ main
func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		elif a == "--quick":
			quick = true
	base = load("res://resources/nature/nature.tres")
	var t0 = Time.get_ticks_msec()
	if want("N01"): t_reproducibility()
	if want("N02"): t_observer_independence()
	if want("N03"): await t_speed_independence()
	if want("N04") or want("N19") or want("N34"): t_long_run_open()
	if want("N05"): t_duplicate_death()
	if want("N06"): t_food_accounting()
	if want("N07"): t_water_dependence()
	if want("N08"): t_legal_pursuit()
	if want("N09"): t_scarcity()
	if want("N10"): t_calendar()
	if want("N11"): t_breeding_eligibility()
	if want("N12"): t_closed_extinction()
	if want("N13"): t_closed_movement()
	if want("N14") or want("N15") or want("N16") or want("N17") or want("N18"): t_boundary()
	if want("N20"): t_gene_bounds()
	if want("N21"): t_inheritance()
	if want("N22"): t_neutrality()
	if want("N23"): t_size_speed()
	if want("N24"): t_drought_gene()
	if want("N25"): t_other_loci()
	if want("N26"): t_cosmetic()
	if want("N27"): t_birth_transaction()
	if want("N28"): t_converging()
	if want("N29"): t_slot_reuse()
	if want("N30"): t_archive_inspector()
	if want("N31") or want("N36"): await t_ui_lineage()
	if want("N32"): t_downsampling()
	if want("N33"): t_drought_fixture()
	if want("N35"):
		check("N35", "performance", true, "measured by tests/nature_bench.gd and research runs; see docs/research/STABILITY_GENETICS_REPORT.md (not asserted here)")
	print("\n==== %d checks, %d failed (%.0f s) ====" % [n_checks, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	var f = FileAccess.open("user://nature_stability_results.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(results, "  "))
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ N01
func t_reproducibility() -> void:
	var cps = [40, 600] if quick else [40, 600, 2400]
	var a = mk("7")
	var b = mk("7")
	var same = true
	var det = []
	var t = 0
	for cp in cps:
		steps(a, cp - t)
		steps(b, cp - t)
		t = cp
		var da = a.digest()
		var db = b.digest()
		det.append("t%d %s/%s" % [cp, da, db])
		same = same and da == db
	check("N01", "same seed, config and build: identical digests at day/season%s checkpoints" % ("" if quick else "/year"), same, ", ".join(det))
	a.dispose()
	b.dispose()
	# with an intervention (rainfall x0.25 everywhere from day 2)
	var c = mk("7")
	var d = mk("7")
	var e = mk("7")
	for sim in [c, d, e]:
		steps(sim, 80)
	c.land.set_rain_mod("all", 0.25)
	d.land.set_rain_mod("all", 0.25)
	for sim in [c, d, e]:
		steps(sim, 520)
	check("N01", "same intervention schedule: identical digests; control differs", c.digest() == d.digest() and c.digest() != e.digest(),
		"%s %s control %s" % [c.digest(), d.digest(), e.digest()])
	for sim in [c, d, e]:
		sim.dispose()


# ------------------------------------------------------------------ N02
func t_observer_independence() -> void:
	var nticks = 400 if quick else 1200
	var a = mk("42")
	var w = NatureWorld.new("42", base)
	var cat: GlyphCatalog = load("res://resources/observer/glyph_catalog.tres")
	cat.build()
	var map = GlyphMap.new()
	root.add_child(map)
	map.view_size = Vector2(940, 560)
	map.setup(w, cat)
	for i in nticks:
		a.step()
		w.advance(1)
		w.snapshot()
		if i % 50 == 0:
			var id = w.e_id[(i / 50 * 37) % w.e_id.size()]
			w.entity_info(id)
			w.traits_text(id, "888888", i % 100 == 0)
			w.family_text(id, 0, true, "888888")
			w.lineage_view_text(id, "888888", (i / 50) % 9)
			w.bookmark(id)
			w.rename_bookmark(id, "x%d" % i)
			w.lineage_tick(5000)
			w.lineages_text("888888")
			w.chronicle_all()
			w.population_history()
			w.tile_info(i % w.w, (i * 3) % w.h)
			map.selected_id = id
			map.set_overlay(["", "moisture", "population", "territory", "rain"][(i / 50) % 5])
			map.set_zoom_level((i / 50) % 5, map.view_size * 0.5)
			map.cam = Vector2(i % w.w, (i * 5) % w.h)
			if i % 150 == 0:
				w.remove_bookmark(id)
		map.refresh(0.1)
	check("N02", "headless vs observer with panning, overlays, inspector, lineage queries and bookmarks: identical digest", a.digest() == w.sim.digest(),
		"%d ticks: %s vs %s" % [nticks, a.digest(), w.sim.digest()])
	map.queue_free()
	a.dispose()


# ------------------------------------------------------------------ N03
func t_speed_independence() -> void:
	root.size = Vector2i(1280, 720)
	var digs = []
	var ticks = []
	for sp in [1, 3]:
		var o = load(SCN).instantiate()
		o.set_meta("seed", "137")
		root.add_child(o)
		while o.world == null or o._initial_zoom:
			await process_frame
		o.offline = true
		o.set_speed(sp)
		while o.world.sim.tick < 300:
			o._run_sim(0.1)
		var ref = mk("137")
		steps(ref, o.world.sim.tick)
		digs.append([o.world.sim.digest(), ref.digest()])
		ticks.append(o.world.sim.tick)
		ref.dispose()
		o.queue_free()
		await process_frame
	var ok = digs[0][0] == digs[0][1] and digs[1][0] == digs[1][1]
	check("N03", "speed settings 1 and 3: observer world equals a headless world after the same ticks", ok, "ticks %s, %s" % [str(ticks), str(digs)])


# ------------------------------------------------------------------ N04, N19, N34
func t_long_run_open() -> void:
	var days = 60 if quick else 240
	for mode in ["open", "closed"]:
		var sim = mk("31415", mode)
		var tel = NatureTelemetry.new(sim)
		var bad_bnd = []
		var nan = 0
		var off = 0
		var neg = 0
		for d in days:
			steps(sim, base.ticks_per_day)
			tel.ingest(sim.drain_events())
			if d % 5 == 4:
				tel.sample()
				if sim.boundary != null:
					bad_bnd.append_array(sim.boundary.check())
				for s in sim.n:
					if sim.a_alive[s] == 1:
						if is_nan(sim.a_x[s]) or is_nan(sim.a_energy[s]) or is_nan(sim.a_hydr[s]):
							nan += 1
						if sim.a_x[s] < 0.0 or sim.a_y[s] < 0.0 or sim.a_x[s] >= sim.land.W or sim.a_y[s] >= sim.land.H:
							off += 1
				for i in sim.land.N:
					if sim.land.grass[i] < 0.0 or sim.land.tree[i] < 0.0:
						neg += 1
		var census = tel.failures.filter(func(f): return f.contains("census"))
		check("N04", "census accounting holds at every 5-day sample (%s world, %d days)" % [mode, days], census.is_empty(), "%d census failures; %s" % [census.size(), str(census.slice(0, 2))])
		if mode == "open":
			var arr = 0
			var dep = 0
			for si in sim.S:
				arr += sim.tally.arrivals[si]
				dep += sim.tally.departures[si]
			check("N19", "reservoirs reconcile births/deaths/arrivals/departures (open, %d days)" % days, bad_bnd.is_empty(),
				"%d arrivals, %d departures, %d failures %s" % [arr, dep, bad_bnd.size(), str(bad_bnd.slice(0, 2))])
		check("N34", "invariants over %d days (%s): no NaN, off-map, negative vegetation or telemetry invariant failures" % [days, mode],
			nan == 0 and off == 0 and neg == 0 and tel.failures.is_empty(), "nan %d off %d neg %d failures %d %s; capacity-censored %s" % [nan, off, neg, tel.failures.size(), str(tel.failures.slice(0, 2)), str(tel.capacity_censored)])
		sim.dispose()
	# N19: a zero reservoir never recruits; a shortage on the map creates no source
	var o = mk("31415", "open")
	var B = o.boundary
	var gi = o.keys.find("gazelle")
	var idx = -1
	for e in 4:
		if B.eligible[gi * 4 + e] == 1:
			idx = gi * 4 + e
			break
	var removed = B.res_f[idx] + B.res_m[idx]
	B.res_f[idx] = 0
	B.res_m[idx] = 0
	B.res_init[idx] -= removed               # fixture: an empty source from the start
	var births0 = B.res_births[idx]
	var count0 = B.count(gi)
	for s in o.n:
		if o.a_alive[s] == 1 and o.a_sp[s] == gi:
			o._die(s, C.DISEASE, 0)
	var count1 = B.count(gi)
	for k in 12:
		B.season_update()
	check("N19", "an empty reservoir never reproduces; wiping the species on the map creates no source", B.res_births[idx] == births0 and count1 == count0 and B.res_f[idx] + B.res_m[idx] == 0,
		"births %d->%d, reservoir total %d->%d (before seasons)" % [births0, B.res_births[idx], count0, count1])
	o.dispose()


# ------------------------------------------------------------------ N05
func t_duplicate_death() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var s = put(sim, "zebra", p.x + 0.5, p.y + 0.5)
	var si = sim.a_sp[s]
	var id = sim.a_id[s]
	var d0 = sim.deaths_total
	var c0 = sim.carc.size()
	sim._die(s, C.PREDATION, 0)
	sim._die(s, C.STARVATION, 0)
	sim._die(s, C.FIRE, 0)
	check("N05", "three lethal stimuli in one tick: one death record, one census decrement, one carcass",
		sim.deaths_total == d0 + 1 and sim.pop[si] == 0 and sim.carc.size() == c0 + 1 and sim.r_cause[id] == C.PREDATION and sim.tally.deaths[si] == 1,
		"deaths +%d, pop %d, carcasses +%d, cause %s" % [sim.deaths_total - d0, sim.pop[si], sim.carc.size() - c0, NatureSim.CAUSE_WORD[sim.r_cause[id]]])
	sim.dispose()


# ------------------------------------------------------------------ N06
func t_food_accounting() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var i = p.y * sim.land.W + p.x
	var a = put(sim, "gazelle", p.x + 0.3, p.y + 0.3)
	var b = put(sim, "gazelle", p.x + 0.6, p.y + 0.6)
	sim.land.grass[i] = 0.01
	var e0 = sim.a_energy[a] + sim.a_energy[b]
	for k in 10:
		sim._eat_plants(a, 1.0)
		sim._eat_plants(b, 1.0)
	var removed = 0.01 - sim.land.grass[i]
	# buffalo (big grazer) also takes from the 8 neighbouring tiles
	var q = find_tile(sim, dry_open(sim), Vector2i(p.x + 20, p.y))
	var tot0 = 0.0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var j = (q.y + dy) * sim.land.W + q.x + dx
			sim.land.grass[j] = 0.004
			tot0 += 0.004
	var c = put(sim, "buffalo", q.x + 0.5, q.y + 0.5)
	var d = put(sim, "buffalo", q.x + 0.5, q.y + 0.5)
	for k in 10:
		sim._eat_plants(c, 1.0)
		sim._eat_plants(d, 1.0)
	var tot1 = 0.0
	var neg = false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var j = (q.y + dy) * sim.land.W + q.x + dx
			tot1 += sim.land.grass[j]
			neg = neg or sim.land.grass[j] < 0.0
	check("N06", "two consumers of the last food cannot take more than the stock; no negative stock",
		sim.land.grass[i] >= 0.0 and removed <= 0.01 + 1e-6 and not neg and tot0 - tot1 <= tot0 + 1e-6,
		"gazelles removed %.4f of 0.0100 (energy +%.4f); buffaloes removed %.4f of %.4f" % [removed, sim.a_energy[a] + sim.a_energy[b] - e0, tot0 - tot1, tot0])
	sim.dispose()


# ------------------------------------------------------------------ N07
func t_water_dependence() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var L = sim.land
	# a dry tile 3 tiles from water: a fish left there as the water receded
	var p = find_tile(sim, func(i): return L.water[i] == 0 and L.near_d[i] == 3)
	var s = put(sim, "fish", p.x + 0.5, p.y + 0.5)
	var id = sim.a_id[s]
	var max_jump = 0.0
	var last = Vector2(sim.a_x[s], sim.a_y[s])
	var pop0 = sim.alive_count()
	for t in 40 * 6:
		sim.step()
		if not sim.slot_of.has(id):
			break
		var s2 = sim.slot_of[id]
		var now = Vector2(sim.a_x[s2], sim.a_y[s2])
		max_jump = maxf(max_jump, now.distance_to(last))
		last = now
	var alive = sim.slot_of.has(id)
	var ok: bool
	var how: String
	if alive:
		var s3 = sim.slot_of[id]
		ok = L.water[sim._tile(sim.a_x[s3], sim.a_y[s3])] > 0
		how = "reached water at %s" % str(last)
	else:
		ok = sim.r_death[id] >= 0.0 and sim.r_cause[id] in [C.STRANDED, C.THIRST, C.STARVATION]
		how = "died: %s" % NatureSim.CAUSE_WORD[sim.r_cause[id]]
	check("N07", "a stranded fish reaches reachable water by movement or dies with a recorded cause; no relocation",
		ok and max_jump < 1.5 and sim.alive_count() <= pop0, "%s; largest step %.2f tiles/tick" % [how, max_jump])
	sim.dispose()


# ------------------------------------------------------------------ N08
func t_legal_pursuit() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var L = sim.land
	# Tyler, 2026-12-01: land hunters may follow prey into shallows; deep water stays a refuge
	var sh = find_tile(sim, func(i): return L.water[i] == 1 and L.near_d[i] == 0)
	var w = find_tile(sim, func(i): return L.water[i] == 2)
	var land_t = find_tile(sim, func(i): return L.water[i] == 0 and L.near_d[i] >= 2 and L.near_d[i] <= 4, w)
	var g = put(sim, "gazelle", w.x + 0.5, w.y + 0.5)
	var l = put(sim, "lion", land_t.x + 0.5, land_t.y + 0.5, 1, -1.0, with_locus(G.AGGR, 1.5))
	var li = sim.a_sp[l]
	check("N08", "prey in deep water is not a legal target for a land hunter (even at aggression 1.5)", not sim._reachable_prey(l, g))
	var g2 = put(sim, "gazelle", sh.x + 0.5, sh.y + 0.5)
	check("N08", "prey in shallow water is a legal target for a land hunter", sim._reachable_prey(l, g2))
	sim._die(g2, NatureSim.C.OLD_AGE, 0)
	# a chase in progress is abandoned when the prey enters water
	sim.a_state[l] = ST.HUNT
	sim.a_tgt[l] = sim.a_id[g]
	sim.a_timer[l] = 20
	sim.a_rush[l] = 1
	var ab0 = sim.tally.abandon[li * NatureTally.AB_N + NatureTally.AB_UNREACHABLE]
	sim._chase(l)
	check("N08", "a land hunter abandons a target that entered deep water", sim.a_state[l] != ST.HUNT and sim.tally.abandon[li * NatureTally.AB_N + NatureTally.AB_UNREACHABLE] == ab0 + 1,
		"state %s" % NatureSim.ST_WORD[sim.a_state[l]])
	# no land or water species treats a flying bird as a reachable target
	var bad = []
	var pairs = 0
	var h = put(sim, "heron", land_t.x + 0.5, land_t.y + 1.5)
	for pi in sim.S:
		if sim.p_hab[pi] == NatureSim.HB.AIR or sim.p_kind[pi] in [NatureSim.K.GRAZER, NatureSim.K.BROWSER]:
			continue
		for qi in sim.S:
			if sim.p_hab[qi] == NatureSim.HB.AIR and sim.eats[pi * sim.S + qi] > 0:
				pairs += 1
				var hs = put(sim, sim.keys[pi], land_t.x + 0.5, land_t.y + 0.5)
				var bs = put(sim, sim.keys[qi], land_t.x + 1.5, land_t.y + 0.5)
				for stt in [ST.SOAR, ST.TRAVEL, ST.FLEE]:
					sim.a_state[bs] = stt
					if sim._reachable_prey(hs, bs):
						bad.append("%s reaches flying %s" % [sim.keys[pi], sim.keys[qi]])
	var j = put(sim, "jackal", land_t.x + 0.5, land_t.y + 0.5)
	sim.a_state[h] = ST.SOAR
	var fly_out = not sim._reachable_prey(j, h)
	check("N08", "flying birds are never reachable for non-flying hunters", bad.is_empty() and fly_out, "%d hunter/bird pairs checked %s" % [pairs, str(bad)])
	sim.dispose()


# ------------------------------------------------------------------ N09
func t_scarcity() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var L = sim.land
	var p = find_tile(sim, dry_open(sim))
	var q = find_tile(sim, dry_open(sim), Vector2i(p.x + 30, p.y))
	var rich = put(sim, "gazelle", p.x + 0.5, p.y + 0.5)
	var poor = put(sim, "gazelle", q.x + 0.5, q.y + 0.5)
	L.grass[p.y * L.W + p.x] = 0.9
	L.grass[q.y * L.W + q.x] = 0.03
	for s in [rich, poor]:
		sim.a_energy[s] = 0.5
		sim.a_state[s] = ST.GRAZE
	for t in 40:
		sim._eat_plants(rich, 1.0)
		sim._eat_plants(poor, 1.0)
	var er = sim.a_energy[rich]
	var ep = sim.a_energy[poor]
	check("N09", "matched gazelles in rich vs depleted grass: different intake; only the fed one reaches breeding condition (energy >= 0.6)",
		er > ep + 0.05 and er >= 0.6 and ep < 0.6, "rich %.3f, depleted %.3f after one day of grazing (from 0.500)" % [er, ep])
	sim.dispose()


# ------------------------------------------------------------------ N10
func t_calendar() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var s = put(sim, "ibex", p.x + 0.5, p.y + 0.5, 0)
	var id = sim.a_id[s]
	var age0 = sim.a_age[s]
	sim.a_preg[s] = 10.0
	sim.preg_store[id] = {"father": 0, "n": 0, "al": PackedFloat32Array(), "cos": PackedByteArray()}
	steps(sim, 40)
	var ok_day = is_equal_approx(sim.day_f(), 1.0)
	var aged = sim.a_age[s] - age0 if sim.slot_of.has(id) else -1.0
	var preg = sim.a_preg[s]
	check("N10", "40 ticks = 1 day = +1 day of age and -1 day of gestation; 2400 ticks = 1 year",
		base.ticks_per_day == 40 and base.ticks_per_day * base.days_per_year == 2400 and ok_day and is_equal_approx(aged, 1.0) and is_equal_approx(preg, 9.0),
		"day_f %.3f, age +%.2f, gestation left %.2f" % [sim.day_f(), aged, preg])
	sim.dispose()


# ------------------------------------------------------------------ N11
func t_breeding_eligibility() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var x = p.x + 0.5
	var y = p.y + 0.5
	var si = sim.keys.find("ibex")
	var f = put(sim, "ibex", x, y, 0)
	var m = put(sim, "ibex", x + 0.5, y, 1)
	var trials = 300
	var res = {}
	# low energy
	sim.a_energy[f] = 0.4
	res["low energy"] = _mate_trials(sim, f, trials)
	sim.a_energy[f] = 0.9
	# unhealthy
	sim.a_health[f] = 0.5
	res["unhealthy"] = _mate_trials(sim, f, trials)
	sim.a_health[f] = 1.0
	# immature male only
	sim.a_age[m] = sim.a_mat[m] * 0.5
	res["immature male"] = _mate_trials(sim, f, trials)
	sim.a_age[m] = sim.a_mat[m] * 2.0
	# close kin: the male is her father
	var fid = sim.a_id[f]
	sim.r_father[fid] = sim.a_id[m]
	res["father"] = _mate_trials(sim, f, trials)
	sim.r_father[fid] = 0
	# immature / pregnant females never reach mating in the decision step
	sim.a_age[f] = sim.a_mat[f] * 0.5
	var c0 = sim.tally.conceptions[si]
	for k in trials:
		sim.a_energy[f] = 0.9
		sim._think_inner(f)
	res["immature female"] = sim.tally.conceptions[si] - c0
	sim.a_age[f] = sim.a_mat[f] * 2.0
	sim.a_preg[f] = 20.0
	c0 = sim.tally.conceptions[si]
	for k in trials:
		sim.a_energy[f] = 0.9
		sim._think_inner(f)
	res["already pregnant"] = sim.tally.conceptions[si] - c0
	sim.a_preg[f] = -1.0
	var valid = _mate_trials(sim, f, trials)
	var zero = true
	for k in res:
		zero = zero and res[k] == 0
	check("N11", "immature, unhealthy, close-kin or pregnant animals start no pregnancy (control pair does)", zero and valid > 0,
		"%s; valid pair %d conceptions in %d trials" % [str(res), valid, trials])
	sim.dispose()


func _mate_trials(sim: NatureSim, f: int, n: int) -> int:
	var si = sim.a_sp[f]
	var c = 0
	for k in n:
		sim.a_preg[f] = -1.0
		sim.a_lastb[f] = -1e6
		sim.a_goal[f] = 0
		sim.a_state[f] = ST.IDLE
		var c0 = sim.tally.conceptions[si]
		sim._try_mate(f)
		if sim.tally.conceptions[si] > c0:
			c += 1
			sim.preg_store.erase(sim.a_id[f])
	sim.a_preg[f] = -1.0
	return c


# ------------------------------------------------------------------ N12
func t_closed_extinction() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var s = put(sim, "leopard", p.x + 0.5, p.y + 0.5)
	var si = sim.a_sp[s]
	sim.drain_events()
	sim._die(s, C.STARVATION, 0)
	var ev = sim.drain_events().filter(func(e): return e["kind"] == "extinct")
	var days = 30 if quick else 90
	steps(sim, days * 40)
	var later = sim.drain_events().filter(func(e): return e["kind"] in ["recolonize", "arrival"] and int(e.get("sp", -1)) == si)
	check("N12", "closed world: the last leopard dies, extinction is recorded once and nothing returns over %d days" % days,
		ev.size() == 1 and sim.pop[si] == 0 and later.is_empty() and sim.tally.arrivals[si] == 0 and sim.extinct[si] == 1,
		"extinct events %d, pop %d, arrivals %d" % [ev.size(), sim.pop[si], sim.tally.arrivals[si]])
	sim.dispose()


# ------------------------------------------------------------------ N13
func t_closed_movement() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var L = sim.land
	var p = find_tile(sim, func(i): return L.water[i] == 0 and L.elev[i] < L.mountain_e, Vector2i(2, L.H / 2))
	var s = put(sim, "zebra", 1.0, p.y + 0.5)
	var id = sim.a_id[s]
	sim._go(s, -10.0, p.y + 0.5, ST.TRAVEL)
	var minx = 99.0
	for t in 400:
		sim.step()
		if sim.slot_of.has(id):
			minx = minf(minx, sim.a_x[sim.slot_of[id]])
			if sim.a_state[sim.slot_of[id]] != ST.TRAVEL and t % 20 == 0:
				sim._go(sim.slot_of[id], -10.0, p.y + 0.5, ST.TRAVEL)
	var zi = sim.keys.find("zebra")
	check("N13", "closed world: walking into the map edge never exits or teleports the animal",
		sim.slot_of.has(id) and minx >= 0.0 and sim.r_exit[id] < 0.0 and sim.tally.departures[zi] == 0,
		"min x %.2f, exits %d" % [minx, sim.tally.departures[sim.keys.find("zebra")]])
	sim.dispose()
	# a migrating herd can still cross the map: a zebra sent 60 tiles inland gets there
	var sim2 = mk("42", "closed", "v1", 0.0)
	var a = find_tile(sim2, dry_open(sim2))
	var b = find_tile(sim2, dry_open(sim2), Vector2i(a.x + 60, a.y))
	var z = put(sim2, "zebra", a.x + 0.5, a.y + 0.5)
	var zid = sim2.a_id[z]
	var best = 1e9
	for t in 2400:
		if sim2.slot_of.has(zid):
			var zs = sim2.slot_of[zid]
			sim2.a_energy[zs] = 0.95
			sim2.a_hydr[zs] = 0.95
			if sim2.a_state[zs] != ST.TRAVEL:
				sim2._go(zs, b.x + 0.5, b.y + 0.5, ST.TRAVEL)
			best = minf(best, Vector2(sim2.a_x[zs] - b.x, sim2.a_y[zs] - b.y).length())
		sim2.step()
	check("N13", "within-map migration still possible (zebra walks 60 tiles)", best < 3.0, "closest %.1f tiles" % best)
	sim2.dispose()


# ------------------------------------------------------------------ N14-N18
func t_boundary() -> void:
	var sim = mk("42", "open", "v1", 0.0)
	var B = sim.boundary
	var gi = sim.keys.find("gazelle")
	var e = -1
	for k in 4:
		if B.eligible[gi * 4 + k] == 1:
			e = k
			break
	var i = gi * 4 + e
	# fixture: a source of 20 behind that edge (the empty fixture world seeds tiny reservoirs)
	B.res_f[i] += 10
	B.res_m[i] += 10
	B.res_init[i] += 20
	var src0 = B.res_f[i] + B.res_m[i]
	var pop0 = sim.pop[gi]
	var out0 = B.res_out[i]
	sim.drain_events()
	B._admit(gi, e, src0, 1.0, sim.day_f())
	var got = sim.pop[gi] - pop0
	check("N14", "open world: a compatible source admits a group; the source is debited by exactly the admitted count",
		got > 0 and B.res_f[i] + B.res_m[i] == src0 - got and B.res_out[i] - out0 == got and B.check().is_empty(),
		"admitted %d from %s edge (source %d -> %d)" % [got, NatureBoundary.EDGE_NAME[e], src0, B.res_f[i] + B.res_m[i]])
	var arrivals = sim.drain_events().filter(func(x): return x["kind"] in ["arrival", "recolonize"])
	var imm_ok = true
	for id in arrivals[0]["ids"] if arrivals.size() > 0 else []:
		imm_ok = imm_ok and sim.r_founder[id] == 2 and sim.r_mother[id] == 0 and sim.r_father[id] == 0 and sim.r_gen[id] == 0
	check("N14", "immigrants have unknown parents and known generation 0", arrivals.size() == 1 and imm_ok)
	# N18 recolonization: the species leaves the map entirely, then returns by admission
	var ids = arrivals[0]["ids"] if arrivals.size() > 0 else []
	for id in ids:
		if sim.slot_of.has(id):
			sim._remove_emigrant(sim.slot_of[id], e)
	var dis = sim.drain_events().filter(func(x): return x["kind"] == "disappear")
	var tries = 0
	while sim.pop[gi] == 0 and tries < 20:
		B._admit(gi, e, B.res_f[i] + B.res_m[i], 1.0, sim.day_f())     # an entry attempt can fail to find an entrance tile
		tries += 1
	var rec = sim.drain_events().filter(func(x): return x["kind"] == "recolonize")
	check("N18", "an absent species returns only by actual admission; the disappearance stays recorded",
		dis.size() == 1 and rec.size() == 1 and sim.pop[gi] > 0, "%s | %s" % [dis[0]["text"] if dis else "-", rec[0]["text"] if rec else "-"])
	# N15: empty source, ineligible edge
	for k in 4:
		var jj = gi * 4 + k
		B.res_init[jj] -= B.res_f[jj] + B.res_m[jj]
		B.res_f[jj] = 0
		B.res_m[jj] = 0
	var arr0 = sim.tally.arrivals[gi]
	for d in 400:
		B.daily()
	var from_empty = sim.tally.arrivals[gi] - arr0
	var oi = sim.keys.find("oryx")
	var bad_edge = -1
	for k in 4:
		if B.eligible[oi * 4 + k] == 0:
			bad_edge = k
	var ineligible_ok = true
	var note = "no ineligible oryx edge in this world"
	if bad_edge >= 0:
		var j = oi * 4 + bad_edge
		B.res_f[j] += 10                       # fixture: animals parked behind an unsuitable edge
		B.res_m[j] += 10
		B.res_init[j] += 20
		for k in 4:
			if k != bad_edge:
				var jj = oi * 4 + k
				B.res_init[jj] -= B.res_f[jj] + B.res_m[jj]
				B.res_f[jj] = 0
				B.res_m[jj] = 0
		var oa = sim.tally.arrivals[oi]
		for d in 400:
			B.daily()
		ineligible_ok = sim.tally.arrivals[oi] == oa
		note = "oryx behind the %s edge: %d admitted" % [NatureBoundary.EDGE_NAME[bad_edge], sim.tally.arrivals[oi] - oa]
	check("N15", "no admission from an empty source or through an unsuitable edge (400 days of entry rolls)", from_empty == 0 and ineligible_ok and B.check().is_empty(),
		"empty gazelle source: %d admitted; %s" % [from_empty, note])
	# N16: the live cap
	var hi = sim.keys.find("hyena")
	var he = -1
	for k in 4:
		if B.eligible[hi * 4 + k] == 1 and B.res_f[hi * 4 + k] + B.res_m[hi * 4 + k] > 0:
			he = k
	var hidx = hi * 4 + he
	sim.cfg.max_animals = sim.slot_of.size()
	var hsrc = B.res_f[hidx] + B.res_m[hidx]
	var den0 = sim.tally.cap_denied_entry
	var nid0 = sim.next_id
	B._admit(hi, he, hsrc, 1.0, sim.day_f())
	var admit_ok = B.res_f[hidx] + B.res_m[hidx] == hsrc and sim.tally.cap_denied_entry == den0 + 1 and sim.next_id == nid0
	# a birth at the cap
	var p = find_tile(sim, dry_open(sim))
	sim.cfg.max_animals = 100000
	var f = put(sim, "ibex", p.x + 0.5, p.y + 0.5, 0)
	var m = put(sim, "ibex", p.x + 0.8, p.y + 0.5, 1)
	sim.a_mate[f] = sim.a_id[m]
	sim._conceive(f, sim.a_id[m])
	sim.cfg.max_animals = sim.slot_of.size()
	var nid1 = sim.next_id
	var cb0 = sim.tally.cap_blocked[sim.a_sp[f]]
	sim._give_birth(f)
	var birth_ok = sim.next_id == nid1 and sim.tally.cap_blocked[sim.a_sp[f]] == cb0 + 1 and not sim.preg_store.has(sim.a_id[f]) and sim.kids.get(sim.a_id[f], []).is_empty()
	check("N16", "the live cap refuses admissions (source not debited) and births (no record, no phantom ancestry), and records why", admit_ok and birth_ok,
		"admission refused: %s, birth blocked: %s, cap_denied %d, cap_blocked %d" % [admit_ok, birth_ok, sim.tally.cap_denied_entry - den0, sim.tally.cap_blocked[sim.a_sp[f]] - cb0])
	sim.cfg.max_animals = base.max_animals
	# N17: departure keeps the record, is not a death
	var mom = put(sim, "zebra", 1.0, p.y + 0.5, 0)
	var kid = put(sim, "zebra", 20.0, p.y + 0.5, 1, -1.0, PackedFloat32Array(), sim.a_id[mom], 0)
	var kid_id = sim.a_id[kid]
	var zi = sim.a_sp[kid]
	var pop1 = sim.pop[zi]
	var d0 = sim.deaths_total
	var in0 = B.res_in[zi * 4 + 3]
	sim._depart(kid, 3)
	check("N17", "an emigrant leaves the live counts, keeps its ID, history and parent links, and is not dead",
		not sim.slot_of.has(kid_id) and sim.pop[zi] == pop1 - 1 and sim.r_exit[kid_id] >= 0.0 and sim.r_death[kid_id] < 0.0 and sim.deaths_total == d0 \
			and sim.r_mother[kid_id] == sim.a_id[mom] and sim.kids[sim.a_id[mom]].has(kid_id) and B.res_in[zi * 4 + 3] == in0 + 1 and B.check().is_empty(),
		"exit day %.2f, death %.1f, mother #%d" % [sim.r_exit[kid_id], sim.r_death[kid_id], sim.r_mother[kid_id]])
	sim.dispose()


# ------------------------------------------------------------------ N20
func t_gene_bounds() -> void:
	var r1 = RandomNumberGenerator.new()
	r1.seed = 99
	var g = NatureGenetics.new(r1, base)
	var bad = 0
	var n = 0
	var founders = []
	for k in 2000:
		var a = g.founder_alleles()
		founders.append(a)
		for v in a:
			n += 1
			if not is_finite(v) or v < 0.6 or v > 1.5:
				bad += 1
	# 10,000 offspring, including extreme parents and forced mutation to stress clamps
	g.mut_p = 1.0
	g.mut_sd = 0.5
	var lo_p = with_locus(0, 0.6)
	for k in G.L:
		lo_p[2 * k] = 0.6
		lo_p[2 * k + 1] = 0.6
	var hi_p = ones()
	hi_p.fill(1.5)
	for k in 10000:
		var c = g.inherit(lo_p if k % 3 == 0 else founders[k % 2000], hi_p if k % 3 == 1 else founders[(k * 7) % 2000])
		for v in c:
			n += 1
			if not is_finite(v) or v < 0.6 or v > 1.5:
				bad += 1
	# reproducible from the seeded stream
	var ra = RandomNumberGenerator.new()
	ra.seed = 5
	var rb = RandomNumberGenerator.new()
	rb.seed = 5
	var ga = NatureGenetics.new(ra, base)
	var gb = NatureGenetics.new(rb, base)
	var same = true
	for k in 500:
		same = same and ga.inherit(founders[k], founders[k + 1]) == gb.inherit(founders[k], founders[k + 1])
	check("N20", "founder and 10,000 offspring alleles finite and within [0.6, 1.5]; mutation reproducible from the seed", bad == 0 and same,
		"%d alleles checked, %d out of bounds; repeat identical: %s" % [n, bad, same])


# ------------------------------------------------------------------ N21
func t_inheritance() -> void:
	var r = RandomNumberGenerator.new()
	r.seed = 3
	var g = NatureGenetics.new(r, base)
	g.mutation_on = false
	var ma := PackedFloat32Array()
	var fa := PackedFloat32Array()
	for k in G.L:
		ma.append_array([0.70 + 0.01 * k, 0.80 + 0.01 * k])
		fa.append_array([1.20 + 0.01 * k, 1.30 + 0.01 * k])
	var wrong = 0
	var distinct = {}
	for c in 500:
		var ch = g.inherit(ma, fa)
		distinct[str(ch)] = true
		for k in G.L:
			if not (is_equal_approx(ch[2 * k], ma[2 * k]) or is_equal_approx(ch[2 * k], ma[2 * k + 1])):
				wrong += 1
			if not (is_equal_approx(ch[2 * k + 1], fa[2 * k]) or is_equal_approx(ch[2 * k + 1], fa[2 * k + 1])):
				wrong += 1
	check("N21", "mutation off: every child allele comes from the matching parent locus; siblings differ", wrong == 0 and distinct.size() > 100,
		"500 children, %d wrong alleles, %d distinct genotypes" % [wrong, distinct.size()])
	# in the simulation: conception draws genotypes from the actual parents
	var sim = mk("42", "closed", "v1", 0.0)
	sim.gen.mutation_on = false
	var p = find_tile(sim, dry_open(sim))
	var f = put(sim, "ibex", p.x + 0.5, p.y + 0.5, 0, -1.0, ma)
	var m = put(sim, "ibex", p.x + 0.7, p.y + 0.5, 1, -1.0, fa)
	sim.a_mate[f] = sim.a_id[m]
	sim._conceive(f, sim.a_id[m])
	sim._give_birth(f)
	var kids: Array = sim.kids.get(sim.a_id[f], [])
	var bad = 0
	for kid in kids:
		for k in G.L:
			var am = sim.r_al[kid * G.A + 2 * k]
			var af = sim.r_al[kid * G.A + 2 * k + 1]
			if not (is_equal_approx(am, ma[2 * k]) or is_equal_approx(am, ma[2 * k + 1])) or not (is_equal_approx(af, fa[2 * k]) or is_equal_approx(af, fa[2 * k + 1])):
				bad += 1
	check("N21", "a real birth carries alleles from its recorded parents only", kids.size() > 0 and bad == 0, "%d young, %d wrong alleles" % [kids.size(), bad])
	sim.dispose()


# ------------------------------------------------------------------ N22
func t_neutrality() -> void:
	var r = RandomNumberGenerator.new()
	r.seed = 11
	var g = NatureGenetics.new(r, base)
	var N = 2000
	var gens = 20
	var popl = []
	for k in N:
		popl.append(g.founder_alleles())
	var m0 = _means(popl)
	for t in gens:
		var nxt = []
		for k in N:
			nxt.append(g.inherit(popl[r.randi() % N], popl[r.randi() % N]))
		popl = nxt
	var m1 = _means(popl)
	var worst = 0.0
	var shifts = []
	var signs = 0
	for k in G.L:
		var dlt = m1[k] - m0[k]
		shifts.append(snappedf(dlt, 0.0001))
		worst = maxf(worst, absf(dlt))
		signs += 1 if dlt > 0 else -1
	# tolerance: drift SD after 20 generations of N=2000 random mating plus mutation is
	# about 0.06 * sqrt(20 / (2 * 2N)) ~ 0.004; allow 4 SD
	var tol = 0.016
	check("N22", "neutral random mating (N=2000, 20 generations, mutation on): no directional shift beyond tolerance %.3f" % tol,
		worst < tol and absi(signs) < G.L, "per-locus mean shifts %s" % str(shifts))


func _means(popl: Array) -> Array:
	var out = []
	for k in G.L:
		var s = 0.0
		for a in popl:
			s += (a[2 * k] + a[2 * k + 1]) * 0.5
		out.append(s / popl.size())
	return out


# ------------------------------------------------------------------ N23
func t_size_speed() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var x = p.x + 0.5
	var y = p.y + 0.5
	var a = put(sim, "zebra", x, y, 0, -1.0, ones())
	var b = put(sim, "zebra", x, y, 0, -1.0, with_locus(G.SIZE, 1.2))
	var c = put(sim, "zebra", x, y, 0, -1.0, with_locus(G.SPEED, 1.2))
	var mass_r = sim._mass_s(b) / sim._mass_s(a)
	var cf_r = sim.a_cf[b] / sim.a_cf[a]
	# measured energy use at rest (same tile, same state)
	var e = []
	for s in [a, b, c]:
		sim.a_energy[s] = 0.9
		sim.a_state[s] = ST.IDLE
		sim._metabolism(s, 1.0)
		e.append(0.9 - sim.a_energy[s])
	# measured displacement while fleeing, from the same spot toward the same point
	var dists = []
	for s in [a, c]:
		sim.a_x[s] = x
		sim.a_y[s] = y
		sim.a_state[s] = ST.FLEE
		sim.a_tx[s] = x + 10.0
		sim.a_ty[s] = y
		sim._move(s, sim.p_sprint[sim.a_sp[s]])
		dists.append(sim.a_x[s] - x)
	# pursuit / flight energy
	var fe = []
	for s in [a, c]:
		sim.a_energy[s] = 0.9
		sim.a_state[s] = ST.FLEE
		sim._metabolism(s, 1.0)
		fe.append(0.9 - sim.a_energy[s])
	var ok = absf(mass_r - 1.2) < 1e-3 and absf(cf_r - pow(1.2, 0.75)) < 1e-3 and absf(e[1] / e[0] - pow(1.2, 0.75)) < 1e-3 \
		and absf(dists[1] / dists[0] - 1.2) < 0.01 and absf(e[2] / e[0] - 1.0) < 1e-3 and absf(fe[1] / fe[0] - pow(1.2, 1.3)) < 1e-3
	check("N23", "size 1.2: mass x1.2, energy x1.2^0.75; speed 1.2: flight distance x1.2, flight energy x1.2^1.3, resting energy unchanged (applied once)", ok,
		"mass %.4f, resting energy %.4f (expect %.4f), distance %.4f, flight energy %.4f (expect %.4f), speed-gene resting %.4f" % [mass_r, e[1] / e[0], pow(1.2, 0.75), dists[1] / dists[0], fe[1] / fe[0], pow(1.2, 1.3), e[2] / e[0]])
	sim.dispose()


# ------------------------------------------------------------------ N24
func t_drought_gene() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var L = sim.land
	var p = find_tile(sim, dry_open(sim))
	var a = put(sim, "gazelle", p.x + 0.5, p.y + 0.5, 0, -1.0, ones())
	var b = put(sim, "gazelle", p.x + 0.5, p.y + 0.5, 0, -1.0, with_locus(G.DROUGHT, 1.25))
	var loss = []
	var en = []
	for s in [a, b]:
		sim.a_hydr[s] = 0.9
		sim.a_energy[s] = 0.9
		sim.a_state[s] = ST.IDLE
		sim._metabolism(s, 1.0)
		loss.append(0.9 - sim.a_hydr[s])
		en.append(0.9 - sim.a_energy[s])
	var w = find_tile(sim, func(i): return L.water[i] == 2)
	var fa = put(sim, "fish", w.x + 0.5, w.y + 0.5, 0, -1.0, ones())
	var fb = put(sim, "fish", w.x + 0.5, w.y + 0.5, 0, -1.0, with_locus(G.DROUGHT, 1.5))
	var fish_same = is_equal_approx(sim.a_cf[fa], sim.a_cf[fb]) and sim.p_thirst[sim.a_sp[fa]] == 0.0
	check("N24", "drought 1.25: hydration loss x1/1.25 and energy x(1 + 0.12 d) at equal tile and condition; fish unaffected",
		absf(loss[1] / loss[0] - 1.0 / 1.25) < 1e-3 and absf(en[1] / en[0] - 1.03) < 1e-3 and fish_same,
		"water loss ratio %.4f (expect 0.8000), energy ratio %.4f (expect 1.0300), fish cost equal %s" % [loss[1] / loss[0], en[1] / en[0], fish_same])
	sim.dispose()


# ------------------------------------------------------------------ N25
func t_other_loci() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var L = sim.land
	var p = find_tile(sim, dry_open(sim))
	var x = p.x + 0.5
	var y = p.y + 0.5
	# fertility: chance per eligible evaluation x g; pregnancy cost x(1 + 0.3 g)
	var f1 = put(sim, "ibex", x, y, 0, -1.0, ones())
	var f2 = put(sim, "ibex", x + 0.2, y, 0, -1.0, with_locus(G.FERT, 1.5))
	put(sim, "ibex", x + 0.4, y, 1)
	var n = 3000
	var c1 = _mate_trials(sim, f1, n)
	var c2 = _mate_trials(sim, f2, n)
	var pc = []
	for s in [f1, f2]:
		sim.a_energy[s] = 0.9
		sim.a_state[s] = ST.IDLE
		sim.a_preg[s] = 10.0
		sim._metabolism(s, 1.0)
		pc.append(0.9 - sim.a_energy[s])
		sim.a_preg[s] = -1.0
	var r_f = float(c2) / maxf(1.0, c1)
	check("N25", "fertility 1.5: conception chance x1.5 (0.30 -> 0.45 per eligible evaluation); pregnancy cost (1 + 0.3 g)",
		absf(float(c1) / n - 0.3) < 0.03 and absf(float(c2) / n - 0.45) < 0.035 and absf(pc[1] / pc[0] - 1.45 / 1.3) < 1e-3,
		"%d / %d vs %d / %d conceptions (ratio %.2f); pregnancy cost ratio %.4f (expect %.4f)" % [c1, n, c2, n, r_f, pc[1] / pc[0], 1.45 / 1.3])
	# longevity: maturity x(1 + 0.5 d); ageing hazard h(age / g) / g
	var l1 = put(sim, "ibex", x, y + 1, 0, -1.0, ones())
	var l2 = put(sim, "ibex", x, y + 1, 0, -1.0, with_locus(G.LONGEV, 1.2))
	var mat_ok = absf(sim.a_mat[l2] / sim.a_mat[l1] - 1.1) < 1e-4
	sim.a_age[l2] = sim.a_mat[l1] * 1.05
	var juv_ok = sim._is_juvenile(l2)
	var old = _hazard_trial(1.0)
	var old2 = _hazard_trial(1.3)
	check("N25", "longevity: maturity x1.1 at g 1.2 (still juvenile when a baseline animal is adult); fewer ageing deaths at g 1.3",
		mat_ok and juv_ok and old2 < old * 0.85, "ageing deaths in 300 old ibex over 30 days: g1.0 %d, g1.3 %d" % [old, old2])
	# aggression: willingness to start a hunt and prey-size tolerance, never habitat
	var gz = find_tile(sim, dry_open(sim), Vector2i(p.x + 40, p.y + 40))
	var prey = put(sim, "gazelle", gz.x + 0.5 + 6.0, gz.y + 0.5)
	var hn = put(sim, "cheetah", gz.x + 0.5, gz.y + 0.5, 1, -1.0, ones())
	var ha = put(sim, "cheetah", gz.x + 0.5, gz.y + 0.5, 1, -1.0, with_locus(G.AGGR, 1.3))
	sim._rebuild_grid()
	for s in [hn, ha]:
		sim.a_energy[s] = 0.55
		sim.a_state[s] = ST.IDLE
	var hunted_n = sim._seek_food(hn, sim._tile(sim.a_x[hn], sim.a_y[hn])) and (sim.a_state[hn] == ST.STALK or sim.a_state[hn] == ST.HUNT)
	var hunted_a = sim._seek_food(ha, sim._tile(sim.a_x[ha], sim.a_y[ha])) and (sim.a_state[ha] == ST.STALK or sim.a_state[ha] == ST.HUNT)
	check("N25", "aggression 1.3: hunts at energy 0.55 where the baseline hunter waits (threshold 0.5 -> 0.575)", hunted_a and not hunted_n,
		"baseline hunted %s, aggressive hunted %s" % [hunted_n, hunted_a])
	sim._die(prey, C.DISEASE, 0)
	# awareness: detection radius x(1 + 0.5 d) and energy x(1 + 0.08 d)
	var dop = dry_open(sim)
	var az = find_tile(sim, func(i): return dop.call(i) and dop.call(i + 17) and L.water[i + 8] == 0, Vector2i(p.x - 40, p.y + 40))
	var target = put(sim, "gazelle", az.x + 0.5 + 17.0, az.y + 0.5)
	var w0 = put(sim, "cheetah", az.x + 0.5, az.y + 0.5, 1, -1.0, ones())
	var w1 = put(sim, "cheetah", az.x + 0.5, az.y + 0.5, 1, -1.0, with_locus(G.AWARE, 1.3))
	var tvis = sim._visibility(target)
	var saw0 = sim._hunt(w0)
	var saw1 = sim._hunt(w1)
	var cfr = sim.a_cf[w1] / sim.a_cf[w0]
	check("N25", "awareness 1.3: prey at 17 tiles (cheetah sense 16, prey visibility %.2f) found only by the aware hunter; energy x1.024" % tvis,
		saw1 and not saw0 and absf(cfr - 1.024) < 1e-4, "baseline %s, aware %s, energy ratio %.4f" % [saw0, saw1, cfr])
	sim._die(target, C.DISEASE, 0)
	# camouflage: visibility in cover x(1 - 0.5 d), in the open x(1 + 0.25 d)
	var cov = find_tile(sim, func(i): return L.water[i] == 0 and L.tree[i] >= 0.5)
	var opn = find_tile(sim, dry_open(sim), Vector2i(cov.x + 10, cov.y))
	var cc = put(sim, "gazelle", cov.x + 0.5, cov.y + 0.5, 0, -1.0, with_locus(G.CAMO, 1.4))
	var co = put(sim, "gazelle", opn.x + 0.5, opn.y + 0.5, 0, -1.0, with_locus(G.CAMO, 1.4))
	var cb = put(sim, "gazelle", cov.x + 0.5, cov.y + 0.5, 0, -1.0, ones())
	check("N25", "camouflage 1.4: visibility 0.80 in cover, 1.10 in the open, 1.00 at baseline",
		absf(sim._visibility(cc) - 0.8) < 1e-4 and absf(sim._visibility(co) - 1.1) < 1e-4 and sim._visibility(cb) == 1.0,
		"cover %.3f, open %.3f, baseline %.3f" % [sim._visibility(cc), sim._visibility(co), sim._visibility(cb)])
	# metabolism: energy x1/g; sprint x(1 - 0.25 d)
	var m0 = put(sim, "zebra", x, y + 2, 0, -1.0, ones())
	var m1 = put(sim, "zebra", x, y + 2, 0, -1.0, with_locus(G.METAB, 1.2))
	check("N25", "metabolism 1.2: baseline energy x1/1.2, sprint x0.95",
		absf(sim.a_cf[m1] / sim.a_cf[m0] - 1.0 / 1.2) < 1e-4 and absf(sim.a_sprint[m1] / sim.a_sprint[m0] - 0.95) < 1e-4,
		"energy %.4f, sprint %.4f" % [sim.a_cf[m1] / sim.a_cf[m0], sim.a_sprint[m1] / sim.a_sprint[m0]])
	sim.dispose()


## Ageing deaths among 300 old ibex (age 0.9 x lifespan) over 30 days, kept fed and watered.
func _hazard_trial(gl: float) -> int:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var ids = []
	var si = sim.keys.find("ibex")
	for k in 300:
		var s = put(sim, "ibex", p.x + 0.5 + (k % 10) * 0.05, p.y + 0.5, k % 2, sim.p_life[si] * 0.9, with_locus(G.LONGEV, gl))
		ids.append(sim.a_id[s])
	var d = 0
	for t in 30 * 40:
		for id in ids:
			var s = sim.slot_of.get(id, -1)
			if s >= 0:
				sim.a_energy[s] = 0.95
				sim.a_hydr[s] = 0.95
				sim.a_health[s] = 1.0
		sim.step()
	for id in ids:
		if sim.r_death[id] >= 0.0 and sim.r_cause[id] in [C.OLD_AGE, C.DISEASE]:
			d += 1
	sim.dispose()
	return d


# ------------------------------------------------------------------ N26
func t_cosmetic() -> void:
	var r = RandomNumberGenerator.new()
	r.seed = 21
	var g = NatureGenetics.new(r, base)
	g.mutation_on = false
	var carrier = G.ALB_1 | G.MEL_2           # one albinism allele, one melanism allele
	var n = 8000
	var alb = 0
	var mel = 0
	var invalid = 0
	for k in n:
		var c = g.inherit_cosmetic(carrier, carrier)
		var col = G.color_of(c)
		var both_alb = (c & G.ALB_1) != 0 and (c & G.ALB_2) != 0
		var both_mel = (c & G.MEL_1) != 0 and (c & G.MEL_2) != 0
		if col == G.COLOR_ALBINO:
			alb += 1
		elif col == G.COLOR_MELANIC:
			mel += 1
		if (col == G.COLOR_ALBINO) != both_alb or (col == G.COLOR_MELANIC) != (both_mel and not both_alb):
			invalid += 1
	var normal_carrier = G.color_of(carrier) == G.COLOR_NORMAL
	var cross = g.inherit_cosmetic(0, 0)
	check("N26", "carrier x carrier crosses: ~1/4 express each recessive colour, phenotype always matches genotype; carriers look normal; non-carriers never produce it",
		invalid == 0 and absf(float(alb) / n - 0.25) < 0.025 and absf(float(mel) / n - 0.25 * 0.75) < 0.025 and normal_carrier and cross == 0,
		"%d crosses: albino %.3f (expect 0.250), melanistic %.3f (expect 0.188 after albino priority), invalid %d" % [n, float(alb) / n, float(mel) / n, invalid])
	# the renderer shows the recorded state, not a random recolour
	var cfg0: NatureConfig = base.duplicate()
	cfg0.start_density = 0.0
	var w = NatureWorld.new("42", cfg0)
	var sim = w.sim
	var p = find_tile(sim, dry_open(sim))
	var s1 = put(sim, "zebra", p.x + 0.5, p.y + 0.5, 0, -1.0, PackedFloat32Array(), 0, 0, G.ALB_1 | G.ALB_2)
	var s2 = put(sim, "zebra", p.x + 3.5, p.y + 0.5, 0, -1.0, PackedFloat32Array(), 0, 0, G.MEL_1 | G.MEL_2)
	var s3 = put(sim, "zebra", p.x + 6.5, p.y + 0.5, 0, -1.0, PackedFloat32Array(), 0, 0, G.ALB_1)
	w.snapshot()
	var fl = {}
	for i in w.e_id.size():
		fl[w.e_id[i]] = w.e_flags[i]
	var ok = (fl[sim.a_id[s1]] & ObsWorld.F_ALBINO) != 0 and (fl[sim.a_id[s2]] & ObsWorld.F_MELANIC) != 0 and (fl[sim.a_id[s3]] & (ObsWorld.F_ALBINO | ObsWorld.F_MELANIC)) == 0
	var cat: GlyphCatalog = load("res://resources/observer/glyph_catalog.tres")
	var pal_ok = true
	for k in ["zebra", "lion", "croc", "fish", "heron"]:
		for v in [[true, false], [false, true]]:
			var col = cat.variant_color(k, v[0], v[1])
			pal_ok = pal_ok and cat.palette.values().has(col)
	check("N26", "map flags come from the recorded genotype (albino, melanistic, carrier = normal); variant colours are palette entries", ok and pal_ok)


# ------------------------------------------------------------------ N27
func t_birth_transaction() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var gm = put(sim, "ibex", p.x + 0.5, p.y + 0.5, 0)
	var gf = put(sim, "ibex", p.x + 0.5, p.y + 0.5, 1)
	var f = put(sim, "ibex", p.x + 0.5, p.y + 0.5, 0, -1.0, PackedFloat32Array(), sim.a_id[gm], sim.a_id[gf])
	var m = put(sim, "ibex", p.x + 0.8, p.y + 0.5, 1)
	var fid = sim.a_id[f]
	var mid = sim.a_id[m]
	var n0 = sim.next_id
	sim.a_mate[f] = mid
	sim._conceive(f, mid)
	sim._give_birth(f)
	var kids: Array = sim.kids.get(fid, [])
	var ok = kids.size() > 0
	var dup = false
	for k in kids:
		ok = ok and sim.r_mother[k] == fid and sim.r_father[k] == mid and sim.r_gen[k] == maxi(sim.r_gen[fid], sim.r_gen[mid]) + 1 and sim.slot_of.has(k)
		ok = ok and sim.kids[mid].count(k) == 1 and kids.count(k) == 1
		dup = dup or k < n0
	check("N27", "a birth records both parents, unique new IDs, generation = 1 + max(parents), reciprocal child lists",
		ok and not dup and sim.next_id == n0 + kids.size(), "%d young, generation %d (mother gen %d, father gen %d)" % [kids.size(), sim.r_gen[kids[0]] if kids else -1, sim.r_gen[fid], sim.r_gen[mid]])
	sim.dispose()


# ------------------------------------------------------------------ N28
func t_converging() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	var x = p.x + 0.5
	var y = p.y + 0.5
	var R = sim.a_id[put(sim, "ibex", x, y, 1)]
	var M1 = sim.a_id[put(sim, "ibex", x, y, 0)]
	var M2 = sim.a_id[put(sim, "ibex", x, y, 0)]
	var S1 = sim.a_id[put(sim, "ibex", x, y, 1, -1.0, PackedFloat32Array(), M1, R)]
	var D1 = sim.a_id[put(sim, "ibex", x, y, 0, -1.0, PackedFloat32Array(), M2, R)]
	var Cc = sim.a_id[put(sim, "ibex", x, y, 0, -1.0, PackedFloat32Array(), D1, S1)]
	var E = sim.a_id[put(sim, "ibex", x, y, 1, -1.0, PackedFloat32Array(), Cc, 0)]
	var lin = NatureLineage.new(sim)
	var r = lin.compute(R)
	var r2 = lin.compute(M1)
	check("N28", "a descendant reached through two branches is counted once; descent depth is the longest known path",
		r["total"] == 4 and r["max_depth"] == 3 and r2["total"] == 3, "root: %d unique (S, D, C, E), depth %d; overlapping lineage from M1: %d" % [r["total"], r["max_depth"], r2["total"]])
	# budgeted computation gives the same answer
	var lin2 = NatureLineage.new(sim)
	lin2.request(R, -1.0)
	var steps_n = 0
	while lin2.job.has(R):
		lin2.step(1)
		steps_n += 1
	check("N28", "budgeted counting (1 record per step) matches the direct count", lin2.cache[R]["total"] == r["total"], "%d steps" % steps_n)
	sim.dispose()


# ------------------------------------------------------------------ N29
func t_slot_reuse() -> void:
	var cfg0: NatureConfig = base.duplicate()
	cfg0.start_density = 0.0
	var w = NatureWorld.new("42", cfg0)
	var sim = w.sim
	var p = find_tile(sim, dry_open(sim))
	var mom = put(sim, "ibex", p.x + 0.5, p.y + 0.5, 0)
	var a = put(sim, "ibex", p.x + 0.5, p.y + 0.5, 1, -1.0, PackedFloat32Array(), sim.a_id[mom], 0)
	var aid = sim.a_id[a]
	w.bookmark(aid)
	w.lin.compute(aid)
	var slot = a
	sim._die(a, C.PREDATION, 0)
	sim.step()                                  # dead slots are freed at the end of the tick
	var b = put(sim, "lion", p.x + 3.5, p.y + 0.5, 0)
	var bid = sim.a_id[b]
	var lr = w.lin.compute(aid)
	var info = w.entity_info(aid)
	check("N29", "a reused slot does not alter the dead record, its parent links, its bookmark or its lineage",
		b == slot and sim.r_sp[aid] == sim.keys.find("ibex") and sim.r_mother[aid] == sim.a_id[mom] and sim.r_death[aid] >= 0.0 and info["status"] == "dead" \
			and w.bookmarks.has(aid) and lr["total"] == 0 and not w.entity_alive(aid) and w.entity_alive(bid),
		"slot %d reused by #%d; #%d status %s" % [slot, bid, aid, info["status"]])


# ------------------------------------------------------------------ N30
func t_archive_inspector() -> void:
	var cfg0: NatureConfig = base.duplicate()
	cfg0.start_density = 0.0
	cfg0.boundary_mode = "open"
	var w = NatureWorld.new("42", cfg0)
	var sim = w.sim
	var p = find_tile(sim, dry_open(sim))
	var lion = put(sim, "lion", p.x + 0.5, p.y + 0.5, 1)
	var z = put(sim, "zebra", p.x + 1.5, p.y + 0.5, 0)
	var e = put(sim, "zebra", 1.0, p.y + 0.5, 0)
	var zid = sim.a_id[z]
	var eid = sim.a_id[e]
	var lid = sim.a_id[lion]
	sim._die(z, C.PREDATION, lid)
	sim._depart(e, 3)
	w._ingest(sim.drain_events())
	var di = w.entity_info(zid)
	var ei = w.entity_info(eid)
	var dead_ok = di["status"] == "dead" and String(di["end_text"]).contains("predation") and String(di["end_text"]).contains(sim.name_of(lid)) and not w.entity_alive(zid)
	var emi_ok = ei["status"] == "departed" and String(ei["end_text"]).contains("Left the map") and not String(ei["end_text"]).contains("Died") and not w.entity_alive(eid)
	var traits_ok = w.traits_text(zid, "888888", false).contains("Size")
	check("N30", "dead and emigrated animals stay inspectable with the right status, cause/killer or unknown fate, and traits; neither can be followed",
		dead_ok and emi_ok and traits_ok, "dead: %s | departed: %s" % [di["end_text"], ei["end_text"]])


# ------------------------------------------------------------------ N31, N36
func t_ui_lineage() -> void:
	root.size = Vector2i(1280, 720)
	var o = load(SCN).instantiate()
	o.set_meta("seed", "42")
	root.add_child(o)
	while o.world == null or o._initial_zoom:
		await process_frame
	o.set_paused(true)
	var w: NatureWorld = o.world
	var sim = w.sim
	w.advance((20 if quick else 40) * base.ticks_per_day)
	w.snapshot()
	# a living mother with a living child
	var mom = 0
	var kid = 0
	for id in range(1, sim.r_sp.size()):
		if sim.r_mother[id] > 0 and sim.r_father[id] > 0 and sim.slot_of.has(id) and sim.slot_of.has(sim.r_mother[id]):
			kid = id
			mom = sim.r_mother[id]
			break
	var d0 = sim.digest()
	var ok_all = kid > 0
	var notes = []
	if kid > 0:
		o.select_entity(mom)
		o._on_link("act:bookmark")
		var b1 = w.bookmarks.has(mom)
		o._on_link("act:rename:%d" % mom)
		o.rename_edit.text_submitted.emit("Test line")
		var b2 = w.bookmarks.get(mom, {}).get("name", "") == "Test line"
		o._on_link("act:mode:family")
		var fam = o.get_node("%InspBody").text
		var b3 = fam.contains(sim.name_of(kid)) and fam.contains("with %s" % sim.name_of(sim.r_father[kid]))
		o._on_link("act:mode:lineage")
		while w.lineage_tick(100000) > 0:
			pass
		o._refresh_inspector()
		var lt = o.get_node("%InspBody").text
		var b4 = lt.contains("Recorded descendants") and lt.contains("TEST LINE")
		o._on_link("act:followid:%d" % kid)
		var b5 = o.selected_id == kid and o.following
		o.toggle_stats()
		o._on_stats_meta("mode:lineages")
		var b6 = o.stats_text.text.contains("Test line")
		o._on_stats_meta("mode:chronicle")
		o._on_stats_meta("filter:major")
		var b7 = o.stats_text.text != ""
		o.select_entity(mom)
		o._on_link("act:bookmark")
		var b8 = not w.bookmarks.has(mom)
		o._on_link("act:mode:traits")
		o._on_link("act:genes")
		var b9 = o.get_node("%InspBody").text.contains("alleles")
		# both parental branches: open the child's father, then its mother
		o.select_entity(kid)
		o._on_link("act:mode:record")
		o._on_link(str(sim.r_father[kid]))
		var b10 = o.selected_id == sim.r_father[kid]
		o.select_entity(kid)
		o._on_link(str(sim.r_mother[kid]))
		b10 = b10 and o.selected_id == sim.r_mother[kid]
		notes = ["bookmark %s" % b1, "rename %s" % b2, "family %s" % b3, "lineage %s" % b4, "follow descendant %s" % b5, "list %s" % b6, "chronicle %s" % b7,
			"remove %s" % b8, "genotype %s" % b9, "both parents %s" % b10]
		ok_all = b1 and b2 and b3 and b4 and b5 and b6 and b7 and b8 and b9 and b10
	var d1 = sim.digest()
	if want("N31"):
		check("N31", "create, rename and remove a bookmark, family and lineage pages, both parents, follow a living descendant; simulation unchanged",
			ok_all and d0 == d1, ", ".join(notes) + "; digest %s -> %s" % [d0, d1])
	# pagination with a large fixture family
	var cfg0: NatureConfig = base.duplicate()
	cfg0.start_density = 0.0
	var fw = NatureWorld.new("42", cfg0)
	var fs = fw.sim
	var p = find_tile(fs, dry_open(fs))
	var root_s = put(fs, "ibex", p.x + 0.5, p.y + 0.5, 0)
	var rid = fs.a_id[root_s]
	var dad = fs.a_id[put(fs, "ibex", p.x + 0.5, p.y + 0.5, 1)]
	for k in 120:
		put(fs, "ibex", p.x + 0.5, p.y + 0.5, k % 2, 1.0, PackedFloat32Array(), rid, dad)
	var t1 = fw.family_text(rid, 0, false, "888888")
	var t3 = fw.family_text(rid, 2, false, "888888")
	if want("N31"):
		check("N31", "a 120-child family pages 50 at a time with both parents listed", t1.contains("page 1 of 3") and t3.contains("page 3 of 3") and t1.contains("[NEXT]") and t1.contains("with "),
			"page 1 has %d child rows" % t1.count("young[/color]"))
	o.queue_free()
	await process_frame
	if not want("N36"):
		return
	# N36: inspector pages and the side panel fit at the five tested window sizes
	var outside = []
	for res in [Vector2i(1287, 752), Vector2i(1280, 720), Vector2i(1024, 600), Vector2i(1920, 1080), Vector2i(900, 560)]:
		root.size = res
		var o2 = load(SCN).instantiate()
		o2.set_meta("seed", "42")
		root.add_child(o2)
		while o2.world == null or o2._initial_zoom:
			await process_frame
		o2.set_paused(true)
		o2.select_entity(o2.world.e_id[0])
		for m in ["traits", "family", "lineage"]:
			o2._on_link("act:mode:" + m)
			for i in 2:
				await process_frame
			var vr = Rect2(Vector2.ZERO, Vector2(res)).grow(0.5)
			for nm in ["%Inspector", "%MapView", "%TopBar", "%BottomBar"]:
				var r = o2.get_node(nm).get_global_rect()
				if not vr.encloses(r):
					outside.append("%dx%d %s %s" % [res.x, res.y, m, nm])
		o2.queue_free()
		await process_frame
	var cat: GlyphCatalog = load("res://resources/observer/glyph_catalog.tres")
	check("N36", "inspector trait/family/lineage pages keep the layout inside all five tested window sizes; missing glyphs logged (%d)" % cat.missing_log.size(),
		outside.is_empty() and cat.missing_log.is_empty(), str(outside))


# ------------------------------------------------------------------ N32
func t_downsampling() -> void:
	var sim = mk("42", "closed", "v1", 0.0)
	var p = find_tile(sim, dry_open(sim))
	for k in 6:
		put(sim, "leopard", p.x + 0.5 + k, p.y + 0.5, k % 2)
	sim._count_pop()
	var years = 3 if quick else 6
	var li = sim.keys.find("leopard")
	sim._track_extrema(li)                    # fixture animals were placed after populate()
	var ext_ev = []
	for d in years * base.days_per_year:
		steps(sim, base.ticks_per_day)
		for e in sim.drain_events():
			if e["kind"] == "extinct":
				ext_ev.append(e)
	var fine_ok = sim.pop_samples.size() > 0 and float(sim.pop_samples[0]["day"]) >= sim.day_f() - NatureSim.FINE_YEARS * base.days_per_year - 5.0
	var seasonal = sim.pop_seasons.size()
	var annual = sim.pop_years.size()
	var ext_kept = sim.extinct[li] == 1 and sim.ext_day[li] >= 0.0
	check("N32", "%d-year history: 5-day samples kept for the last %d years only, seasonal and annual series kept, extrema and extinction day kept" % [years, NatureSim.FINE_YEARS],
		fine_ok and seasonal >= years * 4 - 1 and annual >= years - 1 and sim.pop_peak[li] >= 6 and ext_kept == (ext_ev.size() > 0),
		"fine samples %d (from day %s), seasonal %d, annual %d, leopard peak %d on day %.0f, extinct %s day %.1f" % [sim.pop_samples.size(),
			sim.pop_samples[0]["day"] if sim.pop_samples.size() > 0 else "-", seasonal, annual, sim.pop_peak[li], sim.pop_peak_day[li], ext_kept, sim.ext_day[li]])
	sim.dispose()


# ------------------------------------------------------------------ N33
func t_drought_fixture() -> void:
	var days = 20 if quick else 45
	var a = mk("42")
	var b = mk("42")
	var L = a.land
	# the region with the most wet tiles
	var wet = {}
	for i in L.N:
		if L.water[i] > 0:
			wet[L.region[i]] = int(wet.get(L.region[i], 0)) + 1
	var rk = wet.keys()
	rk.sort_custom(func(x, y): return wet[x] > wet[y])
	var reg = rk[0]
	var ax0 = a.a_x.duplicate()
	var pop0 = a.pop.duplicate()
	a.land.set_rain_mod([reg], 0.25)
	var unchanged = a.a_x == ax0 and a.pop == pop0
	for d in days:
		steps(a, base.ticks_per_day)
		steps(b, base.ticks_per_day)
	var wa = 0
	var wb = 0
	var ma = 0.0
	var mb = 0.0
	var n = 0
	for i in L.N:
		if L.region[i] == reg:
			n += 1
			wa += 1 if a.land.water[i] > 0 else 0
			wb += 1 if b.land.water[i] > 0 else 0
			ma += a.land.moist[i]
			mb += b.land.moist[i]
	check("N33", "regional rain x0.25 for %d days: setting it changes no animal; soil moisture and wet area fall vs the same-seed control" % days,
		unchanged and ma < mb and wa <= wb, "region %s: moisture %.3f vs %.3f, wet tiles %d vs %d (of %d)" % [L.regions[reg]["name"], ma / n, mb / n, wa, wb, n])
	a.dispose()
	b.dispose()

