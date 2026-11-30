class_name FishAI
extends RefCounted
## Fish: needs-driven schooling forager and interception challenge (Ecosystem Spec 6.3).
## Steering = school cohesion 20% + separation 30% + goal/wander 50%. Fish never
## choose a route out of the water; flight disrupts cohesion, then they regroup.

enum S { SCHOOL, FLEE, RECOVER, GRAPPLED, DEAD, FORAGE, SEEK_FOOD, REST, REGROUP, MIGRATE }
const NAMES := ["SCHOOL", "FLEE", "RECOVER", "GRAPPLED", "DEAD", "FORAGE", "SEEK_FOOD", "REST", "REGROUP", "MIGRATE"]

var a: Animal
var eco
var cfg: BalanceConfig
var ec: EcologyConfig
var brain: EcoBrain
var state: int = S.SCHOOL
var school_id: int = 0
var anchor: Vector2
var pinned: bool = false
var wander_target: Vector2
var wander_timer: float = 0.0
var flee_heading: float = 0.0
var flee_timer: float = 0.0
var threat_lost: float = 0.0
var recover_timer: float = 0.0
var steer: Vector2 = Vector2.ZERO
var migrate_gate = null
var escaped_at: float = -99.0


func _init(p_animal: Animal, p_group, p_anchor: Vector2) -> void:
	a = p_animal
	eco = a.eco
	cfg = a.cfg
	ec = eco.eco_cfg
	brain = EcoBrain.new(a, ec)
	school_id = p_group.id if p_group else 0
	anchor = p_anchor
	wander_target = a.global_position


func state_name() -> String:
	return NAMES[state]


func intent_name() -> String:
	return String(brain.intent)


func on_grabbed() -> void:
	state = S.GRAPPLED
	a.activity_site = null


func on_released() -> void:
	state = S.FLEE
	threat_lost = 0.0
	flee_timer = 0.0


func _threats() -> Array:
	return Perception.remembered(a, func(o: Animal): return Relations.is_threat(a, o))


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
			a.activity_site = null
			brain.force(brain.cand(&"flee", 999.0, th[0]["animal"], th[0]["pos"], "flee"))
		threat_lost = 0.0
		var away: Vector2 = (a.global_position - th[0]["pos"])
		if away.length_squared() < 0.01:
			away = Vector2.from_angle(a.facing)
		if flee_timer <= 0.0:
			var jitter = deg_to_rad(a.ai_rng.randf_range(-35.0, 35.0))
			flee_heading = _water_heading(away.angle() + jitter)
			flee_timer = a.ai_rng.randf_range(0.22, 0.40)
		return
	if state == S.FLEE or state == S.RECOVER:
		return
	a.fear = maxf(0.0, a.fear - ec.fear_decay * cfg.perception_interval)
	if not pinned:
		_decide()
	_school_steer()


func _decide() -> void:
	var cands: Array = []
	var hab = eco.habitat
	var g = a.group
	var shared = g.shared_site if g and eco.sim_time < g.shared_until else null
	if a.hunger > ec.need_eligible or (brain.intent == &"forage" and a.hunger > ec.need_satisfied) \
			or (shared and a.hunger > ec.need_satisfied + 5.0):
		var opts = []
		for id in a.known_sites.keys():
			if hab.sites[id].kind == &"aquatic":
				opts.append(hab.sites[id])
		if shared and not opts.has(shared):
			opts.append(shared)
		for s in opts:
			var units = EcoMemory.known_units(a, s)
			var active = brain.key == "forage%d" % s.id
			if units < ec.patch_min_units and not (active and s.stock > 0.0):
				continue
			var sc = a.hunger + brain.urg(a.hunger) - brain.travel_cost(s.pos) - brain.risk_cost(s.pos)
			if shared == s:
				sc += 8.0 * a.traits["social"]
			cands.append(brain.cand(&"forage", sc, s, s.pos, "forage%d" % s.id))
	var rest_ok = a.fatigue > ec.rest_eligible or (brain.intent == &"rest" and a.fatigue > ec.need_satisfied) \
			or (eco.sim_time - escaped_at < 20.0 and a.fatigue > ec.rest_after_escape)
	if rest_ok:
		for id in a.known_sites.keys():
			var s = hab.sites[id]
			if s.kind == &"deep":
				var sc = a.fatigue + brain.urg(a.fatigue) - brain.travel_cost(s.pos) - brain.risk_cost(s.pos)
				cands.append(brain.cand(&"rest", sc, s, s.pos, "rest%d" % s.id))
	if g and g.leader != a:
		var d = a.global_position.distance_to(g.center)
		if d > ec.follow_dist_fish:
			cands.append(brain.cand(&"regroup", clampf(d / 3.0, 0.0, 60.0) * a.traits["social"] - brain.risk_cost(g.center), null, g.center, "regroup"))
	cands.append(brain.cand(&"explore", 18.0 - brain.risk_cost(a.global_position), null, a.global_position, "explore"))
	if migrate_gate:
		cands.append(brain.cand(&"migrate", ec.relocate_utility, migrate_gate, migrate_gate.pos, "migrate"))
	if brain.choose(cands, cfg.perception_interval):
		match brain.intent:
			&"forage": state = S.SEEK_FOOD
			&"rest": state = S.REST
			&"regroup": state = S.REGROUP
			&"migrate": state = S.MIGRATE
			_: state = S.SCHOOL
		a.activity_site = null
	if g and g.leader == a and brain.intent == &"forage":
		g.shared_site = brain.target
		g.shared_kind = &"forage"
		g.shared_until = eco.sim_time + 15.0


