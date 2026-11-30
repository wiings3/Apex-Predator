class_name MigrationManager
extends RefCounted
## Open-system population flows (Ecosystem Spec 10): bounded immigration budgets,
## staged arrivals through authored gates, and physical departures. Knows global
## counts/resources for admission only; individual animals never see them.

var eco
var cfg: EcologyConfig
var budgets: Dictionary = {}       # species -> float
var last_group_start: Dictionary = {}
var arrivals: Array = []           # staged groups
var timers: Dictionary = {}        # animal id -> {food, danger, crowd, cooldown, since}
var acc: float = 0.0
var immigrated: Dictionary = {}
var emigrated: Dictionary = {}
var deferred: Dictionary = {}      # reason -> count
var SPECIES: Array = ["fish", "gazelle", "zebra", "croc"]   # enabled roster (Species Spec 7.1)
const GROUP_INIT := {"fish": 4, "gazelle": 7, "zebra": 4, "croc": 1}
const WATER_ENTRY := ["fish", "croc", "bigfish", "turtle", "hippo", "frog"]


func _init(p_eco, p_cfg: EcologyConfig) -> void:
	eco = p_eco
	cfg = p_cfg
	if eco.has_method("enabled_species"):
		SPECIES = eco.enabled_species()
	for sp in SPECIES:
		budgets[sp] = float(cfg.immigration[sp][5])
		last_group_start[sp] = -9999.0
		immigrated[sp] = 0
		emigrated[sp] = 0


func living(sp: String) -> int:
	var n = 0
	for a in eco.animals:
		if a.alive and not a.departed and not a.is_player and String(a.species) == sp and not a.is_boss:
			n += 1
	return n


func reserved(sp: String) -> int:
	var n = 0
	for r in arrivals:
		if r["species"] == sp:
			n += int(r["count"]) - int(r["spawned"])
	return n


func total_living() -> int:
	var n = 0
	for a in eco.animals:
		if a.alive and not a.departed and not a.is_player:
			n += 1
	return n


func total_reserved() -> int:
	var n = 0
	for r in arrivals:
		n += int(r["count"]) - int(r["spawned"])
	return n


func habitat_fraction(sp: String) -> float:
	var b = cfg.bands
	match sp:
		"fish", "turtle": return eco.habitat.mean_frac(&"aquatic")
		"gazelle", "zebra", "hippo", "warthog": return eco.habitat.mean_frac(&"grass")
		"frog", "monitor": return eco.habitat.mean_frac(&"insects") if not eco.habitat.insects.is_empty() else 0.0
		"heron", "bigfish": return clampf(living("fish") / float(b["fish"][2]), 0.0, 1.0)
		"hyena", "lion": return clampf((living("gazelle") / float(b["gazelle"][2]) + living("zebra") / float(b["zebra"][2])) * 0.5, 0.0, 1.0)
		"vulture":
			# recent local carrion availability (aggregate admission data only)
			return 1.0 if eco.carcasses.size() > 0 else 0.2
		_:
			return clampf((living("fish") / float(b["fish"][2]) + living("gazelle") / float(b["gazelle"][2]) + living("zebra") / float(b["zebra"][2])) / 3.0, 0.0, 1.0)


func _defer(sp: String, reason: String) -> void:
	var k = sp + ":" + reason
	deferred[k] = int(deferred.get(k, 0)) + 1
	if eco.telemetry:
		eco.telemetry.count("migration_deferred")
		if reason != "budget" and reason != "deficit":
			eco.telemetry.event("migration_deferred", {"sp": sp, "why": reason})


# ---------------------------------------------------------------- per tick
func tick(dt: float) -> void:
	for sp in SPECIES:
		var row: Array = cfg.immigration[sp]
		budgets[sp] = minf(float(row[1]), float(budgets[sp]) + float(row[0]) * dt)
	_process_arrivals()
	_process_departures()
	acc += dt
	if acc >= cfg.migration_interval:
		acc -= cfg.migration_interval
		for sp in SPECIES:
			_consider_immigration(sp)
		_evaluate_emigration()


