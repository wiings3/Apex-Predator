class_name HippoAI
extends WildAI
## Hippo (Species Spec 8.7): pressure without predation. Rests in its water refuge or
## at the bank, walks out to graze when hungry, then returns. Tolerates distant
## animals; an intruder (croc, hyena, lion) that comes inside the 24 px warning radius
## gets a ~0.6 s display, and only if it persists (or comes inside 10 px, or attacked
## the hippo) a short charge and bite. It stops once the intruder leaves the 40 px
## zone or the 1 s charge budget is spent, then goes back to what it was doing.
## Hippos never hunt animals for food.

var refuge: Vector2 = Vector2.INF
var charging: bool = false
var attacked_by: int = 0


func _setup() -> void:
	side = 0
	refuge = _pick_refuge(home)


func _strategy_for(_t: Animal) -> String:
	return ""


func _pick_refuge(near: Vector2) -> Vector2:
	var y = clampf(near.y, 20.0, cfg.world_size.y - 20.0)
	var sd = signf(TerrainQuery.lateral(near))
	if sd == 0.0:
		sd = 1.0
	# outer deep water near its bank: in the river, close to the grazing side
	var q = Vector2(TerrainQuery.center_x(y) + sd * TerrainQuery.wet_half(y) * 0.45, y)
	return q if SpeciesKit.terrain_ok(a, q) else near


func _idle_point() -> Vector2:
	if refuge == Vector2.INF:
		refuge = _pick_refuge(a.global_position)
	return refuge


func _rest_point() -> Vector2:
	return _idle_point()


func _tick_routine(dt: float) -> bool:
	var q = _idle_point()
	if a.global_position.distance_to(q) > 8.0:
		_go(q, _walk_speed())
		return true
	a.desired_velocity = Vector2.ZERO
	a.activity = &"rest"            # wallowing: most of a hippo's day
	return false


# ---------------------------------------------------------------- territorial defence
func on_damaged_by(src: Animal) -> void:
	if src:
		attacked_by = src.entity_id


func _intruder() -> Dictionary:
	for e in Perception.remembered(a, func(o: Animal): return Relations.has(a, o, Relations.DEFEND) and not o.airborne):
		var gap = float(e["dist"]) - e["animal"].radius - a.radius
		if gap <= p.warn_radius or e["animal"].entity_id == attacked_by:
			return e
		break
	return {}


func _defend_think() -> bool:
	if state == S.DEFEND:
		return true
	if defend_cd > 0.0 or state == S.ATTACK:
		return false
	var e = _intruder()
	if e.is_empty():
		return false
	_abort_activity("defend")
	defend_target = e["animal"]
	display_t = 0.0
	charge_t = 0.0
	charging = false
	state = S.DEFEND
	var provoked = defend_target.entity_id == attacked_by
	if provoked:
		display_t = p.display_time    # already attacked: no warning
	_ev("display" if not provoked else "charge", {"target": defend_target.entity_id, "tsp": String(defend_target.species)})
	return true


func _tick_defend(dt: float) -> void:
	var o = defend_target
	if o == null or not is_instance_valid(o) or not o.alive or o.airborne:
		_stop_defend("gone")
		return
	var gap = a.global_position.distance_to(o.global_position) - o.radius - a.radius
	if gap > p.defend_zone:
		_stop_defend("left")             # intruder left the local defence zone
		return
	a.desired_facing = (o.global_position - a.global_position).angle()
	a.activity = &"combat"
	if display_t < p.display_time:
		display_t += dt
		a.desired_velocity = Vector2.ZERO
		if gap <= p.defend_radius:
			display_t = p.display_time   # too close: no more warning
		elif display_t >= p.display_time and gap > p.warn_radius:
			_stop_defend("heeded")      # it backed off during the display
		return
	if not charging:
		charging = true
		_ev("charge", {"target": o.entity_id, "tsp": String(o.species)})
	charge_t += dt
	if charge_t > p.chase_limit + p.attack_windup + p.attack_recovery:
		_stop_defend("budget")
		return
	if gap <= p.attack_reach - 1.0 and atk_cd <= 0.0:
		_start_attack(o, &"bite", S.DEFEND)
		return
	if charge_t <= p.chase_limit:
		_go(o.global_position, a.terrain_max_speed(), true)
	else:
		a.desired_velocity = Vector2.ZERO


func _resolve_attack(t: Animal) -> void:
	super._resolve_attack(t)


func _after_attack(t: Animal) -> void:
	state = S.DEFEND
	if t == null or not is_instance_valid(t) or not t.alive:
		_stop_defend("done")


func _stop_defend(why: String) -> void:
	if defend_target and is_instance_valid(defend_target):
		_ev("defend_end", {"target": defend_target.entity_id, "why": why})
		if defend_target.entity_id == attacked_by and why != "budget":
			attacked_by = 0
	defend_target = null
	charging = false
	defend_cd = 3.0
	state = S.ROUTINE
	brain.clear()


func pose_override() -> int:
	if state == S.DEFEND and not charging:
		return 2                          # gape display
	if state == S.ATTACK:
		return 3
	if a.velocity.length() >= 2.0:
		return int(a.anim_time * 2.0) % 2
	return 0
