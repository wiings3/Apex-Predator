class_name CueDirector
extends RefCounted
## Contextual symbols (Addendum 4): eligibility, visibility, priority, budgets and
## cooldowns. Punctuation on real transitions only; never a continuous label.

const ROUTINE := [&"drop", &"z", &"food", &"q"]
const IMPORTANT := [&"bang", &"injury", &"contest", &"growth"]

var eco
var pc: PresentationConfig
var obs: PlayerObservations
var icons: Dictionary = {}        # animal id -> {kind, t0, until, group, pri}
var cooldown: Dictionary = {}     # "id:kind" -> sim time last shown
var counters: Dictionary = {}
var player_hit_t: float = -99.0


func _init(p_eco, p_pc: PresentationConfig, p_obs: PlayerObservations) -> void:
	eco = p_eco
	pc = p_pc
	obs = p_obs


func _count(reason: String) -> void:
	counters[reason] = int(counters.get(reason, 0)) + 1


func player_in_combat() -> bool:
	var p = eco.player
	if p == null or eco.observer or not is_instance_valid(p):
		return false
	if p.act != Crocodile.Act.FREE or p.grapple != null:
		return true
	return eco.sim_time - player_hit_t < pc.combat_window


func request(a: Animal, kind: StringName) -> bool:
	var now = eco.sim_time
	var level = PresentationSettings.cues
	if level == PresentationSettings.Cues.OFF:
		_count("supp_off")
		return false
	var routine = ROUTINE.has(kind)
	if routine and level != PresentationSettings.Cues.ALL:
		_count("supp_level")
		return false
	if not obs.can_see(a):
		_count("supp_hidden")
		return false
	var key = "%d:%s" % [a.entity_id, kind]
	if now - float(cooldown.get(key, -99.0)) < pc.icon_cooldown:
		_count("supp_cooldown")
		return false
	if routine and player_in_combat() and eco.player.global_position.distance_to(a.global_position) <= pc.combat_clear_radius:
		_count("supp_combat")
		return false
	var pri = int(pc.icon_priority.get(kind, 1))
	var cur = icons.get(a.entity_id)
	if cur and int(cur["pri"]) >= pri:
		_count("supp_lower")
		return false
	var gid = a.group.id if a.group else 0
	if gid != 0 and cur == null:
		var n = 0
		for id in icons.keys():
			if int(icons[id]["group"]) == gid:
				n += 1
		if n >= pc.max_icons_per_group:
			_count("supp_group")
			return false
	if routine and cur == null:
		var r = 0
		for id in icons.keys():
			if ROUTINE.has(icons[id]["kind"]):
				r += 1
		if r >= pc.max_routine_icons:
			_count("supp_routine_budget")
			return false
	if cur == null and icons.size() >= pc.max_icons:
		# replace the least important live icon only if the new one outranks it
		var low_id = -1
		var low_pri = 999
		for id in icons.keys():
			if int(icons[id]["pri"]) < low_pri:
				low_pri = int(icons[id]["pri"])
				low_id = id
		if low_pri >= pri:
			_count("supp_budget")
			return false
		icons.erase(low_id)
	icons[a.entity_id] = {"kind": kind, "t0": now, "until": now + float(pc.icon_life.get(kind, 0.75)), "group": gid, "pri": pri}
	cooldown[key] = now
	_count("shown_" + String(kind))
	return true


## Expire on simulation time; an icon whose animal stops being visible goes at once.
func step() -> void:
	var now = eco.sim_time
	for id in icons.keys():
		var a = _animal(id)
		if now >= float(icons[id]["until"]) or a == null or not obs.can_see(a):
			icons.erase(id)
	if cooldown.size() > 400:
		for k in cooldown.keys():
			if now - float(cooldown[k]) > pc.icon_cooldown:
				cooldown.erase(k)


func _animal(id: int) -> Animal:
	return eco.presentation.animal(id) if eco.presentation else null


# ---------------------------------------------------------------- event mapping
func on_event(e: Dictionary) -> void:
	var k: String = e["kind"]
	match k:
		"alarm":
			var s = _animal(int(e.get("from", 0)))
			if s:
				request(s, &"bang")
				# one more visible representative of the same herd, nearest the source
				if s.group:
					var best: Animal = null
					var bd = INF
					for m in s.group.members:
						if m != s and is_instance_valid(m) and obs.can_see(m):
							var d = m.global_position.distance_to(s.global_position)
							if d < bd:
								bd = d
								best = m
					if best:
						request(best, &"bang")
		"activity":
			var a = _animal(int(e.get("id", 0)))
			if a == null:
				return
			match String(e.get("to", "")):
				"flee":
					if EcoSense.is_prey(a):
						request(a, &"bang")
				"drink": request(a, &"drop")
				"rest": request(a, &"z")
				"graze", "forage": request(a, &"food")
		"injured":
			var a2 = _animal(int(e.get("id", 0)))
			if a2:
				request(a2, &"injury")
		"contest":
			for f in ["id", "vs"]:
				var c = _animal(int(e.get(f, 0)))
				if c:
					request(c, &"contest")
		"growth":
			var g = _animal(int(e.get("id", 0)))
			if g:
				request(g, &"growth")
		"investigate":
			var q = _animal(int(e.get("id", 0)))
			if q:
				request(q, &"q")
		"portion_eaten":
			var f2 = _animal(int(e.get("eater", 0)))
			if f2 and not f2.is_player:
				request(f2, &"food")
		"attack_hit":
			if eco.player and (int(e.get("target", 0)) == eco.player.entity_id or int(e.get("by", 0)) == eco.player.entity_id):
				player_hit_t = eco.sim_time
