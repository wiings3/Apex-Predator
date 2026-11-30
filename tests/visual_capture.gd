extends SceneTree
## Renders the real game under a (virtual) display and saves screenshots.
## Usage: godot --script res://tests/visual_capture.gd -- <outdir>

var main
var out := "user://"


func _initialize() -> void:
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img = root.get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("saved ", name, " ", img.get_size())


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	await _shot("01_menu")
	main.start_run()
	await _frames(3)
	await _shot("01b_loading")
	main.finish_loading()
	main.world.player_ctrl.scripted = true
	var pc = main.world.player_ctrl
	pc.aim_valid = true
	await _frames(30)
	await _shot("02_start")
	# swim south, then submerge
	pc.move = Vector2(0, 1)
	pc.aim = main.world.player.global_position + Vector2(0, 50)
	await _frames(90)
	pc.space_pressed = true
	await _frames(20)
	await _shot("03_submerged")
	pc.move = Vector2.ZERO
	# lunge toward nearest fish
	var best = null
	for a in main.world.animals:
		if a.is_fish() and a.alive and (best == null or a.global_position.distance_to(main.world.player.global_position) < best.global_position.distance_to(main.world.player.global_position)):
			best = a
	pc.aim = best.global_position
	await _frames(10)
	pc.rmb_pressed = true
	await _frames(3)
	pc.lmb_pressed = true
	pc.lmb_held = true
	await _frames(4)
	await _shot("04_bite")
	pc.lmb_held = false
	await _frames(40)
	main._pause()
	await _shot("05_pause")
	main._resume()
	main.world.growth.add_xp(30)
	await _frames(2)
	await _shot("06_picker")
	main._on_picked(main.picker.offer[0])
	# jump to boss territory
	main.world.player.global_position = Vector2(650, 700)
	await _frames(60)
	await _shot("07_boss")
	main.world.player.hp = 0.0
	main.world.kill(main.world.player, main.world.boss)
	await _frames(3)
	await _shot("08_results")
	quit()
