class_name HerbivoreAI
extends RefCounted
## Gazelle / zebra behaviour driven by needs, memory and utility (Ecosystem Spec 5, 6).
## Intents: forage, water, rest, regroup, explore, migrate. Emergency flight overrides.
## Combat stays in the shared systems (drowning, grapple, zebra kicks).

enum S { GRAZE, SEEK_GRASS, SEEK_WATER, WAIT_SLOT, DRINK, REST, FLEE, REGROUP, EXPLORE, MIGRATE, GRAPPLED, DEAD }
const NAMES := ["GRAZE", "SEEK_GRASS", "SEEK_WATER", "WAIT_SLOT", "DRINK", "REST", "FLEE", "REGROUP", "EXPLORE", "MIGRATE", "GRAPPLED", "DEAD"]

var a: Animal
var eco
var cfg: BalanceConfig
var ec: EcologyConfig
var brain: EcoBrain
var state: int = S.GRAZE
var group_id: int = 0
var home: Vector2
var side: int = -1                   # own bank; land routes never cross the river
var is_zebra: bool = false
var pinned: bool = false             # tests: hold the current routine state (still flees)

var drink_time: float = 0.0          # legacy/test hook
var graze_target: Vector2
var graze_wait: float = 0.0
var graze_timer: float = 0.0
var wait_time: float = 0.0
var slot_idx: int = -1
var threat_lost: float = 0.0
var threat_pos: Vector2
var threat_dist: float = 999.0
var flee_dir: Vector2 = Vector2.RIGHT
var cornered: bool = false
var escaped_at: float = -99.0
var migrate_gate = null
var explore_pos: Vector2
var explore_until: float = -1.0
# zebra free kick
var kick_cd: float = 0.0
var kick_windup: float = -1.0
var kick_target: Animal = null


func _init(p_animal: Animal, p_group, p_home: Vector2) -> void:
	a = p_animal
	eco = a.eco
	cfg = a.cfg
	ec = eco.eco_cfg
	brain = EcoBrain.new(a, ec)
	group_id = p_group.id if p_group else 0
	home = p_home
	var lat = TerrainQuery.lateral(p_home)
	side = -1 if lat < 0.0 else 1
	is_zebra = a.species == &"zebra"
	graze_target = a.global_position


func state_name() -> String:
	return NAMES[state]


func intent_name() -> String:
	return String(brain.intent)


func is_kicking() -> bool:
	return kick_windup >= 0.0


func on_grabbed() -> void:
	state = S.GRAPPLED
	kick_windup = -1.0
	_release_all()


func on_released() -> void:
	state = S.FLEE
	threat_lost = 0.0


func _release_all() -> void:
	if eco.habitat:
		eco.habitat.release_slots(a)
	slot_idx = -1
	a.activity_site = null


func _routine() -> bool:
	return state != S.FLEE and state != S.GRAPPLED and state != S.DEAD


func _threats() -> Array:
	return Perception.remembered(a, func(o: Animal): return o.is_croc())


# ---------------------------------------------------------------- think (5 Hz)
func think() -> void:
	if not a.alive:
		state = S.DEAD
		return
	if state == S.GRAPPLED:
		return
	Perception.perceive(a)
	var th = _threats()
	if not th.is_empty():
		threat_pos = th[0]["pos"]
		threat_dist = th[0]["dist"]
		if state != S.FLEE:
			if state == S.DRINK or state == S.SEEK_WATER or state == S.WAIT_SLOT:
				if eco.telemetry:
					eco.telemetry.event("drink_interrupted", {"id": a.entity_id, "sp": String(a.species), "thirst": int(a.thirst)})
			_release_all()
			state = S.FLEE
			brain.force(brain.cand(&"flee", 999.0, th[0]["animal"], threat_pos, "flee"))
		threat_lost = 0.0
		_choose_flee_dir(th[0]["animal"])
		return
	if state == S.FLEE:
		return   # sprint stop handled in tick
	a.fear = maxf(0.0, a.fear - ec.fear_decay * cfg.perception_interval)
	if pinned:
		return
	_decide()


