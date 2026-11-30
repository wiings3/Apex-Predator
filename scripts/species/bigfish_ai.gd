class_name BigfishAI
extends WildAI
## Predatory fish (Species Spec 8.3): patrols connected water near schools it has
## actually seen, approaches from deeper water, commits to a SHORT bounded pursuit,
## bites through the shared resolver and feeds from the real carcass. Prey that
## escapes into the margin shallows (too close to the bank for a big fish to follow)
## or outlasts the chase budget is abandoned and the fish moves to another patch.

const SHALLOW_MARGIN := 7.0      # px from the bank where a big fish will not strike
const PURSUIT_START := 34.0      # px: begin the committed burst
const BURST_MULT := 1.35         # burst speed over cruise (needs approval with the stats)
const NARROW_DEEP := 10.0        # px: channels with less deep water than this are not patrolled or chased into
var patrol: Vector2 = Vector2.INF
var patrol_t: float = 0.0


func _strategy_for(t: Animal) -> String:
	return "aquatic_pursuit" if Relations.live_food(a, t) > 0 else ""


## A fish hugging the bank is nearly impossible for a big fish to take.
func _adjust_estimate(t: Animal, _strat: String, est: Dictionary) -> void:
	if _bank_gap(t.global_position) < SHALLOW_MARGIN:
		est["p"] = float(est["p"]) * 0.3


func _bank_gap(q: Vector2) -> float:
	return TerrainQuery.wet_half(q.y) - absf(TerrainQuery.lateral(q))


func _hunt_extra() -> String:
	if h_target and _bank_gap(h_last) < SHALLOW_MARGIN - 2.0:
		return "shallows"
	if h_target and (TerrainQuery.deep_half(h_last.y) < NARROW_DEEP or _bank_gap(a.global_position) < 3.0):
		return "shallows"
	if h_target and a.global_position.distance_to(h_last) > 140.0:
		return "too_far"
	return ""


func _tick_hunt(dt: float) -> void:
	var t = h_target
	if t == null or not is_instance_valid(t):
		return
	var fresh = Perception.is_remembered(a, t) and eco.sim_time - float(a.memory[t.entity_id]["seen"]) < 0.21
	var tp = t.global_position if fresh else h_last
	var d = a.global_position.distance_to(tp)
	var reach = p.attack_reach + t.radius + a.radius
	if fresh and d <= reach - 1.0 and atk_cd <= 0.0:
		var ang = rad_to_deg(CombatResolver.angle_between(a.facing_vec(), tp - a.global_position))
		if ang <= 35.0:
			_start_attack(t, &"bite", S.HUNT)
			return
	if d <= PURSUIT_START or h_phase == "pursuit":
		# the committed burst: chase time counts against the budget from here on
		h_phase = "pursuit"
		var lead = tp + (t.velocity * 0.15 if fresh else Vector2.ZERO)
		# a short burst well above cruising speed: the fish's real edge, paid in stamina
		a.burst = BURST_MULT
		_go(lead, a.terrain_max_speed() * BURST_MULT)
		a.spend_stamina(cfg.flee_cost_herbivore * dt * 0.8)
		return
	# approach along the deeper side of the target, unhurried
	h_phase = "approach"
	var deeper = Vector2(TerrainQuery.center_x(tp.y), tp.y)
	var ap = tp + (deeper - tp).limit_length(14.0)
	if not SpeciesKit.terrain_ok(a, ap):
		ap = tp
	_go(ap, _travel_speed())


func _on_hunt_start() -> void:
	last_fail = ""


func _on_hunt_end() -> void:
	# a failed chase sends it to another patch rather than circling the same school
	if last_fail != "":
		patrol = Vector2.INF


# ---------------------------------------------------------------- routine: patrol
func _idle_point() -> Vector2:
	if patrol != Vector2.INF and eco.sim_time < patrol_t and SpeciesKit.terrain_ok(a, patrol):
		return patrol
	patrol = _pick_patrol()
	patrol_t = eco.sim_time + a.ai_rng.randf_range(6.0, 12.0)
	goal = patrol
	return patrol


## Deeper water near schools it remembers, else along the river near home.
func _pick_patrol() -> Vector2:
	var seen: Array = []
	for id in a.memory.keys():
		var o: Animal = a.memory[id]["animal"]
		if is_instance_valid(o) and o.alive and Relations.live_food(a, o) > 0:
			seen.append(a.memory[id]["pos"])
	var best = Vector2.INF
	var bs = -INF
	for i in 8:
		var y: float
		if i < 3 and not seen.is_empty():
			y = (seen[a.ai_rng.randi_range(0, seen.size() - 1)] as Vector2).y + a.ai_rng.randf_range(-20.0, 20.0)
		else:
			var base = home.y if a.global_position.distance_to(home) > 200.0 else a.global_position.y
			y = base + a.ai_rng.randf_range(-140.0, 140.0)
		y = clampf(y, 20.0, cfg.world_size.y - 20.0)
		var q = Vector2(TerrainQuery.center_x(y) + a.ai_rng.randf_range(-0.5, 0.5) * TerrainQuery.wet_half(y), y)
		if not SpeciesKit.terrain_ok(a, q):
			continue
		if TerrainQuery.deep_half(y) < NARROW_DEEP:
			continue                 # narrow channels strand big fish; keep to wider water
		var sc = -q.distance_to(a.global_position) / 60.0 - EcoMemory.risk_at(a, q) * 20.0
		for f in seen:
			if (f as Vector2).distance_to(q) < 50.0:
				sc += 2.0
		if sc > bs:
			bs = sc
			best = q
	return best if best != Vector2.INF else a.global_position


func _rest_point() -> Vector2:
	return _idle_point()


func _tick_routine(dt: float) -> bool:
	var q = _idle_point()
	if a.global_position.distance_to(q) <= 6.0:
		a.desired_velocity = Vector2.ZERO
		patrol_t = minf(patrol_t, eco.sim_time + 1.5)
		return false
	_go(q, _walk_speed())
	return true


func pose_override() -> int:
	if state == S.ATTACK and atk_t >= 0.0 and atk_t < p.attack_windup + 0.12:
		return 1
	return int(a.anim_time * 3.0) % 2 if a.velocity.length() >= 4.0 else 0
