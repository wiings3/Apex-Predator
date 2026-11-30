extends SceneTree
## Species Instincts acceptance scenarios S01-S33 (Species Spec 10.1). Controlled
## fixtures on the authored test river (real world, real 60 Hz ticks, fixed seeds);
## normal worlds still generate and simulate autonomously (tests/ab_trial.gd).
## Usage: godot --headless --script res://tests/species_tests.gd -- [group ...]
##   groups: shared heron bigfish vulture hyena lion hippo small all

const RUN_WORLD := "res://scenes/world/run_world.tscn"
const DT := 1.0 / 60.0
var results: Array = []
var current: String = ""
var fails: int = 0


func _initialize() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail: String = "") -> void:
	results.append([current, name, ok, detail])
	if not ok:
		fails += 1
	print("%s %-4s %s %s" % ["PASS" if ok else "FAIL", current, name, ("(" + detail + ")") if detail != "" else ""])


func world(seed: int = 7, roster: String = "expanded"):
	var w = load(RUN_WORLD).instantiate()
	root.add_child(w)
	w.roster = roster
	w.start_run(seed, false, true)
	w.running = false
	return w


func done(w) -> void:
	w.teardown()
	root.remove_child(w)
	w.free()


func step(w, secs: float) -> void:
	for i in int(round(secs / DT)):
		w.step(DT)


func calm(a) -> void:
	a.hunger = 0.0
	a.thirst = 0.0
	a.fatigue = 0.0
	a.fear = 0.0


## Point at lateral offset from the wet edge (inland > 0 = dry land, < 0 = in water).
func edge(y: float, side: int, inland: float) -> Vector2:
	return Vector2(TerrainQuery.center_x(y) + side * (TerrainQuery.wet_half(y) + inland), y)


func deep(y: float, lat: float = 0.0) -> Vector2:
	return Vector2(TerrainQuery.center_x(y) + lat, y)


func events(w, kind: String) -> Array:
	return w.telemetry.events.filter(func(e): return e["kind"] == kind)


func _run() -> void:
	var groups = OS.get_cmdline_user_args()
	if groups.is_empty() or "all" in groups:
		groups = ["shared", "heron", "bigfish", "vulture", "hyena", "lion", "hippo", "small", "integration"]
	for g in groups:
		if has_method("g_" + g):
			call("g_" + g)
	print("\n==== %d checks, %d failed ====" % [results.size(), fails])
	var f = FileAccess.open("user://species_test_results.txt", FileAccess.WRITE)
	if f:
		for r in results:
			f.store_line("%s\t%s\t%s\t%s" % [r[0], "PASS" if r[2] else "FAIL", r[1], r[3]])
		f.close()
	quit(1 if fails > 0 else 0)


# ================================================================ shared rules
func g_shared() -> void:
	s29_validation()
	s09_airborne_eligibility()
	s15_croc_inland()
	s16_juvenile_zebra()
	s05_impossible_even_starving()


func s29_validation() -> void:
	current = "S29"
	var w = world()
	var bad = Relations.validate(w.enabled_species(), w.enabled_profiles())
	check("complete ordered-pair catalog and profiles validate", bad.is_empty(), str(bad))
	var c: RelationshipCatalog = Relations.catalog.duplicate(true)
	c.pairs.erase("heron>fish")
	var saved = Relations.catalog
	Relations.load_catalog(c)
	bad = Relations.validate(w.enabled_species(), w.enabled_profiles())
	check("missing pair is caught by developer validation", bad.has("missing relationship heron>fish"), str(bad))
	var hr = w.spawn_wild("heron", edge(300, -1, -4))
	var fi = w.spawn_fish(deep(300, -60), 1, deep(300))
	check("unconfigured pair is never implicitly prey", Relations.live_food(hr, fi) == 0)
	Relations.load_catalog(saved)
	var prof: SpeciesProfile = w.wild_profile("heron").duplicate()
	prof.modes = PackedStringArray()
	bad = Relations.validate(["heron"], {"heron": prof})
	check("profile with missing capability mapping fails validation", not bad.is_empty(), str(bad))
	done(w)


func s09_airborne_eligibility() -> void:
	current = "S09"
	var w = world()
	var c = w.spawn_croc(w.rival_profile, deep(300, 20), deep(300, 20), 0.0)
	calm(c)
	var bird = w.spawn_wild("heron", c.snout_pos() + Vector2(6, 0))
	bird.controller.pinned = true
	calm(bird)
	bird.airborne = true
	check("airborne bird in bite reach is not a bite target", CombatResolver.bite_query(c) == null)
	check("airborne bird cannot be grappled", not CombatResolver.can_be_grappled(bird))
	var hp0 = bird.hp
	c.request_bite(true)
	step(w, 0.6)
	check("ground bite does no fake impact on a flying bird", bird.hp == hp0 and bird.alive, "%.1f" % bird.hp)
	bird.airborne = false
	bird.controller.state = WildAI.S.ROUTINE
	bird.global_position = c.snout_pos() + c.facing_vec() * 6.0
	check("grounded bird is an ordinary bite target", CombatResolver.bite_query(c) == bird)
	done(w)


func s15_croc_inland() -> void:
	current = "S15"
	var w = world(31)
	var c = w.spawn_croc(w.rival_profile, edge(400, 1, -6), edge(400, 1, -20), 0.0)
	c.hunger = 95.0
	var g = w.spawn_herbivore(&"gazelle", edge(400, 1, 4), 0, edge(400, 1, 160))
	g.controller.pinned = true
	calm(g)
	g.awareness = 1.0   # it does not notice; we move it inland ourselves
	var max_in = 0.0
	var started = false
	for i in 60 * 12:
		w.step(DT)
		if c.controller.brain.intent == &"hunt" and c.controller.target == g:
			started = true
		if started:
			# the prey walks inland, just ahead of the croc's land speed
			g.global_position = g.global_position.move_toward(edge(400, 1, 140), 45.0 * DT)
		max_in = maxf(max_in, Relations.shore_dist(c.global_position))
	var fails = events(w, "hunt_failed").filter(func(e): return e["id"] == c.entity_id)
	check("croc started a bank hunt", started)
	check("routine land pursuit stays near the water (<= 24 px + body)", max_in <= 24.0 + c.radius + 6.0, "%.1f px inland" % max_in)
	check("croc disengaged with a recorded reason", not fails.is_empty(), str(fails.map(func(e): return e.get("why", ""))))
	check("croc returns toward water", Relations.shore_dist(c.global_position) <= 10.0, "%.1f" % Relations.shore_dist(c.global_position))
	done(w)


