extends SceneTree
## Short observer recording (visual spec M5). Offline (Movie Maker), so the
## simulation runs every requested tick regardless of machine speed.
## xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 30 \
##   --write-movie /tmp/obs.avi --script res://tests/observer_record.gd -- [seed]
const SCN := "res://scenes/observer/observer.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	var o = load(SCN).instantiate()
	o.set_meta("seed", args[0] if args.size() > 0 else "42")
	o.set_meta("river", true)
	o.offline = true
	root.add_child(o)
	while o.world == null or o._initial_zoom:
		await process_frame
	var lw = o.world
	# 1. natural view, 2x, follow a crocodile at 5x
	var pick = 0
	for i in lw.e_id.size():
		if lw.e_key[i] == "croc":
			pick = lw.e_id[i]
	o.select_entity(pick)
	o.toggle_follow()
	o.set_speed(5)
	await _frames(150)
	# 2. zoom out to 1x, still following
	o.zoom_step(-1, o.map.view_size * 0.5)
	await _frames(90)
	# 3. a crowded cell / tile inspection, then overlays
	o.clear_selection()
	o.set_view("population")
	await _frames(45)
	o.cycle_species(1)
	await _frames(45)
	o.set_view("territory")
	await _frames(45)
	o.set_view("water")
	await _frames(45)
	o.set_view("")
	o.queue_free()
	await process_frame
	# 4. synthetic fixture: drought at the aggregate view, 20x
	var f = load(SCN).instantiate()
	f.set_meta("fixture", true)
	f.offline = true
	root.add_child(f)
	while f.world == null or f._initial_zoom:
		await process_frame
	f.set_speed(20)
	await _frames(30)
	f._toggle_drought()
	await _frames(240)
	f._toggle_drought()
	await _frames(150)
	quit()
