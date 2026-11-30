extends "res://tests/eco_tests.gd"
## Player lunge feel (playtest fix). Same inputs must give the same result regardless
## of tens-of-ms click timing; the dash goes where the player aims; presses just
## before an action becomes legal are not silently dropped.
## Usage: godot --headless --script res://tests/lunge_tests.gd


func _lunge_click(delay_ms: int) -> Array:
	var w = world(301)
	var p = w.player
	var y = 400.0
	p.global_position = Vector2(TerrainQuery.center_x(y), y)
	p.facing = 0.0
	p.stamina = p.max_stamina
	var pc = w.player_ctrl
	pc.aim_valid = true
	pc.aim = p.global_position + Vector2(100, 0)
	var p0 = p.global_position
	pc.rmb_pressed = true
	var t = 0.0
	var pressed = false
	var out = [-1.0, -1.0]
	for i in 90:
		if not pressed and t * 1000.0 >= delay_ms:
			pc.lmb_pressed = true
			pressed = true
		w.step(DT)
		t += DT
		if p.snap_time > 0.0 and out[0] < 0.0:
			out = [t, p.global_position.distance_to(p0)]
	done(w)
	return out


func _run_all() -> void:
	current = "L01"
	var early = []
	for d in [0, 33, 67, 100]:
		early.append(_lunge_click(d))
	var same = early.all(func(r): return r[0] > 0.0 and absf(r[1] - early[0][1]) < 1.0)
	check("clicking anywhere in the dash gives the same full-reach bite", same, str(early.map(func(r): return snappedf(r[1], 0.1))))
	check("an instant click no longer cancels the dash", early[0][1] > 40.0, "%.1f px" % early[0][1])
	current = "L02"
	var late = []
	for d in [150, 217, 250, 300]:
		late.append(_lunge_click(d))
	check("late clicks are never dropped (grace + buffer)", late.all(func(r): return r[0] > 0.0), str(late.map(func(r): return snappedf(r[0], 0.01))))
	current = "L03"
	var w = world(302)
	var p = w.player
	p.global_position = Vector2(TerrainQuery.center_x(400), 400)
	p.facing = 0.0
	w.player_ctrl.aim_valid = true
	w.player_ctrl.aim = p.global_position + Vector2(0, -100)
	var q0 = p.global_position
	w.player_ctrl.rmb_pressed = true
	step(w, 0.3)
	var ang = rad_to_deg((p.global_position - q0).angle())
	check("dash goes toward the cursor even before the body has turned", absf(ang + 90.0) < 3.0, "%.0f deg" % ang)
	done(w)
	current = "L04"
	w = world(303)
	p = w.player
	p.global_position = Vector2(TerrainQuery.center_x(400), 400)
	w.player_ctrl.aim_valid = true
	w.player_ctrl.aim = p.global_position + Vector2(100, 0)
	w.player_ctrl.rmb_pressed = true
	step(w, 0.75)   # second press 0.1 s before cooldown ends
	w.player_ctrl.rmb_pressed = true
	var started = false
	for i in 12:
		w.step(DT)
		if p.act == Crocodile.Act.LUNGE:
			started = true
	check("lunge pressed just before cooldown ends fires when ready (once)", started and p.since_lunge_start < 0.3)
	step(w, 1.5)
	check("buffer never repeats an action", p.act == Crocodile.Act.FREE and p.since_lunge_start > 1.0)
	done(w)
	print("\n==== %d checks, %d failed ====" % [results.size(), fails])
	quit(1 if fails > 0 else 0)
