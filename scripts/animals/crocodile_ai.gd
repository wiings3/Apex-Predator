class_name CrocodileAI
extends RefCounted
## Ordinary rivals and the dominant crocodile as ecological participants
## (Ecosystem Spec 7, 8.1, 9). Hunger, injury, observed prey, carcass memory,
## rivals and territory feed a utility choice; execution drives the same
## Crocodile action requests the player uses (no AI-only combat).
## The dominant crocodile keeps its fixed home and objective overrides.

enum S { PATROL, REST, SEEK_PREY, STALK, TELEGRAPH_LUNGE, COMMITTED_ATTACK, RECOVER, FEED, FLEE, GRAPPLED, DEAD, DUEL, INVESTIGATE, RELOCATE, MIGRATE, WAIT_CARCASS }
const NAMES := ["PATROL", "REST", "SEEK_PREY", "STALK", "TELEGRAPH_LUNGE", "COMMITTED_ATTACK", "RECOVER", "FEED", "FLEE", "GRAPPLED", "DEAD", "DUEL", "INVESTIGATE", "RELOCATE", "MIGRATE", "WAIT_CARCASS"]

var c: Crocodile
var eco
var cfg: BalanceConfig
var ec: EcologyConfig
var brain: EcoBrain
var boss: bool = false
var state: int = S.PATROL
var home: Vector2
var home_radius: float = 110.0
var has_claim: bool = false

var patrol_target: Vector2
var patrol_timer: float = 0.0
var target: Animal = null
var target_pos: Vector2
var target_carcass = null
var target_lost: float = 0.0
var chase_time: float = 0.0
var ambush_time: float = 0.0
var duel_side: float = 1.0
var duel_target: Animal = null
var hostile: Animal = null           # boss: attacker/territory intruder
var flee_point: Vector2
var threat_lost: float = 0.0
var disengaging: bool = false
var duel_reason: StringName = &""
var display_time: float = 0.0        # territorial standoff before attacking
var carcass_wait: float = 0.0
var migrate_gate = null

# territory / ecology bookkeeping
var food_obs: Array = []             # {pos, t}
var intrusion_times: Array = []      # sim times (sampled at 5 Hz) a croc was inside 80 px of home
var disturb_pos: Vector2
var disturb_t: float = -99.0
var disturb_window: float = 4.0
var disturb_conf: float = 0.6
var relocate_target = null           # Vector2
var unsafe_t: float = 0.0
var unproductive_t: float = 0.0
var better_t: float = 0.0
var settle_t: float = 0.0
var roam_t: float = 0.0
var outside_t: float = 0.0
var no_food_t: float = 0.0


func _init(p_croc: Crocodile, p_home: Vector2, p_claim: bool = true) -> void:
	c = p_croc
	eco = c.eco
	cfg = c.cfg
	ec = eco.eco_cfg
	brain = EcoBrain.new(c, ec)
	boss = c.is_boss
	home = p_home
	has_claim = p_claim
	home_radius = c.profile.home_radius
	patrol_target = c.global_position
	duel_side = 1.0 if c.ai_rng.randf() < 0.5 else -1.0
	c.damaged.connect(_on_damaged)


func state_name() -> String:
	return NAMES[state]


func intent_name() -> String:
	return String(brain.intent)


func _on_damaged(_a: Animal, _amt: float, attacker: Animal, _kind: StringName) -> void:
	if attacker == null or not attacker.alive or not attacker.is_croc():
		return
	if boss:
		hostile = attacker
	elif not attacker.is_boss:
		if state == S.FLEE and c.hp_frac() > 0.35:
			state = S.DUEL
		duel_target = attacker
		duel_reason = &"attacked"
	if state == S.FEED:
		state = S.PATROL


func note_food(p: Vector2) -> void:
	food_obs.append({"pos": p, "t": eco.sim_time})
	if food_obs.size() > 48:
		food_obs.pop_front()


func on_disturbance(p: Vector2, _kind: StringName) -> void:
	disturb_pos = p
	disturb_t = eco.sim_time
	disturb_window = 4.0
	disturb_conf = 0.6


## Fresh wound evidence (flagged): approximate point, lower confidence, own expiry.
func on_evidence(p: Vector2, conf: float, expiry: float) -> void:
	if eco.sim_time - disturb_t < disturb_window and disturb_conf > conf:
		return   # a fresher, stronger disturbance is already being considered
	disturb_pos = p
	disturb_t = eco.sim_time
	disturb_window = expiry
	disturb_conf = conf
	if eco.telemetry:
		eco.telemetry.event("evidence_noticed", {"id": c.entity_id, "x": int(p.x), "y": int(p.y)})


# ------------------------------------------------------------------ helpers
func _dist_home(p: Vector2) -> float:
	return p.distance_to(home)


func _inland(p: Vector2) -> float:
	return maxf(0.0, absf(TerrainQuery.lateral(p)) - TerrainQuery.wet_half(p.y))


func _within_limits(p: Vector2) -> bool:
	return _dist_home(p) <= c.profile.max_pursuit_from_home and _inland(p) <= c.profile.max_pursuit_inland


