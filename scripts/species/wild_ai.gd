class_name WildAI
extends RefCounted
## Shared brain for the trial wildlife (Species Instincts Spec 1, 4, 5, 6).
## One framework, distinct ways of living: needs say WHY, the profile says WHAT the
## body can do and WHERE, the species subclass says HOW (its strategies, escapes and
## routine). Everything runs on the existing clocks: think() at the staggered 5 Hz
## decision tick, tick() at 60 Hz; all randomness comes from the animal's own seeded
## stream. Every state here is simulation state, never an animation callback.

enum S { ROUTINE, FORAGE, DRINK, REST, HUNT, ATTACK, FEED, WAIT, FLEE, DEFEND, SHELL, GRAPPLED, DEAD, MIGRATE, REGROUP,
	TAKEOFF, FLY, LAND, CIRCLE }
const NAMES := ["ROUTINE", "FORAGE", "DRINK", "REST", "HUNT", "ATTACK", "FEED", "WAIT", "FLEE", "DEFEND", "SHELL", "GRAPPLED", "DEAD",
	"MIGRATE", "REGROUP", "TAKEOFF", "FLY", "LAND", "CIRCLE"]

var a: Animal
var eco
var cfg: BalanceConfig
var ec: EcologyConfig
var p: SpeciesProfile
var brain: EcoBrain
var state: int = S.ROUTINE
var home: Vector2
var side: int = 0
var base_mask: int = -1
var group_id: int = 0
var pinned: bool = false             # tests: hold routine decisions (escape/defence still apply)
var migrate_gate = null

# ---- hunt: a bounded, persistent intent (spec 5)
var h_target: Animal = null
var h_strategy: String = ""
var h_phase: String = ""             # search, assess, approach, stalk, wait, pursuit
var h_start: float = 0.0
var h_chase: float = 0.0             # committed chase time (only while pursuing)
var h_last: Vector2
var h_lost: float = 0.0
var h_search: float = 0.0
var h_far_t: float = 0.0             # prey distance increasing (lion break rule)
var h_prev_d: float = 0.0
var h_stamina0: float = 0.0
var last_fail: String = ""

# ---- attack (shared windup / resolve / recovery)
var atk_t: float = -1.0
var atk_target: Animal = null
var atk_done: bool = false
var atk_cd: float = 0.0
var atk_kind: StringName = &"bite"
var atk_return: int = S.HUNT

# ---- feeding through the shared carcass ledger
var feed_cc = null
var feed_t: float = 0.0
var wait_t: float = 0.0

# ---- threats and escape
var threat: Animal = null
var threat_d: float = 999.0
var flee_dir: Vector2 = Vector2.RIGHT
var calm_t: float = 0.0
var flee_t: float = 0.0

# ---- routine movement
var goal: Vector2
var idle_t: float = 0.0
var explore_until: float = -1.0
var slot_idx: int = -1

# ---- flight (spec 2.1)
var flight_t: float = 0.0
var fly_to: Vector2 = Vector2.INF
var after_land: int = S.ROUTINE
var circle_c: Vector2
var circle_t: float = 0.0
var circle_r: float = 18.0

# ---- defence / display
var defend_target: Animal = null
var display_t: float = 0.0
var charge_t: float = 0.0
var defend_cd: float = 0.0


func _init(p_animal: Animal, p_group, p_home: Vector2) -> void:
	a = p_animal
	eco = a.eco
	cfg = a.cfg
	ec = eco.eco_cfg
	p = a.profile
	brain = EcoBrain.new(a, ec)
	group_id = p_group.id if p_group else 0
	home = p_home
	side = int(signf(TerrainQuery.lateral(p_home)))
	goal = a.global_position
	_setup()


## The bank this animal can actually use now: animals that cannot cross deep water
## (and cannot fly) are limited to the bank they stand on; 0 = either bank.
func _my_side() -> int:
	if a.route_mask & SpeciesKit.T_DEEP != 0 or "flight" in p.modes:
		return 0
	var s = int(signf(TerrainQuery.lateral(a.global_position)))
	return s if s != 0 else side


func same_bank(q: Vector2) -> bool:
	var ms = _my_side()
	return ms == 0 or int(signf(TerrainQuery.lateral(q))) == ms


## Species hook: extra initialisation.
func _setup() -> void:
	pass


func state_name() -> String:
	return NAMES[state]


func intent_name() -> String:
	if state == S.HUNT or state == S.ATTACK:
		return "hunt:%s" % h_strategy
	return String(brain.intent)


