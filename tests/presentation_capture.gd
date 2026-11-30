extends SceneTree
## Renders real default gameplay with the experience layer and saves screenshots
## (Experience Addendum 13.1). The player is parked on a bank; nothing is staged:
## frames are captured when real cues are on screen.
## Usage: xvfb-run godot --rendering-driver opengl3 --script res://tests/presentation_capture.gd -- <outdir> [seed]

var main
var out := "user://"
var seed := 4242


func _initialize() -> void:
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		seed = int(args[1])
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img = root.get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("saved ", name, " ", img.get_size(), " t=", snappedf(main.world.sim_time, 0.1))


func _run() -> void:
	PresentationSettings._loaded = true
	PresentationSettings.cues = PresentationSettings.Cues.ALL
	PresentationSettings.feed = PresentationSettings.Feed.BRIEF
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.forced_seed = seed
	main.start_run(); main.finish_loading()
	var w = main.world
	w.player_ctrl.scripted = true
	w.player_ctrl.aim_valid = true
	# park on the west bank near the first drink access, in the shallows
	var d = w.habitat.drinks[2]
	w.player.global_position = d.pos + Vector2(-70, 40)
	var shots = 0
	var last_shot = -99.0
	var frames = 0
	var deltas = []
	var t0 = Time.get_ticks_usec()
	while w.sim_time < 240.0 and shots < 8:
		var f0 = Time.get_ticks_usec()
		await process_frame
		deltas.append((Time.get_ticks_usec() - f0) / 1000.0)
		frames += 1
		if w.frozen:
			break
		var P = w.presentation
		var interesting = P.cues.icons.size() >= 1 or w.grapples.links.size() > 0 or (P.feed.live_line != "" and w.sim_time - P.feed.live_t < 1.0)
		if interesting and w.sim_time - last_shot > 20.0:
			last_shot = w.sim_time
			await _shot("p_%02d" % shots)
			shots += 1
	# the same view with optional presentation off (cues + feed)
	PresentationSettings.cues = PresentationSettings.Cues.OFF
	PresentationSettings.feed = PresentationSettings.Feed.OFF
	await _shot("p_off")
	PresentationSettings.cues = PresentationSettings.Cues.ALL
	PresentationSettings.feed = PresentationSettings.Feed.EXPANDED
	main.feed_panel.expanded = true
	# inspect the nearest visible animal
	var best = null
	for a in w.animals:
		if w.presentation.obs.can_see(a) and (best == null or a.global_position.distance_to(w.player.global_position) < best.global_position.distance_to(w.player.global_position)):
			best = a
	if best:
		main.inspector.inspect_at(best.global_position)
	await _shot("p_inspect_feed")
	print("observed ", w.presentation.feed.entries.map(func(e): return "%s %s" % [ActivityFeed.clock(e["t"]), e["text"]]))
	quit()