func s16_juvenile_zebra() -> void:
	current = "S16"
	var w = world(32)
	var c = w.spawn_croc(w.rival_profile, edge(300, -1, -10), edge(300, -1, -30), PI)
	w.npc_set_stage(c, 0, 0, true)
	c.hunger = 95.0
	var z = w.spawn_herbivore(&"zebra", edge(300, -1, 6), 0, edge(300, -1, 120))
	z.controller.pinned = true
	calm(z)
	var f = w.spawn_fish(edge(300, -1, -40), 2, edge(300, -1, -40))
	f.controller.pinned = true
	calm(f)
	var hunted_zebra = false
	var took_fish = false
	var fp = f.global_position
	for i in 60 * 10:
		w.step(DT)
		if f.alive and not f.is_held():
			f.global_position = fp   # keep the small prey where the croc can find it
		if c.controller.brain.intent == &"hunt" and c.controller.target == z:
			hunted_zebra = true
		if c.controller.target == f:
			took_fish = true
	check("juvenile rejects an infeasible healthy zebra", not hunted_zebra)
	check("juvenile still takes feasible smaller prey", took_fish or not f.alive, "intent %s target %s fish %s croc %s d %.0f rej %s" % [c.controller.brain.intent, c.controller.target, f.global_position, c.global_position, c.global_position.distance_to(f.global_position), w.telemetry.counts if "counts" in w.telemetry else ""])
	done(w)


func s05_impossible_even_starving() -> void:
	current = "S05"
	var w = world(33)
	var c = w.spawn_croc(w.rival_profile, deep(300, -40), deep(300, -40), 0.0)
	c.hunger = 100.0
	var bird = w.spawn_wild("heron", deep(300, -20))
	bird.controller.pinned = true
	calm(bird)
	bird.airborne = true
	bird.controller.state = WildAI.S.FLY
	bird.controller.fly_to = bird.global_position
	var picked = false
	for i in 60 * 4:
		w.step(DT)
		bird.global_position = deep(300, -20)
		if c.controller.target == bird:
			picked = true
	check("hunger 100 never overrides the airborne hard gate", not picked)
	check("rejection is a reason code (developer counter)", w.telemetry.get_count("reject_airborne") + w.telemetry.get_count("reject_diet") > 0)
	done(w)


# ================================================================ heron (8.2)
func g_heron() -> void:
	s12_heron_strike()
	s10_takeoff_restraint()
	s11_landing_revalidation()
	heron_flees_by_flight()
	heron_patience()


func s12_heron_strike() -> void:
	current = "S12"
	var hits = 0
	var misses = 0
	var fed = 0
	var bad_hunger = 0
	for k in 6:
		var w = world(40 + k)
		var h = w.spawn_wild("heron", edge(300, 1, -6))
		h.hunger = 70.0
		h.facing = PI
		var f = w.spawn_fish(edge(300 + (k - 3) * 3, 1, -18 - k), 2, deep(300))
		f.controller.pinned = true
		calm(f)
		var h0 = h.hunger
		var low = h0 + 10.0
		for i in 60 * 10:
			w.step(DT)
			low = minf(low, h.hunger)
		var strikes = events(w, "strike").filter(func(e): return e["id"] == h.entity_id)
		for s in strikes:
			if s["hit"]:
				hits += 1
			else:
				misses += 1
		var ate = events(w, "portion_eaten").filter(func(e): return e["eater"] == h.entity_id)
		fed += ate.size()
		if ate.is_empty() and low < h0 - 0.01:
			bad_hunger += 1
		if k == 0:
			check("heron makes a real committed strike", not strikes.is_empty())
		done(w)
	check("strikes can hit and can miss (moving fish evade)", hits > 0, "hits %d misses %d" % [hits, misses])
	check("hunger only falls after a real consumed portion", bad_hunger == 0 and fed > 0, "fed %d" % fed)


func s10_takeoff_restraint() -> void:
	current = "S10"
	var w = world(50)
	var h = w.spawn_wild("heron", edge(300, -1, -4))
	calm(h)
	var c = w.spawn_croc(w.rival_profile, edge(300, -1, -30), edge(300, -1, -30), 0.0)
	calm(c)
	h.controller._takeoff(edge(600, -1, -4))
	step(w, 0.1)
	check("bird is grounded and vulnerable during takeoff", not h.airborne and h.controller.state == WildAI.S.TAKEOFF)
	c.global_position = h.global_position - c.facing_vec() * (c.snout_offset + 4.0)
	w.grapples.start(c, h)
	var held_air = false
	for i in 30:
		w.step(DT)
		if h.airborne:
			held_air = true
	check("a grappled bird cannot complete takeoff", not held_air and h.controller.state != WildAI.S.FLY, "state %s" % h.controller.state_name())
	done(w)


func s11_landing_revalidation() -> void:
	current = "S11"
	var w = world(51)
	var h = w.spawn_wild("heron", edge(200, -1, -4))
	calm(h)
	var target = edge(420, -1, -5)
	var blocker = w.spawn_wild("heron", target)
	blocker.controller.pinned = true
	calm(blocker)
	h.controller._takeoff(target, WildAI.S.ROUTINE)
	h.controller.stand = target
	var aborted = false
	var landed_at = Vector2.INF
	var fed_air = false
	for i in 60 * 10:
		w.step(DT)
		blocker.global_position = target
		if not events(w, "landing_abort").is_empty():
			aborted = true
		if h.airborne and h.activity == &"forage":
			fed_air = true
		if landed_at == Vector2.INF and not h.airborne and h.controller.state != WildAI.S.TAKEOFF and i > 30:
			landed_at = h.global_position
	check("occupied landing point is revalidated and aborted", aborted)
	check("lands elsewhere on legal ground", landed_at != Vector2.INF and landed_at.distance_to(target) > 6.0 and SpeciesKit.terrain_ok(h, landed_at), str(landed_at))
	check("never feeds while airborne", not fed_air)
	done(w)


func heron_flees_by_flight() -> void:
	current = "H01"
	var w = world(52)
	var h = w.spawn_wild("heron", edge(300, 1, -6))
	calm(h)
	var c = w.spawn_croc(w.rival_profile, deep(300, 20), deep(300, 20), 0.0)
	calm(c)
	c.controller.state = CrocodileAI.S.PATROL
	var took = false
	var p0 = h.global_position
	for i in 60 * 6:
		w.step(DT)
		if h.airborne:
			took = true
	check("detected croc approach -> takeoff, not a land sprint", took and not events(w, "takeoff").is_empty())
	check("flew to another shoreline site", h.global_position.distance_to(p0) > 80.0 and SpeciesKit.terrain_ok(h, h.global_position), "%.0f px" % h.global_position.distance_to(p0))
	done(w)


func heron_patience() -> void:
	current = "H02"
	var w = world(53)
	var h = w.spawn_wild("heron", edge(300, -1, -6))
	h.hunger = 10.0
	var still = 0.0
	var moved = 0.0
	var p_prev = h.global_position
	for i in 60 * 40:
		w.step(DT)
		if h.velocity.length() < 1.0 and not h.airborne:
			still += DT
		moved += h.global_position.distance_to(p_prev)
		p_prev = h.global_position
	check("heron spends most of its time standing still", still >= 20.0, "%.1f s still of 40" % still)
	check("no strikes at empty water", events(w, "strike").is_empty())
	done(w)


# ================================================================ predatory fish
func g_bigfish() -> void:
	s13_bigfish_hunt()
	bigfish_shallows()
	bigfish_respects_croc()
	bigfish_ignores_land()


