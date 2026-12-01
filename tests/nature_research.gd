extends SceneTree
## Headless research runner for the Natural History simulation (spec "Stability and
## Genetics" 2.1). Runs the same NatureSim.step() the observer runs, at full fidelity,
## and writes telemetry as it goes so an interrupted run keeps every completed sample.
##
## godot --headless --path . --script res://tests/nature_research.gd -- \
##     --seed=42 --years=10 [--days=N] [--boundary=closed|open|legacy_baseline] \
##     [--genetics=v1|neutral|legacy] [--out=research/runs/42] [--checkpoint=60] \
##     [--interventions=path.json] [--label=text] [--quiet]
##
## Output (in --out; a relative path is relative to the project folder):
##   meta.json         configuration, hash, revision, platform, completion status
##   world.csv         every 5 days: totals, flows, water, vegetation, fire
##   species.csv       every 5 days, per species: counts, condition, flows, deaths by cause
##   regions.jsonl     every season, per region: water, vegetation, rain, animals, births, deaths
##   foodweb.jsonl     every season: predator->prey rushes and kills, abandoned hunts, carcass flows
##   annual.jsonl      every year, per species: demography, diet, hunting, traits, breeders vs offspring
##   events.jsonl      history transitions (droughts, lakes, fires, disappearances, arrivals, cap hits)
##   perf.csv          every 5 days: tick-time median / p95 / max, ticks/s, living, archive, memory
##   checkpoints.csv   state digest every --checkpoint days (reproducibility)
##   failures.txt      invariant failures (exit code 1 if any)
##   summary.md        human-readable summary and review flags
##
## Interventions (developer test fixtures only, see docs): a JSON array of
##   {"day": D, "kind": "rain_scale", "value": 0.25, "until": D2, "regions": [ids] | "all"}
## applied through NatureLand.rain_mod (actual precipitation input), never to populations.

