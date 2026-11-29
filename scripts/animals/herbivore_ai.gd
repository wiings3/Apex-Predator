class_name HerbivoreAI
extends RefCounted
## Gazelle (ambush challenge, spec 7.2) and zebra (control challenge, 7.3).
## Same routine/routing; species parameters differ.

enum S { GRAZE, TRAVEL_TO_WATER, DRINK, FLEE, RETURN, GRAPPLED, DEAD }
const NAMES := ["GRAZE", "TRAVEL_TO_WATER", "DRINK", "FLEE", "RETURN", "GRAPPLED", "DEAD"]

var a: Animal
var eco
var cfg: BalanceConfig
var state: int = S.GRAZE
var group_id: int = 0
var group_index: int = 0
var home: Vector2
var drink_spots: Array = []
var is_zebra: bool = false

var drink_timer: float = 0.0
var depart_delay: float = 0.0
var drink_target: Vector2
var drink_offset: Vector2 = Vector2.ZERO
var drink_time: float = 0.0
var graze_target: Vector2
var graze_wait: float = 0.0
var graze_timer: float = 0.0
var threat_lost: float = 0.0
var threat_pos: Vector2
var threat_dist: float = 999.0
var flee_dir: Vector2 = Vector2.RIGHT
var cornered: bool = false
# zebra free kick
var kick_cd: float = 0.0
var kick_windup: float = -1.0
var kick_target: Animal = null


func _init(p_animal: Animal, p_group: int, p_index: int, p_home: Vector2, p_spots: Array) -> void:
	a = p_animal
	eco = a.eco
	cfg = a.cfg
	group_id = p_group
	group_index = p_index
	home = p_home
	drink_spots = p_spots
	is_zebra = a.species == &"zebra"
	drink_timer = eco.rng.randf_range(6.0, 15.0) if is_zebra else eco.rng.randf_range(5.0, 12.0)
	graze_target = a.global_position
	if is_zebra:
		var ang = eco.rng.randf_range(-PI, PI)
		drink_offset = Vector2.from_angle(ang) * eco.rng.randf_range(6.0, 14.0)


func state_name() -> String:
	return NAMES[state]


func is_kicking() -> bool:
	return kick_windup >= 0.0


func on_grabbed() -> void:
	state = S.GRAPPLED
	kick_windup = -1.0


func on_released() -> void:
	state = S.FLEE
	threat_lost = 0.0


func _next_drink_interval() -> float:
	return eco.rng.randf_range(16.0, 26.0) if is_zebra else eco.rng.randf_range(12.0, 22.0)


func _drink_duration() -> float:
	return 3.2 if is_zebra else 2.6


func _lost_time() -> float:
	return 1.8 if is_zebra else 1.5


func _travel_mult() -> float:
	return 0.55 if is_zebra else 0.65


func _routine() -> bool:
	return state == S.GRAZE or state == S.TRAVEL_TO_WATER or state == S.DRINK or state == S.RETURN


func _threats() -> Array:
	return Perception.remembered(a, func(o: Animal): return o.is_croc())


func think() -> void:
	if not a.alive:
		state = S.DEAD
		return
	if state == S.GRAPPLED:
		return
	Perception.perceive(a)
	var th = _threats()
	if not th.is_empty():
		threat_pos = th[0]["pos"]
		threat_dist = th[0]["dist"]
		if _routine():
			if state == S.TRAVEL_TO_WATER or state == S.DRINK:
				drink_timer = eco.rng.randf_range(4.0, 7.0)
			state = S.FLEE
		threat_lost = 0.0
		_choose_flee_dir(th[0]["animal"])
	if state == S.GRAZE:
		graze_timer -= cfg.perception_interval


func _choose_flee_dir(threat: Animal) -> void:
	var away = a.global_position - threat_pos
	if away.length_squared() < 0.01:
		away = -a.facing_vec()
	away = away.normalized()
	# deep water emergency: swim to nearest dry bank
	if a.terrain == TerrainQuery.DEEP:
		flee_dir = TerrainQuery.dry_direction(a.global_position)
		return
	var to_home = (home - a.global_position)
	var bias = away
	if to_home.length() > 20.0 and to_home.normalized().dot(away) > -0.2:
		bias = (away * 0.75 + to_home.normalized() * 0.25).normalized()
	var best = Vector2.ZERO
	var found_safe = false
	for i in 13:
		var step = deg_to_rad(15.0) * ceili(i / 2.0) * (1 if i % 2 == 0 else -1)
		var d = bias.rotated(step)
		var p = a.global_position + d * 20.0
		if not TerrainQuery.in_bounds(p, a.radius + 2.0):
			continue
		if TerrainQuery.at(p) == TerrainQuery.LAND:
			best = d
			found_safe = absf(rad_to_deg(d.angle_to(away))) <= 60.0
			break
	if best == Vector2.ZERO:
		# all dry headings blocked: allow water
		best = away
	flee_dir = best
	var near_wall = not TerrainQuery.in_bounds(a.global_position, a.radius + 10.0)
	cornered = (not found_safe) or near_wall
	if is_zebra and cornered and kick_cd <= 0.0 and kick_windup < 0.0 and threat and threat.alive:
		if a.global_position.distance_to(threat.global_position) <= cfg.zebra_cornered_range + threat.radius:
			kick_windup = 0.0
			kick_target = threat


func _pick_graze() -> void:
	for i in 10:
		var p: Vector2 = home + Vector2.from_angle(eco.rng.randf_range(-PI, PI)) * eco.rng.randf_range(0.0, 65.0)
		if TerrainQuery.at(p) == TerrainQuery.LAND and TerrainQuery.in_bounds(p, 6):
			graze_target = p
			return
	graze_target = home