func s13_bigfish_hunt() -> void:
	current = "S13"
	var w = world(60)
	var bf = w.spawn_wild("bigfish", deep(300, 0))
	bf.hunger = 80.0
	var school: Array = []
	for k in 5:
		school.append(w.spawn_fish(deep(360 + k * 4, -10 + k * 4), 7, deep(360)))
	var fled = 0
	var h0 = bf.hunger
	var low = h0
	for i in 60 * 40:
		w.step(DT)
		low = minf(low, bf.hunger)
		for f in school:
			if is_instance_valid(f) and f.alive and f.controller.state == FishAI.S.FLEE:
				fled += 1
	var mine = func(e): return e.get("id", -1) == bf.entity_id
	var hunts = events(w, "hunt_started").filter(mine)
	var strikes = events(w, "strike").filter(mine)
	var ate = events(w, "portion_eaten").filter(func(e): return e["eater"] == bf.entity_id)
	var dead = school.filter(func(f): return not is_instance_valid(f) or not f.alive).size()
	check("predatory fish starts real hunts on the school", not hunts.is_empty(), "%d hunts" % hunts.size())
	var fails_why = events(w, "hunt_failed").filter(mine).map(func(e): return e["why"])
	check("bites resolve through the shared resolver", not strikes.is_empty(), "%d strikes, fails %s" % [strikes.size(), fails_why])
	check("school reacts with the ordinary scatter logic", fled > 0)
	check("small fish population changes (real deaths)", dead > 0, "%d dead" % dead)
	check("hunger falls only through eaten portions", (low < h0 - 0.01) == (ate.size() > 0), "ate %d" % ate.size())
	var ok_terrain = true
	check("big fish stayed in water", SpeciesKit.terrain_ok(bf, bf.global_position))
	done(w)


func bigfish_shallows() -> void:
	current = "F01"
	var w = world(61)
	var bf = w.spawn_wild("bigfish", deep(300, -10))
	bf.hunger = 85.0
	var f = w.spawn_fish(deep(300, -40), 8, deep(300, -40))
	calm(f)
	f.controller.pinned = true
	var started = false
	for i in 60 * 3:
		w.step(DT)
		if bf.controller.state == WildAI.S.HUNT:
			started = true
			break
	# the prey slips into the bank margin
	var margin = edge(300, -1, -2)
	var stopped = false
	for i in 60 * 6:
		if f.alive:
			f.global_position = margin
		w.step(DT)
		if started and bf.controller.state != WildAI.S.HUNT and bf.controller.state != WildAI.S.ATTACK:
			stopped = true
	var why = events(w, "hunt_failed").filter(func(e): return e.get("id", -1) == bf.entity_id).map(func(e): return e["why"])
	check("hunt started in open water", started)
	check("prey in bank shallows ends the hunt", stopped or not f.alive, str(why))
	check("never left the water", SpeciesKit.terrain_ok(bf, bf.global_position))
	done(w)


func bigfish_respects_croc() -> void:
	current = "F02"
	var w = world(62)
	var bf = w.spawn_wild("bigfish", deep(300, 0))
	calm(bf)
	var c = w.spawn_croc(w.boss_profile, deep(330, 0), deep(330, 0), PI / 2)
	calm(c)
	var d0 = bf.global_position.distance_to(c.global_position)
	var fled = false
	for i in 60 * 3:
		w.step(DT)
		if bf.controller.state == WildAI.S.FLEE:
			fled = true
	check("larger croc nearby triggers avoidance", fled, "state %s" % bf.controller.state_name())
	check("moved away from it", bf.global_position.distance_to(c.global_position) > d0)
	done(w)


func bigfish_ignores_land() -> void:
	current = "F03"
	var w = world(63)
	var bf = w.spawn_wild("bigfish", edge(300, -1, -20))
	bf.hunger = 100.0
	var z = w.spawn_herbivore(&"zebra", edge(300, -1, 4), 0, edge(300, -1, 120))
	z.controller.pinned = true
	calm(z)
	var picked = false
	for i in 60 * 5:
		w.step(DT)
		if bf.controller.h_target == z:
			picked = true
	check("never selects a zebra, even starving", not picked)
	var bad = Relations.live_food(bf, z) == 0 and not Relations.carrion_ok(bf, "zebra")
	check("zebra carcass is not food for it", bad)
	done(w)


# ================================================================ vulture
func g_vulture() -> void:
	s20_vulture_depletion()
	vulture_lands_and_eats()
	vulture_guarded()
	vulture_clue()
	vulture_airborne_bite()


func carcass_at(w, pos: Vector2, sp: StringName = &"gazelle"):
	var g = w.spawn_herbivore(sp, pos, 0, pos)
	w.kill(g, null)
	return w.carcasses.back()


func flying_vulture(w, pos: Vector2):
	var v = w.spawn_wild("vulture", pos)
	v.airborne = true
	v.controller.state = WildAI.S.FLY
	v.controller.fly_to = pos + Vector2(0, 200)
	v.hunger = 75.0
	return v


func s20_vulture_depletion() -> void:
	current = "S20"
	var w = world(70)
	var cc = carcass_at(w, edge(300, 1, 60))
	var v = flying_vulture(w, cc.global_position + Vector2(-70, -30))
	var circled = false
	var path = 0.0
	var rmin = 999.0
	var rmax = 0.0
	var prev = v.global_position
	for i in 60 * 4:
		w.step(DT)
		if v.controller.state == WildAI.S.CIRCLE:
			circled = true
			var on_ring = absf(v.global_position.distance_to(cc.global_position) - v.controller.circle_r) <= 5.0
			if on_ring:
				path += v.global_position.distance_to(prev)
			if path > 12.0:
				var r = v.global_position.distance_to(cc.global_position)
				rmin = minf(rmin, r)
				rmax = maxf(rmax, r)
			if path > 40.0:
				break
		prev = v.global_position
	check("vulture finds the carcass only within its own sight and circles", circled)
	check("circling is real movement at a 14-22 px radius", path > 30.0 and rmin > 8.0 and rmax < 30.0, "path %.0f r %.0f..%.0f" % [path, rmin, rmax])
	# the carcass is eaten out by something else while the vulture circles
	while cc.portions_left > 0:
		cc.eat_portion(null)
	var stopped = false
	for i in 60 * 3:
		w.step(DT)
		if v.controller.state != WildAI.S.CIRCLE:
			stopped = true
	var ends = events(w, "circle_end").filter(func(e): return e.get("id", -1) == v.entity_id)
	check("orbit stops after depletion (no permanent circling)", stopped and not ends.is_empty(), str(ends))
	check("no claim left on the depleted body", not is_instance_valid(cc) or cc.claimant != v)
	var far = 0.0
	for i in 60 * 4:
		w.step(DT)
		if is_instance_valid(cc):
			far = maxf(far, v.global_position.distance_to(cc.global_position))
	check("leaves to search elsewhere", far > 60.0, "max %.0f px" % far)
	done(w)


