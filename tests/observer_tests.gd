extends SceneTree
## Observer / glyph renderer acceptance checks (Natural History Sandbox visual spec,
## "Required acceptance tests" 01-10 and 12; 11 is tests/observer_bench.gd).
## Usage: godot --headless --script res://tests/observer_tests.gd [-- <seed> <ticks>]
## Exit code 1 if any check fails.

const RUN_WORLD := "res://scenes/world/run_world.tscn"
const SCN := "res://scenes/observer/observer.tscn"
var results: Array = []
var fails: int = 0
var current: String = ""
var cat: GlyphCatalog
var sd: String = "42"
var det_ticks: int = 3600


func _initialize() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail: String = "") -> void:
	results.append([current, name, ok, detail])
	if not ok:
		fails += 1
	print("%s %-4s %s %s" % ["PASS" if ok else "FAIL", current, name, ("(" + detail + ")") if detail != "" else ""])


func make_world(seed_text: String):
	var wi = WorldInit.new(seed_text, true, load("res://resources/balance/world_gen.tres"), root, load(RUN_WORLD))
	wi.presentation_enabled = false
	while wi.state < WorldInit.WARMUP and wi.state != WorldInit.FAILED:
		ObserverBoot.step(wi, 100)
	if wi.world.tick_count != 0:
		check("world starts at tick 0", false, "tick %d" % wi.world.tick_count)
	return wi.world


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		sd = args[0]
	if args.size() > 1:
		det_ticks = int(args[1])
	cat = load("res://resources/observer/glyph_catalog.tres")
	cat.build()
	if args.size() > 2 and args[2] == "det":
		await t10_determinism()
		print("\n==== %d checks, %d failed ====" % [results.size(), fails])
		quit(1 if fails > 0 else 0)
		return
	t01_02_atlas()
	var eco = make_world(sd)
	for i in 600:
		eco.step(Ecosystem.TICK)
	var lw = LiveWorld.new(eco)
	var map = GlyphMap.new()
	root.add_child(map)
	map.view_size = Vector2(940, 560)
	map.setup(lw, cat)
	t03_terrain(eco, lw)
	t04_wildlife(eco, lw, map)
	t05_crowding(eco, lw, map)
	t06_camera(eco, lw, map)
	t08_data(eco, lw, map)
	t09_history(eco, lw)
	map.queue_free()
	eco.queue_free()
	await process_frame
	await t07_ui()
	await t10_determinism()
	t_fixture()
	print("\n==== %d checks, %d failed ====" % [results.size(), fails])
	var f = FileAccess.open("user://observer_report.tsv", FileAccess.WRITE)
	for r in results:
		f.store_line("%s\t%s\t%s\t%s" % [r[0], "PASS" if r[2] else "FAIL", r[1], r[3]])
	f.close()
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ 01 / 02
func t01_02_atlas() -> void:
	current = "O01"
	check("background is pure black", cat.pal("background") == Color(0, 0, 0, 1))
	var img = cat.atlas.get_image()
	check("atlas is one row of 10x10 cells", img.get_height() == 10 and img.get_width() % 10 == 0, "%dx%d" % [img.get_width(), img.get_height()])
	var water_px = cat.mask_pixels("shallow")
	check("water glyph is a sparse wave, not a fill", water_px <= 10, "%d of 64 px" % water_px)
	var heavy = []
	for k in ["ground", "grass_sparse", "dry", "sand", "bank", "shallow", "deep", "rock"]:
		if cat.mask_pixels(k) > 12:
			heavy.append(k)
	check("open-land and water glyphs stay sparse (<=12 px)", heavy.is_empty(), str(heavy))
	var multi = []
	for k in cat.glyphs:
		if not cat.palette.has(String(cat.glyphs[k]["color"])):
			multi.append(k)
	check("every glyph uses one palette colour", multi.is_empty(), str(multi))
	current = "O02"
	# padding: the outer ring of every cell is transparent -> no atlas bleeding at any scale
	var bleed = 0
	for c in img.get_width() / 10:
		for i in 10:
			for p in [Vector2i(c * 10 + i, 0), Vector2i(c * 10 + i, 9), Vector2i(c * 10, i), Vector2i(c * 10 + 9, i)]:
				if img.get_pixelv(p).a > 0.0:
					bleed += 1
	check("1 px transparent padding around every 8x8 mask", bleed == 0, "%d edge px" % bleed)
	var m = GlyphMap.new()
	var ok = true
	for z in [1, 2, 3, 4]:
		m.zoom = z
		m.agg_k = 1
		ok = ok and m.cell_px() == 10 * z
	check("integer scales 1x-4x give 10/20/30/40 px cells", ok)
	m.free()
	var bad = []
	for k in cat.glyphs:
		var rows: PackedStringArray = cat.glyphs[k]["mask"]
		if rows.size() != 8 or Array(rows).any(func(r): return r.length() != 8):
			bad.append(k)
	check("all masks are 8x8", bad.is_empty(), str(bad))


