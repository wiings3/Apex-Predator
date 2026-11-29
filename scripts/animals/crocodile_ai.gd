class_name CrocodileAI
extends RefCounted
## Ordinary rival (spec 7.4) and dominant crocodile (7.5) AI.
## Drives the same Crocodile action requests the player uses.

enum S { PATROL, REST, SEEK_PREY, STALK, TELEGRAPH_LUNGE, COMMITTED_ATTACK, RECOVER, FEED, FLEE, GRAPPLED, DEAD, DUEL }
const NAMES := ["PATROL", "REST", "SEEK_PREY", "STALK", "TELEGRAPH_LUNGE", "COMMITTED_ATTACK", "RECOVER", "FEED", "FLEE", "GRAPPLED", "DEAD", "DUEL"]

var c: Crocodile
var eco
var cfg: BalanceConfig
var boss: bool = false
var state: int = S.PATROL
var home: Vector2
var home_radius: float = 110.0

var patrol_target: Vector2
var patrol_timer: float = 0.0
var rest_timer: float = 0.0
var hunt_cd: float = 4.0
var target: Animal = null
var target_pos: Vector2
var target_carcass = null
var target_lost: float = 0.0
var chase_time: float = 0.0
var duel_side: float = 1.0
var duel_target: Animal = null
var hostile: Animal = null           # boss: attacker/territory intruder
var flee_point: Vector2
var threat_lost: float = 0.0
var disengaging: bool = false
var since_lunge_try: float = 99.0
var since_attack_check: float = 0.0
var hold_kind: StringName = &"prey"
var arrived_rolled: bool = false
var duel_reason: StringName = &""


func _init(p_croc: Crocodile, p_home: Vector2) -> void:
	c = p_croc
	eco = c.eco
	cfg = c.cfg
	boss = c.is_boss
	home = p_home
	home_radius = c.profile.home_radius
	patrol_target = c.global_position
	hunt_cd = eco.rng.randf_range(8.0, 12.0) if boss else eco.rng.randf_range(2.0, 6.0)
	duel_side = 1.0 if eco.rng.randf() < 0.5 else -1.0
	c.damaged.connect(_on_damaged)


func state_name() -> String:
	return NAMES[state]


func _on_damaged(_a: Animal, _amt: float, attacker: Animal, _kind: StringName) -> void:
	if attacker == null or not attacker.alive or not attacker.is_croc():
		return
	if boss:
		hostile = attacker
	elif not attacker.is_boss:
		if state == S.FLEE and c.hp_frac() > 0.35:
			state = S.DUEL
		duel_target = attacker
		duel_reason = &"attacked"
	if state == S.FEED:
		state = S.PATROL


# ------------------------------------------------------------------ helpers
func _dist_home(p: Vector2) -> float:
	return p.distance_to(home)


func _inland(p: Vector2) -> float:
	return maxf(0.0, absf(TerrainQuery.lateral(p)) - cfg.shallow_half_width)


func _within_limits(p: Vector2) -> bool:
	return _dist_home(p) <= c.profile.max_pursuit_from_home and _inland(p) <= c.profile.max_pursuit_inland


func _ratio_est(t: Animal) -> float:
	return CombatResolver.ratio_of(c, t)


func _is_bigger_threat(o: Animal) -> bool:
	return o.is_croc() and o.grip > 1.35 * c.grip


func _croc_prey_viable(o: Animal) -> bool:
	if not o.is_croc() or o.is_boss or o.grip >= c.grip:
		return false
	return c.grip >= 0.8 * o.resistance or o.hp_frac() <= 0.35


func _bite_range(t: Animal) -> float:
	return c.snout_offset + c.bite_reach + t.radius


func _angle_to(p: Vector2) -> float:
	return rad_to_deg(CombatResolver.angle_between(c.facing_vec(), p - c.global_position))


## True when a remembered fish/herbivore passes the normal hunt filter.
func _has_viable_ordinary_prey() -> bool:
	for id in c.memory.keys():
		var o: Animal = c.memory[id]["animal"]
		if is_instance_valid(o) and o.alive and not o.is_croc() and o.grapple == null \
				and _within_limits(Perception.known_pos(c, c.memory[id])) and _ratio_est(o) >= 0.65:
			return true
	return false