func _ev(kind: String, data: Dictionary) -> void:
	if eco.telemetry:
		data["id"] = a.entity_id
		data["sp"] = String(a.species)
		eco.telemetry.event(kind, data)


# ================================================================ grapple hooks
func on_grabbed() -> void:
	# a restrained bird cannot finish (or start) a takeoff (spec 2.1, S10)
	if state == S.TAKEOFF or state == S.LAND:
		a.airborne = false
	_release_claims()
	state = S.GRAPPLED
	a.shell = a.shell and "shell" in p.escapes


func on_released() -> void:
	state = S.FLEE
	flee_t = 0.0
	calm_t = 0.0
	if threat == null and a.last_holder:
		threat = a.last_holder
	_begin_escape()


func _release_claims() -> void:
	if SpeciesKit.cc_live(feed_cc):
		feed_cc.release_claim(a)
	feed_cc = null
	if eco.habitat:
		eco.habitat.release_slots(a)
	slot_idx = -1
	a.activity_site = null


# ================================================================ think (5 Hz)
func think() -> void:
	if not a.alive:
		state = S.DEAD
		return
	if a.is_held():
		state = S.GRAPPLED
		_held_think()
		return
	Perception.perceive(a)
	_scan_threats()
	if state == S.TAKEOFF or state == S.LAND or state == S.ATTACK:
		return   # committed transitions / actions resolve first
	if defend_cd > 0.0:
		defend_cd -= cfg.perception_interval
	if _defend_think():
		return
	if threat != null and _needs_escape():
		if state != S.FLEE and state != S.SHELL and not (state == S.FLY and a.airborne):
			_abort_activity("threat")
			_begin_escape()
		_escape_think()
		return
	if state == S.FLEE or state == S.SHELL:
		calm_t += cfg.perception_interval
		if not _escape_over():
			_escape_think()
			return
		_end_escape()
	a.fear = maxf(0.0, a.fear - ec.fear_decay * cfg.perception_interval)
	if state == S.HUNT:
		var why = _hunt_problem()
		if why == "":
			return
		_fail_hunt(why)
	if state == S.FEED or state == S.WAIT:
		if _feed_valid():
			return
		_end_feed()
	if state == S.FLY or state == S.CIRCLE:
		_flight_think()
		return
	if pinned:
		return
	_decide()


## Species hook while held (e.g. warthog tusk, zebra-style counter).
func _held_think() -> void:
	pass


func _scan_threats() -> void:
	threat = null
	threat_d = 999.0
	for e in Perception.remembered(a, func(o: Animal): return Relations.is_threat(a, o)):
		threat = e["animal"]
		threat_d = e["dist"]
		break


## Does the nearest threat require leaving now? Flying birds only care at landing.
func _needs_escape() -> bool:
	if a.airborne:
		return false
	return threat_d <= p.danger_radius


func _abort_activity(why: String) -> void:
	if state == S.HUNT or state == S.ATTACK:
		_fail_hunt(why)
	_release_claims()
	if state == S.FEED or state == S.WAIT:
		_end_feed()


# ---------------------------------------------------------------- escape (species hooks)
func _begin_escape() -> void:
	state = S.FLEE
	flee_t = 0.0
	calm_t = 0.0
	a.emergency = true
	_pick_flee_dir()
	brain.force(brain.cand(&"flee", 999.0, threat, a.global_position, "flee"))


func _escape_think() -> void:
	if threat:
		calm_t = 0.0
	_pick_flee_dir()


func _escape_over() -> bool:
	return threat == null and calm_t >= 1.5


func _end_escape() -> void:
	a.emergency = false
	a.shell = false
	state = S.ROUTINE
	brain.clear()
	if eco.telemetry:
		eco.telemetry.count("escapes_" + String(a.species))


func _pick_flee_dir() -> void:
	var away = Vector2.from_angle(a.facing)
	if threat and is_instance_valid(threat):
		away = a.global_position - threat.global_position
	if away.length_squared() < 0.01:
		away = -a.facing_vec()
	flee_dir = _legal_dir(away.normalized(), true)


# ---------------------------------------------------------------- defence (species hook)
## Return true when a defensive behaviour took this decision tick.
func _defend_think() -> bool:
	return false


# ================================================================ decisions
func _decide() -> void:
	var cands: Array = []
	_hunt_candidates(cands)
	_scavenge_candidates(cands)
	_forage_candidates(cands)
	_drink_candidates(cands)
	_rest_candidates(cands)
	_social_candidates(cands)
	var ip = _idle_point()
	cands.append(brain.cand(&"explore", 18.0 - brain.travel_cost(ip) * 0.25 - brain.risk_cost(ip), null, ip, "explore"))
	if migrate_gate:
		cands.append(brain.cand(&"migrate", ec.relocate_utility, migrate_gate, migrate_gate.pos, "migrate"))
	var changed = brain.choose(cands, cfg.perception_interval)
	if changed or state == S.ROUTINE:
		_on_intent(changed)


