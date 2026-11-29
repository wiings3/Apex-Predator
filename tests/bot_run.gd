extends SceneTree
## Normal-input playthrough bot (spec 11.1 "normal-input end-to-end test").
## Drives the player ONLY through PlayerController input fields (move/aim/LMB/RMB/E/Space);
## no debug XP, spawning or stat edits. Picks the first offered adaptation.
## Usage: godot --headless --script res://tests/bot_run.gd -- <seed> <max_minutes> [boss]

const DT := 1.0 / 60.0
var w
var p: Crocodile
var pc: PlayerController
var target: Animal = null
var retarget_t: float = 0.0
var roll_t: float = 0.0
var struggle_t: float = 0.0
var hunt_boss: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args = OS.get_cmdline_user_args()
	var seed = int(args[0]) if args.size() > 0 else 1
	var max_min = float(args[1]) if args.size() > 1 else 15.0
	var go_boss = args.size() > 2 and args[2] == "boss"
	w = load("res://scenes/world/run_world.tscn").instantiate()
	root.add_child(w)
	w.start_run(seed)
	w.running = false
	p = w.player
	pc = w.player_ctrl
	pc.scripted = true
	pc.aim_valid = true
	var log_t = 0.0
	var picks = []
	var stage_times = {}
	while w.sim_time < max_min * 60.0 and not w.frozen:
		while w.growth.pending_picks > 0:
			var offer = w.adaptations.roll_offer(3)
			picks.append(String(offer[0].id))
			w.growth.resolve_pick(offer[0])
		var sn = w.growth.stage().stage_name
		if not stage_times.has(sn):
			stage_times[sn] = int(w.sim_time)
		hunt_boss = go_boss and w.growth.is_max_stage()
		_think()
		w.step(DT)
		log_t += DT
		if log_t >= 60.0:
			log_t = 0.0
			print("  t=%3ds %s xp=%d hp=%d/%d meals=%s" % [int(w.sim_time), sn, w.growth.xp, p.hp, p.max_hp, w.player_consumed])
	var res = "VICTORY" if w.boss_dead and not w.player_dead else ("DEFEAT (%s)" % w.death_cause if w.player_dead else "TIMEOUT")
	print("RESULT seed=%d %s t=%ds stage=%s xp=%d meals=%s kills=%d picks=%s stage_times=%s boss_hp=%d" % [seed, res, int(w.sim_time), w.growth.stage().stage_name, w.growth.xp, w.player_consumed, w.player_kills, picks, stage_times, w.boss.hp])
	quit()


func _press_lmb(hold: bool) -> void:
	pc.lmb_pressed = true
	pc.lmb_held = hold


func _think() -> void:
	pc.move = Vector2.ZERO
	pc.e_pressed = false
	roll_t -= DT
	struggle_t -= DT
	retarget_t -= DT
	if p.act == Crocodile.Act.GRAPPLE_VICTIM:
		if struggle_t <= 0.0:
			pc.lmb_pressed = true
			struggle_t = 0.85
		var h = p.grapple.holder if p.grapple else null
		if h:
			pc.move = (p.global_position - h.global_position).normalized()
		return
	if p.is_holding():
		var v: Animal = p.grapple.victim
		pc.lmb_held = true
		if p.stamina < 14.0:
			pc.lmb_held = false
			return
		if v.is_herbivore() and v.terrain != TerrainQuery.DEEP:
			pc.move = TerrainQuery.deeper_direction(p.global_position)
			if pc.move == Vector2.ZERO:
				pc.move = -p.facing_vec()
		if roll_t <= 0.0 and p.stamina > 30.0 and p.since_roll_start > 1.0:
			pc.e_pressed = true
			roll_t = 1.05
		return
	pc.lmb_held = false
	if p.act == Crocodile.Act.FEEDING:
		pc.e_held = true
		return
	pc.e_held = false
	# danger: bigger or hostile crocodile close by -> back off (unless going for the boss)
	var danger: Animal = null
	for a in w.animals:
		if a.alive and a.is_croc() and not a.is_player:
			var d = a.global_position.distance_to(p.global_position)
			if d < (130.0 if a.is_boss else 90.0) and (a.grip > p.grip * 1.1 or a.is_boss) and not (hunt_boss and a.is_boss):
				danger = a
	if danger and p.act == Crocodile.Act.FREE:
		var away = (p.global_position - danger.global_position).normalized()
		pc.move = away
		pc.aim = p.global_position + away * 20.0
		return
	# carcass nearby
	var cc = w.nearest_carcass(p.global_position, 120.0, p)
	if cc and (not cc.claimant):
		var d = p.global_position.distance_to(cc.global_position)
		pc.aim = cc.global_position
		if d <= p.radius + w.cfg.feed_range_bonus - 1.0:
			pc.e_pressed = p.act == Crocodile.Act.FREE
			pc.e_held = true
		else:
			pc.move = (cc.global_position - p.global_position).normalized()
		return
	# pick target
	if hunt_boss:
		target = w.boss
	elif target == null or not target.alive or retarget_t <= 0.0 or target.grapple != null:
		target = _pick_target()
		retarget_t = 3.0
	if target == null:
		pc.move = (Vector2(TerrainQuery.center_x(p.global_position.y + 40), p.global_position.y + 40) - p.global_position).normalized()
		return
	var lead = target.global_position + target.velocity * 0.15
	var to = lead - p.global_position
	var dist = to.length()
	pc.aim = lead
	var stalking = target.is_herbivore() and not Perception.is_remembered(target, p)
	if target.is_herbivore() and p.terrain == TerrainQuery.DEEP and not p.submerged and dist > 40.0:
		pc.space_pressed = true
	var ang = rad_to_deg(absf(p.facing_vec().angle_to(to)))
	var want_hold = not target.is_fish()
	if p.act == Crocodile.Act.LUNGE:
		if CombatResolver.bite_query(p) == target:
			_press_lmb(want_hold)
		return
	if p.act != Crocodile.Act.FREE:
		pc.lmb_held = want_hold
		return
	var bite_r = p.snout_offset + p.bite_reach + target.radius
	if dist <= bite_r and ang < 25.0 and p.stamina > 8.0:
		_press_lmb(want_hold)
		return
	if dist <= 30.0 + target.radius and ang < 12.0 and p.since_lunge_start > 0.9 and p.stamina > 30.0:
		pc.rmb_pressed = true
		return
	var speed = 0.25 if (stalking and dist < 70.0) else 1.0
	pc.move = to.normalized() * speed


func _pick_target() -> Animal:
	var best: Animal = null
	var bd = INF
	for a in w.animals:
		if not a.alive or a.is_player or a.grapple != null:
			continue
		var ok = a.is_fish() or (a.species == &"gazelle") or (a.species == &"zebra" and w.growth.stage_index >= 2) or \
			(a.is_croc() and not a.is_boss and w.growth.stage_index >= 3)
		if not ok:
			continue
		var d = a.global_position.distance_to(p.global_position)
		if a.global_position.distance_to(w.cfg.boss_home) < 230.0 or a.global_position.distance_to(w.boss.global_position) < 150.0:
			continue   # stay out of the dominant crocodile's territory until apex
		if a.is_herbivore():
			# only when near the river (drinking / shore)
			if absf(TerrainQuery.lateral(a.global_position)) > w.cfg.shallow_half_width + 30.0:
				continue
		if d < bd:
			bd = d
			best = a
	return best
