extends SceneTree
## Natural History world acceptance checks: generation cost, causes-not-outcomes
## landscape, births / deaths / lineage, observer adapter and UI, determinism with
## the renderer on or off.
## Usage: godot --headless --script res://tests/nature_tests.gd [-- <seed> <days>]
## Exit code 1 if any check fails.

const SCN := "res://scenes/observer/observer.tscn"
var fails: int = 0
var n_checks: int = 0
var sd: String = "42"
var days: int = 40
var cat: GlyphCatalog


func _initialize() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail: String = "") -> void:
	n_checks += 1
	if not ok:
		fails += 1
	print("%s %s %s" % ["PASS" if ok else "FAIL", name, ("(" + detail + ")") if detail != "" else ""])


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		sd = args[0]
	if args.size() > 1:
		days = int(args[1])
	cat = load("res://resources/observer/glyph_catalog.tres")
	cat.build()
	var cfg: NatureConfig = load("res://resources/nature/nature.tres")
	# ---- generation
	var t0 = Time.get_ticks_msec()
	var nw = NatureWorld.new(sd, cfg)
	var gen_ms = Time.get_ticks_msec() - t0
	check("world generates and populates in under 5 s", gen_ms < 5000, "%d ms, %dx%d, %d animals" % [gen_ms, nw.w, nw.h, nw.sim.alive_count()])
	var land: NatureLand = nw.land
	var sim: NatureSim = nw.sim
	check("world is larger than the river world (256x256)", nw.w * nw.h >= 65536)
	var biomes = {}
	for b in land.biome:
		biomes[b] = true
	check("several biomes present", biomes.size() >= 6, "%d" % biomes.size())
	check("named regions and rivers", land.regions.size() >= 6 and land.rivers.size() >= 1, "%d regions, %d rivers" % [land.regions.size(), land.rivers.size()])
	var same = true
	for i in land.N:
		if nw.terrain[i] != land.cls[i]:
			same = false
			break
	check("observer terrain is the landscape's own display class", same)
	# ---- glyphs
	var missing = []
	for k in ObsWorld.T_KEY:
		if k != "" and not cat.glyphs.has(k):
			missing.append(k)
	for k in sim.keys:
		var d = sim.sdata[sim.keys.find(k)]
		for g in [d["glyph"], d["juv_glyph"]]:
			if g != "" and not cat.glyphs.has(g):
				missing.append(g)
	check("every terrain class and species has a glyph", missing.is_empty(), str(missing))
	var bad_col = []
	for k in cat.glyphs:
		if not cat.palette.has(cat.glyphs[k]["color"]):
			bad_col.append(k)
	check("every glyph uses the fixed palette", bad_col.is_empty(), str(bad_col))
	# ---- run and observe
	var map = GlyphMap.new()
	root.add_child(map)
	map.view_size = Vector2(940, 560)
	map.setup(nw, cat)
	var wet_by_season = {}
	var deaths = {}
	var births = 0
	var tiles_changed = 0
	var got_events = []
	nw.event_committed.connect(func(e): got_events.append(e))
	var wet_hunt = 0
	var deep_rest = 0
	var samples = 0
	for d in days:
		for k in cfg.ticks_per_day / 4:
			nw.advance(4)
			for s2 in sim.n:
				if sim.a_alive[s2] == 0:
					continue
				var hab = sim.p_hab[sim.a_sp[s2]]
				var wt = land.water[sim._tile(sim.a_x[s2], sim.a_y[s2])]
				var st = sim.a_state[s2]
				samples += 1
				if hab == NatureSim.HB.LAND and wt == 2 and (st == NatureSim.ST.HUNT or st == NatureSim.ST.STALK):
					wet_hunt += 1
				if (hab == NatureSim.HB.LAND or hab == NatureSim.HB.AIR) and wt == 2 and (st == NatureSim.ST.REST or st == NatureSim.ST.DRINK or st == NatureSim.ST.GRAZE):
					deep_rest += 1
		tiles_changed += nw.refresh_terrain()
		var si = land.season_index()
		wet_by_season[si] = maxi(int(wet_by_season.get(si, 0)), land.wet_count())
	nw.snapshot()
	map.refresh(0.1)
	for e in got_events:
		if e["kind"] == "death":
			deaths[NatureSim.CAUSE_WORD[e["cause"]]] = int(deaths.get(NatureSim.CAUSE_WORD[e["cause"]], 0)) + 1
		elif e["kind"] == "birth":
			births += 1
	check("land hunters never hunt in deep water", wet_hunt == 0, "%d of %d samples" % [wet_hunt, samples])
	check("no land animal or bird rests, drinks or grazes in deep water", deep_rest == 0, "%d of %d samples" % [deep_rest, samples])
	# wading: a land animal steps into shallows by the shore, never further out into a lake
	var lion_s = -1
	for s3 in sim.n:
		if sim.a_alive[s3] == 1 and sim.keys[sim.a_sp[s3]] == "lion":
			lion_s = s3
			break
	var far_t = -1
	for i in land.water.size():
		if land.water[i] == 1 and sim._dry_dist(i % land.W, i / land.W) >= 6:
			far_t = i
			break
	var wade_ok = lion_s >= 0 and far_t >= 0
	if wade_ok:
		var si3 = sim.a_sp[lion_s]
		var saved = sim.a_state[lion_s]
		sim.a_state[lion_s] = NatureSim.ST.TRAVEL
		var fx = far_t % land.W
		var fy = far_t / land.W
		# the neighbour one ring nearer the shore
		var nb = Vector2i(-1, -1)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if land.inside(fx + dx, fy + dy) and sim._dry_dist(fx + dx, fy + dy) < sim._dry_dist(fx, fy):
					nb = Vector2i(fx + dx, fy + dy)
		var v = Vector2(fx - nb.x, fy - nb.y).normalized()
		var out_ok = sim._passable(lion_s, si3, nb.x + 0.5, nb.y + 0.5, fx + 0.5, fy + 0.5, v.x, v.y)
		var back_ok = sim._passable(lion_s, si3, fx + 0.5, fy + 0.5, nb.x + 0.5, nb.y + 0.5, -v.x, -v.y)
		sim.a_state[lion_s] = saved
		check("land animals walk back toward the shore but not further out into a lake", nb.x >= 0 and not out_ok and back_ok, "tile %d,%d out %s back %s" % [fx, fy, out_ok, back_ok])
	else:
		print("SKIP lake wading check: no lion or no shallow tile 6+ tiles from shore in this world")
	check("births happen", births > 0, "%d litters" % births)
	check("deaths happen with recorded causes", deaths.size() >= 2, str(deaths))
	check("the landscape changes on its own (water, vegetation)", tiles_changed > 0, "%d tile class changes" % tiles_changed)
	# lineage: a newborn has a real mother in the records, and is listed as her child
	var child = 0
	for id in range(1, sim.r_sp.size()):
		if sim.r_mother[id] > 0:
			child = id
			break
	check("births record their mother", child > 0)
	if child > 0:
		var m = sim.r_mother[child]
		check("mother lists the child", child in sim.kids.get(m, []))
		check("generation = parent's + 1", sim.r_gen[child] == maxi(sim.r_gen[m], sim.r_gen[sim.r_father[child]] if sim.r_father[child] > 0 else 0) + 1)
		var info = nw.entity_info(child)
		check("inspector shows family links", info.has("lineage") and nw.lineage_text(child, "888888", "ffffff").contains("[url=%d]" % m))
	# a dead animal keeps its record
	var dead = 0
	for id in range(1, sim.r_sp.size()):
		if sim.r_death[id] >= 0.0:
			dead = id
			break
	if dead > 0:
		var di = nw.entity_info(dead)
		check("dead animals keep an archived record with cause", di.get("status", "") == "dead" and String(di.get("end_text", "")).begins_with("Died"))
	var ti = nw.tile_info(nw.w / 2, nw.h / 2)
	var keys = ti.get("rows", []).map(func(r): return r[0])
	check("tile inspector shows real environmental values", "Elevation" in keys and "Mean rain" in keys and "Soil water" in keys, str(keys))
	var ov = nw.overlays()
	check("overlays from real data", ov.has("moisture") and ov.has("rain") and ov.has("vegetation") and ov.has("elevation"))
	var tiers = {}
	for y in range(0, nw.h, 4):
		for x in range(0, nw.w, 4):
			tiers[nw.overlay_tier("moisture", x, y)] = true
	check("moisture overlay varies across the map", tiers.size() >= 3, "%d tiers" % tiers.size())
	check("population history is sampled", nw.population_history().size() >= 2)
	check("time shows year, season and day", nw.time_text().begins_with("YEAR "), nw.time_text())
	map.queue_free()
	await process_frame
	# ---- determinism: renderer and inspector on vs off
	var dticks = 30 * cfg.ticks_per_day
	var a = NatureSim.new(cfg, sd)
	a.generate()
	for i in dticks:
		a.step()
		a.drain_events()
	var b = NatureWorld.new(sd, cfg)
	var m2 = GlyphMap.new()
	root.add_child(m2)
	m2.view_size = Vector2(940, 560)
	m2.setup(b, cat)
	for i in dticks:
		b.advance(1)
		b.snapshot()
		if i % 8 == 0:
			b.refresh_terrain()
		if i % 100 == 0:
			m2.selected_id = b.e_id[(i / 100) % b.e_id.size()]
			b.entity_info(m2.selected_id)
			b.tile_info(i % b.w, (i * 7) % b.h)
			m2.set_overlay(["", "moisture", "population", "territory", "rain"][(i / 100) % 5])
			m2.set_zoom_level((i / 100) % 5, m2.view_size * 0.5)
			b.claims()
		m2.refresh(0.1)
	check("same seed, same ticks: identical world with observer on/off", a.digest() == b.sim.digest(), "%s vs %s" % [a.digest(), b.sim.digest()])
	m2.queue_free()
	await process_frame
	# ---- observer UI
	root.size = Vector2i(1280, 720)
	var o = load(SCN).instantiate()
	o.set_meta("seed", sd)
	root.add_child(o)
	while o.world == null or o._initial_zoom:
		await process_frame
	check("Observe World opens the Natural History world by default", o.world is NatureWorld)
	o.set_paused(true)
	o.world.advance(10 * cfg.ticks_per_day)
	o.world.snapshot()
	var kid = 0
	for id in range(1, o.world.sim.r_sp.size()):
		if o.world.sim.r_mother[id] > 0 and o.world.sim.slot_of.has(id):
			kid = id
			break
	if kid > 0:
		o.select_entity(kid)
		o._refresh_inspector()
		check("inspector lists the family", o.get_node("%InspBody").text.contains("Mother"))
		o._on_link(str(o.world.sim.r_mother[kid]))
		check("clicking a parent opens its record", o.selected_id == o.world.sim.r_mother[kid])
	o.toggle_stats()
	await process_frame
	check("population panel opens", o.stats_panel.visible and o.stats_text.text.contains("Lion"))
	o._hover(Vector2i(10, 10))
	check("hovering names the place", o.place_label.text.strip_edges() != "")
	for i in 3:
		await process_frame
	var vp = Rect2(Vector2.ZERO, Vector2(root.size))
	var top_w = o.get_node("%TopBar").get_combined_minimum_size().x
	check("top bar fits at 1280x720", top_w <= 1280, "%d px" % top_w)
	var mapr = o.get_node("%MapView").get_global_rect()
	check("map keeps most of the screen with the population panel open", mapr.get_area() > 0.45 * vp.get_area(), "%d%%" % int(100 * mapr.get_area() / vp.get_area()))
	o.queue_free()
	await process_frame
	# ---- layout fits the window: long random seed, selection open, several sizes
	for res in [Vector2i(1287, 752), Vector2i(1280, 720), Vector2i(1024, 600), Vector2i(1920, 1080), Vector2i(900, 560)]:
		root.size = res
		var o2 = load(SCN).instantiate()
		o2.set_meta("seed", "6166599413280782183")
		root.add_child(o2)
		while o2.world == null or o2._initial_zoom:
			await process_frame
		o2.set_paused(true)
		o2.select_entity(o2.world.e_id[0])
		o2._hover(Vector2i(o2.world.w / 2, o2.world.h / 2))
		o2.tick_ms_ema = 40.0
		o2.speed_ok = [true, true, false]
		o2._refresh_top()
		for i in 4:
			await process_frame
		var vr = Rect2(Vector2.ZERO, Vector2(res)).grow(0.5)
		var out = []
		for nm in ["%TopBar", "%BottomBar", "%Inspector", "%MapView", "%InspBody", "%RateLabel", "%TimeLabel"]:
			var r = o2.get_node(nm).get_global_rect()
			if not vr.encloses(r):
				out.append("%s %s" % [nm, r])
		check("everything fits inside a %dx%d window (long seed)" % [res.x, res.y], out.is_empty(), str(out))
		o2.queue_free()
		await process_frame
	print("\n==== %d checks, %d failed ====" % [n_checks, fails])
	quit(1 if fails > 0 else 0)
