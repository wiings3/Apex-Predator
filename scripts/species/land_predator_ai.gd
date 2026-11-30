class_name LandPredatorAI
extends WildAI
## Shared terrestrial pursuit for hyena and lion (Species Spec 8.5/8.6). Approach (or
## stalk) on legal land/shallows, a short committed chase whose time counts against
## the profile budget, bites through the shared resolver, then feeds from the real
## carcass. Group hunting uses only clan/pride members that are actually present and
## actually chose the same target; support that leaves is re-assessed (S18). Prey
## that reaches deep water or outruns the chase is abandoned at a legal position.

var chase_dist: float = 50.0          # px: inside this the committed chase begins
var chase_mult: float = 1.0           # speed share of max during the chase
var join_r: float = 90.0              # px: clan/pride members who may join a hunt
var outrun_t: float = 1.6             # s of widening gap that ends a chase


func _setup() -> void:
	side = 0


func _strategy_for(t: Animal) -> String:
	if Relations.live_food(a, t) == 0:
		return ""
	if "group_pursuit" in p.strategies and t.radius > a.radius:
		return "group_pursuit"
	for s in ["stalk", "short_pursuit", "group_pursuit"]:
		if s in p.strategies:
			return s
	return ""


## Hunting partners: same group, alive, hunting the same animal right now.
func partners() -> Array:
	var out: Array = []
	if a.group == null:
		return out
	for m in a.group.members:
		if m != a and is_instance_valid(m) and m.alive and m.controller is LandPredatorAI:
			var mc: LandPredatorAI = m.controller
			if mc.state in [S.HUNT, S.ATTACK] and mc.h_target == h_target and m.global_position.distance_to(a.global_position) <= join_r * 1.5:
				out.append(m)
	return out


## A big target needs real local support; a group hunt with nobody left is re-assessed.
func _hunt_extra() -> String:
	if h_strategy == "group_pursuit" and h_target and h_target.radius > a.radius and partners().is_empty() and eco.sim_time - h_start > 1.5:
		return "support_lost"
	return _predator_extra()


func _predator_extra() -> String:
	return ""


## Members nearby that are idle and hungry may join the same hunt (no ghost allies:
## each still passes its own gates and estimate).
func _on_hunt_start() -> void:
	if a.group == null:
		return
	for m in a.group.members:
		if m == a or not is_instance_valid(m) or not m.alive or not (m.controller is LandPredatorAI):
			continue
		var mc: LandPredatorAI = m.controller
		if mc.state in [S.HUNT, S.ATTACK, S.FEED, S.FLEE, S.DEFEND] or m.global_position.distance_to(a.global_position) > join_r:
			continue
		if m.hunger < ec.need_satisfied or not Perception.is_remembered(m, h_target):
			continue
		if SpeciesKit.hunt_gate(m, h_target, h_strategy) != "":
			continue
		mc.brain.force(mc.brain.cand(&"hunt", 70.0, h_target, h_target.global_position, "hunt%d" % h_target.entity_id))
		mc.cand_strat["hunt%d" % h_target.entity_id] = h_strategy
		mc._start_hunt(h_target, h_strategy)
		mc._ev("hunt_join", {"leader": a.entity_id, "target": h_target.entity_id})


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
		if ang <= 40.0:
			_start_attack(t, &"bite", S.HUNT)
			return
	if h_phase == "pursuit" or (fresh and d <= chase_dist):
		if h_phase != "pursuit":
			h_phase = "pursuit"
			_ev("chase", {"target": t.entity_id})
		# widening gap (prey outrunning it) ends the chase rather than a run-long pursuit
		if d > h_prev_d + 0.05:
			h_far_t += dt
		else:
			h_far_t = maxf(0.0, h_far_t - dt * 0.5)
		h_prev_d = d
		var ap = SpeciesKit.approach_point(a, tp + (t.velocity * 0.2 if fresh else Vector2.ZERO), reach - 2.0)
		if ap == Vector2.INF:
			ap = SpeciesKit.approach_point(a, tp, reach - 2.0)
		if ap == Vector2.INF:
			a.desired_velocity = Vector2.ZERO
			return
		_go(ap, a.terrain_max_speed() * chase_mult)
		a.spend_stamina(cfg.flee_cost_herbivore * dt)
		return
	_approach(t, tp, d, dt)


## Species hook: how the predator closes the distance before the chase.
func _approach(_t: Animal, tp: Vector2, _d: float, _dt: float) -> void:
	h_phase = "approach"
	var ap = SpeciesKit.approach_point(a, tp, p.attack_reach + 4.0)
	if ap != Vector2.INF:
		_go(ap, _travel_speed())


func _hunt_problem() -> String:
	var why = super._hunt_problem()
	if why == "" and h_phase == "pursuit" and h_far_t >= outrun_t:
		return "outrun"
	return why


## Caught by a croc (or anything else): bite back at the holder on a cooldown.
func _held_tick(dt: float) -> void:
	if not "bite_back" in p.defenses or a.grapple == null:
		return
	var h = a.grapple.holder
	if h == null or not is_instance_valid(h) or not h.alive or atk_cd > 0.0:
		return
	atk_cd = p.attack_cooldown * 1.5
	_ev("strike", {"target": h.entity_id, "tsp": String(h.species), "hit": true, "move": "bite_back"})
	CombatResolver.apply_damage(h, p.attack_damage * 0.5, a, &"bite")


## Rest close to the group, on land well away from the river when possible.
func _rest_point() -> Vector2:
	var g = a.group
	if g and g.leader != a and g.leader and is_instance_valid(g.leader) and g.leader.alive:
		return g.center
	return super._rest_point()
