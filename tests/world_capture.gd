extends SceneTree
## W26 visual review: real generated worlds after the full warmup, captured at
## normal gameplay scale (player view) plus a whole-map overview and the developer
## map preview (F4 debug draw). Usage (with a display or xvfb):
##   godot --rendering-driver opengl3 --script res://tests/world_capture.gd -- <outdir> <seed> [<seed> ...]

var main
var out := "user://"


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img = root.get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("saved ", name, " ", img.get_size())


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	out = args[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for sd in args.slice(1):
		main.start_seed(sd, true)
		main.finish_loading()
		var w = main.world
		w.player_ctrl.scripted = true
		for i in 20:
			await physics_frame
		await _shot("g_%s_play" % sd)
		# overview: whole map (camera detached), world keeps running
		var cam: Camera2D = w.get_node("Camera")
		cam.set_physics_process(false)
		main.hud.visible = false
		main.feed_panel.visible = false
		var vp = Vector2(root.get_visible_rect().size)
		var zf = minf(vp.x / w.cfg.world_size.x, vp.y / w.cfg.world_size.y)
		cam.zoom = Vector2(zf, zf)
		cam.limit_right = 100000
		cam.limit_bottom = 100000
		cam.limit_left = -100000
		cam.limit_top = -100000
		cam.global_position = w.cfg.world_size * 0.5
		for i in 10:
			await physics_frame
		await _shot("g_%s_map" % sd)
		var dd = w.get_node("DebugDraw")
		dd.eco = w
		dd.enabled = true
		dd.queue_redraw()
		await _shot("g_%s_preview" % sd)
		print("INFO ", sd, " ", JSON.stringify(w.layout.summary()), " living ", w.animals.size(), " carcasses ", w.carcasses.size(), " kills ", w.npc_kills)
	main.go_menu()
	quit()
