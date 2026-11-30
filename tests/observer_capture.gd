extends SceneTree
## Observer screenshots (visual spec M2/M5). Usage:
## xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 --script res://tests/observer_capture.gd -- <out_dir> [seed]
const SCN := "res://scenes/observer/observer.tscn"
var out: String


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _wait_ready(o) -> void:
	while o.world == null or o._initial_zoom:
		await process_frame


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var sd = args[1] if args.size() > 1 else "42"
	var o = load(SCN).instantiate()
	o.set_meta("seed", sd)
	o.set_meta("river", true)
	root.add_child(o)
	await _wait_ready(o)
	o.set_speed(5)
	for i in 240:
		await process_frame
	o.set_paused(true)
	var m = o.map
	m.set_zoom_level(2, m.view_size * 0.5)
	await _shot("live_2x")
	# select the first crocodile, follow it
	var ids = o.world.e_id
	var pick = 0
	for i in ids.size():
		if o.world.e_key[i] == "croc":
			pick = ids[i]
			break
	o.select_entity(pick)
	o.toggle_follow()
	for i in 4:
		await process_frame
	await _shot("live_selected_follow")
	for z in [1, 3, 4]:
		m.set_zoom_level(z, m.view_size * 0.5)
		await _shot("live_%dx" % z)
	m.set_zoom_level(2, m.view_size * 0.5)
	for v in ["water", "population", "territory"]:
		o.set_view(v)
		await _shot("live_overlay_%s" % v)
	o.set_view("")
	o.clear_selection()
	o.select_tile(Vector2i(m.cam.x, m.cam.y))
	await _shot("live_tile_inspect")
	o.queue_free()
	await process_frame
	# synthetic fixture: before / during drought
	var f = load(SCN).instantiate()
	f.set_meta("fixture", true)
	root.add_child(f)
	await _wait_ready(f)
	var fm = f.map
	fm.set_zoom_level(0, fm.view_size * 0.5)
	await _shot("fixture_world_before")
	fm.set_zoom_level(2, fm.view_size * 0.5)
	await _shot("fixture_2x_before")
	f.set_paused(true)
	f.world.set_rain(SyntheticWorld.DROUGHT_RAIN)
	f.world.advance(1800)
	f.world.snapshot()
	f._refresh_view_row()
	await _shot("fixture_2x_drought")
	fm.set_zoom_level(0, fm.view_size * 0.5)
	await _shot("fixture_world_drought")
	f.set_view("moisture")
	await _shot("fixture_overlay_moisture")
	quit()