func _hungry() -> bool:
	return a.hunger > ec.need_eligible or ((brain.intent == &"hunt" or brain.intent == &"scavenge" or brain.intent == &"forage") and a.hunger > ec.need_satisfied)


## Live hunting: perceived (or unexpired remembered) targets only, hard gates first,
## then strategy viability (spec 4).
var cand_strat: Dictionary = {}


func _hunt_candidates(cands: Array) -> void:
	cand_strat.clear()
	if p.strategies.is_empty() or not _hungry():
		return
	for id in a.memory.keys():
		var t: Animal = a.memory[id]["animal"]
		if not is_instance_valid(t) or not t.alive:
			continue
		var strat = _strategy_for(t)
		if strat == "":
			continue
		var why = SpeciesKit.hunt_gate(a, t, strat)
		if why != "":
			continue
		if not same_bank(t.global_position):
			SpeciesKit.reject(a, "other_bank")
			continue
		var est = SpeciesKit.estimate(a, t, strat)
		_adjust_estimate(t, strat, est)
		if float(est["p"]) < SpeciesKit.min_p(a):
			SpeciesKit.reject(a, "low_p")
			continue
		var sc = SpeciesKit.hunt_score(a, t, est, t.carcass_key()) - SpeciesKit.negative_penalty(a, t, strat) + _hunt_bonus(t)
		cand_strat["hunt%d" % t.entity_id] = strat
		cands.append(brain.cand(&"hunt", sc, t, Perception.known_pos(a, a.memory[id]), "hunt%d" % t.entity_id))


## Species hook: the strategy this species would use on `t` ("" = none).
func _strategy_for(_t: Animal) -> String:
	return ""


func _adjust_estimate(_t: Animal, _strat: String, _est: Dictionary) -> void:
	pass


func _hunt_bonus(_t: Animal) -> float:
	return 0.0


func _scavenge_candidates(cands: Array) -> void:
	if p.carrion.is_empty() or not _hungry():
		return
	for m in a.carcass_mem:
		var cc = m["cc"]
		if SpeciesKit.carcass_gate(a, cc) != "" or not same_bank(cc.global_position):
			continue
		var row: Array = ec.carcass_table.get(cc.table_key, [1, 0, 0.0, 0.0, 18.0, 0.5])
		var food = minf(100.0, cc.portions_left * float(row[4]) + 1.5 * float(row[2]) * cc.portions_left / maxf(1.0, float(row[0])))
		var pen = _guard_penalty(cc)
		if pen >= 100.0:
			continue
		var sc = a.hunger + brain.urg(a.hunger) + 0.25 * food - brain.travel_cost(cc.global_position) - brain.risk_cost(cc.global_position) - pen
		cands.append(brain.cand(&"scavenge", sc, cc, cc.global_position, "scav%d" % cc.death_id))


## Observed guard strength at a carcass (visible sizes only, spec 6).
func _guard_penalty(cc) -> float:
	var cl = cc.claimant
	if cl == null or not is_instance_valid(cl) or not cl.alive or cl == a:
		return 0.0
	if a.group and cl.group == a.group:
		return 10.0
	if Relations.is_threat(a, cl):
		return 100.0
	return 25.0 if cl.radius >= a.radius else 8.0


func _forage_candidates(cands: Array) -> void:
	if p.diet.is_empty():
		return
	if not (a.hunger > ec.need_eligible or (brain.intent == &"forage" and a.hunger > ec.need_satisfied)):
		return
	var hab = eco.habitat
	for id in a.known_sites.keys():
		var s = hab.sites[id]
		if not String(s.kind) in p.diet:
			continue
		if not _site_ok(s):
			continue
		var units = EcoMemory.known_units(a, s)
		var active = brain.key == "forage%d" % s.id
		var need_min = 1.0 if s.kind == &"insects" else ec.patch_min_units
		if units < need_min and not (active and s.stock > 0.0):
			continue
		var sc = a.hunger + brain.urg(a.hunger) - brain.travel_cost(s.pos) - brain.risk_cost(s.pos)
		cands.append(brain.cand(&"forage", sc, s, _site_point(s), "forage%d" % s.id))


