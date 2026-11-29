class_name FishAI
extends RefCounted
## Fish state machine: interception challenge (spec 7.1).

enum S { SCHOOL, FLEE, RECOVER, GRAPPLED, DEAD }
const NAMES := ["SCHOOL", "FLEE", "RECOVER", "GRAPPLED", "DEAD"]

var a: Animal
var eco
var cfg: BalanceConfig
var state: int = S.SCHOOL
var school_id: int = 0
var anchor: Vector2
var wander_target: Vector2
var wander_timer: float = 0.0
var flee_heading: float = 0.0
var flee_timer: float = 0.0
var threat_lost: float = 0.0
var recover_timer: float = 0.0
var steer: Vector2 = Vector2.ZERO


func _init(p_animal: Animal, p_school: int, p_anchor: Vector2) -> void:
	a = p_animal
	eco = a.eco
	cfg = a.cfg
	school_id = p_school
	anchor = p_anchor
	wander_target = a.global_position


func state_name() -> String:
	return NAMES[state]


func on_grabbed() -> void:
	state = S.GRAPPLED


func on_released() -> void:
	state = S.FLEE
	threat_lost = 0.0
	flee_timer = 0.0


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
		if state != S.FLEE:
			state = S.FLEE
			flee_timer = 0.0
		threat_lost = 0.0
		var away: Vector2 = (a.global_position - th[0]["pos"])
		if away.length_squared() < 0.01:
			away = Vector2.from_angle(a.facing)
		if flee_timer <= 0.0:
			var jitter = deg_to_rad(eco.rng.randf_range(-35.0, 35.0))
			flee_heading = _water_heading(away.angle() + jitter)
			flee_timer = eco.rng.randf_range(0.22, 0.40)
	elif state == S.FLEE:
		pass  # threat_lost advanced in tick
	if state == S.SCHOOL:
		_school_steer()


func _water_heading(h: float) -> float:
	for i in 9:
		var step = deg_to_rad(20.0) * ceili(i / 2.0) * (1 if i % 2 == 0 else -1)
		var p = a.global_position + Vector2.from_angle(h + step) * 20.0
		if TerrainQuery.is_water(p) and TerrainQuery.in_bounds(p, a.radius):
			return h + step
	# blocked: toward centerline
	var cx = TerrainQuery.center_x(a.global_position.y)
	return (Vector2(cx, a.global_position.y) - a.global_position).angle()


func _school_steer() -> void:
	var coh = Vector2.ZERO
	var sep = Vector2.ZERO
	var near = []
	for o in eco.animals:
		if o == a or not o.alive or not o.is_fish() or o.controller == null:
			continue
		var d: float = a.global_position.distance_to(o.global_position)
		if o.controller.school_id == school_id and d <= 32.0:
			near.append([d, o])
		if d < 6.0 and d > 0.001:
			sep += (a.global_position - o.global_position) / d
	near.sort_custom(func(x, y): return x[0] < y[0])
	if not near.is_empty():
		var c = Vector2.ZERO
		var n = mini(3, near.size())
		for i in n:
			c += near[i][1].global_position
		coh = (c / n - a.global_position).normalized()
	var wand = (wander_target - a.global_position)
	wand = wand.normalized() if wand.length() > 2.0 else Vector2.ZERO
	steer = coh * 0.20 + sep.normalized() * 0.30 + wand * 0.50
	var lat = TerrainQuery.lateral(a.global_position)
	if absf(lat) > cfg.shallow_half_width - 8.0:
		steer += Vector2(-signf(lat), 0) * 0.6


func _pick_wander() -> void:
	var to_anchor = anchor - a.global_position
	for i in 8:
		var ang = eco.rng.randf_range(-PI, PI)
		if to_anchor.length() > 40.0:
			ang = to_anchor.angle() + eco.rng.randf_range(-0.8, 0.8)
		var p: Vector2 = a.global_position + Vector2.from_angle(ang) * eco.rng.randf_range(12.0, 28.0)
		if TerrainQuery.is_water(p) and TerrainQuery.in_bounds(p, 4):
			wander_target = p
			return


func tick(dt: float) -> void:
	if not a.alive or state == S.GRAPPLED:
		a.desired_velocity = Vector2.ZERO
		return
	var maxs = a.terrain_max_speed()
	if a.terrain == TerrainQuery.LAND:
		# stranded: flop toward water
		var dir = TerrainQuery.deeper_direction(a.global_position)
		a.desired_velocity = dir * cfg.fish_flop_speed
		a.desired_facing = dir.angle()
		return
	if a.exhausted and a.stamina > cfg.exhausted_recover_threshold:
		a.exhausted = false
	match state:
		S.SCHOOL:
			wander_timer -= dt
			if wander_timer <= 0.0:
				wander_timer = eco.rng.randf_range(0.8, 1.6)
				_pick_wander()
			var v = steer.normalized() * maxs * cfg.fish_routine_mult if steer.length() > 0.05 else Vector2.ZERO
			a.desired_velocity = v
			if v.length() > 1.0:
				a.desired_facing = v.angle()
		S.FLEE:
			flee_timer -= dt
			if _threats().is_empty():
				threat_lost += dt
				if threat_lost >= 0.8:
					state = S.RECOVER
					recover_timer = 0.8
			a.spend_stamina(cfg.flee_cost_fish * dt)
			if a.stamina <= 0.0:
				a.exhausted = true
			var m = cfg.exhausted_flee_mult if a.exhausted else 1.0
			a.desired_facing = flee_heading
			a.desired_velocity = Vector2.from_angle(a.facing) * maxs * m
		S.RECOVER:
			recover_timer -= dt
			a.desired_velocity = Vector2.from_angle(a.facing) * maxs * 0.5
			if not TerrainQuery.is_water(a.global_position + a.desired_velocity.normalized() * 12.0):
				a.desired_facing = _water_heading(a.facing)
			if recover_timer <= 0.0:
				state = S.SCHOOL
				wander_timer = 0.0
	_stay_in_water()


## Fish never voluntarily leave water: redirect any heading that would reach land.
func _stay_in_water() -> void:
	var v = a.desired_velocity
	if v.length_squared() < 0.01:
		return
	var probe = a.global_position + v.normalized() * (a.radius + 6.0)
	if TerrainQuery.is_water(probe):
		return
	var h = _water_heading(v.angle())
	if state == S.FLEE:
		flee_heading = h
	a.desired_facing = h
	a.desired_velocity = Vector2.from_angle(h) * v.length()
	# kill the landward component of current momentum
	var lat = TerrainQuery.lateral(a.global_position)
	if signf(a.velocity.x) == signf(lat):
		a.velocity.x *= 0.5
