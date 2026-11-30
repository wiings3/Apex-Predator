class_name FrogAI
extends WildAI
## Frog (Species Spec 8.8): sits still at a shore/reed/insect spot, moves only in short
## hops, snaps up insects from the real patch stock, and relocates when a patch runs
## low. On a threat it picks cover by direction and kind: from a land/shore hunter it
## dives into the water, from a fish it hops up the bank. Then it stays still,
## concealed (never invisible), and resumes once fear has faded.

const HOP_TIME := 0.16
var hop_t: float = 0.0
var pause_t: float = 0.0
var hide_t: float = 0.0


func _setup() -> void:
	side = 0


func _strategy_for(_t: Animal) -> String:
	return ""


## Movement in hops: any travel request becomes a burst, then a still pause.
func tick(dt: float) -> void:
	super.tick(dt)
	if not a.alive or a.is_held():
		return
	var v = a.desired_velocity
	if v.length() < 0.5:
		hop_t = 0.0
		return
	if hop_t > 0.0:
		hop_t -= dt
		a.desired_velocity = v.normalized() * a.terrain_max_speed()
		if hop_t <= 0.0:
			var fleeing = state == S.FLEE
			pause_t = a.ai_rng.randf_range(0.08, 0.2) if fleeing else a.ai_rng.randf_range(0.5, 1.6)
		return
	if pause_t > 0.0:
		pause_t -= dt
		a.desired_velocity = Vector2.ZERO
		return
	hop_t = HOP_TIME
	a.desired_velocity = v.normalized() * a.terrain_max_speed()


func _idle_point() -> Vector2:
	if eco.sim_time <= explore_until:
		return goal
	explore_until = eco.sim_time + a.ai_rng.randf_range(10.0, 20.0)
	# nearest insect patch with stock, else a shore spot near home
	var best = Vector2.INF
	var bd = INF
	for s in eco.habitat.insects:
		if s.stock < 1.0:
			continue
		var d = s.pos.distance_to(a.global_position)
		if d < bd and d < 160.0 and SpeciesKit.terrain_ok(a, s.pos):
			bd = d
			best = s.pos + Vector2(a.ai_rng.randf_range(-6.0, 6.0), a.ai_rng.randf_range(-6.0, 6.0))
	if best == Vector2.INF or not SpeciesKit.terrain_ok(a, best):
		for i in 10:
			var y = clampf(home.y + a.ai_rng.randf_range(-60.0, 60.0), 20.0, cfg.world_size.y - 20.0)
			var sd = signf(TerrainQuery.lateral(home)) if TerrainQuery.lateral(home) != 0.0 else 1.0
			var q = Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) + a.ai_rng.randf_range(-4.0, 8.0)), y)
			if SpeciesKit.terrain_ok(a, q):
				best = q
				break
	goal = best if best != Vector2.INF else a.global_position
	return goal


func _rest_point() -> Vector2:
	return _idle_point()


# ---------------------------------------------------------------- escape: water or bank
func _pick_flee_dir() -> void:
	if threat == null or not is_instance_valid(threat):
		super._pick_flee_dir()
		return
	var tp = threat.global_position
	var land_side = signf(TerrainQuery.lateral(a.global_position))
	if land_side == 0.0:
		land_side = 1.0
	var into_water = Vector2(-land_side, 0.0)
	var up_bank = Vector2(land_side, 0.0)
	var threat_in_water = TerrainQuery.is_water(tp) and not (threat.profile and threat.profile.body == &"bird")
	var fish_threat = threat.is_aquatic()
	var dir: Vector2
	if fish_threat or threat_in_water:
		dir = up_bank                         # never dive toward a fish or a swimming croc
	else:
		dir = into_water                      # from a heron/monitor/hyena on the shore: dive
	# bias away from the threat along the bank as well
	var away = (a.global_position - tp).normalized()
	dir = (dir * 1.0 + Vector2(0.0, away.y) * 0.6).normalized()
	flee_dir = _legal_dir(dir, true)


func _tick_escape(dt: float) -> void:
	# hop a short way, then sit tight and concealed while the threat is still near
	if flee_t > 0.9:
		a.desired_velocity = Vector2.ZERO
		a.activity = &"hide"
		hide_t += dt
		return
	super._tick_escape(dt)


func _escape_think() -> void:
	if threat:
		calm_t = 0.0
		if flee_t <= 0.9 or threat_d < p.danger_radius * 0.5:
			if flee_t > 0.9:
				flee_t = 0.0                   # still too close: another short hop
			_pick_flee_dir()


func _escape_over() -> bool:
	return super._escape_over() and calm_t >= 2.5


func _end_escape() -> void:
	hide_t = 0.0
	super._end_escape()


func pose_override() -> int:
	if hop_t > 0.0:
		return 1
	if a.activity == &"forage":
		return 2
	return 0
