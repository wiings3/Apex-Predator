class_name LionAI
extends LandPredatorAI
## Lion (Species Spec 8.6): rests a lot, regroups with its pride, scans for prey and
## approaches an observed herd slowly (a stalk), picks a vulnerable or isolated
## individual, then makes ONE short committed chase. Pounce/bite through the shared
## resolver, feeds from real portions, defends its kill against local scavengers and
## breaks off when the herd outruns it. Never follows prey into deep water.

const STALK_MULT := 0.35
var defend_cc = null


func _setup() -> void:
	super._setup()
	chase_dist = 38.0          # a lion must get close before it bursts
	chase_mult = 1.0
	outrun_t = 1.2


## Prefer the weak, slow or isolated member of a herd (observed state only).
func _hunt_bonus(t: Animal) -> float:
	var b = 0.0
	if t.hp_frac() < 0.6 or t.exhausted:
		b += 12.0
	if t.group:
		var near = 0
		for m in t.group.members:
			if m != t and is_instance_valid(m) and m.alive and m.global_position.distance_to(t.global_position) < 40.0:
				near += 1
		if near == 0:
			b += 8.0
	return b


## The stalk: slow, low approach that does not spend the chase budget.
func _approach(t: Animal, tp: Vector2, d: float, _dt: float) -> void:
	h_phase = "stalk"
	var ap = SpeciesKit.approach_point(a, tp, p.attack_reach + 4.0)
	if ap == Vector2.INF:
		a.desired_velocity = Vector2.ZERO
		return
	var spd = a.terrain_max_speed() * (STALK_MULT if t.fear < 30.0 else 0.6)
	_go(ap, spd)
	a.activity = &"stalk"


## A long stalk that never closes is abandoned too (no run-long pursuit).
func _predator_extra() -> String:
	if h_phase == "stalk" and eco.sim_time - h_start > 20.0:
		return "stalk_timeout"
	return ""


# ---------------------------------------------------------------- defending a kill
func _defend_think() -> bool:
	if state == S.DEFEND:
		return true
	if state != S.FEED or not SpeciesKit.cc_live(feed_cc) or feed_cc.claimant != a:
		return false
	for e in Perception.remembered(a, func(o: Animal): return Relations.has(a, o, Relations.COMP) and not o.airborne):
		var o: Animal = e["animal"]
		if o.global_position.distance_to(feed_cc.global_position) > 26.0 or (a.group and o.group == a.group):
			continue
		if o.radius > a.radius * 1.3 or a.hp_frac() < 0.4:
			return false                     # outmatched: let it go
		defend_target = o
		defend_cc = feed_cc
		display_t = 0.0
		state = S.DEFEND
		_ev("display", {"target": o.entity_id})
		return true
	return false


func _tick_defend(dt: float) -> void:
	var o = defend_target
	if o == null or not is_instance_valid(o) or not o.alive or not SpeciesKit.cc_live(defend_cc) \
			or o.global_position.distance_to(defend_cc.global_position) > 40.0:
		_back_to_kill()
		return
	display_t += dt
	a.desired_facing = (o.global_position - a.global_position).angle()
	a.activity = &"combat"
	if display_t < 0.6:
		a.desired_velocity = Vector2.ZERO
		return
	if display_t > 4.0:
		_back_to_kill()
		return
	var d = a.global_position.distance_to(o.global_position)
	if d <= p.attack_reach + o.radius + a.radius - 1.0 and atk_cd <= 0.0:
		_start_attack(o, &"bite", S.DEFEND)
		return
	_go(o.global_position, a.terrain_max_speed() * 0.8)


func _back_to_kill() -> void:
	defend_target = null
	if SpeciesKit.cc_live(defend_cc):
		feed_cc = defend_cc
		state = S.FEED
	else:
		_end_feed()
	defend_cc = null


func pose_override() -> int:
	if state == S.ATTACK and atk_t >= 0.0 and atk_t < p.attack_windup + 0.1:
		return 3
	if h_phase == "stalk" and state == S.HUNT:
		return 2
	if a.velocity.length() >= 2.0:
		return int(a.anim_time * (6.0 if a.velocity.length() > 60.0 else 3.0)) % 2
	return 0