## Species hook: is this site usable (own bank, shoreline policy...)?
func _site_ok(s) -> bool:
	var ms = _my_side()
	if s.side != 0 and ms != 0 and s.side != ms:
		return false
	return SpeciesKit.approach_point(a, s.pos, s.radius) != Vector2.INF


func _site_point(s) -> Vector2:
	var ap = SpeciesKit.approach_point(a, s.pos, s.radius)
	return ap if ap != Vector2.INF else s.pos


func _drink_candidates(cands: Array) -> void:
	if not p.drinks:
		return
	if not (a.thirst > ec.need_eligible or (brain.intent == &"water" and a.thirst > ec.need_satisfied)):
		return
	for id in a.known_sites.keys():
		var s = eco.habitat.sites[id]
		if s.kind != &"drink" or (_my_side() != 0 and s.side != _my_side()):
			continue
		var sc = a.thirst + brain.urg(a.thirst) - brain.travel_cost(s.pos) - brain.risk_cost(s.pos)
		var rec: Dictionary = a.known_sites.get(s.id, {})
		if not rec.is_empty() and int(rec.get("free", -1)) == 0 and brain.key != "water%d" % s.id:
			sc -= 10.0
		cands.append(brain.cand(&"water", sc, s, s.pos, "water%d" % s.id))


func _rest_candidates(cands: Array) -> void:
	if a.fatigue > ec.rest_eligible or (brain.intent == &"rest" and a.fatigue > ec.need_satisfied):
		var rp = _rest_point()
		cands.append(brain.cand(&"rest", a.fatigue + brain.urg(a.fatigue) - brain.travel_cost(rp) - brain.risk_cost(rp), null, rp, "rest"))


func _social_candidates(cands: Array) -> void:
	var g = a.group
	if g == null or g.leader == a:
		return
	var c = g.center
	var d = a.global_position.distance_to(c)
	if d > 45.0:
		cands.append(brain.cand(&"regroup", clampf(d / 3.0, 0.0, 60.0) * a.traits["social"] - brain.risk_cost(c), null, c, "regroup"))


## Species hooks: where to rest and where to wander.
func _rest_point() -> Vector2:
	var best = home
	var bd = INF
	for s in eco.habitat.rests:
		if _my_side() != 0 and s.side != _my_side():
			continue
		var d = s.pos.distance_to(a.global_position)
		if d < bd and SpeciesKit.terrain_ok(a, s.pos):
			bd = d
			best = s.pos
	return best


func _idle_point() -> Vector2:
	if eco.sim_time <= explore_until:
		return goal
	explore_until = eco.sim_time + a.ai_rng.randf_range(8.0, 14.0)
	var base = home if a.global_position.distance_to(home) > 160.0 else a.global_position
	var g = a.group
	if g and g.leader != a and a.global_position.distance_to(g.center) < 200.0:
		base = g.center
	for i in 12:
		var q = base + Vector2.from_angle(a.ai_rng.randf_range(-PI, PI)) * a.ai_rng.randf_range(20.0, 110.0)
		if SpeciesKit.terrain_ok(a, q) and same_bank(q):
			goal = q
			return q
	goal = a.global_position
	return goal


func _on_intent(_changed: bool) -> void:
	_release_claims()
	match brain.intent:
		&"hunt":
			_start_hunt(brain.target, String(cand_strat.get(brain.key, _strategy_for(brain.target))))
		&"scavenge":
			feed_cc = brain.target
			feed_t = 0.0
			wait_t = 0.0
			state = S.FEED
		&"forage":
			state = S.FORAGE
			goal = brain.pos
		&"water":
			state = S.DRINK
			slot_idx = eco.habitat.reserve_slot(brain.target, a)
			wait_t = 0.0
		&"rest":
			state = S.REST
			goal = brain.pos
		&"regroup":
			state = S.REGROUP
		&"migrate":
			state = S.MIGRATE
		_:
			state = S.ROUTINE
			goal = brain.pos


# ================================================================ hunting lifecycle (spec 5)
func _start_hunt(t: Animal, strategy: String) -> void:
	h_target = t
	h_strategy = strategy
	h_phase = "approach"
	h_start = eco.sim_time
	h_chase = 0.0
	h_lost = 0.0
	h_search = 0.0
	h_far_t = 0.0
	h_prev_d = a.global_position.distance_to(t.global_position)
	h_stamina0 = a.stamina
	h_last = t.global_position
	state = S.HUNT
	_ev("hunt_started", {"target": t.entity_id, "tsp": String(t.species), "strategy": strategy})
	_on_hunt_start()