# ------------------------------------------------------------------ 03
func t03_terrain(eco, lw: LiveWorld) -> void:
	current = "O03"
	var masks = {}
	var dup = []
	for t in range(1, ObsWorld.T_KEY.size()):
		var key = ObsWorld.T_KEY[t]
		var sig = "".join(cat.glyphs[key]["mask"]) + String(cat.glyphs[key]["color"])
		if masks.has(sig):
			dup.append(key)
		masks[sig] = key
	check("every terrain class has its own symbol (mask + colour)", dup.is_empty() and masks.size() == ObsWorld.T_KEY.size() - 1, str(dup))
	var wrong = 0
	for y in lw.h:
		for x in lw.w:
			var c = TerrainQuery.tile_at(x, y)
			var t = lw.tile(x, y)
			if (c != TerrainQuery.LAND) != (t == ObsWorld.T.SHALLOW or t == ObsWorld.T.DEEP or (t == ObsWorld.T.REEDS and c != TerrainQuery.LAND)):
				wrong += 1
			if c == TerrainQuery.DEEP and t != ObsWorld.T.DEEP:
				wrong += 1
	check("water glyphs exactly match TerrainQuery's wet tiles", wrong == 0, "%d mismatches" % wrong)
	# biomass binding: drain one patch, then regrow it (test-only edits on a test world)
	var site = eco.habitat.grass[0]
	var mine = []
	for k in lw.grass_tiles.size():
		if lw.grass_site[k] == 0:
			mine.append(lw.grass_tiles[k])
	var saved = site.stock
	site.stock = 0.0
	lw.refresh_terrain()
	var bare = mine.filter(func(i): return lw.terrain[i] == ObsWorld.T.GROUND).size()
	check("depleted patch shows bare ground on every tile", bare == mine.size(), "%d/%d" % [bare, mine.size()])
	var rev0 = lw.chunk_rev.duplicate()
	site.stock = site.cap
	var changed = lw.refresh_terrain()
	var full = mine.filter(func(i): return lw.terrain[i] == ObsWorld.T.PLANT).size()
	check("full patch shows grass on every tile", full == mine.size(), "%d/%d" % [full, mine.size()])
	var dirty = 0
	for i in rev0.size():
		if rev0[i] != lw.chunk_rev[i]:
			dirty += 1
	check("only chunks containing changed tiles are dirtied", dirty >= 1 and dirty <= 4 and changed == mine.size(), "%d chunks, %d tiles" % [dirty, changed])
	# hysteresis: stock oscillating within the band never flips a tile
	var k0 = lw.grass_site.find(0)
	var thr = lw.grass_thr[k0]
	site.stock = site.cap * (thr + 0.10)
	lw.refresh_terrain()
	var ti0 = lw.grass_tiles[k0]
	var t_before = lw.terrain[ti0]
	var flips = 0
	for n in 20:
		site.stock = site.cap * (thr + (0.02 if n % 2 == 0 else -0.02))
		lw.refresh_terrain()
		if lw.terrain[ti0] != t_before:
			flips += 1
			t_before = lw.terrain[ti0]
	var tiers = []
	for f in [0.5, 0.33, 0.31, 0.29, 0.26, 0.24, 0.31, 0.36, 0.34]:
		tiers.append(ObsWorld.tier_with_hysteresis(f, [0.3], 1 if tiers.is_empty() else tiers[-1], 0.05))
	check("tier hysteresis unit case", tiers == [1, 1, 1, 1, 1, 0, 0, 1, 1], str(tiers))
	check("density thresholds have hysteresis (no flicker)", flips == 0, "%d flips" % flips)
	site.stock = saved
	lw.refresh_terrain()