func _ratio_est(t: Animal) -> float:
	return CombatResolver.ratio_of(c, t)


## Viability estimate from observed size/condition; unseen stamina assumed full.
func _viability(t: Animal) -> float:
	if c.bite_damage >= t.hp:
		return 1.0
	var g = CombatResolver.effective_grip(c.grip, c.stamina, c.max_stamina, c.terrain == TerrainQuery.LAND)
	var ht = t.terrain if t.is_land_animal() else -1
	var r = CombatResolver.effective_resistance(t.resistance, t.max_stamina, t.max_stamina, t.hp, t.max_hp, ht)
	var ratio = g / maxf(r, 1.0)
	if ratio >= 1.2:
		return 1.0
	if ratio >= 0.8:
		return 0.65
	if ratio >= 0.65:
		return 0.35
	return 0.0


func _food_value(key: String, portions: int = -1) -> float:
	var row: Array = ec.carcass_table.get(key, [1, 0, 0.0, 0.0, 18.0, 0.5])
	var n = int(row[0]) if portions < 0 else portions
	var relief = n * float(row[4])
	var hp = float(row[2]) * n / maxf(1.0, float(row[0]))
	return minf(100.0, relief + hp * 1.5)


func _injury_need() -> float:
	return 20.0 * (1.0 - c.hp_frac()) if c.hp_frac() <= 0.7 else 0.0


func _is_bigger_threat(o: Animal) -> bool:
	return o.is_croc() and o.grip > 1.35 * c.grip


func _is_croc_food(o: Animal) -> bool:
	# smaller crocodiles (incl. the player) may be prey; same-size crocs are competitors
	return o.is_croc() and not o.is_boss and o.grip < 0.75 * c.grip


func _bite_range(t: Animal) -> float:
	return c.snout_offset + c.bite_reach + t.radius


func _angle_to(p: Vector2) -> float:
	return rad_to_deg(CombatResolver.angle_between(c.facing_vec(), p - c.global_position))


func _pick_patrol() -> void:
	for i in 12:
		var p: Vector2 = home + Vector2.from_angle(c.ai_rng.randf_range(-PI, PI)) * c.ai_rng.randf_range(0.0, home_radius)
		if TerrainQuery.is_water(p):
			patrol_target = p
			return
	patrol_target = home


func _free() -> bool:
	return c.act == Crocodile.Act.FREE


# ------------------------------------------------------------------ think (5 Hz)
func think() -> void:
	if not c.alive:
		state = S.DEAD
		return
	if c.act == Crocodile.Act.GRAPPLE_VICTIM:
		state = S.GRAPPLED
		return
	Perception.perceive(c)
	if c.act == Crocodile.Act.GRAPPLE_HOLDER:
		return
	var crocs = Perception.remembered(c, func(o: Animal): return o.is_croc())
	for e in crocs:
		var o: Animal = e["animal"]
		if _is_bigger_threat(o) or o.is_boss:
			EcoMemory.add_threat(c, o, e["pos"], ec.conf_direct, ec.decay_direct, &"direct")
		if not boss and not o.is_boss and has_claim and _dist_home(e["pos"]) <= ec.intrusion_radius:
			intrusion_times.append(eco.sim_time)
	intrusion_times = intrusion_times.filter(func(t): return eco.sim_time - t <= 10.0)
	if state != S.FLEE:
		c.fear = maxf(0.0, c.fear - ec.fear_decay * cfg.perception_interval)
	var nearest_big: Dictionary = {}
	for e in crocs:
		if _is_bigger_threat(e["animal"]):
			nearest_big = e
			break
	if boss:
		_think_boss(crocs)
	else:
		_think_rival_emergency(crocs, nearest_big)
		if state != S.FLEE and state != S.DUEL and _yield_to_wildlife():
			return
	if state == S.DUEL or state == S.FLEE:
		return
	if state == S.FEED:
		if c.act != Crocodile.Act.FEEDING and (target_carcass == null or not is_instance_valid(target_carcass) or target_carcass.portions_left <= 0):
			_end_goal()
		return
	# a hunt in progress: keep it unless the target is lost / invalid
	if brain.intent == &"hunt" and target != null:
		if _hunt_still_valid():
			return
		_fail_hunt()
	_decide(crocs)


## Routine terrestrial pursuit stays within 24 px of water and 1.5 s of continuous land
## chase (Species Spec 2, provisional; stricter than the profile's inland limit).
const HUNT_INLAND := 24.0
const LAND_CHASE := 1.5
var land_chase: float = 0.0
var fail_reason: String = ""


