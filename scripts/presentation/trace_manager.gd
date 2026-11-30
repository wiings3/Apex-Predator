class_name TraceManager
extends RefCounted
## Finite physical evidence attached to world positions (Addendum 7): hoof/foot tracks,
## swim wakes and drink ripples, wound marks and depleted remains. Records live on
## simulation time and exist off-camera; drawing never changes them. The only AI use
## is the flagged, local wound-evidence query (fresh_wound_near).

var eco
var pc: PresentationConfig
var marks: Dictionary = {&"track": [], &"wake": [], &"wound": [], &"remains": []}
var cells: Dictionary = {}          # "kind:cx:cy" -> count (routine dedupe)
var last_print: Dictionary = {}     # id -> Vector2 where the last track was laid
var last_wake: Dictionary = {}      # id -> sim time
var last_wound: Dictionary = {}     # id -> {pos, t}
var last_ripple: Dictionary = {}    # id -> sim time
var last_pos: Dictionary = {}       # id -> Vector2 (teleport guard)
var prune_acc: float = 0.0
var counters: Dictionary = {}


func _init(p_eco, p_pc: PresentationConfig) -> void:
	eco = p_eco
	pc = p_pc


func caps() -> Dictionary:
	return {&"track": pc.track_cap, &"wake": pc.wake_cap, &"wound": pc.wound_cap, &"remains": pc.remains_cap}


func _cell_key(kind: StringName, p: Vector2) -> String:
	return "%s:%d:%d" % [kind, int(floor(p.x / pc.trace_cell)), int(floor(p.y / pc.trace_cell))]


func add(kind: StringName, p: Vector2, life: float, dir: Vector2 = Vector2.RIGHT, routine: bool = true, src_ev: int = 0) -> bool:
	var key = _cell_key(kind, p)
	if routine and int(cells.get(key, 0)) >= pc.trace_per_cell:
		counters["cell_skip"] = int(counters.get("cell_skip", 0)) + 1
		return false
	var list: Array = marks[kind]
	list.append({"pos": p.round(), "t": eco.sim_time, "life": life, "dir": dir, "cell": key, "ev": src_ev})
	cells[key] = int(cells.get(key, 0)) + 1
	var cap = int(caps()[kind])
	while list.size() > cap:
		_drop(list.pop_front())
		counters["evicted_" + String(kind)] = int(counters.get("evicted_" + String(kind), 0)) + 1
	return true


func _drop(m: Dictionary) -> void:
	var n = int(cells.get(m["cell"], 0)) - 1
	if n <= 0:
		cells.erase(m["cell"])
	else:
		cells[m["cell"]] = n


## Called once per simulation tick after movement (deterministic; reads state only).
func step(dt: float) -> void:
	var now = eco.sim_time
	for a in eco.animals:
		if not a.alive or a.departed:
			continue
		var id = a.entity_id
		var p: Vector2 = a.global_position
		var prev = last_pos.get(id)
		last_pos[id] = p
		if prev == null or p.distance_to(prev) > pc.teleport_jump:
			# first sight / teleport / spawn: no cosmetic trail
			last_print[id] = p
			last_wound[id] = {"pos": p, "t": now}
			continue
		var spd = a.velocity.length()
		var concealed = PlayerObservations.concealed(a) or (a.is_player and a.submerged)
		# tracks: land movers on valid dry ground
		if a.terrain == TerrainQuery.LAND and not a.is_fish():
			var lp: Vector2 = last_print.get(id, p)
			var running = spd > a.land_speed * 0.7
			var step_d = pc.track_step_run if running else pc.track_step
			if p.distance_to(lp) >= step_d:
				last_print[id] = p
				var dir = (p - lp).normalized()
				if TerrainQuery.at(p) == TerrainQuery.LAND:
					add(&"track", p, pc.track_life, dir)
		else:
			last_print[id] = p
		# surfaced swim wake (routine, rate limited per actor); hidden movement leaves none
		if a.terrain != TerrainQuery.LAND and spd > 6.0 and not concealed and not a.is_fish():
			if now - float(last_wake.get(id, -99.0)) >= pc.wake_interval:
				last_wake[id] = now
				add(&"wake", p - a.velocity.normalized() * (a.radius + 1.0), pc.wake_life, a.velocity.normalized())
		# drink ripple: at entry and then every ripple_interval while actually drinking
		if a.activity == &"drink" and spd < 2.0:
			if now - float(last_ripple.get(id, -99.0)) >= pc.ripple_interval:
				last_ripple[id] = now
				add(&"wake", p + a.facing_vec() * (a.radius + 2.0), pc.ripple_life, a.facing_vec(), false)
		# wound trail: visible serious injury while moving, never from hidden movement
		if a.hp_frac() < pc.injury_frac and not concealed:
			var lw = last_wound.get(id, {"pos": p, "t": -99.0})
			if p.distance_to(lw["pos"]) >= pc.wound_step and now - float(lw["t"]) >= pc.wound_gap:
				last_wound[id] = {"pos": p, "t": now}
				add(&"wound", p, pc.wound_life, Vector2.RIGHT, false)
		else:
			last_wound[id] = {"pos": p, "t": now}
	prune_acc += dt
	if prune_acc >= 1.0:
		prune_acc = 0.0
		prune()


## Real splash/struggle disturbances leave a brief wake (no second alarm or sound).
func on_disturbance(p: Vector2, ev: int) -> void:
	add(&"wake", p, pc.wake_life, Vector2.RIGHT, false, ev)


func on_remains(p: Vector2, ev: int) -> void:
	add(&"remains", p, pc.remains_life, Vector2.RIGHT, false, ev)


func prune() -> void:
	var now = eco.sim_time
	for kind in marks.keys():
		var list: Array = marks[kind]
		var keep = []
		for m in list:
			if now - float(m["t"]) < float(m["life"]):
				keep.append(m)
			else:
				_drop(m)
		marks[kind] = keep
	# forget per-animal sampling state for animals that no longer exist
	if last_pos.size() > 200:
		var live = {}
		for a in eco.animals:
			live[a.entity_id] = true
		for d in [last_pos, last_print, last_wake, last_wound, last_ripple]:
			for id in d.keys():
				if not live.has(id):
					d.erase(id)


func total() -> int:
	var n = 0
	for k in marks.keys():
		n += marks[k].size()
	return n


## Flagged AI evidence (Addendum 7): the nearest fresh wound mark within the
## observer's local radius. Returns null or a position; never the injured animal.
func fresh_wound_near(p: Vector2) -> Variant:
	var best = null
	var bd = pc.wound_ai_radius
	for m in marks[&"wound"]:
		if eco.sim_time - float(m["t"]) > pc.wound_ai_max_age:
			continue
		var d = p.distance_to(m["pos"])
		if d <= bd:
			bd = d
			best = m["pos"]
	return best