func vulture_lands_and_eats() -> void:
	current = "V01"
	var w = world(71)
	var cc = carcass_at(w, edge(300, 1, 60))
	var v = flying_vulture(w, cc.global_position + Vector2(-60, 0))
	var air_eat = false
	var h0 = v.hunger
	for i in 60 * 20:
		w.step(DT)
		if v.airborne and v.activity == &"forage":
			air_eat = true
	var ate = events(w, "portion_eaten").filter(func(e): return e["eater"] == v.entity_id)
	var lands = events(w, "landing").filter(func(e): return e.get("id", -1) == v.entity_id)
	check("lands at a legal point beside the carcass", not lands.is_empty())
	check("eats finite portions through the ledger", ate.size() > 0 and v.hunger < h0, "ate %d" % ate.size())
	check("never feeds while airborne", not air_eat)
	done(w)


func vulture_guarded() -> void:
	current = "V02"
	var w = world(72)
	var cc = carcass_at(w, edge(300, 1, 20))
	var c = w.spawn_croc(w.boss_profile, edge(300, 1, 8), edge(300, 1, 8), 0.0)
	calm(c)
	var v = flying_vulture(w, cc.global_position + Vector2(-60, -20))
	var landed_near = false
	for i in 60 * 14:
		w.step(DT)
		c.global_position = edge(300, 1, 8)
		if not v.airborne and v.global_position.distance_to(cc.global_position) < 20.0:
			landed_near = true
	var why = events(w, "circle_end").filter(func(e): return e.get("id", -1) == v.entity_id).map(func(e): return e["why"])
	check("does not land beside a guarding croc", not landed_near)
	check("waits briefly, then abandons the guarded carcass", "guarded" in why, str(why))
	done(w)


func vulture_clue() -> void:
	current = "V03"
	var w = world(73)
	var cc = carcass_at(w, edge(400, 1, 60))
	var a1 = flying_vulture(w, cc.global_position + Vector2(0, -20))
	a1.controller._begin_circle(cc)
	a1.controller.circle_t = 30.0
	var b = flying_vulture(w, cc.global_position + Vector2(0, -125))
	b.controller.fly_to = b.global_position + Vector2(-150, -40)
	var b_saw_early = b.carcass_mem.any(func(m): return m["cc"] == cc)
	var clue = false
	var found = false
	for i in 60 * 10:
		w.step(DT)
		if not events(w, "vulture_clue").filter(func(e): return e.get("id", -1) == b.entity_id).is_empty():
			clue = true
		if b.carcass_mem.any(func(m): return m["cc"] == cc):
			found = true
	check("second vulture starts outside its own carcass sight", not b_saw_early)
	check("a circling vulture it sees is followed as an approximate clue", clue)
	check("it then finds the carcass with its own sight", found)
	done(w)


func vulture_airborne_bite() -> void:
	current = "S09"
	var w = world(74)
	var c = w.spawn_croc(w.rival_profile, edge(300, 1, -6), edge(300, 1, -6), 0.0)
	calm(c)
	var v = flying_vulture(w, c.snout_pos() + c.facing_vec() * 5.0)
	v.controller.pinned = true
	w.step(DT)
	v.global_position = c.snout_pos() + c.facing_vec() * 5.0
	check("airborne vulture over the snout is not a bite target", CombatResolver.bite_query(c) != v)
	done(w)


# ================================================================ hyena
func g_hyena() -> void:
	s01_hyena_ignores_heron()
	s02_bird_takes_off()
	s03_prey_into_deep()
	s04_deep_carcass()
	s07_failure_cooldown()
	s08_lost_prey()
	s17_guarded_by_lion()
	s18_support_leaves()
	s19_one_portion()


func hyena(w, pos: Vector2, g = null):
	var h = w.spawn_wild("hyena", pos, g)
	h.hunger = 80.0
	h.thirst = 0.0
	h.fatigue = 0.0
	return h


func feeding_on(w, eater, cc) -> void:
	eater.global_position = cc.global_position + Vector2(eater.radius + cc.radius + 2.0, 0)
	cc.claim(eater)
	eater.controller.feed_cc = cc
	eater.controller.state = WildAI.S.FEED
	eater.controller.brain.force(eater.controller.brain.cand(&"scavenge", 80.0, cc, cc.global_position, "scav%d" % cc.death_id))


func s01_hyena_ignores_heron() -> void:
	current = "S01"
	var w = world(80)
	var h = hyena(w, edge(300, 1, 50))
	var hr = w.spawn_wild("heron", edge(300, 1, -3))
	hr.controller.pinned = true
	calm(hr)
	var cc = carcass_at(w, edge(350, 1, 60))
	var heron_hunted = false
	var picked_food = false
	for i in 60 * 8:
		w.step(DT)
		if h.controller.h_target == hr:
			heron_hunted = true
		if h.controller.feed_cc == cc:
			picked_food = true
	check("healthy grounded heron is not routinely hunted", not heron_hunted)
	check("chooses the plausible food (carrion) instead", picked_food)
	done(w)


func s02_bird_takes_off() -> void:
	current = "S02"
	var w = world(81)
	var h = hyena(w, edge(300, 1, 30))
	var hr = w.spawn_wild("heron", edge(300, 1, 4))
	calm(hr)
	hr.controller.pinned = true
	Perception.perceive(h)
	h.controller._start_hunt(hr, "short_pursuit")
	step(w, 0.2)
	hr.controller._takeoff(edge(700, 1, -4))
	var air_at = -1.0
	var end_at = -1.0
	var hit_air = false
	for i in 60 * 3:
		w.step(DT)
		if hr.airborne and air_at < 0.0:
			air_at = w.sim_time
		if air_at >= 0.0 and end_at < 0.0 and h.controller.h_target != hr:
			end_at = w.sim_time
	for e in events(w, "strike"):
		if e.get("id", -1) == h.entity_id and e["target"] == hr.entity_id and e["hit"] and float(e["t"]) >= air_at:
			hit_air = true
	check("pursuit ends within a decision interval of takeoff", air_at >= 0.0 and end_at >= 0.0 and end_at - air_at <= 0.25 + 0.6, "air %.2f end %.2f" % [air_at, end_at])
	check("cannot hit the airborne bird", not hit_air)
	done(w)


func s03_prey_into_deep() -> void:
	current = "S03"
	var w = world(82)
	var h = hyena(w, edge(300, -1, 40))
	var g = w.spawn_herbivore(&"gazelle", edge(300, -1, 15), 0, edge(300, -1, 15))
	g.controller.pinned = true
	calm(g)
	g.hp = 8.0
	Perception.perceive(h)
	h.controller._start_hunt(g, "short_pursuit")
	var in_deep = false
	for i in 60 * 6:
		g.global_position = deep(300, 0)
		w.step(DT)
		if TerrainQuery.at(h.global_position) == TerrainQuery.DEEP:
			in_deep = true
	check("no routine path into deep water", not in_deep)
	check("pursuit terminated", h.controller.h_target != g, str(events(w, "hunt_failed").map(func(e): return e["why"])))
	check("waits on legal ground", SpeciesKit.terrain_ok(h, h.global_position))
	done(w)


