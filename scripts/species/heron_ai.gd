class_name HeronAI
extends WildAI
## Heron (Species Spec 8.2): a quiet shoreline hunter. Chooses an unoccupied shallow
## stand near observed fish, waits 2-6 s scanning, makes ONE committed strike at a
## fish/frog actually within reach (it can miss), feeds through the carcass ledger, and
## flies to another shoreline site when a croc/hyena/lion comes too close. It never
## chases fish around the river and never strikes from the air.

var stand: Vector2 = Vector2.INF
var stand_wait: float = 0.0
var hunt_wait: float = 0.0


func _setup() -> void:
	side = 0   # birds may use either bank


func _strategy_for(t: Animal) -> String:
	return "wade_strike" if Relations.live_food(a, t) > 0 else ""


## A heron does not walk far for a fish: farther than a short wade is unlikely.
func _adjust_estimate(t: Animal, _strat: String, est: Dictionary) -> void:
	var d = a.global_position.distance_to(t.global_position)
	if d > 34.0:
		est["p"] = float(est["p"]) * 0.25


func _on_hunt_start() -> void:
	hunt_wait = 0.0


func _hunt_extra() -> String:
	if hunt_wait > 6.0:
		return "wait_timeout"
	if h_target and a.global_position.distance_to(h_last) > 40.0:
		return "too_far"
	return ""


func _tick_hunt(dt: float) -> void:
	var t = h_target
	if t == null or not is_instance_valid(t):
		return
	var fresh = Perception.is_remembered(a, t) and eco.sim_time - float(a.memory[t.entity_id]["seen"]) < 0.21
	var tp = t.global_position if fresh else h_last
	var reach = p.attack_reach + t.radius + a.radius
	var d = a.global_position.distance_to(tp)
	a.desired_facing = (tp - a.global_position).angle()
	if fresh and d <= reach - 1.0 and atk_cd <= 0.0:
		var ang = rad_to_deg(CombatResolver.angle_between(a.facing_vec(), tp - a.global_position))
		if ang <= 25.0:
			_start_attack(t, &"strike", S.HUNT)
			return
	var ap = SpeciesKit.approach_point(a, tp, p.attack_reach + t.radius - 2.0)
	if ap != Vector2.INF and a.global_position.distance_to(ap) > 3.0:
		h_phase = "approach"
		_go(ap, _walk_speed() * 0.6)      # slow wading step, not a chase
	else:
		h_phase = "wait"
		hunt_wait += dt
		a.desired_velocity = Vector2.ZERO


## One committed strike: hit or miss, then reconsider after the cooldown.
func _after_attack(t: Animal) -> void:
	if t and is_instance_valid(t) and t.alive:
		_fail_hunt("miss")
		return
	super._after_attack(t)


# ---------------------------------------------------------------- routine: stands
func _idle_point() -> Vector2:
	if stand == Vector2.INF or not _stand_ok(stand):
		stand = _pick_stand()
		stand_wait = a.ai_rng.randf_range(2.0, 6.0)
	return stand


func _rest_point() -> Vector2:
	return _idle_point()


func _stand_ok(q: Vector2) -> bool:
	if not SpeciesKit.terrain_ok(a, q):
		return false
	for o in eco.spatial.query(q, 20.0):
		if o != a and o.alive and o.species == a.species and o.global_position.distance_to(q) < 16.0:
			return false   # another heron already fishes here
	return true


## Shallow stands near real aquatic food or observed fish; seeded sampling.
func _pick_stand(avoid: Vector2 = Vector2.INF) -> Vector2:
	var best = Vector2.INF
	var bs = -INF
	var fish_seen: Array = []
	for id in a.memory.keys():
		var o: Animal = a.memory[id]["animal"]
		if is_instance_valid(o) and o.alive and Relations.live_food(a, o) > 0:
			fish_seen.append(a.memory[id]["pos"])
	for i in 10:
		var y: float
		if i < 4 and not eco.habitat.aquatic.is_empty():
			y = eco.habitat.aquatic[a.ai_rng.randi_range(0, eco.habitat.aquatic.size() - 1)].pos.y + a.ai_rng.randf_range(-30.0, 30.0)
		else:
			y = a.global_position.y + a.ai_rng.randf_range(-160.0, 160.0)
		y = clampf(y, 20.0, cfg.world_size.y - 20.0)
		var sd = -1.0 if a.ai_rng.randf() < 0.5 else 1.0
		var q = Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) - a.ai_rng.randf_range(3.0, 12.0)), y)
		if not _stand_ok(q):
			continue
		if avoid != Vector2.INF and q.distance_to(avoid) < 120.0:
			continue
		var sc = -q.distance_to(a.global_position) / 40.0 - EcoMemory.risk_at(a, q) * 20.0
		for f in fish_seen:
			if (f as Vector2).distance_to(q) < 60.0:
				sc += 3.0
		if sc > bs:
			bs = sc
			best = q
	return best if best != Vector2.INF else a.global_position


func _tick_routine(dt: float) -> bool:
	if stand == Vector2.INF:
		stand = _idle_point()
	var d = a.global_position.distance_to(stand)
	if d > 110.0 and "flight" in p.modes:
		_takeoff(stand, S.ROUTINE)        # fly between sites, not through them
		return false
	if d > 3.0:
		_go(stand, _walk_speed())
		return true
	a.desired_velocity = Vector2.ZERO
	stand_wait -= dt
	if a.fatigue > ec.rest_eligible:
		a.activity = &"rest"
	if stand_wait <= 0.0:
		# nothing accessible here: reposition (the decision tick picks hunts first)
		stand = _pick_stand(stand)
		stand_wait = a.ai_rng.randf_range(2.0, 6.0)
		explore_until = -1.0
	return false


# ---------------------------------------------------------------- escape: take flight
func _begin_escape() -> void:
	var dest = _pick_stand(a.global_position)
	if dest.distance_to(a.global_position) < 100.0:
		dest = _far_site()
	if _takeoff(dest, S.ROUTINE):
		stand = dest
		a.fear = maxf(a.fear, ec.fear_direct)
		brain.force(brain.cand(&"flee", 999.0, threat, dest, "flee"))
		return
	super._begin_escape()


func _far_site() -> Vector2:
	for i in 8:
		var y = clampf(a.global_position.y + (1.0 if a.ai_rng.randf() < 0.5 else -1.0) * a.ai_rng.randf_range(140.0, 300.0), 20.0, cfg.world_size.y - 20.0)
		var sd = -1.0 if a.ai_rng.randf() < 0.5 else 1.0
		var q = Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) - 6.0), y)
		if _stand_ok(q):
			return q
	return home


func _escape_think() -> void:
	if state == S.FLEE:
		super._escape_think()


func _escape_over() -> bool:
	return state != S.FLEE or super._escape_over()


func _landing_site(not_here: Vector2 = Vector2.INF) -> Vector2:
	var q = _pick_stand(not_here)
	stand = q
	return q


func _flight_think() -> void:
	pass


# ---------------------------------------------------------------- poses (read-only)
func pose_override() -> int:
	if a.airborne or state == S.TAKEOFF or state == S.LAND:
		return 3
	if state == S.ATTACK and atk_t >= 0.0 and atk_t < p.attack_windup + 0.12:
		return 2
	if a.velocity.length() >= 2.0:
		return int(a.anim_time * 4.0) % 2
	return 0
