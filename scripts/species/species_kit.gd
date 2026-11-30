class_name SpeciesKit
extends RefCounted
## Shared species capability rules (Species Instincts Spec 2, 4, 5): terrain legality
## per movement mode, legal approach points, hard feasibility gates with reason codes,
## the strategy viability estimate, and bounded pursuit failure memory. Pure helpers;
## nothing here moves an animal or creates food.

const T_LAND := 1
const T_SHALLOW := 2
const T_DEEP := 4

static var ec: EcologyConfig


static func mask_of(list: PackedStringArray) -> int:
	var m = 0
	for t in list:
		match t:
			"land": m |= T_LAND
			"shallow": m |= T_SHALLOW
			"deep": m |= T_DEEP
	return m


static func cell_bit(p: Vector2) -> int:
	match TerrainQuery.at(p):
		TerrainQuery.LAND: return T_LAND
		TerrainQuery.SHALLOW: return T_SHALLOW
	return T_DEEP


## May `a` stand at `p` (routine or emergency permission)? Airborne birds ignore terrain.
static func terrain_ok(a: Animal, p: Vector2, emergency: bool = false) -> bool:
	if a.airborne:
		return TerrainQuery.in_bounds(p, 2.0)
	if not TerrainQuery.in_bounds(p, a.radius):
		return false
	var m = a.route_mask | (a.emerg_mask if emergency else 0)
	if m == 0:
		return true
	if cell_bit(p) & m == 0:
		return false
	var p2 = a.profile
	if p2 and p2.max_shore_dist >= 0.0 and not emergency and TerrainQuery.at(p) == TerrainQuery.LAND:
		return Relations.shore_dist(p) <= p2.max_shore_dist
	return true


## A legal standing point from which `a` can reach `tp` with `reach` (px), searched on
## the straight line from the target towards the actor and sideways along the bank.
## Returns Vector2.INF when none exists (spec 2: never project an unreachable target).
static func approach_point(a: Animal, tp: Vector2, reach: float) -> Vector2:
	if terrain_ok(a, tp):
		return tp
	var to = a.global_position - tp
	var base = to.normalized() if to.length_squared() > 0.01 else Vector2.RIGHT
	for ang in [0.0, 0.5, -0.5, 1.0, -1.0, 1.57, -1.57]:
		var dir = base.rotated(ang)
		var d = 2.0
		while d <= reach:
			var q = tp + dir * d
			if terrain_ok(a, q):
				return q
			d += 2.0
	return Vector2.INF


static func allies_near(a: Animal, r: float) -> int:
	var g = a.group
	if g == null:
		return 0
	var n = 0
	for m in g.members:
		if m != a and is_instance_valid(m) and m.alive and not m.departed and m.global_position.distance_to(a.global_position) <= r:
			n += 1
	return n


# ---------------------------------------------------------------- failure memory (spec 5)
static func cooldown_active(a: Animal, t) -> bool:
	if t == null:
		return false
	var id = t.entity_id if t is Animal else int(t)
	return float(a.pursuit_cd.get(id, -1.0)) > a.eco.sim_time


## Record a failed/abandoned pursuit: 6 s per-target cooldown, 12 s after a second failure
## within 30 s, at most 20 s; bounded negative memory (8 entries, 30 s).
static func record_failure(a: Animal, t: Animal, strategy: String, reason: String) -> void:
	var now = a.eco.sim_time
	if t != null:
		var hist: Array = a.fail_log.get(t.entity_id, [])
		hist = hist.filter(func(x): return now - float(x) <= 30.0)
		hist.append(now)
		a.fail_log[t.entity_id] = hist
		var cd = 6.0 if hist.size() <= 1 else (12.0 if hist.size() == 2 else 20.0)
		a.pursuit_cd[t.entity_id] = now + cd
	a.neg_mem.append({"sp": String(t.species) if t else "", "pos": t.global_position if t else a.global_position, "strategy": strategy, "t": now})
	while a.neg_mem.size() > 8:
		a.neg_mem.pop_front()
	if a.eco.telemetry:
		a.eco.telemetry.event("hunt_failed", {"id": a.entity_id, "sp": String(a.species), "target": t.entity_id if t else 0,
			"tsp": String(t.species) if t else "", "strategy": strategy, "why": reason})


## Modest penalty for repeating a recently failed strategy in the same area.
static func negative_penalty(a: Animal, t: Animal, strategy: String) -> float:
	var now = a.eco.sim_time
	var pen = 0.0
	var keep: Array = []
	for m in a.neg_mem:
		if now - float(m["t"]) > 30.0:
			continue
		keep.append(m)
		if m["strategy"] == strategy and (m["pos"] as Vector2).distance_to(t.global_position) <= 80.0:
			pen += 6.0
	a.neg_mem = keep
	return minf(pen, 18.0)


static func reject(a: Animal, why: String) -> String:
	if a.eco.telemetry:
		a.eco.telemetry.count("reject_" + why)
	return why


# ---------------------------------------------------------------- hard gates (spec 4.1)
## Returns "" when every mandatory hunt gate passes, else the reason code.
static func hunt_gate(a: Animal, t: Animal, strategy: String) -> String:
	if not a.alive:
		return "dead"
	if t == null or not is_instance_valid(t) or not t.alive or t.departed or t == a:
		return reject(a, "target_invalid")
	if t.is_boss or (t.is_player and not a.is_croc() and not Relations.has(a, t, Relations.PREY | Relations.COND)):
		return reject(a, "protected")
	if a.group != null and t.group == a.group:
		return reject(a, "ally")
	if Relations.live_food(a, t) == 0:
		return reject(a, "diet")
	if t.airborne:
		return reject(a, "airborne")   # no ground attack reaches a flying bird
	if not a.is_croc():
		if strategy == "" or not strategy in a.profile.strategies:
			return reject(a, "no_strategy")
		var reach = maxf(a.profile.attack_reach, 2.0) + t.radius
		if approach_point(a, t.global_position, reach) == Vector2.INF:
			return reject(a, "unreachable")
	if cooldown_active(a, t):
		return reject(a, "cooldown")
	return ""