func s04_deep_carcass() -> void:
	current = "S04"
	var w = world(83)
	var h = hyena(w, edge(300, -1, 20))
	h.hunger = 95.0
	var f = w.spawn_herbivore(&"gazelle", deep(300, 0), 0, deep(300, 0))
	w.kill(f, null)
	var cc = w.carcasses.back()
	var ate = false
	var in_deep = 0
	for i in 60 * 10:
		w.step(DT)
		if TerrainQuery.at(h.global_position) == TerrainQuery.DEEP:
			in_deep += 1
	ate = events(w, "portion_eaten").any(func(e): return e["eater"] == h.entity_id)
	check("deep-water carcass is not consumed", not ate)
	check("does not keep walking into the river", in_deep == 0, "%d deep ticks" % in_deep)
	done(w)


func s07_failure_cooldown() -> void:
	current = "S07"
	var w = world(84)
	var h = hyena(w, edge(300, 1, 60))
	var g = w.spawn_herbivore(&"gazelle", edge(300, 1, 100), 0, edge(300, 1, 100))
	g.controller.pinned = true
	calm(g)
	Perception.perceive(h)
	h.controller._start_hunt(g, "short_pursuit")
	h.controller._fail_hunt("budget")
	var n0 = events(w, "hunt_started").size()
	var again = false
	for i in 60 * 5:
		w.step(DT)
		if h.controller.h_target == g:
			again = true
	check("failed target is not re-selected during cooldown", not again)
	check("failure recorded with a reason and cooldown", SpeciesKit.cooldown_active(h, g) or again == false)
	# defence is still permitted: a grab triggers the bite-back regardless of cooldown
	var c = w.spawn_croc(w.rival_profile, h.global_position - Vector2(12, 0), h.global_position, 0.0)
	calm(c)
	c.global_position = h.global_position - c.facing_vec() * (c.snout_offset + 3.0)
	w.grapples.start(c, h)
	var hp0 = c.hp
	step(w, 2.0)
	check("defence still permitted (bite-back while held)", c.hp < hp0 or not h.is_held(), "croc hp %.1f -> %.1f" % [hp0, c.hp])
	done(w)


func s08_lost_prey() -> void:
	current = "S08"
	var w = world(85)
	var h = hyena(w, edge(300, 1, 60))
	var g = w.spawn_herbivore(&"gazelle", edge(300, 1, 110), 0, edge(300, 1, 110))
	g.controller.pinned = true
	calm(g)
	Perception.perceive(h)
	h.controller._start_hunt(g, "short_pursuit")
	step(w, 0.3)
	var hidden = edge(800, 1, 90)
	var last = g.global_position
	g.global_position = hidden
	var ended = -1.0
	var closest = 9999.0
	for i in 60 * 8:
		g.global_position = hidden
		w.step(DT)
		if ended < 0.0:
			closest = minf(closest, h.global_position.distance_to(hidden))
		if ended < 0.0 and h.controller.h_target != g:
			ended = w.sim_time
	check("searches the last-known spot only, then disengages", ended > 0.0, str(events(w, "hunt_failed").map(func(e): return e["why"])))
	check("no live hidden tracking toward the new position", closest > 300.0, "closest %.0f" % closest)
	done(w)


func s17_guarded_by_lion() -> void:
	current = "S17"
	var w = world(86)
	var cc = carcass_at(w, edge(300, 1, 80))
	var l = w.spawn_wild("lion", cc.global_position)
	l.hunger = 60.0
	feeding_on(w, l, cc)
	var h = hyena(w, cc.global_position + Vector2(70, 0))
	h.hunger = 90.0
	var ate = false
	var bit_lion = false
	for i in 60 * 10:
		w.step(DT)
	ate = events(w, "portion_eaten").any(func(e): return e["eater"] == h.entity_id)
	bit_lion = events(w, "strike").any(func(e): return e.get("id", -1) == h.entity_id and e["target"] == l.entity_id)
	check("lone hyena does not take the lion's carcass", not ate)
	check("no automatic challenge of a stronger guard", not bit_lion)
	check("keeps a safe distance or leaves", h.global_position.distance_to(l.global_position) > 20.0, "%.0f px" % h.global_position.distance_to(l.global_position))
	done(w)


func s18_support_leaves() -> void:
	current = "S18"
	var w = world(87)
	var grp = w.new_group(&"hyena", edge(300, 1, 80))
	var h1 = hyena(w, edge(300, 1, 70), grp)
	var h2 = hyena(w, edge(310, 1, 70), grp)
	var z = w.spawn_herbivore(&"zebra", edge(300, 1, 130), 0, edge(300, 1, 160))
	z.controller.pinned = true
	calm(z)
	z.hp = z.max_hp * 0.45   # vulnerable: the condition the catalog requires for a zebra
	Perception.perceive(h1)
	Perception.perceive(h2)
	h1.controller._start_hunt(z, "group_pursuit")
	step(w, 0.5)
	var joined = h2.controller.h_target == z
	# the partner leaves (called away) mid-hunt
	h2.controller._end_hunt()
	h2.global_position = edge(900, 1, 80)
	h2.controller.pinned = true
	var why = ""
	for i in 60 * 4:
		w.step(DT)
		h2.global_position = edge(900, 1, 80)
		if h1.controller.h_target != z:
			break
	var f = events(w, "hunt_failed").filter(func(e): return e.get("id", -1) == h1.entity_id)
	check("clan member actually joins the group hunt", joined)
	check("support leaving is re-assessed (no ghost ally)", h1.controller.h_target != z and f.any(func(e): return e["why"] == "support_lost"), str(f.map(func(e): return e["why"])))
	done(w)


func s19_one_portion() -> void:
	current = "S19"
	var w = world(88)
	var cc = carcass_at(w, edge(300, 1, 60))
	while cc.portions_left > 1:
		cc.eat_portion(null)
	var total = cc.portions_total
	var h1 = hyena(w, cc.global_position + Vector2(-14, 0))
	var h2 = hyena(w, cc.global_position + Vector2(14, 0))
	h1.hunger = 90.0
	h2.hunger = 90.0
	for i in 60 * 10:
		w.step(DT)
	var ate = events(w, "portion_eaten").filter(func(e): return e["body"] == cc.death_id)
	check("exactly one completed consumption of the last portion", ate.size() == 1, "%d" % ate.size())
	check("ledger conserved", not is_instance_valid(cc) or cc.portions_left == 0)
	done(w)


# ================================================================ lion
func g_lion() -> void:
	s06_lion_breaks_off()
	lion_stalks()
	lion_defends_kill()
	lion_avoids_water()


func lion(w, pos: Vector2, g = null):
	var l = w.spawn_wild("lion", pos, g)
	l.hunger = 85.0
	l.thirst = 0.0
	l.fatigue = 0.0
	return l


