extends SceneTree
## Ecosystem soak runner (Ecosystem Spec 14.1). Real fixed 60 Hz simulation ticks,
## the real run world, observer mode (no player) unless "idle" is given.
## Usage:
##   godot --headless --script res://tests/soak.gd -- <outdir> <minutes> <seed> [<seed>...] [idle|unsafe] [cap]
## Writes <outdir>/seed_<n>_population.csv, seed_<n>_events.jsonl, seed_<n>_summary.json.

const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	var outdir = args[0] if args.size() > 0 else "user://soak"
	var minutes = float(args[1]) if args.size() > 1 else 30.0
	var seeds = []
	var mode = "observer"
	var cap = false
	for i in range(2, args.size()):
		if args[i] == "idle" or args[i] == "unsafe":
			mode = args[i]
		elif args[i] == "cap":
			cap = true
		else:
			seeds.append(int(args[i]))
	if seeds.is_empty():
		seeds = [101]
	DirAccess.make_dir_recursive_absolute(outdir)
	var all = []
	for sd in seeds:
		all.append(_soak(outdir, sd, minutes, mode, cap))
	var f = FileAccess.open(outdir.path_join("suite_%s.json" % mode), FileAccess.WRITE)
	f.store_string(JSON.stringify(all, "  "))
	f.close()
	quit()


func _soak(outdir: String, sd: int, minutes: float, mode: String, cap: bool) -> Dictionary:
	var w = load("res://scenes/world/run_world.tscn").instantiate()
	root.add_child(w)
	w.start_run(sd, true, mode == "observer")
	w.running = false
	w.telemetry.stream = FileAccess.open(outdir.path_join("seed_%d_%s_events.jsonl" % [sd, mode]), FileAccess.WRITE)
	if mode != "observer":
		w.player_ctrl.scripted = true
		w.player.global_position = Vector2(1240, 40) if mode == "idle" else Vector2(640, 560)
	if cap:
		_fill_to_cap(w)
	var csv = FileAccess.open(outdir.path_join("seed_%d_%s_population.csv" % [sd, mode]), FileAccess.WRITE)
	csv.store_line("t,fish,gazelle,zebra,croc,croc_juv,croc_sub,croc_adult,croc_large,grass,aquatic,carcasses,portions,claims,groups,reserved,cues,entities")
	var t0 = Time.get_ticks_msec()
	var steps = int(round(minutes * 60.0 / DT))
	var samples = []
	var inv_fail = []
	var player_xp0 = w.growth.xp
	var player_pos0 = w.player.global_position
	for i in steps:
		if mode == "idle":
			w.player_ctrl.move = Vector2.ZERO
		w.step(DT)
		if w.frozen:
			break
		if i % 300 == 299:   # every 5 s of sim time
			var r = w.snapshot_row()
			samples.append(r)
			var cs = r["croc_stages"]
			csv.store_line("%.1f,%d,%d,%d,%d,%d,%d,%d,%d,%.3f,%.3f,%d,%d,%d,%d,%d,%d,%d" % [r["t"], r["fish"], r["gazelle"], r["zebra"], r["croc"], cs[0], cs[1], cs[2], cs[3], r["grass"], r["aquatic"], r["carcasses"], r["portions"], r["claims"], r["groups"], r["reserved"], r["cues"], r["entities"]])
			var bad = EcoInvariants.check(w)
			if not bad.is_empty() and inv_fail.size() < 20:
				inv_fail.append({"t": r["t"], "fail": bad})
	csv.close()
	var ms = Time.get_ticks_msec() - t0
	var summ = _summarize(w, samples, sd, mode, ms, inv_fail)
	summ["player_xp_gain"] = w.growth.xp - player_xp0
	summ["player_moved"] = w.player.global_position.distance_to(player_pos0)
	summ["player_hp"] = w.player.hp
	summ["player_dead"] = w.player_dead
	var f = FileAccess.open(outdir.path_join("seed_%d_%s_summary.json" % [sd, mode]), FileAccess.WRITE)
	f.store_string(JSON.stringify(summ, "  "))
	f.close()
	print("SOAK seed=%d mode=%s sim=%.0fs wall=%.1fs %s" % [sd, mode, w.sim_time, ms / 1000.0, JSON.stringify(summ["headline"])])
	w.teardown()
	root.remove_child(w)
	w.free()
	return summ


func _fill_to_cap(w) -> void:
	var cfg: EcologyConfig = w.eco_cfg
	for sp in ["fish", "gazelle", "zebra"]:
		var capn = int(cfg.bands[sp][3])
		var tries = 0
		while w.migration.living(sp) < capn and tries < 400:
			tries += 1
			var p: Vector2
			if sp == "fish":
				var y = w.rng_wander.randf_range(40, 860)
				p = Vector2(TerrainQuery.center_x(y) + w.rng_wander.randf_range(-50, 50), y)
				w.spawn_fish(p, 100 + w.migration.living(sp) / 6, p)
			else:
				var homes = w.cfg.gazelle_homes if sp == "gazelle" else w.cfg.zebra_homes
				var gi = w.migration.living(sp) % homes.size()
				p = homes[gi] + Vector2(w.rng_wander.randf_range(-60, 60), w.rng_wander.randf_range(-60, 60))
				if TerrainQuery.at(p) == TerrainQuery.LAND and TerrainQuery.in_bounds(p, 8):
					w.spawn_herbivore(StringName(sp), p, 10 + gi)
	while w.migration.living("croc") < int(cfg.bands["croc"][3]):
		var y = w.rng_wander.randf_range(60, 600)
		var p = Vector2(TerrainQuery.center_x(y), y)
		w.spawn_croc(w.rival_profile, p, p, 0.0, false, 1, 45)