func _on_hunt_start() -> void:
	pass


## Hard re-validation each decision tick (spec 5): "" = keep going, else the reason.
func _hunt_problem() -> String:
	var t = h_target
	if t == null or not is_instance_valid(t) or not t.alive or t.departed:
		return "target_gone"
	if t.airborne:
		return "airborne"
	if t.is_held() and t.grapple.holder != a:
		return "taken"
	if Perception.is_remembered(a, t):
		var fresh = eco.sim_time - float(a.memory[t.entity_id]["seen"]) < 0.21
		if fresh:
			h_lost = 0.0
			h_last = a.memory[t.entity_id]["pos"]   # observed position, never the live one
	else:
		h_lost += cfg.perception_interval
		if h_lost > 2.0:
			h_search += cfg.perception_interval
			if h_search > 2.0:
				return "lost"
	# a target crossing to inaccessible terrain invalidates the route even if visible
	var reach = maxf(p.attack_reach, 2.0) + t.radius
	if SpeciesKit.approach_point(a, h_last, reach + 2.0) == Vector2.INF or not same_bank(h_last):
		return "inaccessible"
	if p.chase_limit > 0.0 and h_chase > p.chase_limit:
		return "budget"
	if h_phase == "pursuit" and a.stamina <= 0.25 * a.max_stamina:
		return "stamina"
	return _hunt_extra()


## Species hook for additional break conditions.
func _hunt_extra() -> String:
	return ""


func _fail_hunt(why: String) -> void:
	last_fail = why
	if h_target and is_instance_valid(h_target):
		SpeciesKit.record_failure(a, h_target, h_strategy, why)
	_end_hunt()


func _end_hunt() -> void:
	h_target = null
	h_phase = ""
	atk_t = -1.0
	atk_target = null
	_on_hunt_end()
	brain.clear()
	state = S.ROUTINE


func _on_hunt_end() -> void:
	pass


# ================================================================ feeding (shared ledger)
func _feed_valid() -> bool:
	var cc = feed_cc
	if not SpeciesKit.cc_live(cc):
		return false
	if a.hunger <= ec.need_satisfied and cc.claimant != a:
		return false
	if state == S.WAIT and wait_t > 6.0:
		a.pursuit_cd[cc.death_id + 1000000] = eco.sim_time + 12.0
		return false
	return true


func _end_feed() -> void:
	if SpeciesKit.cc_live(feed_cc):
		feed_cc.release_claim(a)
	feed_cc = null
	feed_t = 0.0
	wait_t = 0.0
	brain.clear()
	state = S.ROUTINE


## Hook for a contested carcass: default waits a safe distance, then leaves (S17).
func _contest(cc, claimant: Animal, dt: float) -> void:
	state = S.WAIT
	wait_t += dt
	var away = a.global_position - cc.global_position
	var d = away.length()
	if d < 30.0:
		_go(cc.global_position + away.normalized() * 34.0, a.land_speed * 0.4)
	else:
		a.desired_velocity = Vector2.ZERO
		a.desired_facing = (cc.global_position - a.global_position).angle()


func _tick_feed(dt: float) -> void:
	var cc = feed_cc
	if not SpeciesKit.cc_live(cc):
		_end_feed()
		return
	if a.airborne:
		_fly_to_feed(cc)
		return
	var reach = a.radius + cc.radius + 4.0
	var d = a.global_position.distance_to(cc.global_position)
	var cl = cc.claimant
	var other = cl != null and is_instance_valid(cl) and cl.alive and cl != a
	if d > reach:
		if other and d < 45.0:
			_contest(cc, cl, dt)
			return
		var ap = SpeciesKit.approach_point(a, cc.global_position, reach - 1.0)
		if ap == Vector2.INF:
			a.pursuit_cd[cc.death_id + 1000000] = eco.sim_time + 20.0
			_end_feed()
			return
		_go(ap, _travel_speed())
		return
	a.desired_velocity = Vector2.ZERO
	a.desired_facing = (cc.global_position - a.global_position).angle()
	if other:
		_contest(cc, cl, dt)
		return
	if state == S.WAIT:
		state = S.FEED
	if cc.claimant != a:
		if not cc.can_claim(a):
			return
		cc.claim(a)
		feed_t = 0.0
	a.activity = &"forage"
	feed_t += dt
	if feed_t >= cc.feed_time():
		feed_t = 0.0
		var relief = cc.relief
		var hp_gain = cc.portion_hp()
		cc.eat_portion(a)
		a.hunger = maxf(0.0, a.hunger - relief)
		a.hp = minf(a.max_hp, a.hp + hp_gain)
		eco.on_portion(a, cc, 0)
		if cc.portions_left > 0 and a.hunger > ec.need_satisfied:
			cc.active_portion = true
		else:
			cc.release_claim(a)
			_end_feed()


