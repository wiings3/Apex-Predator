class_name EcoSense
extends RefCounted
## Turns perception into ecological memory and local signals (Ecosystem Spec 4.1).
## Cues are local events; recipients choose their own reaction; relayed alarms are
## never re-broadcast.

static var cfg: EcologyConfig


static func is_prey(a: Animal) -> bool:
	return a.is_fish() or a.is_herbivore()


## Called for every directly detected animal during a perception tick.
static func on_seen(observer: Animal, a: Animal, _fresh: bool) -> void:
	if is_prey(observer):
		if a.is_croc():
			EcoMemory.add_threat(observer, a, a.global_position, cfg.conf_direct, cfg.decay_direct, &"direct")
			observer.fear = maxf(observer.fear, cfg.fear_direct)
	elif observer.is_croc() and not observer.is_player:
		if a.is_croc():
			EcoMemory.remember_contact(observer, a)
		if observer.controller and observer.controller.has_method("note_food") and (is_prey(a)):
			observer.controller.note_food(a.global_position)


static func after_perceive(observer: Animal, newly: Array) -> void:
	var eco = observer.eco
	var now: float = eco.sim_time
	# herd/school alarm: one per new direct threat, 4 s cooldown per threat
	if is_prey(observer):
		for t in newly:
			if not t.is_croc():
				continue
			if observer.alarm_sent.has(t.entity_id):
				continue
			observer.alarm_sent[t.entity_id] = now
			_send_alarm(observer, t)
	# carcasses in sight (crocodiles scavenge; prey ignore bodies)
	if observer.is_croc():
		var sight = minf(observer.awareness, cfg.croc_carcass_sight)
		for cc in eco.carcasses:
			if not cc.consumed and observer.global_position.distance_to(cc.global_position) <= sight:
				EcoMemory.remember_carcass(observer, cc)
				if observer.controller and observer.controller.has_method("note_food"):
					observer.controller.note_food(cc.global_position)
	# local cues since the last check
	for cue in eco.cues:
		if float(cue["t"]) <= observer.last_cue_check:
			continue
		if int(cue["src"]) == observer.entity_id:
			continue
		if observer.global_position.distance_to(cue["pos"]) > float(cue["range"]):
			continue
		if is_prey(observer):
			EcoMemory.add_threat(observer, null, cue["pos"], cfg.conf_splash, cfg.decay_splash, &"splash")
			observer.fear = maxf(observer.fear, cfg.fear_disturbance)
		elif observer.controller and observer.controller.has_method("on_disturbance"):
			observer.controller.on_disturbance(cue["pos"], cue["kind"])
	observer.last_cue_check = now
	# flagged wound evidence (Experience Addendum 7): an ordinary NPC croc notices only
	# the nearest fresh local mark; approximate location, short expiry, one per 5 s.
	var pc = eco.pres_cfg
	if pc and pc.wound_ai_enabled and observer.is_croc() and not observer.is_player and not observer.is_boss and eco.traces:
		if now - float(observer.get_meta("wound_seen_t", -99.0)) >= pc.wound_ai_gap:
			var w = eco.traces.fresh_wound_near(observer.global_position)
			if w != null and observer.controller and observer.controller.has_method("on_evidence"):
				observer.set_meta("wound_seen_t", now)
				observer.controller.on_evidence(w, pc.wound_ai_conf, pc.wound_ai_expiry)
	EcoMemory.observe_sites(observer)
	EcoMemory.purge(observer)


static func _send_alarm(sender: Animal, threat: Animal) -> void:
	var eco = sender.eco
	var g = sender.group
	if g == null:
		return
	var n = 0
	for m in g.living():
		if m == sender:
			continue
		if m.global_position.distance_to(sender.global_position) > cfg.cue_alarm_range:
			continue
		# approximate last threat position only; no identity tracking beyond the record
		EcoMemory.add_threat(m, threat, threat.global_position, cfg.conf_alarm, cfg.decay_alarm, &"alarm")
		m.fear = maxf(m.fear, cfg.fear_alarm)
		n += 1
	if eco.telemetry:
		eco.telemetry.event("alarm", {"from": sender.entity_id, "sp": String(sender.species), "threat": threat.entity_id, "receivers": n, "x": int(sender.global_position.x), "y": int(sender.global_position.y)})


## A death seen by nearby animals becomes a danger-site memory (prey) - local only.
static func witness_kill(victim: Animal) -> void:
	var eco = victim.eco
	if eco.spatial == null:
		return
	for o in eco.spatial.query(victim.global_position, 170.0):
		if o == victim or not o.alive or o.is_player or o.departed or not is_prey(o):
			continue
		if Perception.detects(o, victim):
			EcoMemory.add_threat(o, null, victim.global_position, 1.0, cfg.kill_site_decay, &"kill_site")
			o.fear = maxf(o.fear, cfg.fear_disturbance)
