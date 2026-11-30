extends SceneTree
## Rendered-frame timing probe: starts a full run and samples FPS / frame time.

var main
var samples = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_run(); main.finish_loading()
	main.world.player_ctrl.scripted = true
	var t0 = Time.get_ticks_usec()
	var frames = 0
	while Time.get_ticks_usec() - t0 < 20_000_000:
		await process_frame
		frames += 1
		if frames % 60 == 0:
			samples.append(Engine.get_frames_per_second())
	var secs = (Time.get_ticks_usec() - t0) / 1e6
	print("FPS_PROBE frames=%d secs=%.1f avg_fps=%.1f samples=%s physics_ticks=%d living=%d renderer=%s" % [frames, secs, frames / secs, str(samples), main.world.tick_count, main.world.animals.size(), RenderingServer.get_video_adapter_name()])
	quit()