func _move_to(p: Vector2, speed: float, arrive: float = 3.0) -> bool:
	var d = p - a.global_position
	if d.length() <= arrive:
		a.desired_velocity = Vector2.ZERO
		return true
	a.desired_velocity = d.normalized() * speed
	a.desired_facing = d.angle()
	return false


func tick(dt: float) -> void:
	if kick_cd > 0.0:
		kick_cd -= dt
	if not a.alive or state == S.GRAPPLED:
		a.desired_velocity = Vector2.ZERO
		return
	var land = a.land_speed
	if a.exhausted and a.stamina > cfg.exhausted_recover_threshold:
		a.exhausted = false
	# free zebra cornered kick (spec 5.5)
	if kick_windup >= 0.0:
		kick_windup += dt
		a.desired_velocity = Vector2.ZERO
		if kick_target and is_instance_valid(kick_target):
			a.desired_facing = (a.global_position - kick_target.global_position).angle()  # face away
		if kick_windup >= cfg.zebra_cornered_windup:
			kick_windup = -1.0
			kick_cd = cfg.zebra_cornered_cooldown
			if kick_target and is_instance_valid(kick_target) and kick_target.alive and not a.is_held():
				if a.global_position.distance_to(kick_target.global_position) <= cfg.zebra_cornered_range + kick_target.radius:
					CombatResolver.apply_damage(kick_target, cfg.zebra_kick_damage, a, &"kick")
					eco.on_kick(a, kick_target)
			kick_target = null
		return
	if _routine():
		drink_timer -= dt
	match state:
		S.GRAZE:
			if graze_wait > 0.0:
				graze_wait -= dt
				a.desired_velocity = Vector2.ZERO
			else:
				var spd = land * cfg.routine_speed_mult
				if is_zebra:
					spd = _cohesive_speed(spd)
				if _move_to(graze_target, spd) or graze_timer <= 0.0:
					graze_wait = eco.rng.randf_range(0.6, 1.3)
					graze_timer = eco.rng.randf_range(2.0, 4.0)
					_pick_graze()
				if is_zebra:
					_apply_cohesion()
			if drink_timer <= 0.0:
				state = S.TRAVEL_TO_WATER
				depart_delay = group_index * 0.4
				drink_target = _nearest_spot() + drink_offset
				if TerrainQuery.at(drink_target) == TerrainQuery.DEEP:
					drink_target = _nearest_spot()
		S.TRAVEL_TO_WATER:
			if depart_delay > 0.0:
				depart_delay -= dt
				a.desired_velocity = Vector2.ZERO
			elif _move_to(drink_target, land * _travel_mult(), 8.0):
				state = S.DRINK
				drink_time = _drink_duration()
		S.DRINK:
			a.desired_velocity = Vector2.ZERO
			var cx = TerrainQuery.center_x(a.global_position.y)
			a.desired_facing = (Vector2(cx, a.global_position.y) - a.global_position).angle()
			drink_time -= dt
			if drink_time <= 0.0:
				state = S.RETURN
				drink_timer = _next_drink_interval()
		S.RETURN:
			if _move_to(home, land * cfg.routine_speed_mult, 12.0):
				state = S.GRAZE
				_pick_graze()
		S.FLEE:
			var th = _threats()
			if th.is_empty():
				threat_lost += dt
			else:
				threat_lost = 0.0
				threat_dist = th[0]["dist"]
			if threat_lost >= _lost_time() or (th.size() == 1 and threat_dist > 150.0):
				state = S.RETURN
			a.spend_stamina(cfg.flee_cost_herbivore * dt)
			if a.stamina <= 0.0:
				a.exhausted = true
			var m = cfg.exhausted_flee_mult if a.exhausted else 1.0
			var dir = flee_dir
			if a.terrain == TerrainQuery.DEEP:
				dir = TerrainQuery.dry_direction(a.global_position)
			a.desired_velocity = dir * a.terrain_max_speed() * m
			a.desired_facing = dir.angle()
	# never deliberately walk into deep water on routine movement
	if _routine() and a.desired_velocity.length_squared() > 0.0:
		var ahead = a.global_position + a.desired_velocity.normalized() * (a.radius + 4.0)
		if TerrainQuery.at(ahead) == TerrainQuery.DEEP:
			a.desired_velocity = TerrainQuery.dry_direction(a.global_position) * a.desired_velocity.length()
	if a.terrain == TerrainQuery.DEEP and state != S.FLEE:
		# emergency swim even when routine (e.g. after being dropped)
		var dd = TerrainQuery.dry_direction(a.global_position)
		a.desired_velocity = dd * a.terrain_max_speed()
		a.desired_facing = dd.angle()


func _nearest_spot() -> Vector2:
	var best: Vector2 = drink_spots[0]
	for s in drink_spots:
		if a.global_position.distance_to(s) < a.global_position.distance_to(best):
			best = s
	return best


func _group_center() -> Vector2:
	var c = Vector2.ZERO
	var n = 0
	for o in eco.animals:
		if o.alive and o.species == a.species and o.controller and o.controller.group_id == group_id:
			c += o.global_position
			n += 1
	return c / n if n > 0 else home


func _cohesive_speed(spd: float) -> float:
	return spd


func _apply_cohesion() -> void:
	if a.desired_velocity.length_squared() < 0.01:
		return
	var to_c = _group_center() - a.global_position
	if to_c.length() < 6.0:
		return
	var sp = a.desired_velocity.length()
	var d = (a.desired_velocity.normalized() * 0.8 + to_c.normalized() * 0.2).normalized()
	a.desired_velocity = d * sp