func _pick_patrol() -> void:
	for i in 12:
		var p: Vector2 = home + Vector2.from_angle(eco.rng.randf_range(-PI, PI)) * eco.rng.randf_range(0.0, home_radius)
		if TerrainQuery.is_water(p):
			patrol_target = p
			return
	patrol_target = home


func _free() -> bool:
	return c.act == Crocodile.Act.FREE


# ------------------------------------------------------------------ think (5 Hz)
func think() -> void:
	if not c.alive:
		state = S.DEAD
		return
	if c.act == Crocodile.Act.GRAPPLE_VICTIM:
		state = S.GRAPPLED
		return
	Perception.perceive(c)
	if c.act == Crocodile.Act.GRAPPLE_HOLDER:
		return
	var now: float = eco.sim_time
	# --- threats / territory
	var crocs = Perception.remembered(c, func(o: Animal): return o.is_croc())
	var nearest_big: Dictionary = {}
	for e in crocs:
		if _is_bigger_threat(e["animal"]):
			nearest_big = e
			break
	if not boss:
		_think_rival(crocs, nearest_big)
	else:
		_think_boss(crocs)
	if state == S.DUEL or state == S.FLEE:
		return
	# --- hunting
	if state == S.FEED:
		if c.act != Crocodile.Act.FEEDING and (target_carcass == null or not is_instance_valid(target_carcass) or target_carcass.consumed):
			_end_hunt()
		return
	var hungry = hunt_cd <= 0.0 or c.hp_frac() <= 0.70
	if target_carcass == null and hungry:
		var cc = eco.nearest_carcass(c.global_position, 80.0, c)
		if cc and _within_limits(cc.global_position):
			target_carcass = cc
			target = null
			state = S.SEEK_PREY
			return
	if target != null:
		var still = target.alive and Perception.is_remembered(c, target) and target.grapple == null
		if not still:
			target_lost += cfg.perception_interval
			if target_lost > 2.0 or not target.alive or target.grapple != null:
				_end_hunt()
		else:
			target_lost = 0.0
			target_pos = Perception.known_pos(c, c.memory[target.entity_id])
			if not _within_limits(target_pos):
				_end_hunt()
		return
	if hunt_cd <= 0.0 and target_carcass == null:
		var best: Animal = null
		var best_score = INF
		for id in c.memory.keys():
			var o: Animal = c.memory[id]["animal"]
			if not is_instance_valid(o) or not o.alive or o.grapple != null:
				continue
			if o.is_croc():
				continue
			if boss and o.species == &"zebra":
				continue   # spec 7.5: the dominant croc eats fish/gazelle
			var p = Perception.known_pos(c, c.memory[id])
			if not _within_limits(p):
				continue
			if _ratio_est(o) < 0.65:
				continue
			var score = c.global_position.distance_to(p) - (10.0 if o.is_herbivore() else 0.0)
			if score < best_score or (score == best_score and best and o.entity_id < best.entity_id):
				best = o
				best_score = score
		if best:
			target = best
			target_pos = Perception.known_pos(c, c.memory[best.entity_id])
			target_lost = 0.0
			chase_time = 0.0
			state = S.STALK
			return
	if state != S.PATROL and state != S.REST:
		state = S.PATROL


func _think_rival(crocs: Array, nearest_big: Dictionary) -> void:
	# low HP: flee
	if state == S.FLEE:
		if crocs.is_empty():
			threat_lost += cfg.perception_interval
		else:
			threat_lost = 0.0
		if threat_lost >= 4.0:
			state = S.REST if eco.rng.randf() < 0.5 else S.PATROL
			rest_timer = eco.rng.randf_range(1.0, 2.0)
			duel_target = null
		return
	if not nearest_big.is_empty():
		var o: Animal = nearest_big["animal"]
		var ratio = o.grip / maxf(c.grip, 0.01)
		if nearest_big["dist"] <= 60.0 and (ratio > 1.7 or (ratio > 1.35 and c.hp_frac() < 0.70)):
			_start_flee(nearest_big["pos"])
			return
	if c.hp_frac() <= 0.25 and (duel_target != null or not crocs.is_empty()):
		_start_flee(crocs[0]["pos"] if not crocs.is_empty() else c.global_position + Vector2.RIGHT)
		return
	# territorial intruder / attacker
	if duel_target and (not duel_target.alive or not _within_limits(duel_target.global_position)):
		duel_target = null
	if duel_target == null:
		for e in crocs:
			var o: Animal = e["animal"]
			if o.is_boss:
				continue
			var reason = &""
			if _dist_home(e["pos"]) <= 80.0:
				reason = &"territory"
			elif cfg.rivals_hunt_smaller_crocs and hunt_cd <= 0.0 and _croc_prey_viable(o) and _within_limits(e["pos"]) \
					and (not cfg.croc_prey_last_resort or not _has_viable_ordinary_prey()):
				reason = &"prey"   # smaller croc hunted as prey: hunt cooldown + chase limits apply
			if reason != &"":
				duel_target = o
				duel_reason = reason
				chase_time = 0.0
				duel_side = 1.0 if eco.rng.randf() < 0.5 else -1.0
				break
	if duel_target and duel_reason == &"prey":
		chase_time += cfg.perception_interval
		if chase_time > 8.0:
			duel_target = null
			_end_hunt()
			return
	if duel_target:
		if not Perception.is_remembered(c, duel_target):
			target_lost += cfg.perception_interval
			if target_lost > 2.0:
				duel_target = null
				if duel_reason == &"prey":
					_end_hunt()
				state = S.PATROL
				return
		else:
			target_lost = 0.0
		state = S.DUEL
		target = null
		target_carcass = null
	elif state == S.DUEL:
		state = S.PATROL


