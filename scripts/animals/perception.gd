class_name Perception
extends RefCounted
## Shared detection formula (spec 6.2). Deterministic; no randomness.

static var cfg: BalanceConfig


static func target_visibility(target: Animal, observer: Animal) -> float:
	var v = 1.0
	var maxs = target.terrain_max_speed()
	var sp = target.velocity.length()
	if target.is_lunging() or (maxs > 0.0 and sp > cfg.fast_fraction * maxs):
		v *= cfg.fast_visibility
	elif maxs <= 0.0 or sp < cfg.slow_fraction * maxs:
		v *= cfg.slow_visibility
	if TerrainQuery.in_reeds(target.global_position) and (maxs <= 0.0 or sp < cfg.reed_speed_fraction * maxs):
		v *= cfg.reed_visibility
	if target.is_croc() and target.submerged:
		var c = target as Crocodile
		if observer.is_herbivore():
			v *= c.act_value(&"submerged_vis_herbivore", cfg.submerged_vis_herbivore)
		elif observer.is_fish():
			v *= cfg.submerged_vis_fish
		else:
			v *= cfg.submerged_vis_croc
	return maxf(v, 0.10)


static func facing_modifier(observer: Animal, target: Animal) -> float:
	if not observer.is_herbivore():
		return 1.0
	var to = target.global_position - observer.global_position
	if rad_to_deg(CombatResolver.angle_between(observer.facing_vec(), to)) > cfg.rear_angle_deg:
		return cfg.rear_modifier
	return 1.0


static func effective_range(observer: Animal, target: Animal) -> float:
	var r = observer.awareness * target_visibility(target, observer) * facing_modifier(observer, target)
	return clampf(r, cfg.min_detect_range, cfg.scan_factor * observer.awareness)


static func detects(observer: Animal, target: Animal) -> bool:
	return observer.global_position.distance_to(target.global_position) <= effective_range(observer, target)


## Perception tick: refresh memory with every animal currently detected.
## Candidates come from the spatial hash (cells intersecting the max scan range),
## then the exact detection formula decides (Ecosystem Spec 4, 13).
static func perceive(observer: Animal) -> void:
	var eco = observer.eco
	var now: float = eco.sim_time
	var scan = observer.awareness * cfg.scan_factor
	var cands: Array = eco.spatial.query(observer.global_position, scan) if eco.spatial else eco.animals
	var newly: Array = []
	for a in cands:
		if a == observer or not a.alive or a.departed:
			continue
		var d = observer.global_position.distance_to(a.global_position)
		if d > scan:
			continue
		if d <= effective_range(observer, a):
			var fresh_new = not observer.memory.has(a.entity_id)
			var e: Dictionary = observer.memory.get(a.entity_id, {})
			e["animal"] = a
			e["pos"] = a.global_position
			e["seen"] = now
			if not e.has("forced_until"):
				e["forced_until"] = -1.0
			observer.memory[a.entity_id] = e
			if fresh_new:
				newly.append(a)
			if eco.ecology_on:
				EcoSense.on_seen(observer, a, fresh_new)
	# forget stale
	for id in observer.memory.keys():
		var e: Dictionary = observer.memory[id]
		var an: Animal = e["animal"]
		if not is_instance_valid(an) or not an.alive or an.departed or (now - float(e["seen"]) > cfg.memory_time and now > float(e["forced_until"])):
			observer.memory.erase(id)
	if eco.ecology_on and not observer.is_player:
		EcoSense.after_perceive(observer, newly)


## Known position of a remembered animal: live while force-detected, otherwise last observed.
static func known_pos(observer: Animal, e: Dictionary) -> Vector2:
	if observer.eco.sim_time <= float(e["forced_until"]):
		return (e["animal"] as Animal).global_position
	return e["pos"]


## Returns remembered entries matching predicate, nearest first (ties by ID).
static func remembered(observer: Animal, pred: Callable) -> Array:
	var out = []
	for id in observer.memory.keys():
		var e: Dictionary = observer.memory[id]
		var an: Animal = e["animal"]
		if not is_instance_valid(an) or not an.alive:
			continue
		if pred.call(an):
			var p = known_pos(observer, e)
			out.append({"animal": an, "pos": p, "dist": observer.global_position.distance_to(p), "fresh": observer.eco.sim_time - float(e["seen"]) < 0.01 or observer.eco.sim_time <= float(e["forced_until"])})
	out.sort_custom(func(x, y): return x["dist"] < y["dist"] or (x["dist"] == y["dist"] and x["animal"].entity_id < y["animal"].entity_id))
	return out


static func is_remembered(observer: Animal, a: Animal) -> bool:
	return observer.memory.has(a.entity_id)