func _consider_immigration(sp: String) -> void:
	var band: Array = cfg.bands[sp]
	var row: Array = cfg.immigration[sp]
	var liv = living(sp)
	var res = reserved(sp)
	var desired = int(band[2])
	var deficit = maxi(0, desired - liv - res)
	if deficit <= 0:
		_defer(sp, "deficit")
		return
	var low = liv < int(band[1])
	var hf = habitat_fraction(sp)
	if sp == "croc":
		if hf < cfg.croc_habitat_min:
			_defer(sp, "food")
			return
		if eco.territory.unclaimed_sites().is_empty():
			_defer(sp, "no_territory")
			return
	elif hf < cfg.habitat_food_min:
		_defer(sp, "food")
		return
	if eco.sim_time - float(last_group_start[sp]) < float(row[4]):
		_defer(sp, "interval")
		return
	var avail = int(floor(float(budgets[sp])))
	if avail < 1:
		_defer(sp, "budget")
		return
	var headroom = mini(int(band[3]) - liv - res, cfg.global_cap - total_living() - total_reserved())
	var n = eco.rng_mig.randi_range(int(row[2]), int(row[3]))
	n = mini(n, mini(avail, mini(headroom, deficit)))
	if n <= 0:
		_defer(sp, "cap")
		return
	if n == 1 and int(row[2]) >= 2 and not low:
		_defer(sp, "single")
		return
	var p = 0.90 if low else 0.25 + 0.50 * clampf(float(deficit) / desired, 0.0, 1.0)
	if eco.rng_mig.randf() >= p:
		_defer(sp, "roll")
		return
	var gate = _pick_gate(sp)
	if gate == null:
		_defer(sp, "gate_blocked")
		return
	budgets[sp] = float(budgets[sp]) - n
	last_group_start[sp] = eco.sim_time
	var stage = 0
	if sp == "croc":
		var r = eco.rng_mig.randf()
		var ps = cfg.croc_arrival_stage_p
		stage = 0 if r < ps[0] else (1 if r < ps[0] + ps[1] else 2)
	arrivals.append({"species": sp, "gate": gate, "count": n, "spawned": 0, "next": eco.sim_time, "t0": eco.sim_time, "group": null, "stage": stage})
	if eco.telemetry:
		eco.telemetry.event("arrival_reserved", {"sp": sp, "n": n, "gate": gate.name, "budget": snappedf(budgets[sp], 0.01)})


func _gates_for(sp: String, side: int = 0) -> Array:
	var out = []
	for g in eco.habitat.gates:
		var water = sp in WATER_ENTRY
		if g.water == water and (side == 0 or g.side == side):
			out.append(g)
	return out


func _gate_clear(g, sp: String, strict: bool) -> bool:
	for a in eco.spatial.query(g.pos, cfg.gate_clear_radius):
		if not a.alive or a.global_position.distance_to(g.pos) > cfg.gate_clear_radius:
			continue
		if a.grapple != null:
			return false
		if a is Crocodile and (a.act == Crocodile.Act.LUNGE or a.act == Crocodile.Act.BITE_WINDUP or a.act == Crocodile.Act.LUNGE_TELEGRAPH):
			return false
		if sp != "croc" and a.is_croc():
			return false
		if sp == "croc" and a.is_croc():
			return false   # never stage a new crocodile beside an established (stronger) one
		if strict and a.global_position.distance_to(g.pos) < 8.0:
			return false
	return true


func _pick_gate(sp: String):
	var gs = _gates_for(sp)
	# seeded order, independent of rendering
	for i in range(gs.size() - 1, 0, -1):
		var j = eco.rng_mig.randi_range(0, i)
		var t = gs[i]
		gs[i] = gs[j]
		gs[j] = t
	for g in gs:
		if _gate_clear(g, sp, false):
			return g
	return null


func _process_arrivals() -> void:
	var done = []
	for r in arrivals:
		if eco.sim_time < float(r["next"]):
			continue
		var g = r["gate"]
		if eco.sim_time - float(r["t0"]) > cfg.arrival_cancel + cfg.arrival_stagger * int(r["count"]):
			var refund = int(r["count"]) - int(r["spawned"])
			budgets[r["species"]] = minf(float(cfg.immigration[r["species"]][1]), float(budgets[r["species"]]) + refund)
			if eco.telemetry and refund > 0:
				eco.telemetry.event("arrival_cancelled", {"sp": r["species"], "refund": refund, "gate": g.name})
			done.append(r)
			continue
		if not _gate_clear(g, r["species"], true):
			r["next"] = eco.sim_time + 0.5
			continue
		var a = eco.spawn_immigrant(r["species"], g, r)
		r["spawned"] = int(r["spawned"]) + 1
		immigrated[r["species"]] = int(immigrated[r["species"]]) + 1
		r["next"] = eco.sim_time + cfg.arrival_stagger
		if eco.telemetry:
			eco.telemetry.event("spawn", {"id": a.entity_id, "sp": r["species"], "gate": g.name, "group": a.group.id if a.group else 0, "stage": a.npc_stage if a is Crocodile else -1})
		if int(r["spawned"]) >= int(r["count"]):
			done.append(r)
	for r in done:
		arrivals.erase(r)