var args := {}
var out_dir := ""
var files := {}
var sim: NatureSim
var tel: NatureTelemetry
var cfg: NatureConfig
var t_start_ms: int = 0
var tick_us := PackedInt32Array()
var year_tick_us := PackedInt32Array()
var completed := false
var meta := {}
var annual_rows: Array = []
var world_rows: Array = []
var failures_written := 0
var interventions: Array = []


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var seed_text: String = args.get("seed", "42")
	var days_per_year = 60
	cfg = load("res://resources/nature/nature.tres").duplicate()
	days_per_year = cfg.days_per_year
	var total_days = int(args["days"]) if args.has("days") else int(float(args.get("years", "1")) * days_per_year)
	if args.has("boundary"):
		if not "boundary_mode" in cfg:
			push_error("this build has no boundary modes")
			quit(2)
			return
		cfg.boundary_mode = args["boundary"]
	if args.has("genetics"):
		if not "genetics_version" in cfg:
			push_error("this build has no genetics versions")
			quit(2)
			return
		cfg.genetics_version = args["genetics"]
	out_dir = args.get("out", "research/runs/%s" % seed_text)
	if not out_dir.is_absolute_path():
		out_dir = ProjectSettings.globalize_path("res://").path_join(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	if args.has("interventions"):
		var txt = FileAccess.get_file_as_string(args["interventions"])
		var parsed = JSON.parse_string(txt)
		if parsed is Array:
			interventions = parsed
		else:
			push_error("could not parse interventions file")
			quit(2)
			return
	var checkpoint_days = int(args.get("checkpoint", "60"))
	var quiet = args.has("quiet")

	t_start_ms = Time.get_ticks_msec()
	sim = NatureSim.new(cfg, seed_text)
	sim.generate()
	var gen_ms = Time.get_ticks_msec() - t_start_ms
	tel = NatureTelemetry.new(sim)
	var init_pop = {}
	for si in sim.S:
		init_pop[sim.keys[si]] = sim.pop[si]
	meta = {"seed": seed_text, "label": args.get("label", ""), "requested_days": total_days, "requested_years": total_days / float(days_per_year),
		"ticks_per_day": cfg.ticks_per_day, "days_per_year": days_per_year, "world": [sim.land.W, sim.land.H],
		"boundary_mode": cfg.get("boundary_mode") if "boundary_mode" in cfg else "legacy_baseline (only mode in this build)",
		"genetics_version": cfg.get("genetics_version") if "genetics_version" in cfg else "legacy (3 scalar genes)",
		"schema_version": sim.get("SCHEMA_VERSION") if "SCHEMA_VERSION" in sim else 1,
		"config_hash": _config_hash(), "revision": _git_rev(), "platform": "%s %s, %s, %d cores" % [OS.get_name(), OS.get_version(), OS.get_processor_name(), OS.get_processor_count()],
		"engine": Engine.get_version_info()["string"], "generate_ms": gen_ms, "initial_population": init_pop, "initial_living": sim.alive_count(),
		"max_animals": cfg.max_animals, "interventions": interventions, "started": Time.get_datetime_string_from_system(true),
		"completed": false, "ticks_done": 0, "days_done": 0, "elapsed_s": 0.0, "invariant_failures": 0, "capacity_censored": false}
	_write_meta()
	_open_files()
	_write_header()
	_ingest()
	if not quiet:
		print("research run seed=%s days=%d out=%s  generated in %d ms, %d animals" % [seed_text, total_days, out_dir, gen_ms, sim.alive_count()])
	var tpd = cfg.ticks_per_day
	var year_t0 = Time.get_ticks_msec()
	_checkpoint()
	for d in range(1, total_days + 1):
		_apply_interventions(d)
		for k in tpd:
			var t0 = Time.get_ticks_usec()
			sim.step()
			var us = Time.get_ticks_usec() - t0
			tick_us.append(us)
			year_tick_us.append(us)
		_ingest()
		if d % NatureTelemetry.SAMPLE_DAYS == 0:
			_sample()
		if d % (days_per_year / 4) == 0:
			var ss = tel.season()
			for r in ss["regions"]:
				_jl("regions", r)
			_jl("foodweb", ss["foodweb"])
		if d % checkpoint_days == 0:
			_checkpoint()
		if d % days_per_year == 0:
			var rows = tel.annual()
			for r in rows:
				_jl("annual", r)
				annual_rows.append(r)
			var secs = (Time.get_ticks_msec() - year_t0) / 1000.0
			year_t0 = Time.get_ticks_msec()
			var st = _tick_stats(year_tick_us)
			year_tick_us.resize(0)
			if not quiet:
				print("year %d done: living %d, archive %d, %.1f s (%.0f ticks/s, median %.2f ms p95 %.2f ms), failures %d" % [d / days_per_year, sim.alive_count(),
					sim.r_sp.size() - 1, secs, days_per_year * tpd / maxf(0.001, secs), st["median_ms"], st["p95_ms"], tel.failures.size()])
			meta["ticks_done"] = sim.tick
			meta["days_done"] = d
			meta["elapsed_s"] = (Time.get_ticks_msec() - t_start_ms) / 1000.0
			_write_meta()
			_write_summary()
		meta["days_done"] = d
	meta["ticks_done"] = sim.tick
	meta["elapsed_s"] = (Time.get_ticks_msec() - t_start_ms) / 1000.0
	meta["completed"] = true
	meta["finished"] = Time.get_datetime_string_from_system(true)
	meta["final_digest"] = sim.digest()
	meta["final_living"] = sim.alive_count()
	meta["archive_records"] = sim.r_sp.size() - 1
	meta["invariant_failures"] = tel.failures.size()
	meta["capacity_censored"] = tel.capacity_censored
	_write_meta()
	_write_summary()
	for f in files.values():
		f.close()
	sim.dispose()
	if not quiet:
		print("done: %d ticks in %.1f s, digest %s, failures %d" % [sim.tick, meta["elapsed_s"], meta["final_digest"], tel.failures.size()])
	quit(1 if tel.failures.size() > 0 else 0)


func _apply_interventions(d: int) -> void:
	for iv in interventions:
		if String(iv.get("kind", "")) != "rain_scale":
			continue
		var regs = iv.get("regions", "all")
		var v = float(iv.get("value", 1.0))
		if d == int(iv["day"]):
			sim.land.set_rain_mod(regs, v)
			sim._commit("intervention", "TEST FIXTURE: rainfall x%.2f in %s" % [v, "all regions" if regs is String else "%d regions" % regs.size()], [], true)
		elif d == int(iv.get("until", -1)):
			sim.land.set_rain_mod(regs, 1.0)
			sim._commit("intervention", "TEST FIXTURE: rainfall restored", [], true)


func _ingest() -> void:
	var evs = sim.drain_events()
	tel.ingest(evs)
	for e in evs:
		var k = e["kind"]
		if k in ["drought", "rains", "lake_low", "lake_recovered", "lake_dry", "fire", "extinct", "arrival", "departure", "cap", "intervention",
				"first_variant", "recolonize", "disappear", "reservoir"]:
			var row = {"day": snappedf(float(e["t"]), 0.01), "kind": k, "text": e["text"]}
			if e.has("sp"):
				row["sp"] = sim.keys[int(e["sp"])] if e["sp"] is int else e["sp"]
			_jl("events", row)
	for h in tel.history_events:
		_jl("events", h)
	tel.history_events.clear()


func _sample() -> void:
	var smp = tel.sample()
	var w = smp["world"]
	world_rows.append(w)
	_csv("world", [w["day"], w["year"], w["season"], w["living"], w["births"], w["deaths"], w["arrivals"], w["departures"], w["wet"], w["river"], w["lake"],
		snappedf(w["moist"], 0.0001), snappedf(w["grass"], 0.1), snappedf(w["tree"], 0.1), w["fire"], snappedf(w["rain60"], 0.001), w["archive"], w["carcasses"], w["cap_blocked"]])
	for r in smp["species"]:
		var row = [r["day"], r["sp"], r["n"], r["juv"], r["adult"], r["rep_f"], r["rep_m"], r["preg"], snappedf(r["energy"], 0.001), snappedf(r["hydr"], 0.001),
			snappedf(r["health"], 0.001), r["births"], r["deaths"], r["arrivals"], r["departures"], r["conceptions"], r["miscarriages"], r["cap_blocked"]]
		for k in range(1, NatureSim.C.size()):
			row.append(r["d_" + tel._cause_key(k)])
		_csv("species", row)
	var st = _tick_stats(tick_us)
	tick_us.resize(0)
	_csv("perf", [w["day"], snappedf(st["median_ms"], 0.001), snappedf(st["p95_ms"], 0.001), snappedf(st["max_ms"], 0.001), snappedf(st["tps"], 0.1),
		w["living"], w["archive"], OS.get_static_memory_usage()])
	while failures_written < tel.failures.size():
		files["failures"].store_line(tel.failures[failures_written])
		failures_written += 1
	for f in files.values():
		f.flush()


func _tick_stats(us: PackedInt32Array) -> Dictionary:
	if us.is_empty():
		return {"median_ms": 0.0, "p95_ms": 0.0, "max_ms": 0.0, "tps": 0.0}
	var a = Array(us)
	a.sort()
	var tot = 0
	for v in a:
		tot += v
	return {"median_ms": a[a.size() / 2] / 1000.0, "p95_ms": a[mini(a.size() - 1, int(a.size() * 0.95))] / 1000.0, "max_ms": a[a.size() - 1] / 1000.0,
		"tps": a.size() / maxf(0.000001, tot / 1e6)}


func _checkpoint() -> void:
	_csv("checkpoints", [sim.tick, snappedf(sim.day_f(), 0.01), sim.digest(), sim.alive_count(), sim.next_id - 1])


# ---------------------------------------------------------------- files
func _open_files() -> void:
	for k in ["world.csv", "species.csv", "perf.csv", "checkpoints.csv", "regions.jsonl", "foodweb.jsonl", "annual.jsonl", "events.jsonl", "failures.txt"]:
		files[k.get_basename()] = FileAccess.open(out_dir.path_join(k), FileAccess.WRITE)


func _write_header() -> void:
	files["world"].store_line("day,year,season,living,births,deaths,arrivals,departures,wet_tiles,river_tiles,lake_tiles,mean_moisture,grass_biomass,tree_biomass,fire_tiles,rain60_ratio,archive_records,carcasses,cap_blocked_births")
	var h = "day,species,n,juveniles,adults,reproductive_f,reproductive_m,pregnant,mean_energy,mean_hydration,mean_health,births,deaths,arrivals,departures,conceptions,miscarriages,cap_blocked"
	for k in range(1, NatureSim.C.size()):
		h += ",death_" + tel._cause_key(k)
	files["species"].store_line(h)
	files["perf"].store_line("day,tick_median_ms,tick_p95_ms,tick_max_ms,ticks_per_s,living,archive_records,static_memory_bytes")
	files["checkpoints"].store_line("tick,day,digest,living,records")


func _csv(k: String, row: Array) -> void:
	files[k].store_line(",".join(row.map(func(v): return str(v))))


func _jl(k: String, d: Dictionary) -> void:
	files[k].store_line(JSON.stringify(d))


func _write_meta() -> void:
	var f = FileAccess.open(out_dir.path_join("meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  "))
	f.close()


func _config_hash() -> String:
	var ctx = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var props = []
	for p in cfg.get_property_list():
		if p["usage"] & PROPERTY_USAGE_STORAGE and p["name"] != "script" and not p["name"].begins_with("resource_"):
			props.append("%s=%s" % [p["name"], var_to_str(cfg.get(p["name"]))])
	ctx.update("\n".join(props).to_utf8_buffer())
	var tab = load("res://resources/nature/species.tres")
	ctx.update(var_to_str(tab.table).to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 16)


func _git_rev() -> String:
	var root = ProjectSettings.globalize_path("res://")
	var head = FileAccess.get_file_as_string(root.path_join(".git/HEAD")).strip_edges()
	var rev = head
	if head.begins_with("ref: "):
		var ref = head.substr(5)
		rev = FileAccess.get_file_as_string(root.path_join(".git").path_join(ref)).strip_edges()
		if rev == "":
			var packed = FileAccess.get_file_as_string(root.path_join(".git/packed-refs"))
			for line in packed.split("\n"):
				if line.ends_with(ref):
					rev = line.get_slice(" ", 0)
		rev = "%s (%s)" % [rev.substr(0, 10), ref.get_file()]
	var dirty = args.get("dirty", "")
	return rev + (" +uncommitted" if dirty != "" else "")


# ---------------------------------------------------------------- summary
func _write_summary() -> void:
	var L = []
	var dpy = cfg.days_per_year
	var done_days = int(meta["days_done"])
	L.append("# Natural History research run: seed %s" % meta["seed"])
	L.append("")
	L.append("- Status: **%s** (%d of %d requested days, %.2f simulated years, %d ticks)" % ["COMPLETED" if meta["completed"] else "PARTIAL / IN PROGRESS", done_days, meta["requested_days"], done_days / float(dpy), sim.tick])
	L.append("- Boundary mode: %s; genetics: %s; config hash %s; revision %s" % [meta["boundary_mode"], meta["genetics_version"], meta["config_hash"], meta["revision"]])
	L.append("- Platform: %s; engine %s" % [meta["platform"], meta["engine"]])
	L.append("- Wall time %.1f s; generation %d ms; final living %d; archive records %d" % [meta["elapsed_s"], meta["generate_ms"], sim.alive_count(), sim.r_sp.size() - 1])
	L.append("- Invariant failures: %d%s" % [tel.failures.size(), "" if tel.failures.is_empty() else " (see failures.txt)"])
	L.append("- Capacity-censored: %s" % ("YES: the %d-animal technical cap blocked births; statistics after the first hit are censored" % cfg.max_animals if tel.capacity_censored else "no"))
	L.append("")
	# population table: founders and end of each year
	var years = {}
	for r in annual_rows:
		years[int(r["year"])] = true
	var ys = years.keys()
	ys.sort()
	var head = "| species | founders |"
	var sep = "|---|---:|"
	for y in ys:
		head += " y%d |" % y
		sep += "---:|"
	L.append("## Population at the end of each year")
	L.append("")
	L.append(head)
	L.append(sep)
	var by_sp = {}
	for r in annual_rows:
		if not by_sp.has(r["sp"]):
			by_sp[r["sp"]] = {}
		by_sp[r["sp"]][int(r["year"])] = r
	for si in sim.S:
		var k = sim.keys[si]
		var line = "| %s | %d |" % [k, tel.founders[si]]
		for y in ys:
			line += " %d |" % int(by_sp.get(k, {}).get(y, {}).get("end", 0))
		L.append(line)
	L.append("")
	# review flags (spec 3.4; NOT pass/fail targets)
	L.append("## Review flags (spec 3.4 investigation triggers, not pass/fail targets)")
	L.append("")
	var flags = []
	var tot_f = 0
	for si in sim.S:
		tot_f += tel.founders[si]
	var low_run = 0
	for y in ys:
		var tot = 0
		for si in sim.S:
			tot += int(by_sp.get(sim.keys[si], {}).get(y, {}).get("end", 0))
		low_run = low_run + 1 if tot < tot_f * 0.1 else 0
		if low_run == 2:
			flags.append("Total population below 10%% of founders for 2 consecutive years (to year %d)" % y)
	for si in sim.S:
		var k = sim.keys[si]
		var f = tel.founders[si]
		if f == 0:
			continue
		for y in ys:
			if y <= 2 and int(by_sp.get(k, {}).get(y, {}).get("end", 0)) < f * 0.1:
				flags.append("%s below 10%% of founders by year %d (%d of %d)" % [k, y, int(by_sp[k][y]["end"]), f])
				break
		var hi = 0
		for y in ys:
			hi = hi + 1 if int(by_sp.get(k, {}).get(y, {}).get("end", 0)) > f * 4 else 0
			if hi == 2:
				flags.append("%s above 4x founders for 2 consecutive years (year %d: %d vs %d founders)" % [k, y, int(by_sp[k][y]["end"]), f])
				break
		if sim.p_kind[si] == NatureSim.K.CARNIVORE or sim.p_kind[si] == NatureSim.K.SCAVENGER:
			for y in ys:
				var r = by_sp.get(k, {}).get(y, {})
				if not r.is_empty() and int(r["viable_breeders"]) > 0 and int(r["kills"]) == 0 and float(r["meat_kg"]) <= 0.0:
					flags.append("%s: no kills and no carrion eaten in year %d despite %d viable breeders" % [k, y, int(r["viable_breeders"])])
					break
	if tel.capacity_censored:
		flags.append("Live cap reached (births blocked) - run is capacity-censored")
	if flags.is_empty():
		L.append("None raised.")
	for fl in flags:
		L.append("- " + fl)
	L.append("")
	# causes of death and food
	if not annual_rows.is_empty():
		L.append("## Last completed year by species")
		L.append("")
		L.append("| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |")
		L.append("|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|")
		var last_y = ys[ys.size() - 1]
		for si in sim.S:
			var r = by_sp.get(sim.keys[si], {}).get(last_y, {})
			if r.is_empty():
				continue
			var causes = r["death_causes"]
			var ck = causes.keys()
			ck.sort_custom(func(a, b): return causes[a] > causes[b])
			var cs = ", ".join(ck.slice(0, 3).map(func(c): return "%s %d" % [c, causes[c]]))
			var diet = r["diet_energy_share"]
			var dk = diet.keys()
			dk.sort_custom(func(a, b): return diet[a] > diet[b])
			var ds = ", ".join(dk.slice(0, 3).map(func(c): return "%s %d%%" % [c.replace("carcass:", ""), int(round(diet[c] * 100))]))
			L.append("| %s | %d | %d | %d | %d | %d | %d | %s | %s | %s | %s |" % [sim.keys[si], r["start"], r["end"], r["births"], r["deaths"], r["arrivals"], r["departures"],
				str(r["births_per_female_year"]) if r["births_per_female_year"] != null else "-", str(r["median_age_at_death_days"]) if r["median_age_at_death_days"] != null else "-", cs, ds])
		L.append("")
	if not tel.failures.is_empty():
		L.append("## Invariant failures (first 20)")
		L.append("")
		for f in tel.failures.slice(0, 20):
			L.append("- " + f)
		L.append("")
	var fh = FileAccess.open(out_dir.path_join("summary.md"), FileAccess.WRITE)
	fh.store_string("\n".join(L) + "\n")
	fh.close()
