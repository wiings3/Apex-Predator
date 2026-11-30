class_name ActivityFeed
extends RefCounted
## River activity feed model (Addendum 5): deduplicated summaries of events the player
## actually observed (or generically heard). Live insertion is rate limited; nothing is
## queued for replay. Observations keep accumulating while the feed is hidden.

var eco
var pc: PresentationConfig
var obs: PlayerObservations
var entries: Array = []          # {t, text, pri, key}
var pending = null               # best not-yet-inserted summary {t, text, pri, key}
var last_insert_t: float = -99.0
var recent_keys: Dictionary = {} # merge key -> sim time
var drink_seen: Dictionary = {}  # group id -> sim time last reported
var counters: Dictionary = {}
var live_line: String = ""
var live_t: float = -99.0


func _init(p_eco, p_pc: PresentationConfig, p_obs: PlayerObservations) -> void:
	eco = p_eco
	pc = p_pc
	obs = p_obs


static func clock(t: float) -> String:
	var s = int(t)
	return "%02d:%02d" % [s / 60, s % 60]


static func plural(sp: String) -> String:
	return {"gazelle": "Gazelles", "zebra": "Zebras", "fish": "Fish", "croc": "Crocodiles", "bigfish": "Tigerfish",
		"monitor": "Monitor lizards", "hippo": "Hippos"}.get(sp, sp.capitalize() + "s")


static func one(sp: String) -> String:
	return {"gazelle": "a gazelle", "zebra": "a zebra", "fish": "a fish", "croc": "a crocodile", "heron": "a heron",
		"bigfish": "a tigerfish", "vulture": "a vulture", "hyena": "a hyena", "lion": "a lion", "hippo": "a hippo",
		"frog": "a frog", "turtle": "a turtle", "warthog": "a warthog", "monitor": "a monitor lizard"}.get(sp, "an animal")


func _offer(key: String, text: String, pri: int) -> void:
	var now = eco.sim_time
	if now - float(recent_keys.get(key, -99.0)) < pc.feed_group_window:
		counters["merged"] = int(counters.get("merged", 0)) + 1
		recent_keys[key] = now
		return
	recent_keys[key] = now
	var cand = {"t": now, "text": text, "pri": pri, "key": key}
	if pending == null or pri > int(pending["pri"]):
		if pending != null:
			counters["dropped"] = int(counters.get("dropped", 0)) + 1
		pending = cand
	else:
		counters["dropped"] = int(counters.get("dropped", 0)) + 1
	_flush()


## Insert the pending line when the live rate allows; stale candidates are dropped.
func _flush() -> void:
	var now = eco.sim_time
	if pending == null:
		return
	if now - float(pending["t"]) > pc.feed_group_window:
		pending = null
		counters["dropped"] = int(counters.get("dropped", 0)) + 1
		return
	if now - last_insert_t < pc.feed_insert_gap:
		return
	entries.append(pending)
	while entries.size() > pc.feed_history:
		entries.pop_front()
	live_line = "%s  %s" % [clock(float(pending["t"])), pending["text"]]
	live_t = now
	last_insert_t = now
	pending = null
	counters["inserted"] = int(counters.get("inserted", 0)) + 1


func step() -> void:
	_flush()
	if recent_keys.size() > 200:
		for k in recent_keys.keys():
			if eco.sim_time - float(recent_keys[k]) > 30.0:
				recent_keys.erase(k)


func _player_id() -> int:
	return eco.player.entity_id if eco.player and is_instance_valid(eco.player) else -1


func _pos(e: Dictionary) -> Vector2:
	return Vector2(float(e.get("x", -9999)), float(e.get("y", -9999)))


static func _dir(gate: String) -> String:
	if gate.begins_with("west"): return "west"
	if gate.begins_with("east"): return "east"
	return gate


