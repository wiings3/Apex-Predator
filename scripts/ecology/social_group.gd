class_name SocialGroup
extends RefCounted
## A herd or school (spec 6.4): stable id, living members, an elected leader and
## locally shared destinations. Members still choose their own actions.

var id: int = 0
var species: StringName = &"fish"
var members: Array = []
var leader = null
var leader_far_time: float = 0.0
var shared_site = null           # HabitatMap.Site proposed by the leader
var shared_kind: StringName = &""
var shared_until: float = -1.0
var migrate_gate = null          # HabitatMap.Gate proposed by the leader
var home: Vector2
var known: Dictionary = {}       # site id -> true (inherited group route knowledge)
var center: Vector2


func living() -> Array:
	return members.filter(func(m): return is_instance_valid(m) and m.alive and not m.departed)


func elect() -> void:
	var best = null
	var bs = -INF
	for m in living():
		var s = m.traits.get("bold", 1.0) * (0.5 + 0.5 * m.hp_frac())
		if s > bs or (s == bs and best and m.entity_id < best.entity_id):
			best = m
			bs = s
	leader = best
	leader_far_time = 0.0


func remove(a) -> void:
	members.erase(a)
	if leader == a:
		elect()


## Center of members near the leader (within 120 px); stragglers are not pulled in.
func compute_center() -> Vector2:
	var l = leader
	if l == null or not is_instance_valid(l) or not l.alive:
		elect()
		l = leader
	if l == null:
		return center
	var c = Vector2.ZERO
	var n = 0
	for m in living():
		if m.global_position.distance_to(l.global_position) <= 120.0:
			c += m.global_position
			n += 1
	center = c / n if n > 0 else l.global_position
	return center
