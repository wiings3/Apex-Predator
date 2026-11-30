class_name MonitorAI
extends LandPredatorAI
## Monitor lizard (Species Spec 8.11): small shoreline predator. Forages insects on the
## shore and hunts nearby frogs: pause and observe, approach in short moves, a brief
## strike/pursuit, then feed. Seeks water or flees from larger predators; never
## steals from lions (no carrion in its diet) and never chases flying birds.

var look_t: float = 0.0


func _setup() -> void:
	super._setup()
	chase_dist = 16.0
	outrun_t = 0.8


func _strategy_for(t: Animal) -> String:
	if t.airborne or Relations.live_food(a, t) == 0:
		return ""
	return "hop_strike"


## A frog sitting close by is the opportunity it waits for: worth more than grubbing.
func _hunt_bonus(t: Animal) -> float:
	return 15.0 if a.global_position.distance_to(t.global_position) <= 45.0 else 0.0


## Pause-and-observe approach: short moves with still scans in between.
func _approach(_t: Animal, tp: Vector2, _d: float, dt: float) -> void:
	h_phase = "approach"
	look_t += dt
	var cyc = fmod(look_t, 1.4)
	if cyc > 0.9:
		a.desired_velocity = Vector2.ZERO    # head up, watching
		a.desired_facing = (tp - a.global_position).angle()
		return
	var ap = SpeciesKit.approach_point(a, tp, p.attack_reach + 2.0)
	if ap != Vector2.INF:
		_go(ap, _travel_speed())


func _on_hunt_start() -> void:
	look_t = 0.0


func _predator_extra() -> String:
	if eco.sim_time - h_start > 12.0:
		return "timeout"
	return ""


## Flee: water if it is close, otherwise away over land.
func _pick_flee_dir() -> void:
	super._pick_flee_dir()
	if threat == null or not is_instance_valid(threat) or TerrainQuery.is_water(threat.global_position):
		return
	var sd = signf(TerrainQuery.lateral(a.global_position))
	var y = a.global_position.y
	var wq = Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) - 4.0), y)
	if a.global_position.distance_to(wq) < 40.0 and (wq - a.global_position).dot(threat.global_position - a.global_position) <= 0.0:
		flee_dir = _legal_dir((wq - a.global_position).normalized(), true)


func pose_override() -> int:
	if state == S.ATTACK and atk_t >= 0.0 and atk_t < p.attack_windup + 0.1:
		return 2
	if a.velocity.length() >= 2.0:
		return int(a.anim_time * 5.0) % 2
	return 0