func _water_heading(h: float) -> float:
	for i in 9:
		var step = deg_to_rad(20.0) * ceili(i / 2.0) * (1 if i % 2 == 0 else -1)
		var p = a.global_position + Vector2.from_angle(h + step) * 20.0
		if TerrainQuery.is_water(p) and TerrainQuery.in_bounds(p, a.radius):
			return h + step
	var cx = TerrainQuery.center_x(a.global_position.y)
	return (Vector2(cx, a.global_position.y) - a.global_position).angle()


func _school_steer() -> void:
	var coh = Vector2.ZERO
	var sep = Vector2.ZERO
	var near = []
	var cands: Array = eco.spatial.query(a.global_position, 32.0) if eco.spatial else eco.animals
	for o in cands:
		if o == a or not o.alive or not o.is_fish():
			continue
		var d: float = a.global_position.distance_to(o.global_position)
		if o.group == a.group and a.group != null and d <= 32.0:
			near.append([d, o])
		if d < 6.0 and d > 0.001:
			sep += (a.global_position - o.global_position) / d
	near.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1].entity_id < y[1].entity_id))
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
	if absf(lat) > TerrainQuery.wet_half(a.global_position.y) - 8.0:
		steer += Vector2(-signf(lat), 0) * 0.6


## Goal point for the 50% goal/wander term.
func _goal_point() -> Vector2:
	match state:
		S.SEEK_FOOD, S.FORAGE, S.REST:
			var s = brain.target
			if s is HabitatMap.Site:
				if a.global_position.distance_to(s.pos) > s.radius * 0.8:
					return s.pos
				return _wander_near(s.pos, s.radius * 0.8)
		S.REGROUP:
			if a.group:
				return a.group.center
		S.MIGRATE:
			if migrate_gate:
				return migrate_gate.pos
	var g = a.group
	var c = anchor
	if g and g.leader and g.leader != a and is_instance_valid(g.leader):
		c = g.center
	return _wander_near(c if a.global_position.distance_to(c) > 40.0 else a.global_position, 28.0)


func _wander_near(c: Vector2, r: float) -> Vector2:
	if a.global_position.distance_to(wander_target) > 3.0 and wander_target.distance_to(c) <= r + 4.0:
		return wander_target
	for i in 8:
		var p: Vector2 = c + Vector2.from_angle(a.ai_rng.randf_range(-PI, PI)) * a.ai_rng.randf_range(0.0, r)
		if TerrainQuery.is_water(p) and TerrainQuery.in_bounds(p, 4):
			return p
	return c


