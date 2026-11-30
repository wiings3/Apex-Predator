extends SceneTree
## Species Spec 10: observer A/B trial. Generates the seed's world with the chosen
## roster, runs the real 300 s warmup, then observes the next N minutes with no player
## and no presentation. Records only what actually happened (telemetry events).
## Usage: godot --headless --script res://tests/ab_trial.gd -- <roster> <minutes> <seed> [<seed> ...]
##   roster: baseline | expanded | <comma list of added species>

const RUN_WORLD := "res://scenes/world/run_world.tscn"
var rows: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	var roster = args[0]
	var minutes = float(args[1])
	for sd in args.slice(2):
		rows.append(_trial(roster, minutes, sd))
	var out = "user://ab_%s_%s.json" % [roster.replace(",", "+"), args[2]]
	var f = FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, "  "))
	f.close()
	print("AB_REPORT ", ProjectSettings.globalize_path(out))
	quit()


func _trial(roster: String, minutes: float, sd: String) -> Dictionary:
	var wc = WorldGenConfig.new()
	if "roster" in wc:
		wc.roster = roster
	var wi = WorldInit.new(sd, true, wc, root, load(RUN_WORLD))
	wi.prepare()
	var w = wi.world
	var t0 = Time.get_ticks_msec()
	while w.tick_count < wc.warmup_ticks:
		w.step(Ecosystem.TICK)
	var warm_ms = Time.get_ticks_msec() - t0
	var inv = WorldViability.invariants(w)
	# ---- observation window
	var sp_of: Dictionary = {}       # entity id -> species (incl. dead)
	for a in w.animals:
		sp_of[a.entity_id] = String(a.species)
	var body_sp: Dictionary = {}
	var ev_count = 0
	var kinds: Dictionary = {}
	var pairs: Dictionary = {}       # "verb:obs>tgt" -> n
	var chains: Array = []
	var cb = func(e: Dictionary):
		var k = String(e["kind"])
		if k == "activity":
			return
		ev_count += 1
		kinds[k] = int(kinds.get(k, 0)) + 1
		match k:
			"spawn":
				sp_of[int(e["id"])] = String(e["sp"])
			"kill":
				body_sp[int(e["id"])] = String(e["sp"])
				if String(e.get("by_sp", "")) != "":
					_pair(pairs, "kill", String(e["by_sp"]), String(e["sp"]))
					if chains.size() < 40:
						chains.append("t=%.1f kill %s#%d by %s#%d (%s)" % [e["t"], e["sp"], e["id"], e["by_sp"], e["by"], e["how"]])
				else:
					_pair(pairs, "death", String(e["how"]), String(e["sp"]))
			"portion_eaten":
				_pair(pairs, "eat", String(e["sp"]), String(body_sp.get(int(e["body"]), "?")))
			"attack_hit":
				_pair(pairs, "hit", String(sp_of.get(int(e["by"]), "?")), String(sp_of.get(int(e["target"]), "?")))
			"alarm":
				_pair(pairs, "alarm", String(e["sp"]), String(sp_of.get(int(e["threat"]), "?")))
			"hunt_failed":
				_pair(pairs, "hunt_failed", String(sp_of.get(int(e["id"]), "?")), String(e.get("tsp", "?")))
			"displace", "threat_display", "takeoff", "strike_miss", "contest":
				_pair(pairs, k, String(sp_of.get(int(e.get("id", 0)), "?")), String(sp_of.get(int(e.get("vs", e.get("target", 0))), "?")))
	w.telemetry.emitted.connect(cb)
	var n_ticks = int(minutes * 60.0 * 60.0)
	var probes: Array = []
	if w.layout:
		var hab = w.habitat
		for s in [hab.drinks[0] if hab.drinks.size() > 0 else null, hab.aquatic[0] if hab.aquatic.size() > 0 else null,
				hab.grass[hab.grass.size() / 2] if hab.grass.size() > 0 else null, hab.drinks[hab.drinks.size() - 1] if hab.drinks.size() > 0 else null]:
			if s:
				probes.append(s.pos)
	var local_active = 0
	var samples = 0
	var series: Array = []
	var t1 = Time.get_ticks_usec()
	for i in n_ticks:
		w.step(Ecosystem.TICK)
		if i % 300 == 0:
			for p in probes:
				var r = Rect2(p - Vector2(320, 180), Vector2(640, 360))
				for a in w.animals:
					if a.alive and r.has_point(a.global_position) and (a.velocity.length() > 2.0 or a.committed_activity != &""):
						local_active += 1
				samples += 1
		if i % 3600 == 0:
			series.append(_census(w))
	var tick_us = float(Time.get_ticks_usec() - t1) / n_ticks
	w.telemetry.emitted.disconnect(cb)
	series.append(_census(w))
	var non_croc = {}
	var croc_pairs = {}
	for k in pairs.keys():
		if k.begins_with("death:"):
			continue
		if "croc" in k:
			croc_pairs[k] = pairs[k]
		else:
			non_croc[k] = pairs[k]
	var stuck = w.telemetry.get_count("no_progress")
	var row = {"seed": sd, "roster": roster, "warmup_ms": warm_ms, "tick_us": snappedf(tick_us, 1), "minutes": minutes,
		"events_per_min": snappedf(kinds.values().reduce(func(x, y): return x + y, 0) / minutes, 0.1), "event_kinds": kinds, "pairs": pairs,
		"unique_outcome_pairs": pairs.keys().filter(func(k): return k.begins_with("kill:") or k.begins_with("eat:") or k.begins_with("hit:") or k.begins_with("displace:")).size(),
		"non_croc_pairs": non_croc, "local_active_per_sample": snappedf(float(local_active) / maxi(1, samples), 0.01),
		"series": series, "invariants_after_warmup": inv, "invariants_end": WorldViability.invariants(w),
		"no_progress_total": stuck, "deaths_by_cause": w.deaths_by_cause, "chains": chains, "peak_entities": w.peak_animals}
	print("AB ", sd, " ", JSON.stringify({"ev/min": row["events_per_min"], "pairs": row["unique_outcome_pairs"], "non_croc": non_croc.size(), "local": row["local_active_per_sample"], "tick_us": row["tick_us"], "warm_ms": warm_ms, "inv": inv.size()}))
	wi.cancel()
	return row


func _pair(d: Dictionary, verb: String, a: String, b: String) -> void:
	var k = "%s:%s>%s" % [verb, a, b]
	d[k] = int(d.get(k, 0)) + 1


func _census(w) -> Dictionary:
	var c = {"t": snappedf(w.sim_time, 1)}
	for a in w.animals:
		if a.alive:
			c[String(a.species)] = int(c.get(String(a.species), 0)) + 1
	c["grass"] = snappedf(w.habitat.mean_frac(&"grass"), 0.01)
	c["aquatic"] = snappedf(w.habitat.mean_frac(&"aquatic"), 0.01)
	c["carcasses"] = w.carcasses.size()
	return c