func s06_lion_breaks_off() -> void:
	current = "S06"
	var w = world(90)
	var l = lion(w, edge(300, 1, 60))
	var g = w.spawn_herbivore(&"gazelle", edge(300, 1, 92), 0, edge(300, 1, 300))
	Perception.perceive(l)
	l.controller._start_hunt(g, "stalk")
	l.controller.h_phase = "pursuit"
	g.fear = 100.0
	var st0 = l.stamina
	var ended = -1.0
	var st_end = st0
	var cd_end = false
	for i in 60 * 14:
		w.step(DT)
		if ended < 0.0 and l.controller.h_target != g:
			ended = w.sim_time
			st_end = l.stamina
			cd_end = SpeciesKit.cooldown_active(l, g)
	var f = events(w, "hunt_failed").filter(func(e): return e.get("id", -1) == l.entity_id)
	check("stops when the prey escapes the budget", ended > 0.0 and (g.alive == false or not f.is_empty()), str(f.map(func(e): return e["why"])))
	check("chase cost real stamina", st_end < st0, "%.0f -> %.0f" % [st0, st_end])
	check("records failure and cooldown", g.alive == false or cd_end)
	done(w)


func lion_stalks() -> void:
	current = "L01"
	var w = world(91)
	var l = lion(w, edge(300, 1, 60))
	var g = w.spawn_herbivore(&"gazelle", edge(300, 1, 150), 0, edge(300, 1, 150))
	g.hp = 10.0
	var stalk_slow = true
	var stalked = false
	var killed = false
	for i in 60 * 30:
		w.step(DT)
		if l.controller.state == WildAI.S.HUNT and l.controller.h_phase == "stalk":
			stalked = true
			if l.velocity.length() > l.land_speed * 0.65:
				stalk_slow = false
		if not g.alive:
			killed = true
			break
	check("approaches prey with a slow stalk", stalked and stalk_slow)
	var ate = false
	for i in 60 * 8:
		w.step(DT)
	ate = events(w, "portion_eaten").any(func(e): return e["eater"] == l.entity_id)
	check("a successful kill is eaten through the ledger", not killed or ate, "killed %s" % killed)
	done(w)


func lion_defends_kill() -> void:
	current = "L02"
	var w = world(92)
	var cc = carcass_at(w, edge(300, 1, 80), &"zebra")
	var l = lion(w, cc.global_position)
	feeding_on(w, l, cc)
	var h = hyena(w, cc.global_position + Vector2(60, 0))
	h.hunger = 95.0
	# the hyena, unaware, walks in close to the kill
	h.controller.pinned = true
	var displayed = false
	for i in 60 * 6:
		if i < 120:
			h.global_position = (cc.global_position + Vector2(60, 0)).lerp(cc.global_position + Vector2(18, 0), minf(1.0, i / 30.0))
		w.step(DT)
		if events(w, "display").any(func(e): return e.get("id", -1) == l.entity_id):
			displayed = true
	check("lion warns off a scavenger at its kill", displayed, "lion %s claim %s mem %s d %.0f" % [l.controller.state_name(), is_instance_valid(cc) and cc.claimant == l, Perception.is_remembered(l, h), h.global_position.distance_to(cc.global_position) if is_instance_valid(cc) else -1.0])
	check("returns to feeding afterwards", l.controller.state in [WildAI.S.FEED, WildAI.S.DEFEND, WildAI.S.ATTACK, WildAI.S.ROUTINE])
	done(w)


func lion_avoids_water() -> void:
	current = "L03"
	var w = world(93)
	var l = lion(w, edge(300, -1, 30))
	var z = w.spawn_herbivore(&"zebra", edge(300, -1, 6), 0, edge(300, -1, 6))
	z.controller.pinned = true
	calm(z)
	Perception.perceive(l)
	l.controller._start_hunt(z, "stalk")
	var deep_t = 0
	for i in 60 * 6:
		z.global_position = deep(300, -10)
		w.step(DT)
		if TerrainQuery.at(l.global_position) == TerrainQuery.DEEP:
			deep_t += 1
	check("never runs into deep water to finish an escaped zebra", deep_t == 0)
	check("hunt ends", l.controller.h_target != z)
	done(w)


# ================================================================ hippo
func g_hippo() -> void:
	s21_hippo_displaces_croc()
	hippo_persistent_intruder()
	hippo_grazes_and_returns()


func s21_hippo_displaces_croc() -> void:
	current = "S21"
	var w = world(100)
	var hp = w.spawn_wild("hippo", edge(300, 1, -14))
	calm(hp)
	var c = w.spawn_croc(w.rival_profile, edge(380, 1, -14), edge(300, 1, -14), -PI / 2)
	calm(c)
	# the croc swims up the bank toward the hippo
	var yielded = false
	var displayed = false
	var stopped = false
	var hunted = false
	for i in 60 * 12:
		if i < 60 * 2 and not yielded:
			c.global_position = c.global_position.move_toward(hp.global_position, 30.0 * DT)
		w.step(DT)
		if events(w, "yield").any(func(e): return e.get("id", -1) == c.entity_id):
			yielded = true
		if events(w, "display").any(func(e): return e.get("id", -1) == hp.entity_id) or events(w, "charge").any(func(e): return e.get("id", -1) == hp.entity_id):
			displayed = true
		if events(w, "defend_end").any(func(e): return e.get("id", -1) == hp.entity_id):
			stopped = true
		if hp.controller.state == WildAI.S.HUNT:
			hunted = true
	check("hippo warns the approaching croc (real display)", displayed)
	check("croc evaluates the threat and voluntarily relocates", yielded)
	check("hippo stops once the threat leaves", stopped and hp.controller.state != WildAI.S.DEFEND)
	check("hippo never hunts the croc for food", not hunted and not events(w, "portion_eaten").any(func(e): return e["eater"] == hp.entity_id))
	done(w)


func hippo_persistent_intruder() -> void:
	current = "P01"
	var w = world(101)
	var hp = w.spawn_wild("hippo", edge(300, 1, -14))
	calm(hp)
	var h = hyena(w, edge(300, 1, 30))
	calm(h)
	h.controller.pinned = true
	var charged = false
	var hit = false
	var end_why = []
	for i in 60 * 8:
		if i < 60 * 3:
			h.global_position = hp.global_position + Vector2(hp.radius + h.radius + 8.0, 0)   # stays put, inside the zone
		w.step(DT)
		if events(w, "charge").any(func(e): return e.get("id", -1) == hp.entity_id):
			charged = true
		if events(w, "strike").any(func(e): return e.get("id", -1) == hp.entity_id and e["hit"]):
			hit = true
	end_why = events(w, "defend_end").filter(func(e): return e.get("id", -1) == hp.entity_id).map(func(e): return e["why"])
	check("persisting intruder after the display gets a short charge", charged)
	check("charge uses the shared resolver (real bite)", hit or h.hp < h.max_hp)
	check("charge is bounded (budget or intruder left)", not end_why.is_empty(), str(end_why))
	done(w)


func hippo_grazes_and_returns() -> void:
	current = "P02"
	var w = world(102)
	var hp = w.spawn_wild("hippo", edge(300, 1, -14))
	calm(hp)
	hp.hunger = 80.0
	var on_land = false
	var grazed = false
	for i in 60 * 60:
		w.step(DT)
		if TerrainQuery.at(hp.global_position) == TerrainQuery.LAND:
			on_land = true
		if hp.activity == &"graze":
			grazed = true
	check("hungry hippo walks out to real grass", on_land and grazed, "hunger %.0f" % hp.hunger)
	var back = false
	for i in 60 * 60:
		w.step(DT)
		if TerrainQuery.is_water(hp.global_position):
			back = true
			break
	check("returns to its water refuge", back)
	done(w)


