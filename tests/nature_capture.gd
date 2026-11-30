extends SceneTree
## Natural History world screenshots. Usage:
## xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 --script res://tests/nature_capture.gd -- <out_dir> [seed]
## Shows the same place in the long rains and in the dry season (real simulated
## change, nothing staged), overlays, an inspected animal with its family, and the
## population panel.
const SCN := "res://scenes/observer/observer.tscn"
var out: String


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _advance_to_season(o, idx: int) -> void:
	var w: NatureWorld = o.world
	var guard = 0
	while w.land.season_index() != idx and guard < 200:
		w.advance(w.cfg.ticks_per_day)
		guard += 1
	w.refresh_terrain()
	w.snapshot()


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var sd = args[1] if args.size() > 1 else "42"
	var o = load(SCN).instantiate()
	o.set_meta("seed", sd)
	root.add_child(o)
	while o.world == null or o._initial_zoom:
		await process_frame
	o.set_paused(true)
	var w: NatureWorld = o.world
	var m = o.map
	# about a year in, at the start of the long rains
	w.advance(50 * w.cfg.ticks_per_day)
	_advance_to_season(o, 0)
	w.advance(10 * w.cfg.ticks_per_day)
	w.refresh_terrain()
	w.snapshot()
	m.set_zoom_level(0, m.view_size * 0.5)
	await _shot("nature_world_rains")
	# the largest lake, close up
	var big = {}
	for l in w.land.lakes:
		if big.is_empty() or int(l["area"]) > int(big["area"]):
			big = l
	var focus = Vector2(w.w * 0.5, w.h * 0.5)
	if not big.is_empty():
		# a shoreline: the lake tile farthest from its centre toward the map middle
		var c = Vector2(float(big["cx"]), float(big["cy"]))
		focus = c
		var best = -1.0
		for t in big["tiles"]:
			var p = Vector2(t % w.w, t / w.w)
			var d = p.distance_to(c) - 0.5 * p.distance_to(Vector2(w.w * 0.5, w.h * 0.5))
			if d > best:
				best = d
				focus = p
	m.set_zoom_level(2, m.view_size * 0.5)
	m.cam = focus
	m.clamp_cam()
	await _shot("nature_2x_rains")
	for v in ["moisture", "rain", "vegetation", "elevation"]:
		o.set_view(v)
		await _shot("nature_overlay_%s_rains" % v)
	o.set_view("")
	# the same place in the dry season
	_advance_to_season(o, 2)
	w.advance(10 * w.cfg.ticks_per_day)
	w.refresh_terrain()
	w.snapshot()
	await _shot("nature_2x_dry")
	o.set_view("moisture")
	await _shot("nature_overlay_moisture_dry")
	o.set_view("")
	m.set_zoom_level(0, m.view_size * 0.5)
	await _shot("nature_world_dry")
	# an animal with a family
	var pick = 0
	for id in range(w.sim.r_sp.size() - 1, 0, -1):
		if w.sim.slot_of.has(id) and w.sim.r_mother[id] > 0 and w.sim.p_mass[w.sim.r_sp[id]] > 20.0:
			pick = id
			break
	if pick > 0:
		m.set_zoom_level(3, m.view_size * 0.5)
		o.select_entity(pick)
		o.following = true
		o._update_follow()
		o._refresh_inspector()
		await _shot("nature_inspect_family")
	o.toggle_stats()
	o._refresh_stats()
	await _shot("nature_population_panel")
	quit()