func _fly_to_feed(_cc) -> void:
	pass


# ================================================================ attacks (shared resolver)
func _start_attack(t: Animal, kind: StringName, ret: int) -> void:
	if atk_cd > 0.0 or a.stamina < p.attack_stamina * 0.5:
		return
	atk_t = 0.0
	atk_done = false
	atk_target = t
	atk_kind = kind
	atk_return = ret
	a.spend_stamina(p.attack_stamina)
	state = S.ATTACK


func _tick_attack(dt: float) -> void:
	var t = atk_target
	atk_t += dt
	a.activity = &"combat"
	a.desired_velocity = Vector2.ZERO
	if t and is_instance_valid(t):
		a.desired_facing = (t.global_position - a.global_position).angle()
	if not atk_done and atk_t >= p.attack_windup:
		atk_done = true
		_resolve_attack(t)
	if atk_t >= p.attack_windup + p.attack_recovery:
		atk_t = -1.0
		atk_cd = p.attack_cooldown
		if state == S.ATTACK:
			_after_attack(t)


## Resolution re-checks legality at the moment of the hit (spec 5): reach, angle, the
## target still alive and grounded. A moving animal can evade a committed strike.
func _resolve_attack(t: Animal) -> void:
	var hit = false
	if t and is_instance_valid(t) and t.alive and not t.airborne:
		var d = a.global_position.distance_to(t.global_position)
		var ang = rad_to_deg(CombatResolver.angle_between(a.facing_vec(), t.global_position - a.global_position))
		if d <= p.attack_reach + t.radius + a.radius and ang <= 60.0:
			hit = true
	_ev("strike", {"target": t.entity_id if t and is_instance_valid(t) else 0, "tsp": String(t.species) if t and is_instance_valid(t) else "",
		"hit": hit, "move": String(atk_kind)})
	if hit:
		CombatResolver.apply_damage(t, p.attack_damage, a, atk_kind)


func _after_attack(t: Animal) -> void:
	if t and is_instance_valid(t) and not t.alive and h_target == t:
		# own kill: feed from the real carcass through the ledger
		var cc = _carcass_of(t)
		h_target = null
		if cc and Relations.carrion_ok(a, cc.table_key) or (cc and h_strategy != ""):
			feed_cc = cc
			feed_t = 0.0
			state = S.FEED
			brain.force(brain.cand(&"scavenge", 80.0, cc, cc.global_position, "scav%d" % cc.death_id))
			return
		_end_hunt()
		return
	state = atk_return
	if state == S.HUNT and (h_target == null or not is_instance_valid(h_target) or not h_target.alive):
		_end_hunt()


func _carcass_of(t: Animal):
	for cc in eco.carcasses:
		if cc.death_id == t.entity_id:
			return cc
	return null


# ================================================================ tick (60 Hz)
func tick(dt: float) -> void:
	a.activity = &""
	# drinking slots sit in the outer shallows: a land animal may step in while drinking
	if base_mask < 0:
		base_mask = a.route_mask
	if base_mask != 0:
		a.route_mask = base_mask | (SpeciesKit.T_SHALLOW if state == S.DRINK else 0)
	if atk_cd > 0.0:
		atk_cd -= dt
	if not a.alive:
		a.desired_velocity = Vector2.ZERO
		return
	if a.is_held():
		a.desired_velocity = Vector2.ZERO
		a.activity = &"combat"
		_held_tick(dt)
		return
	if state == S.GRAPPLED:
		state = S.FLEE
		_begin_escape()
	var travelling = false
	match state:
		S.ATTACK:
			_tick_attack(dt)
		S.HUNT:
			if h_phase == "pursuit":
				h_chase += dt
			_tick_hunt(dt)
		S.FEED, S.WAIT:
			_tick_feed(dt)
		S.FLEE:
			flee_t += dt
			a.activity = &"flee"
			_tick_escape(dt)
		S.SHELL:
			a.desired_velocity = Vector2.ZERO
		S.DEFEND:
			_tick_defend(dt)
		S.TAKEOFF:
			_tick_takeoff(dt)
		S.FLY:
			_tick_fly(dt)
		S.LAND:
			_tick_land(dt)
		S.CIRCLE:
			_tick_circle(dt)
		S.FORAGE:
			travelling = _tick_forage(dt)
		S.DRINK:
			travelling = _tick_drink(dt)
		S.REST:
			if a.global_position.distance_to(goal) > 6.0:
				travelling = true
				_go(goal, _walk_speed())
			else:
				a.desired_velocity = Vector2.ZERO
				a.activity = &"rest" if a.fear < 10.0 else &""
				if a.fatigue <= ec.need_satisfied:
					brain.clear()
					state = S.ROUTINE
		S.REGROUP:
			var g = a.group
			if g == null or a.global_position.distance_to(g.center) < 22.0:
				a.desired_velocity = Vector2.ZERO
				state = S.ROUTINE
			else:
				travelling = true
				_go(g.center, _travel_speed())
		S.MIGRATE:
			if migrate_gate == null:
				state = S.ROUTINE
			else:
				travelling = true
				_migrate_tick(dt)
		_:
			travelling = _tick_routine(dt)
	if travelling and a.activity == &"":
		a.activity = &"travel"
	if brain.stuck(dt, travelling):
		# 3 s without progress: ban the goal for 6 s, rest/stay alert instead of pushing
		_release_claims()
		brain.clear()
		state = S.ROUTINE
		explore_until = -1.0