func _decide() -> void:
	var cands: Array = []
	var hab = eco.habitat
	var g = a.group
	var shared = g.shared_site if g and eco.sim_time < g.shared_until else null
	# forage
	if a.hunger > ec.need_eligible or (brain.intent == &"forage" and a.hunger > ec.need_satisfied):
		for id in a.known_sites.keys():
			var s = hab.sites[id]
			if s.kind != &"grass" or s.side != side:
				continue
			var units = EcoMemory.known_units(a, s)
			var active = brain.key == "forage%d" % s.id
			if units < ec.patch_min_units and not (active and s.stock > 0.0):
				continue
			var sc = a.hunger + brain.urg(a.hunger) - brain.travel_cost(s.pos) - brain.risk_cost(s.pos)
			if shared == s and g.shared_kind == &"forage":
				sc += 8.0 * a.traits["social"]
			cands.append(brain.cand(&"forage", sc, s, s.pos, "forage%d" % s.id))
	# water
	if a.thirst > ec.need_eligible or (brain.intent == &"water" and a.thirst > ec.need_satisfied) \
			or (shared and g.shared_kind == &"water" and a.thirst >= ec.follower_thirst):
		var opts = []
		for id in a.known_sites.keys():
			var s = hab.sites[id]
			if s.kind == &"drink" and s.side == side:
				opts.append(s)
		if shared and g.shared_kind == &"water" and not opts.has(shared) and shared.side == side:
			opts.append(shared)
		for s in opts:
			var sc = a.thirst + brain.urg(a.thirst) - brain.travel_cost(s.pos) - brain.risk_cost(s.pos)
			var rec: Dictionary = a.known_sites.get(s.id, {})
			if not rec.is_empty() and int(rec.get("free", -1)) == 0 and brain.key != "water%d" % s.id:
				sc -= 10.0   # last seen fully occupied
			if shared == s:
				sc += 8.0 * a.traits["social"]
			cands.append(brain.cand(&"water", sc, s, s.pos, "water%d" % s.id))
	# rest
	var rest_ok = a.fatigue > ec.rest_eligible or (brain.intent == &"rest" and a.fatigue > ec.need_satisfied) \
			or (eco.sim_time - escaped_at < 20.0 and a.fatigue > ec.rest_after_escape)
	if rest_ok:
		for id in a.known_sites.keys():
			var s = hab.sites[id]
			if s.kind == &"rest" and s.side == side:
				var sc = a.fatigue + brain.urg(a.fatigue) - brain.travel_cost(s.pos) - brain.risk_cost(s.pos)
				cands.append(brain.cand(&"rest", sc, s, s.pos, "rest%d" % s.id))
	# regroup
	if g:
		var c = g.center
		var d = a.global_position.distance_to(c)
		if d > ec.follow_dist_land and g.leader != a:
			var sc = clampf(d / 3.0, 0.0, 60.0) * a.traits["social"] - brain.risk_cost(c)
			cands.append(brain.cand(&"regroup", sc, null, c, "regroup"))
	# explore (always feasible fallback)
	if eco.sim_time > explore_until:
		explore_pos = _pick_explore()
		explore_until = eco.sim_time + 12.0
	cands.append(brain.cand(&"explore", 18.0 - brain.travel_cost(explore_pos) * 0.25 - brain.risk_cost(explore_pos), null, explore_pos, "explore"))
	# migrate (proposed by MigrationManager / group leader)
	if migrate_gate:
		cands.append(brain.cand(&"migrate", ec.relocate_utility, migrate_gate, migrate_gate.pos, "migrate"))
	var changed = brain.choose(cands, cfg.perception_interval)
	if changed:
		_on_new_intent()
	# leader shares its water / forage destination with the herd
	if g and g.leader == a and brain.target != null and is_instance_valid(brain.target) and brain.target is HabitatMap.Site:
		if brain.intent == &"water" and a.thirst >= ec.leader_share_thirst:
			g.shared_site = brain.target
			g.shared_kind = &"water"
			g.shared_until = eco.sim_time + 20.0
		elif brain.intent == &"forage":
			g.shared_site = brain.target
			g.shared_kind = &"forage"
			g.shared_until = eco.sim_time + 20.0


