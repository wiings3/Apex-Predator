class_name EcoBrain
extends RefCounted
## Utility arbitration shared by every NPC (Ecosystem Spec 5): intent scoring helpers,
## 1.2 s commitment, +10 switch margin, stable tie-breaks, no-progress detection
## with a 6 s target blacklist, and a short decision history for the debug view.

var a: Animal
var cfg: EcologyConfig
var intent: StringName = &"none"
var key: String = ""
var score: float = -INF
var target = null              # Site / Animal / Carcass / Gate / null
var pos: Vector2
var since_switch: float = 99.0
var history: Array = []        # last 5 {t, from, to, score}
var candidates: Array = []     # last evaluation, for debug inspection
var rejected: Array = []       # [reason strings], last evaluation
var blacklist: Dictionary = {} # key -> until
var prog_ref: Vector2
var prog_time: float = 0.0


func _init(p_animal: Animal, p_cfg: EcologyConfig) -> void:
	a = p_animal
	cfg = p_cfg
	prog_ref = a.global_position


func travel_cost(p: Vector2) -> float:
	return minf(30.0, a.global_position.distance_to(p) / 10.0)


func risk_cost(p: Vector2) -> float:
	return cfg.risk_weight * EcoMemory.risk_at(a, p) / float(a.traits.get("bold", 1.0))


func urg(n: float) -> float:
	return cfg.urgency_bonus if n >= cfg.need_urgent else 0.0


func is_blacklisted(k: String) -> bool:
	return float(blacklist.get(k, -1.0)) > a.eco.sim_time


func ban(k: String, secs: float) -> void:
	blacklist[k] = a.eco.sim_time + secs


func cand(intent_name: StringName, s: float, tgt, p: Vector2, k: String) -> Dictionary:
	return {"intent": intent_name, "score": s, "target": tgt, "pos": p, "key": k}


## Pick from candidates with commitment; returns true when the intent changed.
func choose(cands: Array, dt_since: float) -> bool:
	since_switch += dt_since
	cands = cands.filter(func(c): return not is_blacklisted(c["key"]))
	candidates = cands
	if cands.is_empty():
		if intent != &"none":
			_switch({"intent": &"none", "score": 0.0, "target": null, "pos": a.global_position, "key": ""})
			return true
		return false
	var me = a.global_position
	cands.sort_custom(func(x, y):
		if x["score"] != y["score"]:
			return x["score"] > y["score"]
		var xc = x["key"] == key
		var yc = y["key"] == key
		if xc != yc:
			return xc
		var dx = me.distance_to(x["pos"])
		var dy = me.distance_to(y["pos"])
		if dx != dy:
			return dx < dy
		return x["key"] < y["key"])
	var best: Dictionary = cands[0]
	var cur: Dictionary = {}
	for c in cands:
		if c["key"] == key:
			cur = c
			break
	if not cur.is_empty():
		score = cur["score"]
		target = cur["target"]
		pos = cur["pos"]
		if best["key"] == key:
			return false
		if since_switch < cfg.min_commit:
			return false
		if best["score"] <= cur["score"] + cfg.switch_margin:
			return false
	_switch(best)
	return true


## Force an intent (emergency / complete). Bypasses commitment.
func force(c: Dictionary) -> void:
	if c["key"] == key and c["intent"] == intent:
		target = c["target"]
		pos = c["pos"]
		return
	_switch(c)


func _switch(c: Dictionary) -> void:
	history.append({"t": snappedf(a.eco.sim_time, 0.1), "from": String(intent), "to": String(c["intent"]), "score": snappedf(float(c["score"]), 0.1)})
	if history.size() > 5:
		history.pop_front()
	if a.eco.telemetry and intent != c["intent"]:
		a.eco.telemetry.count("goal_change")
	intent = c["intent"]
	key = c["key"]
	score = c["score"]
	target = c["target"]
	pos = c["pos"]
	since_switch = 0.0
	prog_ref = a.global_position
	prog_time = 0.0


func clear() -> void:
	force({"intent": &"none", "score": 0.0, "target": null, "pos": a.global_position, "key": ""})


## Call every tick while travelling toward `pos`. True when stuck for 3 s (<4 px).
func stuck(dt: float, travelling: bool) -> bool:
	if not travelling:
		prog_ref = a.global_position
		prog_time = 0.0
		return false
	prog_time += dt
	if a.global_position.distance_to(prog_ref) >= cfg.no_progress_dist:
		prog_ref = a.global_position
		prog_time = 0.0
		return false
	if prog_time >= cfg.no_progress_time:
		prog_time = 0.0
		ban(key, cfg.blacklist_time)
		if a.eco.telemetry:
			a.eco.telemetry.count("no_progress")
			a.eco.telemetry.count("no_progress_%s_%s" % [a.species, intent])
		return true
	return false