func _held_tick(_dt: float) -> void:
	pass


func _tick_routine(_dt: float) -> bool:
	if a.global_position.distance_to(goal) <= 5.0:
		a.desired_velocity = Vector2.ZERO
		return false
	_go(goal, _walk_speed())
	return true


func _tick_forage(_dt: float) -> bool:
	var s = brain.target
	if s == null or not (s is HabitatMap.Site):
		state = S.ROUTINE
		return false
	if a.global_position.distance_to(s.pos) > s.radius + a.radius - 1.0:
		_go(goal if a.global_position.distance_to(goal) > 3.0 else s.pos, _travel_speed())
		if a.global_position.distance_to(goal) <= 3.0 and a.global_position.distance_to(s.pos) > s.radius + a.radius:
			goal = s.pos
		return true
	a.desired_velocity = Vector2.ZERO
	a.activity = &"forage" if s.kind == &"insects" else &"graze"
	a.activity_site = s
	if s.stock <= 0.0 or a.hunger <= ec.need_satisfied:
		a.activity_site = null
		brain.clear()
		state = S.ROUTINE
	return false


func _tick_drink(dt: float) -> bool:
	var s = brain.target
	if s == null or not (s is HabitatMap.Site):
		state = S.ROUTINE
		return false
	if slot_idx < 0:
		slot_idx = eco.habitat.reserve_slot(s, a)
	if slot_idx < 0:
		wait_t += dt
		_go(s.pos + Vector2(s.side * 30.0, 0.0), _walk_speed())
		if wait_t > ec.slot_arrival_timeout:
			brain.ban(brain.key, ec.blacklist_time)
			brain.clear()
			state = S.ROUTINE
		return true
	if eco.habitat.slot_of(s, a) != slot_idx:
		slot_idx = -1
		return true
	var sp: Vector2 = s.slot_pos[slot_idx]
	if a.global_position.distance_to(sp) > 2.5:
		_go(sp, _travel_speed())     # (route mask includes the slot's shallow while drinking)
		return true
	a.desired_velocity = Vector2.ZERO
	a.desired_facing = (Vector2(TerrainQuery.center_x(a.global_position.y), a.global_position.y) - a.global_position).angle()
	a.activity = &"drink"
	a.activity_site = s
	if a.thirst <= ec.need_satisfied:
		_release_claims()
		brain.clear()
		state = S.ROUTINE
	return false


func _migrate_tick(_dt: float) -> void:
	_go(migrate_gate.pos, _travel_speed())


# ---------------------------------------------------------------- species hooks (60 Hz)
func _tick_hunt(_dt: float) -> void:
	pass


func _tick_escape(_dt: float) -> void:
	var spd = a.terrain_max_speed()
	a.desired_velocity = flee_dir * spd
	a.desired_facing = flee_dir.angle()
	a.spend_stamina(cfg.flee_cost_herbivore * _dt * 0.6)


func _tick_defend(_dt: float) -> void:
	state = S.ROUTINE


# ================================================================ movement helpers
func _walk_speed() -> float:
	return maxf(a.land_speed, a.water_speed) * cfg.routine_speed_mult if not a.airborne else p.air_speed * 0.7


func _travel_speed() -> float:
	return a.terrain_max_speed() * 0.6


