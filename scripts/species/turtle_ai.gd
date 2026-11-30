class_name TurtleAI
extends WildAI
## Turtle (Species Spec 8.9): slow, defended wildlife. Forages real aquatic plants,
## swims, and basks at dry bank spots. On an immediate threat it retracts into its
## shell and stops (defensive modifiers apply only in that state), or slips into the
## water if it is already in or right beside it. It reconsiders every second, emerges
## after 2 s with no detected threat, and under prolonged danger makes for reachable
## water when that is feasible.

const SHELL_R := 0.6          # share of danger radius that triggers the shell
var shell_t: float = 0.0
var quiet_t: float = 0.0
var reconsider: float = 0.0
var bask: Vector2 = Vector2.INF


func _setup() -> void:
	side = 0


func _strategy_for(_t: Animal) -> String:
	return ""


func _rest_point() -> Vector2:
	# basking: dry bank right at the water's edge, near home
	if bask != Vector2.INF and SpeciesKit.terrain_ok(a, bask) and TerrainQuery.at(bask) == TerrainQuery.LAND:
		return bask
	for i in 12:
		var y = clampf(home.y + a.ai_rng.randf_range(-50.0, 50.0), 20.0, cfg.world_size.y - 20.0)
		var sd = signf(TerrainQuery.lateral(home)) if TerrainQuery.lateral(home) != 0.0 else 1.0
		var q = Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) + a.ai_rng.randf_range(3.0, 9.0)), y)
		if SpeciesKit.terrain_ok(a, q) and TerrainQuery.at(q) == TerrainQuery.LAND:
			bask = q
			return q
	return home


func _idle_point() -> Vector2:
	if eco.sim_time <= explore_until:
		return goal
	explore_until = eco.sim_time + a.ai_rng.randf_range(10.0, 18.0)
	for i in 10:
		var q = home + Vector2(a.ai_rng.randf_range(-40.0, 40.0), a.ai_rng.randf_range(-70.0, 70.0))
		if SpeciesKit.terrain_ok(a, q) and TerrainQuery.is_water(q):
			goal = q
			return q
	goal = a.global_position
	return goal


# ---------------------------------------------------------------- shell defence
func _needs_escape() -> bool:
	return threat != null and (threat_d <= p.danger_radius * SHELL_R or state == S.SHELL)


func _begin_escape() -> void:
	var in_water = TerrainQuery.is_water(a.global_position) and TerrainQuery.at(a.global_position) == TerrainQuery.DEEP
	if in_water and not (threat and threat.is_aquatic()):
		super._begin_escape()               # already swimming: dive away
		return
	_enter_shell()


func _enter_shell() -> void:
	state = S.SHELL
	a.shell = true
	shell_t = 0.0
	quiet_t = 0.0
	reconsider = 1.0
	a.desired_velocity = Vector2.ZERO
	brain.force(brain.cand(&"flee", 999.0, threat, a.global_position, "shell"))
	_ev("shell", {"threat": threat.entity_id if threat else 0})


func _escape_think() -> void:
	if state != S.SHELL:
		super._escape_think()
		return
	shell_t += cfg.perception_interval
	reconsider -= cfg.perception_interval
	if threat:
		quiet_t = 0.0
	else:
		quiet_t += cfg.perception_interval
	if reconsider > 0.0:
		return
	reconsider = 1.0                        # reconsider once a second
	if threat and shell_t >= 4.0 and not a.is_held():
		# prolonged danger: make for reachable water if it is close and away from the threat
		var wq = _water_retreat()
		if wq != Vector2.INF:
			a.shell = false
			state = S.FLEE
			flee_t = 0.0
			a.emergency = true
			flee_dir = (wq - a.global_position).normalized()
			_ev("shell_retreat", {})


func _water_retreat() -> Vector2:
	var sd = signf(TerrainQuery.lateral(a.global_position))
	var y = a.global_position.y
	var q = Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) - 8.0), y)
	if a.global_position.distance_to(q) > 30.0:
		return Vector2.INF
	if threat and (q - a.global_position).dot(threat.global_position - a.global_position) > 0.0 and threat.global_position.distance_to(q) < 20.0:
		return Vector2.INF
	return q


func _escape_over() -> bool:
	if state == S.SHELL:
		return quiet_t >= 2.0                # emerge after 2 s with no detected threat
	return super._escape_over()


func _end_escape() -> void:
	if state == S.SHELL:
		_ev("shell_end", {"t": snappedf(shell_t, 0.1)})
	super._end_escape()


func _held_think() -> void:
	# caught: it retracts (the defensive state applies only while shelled)
	if not a.shell:
		a.shell = true
		state = S.SHELL
		shell_t = 0.0
		quiet_t = 0.0


func pose_override() -> int:
	if a.shell:
		return 2
	if a.velocity.length() >= 1.0:
		return int(a.anim_time * 2.0) % 2
	return 0