func _hunt_still_valid() -> bool:
	if not target.alive or target.departed or target.grapple != null:
		fail_reason = "target_gone"
		return false
	if target.airborne:
		fail_reason = "airborne"
		return false
	land_chase = land_chase + cfg.perception_interval if (c.terrain == TerrainQuery.LAND and state == S.STALK) else 0.0
	if land_chase > LAND_CHASE:
		fail_reason = "land_chase"
		return false
	var persist = float(c.traits.get("persist", 1.0))
	if not Perception.is_remembered(c, target):
		target_lost += cfg.perception_interval
		# go to the last known position, search briefly, then abandon (no hidden tracking)
		return target_lost <= ec.search_timeout * persist
	target_lost = 0.0
	target_pos = Perception.known_pos(c, c.memory[target.entity_id])
	if not _within_limits(target_pos) or _inland(target_pos) > HUNT_INLAND:
		fail_reason = "out_of_range"
		return false
	if chase_time > ec.hunt_timeout * persist:
		fail_reason = "budget"
		return false
	return true


func _fail_hunt() -> void:
	if target:
		# shared failure memory: 6 / 12 / 20 s per-target cooldown (Species Spec 5)
		SpeciesKit.record_failure(c, target, "bank_ambush", fail_reason if fail_reason != "" else "lost")
	fail_reason = ""
	_end_goal()


func _end_goal() -> void:
	land_chase = 0.0
	target = null
	target_carcass = null
	target_lost = 0.0
	chase_time = 0.0
	ambush_time = 0.0
	carcass_wait = 0.0
	brain.clear()
	state = S.PATROL
	patrol_timer = 0.0


func _decide(_crocs: Array) -> void:
	var cands: Array = []
	var hungry = c.hunger >= ec.need_eligible or c.hp_frac() <= 0.70
	var found_food = false
	if hungry:
		for id in c.memory.keys():
			var o: Animal = c.memory[id]["animal"]
			if not is_instance_valid(o) or not o.alive or o.grapple != null or o.departed:
				continue
			if o.is_croc() and (boss or not _is_croc_food(o)):
				continue
			if boss and o.species == &"zebra":
				continue   # MVP 7.5: the dominant croc eats fish/gazelle
			if not o.is_croc():
				# Species Spec 4.1: diet/relationship, flight state and pursuit cooldown are
				# hard gates; hunger never overrides them
				if SpeciesKit.hunt_gate(c, o, "bank_ambush") != "":
					continue
			var p = Perception.known_pos(c, c.memory[id])
			if not _within_limits(p) or _inland(p) > HUNT_INLAND:
				continue
			var via = _viability(o)
			if via <= 0.0:
				continue
			var fv = _food_value(o.carcass_key())
			var sc = c.hunger + brain.urg(c.hunger) + 0.25 * fv * via + _injury_need() - brain.travel_cost(p) - brain.risk_cost(p) - 25.0 * (1.0 - via)
			cands.append(brain.cand(&"hunt", sc, o, p, "hunt%d" % o.entity_id))
			found_food = true
		for m in c.carcass_mem:
			var cc = m["cc"]
			if not is_instance_valid(cc) or cc.portions_left <= 0 or not _within_limits(cc.global_position):
				continue
			if SpeciesKit.cooldown_active(c, cc.death_id + 1000000):
				continue
			var pen = 0.0
			var cl = cc.claimant
			if cl and is_instance_valid(cl) and cl.alive and cl != c and cl.is_croc():
				pen = 35.0 if cl.grip > c.grip * 1.1 else 15.0
			var sc = c.hunger + brain.urg(c.hunger) + 0.25 * _food_value(cc.table_key, int(m["left"])) + _injury_need() \
				- brain.travel_cost(cc.global_position) - brain.risk_cost(cc.global_position) - pen
			cands.append(brain.cand(&"scavenge", sc, cc, cc.global_position, "scav%d" % cc.death_id))
			found_food = true
		# a recent splash/struggle nearby is worth a look when hungry
		if eco.sim_time - disturb_t < disturb_window and _within_limits(disturb_pos):
			cands.append(brain.cand(&"investigate", c.hunger * disturb_conf - brain.travel_cost(disturb_pos) - brain.risk_cost(disturb_pos), null, disturb_pos, "investigate"))
	no_food_t = no_food_t + cfg.perception_interval if (c.hunger >= ec.need_urgent and not found_food) else 0.0
	# territorial contest against an intruding peer (ordinary only)
	if not boss and has_claim:
		var pressure = minf(100.0, intrusion_times.size() * cfg.perception_interval * 10.0)
		for e in Perception.remembered(c, func(o: Animal): return o.is_croc() and not o.is_boss):
			if _dist_home(e["pos"]) > ec.intrusion_radius:
				continue
			var o: Animal = e["animal"]
			if _is_bigger_threat(o):
				continue
			var tv = territory_value(home)
			var sc = (35.0 + tv * 0.35 + pressure * 0.35) * float(c.traits.get("aggr", 1.0)) - brain.risk_cost(e["pos"])
			cands.append(brain.cand(&"contest", sc, o, e["pos"], "contest%d" % o.entity_id))
	# rest at a deep anchor near home
	if c.fatigue > ec.rest_eligible or (brain.intent == &"rest" and c.fatigue > ec.need_satisfied):
		var rp = _rest_point()
		cands.append(brain.cand(&"rest", c.fatigue + brain.urg(c.fatigue) - brain.travel_cost(rp) - brain.risk_cost(rp), null, rp, "rest"))
	# patrol / roam
	cands.append(brain.cand(&"patrol", 25.0 - brain.travel_cost(home) * 0.5 - brain.risk_cost(home), null, home, "patrol"))
	if relocate_target != null:
		cands.append(brain.cand(&"relocate", ec.relocate_utility if has_claim else 45.0, null, relocate_target, "relocate"))
	if migrate_gate:
		cands.append(brain.cand(&"migrate", ec.relocate_utility, migrate_gate, migrate_gate.pos, "migrate"))
	var changed = brain.choose(cands, cfg.perception_interval)
	match brain.intent:
		&"hunt":
			if changed or target != brain.target:
				target = brain.target
				target_pos = brain.pos
				target_lost = 0.0
				chase_time = 0.0
				ambush_time = 0.0
				target_carcass = null
				if eco.telemetry:
					eco.telemetry.event("hunt_started", {"id": c.entity_id, "target": target.entity_id, "tsp": String(target.species), "score": int(brain.score)})
			state = S.STALK
		&"scavenge":
			target_carcass = brain.target
			target = null
			state = S.SEEK_PREY if state != S.WAIT_CARCASS else S.WAIT_CARCASS
		&"contest":
			duel_target = brain.target
			duel_reason = &"territory"
			if changed:
				display_time = 1.0
				if eco.telemetry:
					eco.telemetry.event("contest", {"id": c.entity_id, "vs": duel_target.entity_id, "why": "territory"})
			state = S.DUEL
		&"rest":
			state = S.REST
		&"investigate":
			if state != S.INVESTIGATE and eco.telemetry:
				eco.telemetry.event("investigate", {"id": c.entity_id, "sp": "croc", "x": int(c.global_position.x), "y": int(c.global_position.y)})
			state = S.INVESTIGATE
		&"relocate":
			state = S.RELOCATE
		&"migrate":
			state = S.MIGRATE
		_:
			if state != S.PATROL:
				state = S.PATROL