func _think_boss(crocs: Array) -> void:
	if hostile and (not hostile.alive or not _within_limits(hostile.global_position)):
		hostile = null if not hostile.alive else hostile
	for e in crocs:
		var o: Animal = e["animal"]
		if o.is_player and _dist_home(e["pos"]) <= home_radius:
			hostile = o
	if hostile and Perception.is_remembered(c, hostile) and _within_limits(Perception.known_pos(c, c.memory[hostile.entity_id])):
		duel_target = hostile
		target_lost = 0.0
		state = S.DUEL
		target = null
		target_carcass = null
	elif state == S.DUEL:
		target_lost += cfg.perception_interval
		if target_lost > 2.0 or (hostile and not _within_limits(hostile.global_position)):
			duel_target = null
			if hostile and not Perception.is_remembered(c, hostile):
				hostile = null
			state = S.PATROL


func _start_flee(threat_p: Vector2) -> void:
	state = S.FLEE
	threat_lost = 0.0
	var away = (c.global_position - threat_p).normalized()
	if away == Vector2.ZERO:
		away = Vector2.DOWN
	for i in 16:
		var ang = away.angle() + eco.rng.randf_range(-1.0, 1.0)
		var p: Vector2 = c.global_position + Vector2.from_angle(ang) * eco.rng.randf_range(90.0, 140.0)
		if TerrainQuery.is_water(p) and TerrainQuery.in_bounds(p, 10):
			flee_point = p
			return
	var y = clampf(c.global_position.y + signf(away.y if away.y != 0 else 1.0) * 110.0, 20.0, cfg.world_size.y - 20.0)
	flee_point = Vector2(TerrainQuery.center_x(y), y)


func _end_hunt() -> void:
	target = null
	target_carcass = null
	target_lost = 0.0
	chase_time = 0.0
	hunt_cd = eco.rng.randf_range(5.0, 9.0)
	state = S.PATROL
	patrol_timer = 0.0


# ------------------------------------------------------------------ tick (60 Hz)
func tick(dt: float) -> void:
	if hunt_cd > 0.0:
		hunt_cd -= dt
	since_lunge_try += dt
	if not c.alive:
		return
	c.desired_velocity = Vector2.ZERO
	match c.act:
		Crocodile.Act.GRAPPLE_VICTIM:
			state = S.GRAPPLED
			return
		Crocodile.Act.GRAPPLE_HOLDER:
			_tick_holding(dt)
			return
		Crocodile.Act.FEEDING:
			state = S.FEED
			# interrupted by danger: bigger croc very close
			for e in Perception.remembered(c, func(o: Animal): return o.is_croc() and _is_bigger_threat(o)):
				if e["dist"] < 40.0:
					c.stop_feed()
					break
			return
		Crocodile.Act.LUNGE_TELEGRAPH:
			state = S.TELEGRAPH_LUNGE
			return
		Crocodile.Act.LUNGE, Crocodile.Act.BITE_WINDUP:
			state = S.COMMITTED_ATTACK if state != S.DUEL else S.DUEL
			return
		Crocodile.Act.BITE_RECOVERY:
			if state != S.DUEL and state != S.FLEE:
				state = S.RECOVER
	if state == S.RECOVER and c.act == Crocodile.Act.FREE:
		state = S.STALK if target else (S.SEEK_PREY if target_carcass else S.PATROL)
	match state:
		S.PATROL:
			_tick_patrol(dt)
		S.REST:
			rest_timer -= dt
			if rest_timer <= 0.0:
				state = S.PATROL
				patrol_timer = 0.0
		S.SEEK_PREY:
			_tick_seek_carcass()
		S.STALK:
			_tick_stalk(dt)
		S.DUEL:
			_tick_duel(dt)
		S.FLEE:
			_tick_flee()
		S.RECOVER:
			_move_toward(c.global_position, 0.0)
	_post_move()


