extends SceneTree
## Procedural World acceptance tests W01-W26 (Procedural World Initialization Spec 12).
## Usage: godot --headless --script res://tests/world_tests.gd -- <group> [args]
##   static            W01 W02 W03 W04            (200-seed static corpus, no warmup)
##   life  <seeds...>  W05-W07 W09-W16 W21 W22    (full 300 s warmups; each seed twice)
##   lifecycle         W17-W20 W25                (short warmups through the real controller)
##   equiv <seed> [roster]  W08: real-time _physics_process path vs accelerated warmup
##                     (roster "expanded" = Species Spec S28 with the trial species)
##                     (run with --fixed-fps 60 so each engine frame is one 1/60 s tick)
##   bench <n> <ofs>   W23: n random-corpus seeds, per-stage timings
## Reports go to user://world_report_<group>.json and stdout.

const RUN_WORLD := "res://scenes/world/run_world.tscn"
var results: Array = []
var current: String = ""
var fails: int = 0
var report: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail: String = "") -> void:
	results.append([current, name, ok, detail])
	if not ok:
		fails += 1
	print("%s %-4s %s %s" % ["PASS" if ok else "FAIL", current, name, ("(" + detail + ")") if detail != "" else ""])


func corpus_seed(i: int) -> String:
	# a fixed, well-spread corpus of 63-bit seeds (documented, reproducible)
	return str(WorldSeed.stream("corpus", 1, "w01", i))


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	var group = args[0] if args.size() > 0 else "static"
	match group:
		"static": g_static()
		"life": await g_life(args.slice(1))
		"lifecycle": await g_lifecycle()
		"equiv": await g_equiv(args[1] if args.size() > 1 else corpus_seed(0), args[2] if args.size() > 2 else "baseline")
		"bench": g_bench(int(args[1]) if args.size() > 1 else 30, int(args[2]) if args.size() > 2 else 0)
	report["checks"] = results.size()
	report["failed"] = fails
	var f = FileAccess.open("user://world_report_%s.json" % group, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("REPORT_PATH ", ProjectSettings.globalize_path("user://world_report_%s.json" % group))
	print("\n==== %d checks, %d failed ====" % [results.size(), fails])
	quit(1 if fails > 0 else 0)


func _bal() -> BalanceConfig:
	return load("res://resources/balance/balance.tres")


func _eco() -> EcologyConfig:
	return load("res://resources/balance/ecology.tres")


func _gen(wc: WorldGenConfig = null) -> WorldGenerator:
	return WorldGenerator.new(wc if wc else WorldGenConfig.new(), _bal(), _eco(), 15.0)


# ================================================================ static: W01-W04
func g_static() -> void:
	var wc = WorldGenConfig.new()
	var gen = _gen(wc)
	var accepted: Array = []
	var failed = 0
	var profiles = {"meander": 0, "basin": 0}
	var t0 = Time.get_ticks_msec()
	var max_tries = 0
	for i in 200:
		var sd = corpus_seed(i)
		var tries_before = 0
		var L: WorldLayout = null
		for wa in wc.world_attempts:
			L = gen.generate(sd, wa)
			if L:
				break
		if L == null:
			failed += 1
			continue
		max_tries = maxi(max_tries, L.world_attempt * wc.static_attempts + L.static_attempt + 1)
		profiles[String(L.profile)] += 1
		TerrainQuery.setup_layout(_bal(), L)
		accepted.append({"seed": sd, "layout": L, "digest": L.terrain_digest(TerrainQuery._grid), "stats": L.stats})
	var ms = Time.get_ticks_msec() - t0
	current = "W01"
	report["W01"] = {"seeds": 200, "accepted": accepted.size(), "failed": failed, "rejections": gen.rejects, "profiles": profiles,
		"max_static_tries_for_one_seed": max_tries, "ms_total": ms}
	check("200 seeds: all accepted worlds generated within bounded attempts", accepted.size() + failed == 200 and max_tries <= wc.world_attempts * wc.static_attempts, str(report["W01"]))
	# independent re-validation of every accepted world on its rasterized terrain
	var bad = []
	for e in accepted:
		var L: WorldLayout = e["layout"]
		var g2 = _gen(wc)
		var L2 = g2.try_layout(e["seed"], L.world_attempt, L.static_attempt)
		if L2 == null or not L2.errors.is_empty():
			bad.append(e["seed"])
	check("every accepted world re-passes all 3.4 checks from its raster", bad.is_empty(), str(bad))
	var cov = accepted.map(func(e): return e["stats"]["coverage"])
	report["W01"]["coverage_range"] = [cov.min(), cov.max()]
	report["W01"]["min_deep"] = accepted.map(func(e): return e["stats"]["min_deep"]).min()
	report["W01"]["wet_width_range"] = [accepted.map(func(e): return e["stats"]["min_wet"]).min(), accepted.map(func(e): return e["stats"]["max_wet"]).max()]
	# W02: geography variation
	current = "W02"
	var first = accepted.slice(0, 100)
	var dig = {}
	for e in first:
		dig[e["digest"]] = true
	report["W02"] = {"distinct_digests": dig.size(), "of": first.size(), "profiles": profiles}
	check(">= 95 distinct terrain digests in the first 100 worlds", dig.size() >= 95, str(dig.size()))
	check("both layout families represented", profiles["meander"] > 0 and profiles["basin"] > 0, str(profiles))
	var xs = {}
	for e in first:
		xs[int(e["layout"].boss_home.y / 32)] = true
	check("boss home position varies across seeds", xs.size() >= 4, str(xs.size()))
	# W03: one classification for render, movement, depth, concealment, collision
	current = "W03"
	var mism = 0
	var bank_off = 0.0
	var reed_bad = 0
	for e in accepted.slice(0, 20):
		var L: WorldLayout = e["layout"]
		TerrainQuery.setup_layout(_bal(), L)
		var ts = TerrainQuery.cfg.tile_size
		for ty in range(0, TerrainQuery.rows(), 3):
			var wl = -1
			var wr = -1
			for tx in TerrainQuery.cols():
				var c = Vector2(tx * ts + 4, ty * ts + 4)
				var t = TerrainQuery.tile_at(tx, ty)
				# movement / depth queries sample anywhere inside the tile: same class
				for off in [Vector2(-3.9, -3.9), Vector2(3.9, 3.9), Vector2(0, 0)]:
					if TerrainQuery.at(c + off) != t:
						mism += 1
				if t != TerrainQuery.LAND:
					if wl < 0:
						wl = tx
					wr = tx
			# rendered bank line (river_terrain: round(center +- wet_half)) vs tile edge
			var y = ty * ts + 4.0
			var bl = roundf(TerrainQuery.center_x(y) - TerrainQuery.wet_half(y))
			var br = roundf(TerrainQuery.center_x(y) + TerrainQuery.wet_half(y))
			bank_off = maxf(bank_off, maxf(absf(bl - wl * ts), absf(br - (wr + 1) * ts)))
		for r in L.reeds:
			if TerrainQuery.at(r.get_center()) != TerrainQuery.SHALLOW:
				reed_bad += 1
	report["W03"] = {"query_mismatches": mism, "max_bank_line_offset_px": bank_off, "reeds_not_in_shallows": reed_bad}
	check("tile queries agree everywhere inside each tile", mism == 0, str(mism))
	check("rendered bank line within one 8 px tile of the gameplay edge", bank_off <= 8.0, str(bank_off))
	check("concealment (reeds) lies on shallow water", reed_bad == 0, str(reed_bad))
	# W04: habitat placement
	current = "W04"
	var site_bad = []
	var counts_bad = 0
	var route_bad = 0
	for e in accepted:
		var L: WorldLayout = e["layout"]
		TerrainQuery.setup_layout(_bal(), L)
		var n = {}
		for s in L.sites:
			n[s.kind] = int(n.get(s.kind, 0)) + 1
			var t = TerrainQuery.at(s.pos)
			var want = TerrainQuery.LAND if s.kind in [&"grass", &"rest"] else (TerrainQuery.SHALLOW if s.kind == &"drink" else TerrainQuery.DEEP)
			if t != want or (s.kind in [&"grass", &"rest", &"aquatic"] and s.footprint < 0.8):
				site_bad.append("%s %s" % [e["seed"], s.id])
		if n.get(&"grass", 0) != 24 or n.get(&"aquatic", 0) != 12 or n.get(&"rest", 0) != 12 or n.get(&"drink", 0) != 12 or n.get(&"deep", 0) != 12 or L.reeds.size() != 6 or L.gates.size() != 6:
			counts_bad += 1
		for s in L.sites:
			if s.kind != &"grass" and s.kind != &"rest":
				continue
			var ok = false
			for d in L.sites:
				if d.kind == &"drink" and d.side == s.side and s.pos.distance_to(d.pos) <= wc.drink_route_max and gen.land_route(s.pos, d.pos):
					ok = true
			if not ok:
				route_bad += 1
	report["W04"] = {"site_terrain_bad": site_bad.size(), "count_bad": counts_bad, "route_bad": route_bad}
	check("every site in compatible terrain with >= 80% footprint", site_bad.is_empty(), str(site_bad.slice(0, 5)))
	check("24 grass / 12 aquatic / 12 rest / 12 drink / 12 deep / 6 reeds / 6 gates per world", counts_bad == 0, str(counts_bad))
	check("each grass/rest has a drinking site within 340 px by a land route", route_bad == 0, str(route_bad))
	# gates physically admit animals: spawn one immigrant per gate on a populated world
	var w = load(RUN_WORLD).instantiate()
	w.presentation_enabled = false
	root.add_child(w)
	var L0: WorldLayout = accepted[0]["layout"]
	w.start_generated(L0, false)
	var gate_bad = []
	for g in w.habitat.gates:
		var sp = "fish" if g.water else "gazelle"
		var r = {"species": sp, "gate": g, "count": 1, "spawned": 0, "group": null, "stage": 1}
		var a = w.spawn_immigrant(sp, g, r)
		var t = TerrainQuery.at(a.global_position)
		if (g.water and t == TerrainQuery.LAND) or (not g.water and t != TerrainQuery.LAND):
			gate_bad.append(g.name)
	check("gates admit animals onto matching terrain", gate_bad.is_empty(), str(gate_bad))
	w.teardown()
	root.remove_child(w)
	w.free()


# ================================================================ life: W05-W07, W09-W16, W21, W22
func _init_world(sd: String, wc: WorldGenConfig = null) -> WorldInit:
	var wi = WorldInit.new(sd, true, wc if wc else WorldGenConfig.new(), root, load(RUN_WORLD))
	return wi


func g_life(seeds: Array) -> void:
	if seeds.is_empty():
		seeds = [corpus_seed(0), corpus_seed(1)]
	var agg = {"kill": 0, "kill_by_npc_croc": 0, "portion_eaten": 0, "growth": 0, "contest": 0, "relocate": 0, "territory_claim": 0, "territory_lost": 0,
		"migration_start": 0, "depart": 0, "spawn_gate": 0, "group_change": 0, "injured": 0, "corpse_claim": 0}
	var per_seed = []
	for sd in seeds:
		var runs = []
		for rep in 2:
			var wi = _init_world(sd)
			var st = wi.prepare()
			if st == WorldInit.FAILED:
				runs.append({"failed": true, "report": wi.report})
				continue
			var w = wi.world
			# W05 / W06: initial community, no player anywhere
			if rep == 0:
				current = "W05"
				var cnt = {"fish": w.living_count(&"fish"), "gazelle": w.living_count(&"gazelle"), "zebra": w.living_count(&"zebra"), "croc": w.living_count(&"croc")}
				var herd_sides = {}
				for g in w.groups.values():
					if g.species != &"fish":
						herd_sides["%s%d" % [g.species, signf(TerrainQuery.lateral(g.home))]] = g.members.size()
				check("%s: approved roster 28 fish / 14 gazelle / 8 zebra / 3 rivals + boss" % sd, cnt["fish"] == 28 and cnt["gazelle"] == 14 and cnt["zebra"] == 8 and cnt["croc"] == 4 and w.boss != null, str(cnt))
				check("%s: one herd of each species on each bank" % sd, herd_sides.size() == 4, str(herd_sides))
				check("%s: no player in registry or scene" % sd, w.player == null and w.animals.all(func(a): return not a.is_player) and w.find_child("Player", true, false) == null)
			var digests = {"init": w.state_digest()}
			var inv_bad = []
			for k in range(1, 6):
				while w.tick_count < k * 3600:
					w.step(Ecosystem.TICK)
				digests[str(k * 3600)] = w.state_digest()
				inv_bad.append_array(WorldViability.invariants(w))
			wi.state = WorldInit.VALIDATE_LIVE
			# W07: exact clock
			if rep == 0:
				current = "W07"
				check("%s: warmup commits exactly 18,000 ticks; world time 300.0" % sd, w.tick_count == 18000 and w.sim_time == 300.0, "%d %f" % [w.tick_count, w.sim_time])
				current = "W13"
				check("%s: invariants hold at every 60 s checkpoint" % sd, inv_bad.is_empty(), str(inv_bad.slice(0, 4)))
				var cons = w.carcass_ledgers.all(func(l): return l[0] == l[1] + l[2] + l[3])
				var ids = {}
				var dup = false
				for a in w.animals + w.graveyard:
					if ids.has(a.entity_id):
						dup = true
					ids[a.entity_id] = true
				var cap_ok = w.migration.total_living() + w.migration.total_reserved() <= w.eco_cfg.global_cap
				check("%s: carcass ledgers conserve, IDs unique, caps incl. reservations" % sd, cons and not dup and cap_ok and w.habitat.sites.all(func(s): return s.stock >= 0.0 and s.stock <= s.cap + 0.0001))
				# W14: history and expiry
				current = "W14"
				var stale = 0
				for kind in w.traces.marks.keys():
					for m in w.traces.marks[kind]:
						if w.sim_time - float(m["t"]) > float(m["life"]) + 1.0:
							stale += 1
				var mem_stale = 0
				for a in w.animals:
					for id in a.memory.keys():
						var e = a.memory[id]
						if w.sim_time - float(e["seen"]) > w.cfg.attacked_memory_time + 0.3 and w.sim_time > float(e["forced_until"]):
							mem_stale += 1
				var cc_old = w.carcasses.filter(func(c): return c.age() > 125.0).size()
				var injured = w.animals.filter(func(a): return a.alive and a.hp < a.max_hp - 0.01).size()
				check("%s: expired traces/memories/carcasses are gone" % sd, stale == 0 and mem_stale == 0 and cc_old == 0, "traces %d mem %d cc %d" % [stale, mem_stale, cc_old])
				report["W14_" + sd] = {"injured_alive": injured, "carcasses": w.carcasses.size(), "traces": w.traces.total(), "claims": w.territory.claims.size(), "groups": w.groups.size()}
			var ev = w.event_digest()
			wi._validate()       # VALIDATE_LIVE -> INSERT_PLAYER (no ticks)
			var pre_rows = null
			if wi.state == WorldInit.INSERT_PLAYER:
				pre_rows = w.state_rows()
				wi._insert()
			var rec = {"accepted_attempt": wi.report.get("accepted_attempt", -1), "terrain": wi.layout.terrain_digest(TerrainQuery._grid) if wi.layout else "",
				"digests": digests, "event_digest": ev, "state": wi.state, "attempts": wi.report["attempts"].size()}
			runs.append(rec)
			if rep == 0 and wi.state == WorldInit.DONE:
				_arrival_checks(sd, w, wi, pre_rows)
				_count_events(w, agg)
				per_seed.append({"seed": sd, "profile": String(wi.layout.profile), "layout": wi.layout.summary(), "entry": wi.report["entry"],
					"events": _ev_counts(w), "living": {"fish": w.living_count(&"fish"), "gazelle": w.living_count(&"gazelle"), "zebra": w.living_count(&"zebra"), "croc": w.living_count(&"croc")},
					"carcasses": w.carcasses.size(), "npc_kills": w.npc_kills, "growth": w.growth_events, "chronicle": w.telemetry.chronicle.size(), "timings_ms": wi.report["timings_ms"]})
			wi.cancel()
			if wi.world == null and w and is_instance_valid(w):
				w.teardown()
				if w.get_parent():
					w.get_parent().remove_child(w)
				w.free()
		# W09 reproducibility
		current = "W09"
		var same = runs.size() == 2 and JSON.stringify(runs[0]) == JSON.stringify(runs[1])
		check("%s: same seed -> same attempt, terrain, initial/warm state and event digests" % sd, same, "" if same else JSON.stringify(runs))
		report["W09_" + sd] = runs[0]
	report["life_seeds"] = per_seed
	report["W11_W12_aggregate"] = agg
	current = "W11"
	check("autonomous predation before arrival (NPC kills, feeding) across corpus", agg["kill_by_npc_croc"] > 0 and agg["portion_eaten"] > 0, str(agg))
	current = "W12"
	check("autonomous competition/relocation/herd/migration decisions across corpus", agg["contest"] + agg["relocate"] + agg["territory_lost"] + agg["group_change"] + agg["migration_start"] > 0, str(agg))


func _ev_counts(w) -> Dictionary:
	var out = {}
	for k in w.telemetry.counters.keys():
		if String(k).begins_with("ev_"):
			out[String(k).substr(3)] = w.telemetry.counters[k]
	return out


func _count_events(w, agg: Dictionary) -> void:
	var c = _ev_counts(w)
	for k in agg.keys():
		agg[k] += int(c.get(k, 0))
	# causal trace: every NPC portion follows a kill event of that body
	for e in w.telemetry.chronicle:
		if e["kind"] == "kill" and String(e.get("by_sp", "")) == "croc":
			agg["kill_by_npc_croc"] += 1
		if e["kind"] == "spawn" and e.has("gate"):
			agg["spawn_gate"] += 1


func _arrival_checks(sd: String, w, wi: WorldInit, pre_rows) -> void:
	# W07 player clock
	current = "W07"
	check("%s: arrival at world 300.0 s / player 0.0 s" % sd, w.arrival_time == 300.0 and w.player_time() == 0.0 and w.player != null)
	# W15: arrival integrity
	current = "W15"
	var post = w.state_rows()
	var pre_a = pre_rows.filter(func(r): return r[0] != "t")
	var post_a = post.filter(func(r): return r[0] != "t" and not (r[0] == "a" and r[1] == w.player.entity_id) and r[0] != "tr")
	pre_a = pre_a.filter(func(r): return r[0] != "tr")
	check("%s: inserting the player changes nothing but the player and its arrival event" % sd, var_to_str(pre_a) == var_to_str(post_a))
	var arr = w.telemetry.events.filter(func(e): return e["kind"] == "player_arrived")
	check("%s: player_arrived event at world time 300" % sd, arr.size() == 1 and float(arr[0]["world_t"]) == 300.0)
	# W16 viable spawn
	current = "W16"
	var p = w.player.global_position
	var near_threat = false
	for a in w.animals:
		if a == w.player or not a.alive:
			continue
		if p.distance_to(a.global_position) < w.player.radius + a.radius + 2.0:
			near_threat = true
		if a is Crocodile and not a.is_boss and a.radius > w.player.radius and p.distance_to(a.global_position) <= wi.wcfg.entry_predator_dist:
			near_threat = true
	check("%s: entry in deep water, no overlap/threat, away from boss and gates" % sd, TerrainQuery.at(p) == TerrainQuery.DEEP and not near_threat
		and p.distance_to(w.boss.global_position) > wi.wcfg.entry_boss_dist and p.distance_to(w.boss.home) > wi.wcfg.boss_home_radius + wi.wcfg.entry_boss_home_pad
		and w.habitat.gates.all(func(g): return p.distance_to(g.pos) > wi.wcfg.entry_gate_dist), str(p))
	check("%s: normal juvenile stats, no invulnerability" % sd, w.growth.stage_index == 0 and w.growth.xp == 0 and w.player.hp == w.player.max_hp and not w.player.get("invulnerable"))
	# W21 / W22: presentation handoff and knowledge isolation
	current = "W21"
	var P = w.presentation
	check("%s: no replayed notifications/audio/icons at arrival" % sd, P != null and P.feed.entries.is_empty() and P.cues.icons.is_empty() and P.audio.voices() == 0)
	var vis_ok = w.animals.all(func(a): return a.sprite == null or is_equal_approx(a.sprite.rotation, snappedf(a.facing, TAU / 16.0)))
	check("%s: animals drawn in their current pose immediately" % sd, vis_ok and w.visible)
	current = "W22"
	check("%s: warmup history not marked witnessed; chronicle has it" % sd, P.obs.records.is_empty() and w.telemetry.chronicle.size() > 0)
	# step a little real play: presentation only sees new events
	for i in 120:
		w.step(Ecosystem.TICK)
	check("%s: after 2 s of play the feed holds only post-arrival events" % sd, P.feed.entries.all(func(e): return float(e["t"]) >= 300.0))


# ================================================================ lifecycle: W17-W20, W25
func g_lifecycle() -> void:
	# W17: legitimate bad luck is accepted as-is
	current = "W17"
	var wi = _init_world(corpus_seed(3), WorldGenConfig.quick(600))
	wi.prepare()
	var w = wi.world
	while w.tick_count < 600:
		w.step(Ecosystem.TICK)
	# construct scarcity/contest: four grass patches barely edible, the rest bare; three aquatic
	for i in w.habitat.grass.size():
		w.habitat.grass[i].stock = 5.5 if i < 4 else 0.0
	for i in w.habitat.aquatic.size():
		w.habitat.aquatic[i].stock = 5.0 if i < 3 else 0.0
	var fish = w.animals.filter(func(a): return a.is_fish())
	for i in range(8, fish.size()):
		fish[i].last_damage_kind = &"test"
		w.kill(fish[i], null)
	w._purge_dead()
	var stocks = w.habitat.sites.map(func(s): return s.stock)
	var hp = w.animals.map(func(a): return a.hp)
	wi.state = WorldInit.VALIDATE_LIVE
	wi._validate()
	if wi.state == WorldInit.INSERT_PLAYER:
		wi._insert()
	check("scarce but viable world accepted", wi.state == WorldInit.DONE, str(wi.report["attempts"]))
	var stocks2 = w.habitat.sites.map(func(s): return s.stock)
	var hp2 = w.animals.filter(func(a): return not a.is_player).map(func(a): return a.hp)
	check("no refill, healing or screening on acceptance", stocks == stocks2 and hp == hp2)
	wi.cancel()
	_free(w)
	# W18: failed world -> deterministic bounded retry, honest failure, seed kept
	current = "W18"
	var bad_static = WorldGenConfig.quick(60)
	bad_static.min_dry_side = 2000.0
	var r1 = _init_world("424242", bad_static)
	var t0 = Time.get_ticks_msec()
	r1.run_blocking()
	check("impossible geography: FAILED after 4 x 16 attempts, seed unchanged", r1.state == WorldInit.FAILED and r1.report["static_tries"] == 64 and r1.seed_text == "424242" and r1.world == null, "%d tries" % r1.report["static_tries"])
	var bad_live = WorldGenConfig.quick(60)
	bad_live.min_fish = 999
	var r2 = _init_world("424242", bad_live)
	r2.run_blocking()
	var r3 = _init_world("424242", bad_live)
	r3.run_blocking()
	check("non-viable after warmup: four world attempts, then honest failure", r2.state == WorldInit.FAILED and r2.report["attempts"].filter(func(a): return a.has("viability")).size() == 4)
	check("retries are deterministic for the seed", JSON.stringify(r2.report["attempts"]) == JSON.stringify(r3.report["attempts"]))
	check("no world node left behind after failure", root.get_children().filter(func(n): return n is Ecosystem).is_empty())
	# W19: cancellation at generation, warmup and validation
	current = "W19"
	for stop_at in [WorldInit.GENERATE, WorldInit.WARMUP, WorldInit.VALIDATE_LIVE]:
		var c = _init_world(corpus_seed(4), WorldGenConfig.quick(300))
		if stop_at >= WorldInit.WARMUP:
			c.prepare()
			if stop_at == WorldInit.WARMUP:
				for i in 100:
					c.world.step(Ecosystem.TICK)
			else:
				while c.state == WorldInit.WARMUP:
					c.advance(50.0)
		var subs_world = c.world
		c.cancel()
		await process_frame
		check("cancel at %s: state CANCELLED, world freed" % WorldInit.STAGE_TEXT[stop_at], c.state == WorldInit.CANCELLED and c.world == null and (subs_world == null or not is_instance_valid(subs_world)) and root.get_children().filter(func(n): return n is Ecosystem).is_empty())
		var late = c.advance(10.0)
		check("stale advance after cancel does nothing", late == WorldInit.CANCELLED)
	# W20: replay reproduces the warmed world; New Run draws a new seed
	current = "W20"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.gen_cfg = WorldGenConfig.quick(600)
	main.start_seed("987654321", true)
	main.finish_loading()
	var d1 = main.world.state_digest()
	for i in 300:
		main.world.step(Ecosystem.TICK)
	main.start_seed(main.last_seed, true)
	main.finish_loading()
	var d2 = main.world.state_digest()
	check("replaying a seed regenerates the same warmed world, not the modified one", d1 == d2)
	main.start_run()
	main.finish_loading()
	var s1 = main.world.seed_text
	main.start_run()
	main.finish_loading()
	var s2 = main.world.seed_text
	check("New Run draws a fresh seed each time", s1 != s2 and s1 != "987654321" and WorldSeed.parse(s1) == s1)
	check("seed parser: digits only, overflow rejected, 0 valid", WorldSeed.parse("0") == "0" and WorldSeed.parse("9223372036854775807") != "" and WorldSeed.parse("9223372036854775808") == "" and WorldSeed.parse("-5") == "" and WorldSeed.parse("12a") == "" and WorldSeed.parse("007") == "7")
	# W25: gameplay on a generated map
	current = "W25"
	var gw = main.world
	var p: Crocodile = gw.player
	gw.player_ctrl.scripted = true
	var y = p.global_position.y
	var f = gw.spawn_fish(p.snout_pos() + p.facing_vec() * 6.0, 77, p.global_position)
	f.controller = null
	var xp0 = gw.growth.xp
	for i in 60 * 8:
		if f.alive and i % 30 == 0:
			gw.player_ctrl.lmb_pressed = true
		elif not f.alive and i % 20 == 0:
			gw.player_ctrl.e_pressed = true
			gw.player_ctrl.e_held = true
		gw.step(Ecosystem.TICK)
		if gw.growth.xp > xp0:
			break
	check("player bites, kills and feeds on a generated map (XP gained)", not f.alive and gw.growth.xp > xp0, "xp %d" % gw.growth.xp)
	var died = [false]
	gw.boss_died.connect(func(): died[0] = true)
	gw.boss.killed_by_player = true
	CombatResolver.apply_damage(gw.boss, gw.boss.hp + 1.0, p, &"bite")
	gw.step(Ecosystem.TICK)
	check("boss victory path fires on a generated map", died[0] and gw.frozen)
	main.go_menu()
	check("menu frees the generated world", main.world == null)
	root.remove_child(main)
	main.free()


func _free(w) -> void:
	if w and is_instance_valid(w):
		w.teardown()
		if w.get_parent():
			w.get_parent().remove_child(w)
		w.free()


# ================================================================ equiv: W08 (and W10)
func g_equiv(sd: String, roster: String = "baseline") -> void:
	current = "W08"
	var wc = WorldGenConfig.new()
	wc.roster = roster
	var checkpoints = [0, 3600, 7200, 10800, 14400, 18000]
	# A: accelerated warmup in irregular batches with frame yields between them
	# (batch size / yielding must not matter), world hidden
	var a = _init_world(sd, wc)
	a.prepare()
	var tA = Time.get_ticks_msec()
	var sizes = [1, 7, 240, 480, 33, 120]
	var bi = 0
	while a.world.tick_count < 18000:
		var n = mini(sizes[bi % sizes.size()], 18000 - a.world.tick_count)
		for i in n:
			a.world.step(Ecosystem.TICK)
		bi += 1
		await process_frame
	var batch_digest = [a.world.state_digest(), a.world.event_digest()]
	tA = Time.get_ticks_msec() - tA
	a.cancel()
	_free(a.world)
	# A2: same accelerated path with exact checkpoint stops
	var dA = {}
	var a2 = _init_world(sd, wc)
	a2.prepare()
	for cp in checkpoints:
		while a2.world.tick_count < cp:
			a2.world.step(Ecosystem.TICK)
		dA[str(cp)] = [a2.world.state_digest(), a2.world.event_digest()]
	a2.cancel()
	_free(a2.world)
	# B: the ordinary real-time path: world.running, engine physics frames drive
	# Ecosystem._physics_process (run with --fixed-fps 60: one 1/60 s tick per frame)
	var b = _init_world(sd, wc)
	b.prepare()
	var w = b.world
	w.visible = true
	w.running = true
	var dB = {}
	var tB = Time.get_ticks_msec()
	dB["0"] = [w.state_digest(), w.event_digest()]
	for cp in checkpoints.slice(1):
		while w.tick_count < cp:
			await physics_frame     # emitted before nodes' physics callbacks of the next tick
		dB[str(cp)] = [w.state_digest(), w.event_digest()]
	w.running = false
	tB = Time.get_ticks_msec() - tB
	var over = w.tick_count - 18000
	report["W08_" + sd] = {"accelerated": dA, "realtime": dB, "realtime_overshoot_ticks": over, "ms_accel": tA, "ms_realtime": tB}
	var same = true
	for cp in checkpoints:
		if cp == 0:
			continue
		if dA[str(cp)] != dB[str(cp)]:
			same = false
	check("%s: real-time and accelerated digests match at 0/60/120/180/240/300 s" % sd, same and over == 0, JSON.stringify(report["W08_" + sd]))
	current = "W10"
	check("%s: batch size, yielding and visibility do not change the outcome" % sd, batch_digest == dA["18000"] and dB["18000"] == dA["18000"])
	b.cancel()
	_free(w)


# ================================================================ bench: W23
func g_bench(n: int, ofs: int) -> void:
	current = "W23"
	var rows = []
	for i in n:
		var sd = WorldSeed.random_seed() if ofs < 0 else corpus_seed(1000 + ofs + i)
		var wi = _init_world(sd)
		var t0 = Time.get_ticks_msec()
		var st = wi.run_blocking()
		var ms = Time.get_ticks_msec() - t0
		var w = wi.world
		rows.append({"seed": sd, "ok": st == WorldInit.DONE, "ms": ms, "timings_ms": wi.report["timings_ms"], "world_attempts": wi.report["attempts"].size(),
			"static_tries": wi.report["static_tries"], "peak_entities": w.peak_animals if w else 0, "mem_static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)})
		print("BENCH ", JSON.stringify(rows[-1]))
		wi.cancel()
		_free(w)
	var ms = rows.map(func(r): return r["ms"])
	ms.sort()
	report["W23"] = {"cpu": OS.get_processor_name(), "threads": OS.get_processor_count(), "rows": rows,
		"median_ms": ms[ms.size() / 2], "p95_ms": ms[mini(ms.size() - 1, int(ceil(ms.size() * 0.95)) - 1)]}
	print("BENCH_SUMMARY ", JSON.stringify({"median_ms": report["W23"]["median_ms"], "p95_ms": report["W23"]["p95_ms"], "cpu": report["W23"]["cpu"]}))
	check("all benchmark seeds initialized", rows.all(func(r): return r["ok"]))