func _rest_point() -> Vector2:
	var best = home
	var bd = INF
	for s in eco.habitat.deeps:
		var d = s.pos.distance_to(home)
		if d < bd and d <= home_radius:
			bd = d
			best = s.pos
	return best


## Emergency rules for ordinary crocs: flee a stronger opponent / when badly hurt;
## a direct attack provokes a defensive duel.
func _think_rival_emergency(crocs: Array, nearest_big: Dictionary) -> void:
	if state == S.FLEE:
		if crocs.is_empty():
			threat_lost += cfg.perception_interval
		else:
			threat_lost = 0.0
		if threat_lost >= 4.0:
			state = S.PATROL
			duel_target = null
			brain.clear()
		return
	if not nearest_big.is_empty():
		var o: Animal = nearest_big["animal"]
		var ratio = o.grip / maxf(c.grip, 0.01)
		var bold = float(c.traits.get("bold", 1.0))
		if nearest_big["dist"] <= 60.0 * bold and (ratio > 1.7 or (ratio > 1.35 and c.hp_frac() < 0.70)):
			_start_flee(nearest_big["pos"])
			return
	if c.hp_frac() <= 0.25 and (duel_target != null or not crocs.is_empty()):
		_start_flee(crocs[0]["pos"] if not crocs.is_empty() else c.global_position + Vector2.RIGHT)
		return
	if duel_target and (not duel_target.alive or duel_target.departed):
		duel_target = null
	if duel_target == null:
		if state == S.DUEL:
			_end_goal()
		return
	# defending against an attacker, or an ongoing territorial contest
	var known = Perception.is_remembered(c, duel_target)
	if not known:
		target_lost += cfg.perception_interval
		if target_lost > ec.search_timeout:
			duel_target = null
			_end_goal()
			return
	else:
		target_lost = 0.0
	if duel_reason == &"territory":
		var dp = duel_target.global_position if not known else Perception.known_pos(c, c.memory[duel_target.entity_id])
		if _dist_home(dp) > home_radius:
			# intruder left: the stronger animal drives the weaker away without killing it
			duel_target = null
			_end_goal()
			return
	elif duel_reason == &"carcass":
		var cc = target_carcass
		if cc == null or not is_instance_valid(cc) or cc.portions_left <= 0 or cc.claimant != duel_target:
			duel_target = null
			_end_goal()
			return
	if not _within_limits(duel_target.global_position):
		duel_target = null
		_end_goal()
		return
	state = S.DUEL
	target = null


func _think_boss(crocs: Array) -> void:
	if hostile and (not hostile.alive or hostile.departed):
		hostile = null
	if hostile and not _within_limits(hostile.global_position):
		hostile = null if not Perception.is_remembered(c, hostile) else hostile
	for e in crocs:
		var o: Animal = e["animal"]
		if o.is_player and _dist_home(e["pos"]) <= home_radius:
			hostile = o
	if hostile and Perception.is_remembered(c, hostile) and _within_limits(Perception.known_pos(c, c.memory[hostile.entity_id])):
		duel_target = hostile
		duel_reason = &"attacked"
		target_lost = 0.0
		state = S.DUEL
		target = null
		target_carcass = null
	elif state == S.DUEL:
		target_lost += cfg.perception_interval
		if target_lost > 2.0 or (hostile and not _within_limits(hostile.global_position)):
			duel_target = null
			if hostile and not Perception.is_remembered(c, hostile):
				hostile = null
			_end_goal()