## Map one public event to at most one candidate summary and record facts.
func on_event(e: Dictionary) -> void:
	var k: String = e["kind"]
	var P = eco.presentation
	var pid = _player_id()
	match k:
		"kill":
			var p = _pos(e)
			var killer = P.animal(int(e.get("by", 0)))
			var victim_sp = String(e.get("sp", ""))
			var seen_victim = obs.in_view(p)
			if not seen_victim:
				return
			var vid = int(e.get("id", 0))
			if obs.records.has(vid):
				obs.records[vid]["dead"] = true
				obs.records[vid]["facts"].append({"t": eco.sim_time, "text": "Died"})
				while obs.records[vid]["facts"].size() > pc.max_facts:
					obs.records[vid]["facts"].pop_front()
			if killer and killer.entity_id == pid:
				return   # the player's own kill is already clear from the HUD
			if killer and obs.can_see(killer):
				obs.add_fact(killer, "Caught %s" % one(victim_sp))
				var who = "The dominant crocodile" if killer.is_boss else "A crocodile"
				_offer("kill%d" % vid, "%s catches %s." % [who, one(victim_sp)], 3)
			elif killer:
				_offer("kill%d" % vid, "%s is taken from the water." % one(victim_sp).capitalize(), 3)
			elif killer == null:
				_offer("kill%d" % vid, "%s collapses." % one(victim_sp).capitalize(), 2)
		"alarm":
			var s = P.animal(int(e.get("from", 0)))
			# routine fish scattering and prey reacting to the player (already plain to
			# see) are not reported; repeat panics of one herd are reported once per window
			if s and obs.can_see(s) and not s.is_fish() and int(e.get("threat", 0)) != pid:
				var gid = s.group.id if s.group else 0
				if eco.sim_time - float(drink_seen.get(-1000 - gid, -99.0)) < pc.feed_alarm_repeat:
					counters["merged"] = int(counters.get("merged", 0)) + 1
					return
				drink_seen[-1000 - gid] = eco.sim_time
				var sp = String(e.get("sp", ""))
				var many = s.group != null and s.group.living().size() > 1
				_offer("alarm%d" % gid, ("%s scatter." % plural(sp)) if many else ("%s bolts." % one(sp).capitalize()), 2)
		"activity":
			var a = P.animal(int(e.get("id", 0)))
			if a == null or not obs.can_see(a):
				return
			var to = String(e.get("to", ""))
			if to == "drink":
				var gid = a.group.id if a.group else -a.entity_id
				var bank = "west" if TerrainQuery.lateral(a.global_position) < 0.0 else "east"
				obs.add_fact(a, "Drank at the %s bank" % bank)
				if eco.sim_time - float(drink_seen.get(gid, -99.0)) >= pc.feed_drink_repeat:
					drink_seen[gid] = eco.sim_time
					var many = a.group != null and a.group.living().size() > 1
					_offer("drink%d" % gid, ("%s drink at the %s bank." % [plural(String(a.species)), bank]) if many else ("%s drinks at the %s bank." % [one(String(a.species)).capitalize(), bank]), 1)
			elif to == "flee" and a.is_croc() and a.hp_frac() < pc.injury_frac and a.entity_id != pid:
				obs.add_fact(a, "Retreated injured")
				_offer("retreat%d" % a.entity_id, "A wounded crocodile retreats.", 2)
			elif to == "rest":
				obs.add_fact(a, "Rested")
		"grapple_end":
			if String(e.get("reason", "")) != "escaped":
				return
			var h = P.animal(int(e.get("holder", 0)))
			var v = P.animal(int(e.get("victim", 0)))
			if v == null or not obs.can_see(v):
				return
			obs.add_fact(v, "Escaped a grapple")
			if h and h.entity_id == pid or v.entity_id == pid:
				return
			_offer("esc%d" % v.entity_id, "%s escapes a grapple." % one(String(e.get("victim_sp", ""))).capitalize(), 3)
		"contest":
			var c1 = P.animal(int(e.get("id", 0)))
			var c2 = P.animal(int(e.get("vs", 0)))
			if c1 == null or not (obs.can_see(c1) or (c2 and obs.can_see(c2))):
				return
			var carcass = String(e.get("why", "")) == "carcass"
			for c in [c1, c2]:
				if c and obs.can_see(c):
					obs.add_fact(c, "Contested a carcass" if carcass else "Confronted a rival")
					obs.records[c.entity_id]["contests"] = int(obs.records[c.entity_id]["contests"]) + 1
			if c1.entity_id == pid or (c2 and c2.entity_id == pid):
				return
			_offer("contest%d" % mini(c1.entity_id, c2.entity_id if c2 else 0), "Two crocodiles contest a carcass." if carcass else "Two crocodiles face off.", 2)
		"growth":
			var g = P.animal(int(e.get("id", 0)))
			if g and obs.can_see(g):
				obs.add_fact(g, "Grew to %s" % PlayerObservations.stage_label(g).to_lower())
				_offer("grow%d" % g.entity_id, "A rival crocodile has grown.", 2)
		"injured":
			var i = P.animal(int(e.get("id", 0)))
			if i and obs.can_see(i) and i.entity_id != pid:
				obs.add_fact(i, "Was badly hurt")
		"portion_eaten":
			var f = P.animal(int(e.get("eater", 0)))
			if f and obs.can_see(f) and f.entity_id != pid:
				obs.add_fact(f, "Fed on a carcass")
		"spawn":
			if not e.has("gate"):
				return
			var a2 = P.animal(int(e.get("id", 0)))
			if a2 and obs.can_see(a2):
				var dir = _dir(String(e["gate"]))
				obs.add_fact(a2, "Arrived from the %s" % dir)
				var gid2 = int(e.get("group", 0))
				var sp2 = String(e.get("sp", ""))
				_offer("arrive%d" % (gid2 if gid2 else a2.entity_id), ("%s arrive from the %s." % [plural(sp2), dir]) if gid2 and sp2 != "croc" else ("%s arrives from the %s." % [one(sp2).capitalize(), dir]), 1)
		"depart":
			var d = P.animal(int(e.get("id", 0)))
			if d and obs.records.has(d.entity_id) and obs.in_view(d.global_position) and not PlayerObservations.concealed(d):
				var dir2 = _dir(String(e.get("gate", "")))
				obs.add_fact(d, "Left to the %s" % dir2)
				obs.records[d.entity_id]["departed"] = true
				_offer("depart%d" % (d.group.id if d.group else d.entity_id), "%s leaves to the %s." % [one(String(d.species)).capitalize(), dir2], 1)
		"lunge":
			var l = P.animal(int(e.get("id", 0)))
			if l and l.entity_id != pid and not obs.can_see(l) and obs.hearable(_pos(e), float(pc.sounds[&"splash"][0])):
				_offer("heard_splash", "Splash nearby.", 0)
		"grapple":
			var hv = P.animal(int(e.get("victim", 0)))
			var hh = P.animal(int(e.get("holder", 0)))
			if hv and hh and hh.entity_id != pid and hv.entity_id != pid and not obs.can_see(hv) and obs.hearable(hv.global_position, float(pc.sounds[&"struggle"][0])):
				_offer("heard_struggle", "A struggle nearby.", 0)