## Carcass feeding gates: diet, nondepleted, and a legal feeding position within reach.
## A carcass that still holds food. Removed carcasses are always consumed first, so
## this never depends on when the engine actually frees the node (determinism).
static func cc_live(cc) -> bool:
	return cc != null and is_instance_valid(cc) and not cc.consumed and cc.portions_left > 0


static func carcass_gate(a: Animal, cc) -> String:
	if cc == null or not is_instance_valid(cc) or cc.consumed or cc.portions_left <= 0:
		return reject(a, "carcass_gone")
	if not Relations.carrion_ok(a, cc.table_key):
		return reject(a, "carrion_diet")
	if a.airborne and not "flight" in a.profile.modes:
		return reject(a, "mode")
	if not a.is_croc():
		var saved = a.airborne
		a.airborne = false
		var ap = approach_point(a, cc.global_position, a.radius + cc.radius + 4.0)
		a.airborne = saved
		if ap == Vector2.INF:
			return reject(a, "carcass_unreachable")
	if cooldown_active(a, cc.death_id + 1000000):
		return reject(a, "cooldown")
	return ""


# ---------------------------------------------------------------- viability (spec 4.2)
## Heuristic success estimate from observed state only (never hidden stats/decisions).
static func estimate(a: Animal, t: Animal, strategy: String) -> Dictionary:
	var d = a.global_position.distance_to(t.global_position)
	var my_speed = a.terrain_max_speed() if not a.airborne else a.profile.air_speed
	if my_speed <= 0.0:
		my_speed = maxf(a.land_speed, a.water_speed)
	var t_speed = maxf(1.0, t.terrain_max_speed())
	var approach = d / maxf(1.0, my_speed)
	var intercept = 1.0
	match strategy:
		"wade_strike", "hop_strike":
			intercept = 1.0 if d <= a.profile.attack_reach + t.radius + 2.0 else 0.6
		"stalk":
			intercept = clampf(my_speed / t_speed * 0.9 + 0.25, 0.0, 1.0)
		_:
			var budget = maxf(0.5, a.profile.chase_limit)
			intercept = clampf(my_speed / t_speed * 0.8 - approach / budget * 0.35 + 0.2, 0.0, 1.0)
	# control: can the attack actually kill or stop it (observed size/condition)
	var dmg = maxf(a.profile.attack_damage, a.bite_damage)
	var hits = ceilf(t.hp / maxf(0.1, dmg))
	var control = clampf(1.15 - 0.17 * (hits - 1.0), 0.0, 1.0)
	if t.exhausted or t.is_held():
		control = minf(1.0, control + 0.25)
	# escape: target's own escape options and nearby refuge
	var escape = 0.25
	if t.profile:
		if "fly" in t.profile.escapes:
			escape = 0.6
		elif "dive" in t.profile.escapes or "swim" in t.profile.escapes:
			escape = 0.45 if Relations.shore_dist(t.global_position) <= 30.0 else 0.25
	if t.hp_frac() < 0.5:
		escape *= 0.7
	var terr = 1.0 if terrain_ok(a, t.global_position) else 0.6
	var support = 0.0
	if "group_pursuit" in a.profile.strategies or a.profile.social == &"pride" or a.profile.social == &"clan":
		support = clampf(allies_near(a, 90.0) / 2.0, 0.0, 1.0)
	var injury = 0.0
	if t.profile and (t.profile.attack_damage > 0.0 or not t.profile.defenses.is_empty()):
		injury = clampf(t.radius / maxf(1.0, a.radius) * 0.25, 0.0, 0.6) * (1.0 - 0.5 * support)
	var p = clampf((0.45 * intercept + 0.55 * control) * (1.0 - 0.7 * escape) * terr + 0.15 * support, 0.0, 1.0)
	return {"p": p, "intercept": intercept, "control": control, "escape": escape, "terrain": terr, "support": support, "injury": injury, "dist": d}


## Spec 4.2 hunt score (heuristic, not a calibrated probability).
static func hunt_score(a: Animal, t: Animal, est: Dictionary, food_key: String) -> float:
	var row: Array = ec.carcass_table.get(food_key, [1, 0, 0.0, 0.0, 18.0, 0.5])
	var food = minf(100.0, float(row[0]) * float(row[4]) + 1.5 * float(row[2]))
	var bold = float(a.traits.get("bold", 1.0)) * (a.profile.boldness if a.profile else 1.0)
	var urgency = ec.urgency_bonus if a.hunger >= ec.need_urgent else 0.0
	var injury_need = 20.0 * (1.0 - a.hp_frac()) if a.hp_frac() <= 0.7 else 0.0
	var travel = minf(30.0, float(est["dist"]) / 10.0)
	var risk = 55.0 * float(est["injury"]) / maxf(0.1, bold)
	var effort = 20.0 * clampf(a.profile.chase_limit * 8.0 / maxf(1.0, a.max_stamina), 0.0, 1.0)
	var p = float(est["p"])
	return a.hunger + urgency + injury_need + 0.25 * food * p - travel - risk - effort - 25.0 * (1.0 - p)


static func min_p(a: Animal) -> float:
	return 0.15 if a.hunger >= 90.0 else 0.30