## Species Spec 8.7: a croc that perceives a dangerous non-prey animal (hippo) close by
## evaluates it and voluntarily relocates. No repulsion field: only perceived animals.
const YIELD_GAP := 18.0


func _yield_to_wildlife() -> bool:
	for e in Perception.remembered(c, func(o: Animal): return not o.is_croc() and not o.airborne and Relations.has(c, o, Relations.THREAT_NEAR | Relations.THREAT | Relations.THREAT_BIGGER)):
		var o: Animal = e["animal"]
		var gap = float(e["dist"]) - o.radius - c.radius
		var hostile_now = o.controller is WildAI and o.controller.state in [WildAI.S.DEFEND, WildAI.S.ATTACK] and o.controller.defend_target == c
		if gap <= YIELD_GAP or hostile_now:
			if c.act == Crocodile.Act.GRAPPLE_HOLDER:
				return false
			EcoMemory.add_threat(c, o, e["pos"], ec.conf_direct, ec.decay_direct, &"direct")
			if eco.telemetry:
				eco.telemetry.event("yield", {"id": c.entity_id, "sp": String(c.species), "vs": o.entity_id, "vsp": String(o.species)})
			_start_flee(e["pos"])
			return true
		break
	return false


func _start_flee(threat_p: Vector2) -> void:
	state = S.FLEE
	threat_lost = 0.0
	c.fear = maxf(c.fear, ec.fear_direct)
	if c.act == Crocodile.Act.FEEDING:
		c.stop_feed()
	brain.force(brain.cand(&"flee", 999.0, null, threat_p, "flee"))
	var away = (c.global_position - threat_p).normalized()
	if away == Vector2.ZERO:
		away = Vector2.DOWN
	for i in 16:
		var ang = away.angle() + c.ai_rng.randf_range(-1.0, 1.0)
		var p: Vector2 = c.global_position + Vector2.from_angle(ang) * c.ai_rng.randf_range(90.0, 140.0)
		if TerrainQuery.is_water(p) and TerrainQuery.in_bounds(p, 10):
			flee_point = p
			return
	var y = clampf(c.global_position.y + signf(away.y if away.y != 0 else 1.0) * 110.0, 20.0, cfg.world_size.y - 20.0)
	flee_point = Vector2(TerrainQuery.center_x(y), y)


# ------------------------------------------------------------------ territory (every 2 s)
func territory_value(site: Vector2) -> float:
	var now: float = eco.sim_time
	var n = 0
	for o in food_obs:
		if now - float(o["t"]) <= ec.food_obs_expire and site.distance_to(o["pos"]) <= ec.claim_radius:
			n += 1
	var food = minf(1.0, n / 5.0)
	var water = 0
	var shelter = 0.0
	var fr_sum = 0.0
	var fr_n = 0
	for id in c.known_sites.keys():
		var s = eco.habitat.sites[id]
		var d = s.pos.distance_to(site)
		if s.kind == &"drink" and d <= ec.claim_radius:
			water += 1
		elif s.kind == &"deep" and d <= 40.0:
			shelter = 1.0
		elif s.kind == &"aquatic" and d <= ec.claim_radius:
			var f = float(c.known_sites[id]["frac"])
			if f >= 0.0:
				fr_sum += f
				fr_n += 1
	var scarcity = 0.5 if fr_n == 0 else 1.0 - fr_sum / fr_n
	var risk = EcoMemory.risk_at(c, site)
	return clampf(45.0 + 20.0 * food + 15.0 * minf(1.0, water / 3.0) + 10.0 * shelter - 45.0 * risk - 20.0 * scarcity, 0.0, 100.0)