# ---------------------------------------------------------------- departures
func _evaluate_emigration() -> void:
	var dt = cfg.migration_interval
	var now = eco.sim_time
	for a in eco.animals:
		if not a.alive or a.is_player or a.is_boss or a.departed or a.controller == null:
			continue
		var tm: Dictionary = timers.get(a.entity_id, {"food": 0.0, "danger": 0.0, "crowd": 0.0, "cooldown": -1.0, "since": -1.0})
		timers[a.entity_id] = tm
		var ctrl = a.controller
		if ctrl.migrate_gate != null:
			# abandon a journey that never gets made (other needs keep winning)
			if now - float(tm["since"]) > 120.0:
				ctrl.migrate_gate = null
				tm["cooldown"] = now + cfg.migrate_retry
			continue
		if now < float(tm["cooldown"]):
			continue
		var sp = String(a.species)
		tm["food"] = float(tm["food"]) + dt if a.hunger >= cfg.need_urgent else 0.0
		var reason = ""
		if float(tm["food"]) >= cfg.emigrate_food_fail:
			reason = "food"
		if a.is_croc():
			pass   # roaming crocs request departure from their own territory evaluation
		else:
			var risky = EcoMemory.risk_at(a, a.global_position) >= cfg.unsafe_risk
			if risky:
				for id in a.known_sites.keys():
					if EcoMemory.risk_at(a, eco.habitat.sites[id].pos) < cfg.unsafe_risk:
						risky = false
						break
			tm["danger"] = float(tm["danger"]) + dt if risky else 0.0
			if float(tm["danger"]) >= cfg.emigrate_danger:
				reason = "danger"
			var crowd = 0
			for o in eco.spatial.query(a.global_position, cfg.crowd_radius):
				if o.alive and o.species == a.species and o.global_position.distance_to(a.global_position) <= cfg.crowd_radius:
					crowd += 1
			var local = eco.habitat.sites_near(a.global_position, cfg.crowd_radius + 40.0, &"aquatic" if a.is_aquatic() else &"grass")
			var lf = 1.0
			if not local.is_empty():
				lf = 0.0
				for s in local:
					lf += s.frac()
				lf /= local.size()
			tm["crowd"] = float(tm["crowd"]) + dt if (crowd > 2 * int(GROUP_INIT.get(sp, 2)) and lf < cfg.crowd_resource) else 0.0
			if float(tm["crowd"]) >= cfg.crowd_time:
				reason = "crowding"
		if reason != "":
			request_departure(a, reason)


func _nearest_gate(a: Animal):
	var sp = String(a.species)
	var side = 0
	if a.is_land_animal():
		side = -1 if TerrainQuery.lateral(a.global_position) < 0.0 else 1
	var best = null
	var bd = INF
	for g in _gates_for(sp, side):
		var d = g.pos.distance_to(a.global_position)
		if d < bd:
			bd = d
			best = g
	return best


func request_departure(a: Animal, reason: String = "roaming") -> void:
	var g = _nearest_gate(a)
	if g == null or a.controller == null:
		return
	a.controller.migrate_gate = g
	var tm: Dictionary = timers.get(a.entity_id, {"food": 0.0, "danger": 0.0, "crowd": 0.0, "cooldown": -1.0, "since": -1.0})
	tm["since"] = eco.sim_time
	timers[a.entity_id] = tm
	if eco.telemetry:
		eco.telemetry.event("migration_start", {"id": a.entity_id, "sp": String(a.species), "why": reason, "gate": g.name})
	# a group leader proposes; members follow only if their own needs permit
	var grp = a.group
	if grp and grp.leader == a:
		grp.migrate_gate = g
		for m in grp.living():
			if m == a or m.controller == null or m.controller.migrate_gate != null:
				continue
			if m.hunger >= cfg.need_urgent or m.thirst >= cfg.need_urgent or m.fear > 50.0:
				continue
			m.controller.migrate_gate = g
			var mt: Dictionary = timers.get(m.entity_id, {"food": 0.0, "danger": 0.0, "crowd": 0.0, "cooldown": -1.0, "since": -1.0})
			mt["since"] = eco.sim_time
			timers[m.entity_id] = mt


func _process_departures() -> void:
	for a in eco.animals.duplicate():
		if not a.alive or a.departed or a.controller == null or a.is_player or a.is_boss:
			continue
		var g = a.controller.migrate_gate
		if g == null or a.global_position.distance_to(g.pos) > cfg.gate_exit_dist:
			continue
		if a.grapple != null:
			continue
		if a is Crocodile and a.act != Crocodile.Act.FREE:
			continue
		var threatened = false
		var is_c = a.is_croc()
		for e in Perception.remembered(a, func(o: Animal): return (o.is_croc() and o != a) if is_c else Relations.is_threat(a, o)):
			if e["dist"] <= cfg.gate_threat_block:
				threatened = true
				break
		if threatened:
			continue   # a chase at the map edge stays a real hunt
		eco.depart(a, g)
		emigrated[String(a.species)] = int(emigrated[String(a.species)]) + 1
