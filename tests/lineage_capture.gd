extends SceneTree
## Screenshots of the lineage and genetics UI from a real run (nothing staged):
## xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 --script res://tests/lineage_capture.gd -- <out_dir> [seed] [days]
## Picks the founder with the most living recorded descendants after <days>, bookmarks
## it, and shows the record, traits (with genotype), family, lineage, lineages list and
## chronicle pages; then the nearest rare-colour animal if one is alive.
const SCN := "res://scenes/observer/observer.tscn"
var out: String


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var sd = args[1] if args.size() > 1 else "42"
	var days = int(args[2]) if args.size() > 2 else 180
	var o = load(SCN).instantiate()
	o.set_meta("seed", sd)
	root.add_child(o)
	while o.world == null or o._initial_zoom:
		await process_frame
	o.set_paused(true)
	var w: NatureWorld = o.world
	var sim = w.sim
	w.advance(days * w.cfg.ticks_per_day)
	w.refresh_terrain()
	w.snapshot()
	# founder with the most living recorded descendants
	var best = 0
	var best_n = -1
	for id in range(1, sim.r_sp.size()):
		if sim.r_founder[id] != 1 or sim.kids.get(id, []).size() < 2:
			continue
		var r = w.lin.compute(id)
		if r["living"] > best_n:
			best_n = r["living"]
			best = id
	print("root #%d with %d living descendants" % [best, best_n])
	o.map.set_zoom_level(2, o.map.view_size * 0.5)
	o.select_entity(best)
	var desc = 0
	var lr = w.lin.cache[best]
	if lr["living_ids"].size() > 0:
		desc = lr["living_ids"][lr["living_ids"].size() - 1]
	var focus = desc if desc > 0 else best
	var i = w.e_id.find(focus)
	if i >= 0:
		o.map.cam = Vector2(w.e_tx[i] + 0.5, w.e_ty[i] + 0.5)
		o.map.clamp_cam()
	await _shot("lineage_01_record")
	o._on_link("act:bookmark")
	o._on_link("act:mode:traits")
	await _shot("lineage_02_traits")
	o._on_link("act:genes")
	await _shot("lineage_03_genotype")
	o._on_link("act:mode:family")
	await _shot("lineage_04_family")
	o._on_link("act:mode:lineage")
	while w.lineage_tick(100000) > 0:
		pass
	o._refresh_inspector()
	await _shot("lineage_05_lineage")
	o.toggle_stats()
	o._on_stats_meta("mode:lineages")
	await _shot("lineage_06_list")
	o._on_stats_meta("mode:chronicle")
	o._on_stats_meta("filter:major")
	await _shot("lineage_07_chronicle_major")
	o._on_stats_meta("mode:pop")
	await _shot("lineage_08_populations")
	o.toggle_stats()
	# a living rare-colour animal, if any
	for s in sim.n:
		if sim.a_alive[s] == 1 and sim.a_col[s] != NatureGenetics.COLOR_NORMAL:
			var id = sim.a_id[s]
			o.select_entity(id)
			o._on_link("act:mode:traits")
			o.map.set_zoom_level(4, o.map.view_size * 0.5)
			o.map.cam = Vector2(sim.a_x[s], sim.a_y[s])
			o.map.clamp_cam()
			w.snapshot()
			await _shot("lineage_09_rare_colour")
			break
	o.queue_free()
	await process_frame
	# main menu with the edge choice
	var menu = load("res://scenes/main.tscn") if ResourceLoader.exists("res://scenes/main.tscn") else null
	if menu:
		var mm = menu.instantiate()
		root.add_child(mm)
		for k in 10:
			await process_frame
		await _shot("menu_edges")
	quit()