func evaluate_territory(dt: float) -> void:
	if boss or not c.alive:
		return
	var tm = eco.territory
	food_obs = food_obs.filter(func(o): return eco.sim_time - float(o["t"]) <= ec.food_obs_expire)
	var best = null
	var best_v = -INF
	for p in eco.habitat.territory_sites:
		if p.distance_to(c.global_position) > ec.candidate_range or (has_claim and p == home):
			continue
		var v = territory_value(p)
		if v > best_v or (v == best_v and best != null and p.distance_to(c.global_position) < best.distance_to(c.global_position)):
			best = p
			best_v = v
	if has_claim:
		var cur_v = territory_value(home)
		unsafe_t = unsafe_t + dt if EcoMemory.risk_at(c, home) >= ec.unsafe_risk else 0.0
		var n_food = 0
		for o in food_obs:
			if home.distance_to(o["pos"]) <= ec.claim_radius:
				n_food += 1
		unproductive_t = unproductive_t + dt if (minf(1.0, n_food / 5.0) < 0.2 and c.hunger >= 70.0) else 0.0
		better_t = better_t + dt if (best != null and best_v >= cur_v + ec.better_margin) else 0.0
		if relocate_target == null and best != null and (unsafe_t >= ec.unsafe_time or unproductive_t >= ec.unproductive_time or better_t >= ec.better_time):
			relocate_target = best
			if eco.telemetry:
				eco.telemetry.event("relocate", {"id": c.entity_id, "to_x": int(best.x), "to_y": int(best.y), "unsafe": unsafe_t, "unprod": unproductive_t, "better": better_t})
		# abandonment: far from home while fleeing / migrating
		var away = _dist_home(c.global_position) > home_radius + ec.abandon_extra and (state == S.FLEE or state == S.MIGRATE or state == S.RELOCATE)
		outside_t = outside_t + dt if away else 0.0
		if outside_t >= ec.abandon_time:
			tm.release(c, "abandoned")
	else:
		roam_t += dt
		if relocate_target == null and best != null:
			relocate_target = best
		if roam_t >= ec.roam_leave_time and c.hunger >= 70.0 and migrate_gate == null:
			eco.migration.request_departure(c)


## Physical arrival at a candidate: claim after 3 s within 15 px with no stronger defender seen.
func _tick_relocate(dt: float) -> void:
	if relocate_target == null:
		_end_goal()
		return
	var p: Vector2 = relocate_target
	var d = c.global_position.distance_to(p)
	if d > ec.claim_arrive:
		settle_t = 0.0
		_move_toward(p, c.water_speed * cfg.croc_patrol_mult)
		return
	c.desired_velocity = Vector2.ZERO
	settle_t += dt
	for m in c.contacts:
		var o = m["animal"]
		if is_instance_valid(o) and o.alive and o.grip > c.grip and eco.sim_time - float(m["t"]) < ec.claim_settle and m["pos"].distance_to(p) <= ec.claim_radius:
			settle_t = 0.0
	if settle_t >= ec.claim_settle:
		eco.territory.claim(c, p)
		relocate_target = null
		settle_t = 0.0
		unsafe_t = 0.0
		unproductive_t = 0.0
		better_t = 0.0
		_end_goal()


# ------------------------------------------------------------------ tick (60 Hz)
func tick(dt: float) -> void:
	if not c.alive:
		return
	c.activity = &""
	c.desired_velocity = Vector2.ZERO
	match c.act:
		Crocodile.Act.GRAPPLE_VICTIM:
			state = S.GRAPPLED
			c.activity = &"combat"
			return
		Crocodile.Act.GRAPPLE_HOLDER:
			c.activity = &"combat"
			_tick_holding(dt)
			return
		Crocodile.Act.FEEDING:
			state = S.FEED
			for e in Perception.remembered(c, func(o: Animal): return o.is_croc() and _is_bigger_threat(o)):
				if e["dist"] < 40.0:
					c.stop_feed()
					break
			return
		Crocodile.Act.LUNGE_TELEGRAPH:
			state = S.TELEGRAPH_LUNGE if state != S.DUEL else S.DUEL
			c.activity = &"combat"
			return
		Crocodile.Act.LUNGE, Crocodile.Act.BITE_WINDUP:
			state = S.COMMITTED_ATTACK if state != S.DUEL else S.DUEL
			c.activity = &"combat"
			return
		Crocodile.Act.BITE_RECOVERY:
			if state != S.DUEL and state != S.FLEE:
				state = S.RECOVER
	if state == S.RECOVER and c.act == Crocodile.Act.FREE:
		state = S.STALK if target else (S.SEEK_PREY if target_carcass else S.PATROL)
	match state:
		S.PATROL:
			_tick_patrol(dt)
		S.REST:
			var rp = brain.pos
			if c.global_position.distance_to(rp) > 8.0:
				_move_toward(rp, c.water_speed * cfg.croc_patrol_mult)
			else:
				if not c.submerged and c.terrain == TerrainQuery.DEEP and _free():
					c.request_submerge_toggle()
				c.activity = &"rest" if c.fear < 10.0 else &""
				if c.fatigue <= ec.need_satisfied:
					_end_goal()
		S.SEEK_PREY, S.WAIT_CARCASS:
			_tick_seek_carcass(dt)
		S.STALK:
			chase_time += dt
			_tick_stalk(dt)
		S.DUEL:
			c.activity = &"combat"
			_tick_duel(dt)
		S.FLEE:
			c.activity = &"flee"
			_tick_flee()
		S.RECOVER:
			_move_toward(c.global_position, 0.0)
		S.INVESTIGATE:
			if c.global_position.distance_to(disturb_pos) < 10.0 or eco.sim_time - disturb_t > 6.0:
				_end_goal()   # found nothing: return to prior goals
			else:
				_move_toward(disturb_pos, c.water_speed * cfg.croc_patrol_mult)
		S.RELOCATE:
			_tick_relocate(dt)
		S.MIGRATE:
			if migrate_gate == null:
				_end_goal()
			else:
				_move_toward(migrate_gate.pos, c.water_speed * cfg.croc_patrol_mult)
	if c.activity == &"" and c.desired_velocity.length_squared() > 1.0:
		c.activity = &"travel"
	var settling = state == S.RELOCATE and relocate_target != null and c.global_position.distance_to(relocate_target) <= ec.claim_arrive
	if brain.stuck(dt, (state == S.RELOCATE or state == S.MIGRATE or state == S.SEEK_PREY or state == S.INVESTIGATE) and c.act == Crocodile.Act.FREE and not settling):
		if state == S.RELOCATE:
			relocate_target = null
		_end_goal()
	_post_move()


