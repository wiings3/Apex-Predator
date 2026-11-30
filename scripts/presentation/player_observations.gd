class_name PlayerObservations
extends RefCounted
## Run-local player knowledge (Addendum 1.2 / 6). One visibility test shared by every
## presentation channel; bounded per-animal observation history with LRU eviction.
## Never written by the simulation and never read by AI.

var eco
var pc: PresentationConfig
var records: Dictionary = {}     # id -> {sp, stage, injured, last_seen, first_seen, dead, departed, facts:[{t,text}], contests, activity}
var lru: Array = []              # ids, least recently observed first
var view_rect: Rect2 = Rect2()   # world-space viewport (set each frame by the presentation)
var view_valid: bool = false
var protect_id: int = 0          # active selection is never evicted
var counters: Dictionary = {}


func _init(p_eco, p_pc: PresentationConfig) -> void:
	eco = p_eco
	pc = p_pc


func viewer_pos() -> Vector2:
	if eco.player and not eco.observer and is_instance_valid(eco.player):
		return eco.player.global_position
	return view_rect.get_center() if view_valid else eco.cfg.player_start


## Normally hidden: a submerged NPC crocodile (or the boss) is concealed. Nothing in the
## presentation may expose it (marker, inspector, feed, identifiable sound).
static func concealed(a: Animal) -> bool:
	return a is Crocodile and not a.is_player and a.submerged


func in_view(p: Vector2, margin: float = 0.0) -> bool:
	if view_valid and not view_rect.grow(margin).has_point(p):
		return false
	if eco.observer:
		return true
	return p.distance_to(viewer_pos()) <= pc.observe_range


func can_see(a: Animal) -> bool:
	if a == null or not is_instance_valid(a) or not a.alive or a.departed or a.is_player:
		return false
	if concealed(a):
		return false
	return in_view(a.global_position, a.radius)


func hearable(p: Vector2, range_px: float) -> bool:
	return p.distance_to(viewer_pos()) <= range_px


# ---------------------------------------------------------------- records
func touch(a: Animal) -> Dictionary:
	var id = a.entity_id
	var r = records.get(id)
	if r == null:
		r = {"sp": String(a.species), "stage": stage_label(a), "injured": false, "last_seen": eco.sim_time, "first_seen": eco.sim_time,
			"dead": false, "departed": false, "facts": [], "contests": 0, "activity": "", "boss": a.is_boss}
		records[id] = r
		_bump(id)
		_evict()
	else:
		_bump(id)
	r["last_seen"] = eco.sim_time
	r["stage"] = stage_label(a)
	r["injured"] = a.hp_frac() < pc.injury_frac
	r["activity"] = activity_label(a)
	return r


func _bump(id: int) -> void:
	var i = lru.find(id)
	if i >= 0:
		lru.remove_at(i)
	lru.append(id)


func _evict() -> void:
	while records.size() > pc.max_records:
		var victim = -1
		for id in lru:
			if id != protect_id:
				victim = id
				break
		if victim < 0:
			return
		lru.erase(victim)
		records.erase(victim)
		counters["evicted"] = int(counters.get("evicted", 0)) + 1


func add_fact(a: Animal, text: String) -> void:
	var r = touch(a)
	var f: Array = r["facts"]
	if not f.is_empty() and f[-1]["text"] == text and eco.sim_time - float(f[-1]["t"]) < 6.0:
		return
	f.append({"t": eco.sim_time, "text": text})
	while f.size() > pc.max_facts:
		f.pop_front()


## 5 Hz sampling of what is currently visible.
func sample() -> void:
	for a in eco.animals:
		if can_see(a):
			touch(a)


static func stage_label(a: Animal) -> String:
	if a is Crocodile:
		if a.is_boss:
			return "Dominant"
		if a.is_player:
			return ""
		return ["Juvenile", "Subadult", "Adult", "Large"][clampi(a.npc_stage, 0, 3)]
	return ""   # prey age is not observable


static func species_label(sp: String, boss: bool = false) -> String:
	if boss:
		return "DOMINANT CROCODILE"
	return {"croc": "NILE CROCODILE", "gazelle": "GAZELLE", "zebra": "ZEBRA", "fish": "FISH"}.get(sp, sp.to_upper())


## Currently observable behaviour only (no hidden motive).
static func activity_label(a: Animal) -> String:
	if a.is_held():
		return "Held"
	if a is Crocodile:
		var c: Crocodile = a
		if c.act == Crocodile.Act.FEEDING:
			return "Feeding"
		if c.is_holding():
			return "Grappling"
		if c.act != Crocodile.Act.FREE:
			return "Attacking"
	match a.activity:
		&"graze": return "Grazing"
		&"forage": return "Foraging"
		&"drink": return "Drinking"
		&"rest": return "Resting"
		&"flee": return "Fleeing"
	return "Moving" if a.velocity.length() > 2.0 else "Standing"
