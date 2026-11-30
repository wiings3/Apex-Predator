class_name HyenaAI
extends LandPredatorAI
## Hyena (Species Spec 8.5): opportunistic land hunter and scavenger in a clan. Finds
## carrion with its own sight, investigates circling or landed vultures it actually
## sees (an approximate clue, never the carcass coordinates), weighs food against
## travel and threats, and hunts gazelle/warthog alone or zebra only with real clan
## support. Will not face lions at a carcass alone; with present support it contests
## through a short display and bites, and retreats when losing or injured.

const CLUE_SEE := 160.0
var clue: Vector2 = Vector2.INF
var clue_until: float = -1.0
var contest_t: float = 0.0


func _setup() -> void:
	super._setup()
	chase_dist = 55.0
	chase_mult = 1.0


## A grounded heron is a poor bet: only opportunistic, at very close range.
func _adjust_estimate(t: Animal, _strat: String, est: Dictionary) -> void:
	if t.profile and "fly" in t.profile.escapes:
		est["p"] = float(est["p"]) * 0.6
	if t.radius > a.radius and SpeciesKit.allies_near(a, join_r) == 0:
		est["p"] = float(est["p"]) * 0.3   # big prey alone: rarely worth it


func _hunt_bonus(t: Animal) -> float:
	if t.profile and "fly" in t.profile.escapes:
		return -25.0                       # never a routine chase
	return 0.0


# ---------------------------------------------------------------- vulture clues
func _social_candidates(cands: Array) -> void:
	super._social_candidates(cands)
	if not _hungry():
		return
	if eco.sim_time > clue_until:
		clue = _vulture_clue()
		clue_until = eco.sim_time + 4.0
	if clue != Vector2.INF and a.global_position.distance_to(clue) > 20.0:
		var sc = a.hunger * 0.7 - brain.travel_cost(clue) - brain.risk_cost(clue)
		cands.append(brain.cand(&"explore", sc, null, clue, "clue"))


func _vulture_clue() -> Vector2:
	for e in Perception.remembered(a, func(o: Animal): return o.species == &"vulture" and o.controller is VultureAI):
		var vc: VultureAI = e["animal"].controller
		if e["dist"] > CLUE_SEE:
			continue
		if vc.state == S.CIRCLE or vc.state == S.FEED:
			var q = (e["pos"] as Vector2) + Vector2(a.ai_rng.randf_range(-20.0, 20.0), a.ai_rng.randf_range(-20.0, 20.0))
			if SpeciesKit.terrain_ok(a, q) and same_bank(q):
				_ev("hyena_clue", {"x": int(q.x), "y": int(q.y), "vulture": e["animal"].entity_id})
				return q
	return Vector2.INF


func _on_intent(changed: bool) -> void:
	super._on_intent(changed)
	if brain.key == "clue":
		goal = brain.pos


func _tick_routine(dt: float) -> bool:
	if brain.key == "clue" and a.global_position.distance_to(goal) <= 8.0:
		clue = Vector2.INF                 # looked: whatever is here is now in its own sight
		clue_until = eco.sim_time + 6.0
		brain.clear()
	return super._tick_routine(dt)


# ---------------------------------------------------------------- carcass disputes (S17)
func support() -> int:
	return SpeciesKit.allies_near(a, 60.0)


func _guard_penalty(cc) -> float:
	var cl = cc.claimant
	if cl == null or not is_instance_valid(cl) or not cl.alive or cl == a:
		return 0.0
	if a.group and cl.group == a.group:
		return 10.0
	if Relations.is_threat(a, cl):
		# a lion on the carcass: only a present, supported clan considers it
		var their = SpeciesKit.allies_near(cl, 60.0)
		return 35.0 if support() >= 2 and their == 0 and a.hp_frac() > 0.6 else 100.0
	return 25.0 if cl.radius >= a.radius else 8.0


## Supported against a lone guard: hold ground instead of fleeing at sight.
func _needs_escape() -> bool:
	if threat == null:
		return false
	if threat_d > p.danger_radius:
		return false
	if (state == S.FEED or state == S.WAIT) and support() >= 2 and SpeciesKit.allies_near(threat, 60.0) == 0 and a.hp_frac() > 0.5:
		return threat_d < 12.0 and a.hp_frac() < 0.75
	return true


func _contest(cc, claimant: Animal, dt: float) -> void:
	if Relations.is_threat(a, claimant) and not (support() >= 2 and a.hp_frac() > 0.6):
		super._contest(cc, claimant, dt)   # wait at a safe distance, then leave
		return
	if not Relations.is_threat(a, claimant) and claimant.radius > a.radius * 1.2:
		super._contest(cc, claimant, dt)
		return
	# supported (or facing a smaller rival): short display, then real bites
	state = S.WAIT
	wait_t += dt
	contest_t += dt
	a.desired_facing = (claimant.global_position - a.global_position).angle()
	if contest_t < 0.6:
		a.desired_velocity = Vector2.ZERO
		a.activity = &"combat"
		if contest_t <= dt * 1.5:
			_ev("display", {"target": claimant.entity_id})
		return
	var d = a.global_position.distance_to(claimant.global_position)
	if d <= p.attack_reach + claimant.radius + a.radius - 1.0 and atk_cd <= 0.0:
		h_target = null
		_start_attack(claimant, &"bite", S.FEED)
		return
	_go(claimant.global_position, _travel_speed())


func _end_feed() -> void:
	contest_t = 0.0
	super._end_feed()


func pose_override() -> int:
	if state == S.ATTACK and atk_t >= 0.0 and atk_t < p.attack_windup + 0.1:
		return 3
	if a.activity == &"forage":
		return 2
	if a.velocity.length() >= 2.0:
		return int(a.anim_time * (6.0 if a.velocity.length() > 60.0 else 4.0)) % 2
	return 0