func _summarize(w, samples: Array, sd: int, mode: String, ms: int, inv_fail: Array) -> Dictionary:
	var cfg: EcologyConfig = w.eco_cfg
	var pop = {}
	for sp in ["fish", "gazelle", "zebra", "croc"]:
		var mn = 9999
		var mx = 0
		var tot = 0.0
		var below = 0
		var post = 0
		var post_ok = 0
		var extinct_run = 0.0
		var extinct_max = 0.0
		for r in samples:
			var n = int(r[sp])
			mn = mini(mn, n)
			mx = maxi(mx, n)
			tot += n
			if n < int(cfg.bands[sp][1]):
				below += 1
			if float(r["t"]) >= 300.0:
				post += 1
				if sp == "croc":
					if n >= 1 and n <= 5:
						post_ok += 1
				elif n >= int(cfg.bands[sp][1]):
					post_ok += 1
			extinct_run = extinct_run + 5.0 if n == 0 else 0.0
			extinct_max = maxf(extinct_max, extinct_run)
		pop[sp] = {"min": mn, "max": mx, "mean": snappedf(tot / maxf(1, samples.size()), 0.01),
			"time_below_low_s": below * 5, "post_warmup_ok_frac": snappedf(float(post_ok) / maxf(1, post), 0.001), "longest_extinct_s": extinct_max}
	var gmin = 1.0
	var gmax = 0.0
	var amin = 1.0
	var amax = 0.0
	for r in samples:
		gmin = minf(gmin, r["grass"])
		gmax = maxf(gmax, r["grass"])
		amin = minf(amin, r["aquatic"])
		amax = maxf(amax, r["aquatic"])
	var patch_low = 0
	var patch_full = 0
	for s in w.habitat.grass + w.habitat.aquatic:
		if s.frac() < 0.1: patch_low += 1
		if s.frac() > 0.95: patch_full += 1
	var tel = w.telemetry
	var ordinary_deaths = 0
	for k in w.deaths_by_cause.keys():
		ordinary_deaths += int(w.deaths_by_cause[k])
	var starv = int(w.deaths_by_cause.get("starvation", 0)) + int(w.deaths_by_cause.get("dehydration", 0))
	var ledger_ok = true
	var created = 0
	var eaten = 0
	var decayed = 0
	var remaining = 0
	for l in w.carcass_ledgers:
		created += l[0]; eaten += l[1]; decayed += l[2]; remaining += l[3]
		if l[0] != l[1] + l[2] + l[3]: ledger_ok = false
	for cc in w.carcasses:
		created += cc.portions_total; eaten += cc.portions_eaten; decayed += cc.portions_decayed; remaining += cc.portions_left
		if not cc.ledger_ok(): ledger_ok = false
	var headline = {"fish": pop["fish"]["mean"], "gaz": pop["gazelle"]["mean"], "zeb": pop["zebra"]["mean"], "croc": pop["croc"]["mean"],
		"kills": w.npc_kills, "growth": w.growth_events, "terr": w.territory.changes, "contests": tel.get_count("ev_contest"),
		"starv%": snappedf(100.0 * starv / maxf(1, ordinary_deaths), 0.1), "in": w.migration.immigrated, "out": w.migration.emigrated, "inv_fail": inv_fail.size()}
	return {
		"seed": sd, "mode": mode, "sim_seconds": snappedf(w.sim_time, 0.01), "wall_ms": ms, "headline": headline,
		"population": pop, "grass_frac_range": [gmin, gmax], "aquatic_frac_range": [amin, amax],
		"patches_below_10pct_at_end": patch_low, "patches_above_95pct_at_end": patch_full,
		"deaths_by_cause": w.deaths_by_cause, "npc_kills": w.npc_kills, "npc_portions_eaten": w.npc_meals,
		"growth_events": w.growth_events, "territory_changes": w.territory.changes,
		"hunts_started": tel.get_count("ev_hunt_started"), "hunts_failed": tel.get_count("ev_hunt_failed"),
		"contests": tel.get_count("ev_contest"), "alarms": tel.get_count("ev_alarm"),
		"drinks_started": tel.get_count("ev_drink_started"), "drinks_completed": tel.get_count("ev_drink_completed"), "drinks_interrupted": tel.get_count("ev_drink_interrupted"),
		"forage_seconds": {"fish": tel.get_count("forage_seconds_fish"), "gazelle": tel.get_count("forage_seconds_gazelle"), "zebra": tel.get_count("forage_seconds_zebra")},
		"rest_seconds": {"fish": tel.get_count("rest_seconds_fish"), "gazelle": tel.get_count("rest_seconds_gazelle"), "zebra": tel.get_count("rest_seconds_zebra"), "croc": tel.get_count("rest_seconds_croc")},
		"immigrated": w.migration.immigrated, "emigrated": w.migration.emigrated, "deferred": w.migration.deferred,
		"portions": {"created": created, "eaten": eaten, "decayed": decayed, "remaining": remaining, "ledger_ok": ledger_ok},
		"peak_entities": w.peak_animals, "peak_cues": w.peak_cues, "starvation_share": snappedf(float(starv) / maxf(1, ordinary_deaths), 0.001),
		"invariant_failures": inv_fail, "no_progress": tel.get_count("no_progress"), "goal_changes": tel.get_count("goal_change"),
	}