func _on_new_intent() -> void:
	_release_all()
	match brain.intent:
		&"forage":
			state = S.SEEK_GRASS
			graze_target = _point_in(brain.target)
		&"water":
			state = S.SEEK_WATER
			slot_idx = eco.habitat.reserve_slot(brain.target, a)
			wait_time = 0.0
		&"rest":
			state = S.REST
		&"regroup":
			state = S.REGROUP
		&"migrate":
			state = S.MIGRATE
		_:
			state = S.EXPLORE


func _point_in(s) -> Vector2:
	for i in 8:
		var p = s.pos + Vector2.from_angle(eco.rng_wander.randf_range(-PI, PI)) * eco.rng_wander.randf_range(0.0, s.radius * 0.7)
		if TerrainQuery.at(p) == TerrainQuery.LAND and TerrainQuery.in_bounds(p, 6):
			return p
	return s.pos


func _pick_explore() -> Vector2:
	# thirsty with no usable water known: explore toward the river on this bank
	var toward_river = a.thirst > ec.need_eligible
	for i in 12:
		var ang = eco.rng_wander.randf_range(-PI, PI)
		if toward_river and i < 8:
			ang = Vector2(-side, 0).angle() + eco.rng_wander.randf_range(-0.9, 0.9)
		# followers wander around the herd, not away from it
		var base = a.global_position
		var g = a.group
		if g and g.leader != a and not toward_river and a.global_position.distance_to(g.center) < 200.0:
			base = g.center
		var p = base + Vector2.from_angle(ang) * eco.rng_wander.randf_range(40.0 if base == a.global_position else 10.0, 150.0 if base == a.global_position else 50.0)
		if TerrainQuery.at(p) == TerrainQuery.LAND and TerrainQuery.in_bounds(p, 12) \
				and signf(TerrainQuery.lateral(p)) == side and absf(TerrainQuery.lateral(p)) > cfg.shallow_half_width + 30.0:
			return p
	return home


func _choose_flee_dir(threat: Animal) -> void:
	var away = a.global_position - threat_pos
	if away.length_squared() < 0.01:
		away = -a.facing_vec()
	away = away.normalized()
	if a.terrain == TerrainQuery.DEEP:
		flee_dir = TerrainQuery.dry_direction(a.global_position)
		return
	var to_home = (home - a.global_position)
	var bias = away
	if to_home.length() > 20.0 and to_home.normalized().dot(away) > -0.2:
		bias = (away * 0.75 + to_home.normalized() * 0.25).normalized()
	var best = Vector2.ZERO
	var found_safe = false
	for i in 13:
		var step = deg_to_rad(15.0) * ceili(i / 2.0) * (1 if i % 2 == 0 else -1)
		var d = bias.rotated(step)
		var p = a.global_position + d * 20.0
		if not TerrainQuery.in_bounds(p, a.radius + 2.0):
			continue
		if TerrainQuery.at(p) == TerrainQuery.LAND:
			best = d
			found_safe = absf(rad_to_deg(d.angle_to(away))) <= 60.0
			break
	if best == Vector2.ZERO:
		best = away
	flee_dir = best
	var near_wall = not TerrainQuery.in_bounds(a.global_position, a.radius + 10.0)
	cornered = (not found_safe) or near_wall
	if is_zebra and cornered and kick_cd <= 0.0 and kick_windup < 0.0 and threat and threat.alive:
		if a.global_position.distance_to(threat.global_position) <= cfg.zebra_cornered_range + threat.radius:
			kick_windup = 0.0
			kick_target = threat