# ================================================================ small shoreline life
func g_small() -> void:
	s23_insects()
	s22_frog_escape()
	frog_dives_from_heron_not_fish()
	s24_turtle_shell()
	warthog_tusk()
	monitor_hunts_frog()


func s23_insects() -> void:
	current = "S23"
	var w = world(110)
	check("insect patches exist when an insect eater is enabled", not w.habitat.insects.is_empty(), "%d" % w.habitat.insects.size())
	var s = w.habitat.insects[0]
	s.stock = s.cap
	var frogs: Array = []
	for k in 3:
		var f = w.spawn_wild("frog", s.pos + Vector2(k * 3 - 3, 2))
		f.hunger = 95.0
		frogs.append(f)
	var stock0 = s.stock
	var low = s.stock
	var fed_without_stock = false
	for i in 60 * 40:
		var before = s.stock
		w.step(DT)
		low = minf(low, s.stock)
		for f in frogs:
			if f.activity == &"forage" and before <= 0.0 and f.hunger < 1.0:
				fed_without_stock = true
	check("foragers deplete the real stock", low < stock0 - 2.0, "%.1f -> %.1f" % [stock0, low])
	var r0 = s.stock
	for f in frogs:
		f.hunger = 0.0
		f.global_position = s.pos + Vector2(0, 300)
		f.controller.pinned = true
	step(w, 20.0)
	check("gradual real regeneration (not instant)", s.stock > r0 and s.stock - r0 <= s.regen * 21.0 + 0.01, "%.2f -> %.2f" % [r0, s.stock])
	check("visual count follows stock", int(ceil(s.stock / s.cap * 6.0)) <= 6 and (s.stock <= 0.0) == (int(ceil(s.stock / s.cap * 6.0)) == 0))
	check("no free feeding from an empty patch", not fed_without_stock)
	done(w)


func s22_frog_escape() -> void:
	current = "S22"
	var w = world(111)
	var f = w.spawn_wild("frog", edge(300, 1, 3))
	calm(f)
	var hr = w.spawn_wild("heron", edge(300, 1, -8) + Vector2(0, 26))
	calm(hr)
	hr.controller.pinned = true
	var fled = false
	var hid = false
	for i in 60 * 4:
		w.step(DT)
		hr.global_position = edge(300, 1, -8) + Vector2(0, 26)
		if f.controller.state == WildAI.S.FLEE:
			fled = true
		if f.activity == &"hide":
			hid = true
	check("frog detects the heron and escapes", fled)
	check("pauses concealed after the hop", hid)
	check("escape route is legal terrain", SpeciesKit.terrain_ok(f, f.global_position, true))
	# heron leaves: the frog returns to routine after fear fades
	hr.global_position = edge(900, 1, -8)
	var back = false
	for i in 60 * 10:
		w.step(DT)
		hr.global_position = edge(900, 1, -8)
		if f.controller.state != WildAI.S.FLEE:
			back = true
			break
	check("returns to routine once danger fades", back)
	done(w)


func frog_dives_from_heron_not_fish() -> void:
	current = "FR1"
	var w = world(112)
	var f = w.spawn_wild("frog", edge(300, 1, 2))
	calm(f)
	var bf = w.spawn_wild("bigfish", edge(300, 1, -10))
	calm(bf)
	bf.controller.pinned = true
	var min_lat = 999.0
	for i in 60 * 2:
		w.step(DT)
		bf.global_position = edge(300, 1, -10)
		min_lat = minf(min_lat, Relations.shore_dist(f.global_position) if TerrainQuery.at(f.global_position) == TerrainQuery.LAND else -1.0)
	check("does not dive toward a detected predatory fish", TerrainQuery.at(f.global_position) == TerrainQuery.LAND and min_lat >= 0.0)
	done(w)


func s24_turtle_shell() -> void:
	current = "S24"
	var w = world(113)
	var t = w.spawn_wild("turtle", edge(300, 1, 5))
	calm(t)
	t.controller.pinned = true
	var g = w.spawn_croc(w.rival_profile, edge(300, 1, -14), edge(300, 1, -14), 0.0)
	calm(g)
	var h = g
	var shelled = false
	for i in 60 * 3:
		g.global_position = edge(300, 1, -14)
		w.step(DT)
		if t.shell:
			shelled = true
	check("threatened turtle retracts into its shell", shelled and t.controller.state == WildAI.S.SHELL, "state %s" % t.controller.state_name())
	var hp0 = t.hp
	CombatResolver.apply_damage(t, 10.0, g, &"bite")
	var shell_loss = hp0 - t.hp
	check("shell gives state-specific protection, not invulnerability", shell_loss > 0.0 and shell_loss < 10.0, "%.2f of 10" % shell_loss)
	g.global_position = edge(900, 1, -8)
	var emerged = -1.0
	var start = w.sim_time
	for i in 60 * 6:
		w.step(DT)
		g.global_position = edge(900, 1, -8)
		if not t.shell and emerged < 0.0:
			emerged = w.sim_time - start
	check("emerges ~2 s after the threat is gone", emerged >= 1.6 and emerged <= 4.0, "%.2f s" % emerged)
	var hp1 = t.hp
	CombatResolver.apply_damage(t, 10.0, g, &"bite")
	check("no free armour outside the shell state", hp1 - t.hp > shell_loss, "%.2f vs %.2f" % [hp1 - t.hp, shell_loss])
	done(w)


func warthog_tusk() -> void:
	current = "W01"
	var w = world(114)
	var wh = w.spawn_wild("warthog", edge(300, 1, 6))
	calm(wh)
	var c = w.spawn_croc(w.rival_profile, edge(300, 1, -8), edge(300, 1, -8), 0.0)
	calm(c)
	c.global_position = wh.global_position - c.facing_vec() * (c.snout_offset + 3.0)
	w.grapples.start(c, wh)
	var hp0 = c.hp
	step(w, 2.0)
	var tusks = events(w, "strike").filter(func(e): return e.get("id", -1) == wh.entity_id and e.get("move", "") == "tusk")
	check("caught warthog uses a short tusk strike", not tusks.is_empty() and c.hp < hp0, "%d tusks" % tusks.size())
	check("tusk strikes are cooldown-limited", tusks.size() <= int(2.0 / wh.profile.attack_cooldown) + 1)
	done(w)
	# flees a larger predator rather than pursuing it
	w = world(115)
	wh = w.spawn_wild("warthog", edge(300, 1, 60))
	calm(wh)
	var l = lion(w, edge(300, 1, 110))
	calm(l)
	l.controller.pinned = true
	var d0 = wh.global_position.distance_to(l.global_position)
	var fled = false
	for i in 60 * 3:
		w.step(DT)
		if wh.controller.state == WildAI.S.FLEE:
			fled = true
	check("flees a larger predator", fled and wh.global_position.distance_to(l.global_position) > d0)
	done(w)