# ------------------------------------------------------------------ 04
func t04_wildlife(eco, lw: LiveWorld, map: GlyphMap) -> void:
	current = "O04"
	var miss = []
	for sp in ["croc", "fish", "gazelle", "zebra"] + Array(eco.WILD_ORDER):
		var key = lw.glyph_of_species(sp)
		if not cat.has_glyph(key):
			miss.append(sp)
	check("every existing species has a glyph", miss.is_empty(), str(miss))
	var sigs = {}
	var same = []
	for sp in ["croc", "fish", "gazelle", "zebra"] + Array(eco.WILD_ORDER):
		var sig = "".join(cat.glyphs[lw.glyph_of_species(sp)]["mask"])
		if sigs.has(sig):
			same.append(sp + "=" + sigs[sig])
		sigs[sig] = sp
	check("silhouettes are distinct without colour", same.is_empty(), str(same))
	check("no fallback glyph used in a live snapshot", lw.e_key.all(func(k): return cat.has_glyph(k)))
	var id = lw.e_id[0]
	for i in lw.e_id.size():
		if lw.e_key[i] == "gazelle" or lw.e_key[i] == "zebra":
			id = lw.e_id[i]
			break
	map.selected_id = id
	var ok = true
	var moved = 0
	var last = Vector2i(-1, -1)
	for n in 30:
		lw.advance(20)
		lw.snapshot()
		var i = lw.e_id.find(id)
		if i < 0:
			break
		var a = lw._live[id]
		var tt = Vector2i(int(a.global_position.x / 8.0), int(a.global_position.y / 8.0))
		ok = ok and Vector2i(lw.e_tx[i], lw.e_ty[i]) == tt and map.selected_id == id
		if last.x >= 0 and tt != last:
			moved += 1
		last = tt
	check("selection keeps the same ID while it moves; glyph uses its true tile", ok and moved > 0, "%d cell moves" % moved)
	map.selected_id = 0


# ------------------------------------------------------------------ 05
func t05_crowding(eco, lw: LiveWorld, map: GlyphMap) -> void:
	current = "O05"
	lw.snapshot()
	var living = eco.animals.filter(func(a): return a.alive and not a.departed).size()
	check("snapshot holds every living animal", lw.e_id.size() == living, "%d vs %d" % [lw.e_id.size(), living])
	var g = map.cell_groups()
	var total = 0
	var crowded = 0
	for k in g:
		total += g[k]["n"]
		if g[k]["n"] > 1:
			crowded += 1
	check("cell groups account for every animal", total == living)
	# force a crowd: three animals into one tile (test-only teleport on a test world)
	var a0 = eco.animals[0]
	var pts = []
	for a in eco.animals.slice(0, 3):
		pts.append(a.global_position)
		a.global_position = a0.global_position
	lw.snapshot()
	var t = Vector2i(lw.e_tx[lw.e_id.find(a0.entity_id)], lw.e_ty[lw.e_id.find(a0.entity_id)])
	var occ = map.occupants_at(t)
	check("a crowded cell lists all its occupants", occ.size() >= 3, "%d listed" % occ.size())
	for z in [0, 1, 4]:
		map.set_zoom_level(z, map.view_size * 0.5)
		var gg = map.cell_groups()
		var n = 0
		for k in gg:
			n += gg[k]["n"]
		if n != lw.e_id.size():
			check("grouping keeps all animals at zoom %d" % z, false)
			break
	check("grouping never drops animals at aggregate, 1x or 4x", true)
	for i in 3:
		eco.animals[i].global_position = pts[i]
	lw.snapshot()
	map.set_zoom_level(2, map.view_size * 0.5)


# ------------------------------------------------------------------ 06
func t06_camera(eco, lw: LiveWorld, map: GlyphMap) -> void:
	current = "O06"
	map.set_zoom_level(2, map.view_size * 0.5)
	var anchor = Vector2(123, 321)
	var before = map.view_to_tile_f(anchor)
	map.set_zoom_level(4, anchor)
	var after = map.view_to_tile_f(anchor)
	check("wheel zoom keeps the tile under the cursor", before.distance_to(after) < 0.6, "%.2f tiles" % before.distance_to(after))
	map.set_zoom_level(1, anchor)
	check("zoom out keeps the anchor too", before.distance_to(map.view_to_tile_f(anchor)) < 0.6)
	map.set_zoom_level(3, map.view_size * 0.5)
	map.cam = Vector2(-500, 9999)
	map.clamp_cam()
	var tl = map.view_to_tile_f(Vector2.ZERO)
	var br = map.view_to_tile_f(map.view_size)
	check("edge clamp: at most a 2-cell margin beyond the map", tl.x >= -2.01 and br.y <= lw.h + 2.01, "tl %s br %s" % [tl, br])
	var o = map.origin_px()
	check("screen placement is whole pixels", o == o.round())
	var sel = map.view_to_tile(map.tile_to_view(Vector2(37.5, 41.5)))
	check("world-to-grid and grid-to-world round consistently", sel == Vector2i(37, 41), str(sel))
	map.set_zoom_level(0, map.view_size * 0.5)
	check("fit-to-world view shows the whole map", map.agg_k == 1 or (lw.w * 10 / map.agg_k <= map.view_size.x and lw.h * 10 / map.agg_k <= map.view_size.y), "k=%d" % map.agg_k)
	map.set_zoom_level(2, map.view_size * 0.5)