func tick(dt: float) -> void:
	a.activity = &""
	if not a.alive or state == S.GRAPPLED:
		a.desired_velocity = Vector2.ZERO
		if state == S.GRAPPLED:
			a.activity = &"combat"
		return
	var maxs = a.terrain_max_speed()
	if a.terrain == TerrainQuery.LAND:
		var dir = TerrainQuery.deeper_direction(a.global_position)
		a.desired_velocity = dir * cfg.fish_flop_speed
		a.desired_facing = dir.angle()
		return
	if a.exhausted and a.stamina > cfg.exhausted_recover_threshold:
		a.exhausted = false
	match state:
		S.FLEE:
			a.activity = &"flee"
			flee_timer -= dt
			if _threats().is_empty():
				threat_lost += dt
				if threat_lost >= 0.8:
					state = S.RECOVER
					recover_timer = 0.8
					escaped_at = eco.sim_time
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
				state = S.REGROUP if a.group else S.SCHOOL
				brain.clear()
				wander_timer = 0.0
		_:
			wander_timer -= dt
			if wander_timer <= 0.0:
				wander_timer = a.ai_rng.randf_range(0.8, 1.6)
				wander_target = _goal_point()
			var s = brain.target
			var at_site = s is HabitatMap.Site and a.global_position.distance_to(s.pos) <= s.radius
			if state == S.SEEK_FOOD and at_site:
				state = S.FORAGE
			if state == S.FORAGE:
				a.activity = &"forage"
				a.activity_site = s
				if not (s is HabitatMap.Site) or s.stock <= 0.0 or a.hunger <= ec.need_satisfied:
					brain.clear()
					state = S.SCHOOL
					a.activity_site = null
			elif state == S.REST and at_site:
				a.activity = &"rest" if a.fear < 10.0 else &""
				if a.fatigue <= ec.need_satisfied:
					brain.clear()
					state = S.SCHOOL
			elif state == S.REGROUP and a.group and a.global_position.distance_to(a.group.center) < 16.0:
				state = S.SCHOOL
				brain.clear()
			var mult = cfg.fish_routine_mult * (0.5 if a.activity == &"rest" else 1.0)
			var v = steer.normalized() * maxs * mult if steer.length() > 0.05 else Vector2.ZERO
			a.desired_velocity = v
			if v.length() > 1.0:
				a.desired_facing = v.angle()
			var travelling = state == S.SEEK_FOOD or state == S.MIGRATE or state == S.REGROUP
			if travelling:
				a.activity = &"travel" if a.activity == &"" else a.activity
				# goal pull dominates while travelling between patches
				var to = brain.pos - a.global_position if state != S.MIGRATE else (migrate_gate.pos - a.global_position if migrate_gate else Vector2.ZERO)
				if state == S.REGROUP and a.group:
					to = a.group.center - a.global_position
				if to.length() > 2.0:
					var dir = (to.normalized() * 0.7 + steer * 0.3).normalized()
					a.desired_velocity = dir * maxs * cfg.fish_routine_mult
					a.desired_facing = dir.angle()
			if brain.stuck(dt, travelling):
				brain.clear()
				state = S.SCHOOL
	_stay_in_water()


## Fish never voluntarily leave water: redirect any heading that would reach land.
func _stay_in_water() -> void:
	var v = a.desired_velocity
	if v.length_squared() < 0.01:
		return
	# keep a margin from the bank: look ahead along the bend (tile edges are stair-stepped)
	var p1 = a.global_position + v.normalized() * (a.radius + 10.0)
	var m = absf(TerrainQuery.lateral(p1)) - (TerrainQuery.wet_half(p1.y) - 12.0)
	if m > 0.0:
		var inward = (Vector2(TerrainQuery.center_x(p1.y), p1.y) - a.global_position).normalized()
		var k = clampf(m / 8.0, 0.4, 1.0)
		var sp = v.length()
		v = (v.normalized() * (1.0 - k) + inward * k).normalized() * sp
		a.desired_velocity = v
		a.desired_facing = v.angle()
		if state == S.FLEE:
			flee_heading = v.angle()
	var probe = a.global_position + v.normalized() * (a.radius + 6.0)
	if TerrainQuery.is_water(probe):
		return
	var h = _water_heading(v.angle())
	if state == S.FLEE:
		flee_heading = h
	a.desired_facing = h
	a.desired_velocity = Vector2.from_angle(h) * v.length()
	var lat = TerrainQuery.lateral(a.global_position)
	if signf(a.velocity.x) == signf(lat):
		a.velocity.x *= 0.5