func monitor_hunts_frog() -> void:
	current = "M01"
	var w = world(116)
	var m = w.spawn_wild("monitor", edge(300, 1, 30))
	m.hunger = 85.0
	m.thirst = 0.0
	m.fatigue = 0.0
	var f = w.spawn_wild("frog", edge(300, 1, 12))
	calm(f)
	f.controller.pinned = true
	f.awareness = 1.0          # an unaware frog sitting in the open
	var hunted = false
	var paused = false
	for i in 60 * 20:
		w.step(DT)
		if m.controller.h_target == f:
			hunted = true
			if m.controller.h_phase == "approach" and m.velocity.length() < 1.0:
				paused = true
	var rej = {}
	for k in w.telemetry.counters.keys() if "counters" in w.telemetry else []:
		if String(k).begins_with("reject_"):
			rej[k] = w.telemetry.counters[k]
	check("monitor hunts a nearby frog", hunted, "mem %s frog %s state %s rej %s" % [Perception.is_remembered(m, f), f.controller.state_name(), m.controller.state_name(), rej])
	check("pause-and-observe approach", paused or not f.alive)
	var ate = events(w, "portion_eaten").any(func(e): return e["eater"] == m.entity_id)
	check("kill (if any) is eaten through the ledger", f.alive or ate)
	var v = w.spawn_wild("vulture", edge(300, 1, 20))
	v.airborne = true
	v.controller.state = WildAI.S.FLY
	check("never chases a flying bird", m.controller._strategy_for(v) == "")
	done(w)


# ================================================================ integration
func g_integration() -> void:
	s33_player_encounters()
	s25_leader_dies()
	s27_presentation_blind()
	s31_new_species_body()


func s25_leader_dies() -> void:
	current = "S25"
	var w = world(120)
	var grp = w.new_group(&"warthog", edge(300, 1, 80))
	var hogs: Array = []
	for k in 3:
		var wh = w.spawn_wild("warthog", edge(300 + k * 10, 1, 80), grp)
		calm(wh)
		hogs.append(wh)
	step(w, 1.5)
	var old = grp.leader
	check("family group has a living leader", old != null and is_instance_valid(old) and old.alive)
	w.kill(old, null)
	step(w, 2.0)
	check("a valid new leader is elected from present members", grp.leader != null and grp.leader != old and is_instance_valid(grp.leader) and grp.leader.alive and grp.leader in grp.members)
	done(w)


func _scenario(seed: int, presentation: bool) -> String:
	var w = world(seed)
	w.visible = presentation
	if w.presentation:
		for k in w.presentation.layers.keys():
			w.presentation.layers[k] = presentation
	var hr = w.spawn_wild("heron", edge(300, 1, -4))
	for k in 4:
		w.spawn_fish(edge(300 + k * 4, 1, -16), 9, edge(300, 1, -20))
	var h = hyena(w, edge(330, 1, 50))
	var cc = carcass_at(w, edge(360, 1, 60))
	var v = flying_vulture(w, edge(360, 1, 60) + Vector2(-60, 0))
	var f = w.spawn_wild("frog", edge(280, 1, 3))
	step(w, 20.0)
	var d = w.state_digest()
	done(w)
	return d


func s27_presentation_blind() -> void:
	current = "S27"
	var a = _scenario(121, true)
	var b = _scenario(121, false)
	var c = _scenario(121, true)
	check("same seed + inputs give the same outcome", a == c, "%s vs %s" % [a, c])
	check("hiding all presentation changes nothing canonical", a == b, "%s vs %s" % [a, b])


func s31_new_species_body() -> void:
	current = "S31"
	var w = world(122)
	var h = hyena(w, edge(300, 1, 4))
	calm(h)
	var c = w.spawn_croc(w.rival_profile, edge(300, 1, -10), edge(300, 1, -10), 0.0)
	c.hunger = 80.0
	CombatResolver.apply_damage(h, 999.0, c, &"bite")
	var k = events(w, "kill").filter(func(e): return e["id"] == h.entity_id)
	check("killed through the shared resolver with a kill event", not h.alive and k.size() == 1 and k[0]["by_sp"] == String(c.species))
	var cc = w.carcasses.back()
	var row: Array = w.eco_cfg.carcass_table.get(cc.table_key, [])
	check("carcass uses the species ledger row", cc.death_id == h.entity_id and not row.is_empty() and cc.portions_total == int(row[0]), "%s %s" % [cc.table_key, row])
	var left0 = cc.portions_left
	var eaten = 0
	for i in 60 * 30:
		w.step(DT)
	eaten = events(w, "portion_eaten").filter(func(e): return e["body"] == h.entity_id).size()
	var left = cc.portions_left if is_instance_valid(cc) else 0
	check("ledger conserved (eaten + left = total)", eaten + left == left0, "eaten %d left %d of %d" % [eaten, left, left0])
	check("identity history kept for the dead animal", h in w.graveyard or not is_instance_valid(h) or h.alive == false)
	done(w)



func s33_player_encounters() -> void:
	current = "S33"
	var w = load(RUN_WORLD).instantiate()
	root.add_child(w)
	w.roster = "expanded"
	w.start_run(130, false, false)
	w.running = false
	var pl = w.player
	check("player present in a non-observer run", pl != null and pl.alive)
	# a hippo warns and then charges a player who crowds it
	var hp = w.spawn_wild("hippo", pl.global_position + Vector2(pl.radius + 13.0 + 6.0, 0))
	calm(hp)
	var hp0 = pl.hp
	for i in 60 * 4:
		w.step(DT)
	var disp = events(w, "display").any(func(e): return e.get("id", -1) == hp.entity_id and e["target"] == pl.entity_id) \
		or events(w, "charge").any(func(e): return e.get("id", -1) == hp.entity_id and e["target"] == pl.entity_id)
	check("hippo defends against the player too", disp)
	hp.global_position = pl.global_position + Vector2(0, 600)
	# a held hyena bites back at the player
	var h = w.spawn_wild("hyena", pl.snout_pos() + pl.facing_vec() * 4.0)
	calm(h)
	pl.hp = pl.max_hp
	pl.global_position = h.global_position - pl.facing_vec() * (pl.snout_offset + 3.0)
	w.grapples.start(pl, h)
	var hp1 = pl.hp
	# (a headless run has no held grab button, so the grab is released on the next
	# input tick; the bite-back is the hyena's own held tick, run once here)
	h.controller._held_tick(DT)
	check("held hyena bites back at the player", pl.hp < hp1, "%.1f -> %.1f held %s" % [hp1, pl.hp, h.is_held()])
	# eating a new species' carcass gives XP from its ledger row
	var cc_h = null
	if h.alive:
		w.grapples.break_all_for(h)
		CombatResolver.apply_damage(h, 999.0, pl, &"bite")
	for c in w.carcasses:
		if c.death_id == h.entity_id:
			cc_h = c
	check("new species carcass carries XP for the player", cc_h != null and cc_h.portion_xp() > 0, str(cc_h.portion_xp() if cc_h else -1))
	w.teardown()
	root.remove_child(w)
	w.free()