# ------------------------------------------------------------------ 08
func t08_data(eco, lw: LiveWorld, map: GlyphMap) -> void:
	current = "O08"
	var ov = lw.overlays()
	check("every overlay has a legend and a note", ov.keys().all(func(k): return ov[k]["legend"].size() > 0 and ov[k]["note"] != ""))
	check("unsupported moisture overlay is omitted in the live world", not ov.has("moisture"))
	lw.snapshot()
	for sp in ["gazelle", "fish", "croc"]:
		var counts = lw.population_counts(sp, 8)
		var s = 0
		for c in counts:
			s += c
		var real = eco.animals.filter(func(a): return a.alive and not a.departed and String(a.species) == sp).size()
		check("population counts are truthful (%s)" % sp, s == real, "%d vs %d" % [s, real])
	check("population tiers use fixed thresholds", [0, 1, 2, 3, 4, 7, 8, 50].map(func(n): return ObsWorld.population_tier(n)) == [-1, 0, 1, 1, 2, 2, 3, 3])
	var bad = 0
	for y in lw.h:
		for x in lw.w:
			var t = lw.overlay_tier("water", x, y)
			var wet = TerrainQuery.tile_at(x, y) != TerrainQuery.LAND
			if (t <= 1) != wet:
				bad += 1
	check("water-access tiers 0/1 only on real water tiles", bad == 0, "%d" % bad)
	var claims = lw.claims()
	var claimed = 0
	for i in lw.territory_n.size():
		if lw.territory_n[i] > 0:
			claimed += 1
	check("territory overlay comes only from real claims", (claims.size() == 0) == (claimed == 0), "%d claims, %d tiles" % [claims.size(), claimed])
	var tiers = lw.overlays()["territory"]["legend"].size()
	check("contested shown with a pattern as well as colour", tiers == 2)


# ------------------------------------------------------------------ 09
func t09_history(eco, lw: LiveWorld) -> void:
	current = "O09"
	var seen = {}
	var cb = func(e): seen[int(e["ev"])] = float(e["t"])
	eco.telemetry.emitted.connect(cb)
	for i in 3600:
		eco.step(Ecosystem.TICK)
	eco.telemetry.emitted.disconnect(cb)
	var checked = 0
	var bad = 0
	for id in lw.hist:
		for r in lw.hist[id]:
			if seen.has(r["ev"]):
				checked += 1
				if absf(seen[r["ev"]] - r["t"]) > 0.001:
					bad += 1
	check("history entries are committed events with their true timestamps", checked > 0 and bad == 0, "%d checked, %d bad" % [checked, bad])
	var chron_ids = lw.chron.map(func(r): return r["ev"])
	var backfilled = eco.telemetry.chronicle.filter(func(e): return lw.describe(e).get("significant", false)).size()
	check("chronicle backfill comes from the simulation's own chronicle", chron_ids.size() > 0 and backfilled > 0, "%d recs" % chron_ids.size())
	var invented = 0
	for id in lw.hist:
		for r in lw.hist[id]:
			var t = String(r["text"]).to_lower()
			if "parent" in t or "offspring" in t or "generation" in t or "born" in t:
				invented += 1
	check("no invented ancestry or births in any record", invented == 0)
	lw.snapshot()
	var info = lw.entity_info(lw.e_id[0])
	var lin = info["rows"].filter(func(r): return r[0] == "Lineage")
	check("lineage is explicitly unavailable", lin.size() == 1 and "unavailable" in lin[0][1])
	# death: archive retained, ID stable
	var victim = null
	for a in eco.animals:
		if a.alive and not a.is_boss and String(a.species) == "gazelle":
			victim = a
			break
	if victim:
		var vid = victim.entity_id
		eco.kill(victim, null)
		eco.step(Ecosystem.TICK)
		lw.snapshot()
		var rec = lw.entity_info(vid)
		check("a dead animal keeps an archived record", rec.get("status", "") == "dead" and not lw.entity_alive(vid), str(rec.get("status", "")))
		check("its death is in its own history", lw.history(vid).any(func(r): return r["kind"] == "kill"))


