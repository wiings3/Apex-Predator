class_name TerritoryManager
extends RefCounted
## Ordinary-crocodile claims (Ecosystem Spec 9). A claim is a soft home anchor with
## a 110 px radius that shapes patrols and perceived intrusion; it never blocks
## movement. One claim per animal; overlapping territories are allowed.

var eco
var claims: Dictionary = {}     # croc entity id -> {"pos", "t", "croc"}
var changes: int = 0


func _init(p_eco) -> void:
	eco = p_eco


func holder_at(p: Vector2):
	for id in claims.keys():
		var cl = claims[id]
		if cl["pos"].distance_to(p) < 1.0:
			return cl["croc"]
	return null


func claim(c, p: Vector2) -> void:
	if claims.has(c.entity_id):
		release(c, "relocated")
	var prev = holder_at(p)
	claims[c.entity_id] = {"pos": p, "t": eco.sim_time, "croc": c}
	changes += 1
	var ai = c.controller
	if ai:
		ai.home = p
		ai.has_claim = true
		ai.roam_t = 0.0
		ai.outside_t = 0.0
	c.home = p
	if eco.telemetry:
		eco.telemetry.event("territory_claim", {"id": c.entity_id, "x": int(p.x), "y": int(p.y), "prev_holder": prev.entity_id if prev else 0, "stage": c.npc_stage})


func release(c, reason: String) -> void:
	if not claims.has(c.entity_id):
		return
	var cl = claims[c.entity_id]
	claims.erase(c.entity_id)
	changes += 1
	var ai = c.controller
	if ai and ai is CrocodileAI:
		ai.has_claim = false
		ai.outside_t = 0.0
	if eco.telemetry:
		eco.telemetry.event("territory_lost", {"id": c.entity_id, "x": int(cl["pos"].x), "y": int(cl["pos"].y), "why": reason})


func unclaimed_sites() -> Array:
	var out = []
	for p in eco.habitat.territory_sites:
		if holder_at(p) == null:
			out.append(p)
	return out


func purge() -> void:
	for id in claims.keys():
		var c = claims[id]["croc"]
		if is_instance_valid(c) and c.alive and not c.departed:
			continue
		var cl = claims[id]
		claims.erase(id)
		changes += 1
		var why = "departed" if is_instance_valid(c) and c.departed else "dead"
		if eco.telemetry:
			eco.telemetry.event("territory_lost", {"id": id, "x": int(cl["pos"].x), "y": int(cl["pos"].y), "why": why})
