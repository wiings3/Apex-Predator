class_name EcoMemory
extends RefCounted
## Local observations, signals and decaying memory (Ecosystem Spec 4).
## Every record comes from something the animal itself perceived; nothing here
## reads the global registry for unseen state.

static var cfg: EcologyConfig


static func conf(rec: Dictionary, now: float) -> float:
	var age = now - float(rec["t"])
	return float(rec["conf"]) * maxf(0.0, 1.0 - age / maxf(0.01, float(rec["decay"])))


## Add/refresh a threat record. `who` may be null (splash / kill site).
static func add_threat(a: Animal, who: Animal, pos: Vector2, c: float, decay: float, kind: StringName) -> void:
	var now: float = a.eco.sim_time
	var key = who.entity_id if who else -1
	for r in a.threat_mem:
		var same = (key >= 0 and r["id"] == key) or (key < 0 and r["kind"] == kind and r["pos"].distance_to(pos) < 20.0)
		if same:
			if c >= conf(r, now):
				r["pos"] = pos
				r["t"] = now
				r["conf"] = c
				r["decay"] = decay
			return
	a.threat_mem.append({"id": key, "animal": who, "pos": pos, "t": now, "conf": c, "decay": decay, "kind": kind})
	if a.threat_mem.size() > cfg.max_threats:
		# keep newest / highest confidence
		a.threat_mem.sort_custom(func(x, y): return conf(x, now) > conf(y, now))
		a.threat_mem.resize(cfg.max_threats)


static func purge(a: Animal) -> void:
	var now: float = a.eco.sim_time
	# plain loops (same order and result as the former filter() calls; cheaper per tick)
	var keep: Array = []
	for r in a.threat_mem:
		if conf(r, now) <= 0.0:
			continue
		var w = r["animal"]
		if w != null and (not is_instance_valid(w) or not w.alive or w.departed) and r["kind"] != &"kill_site":
			continue
		keep.append(r)
	a.threat_mem = keep
	var cm: Array = []
	for m in a.carcass_mem:
		if is_instance_valid(m["cc"]) and not m["cc"].consumed:
			cm.append(m)
	a.carcass_mem = cm
	var ct: Array = []
	for m in a.contacts:
		var o = m["animal"]
		if is_instance_valid(o) and o.alive and not o.departed and now - float(m["t"]) < 60.0:
			ct.append(m)
	a.contacts = ct
	for k in a.alarm_sent.keys():
		if now - float(a.alarm_sent[k]) > cfg.alarm_cooldown:
			a.alarm_sent.erase(k)


## Danger risk at p: max over remembered confidence x distance falloff, capped at 1.
static func risk_at(a: Animal, p: Vector2) -> float:
	var now: float = a.eco.sim_time
	var r = 0.0
	for rec in a.threat_mem:
		var rad = cfg.kill_site_radius if rec["kind"] == &"kill_site" else cfg.risk_radius
		var f = maxf(0.0, 1.0 - p.distance_to(rec["pos"]) / rad)
		r = maxf(r, conf(rec, now) * f)
	return minf(1.0, r)


static func remember_carcass(a: Animal, cc) -> void:
	for m in a.carcass_mem:
		if m["cc"] == cc:
			m["left"] = cc.portions_left
			m["t"] = a.eco.sim_time
			m["claimant"] = cc.claimant
			return
	a.carcass_mem.append({"cc": cc, "pos": cc.global_position, "left": cc.portions_left, "t": a.eco.sim_time, "claimant": cc.claimant})
	if a.carcass_mem.size() > cfg.max_carcass_mem:
		a.carcass_mem.sort_custom(func(x, y): return float(x["t"]) > float(y["t"]))
		a.carcass_mem.resize(cfg.max_carcass_mem)


static func remember_contact(a: Animal, o: Animal) -> void:
	for m in a.contacts:
		if m["id"] == o.entity_id:
			m["pos"] = o.global_position
			m["t"] = a.eco.sim_time
			m["grip"] = o.grip
			m["hp"] = o.hp_frac()
			return
	a.contacts.append({"id": o.entity_id, "animal": o, "pos": o.global_position, "t": a.eco.sim_time, "grip": o.grip, "hp": o.hp_frac()})
	if a.contacts.size() > cfg.max_contacts:
		a.contacts.sort_custom(func(x, y): return float(x["t"]) > float(y["t"]))
		a.contacts.resize(cfg.max_contacts)


## Discover nearby habitat sites; record stock/occupancy only when close enough to see it.
static func observe_sites(a: Animal) -> void:
	var hab = a.eco.habitat
	if hab == null:
		return
	var now: float = a.eco.sim_time
	var p: Vector2 = a.global_position
	for s in hab.sites_in_reach(p, cfg.discover_radius):
		var d = p.distance_to(s.pos)
		if d > cfg.discover_radius + s.radius:
			continue
		var rec: Dictionary = a.known_sites.get(s.id, {})
		if rec.is_empty():
			rec = {"t": now, "frac": -1.0, "free": -1}
			a.known_sites[s.id] = rec
		if d <= cfg.observe_patch_range + s.radius:
			rec["t"] = now
			rec["frac"] = s.frac()
			rec["free"] = s.free_slots() if s.kind == &"drink" else -1
	# bounded: forget the stalest beyond cap (authored sites can be rediscovered)
	var cap = cfg.max_sites * 4
	if a.known_sites.size() > cap:
		var ids = a.known_sites.keys()
		ids.sort_custom(func(x, y): return float(a.known_sites[x]["t"]) > float(a.known_sites[y]["t"]))
		for i in range(cap, ids.size()):
			a.known_sites.erase(ids[i])


## Learn sites around a point (group route knowledge at spawn / arrival).
static func seed_knowledge(a: Animal, center: Vector2, radius: float, kinds: Array, side: int) -> void:
	var hab = a.eco.habitat
	if hab == null:
		return
	for s in hab.sites:
		if kinds.has(s.kind) and (side == 99 or s.side == side or s.side == 0) and s.pos.distance_to(center) <= radius:
			if not a.known_sites.has(s.id):
				a.known_sites[s.id] = {"t": a.eco.sim_time, "frac": -1.0, "free": -1}
	# every animal knows at least its two nearest sites of each kind it needs (home range)
	for k in kinds:
		var opts = hab.sites.filter(func(s): return s.kind == k and (side == 99 or s.side == side or s.side == 0))
		opts.sort_custom(func(x, y): return x.pos.distance_to(center) < y.pos.distance_to(center))
		for i in mini(2, opts.size()):
			if not a.known_sites.has(opts[i].id):
				a.known_sites[opts[i].id] = {"t": a.eco.sim_time, "frac": -1.0, "free": -1}


## Last observed stock fraction (unknown -> 0.6 optimistic default for routine trips).
static func known_frac(a: Animal, s) -> float:
	var rec: Dictionary = a.known_sites.get(s.id, {})
	if rec.is_empty() or float(rec["frac"]) < 0.0:
		return 0.6
	return float(rec["frac"])


static func known_units(a: Animal, s) -> float:
	return known_frac(a, s) * s.cap