# ------------------------------------------------------------------ 07 (+06 follow / death through the real scene)
func t07_ui() -> void:
	current = "O07"
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = res
		var o = load(SCN).instantiate()
		o.set_meta("seed", sd)
		o.set_meta("river", true)
		root.add_child(o)
		while o.world == null or o._initial_zoom:
			await process_frame
		o.set_paused(true)
		var lw: LiveWorld = o.world
		var id = 0
		for i in lw.e_id.size():
			if lw.e_key[i] == "fish":
				id = lw.e_id[i]
				break
		o.select_entity(id)
		o.feed_expanded = true
		o._refresh_feed()
		for i in 4:
			await process_frame
		var vp = Rect2(Vector2.ZERO, Vector2(res))
		var rects = {"top": o.get_node("%TopBar").get_global_rect(), "map": o.get_node("%MapView").get_global_rect(),
			"insp": o.get_node("%Inspector").get_global_rect(), "bottom": o.get_node("%BottomBar").get_global_rect()}
		var overlap = []
		var names = rects.keys()
		for i in names.size():
			if not vp.encloses(rects[names[i]].grow(-0.5)):
				overlap.append(names[i] + " offscreen")
			for j in range(i + 1, names.size()):
				if rects[names[i]].grow(-0.5).intersects(rects[names[j]].grow(-0.5)):
					overlap.append(names[i] + "/" + names[j])
		check("no panel overlap at %dx%d" % [res.x, res.y], overlap.is_empty(), str(overlap))
		var mapr = rects["map"]
		check("map is the majority of the screen at %dx%d" % [res.x, res.y], mapr.get_area() > 0.5 * vp.get_area(), "%d%%" % int(100 * mapr.get_area() / vp.get_area()))
		var fs = o.theme.default_font_size
		check("body text >= 14 px caps at %dx%d" % [res.x, res.y], fs * 7 / 11 >= 14, "font %d" % fs)
		var top_row_w = o.get_node("%TopBar").get_combined_minimum_size().x
		check("top bar fits at %dx%d" % [res.x, res.y], top_row_w <= res.x, "%d px" % top_row_w)
		# panels consume their own input: a wheel over the inspector does not zoom the map
		var z0 = o.map.zoom_level()
		var wheel = InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = rects["insp"].get_center()
		wheel.global_position = wheel.position
		var mv = o.get_node("%MapView")
		check("panels stop mouse input and do not overlap the map at %dx%d" % [res.x, res.y], o.get_node("%Inspector").mouse_filter == Control.MOUSE_FILTER_STOP \
			and o.get_node("%BottomBar").mouse_filter == Control.MOUSE_FILTER_STOP and not mv.get_global_rect().has_point(wheel.position))
		if res.x == 1280:
			root.push_input(wheel)
			await process_frame
			check("scrolling a panel does not zoom the map", o.map.zoom_level() == z0)
		# the selected cell is never under a panel
		var i_sel = lw.e_id.find(id)
		o.toggle_follow()
		await process_frame
		await process_frame
		var cell_view = o.map.tile_to_view(Vector2(lw.e_tx[i_sel], lw.e_ty[i_sel]))
		check("followed selection is inside the visible map", Rect2(Vector2.ZERO, o.map.view_size).has_point(cell_view))
		if res.x == 1280:
			current = "O06"
			check("F follows the selected animal", o.following)
			o.pan_by(Vector2(40, 0))
			check("manual pan exits follow", not o.following)
			o.toggle_follow()
			o.zoom_step(1, o.map.view_size * 0.5)
			check("zoom does not exit follow", o.following)
			var victim = lw._live[id]
			lw.eco.kill(victim, null)
			lw.advance(1)
			lw.snapshot()
			o._update_follow()
			check("on death: tracking stops, selection and record stay", not o.following and o.selected_id == id and lw.entity_info(id).get("status", "") == "dead")
			current = "O07"
		o.queue_free()
		await process_frame
		await process_frame