func _tick_patrol(dt: float) -> void:
	patrol_timer -= dt
	if patrol_timer <= 0.0:
		patrol_timer = c.ai_rng.randf_range(3.0, 6.0)
		_pick_patrol()
	if c.global_position.distance_to(patrol_target) < 6.0:
		return
	_move_toward(patrol_target, c.water_speed * cfg.croc_patrol_mult)


func _move_toward(p: Vector2, speed: float) -> void:
	var d = p - c.global_position
	if d.length() < 2.0 or speed <= 0.0:
		c.desired_velocity = Vector2.ZERO
		return
	c.desired_velocity = d.normalized() * speed
	c.desired_facing = d.angle()


func _post_move() -> void:
	if c.desired_velocity.length_squared() > 0.0:
		var ahead = c.global_position + c.desired_velocity.normalized() * 6.0
		if _inland(ahead) > c.profile.max_pursuit_inland:
			c.desired_velocity = TerrainQuery.deeper_direction(c.global_position) * c.desired_velocity.length()


func _tick_seek_carcass(dt: float) -> void:
	var cc = target_carcass
	if cc == null or not is_instance_valid(cc) or cc.portions_left <= 0:
		_end_goal()
		return
	var d: float = c.global_position.distance_to(cc.global_position)
	var cl = cc.claimant
	var other = cl != null and is_instance_valid(cl) and cl.alive and cl != c
	if d <= c.radius + cfg.feed_range_bonus - 1.0:
		c.desired_velocity = Vector2.ZERO
		if not other:
			if _free() and c.request_feed(cc):
				state = S.FEED
			return
	if other and d <= 60.0:
		# dispute (spec 8.1): contest, wait, or leave
		var want = c.hunger >= ec.contest_hunger or c.hp_frac() <= 0.70
		var ratio = c.grip / maxf(cl.grip, 0.01)
		if cl.is_croc() and not cl.is_boss and want and ratio >= ec.contest_ratio and not boss:
			duel_target = cl
			duel_reason = &"carcass"
			display_time = 0.6
			state = S.DUEL
			if eco.telemetry:
				eco.telemetry.event("contest", {"id": c.entity_id, "vs": cl.entity_id, "why": "carcass", "body": cc.death_id})
			return
		if cl.grip > c.grip * 1.1 or cl.is_boss or cl.is_player and cl.grip > c.grip:
			brain.ban(brain.key, ec.blacklist_time)
			_end_goal()
			return
		state = S.WAIT_CARCASS
		carcass_wait += dt
		c.desired_facing = (cc.global_position - c.global_position).angle()
		if d < 40.0:
			_move_toward(c.global_position + (c.global_position - cc.global_position).normalized() * 10.0, c.water_speed * 0.3)
		if carcass_wait > 6.0:
			brain.ban(brain.key, ec.blacklist_time)
			_end_goal()
		return
	state = S.SEEK_PREY
	_move_toward(cc.global_position, c.water_speed * cfg.croc_patrol_mult if c.terrain != TerrainQuery.LAND else c.land_speed)


func _tick_stalk(dt: float) -> void:
	if target == null or not target.alive:
		_end_goal()
		return
	var tp = target_pos
	var fresh = Perception.is_remembered(c, target) and eco.sim_time - float(c.memory[target.entity_id]["seen"]) < 0.21
	if fresh:
		tp = target.global_position
	var d = c.global_position.distance_to(tp)
	if not Perception.is_remembered(c, target) and d < 8.0:
		return   # searched the last known position; think() abandons after the timeout
	if _free() and not c.submerged and c.terrain == TerrainQuery.DEEP and not Perception.is_remembered(target, c):
		c.request_submerge_toggle()
	var spd = c.water_speed * cfg.croc_patrol_mult
	if target.is_land_animal() and TerrainQuery.at(tp) == TerrainQuery.LAND:
		# water-side approach; wait in ambush up to 8 s if the prey stays inland
		var lat = TerrainQuery.lateral(tp)
		var shore = Vector2(TerrainQuery.center_x(tp.y) + signf(lat) * (TerrainQuery.wet_half(tp.y) - 4.0), tp.y)
		if c.global_position.distance_to(shore) > 6.0 and d > 30.0:
			_move_toward(shore, spd)
		elif d > 30.0 + target.radius:
			ambush_time += dt
			c.desired_velocity = Vector2.ZERO
			if ambush_time > ec.ambush_wait:
				fail_reason = "ambush_timeout"
				_fail_hunt()
				return
		else:
			_move_toward(tp, spd)
	else:
		_move_toward(tp, spd)
	c.desired_facing = (tp - c.global_position).angle()
	if not _free() or not fresh:
		return
	var in_front = _angle_to(tp) <= 30.0
	var lunge_range = 30.0 if c.terrain != TerrainQuery.LAND else 18.0
	c.grapple_desire = not target.is_fish() and target.radius >= 4.0
	if d <= _bite_range(target) and in_front:
		c.request_bite(c.grapple_desire)
	elif d - target.radius <= lunge_range and in_front:
		c.request_lunge(target)