# ---------------------------------------------------------------- tick (60 Hz)
func _move_to(p: Vector2, speed: float, arrive: float = 3.0) -> bool:
	var d = p - a.global_position
	if d.length() <= arrive:
		a.desired_velocity = Vector2.ZERO
		return true
	var dir = d.normalized()
	# keep routine land routes on this bank: steer away from the river unless the
	# destination itself is at the shore (drinking)
	var ahead = a.global_position + dir * 14.0
	var shore_goal = absf(TerrainQuery.lateral(p)) <= cfg.shallow_half_width + 4.0
	if not shore_goal and absf(TerrainQuery.lateral(ahead)) < cfg.shallow_half_width + 6.0:
		dir = (dir + Vector2(signf(TerrainQuery.lateral(a.global_position)), 0.0) * 1.2).normalized()
	a.desired_velocity = dir * speed
	a.desired_facing = dir.angle()
	return false


func tick(dt: float) -> void:
	if kick_cd > 0.0:
		kick_cd -= dt
	a.activity = &""
	if not a.alive or state == S.GRAPPLED:
		a.desired_velocity = Vector2.ZERO
		if state == S.GRAPPLED:
			a.activity = &"combat"
		return
	var land = a.land_speed
	if a.exhausted and a.stamina > cfg.exhausted_recover_threshold:
		a.exhausted = false
	if kick_windup >= 0.0:
		_tick_kick(dt)
		return
	var walk = land * cfg.routine_speed_mult
	var travel = land * (0.55 if is_zebra else 0.65)
	var travelling = false
	match state:
		S.FLEE:
			a.activity = &"flee"
			var th = _threats()
			if th.is_empty():
				threat_lost += dt
			else:
				threat_lost = 0.0
				threat_dist = th[0]["dist"]
			var stop_after = ec.flee_stop_zebra if is_zebra else ec.flee_stop_gazelle
			if threat_lost >= stop_after or (th.size() == 1 and threat_dist > 150.0):
				escaped_at = eco.sim_time
				state = S.REGROUP
				brain.clear()
				if eco.telemetry:
					eco.telemetry.count("escapes")
			a.spend_stamina(cfg.flee_cost_herbivore * dt)
			if a.stamina <= 0.0:
				a.exhausted = true
			var m = cfg.exhausted_flee_mult if a.exhausted else 1.0
			var dir = flee_dir
			if a.terrain == TerrainQuery.DEEP:
				dir = TerrainQuery.dry_direction(a.global_position)
			a.desired_velocity = dir * a.terrain_max_speed() * m
			a.desired_facing = dir.angle()
		S.GRAZE, S.SEEK_GRASS:
			var s = brain.target
			if not (s is HabitatMap.Site):
				state = S.EXPLORE
			elif state == S.SEEK_GRASS:
				travelling = true
				if _move_to(graze_target, travel, 6.0) or a.global_position.distance_to(s.pos) <= s.radius * 0.8:
					state = S.GRAZE
					graze_wait = eco.rng_wander.randf_range(0.6, 1.4)
			else:
				a.activity = &"graze"
				a.activity_site = s
				if s.stock <= 0.0 or a.hunger <= ec.need_satisfied:
					if eco.telemetry and s.stock <= 0.0:
						eco.telemetry.count("patch_depleted_left")
					brain.clear()
					state = S.EXPLORE
				elif graze_wait > 0.0:
					graze_wait -= dt
					a.desired_velocity = Vector2.ZERO
				elif _move_to(graze_target, walk * 0.6, 2.0):
					graze_wait = eco.rng_wander.randf_range(0.8, 2.0)
					graze_target = _point_in(s)
		S.SEEK_WATER, S.WAIT_SLOT:
			var s = brain.target
			if not (s is HabitatMap.Site):
				state = S.EXPLORE
			else:
				if slot_idx < 0:
					slot_idx = eco.habitat.reserve_slot(s, a)
				if slot_idx < 0:
					state = S.WAIT_SLOT
					wait_time += dt
					var wp = s.pos + Vector2(side * 26.0, 0.0)
					_move_to(wp, travel, 4.0)
					if wait_time > ec.slot_arrival_timeout:
						brain.ban(brain.key, ec.blacklist_time)
						brain.clear()
						state = S.EXPLORE
				else:
					state = S.SEEK_WATER
					travelling = true
					var sp: Vector2 = s.slot_pos[slot_idx]
					if eco.habitat.slot_of(s, a) != slot_idx:
						slot_idx = -1   # reservation expired
					elif _move_to(sp, travel, 2.5):
						state = S.DRINK
						if eco.telemetry:
							eco.telemetry.event("drink_started", {"id": a.entity_id, "sp": String(a.species), "site": s.id, "thirst": int(a.thirst)})
		S.DRINK:
			a.desired_velocity = Vector2.ZERO
			var cx = TerrainQuery.center_x(a.global_position.y)
			a.desired_facing = (Vector2(cx, a.global_position.y) - a.global_position).angle()
			a.activity = &"drink"
			a.activity_site = brain.target
			if not pinned and a.thirst <= ec.need_satisfied:
				if eco.telemetry:
					eco.telemetry.event("drink_completed", {"id": a.entity_id, "sp": String(a.species), "thirst": int(a.thirst)})
				_release_all()
				brain.clear()
				state = S.EXPLORE
		S.REST:
			var s = brain.target
			if s is HabitatMap.Site and a.global_position.distance_to(s.pos) > s.radius * 0.6:
				travelling = true
				_move_to(s.pos, walk)
			else:
				a.desired_velocity = Vector2.ZERO
				a.activity = &"rest" if a.fear < 10.0 else &""
				if a.fatigue <= ec.need_satisfied:
					brain.clear()
					state = S.EXPLORE
		S.REGROUP:
			var g = a.group
			if g == null or a.global_position.distance_to(g.center) < 20.0:
				a.desired_velocity = Vector2.ZERO
			else:
				travelling = true
				_move_to(g.center, travel, 18.0)
		S.MIGRATE:
			var gt = migrate_gate
			if gt == null:
				state = S.EXPLORE
			else:
				travelling = true
				_move_to(gt.pos, travel, 1.0)
		S.EXPLORE:
			if brain.intent == &"none" or a.global_position.distance_to(brain.pos) < 6.0:
				a.desired_velocity = Vector2.ZERO
			else:
				travelling = true
				_move_to(brain.pos, walk)
	if travelling and a.activity == &"":
		a.activity = &"travel"
	if brain.stuck(dt, travelling and _routine()):
		_release_all()
		brain.clear()
		state = S.EXPLORE
	# never deliberately walk into deep water on routine movement
	if _routine() and a.desired_velocity.length_squared() > 0.0:
		var ahead = a.global_position + a.desired_velocity.normalized() * (a.radius + 4.0)
		if TerrainQuery.at(ahead) == TerrainQuery.DEEP:
			a.desired_velocity = TerrainQuery.dry_direction(a.global_position) * a.desired_velocity.length()
	if a.terrain == TerrainQuery.DEEP and state != S.FLEE:
		var dd = TerrainQuery.dry_direction(a.global_position)
		a.desired_velocity = dd * a.terrain_max_speed()
		a.desired_facing = dd.angle()


func _tick_kick(dt: float) -> void:
	kick_windup += dt
	a.desired_velocity = Vector2.ZERO
	a.activity = &"combat"
	if kick_target and is_instance_valid(kick_target):
		a.desired_facing = (a.global_position - kick_target.global_position).angle()  # face away
	if kick_windup >= cfg.zebra_cornered_windup:
		kick_windup = -1.0
		kick_cd = cfg.zebra_cornered_cooldown
		if kick_target and is_instance_valid(kick_target) and kick_target.alive and not a.is_held():
			if a.global_position.distance_to(kick_target.global_position) <= cfg.zebra_cornered_range + kick_target.radius:
				CombatResolver.apply_damage(kick_target, cfg.zebra_kick_damage, a, &"kick")
				eco.on_kick(a, kick_target)
		kick_target = null