## Steer toward `q` on legal terrain only: probe the direct heading, then fan out
## (±30..150 deg). No legal heading = stop (never push into the boundary).
func _go(q: Vector2, speed: float, emergency: bool = false) -> bool:
	var d = q - a.global_position
	if d.length() <= 2.0:
		a.desired_velocity = Vector2.ZERO
		return true
	var dir = _legal_dir(d.normalized(), emergency)
	if dir == Vector2.ZERO:
		a.desired_velocity = Vector2.ZERO
		return false
	a.desired_velocity = dir * speed
	a.desired_facing = dir.angle()
	return false


func _legal_dir(dir: Vector2, emergency: bool) -> Vector2:
	if a.airborne:
		return dir
	var probe = a.radius + 6.0
	if not SpeciesKit.terrain_ok(a, a.global_position, emergency):
		# displaced off its routine habitat (fled, pushed): walk back, any passable cell
		var m = a.route_mask | a.emerg_mask
		for k in [0.0, 0.52, -0.52, 1.05, -1.05, 1.57, -1.57]:
			var dd = dir.rotated(k)
			var q = a.global_position + dd * probe
			if TerrainQuery.in_bounds(q, a.radius) and (m == 0 or SpeciesKit.cell_bit(q) & m != 0):
				return dd
		return dir
	for k in [0.0, 0.52, -0.52, 1.05, -1.05, 1.57, -1.57, 2.09, -2.09, 2.62, -2.62]:
		var dd = dir.rotated(k)
		if SpeciesKit.terrain_ok(a, a.global_position + dd * probe, emergency):
			return dd
	return Vector2.ZERO


# ================================================================ flight (spec 2.1)
func _takeoff(dest: Vector2, then_state: int = S.FLY) -> bool:
	if a.is_held() or not "flight" in p.modes:
		return false
	_release_claims()
	state = S.TAKEOFF
	flight_t = 0.0
	fly_to = dest
	after_land = then_state
	_ev("takeoff", {"x": int(a.global_position.x), "y": int(a.global_position.y), "threat": threat.entity_id if threat else 0})
	return true


func _tick_takeoff(dt: float) -> void:
	a.desired_velocity = Vector2.ZERO
	if a.is_held():
		return
	flight_t += dt
	a.activity = &"flee" if threat else &"travel"
	if flight_t >= p.takeoff_time:
		a.airborne = true      # only now: ineligible for ground attacks
		a.emergency = false
		state = S.FLY


func _tick_fly(_dt: float) -> void:
	a.activity = &"travel"
	if fly_to == Vector2.INF:
		fly_to = _landing_site()
	var d = a.global_position.distance_to(fly_to)
	if d > 4.0:
		var dir = (fly_to - a.global_position).normalized()
		a.desired_velocity = dir * p.air_speed
		a.desired_facing = dir.angle()
		return
	_try_land(fly_to)


## Revalidate the landing point before committing (S11): legal grounded terrain,
## unoccupied, no directly perceived threat within 24 px. Otherwise keep flying.
func _try_land(q: Vector2) -> void:
	var ok = _landing_ok(q)
	if not ok:
		_ev("landing_abort", {"x": int(q.x), "y": int(q.y)})
		fly_to = _landing_site(q)
		return
	state = S.LAND
	flight_t = 0.0
	a.desired_velocity = Vector2.ZERO


func _landing_ok(q: Vector2) -> bool:
	a.airborne = false
	var legal = SpeciesKit.terrain_ok(a, q)
	a.airborne = true
	if not legal:
		return false
	for o in eco.spatial.query(q, 30.0):
		if o == a or not o.alive or o.airborne:
			continue
		var d = o.global_position.distance_to(q)
		if d <= o.radius + a.radius + 2.0:
			return false
		if d <= 24.0 and Relations.is_threat(a, o):
			return false
	return true


func _tick_land(dt: float) -> void:
	a.desired_velocity = Vector2.ZERO
	flight_t += dt
	if flight_t >= p.landing_time:
		a.airborne = false     # completed landing restores grounded eligibility (both ways)
		_ev("landing", {"x": int(a.global_position.x), "y": int(a.global_position.y)})
		state = after_land if after_land != S.FLY else S.ROUTINE
		if state == S.ROUTINE:
			brain.clear()


func _flight_think() -> void:
	pass


func _tick_circle(_dt: float) -> void:
	pass


## Species hook: a legal landing destination (avoiding `not_here`).
func _landing_site(_not_here: Vector2 = Vector2.INF) -> Vector2:
	return home


# ================================================================ presentation (read-only)
## Optional pose frame for the 1-bit sprite (-1 = default walk/idle mapping).
func pose_override() -> int:
	return -1