func _tick_patrol(dt: float) -> void:
	patrol_timer -= dt
	if patrol_timer <= 0.0:
		patrol_timer = eco.rng.randf_range(3.0, 6.0)
		arrived_rolled = false
		_pick_patrol()
	if c.global_position.distance_to(patrol_target) < 6.0:
		if not arrived_rolled:
			arrived_rolled = true
			if eco.rng.randf() < 0.30:
				state = S.REST
				rest_timer = eco.rng.randf_range(1.0, 2.0)
		return
	_move_toward(patrol_target, c.water_speed * cfg.croc_patrol_mult)


func _move_toward(p: Vector2, speed: float) -> void:
	var d = p - c.global_position
	if d.length() < 2.0 or speed <= 0.0:
		c.desired_velocity = Vector2.ZERO
		return
	c.desired_velocity = d.normalized() * speed
	c.desired_facing = d.angle()


func _post_move() -> void:
	# never chase beyond inland limit: steer back toward water
	if c.desired_velocity.length_squared() > 0.0:
		var ahead = c.global_position + c.desired_velocity.normalized() * 6.0
		if _inland(ahead) > c.profile.max_pursuit_inland:
			c.desired_velocity = TerrainQuery.deeper_direction(c.global_position) * c.desired_velocity.length()


func _tick_seek_carcass() -> void:
	var cc = target_carcass
	if cc == null or not is_instance_valid(cc) or cc.consumed or not cc.can_claim(c):
		_end_hunt()
		return
	var d: float = c.global_position.distance_to(cc.global_position)
	if d <= c.radius + cfg.feed_range_bonus - 1.0:
		c.desired_velocity = Vector2.ZERO
		if _free() and c.request_feed(cc):
			state = S.FEED
		return
	_move_toward(cc.global_position, c.water_speed * cfg.croc_patrol_mult if c.terrain != TerrainQuery.LAND else c.land_speed)


func _tick_stalk(dt: float) -> void:
	if target == null or not target.alive:
		_end_hunt()
		return
	chase_time += dt
	if chase_time > 8.0:
		_end_hunt()
		return
	var tp = target_pos
	if Perception.is_remembered(c, target) and eco.sim_time - float(c.memory[target.entity_id]["seen"]) < 0.01:
		tp = target.global_position if eco.sim_time - float(c.memory[target.entity_id]["seen"]) < 0.21 else target_pos
	var d = c.global_position.distance_to(tp)
	# submerge if prey hasn't detected us
	if _free() and not c.submerged and c.terrain == TerrainQuery.DEEP and not Perception.is_remembered(target, c):
		c.request_submerge_toggle()
	var spd = c.water_speed * cfg.croc_patrol_mult
	if target.is_herbivore() and TerrainQuery.at(tp) == TerrainQuery.LAND:
		# approach shore from water: aim for nearest water point near the prey
		var lat = TerrainQuery.lateral(tp)
		var shore = Vector2(TerrainQuery.center_x(tp.y) + signf(lat) * (cfg.shallow_half_width - 4.0), tp.y)
		if c.global_position.distance_to(shore) > 6.0 and d > 30.0:
			_move_toward(shore, spd)
		else:
			_move_toward(tp, spd)
	else:
		_move_toward(tp, spd)
	c.desired_facing = (tp - c.global_position).angle()
	if not _free():
		return
	var in_front = _angle_to(tp) <= 30.0
	var lunge_range = 30.0 if c.terrain != TerrainQuery.LAND else 18.0
	c.grapple_desire = true
	if d <= _bite_range(target) and in_front:
		c.request_bite(true)
	elif d - target.radius <= lunge_range and in_front:
		c.request_lunge(target)