func _tick_holding(_dt: float) -> void:
	var l = c.grapple
	if l == null:
		return
	var v: Animal = l.victim
	var low_st = 15.0 if boss else 12.0
	if not v.alive or c.stamina < low_st or (l.ratio < 0.55 and not boss):
		c.request_release()
		return
	if v.is_land_animal() and v.terrain != TerrainQuery.DEEP:
		c.desired_velocity = TerrainQuery.deeper_direction(v.global_position) * c.water_speed
	elif v.is_croc():
		c.desired_velocity = Vector2.ZERO
	var roll_st = 40.0 if boss else 35.0
	if c.stamina >= roll_st and v.hp > 0.0:
		c.request_roll()


func _tick_duel(dt: float) -> void:
	var t = duel_target
	if t == null or not t.alive:
		duel_target = null
		_end_goal()
		return
	var e: Dictionary = c.memory.get(t.entity_id, {})
	var tp: Vector2 = Perception.known_pos(c, e) if not e.is_empty() else t.global_position
	var to = tp - c.global_position
	var d = to.length()
	c.desired_facing = to.angle()
	if c.submerged:
		c.request_submerge_toggle()
	var pref_min = 38.0 if boss else 32.0
	var pref_max = 54.0 if boss else 45.0
	var low = 25.0
	var resume = 60.0 if boss else 0.55 * c.max_stamina
	if c.stamina < low:
		disengaging = true
	elif c.stamina >= resume:
		disengaging = false
	var retreat = boss and c.hp_frac() <= 0.30 and _dist_home(c.global_position) > 80.0
	var spd = c.water_speed * (0.8 if boss else 0.75)
	if c.terrain == TerrainQuery.LAND:
		spd = c.land_speed
	if retreat:
		_move_toward(home, spd)
		c.desired_facing = to.angle()
		_try_attack(t, tp, d, true)
		return
	if disengaging:
		var back = c.global_position - to.normalized() * 20.0
		if d < (60.0 if boss else 55.0):
			_move_toward(back, spd)
			c.desired_facing = to.angle()
		return
	# brief territorial display: approach and face before the first attack
	if display_time > 0.0 and duel_reason != &"attacked":
		display_time -= dt
		if d > pref_max:
			_move_toward(tp, spd * 0.6)
		c.desired_facing = to.angle()
		return
	var side = to.normalized().orthogonal() * duel_side
	var radial = Vector2.ZERO
	if d > pref_max:
		radial = to.normalized()
	elif d < pref_min:
		radial = -to.normalized()
	var mv = (radial + side * 0.6).normalized() * spd
	c.desired_velocity = mv
	if not _within_limits(c.global_position + mv.normalized() * 8.0):
		c.desired_velocity = (home - c.global_position).normalized() * spd
	_try_attack(t, tp, d, false)


func _try_attack(t: Animal, tp: Vector2, d: float, only_bite: bool) -> void:
	if not _free():
		return
	var ratio = _ratio_est(t)
	c.grapple_desire = ratio >= (0.75 if boss else 0.80)
	var ang = _angle_to(tp)
	var br = _bite_range(t)
	var t_recovering = t is Crocodile and (t as Crocodile).is_recovering()
	var bite_gap = 1.20 if boss else 0.9
	if d <= br and ang <= 35.0 and c.since_bite_start >= bite_gap:
		c.request_bite(c.grapple_desire)
		return
	if only_bite:
		return
	var lunge_range = (52.0 if c.terrain != TerrainQuery.LAND else 28.0) if boss else (30.0 if c.terrain != TerrainQuery.LAND else 18.0)
	var lunge_gap = 2.0 if boss else 0.85
	if d - t.radius <= lunge_range and ang <= (35.0 if boss else 30.0) and c.since_lunge_start >= lunge_gap and c.stamina >= 25.0:
		if t_recovering and d <= br + 6.0:
			c.request_bite(c.grapple_desire)
		else:
			c.request_lunge(t)


func _tick_flee() -> void:
	var spd = c.water_speed if c.terrain != TerrainQuery.LAND else c.land_speed
	if c.global_position.distance_to(flee_point) < 8.0:
		c.desired_velocity = Vector2.ZERO
		return
	_move_toward(flee_point, spd)
	if duel_target and duel_target.alive and _free():
		var d = c.global_position.distance_to(duel_target.global_position)
		if d <= _bite_range(duel_target) and _angle_to(duel_target.global_position) <= 35.0:
			c.grapple_desire = false
			c.request_bite(false)