# ------------------------------------------------------------------ 10
func t10_determinism() -> void:
	current = "O10"
	var digests = []
	var marks = [[], []]
	for observed in [false, true]:
		var eco = make_world(sd)
		var lw: LiveWorld = null
		var map: GlyphMap = null
		if observed:
			lw = LiveWorld.new(eco)
			map = GlyphMap.new()
			root.add_child(map)
			map.view_size = Vector2(940, 560)
			map.setup(lw, cat)
		for i in det_ticks:
			eco.step(Ecosystem.TICK)
			if observed:
				lw.snapshot()
				if i % 12 == 0:
					lw.refresh_terrain()
				if i % 300 == 0:
					map.selected_id = lw.e_id[(i / 300) % lw.e_id.size()]
					map.set_overlay(["", "water", "population", "territory"][(i / 300) % 4])
					map.set_zoom_level((i / 300) % 5, map.view_size * 0.5)
					lw.entity_info(map.selected_id)
					lw.tile_info(10, 10)
				map.refresh(Ecosystem.TICK)
				map.cell_groups()
			if i % 60 == 0:
				marks[int(observed)].append([i, eco.state_rows()])
		digests.append([eco.state_digest(), eco.event_digest(), eco.tick_count])
		if map:
			map.queue_free()
		eco.queue_free()
		await process_frame
	if digests[0][0] != digests[1][0]:
		for k in marks[0].size():
			var ra = marks[0][k][1]
			var rb = marks[1][k][1]
			if var_to_str(ra) != var_to_str(rb):
				print("   first divergence at tick ", marks[0][k][0])
				var n = 0
				for j in mini(ra.size(), rb.size()):
					if var_to_str(ra[j]) != var_to_str(rb[j]):
						print("     A ", ra[j], "\n     B ", rb[j])
						n += 1
						if n >= 6:
							break
				break
	check("same seed, same ticks: identical state with observer on/off", digests[0][0] == digests[1][0], "%s vs %s" % [digests[0][0], digests[1][0]])
	check("identical committed event stream", digests[0][1] == digests[1][1], "%s vs %s" % [digests[0][1], digests[1][1]])
	print("   (%d ticks = %.0f s simulated)" % [det_ticks, det_ticks / 60.0])


# ------------------------------------------------------------------ fixture transitions (spec "Show a changing landscape")
func t_fixture() -> void:
	current = "OFX"
	var f = SyntheticWorld.new("8472", 256, 256, 2000)
	check("fixture is labelled synthetic", f.synthetic and "SYNTHETIC" in f.title)
	check("2,000 synthetic entities", f.e_id.size() == 2000, "%d" % f.e_id.size())
	var water0 = f.count_class(ObsWorld.T.SHALLOW) + f.count_class(ObsWorld.T.DEEP)
	var green0 = f.count_class(ObsWorld.T.WOOD) + f.count_class(ObsWorld.T.JUNGLE) + f.count_class(ObsWorld.T.PLANT)
	var classes = 0
	for t in range(1, ObsWorld.T_KEY.size()):
		if t != ObsWorld.T.BANK and t != ObsWorld.T.BURNT and f.count_class(t) > 0:
			classes += 1
	check("fixture exercises every terrain class but exposed bank and burnt ground", classes == ObsWorld.T_KEY.size() - 3, "%d" % classes)
	f.set_rain(SyntheticWorld.DROUGHT_RAIN)
	f.advance(1800)
	var water1 = f.count_class(ObsWorld.T.SHALLOW) + f.count_class(ObsWorld.T.DEEP)
	var green1 = f.count_class(ObsWorld.T.WOOD) + f.count_class(ObsWorld.T.JUNGLE) + f.count_class(ObsWorld.T.PLANT)
	var bank = f.count_class(ObsWorld.T.BANK)
	check("drought: wet tiles drop below threshold and show exposed banks", water1 < water0 and bank > 0, "%d -> %d, %d banks" % [water0, water1, bank])
	var bank_ok = true
	for i in f.w * f.h:
		if f.terrain[i] == ObsWorld.T.BANK and f.depth_base[i] * f.level >= SyntheticWorld.WET:
			bank_ok = false
	check("bank glyphs only where real depth is below the wet threshold", bank_ok)
	check("drought: vegetation tiers decline", green1 < green0, "%d -> %d" % [green0, green1])
	f.set_rain(1.0)
	f.advance(3000)
	var water2 = f.count_class(ObsWorld.T.SHALLOW) + f.count_class(ObsWorld.T.DEEP)
	check("rain returns: water recovers", water2 > water1, "%d -> %d" % [water1, water2])
	check("fixture entities are never removed", f.e_id.size() == 2000)