func _tick_holding(_dt: float) -> void:
	var l = c.grapple
	if l == null:
		return
	var v: Animal = l.victim
	var low_st = 15.0 if boss else 12.0
	if not v.alive or c.stamina < low_st or (l.ratio < 0.55 and not boss):
		c.request_release()
		return
	if v.is_herbivore() and v.terrain != TerrainQuery.DEEP:
		c.desired_velocity = TerrainQuery.deeper_direction(v.global_position) * c.water_speed
	elif v.is_croc():
		c.desired_velocity = Vector2.ZERO
	var roll_st = 40.0 if boss else 35.0
	if c.stamina >= roll_st and v.hp > 0.0:
		c.request_roll()


func _tick_duel(_dt: float) -> void:
	var t = duel_target
	if t == null or not t.alive:
		duel_target = null
		state = S.PATROL
		return
	var e: Dictionary = c.memory.get(t.entity_id, {})
	var tp: Vector2 = Perception.known_pos(c, e) if not e.is_empty() else t.global_position
	var to = tp - c.global_position
	var d = to.length()
	c.desired_facing = to.angle()
	if c.submerged:
		c.request_submerge_toggle()
	var pref_min = 38.0 if boss else 32.0
	var pref_max = 54.0 if boss else 45.0
	# stamina management
	var low = 25.0
	var resume = 60.0 if boss else 0.55 * c.max_stamina
	if c.stamina < low:
		disengaging = true
	elif c.stamina >= resume:
		disengaging = false
	# boss low HP retreats toward home when far from it
	var retreat = boss and c.hp_frac() <= 0.30 and _dist_home(c.global_position) > 80.0
	var spd = c.water_speed * (0.8 if boss else 0.75)
	if c.terrain == TerrainQuery.LAND:
		spd = c.land_speed
	if retreat:
		_move_toward(home, spd)
		c.desired_facing = to.angle()
		_try_attack(t, tp, d, true)
		return
	if disengaging:
		var back = c.global_position - to.normalized() * 20.0
		if d < (60.0 if boss else 55.0):
			_move_toward(back, spd)
			c.desired_facing = to.angle()
		return
	var side = to.normalized().orthogonal() * duel_side
	var radial = Vector2.ZERO
	if d > pref_max:
		radial = to.normalized()
	elif d < pref_min:
		radial = -to.normalized()
	var mv = (radial + side * 0.6).normalized() * spd
	c.desired_velocity = mv
	if not _within_limits(c.global_position + mv.normalized() * 8.0):
		c.desired_velocity = (home - c.global_position).normalized() * spd
	_try_attack(t, tp, d, false)


func _try_attack(t: Animal, tp: Vector2, d: float, only_bite: bool) -> void:
	if not _free():
		return
	var ratio = _ratio_est(t)
	c.grapple_desire = ratio >= (0.75 if boss else 0.80)
	var ang = _angle_to(tp)
	var br = _bite_range(t)
	var t_recovering = t is Crocodile and (t as Crocodile).is_recovering()
	var bite_gap = 1.20 if boss else 0.9
	if d <= br and ang <= 35.0 and c.since_bite_start >= bite_gap:
		c.request_bite(c.grapple_desire)
		return
	if only_bite:
		return
	var lunge_range = (52.0 if c.terrain != TerrainQuery.LAND else 28.0) if boss else (30.0 if c.terrain != TerrainQuery.LAND else 18.0)
	var lunge_gap = 2.0 if boss else 0.85
	if d - t.radius <= lunge_range and ang <= (35.0 if boss else 30.0) and c.since_lunge_start >= lunge_gap and c.stamina >= 25.0:
		if t_recovering and d <= br + 6.0:
			c.request_bite(c.grapple_desire)
		else:
			c.request_lunge(t)


func _tick_flee() -> void:
	var spd = c.water_speed if c.terrain != TerrainQuery.LAND else c.land_speed
	if c.global_position.distance_to(flee_point) < 8.0:
		c.desired_velocity = Vector2.ZERO
		return
	_move_toward(flee_point, spd)
	# cornered within bite range: may still bite
	if duel_target and duel_target.alive and _free():
		var d = c.global_position.distance_to(duel_target.global_position)
		if d <= _bite_range(duel_target) and _angle_to(duel_target.global_position) <= 35.0:
			c.grapple_desire = false
			c.request_bite(false)
