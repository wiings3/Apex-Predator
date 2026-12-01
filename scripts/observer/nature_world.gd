class_name NatureWorld
extends ObsWorld
## Read-only adapter over the Natural History simulation (NatureSim). One glyph cell =
## one landscape tile. Terrain classes come straight from the landscape's own display
## class (water from hydrology, vegetation from grass / tree biomass, burnt ground from
## real fires), and only tiles the landscape reports as changed are rewritten. Animals,
## lineage, history and population records are read from the simulation's records;
## nothing here writes to the world, so observing never changes what happens.

const POP_BUCKET := 8
const CHRON_CAP := 800
const RAIN_MM := 1100.0          # display scale: normalised mean rainfall -> mm / year
const ELEV_M := 3000.0           # display scale: normalised elevation -> metres

var sim: NatureSim
var land: NatureLand
var cfg: NatureConfig
var chron: Array = []
var territory_n := PackedByteArray()
var _claims_day: int = -1
var _mirror_seen: Dictionary = {}


func _init(p_seed: String, p_cfg: NatureConfig = null) -> void:
	cfg = p_cfg if p_cfg else load("res://resources/nature/nature.tres")
	title = "NATURAL HISTORY"
	seed_text = p_seed
	sim = NatureSim.new(cfg, p_seed)
	sim.generate()
	land = sim.land
	_alloc(land.W, land.H)
	for i in land.N:
		terrain[i] = land.cls[i]
	chunk_rev.fill(1)
	land.drain_changes()
	territory_n.resize(w * h)
	_ingest(sim.drain_events())
	snapshot()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and sim != null:
		sim.dispose()


# ---------------------------------------------------------------- time
func sim_time() -> float:
	return sim.day_f()


func tick_count() -> int:
	return sim.tick


func ticks_per_second() -> int:
	return cfg.ticks_per_second


func advance(n: int) -> void:
	for i in n:
		sim.step()
	_ingest(sim.drain_events())


func time_text() -> String:
	return "YEAR %d  %s  DAY %d" % [land.year(), land.season_name().to_upper(), land.day_of_year() + 1]


## Event timestamps: year and day of the simulated calendar.
func format_time(t: float) -> String:
	var d = int(floor(t))
	return "Y%d D%02d" % [d / cfg.days_per_year + 1, d % cfg.days_per_year + 1]


# ---------------------------------------------------------------- terrain
func refresh_terrain() -> int:
	tiles_changed = 0
	for i in land.drain_changes():
		set_tile(i % w, i / w, land.cls[i])
	var d = int(sim.day_f())
	if d != _claims_day:
		_claims_day = d
		_refresh_claims()
	return tiles_changed


func _refresh_claims() -> void:
	territory_n.fill(0)
	for c in claims():
		var r = float(c["r_tiles"])
		var cx = float(c["cx"])
		var cy = float(c["cy"])
		for y in range(maxi(0, int(cy - r)), mini(h, int(cy + r) + 1)):
			for x in range(maxi(0, int(cx - r)), mini(w, int(cx + r) + 1)):
				if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
					territory_n[y * w + x] = mini(255, territory_n[y * w + x] + 1)
	revision += 1


## Adult territorial animals hold a home range around their settled centre.
func claims() -> Array:
	var out = []
	for s in sim.n:
		if sim.a_alive[s] == 0:
			continue
		var si = sim.a_sp[s]
		var k = sim.keys[si]
		if not NatureSim.TERR_R.has(k) or sim._is_juvenile(s):
			continue
		if sim.a_sex[s] != 1 and k == "lion":
			continue                     # pride males hold the range
		out.append({"id": sim.a_id[s], "tx": int(sim.a_hx[s]), "ty": int(sim.a_hy[s]), "cx": sim.a_hx[s], "cy": sim.a_hy[s],
			"r_tiles": NatureSim.TERR_R[k], "sp": k})
	return out


# ---------------------------------------------------------------- entities
func snapshot() -> void:
	e_id.resize(0)
	e_key.clear()
	e_sp.clear()
	e_tx.resize(0)
	e_ty.resize(0)
	e_flags.resize(0)
	for s in sim.n:
		if sim.a_alive[s] == 0:
			continue
		var si = sim.a_sp[s]
		var d: Dictionary = sim.sdata[si]
		var key: String = d["glyph"]
		var flags = 0
		if sim._is_juvenile(s):
			flags |= F_JUVENILE
			if d["juv_glyph"] != "":
				key = d["juv_glyph"]
		if sim.a_face[s] == 1:
			flags |= F_MIRROR
		var tx = clampi(int(sim.a_x[s]), 0, w - 1)
		var ty = clampi(int(sim.a_y[s]), 0, h - 1)
		if land.water[ty * w + tx] > 0:
			flags |= F_WATER
		e_id.append(sim.a_id[s])
		e_key.append(key)
		e_sp.append(sim.keys[si])
		e_tx.append(tx)
		e_ty.append(ty)
		e_flags.append(flags)
	evidence.clear()
	for c in sim.carc:
		evidence.append({"key": "carcass" if float(c["meat"]) > float(c["mass"]) * 0.15 else "remains",
			"tx": clampi(int(c["x"]), 0, w - 1), "ty": clampi(int(c["y"]), 0, h - 1), "id": int(c["id"])})
	snapshot_tick = sim.tick


func species_keys() -> Array:
	return Array(sim.keys)


func species_label(key: String) -> String:
	var si = sim.keys.find(key)
	return sim.sdata[si]["name"] if si >= 0 else key.capitalize()


func entity_alive(id: int) -> bool:
	return sim.slot_of.has(id)


func _pct(v: float) -> String:
	return "%d%%" % int(round(100.0 * clampf(v, 0.0, 1.0)))


func _link(id: int) -> String:
	if id <= 0 or id >= sim.r_sp.size():
		return "unknown"
	var dead = "" if sim.slot_of.has(id) else " (dead)"
	return "[url=%d]%s[/url]%s" % [id, sim.name_of(id), dead]


func entity_info(id: int) -> Dictionary:
	if id <= 0 or id >= sim.r_sp.size():
		return {}
	var si = sim.r_sp[id]
	var d: Dictionary = sim.sdata[si]
	var s = sim.slot_of.get(id, -1)
	var alive = s >= 0
	var rows: Array = []
	var st: Dictionary = {}
	var x: float
	var y: float
	var age: float
	if alive:
		x = sim.a_x[s]
		y = sim.a_y[s]
		age = sim.a_age[s]
	else:
		x = sim.r_dx[id]
		y = sim.r_dy[id]
		age = sim.r_dage[id]
	var tx = clampi(int(x), 0, w - 1)
	var ty = clampi(int(y), 0, h - 1)
	var ti = ty * w + tx
	var juv = age < sim.p_mature[si]
	if alive:
		rows.append(["Activity", NatureSim.ST_WORD[sim.a_state[s]]])
	rows.append(["Location", "%d, %d  %s" % [tx, ty, land.region_name(ti)]])
	rows.append(["Sex", "female" if sim.r_sex[id] == 0 else "male"])
	rows.append(["Age", "%s%s" % [sim.age_text(age), "  (young)" if juv else ""]])
	if alive:
		rows.append(["Energy", _pct(sim.a_energy[s])])
		if sim.p_thirst[si] > 0.0:
			rows.append(["Water", _pct(sim.a_hydr[s])])
		rows.append(["Health", _pct(sim.a_health[s])])
		if sim.a_preg[s] >= 0.0:
			rows.append(["Pregnant", "due in %d days" % int(ceil(sim.a_preg[s]))])
		if sim.a_group[s] > 0:
			var lead = sim.g_leader.get(sim.a_group[s], 0)
			rows.append(["Group", "#%d%s" % [sim.a_group[s], "  (leader)" if lead == id else ""]])
	var g = id * 3
	rows.append(["Traits", "size %s  speed %s  drought %s" % [_gene(sim.r_genes[g]), _gene(sim.r_genes[g + 1]), _gene(sim.r_genes[g + 2])]])
	var info = {"id": id, "species": d["name"], "sp": sim.keys[si], "key": d["juv_glyph"] if (juv and d["juv_glyph"] != "") else d["glyph"],
		"alive": alive, "status": "living" if alive else "dead", "stage": "young" if juv else "", "role": "",
		"tx": tx, "ty": ty, "rows": rows, "lineage": lineage(id)}
	if not alive:
		info["end_t"] = sim.r_death[id]
		var cause = NatureSim.CAUSE_WORD[sim.r_cause[id]]
		var k = sim.r_killer[id]
		info["end_text"] = "Died: %s%s, aged %s" % [cause, (" by " + sim.name_of(k)) if k > 0 else "", sim.age_text(age)]
	return info


func _gene(v: float) -> String:
	var p = int(round((v - 1.0) * 100.0))
	return "%+d%%" % p if p != 0 else "avg"


## Real recorded family: parents, grandparents, offspring and descendant counts.
func lineage(id: int) -> Dictionary:
	var m = sim.r_mother[id]
	var f = sim.r_father[id]
	var ch: Array = sim.kids.get(id, [])
	var living = 0
	for c in ch:
		if sim.slot_of.has(c):
			living += 1
	var desc = 0
	var desc_alive = 0
	var q: Array = ch.duplicate()
	var seen = {}
	while q.size() > 0 and desc < 5000:
		var c = q.pop_back()
		if seen.has(c):
			continue
		seen[c] = true
		desc += 1
		if sim.slot_of.has(c):
			desc_alive += 1
		q.append_array(sim.kids.get(c, []))
	return {"founder": sim.r_founder[id] == 1, "immigrant": sim.r_founder[id] == 2, "generation": sim.r_gen[id], "mother": m, "father": f,
		"grandparents": [sim.r_mother[m] if m > 0 else 0, sim.r_father[m] if m > 0 else 0, sim.r_mother[f] if f > 0 else 0, sim.r_father[f] if f > 0 else 0],
		"children": ch, "children_alive": living, "descendants": desc, "descendants_alive": desc_alive,
		"born": sim.r_birth[id], "born_arrived": _arrival_day(id), "born_region": land.regions[sim.r_region[id]]["name"] if sim.r_region[id] >= 0 else ""}


func _arrival_day(id: int) -> float:
	for e in sim.hist.get(id, []):
		if e["kind"] == "arrival":
			return e["t"]
	return sim.r_birth[id]


## BBCode lineage block for the inspector; [url=id] links select that animal.
func lineage_text(id: int, muted: String, light: String) -> String:
	if id <= 0 or id >= sim.r_sp.size():
		return ""
	var L = lineage(id)
	var out = []
	var lab = func(k): return "[color=#%s]%s[/color]  " % [muted, k]
	if L["founder"]:
		out.append(lab.call("Origin") + "founder, present when the world began")
	elif L["immigrant"]:
		out.append(lab.call("Origin") + "arrived from beyond the map edge %s; parents unknown" % format_time(L["born_arrived"]))
	else:
		out.append(lab.call("Born") + "%s in %s" % [format_time(L["born"]), L["born_region"]])
	out.append(lab.call("Generation") + str(L["generation"]))
	if not L["founder"] and not L["immigrant"]:
		out.append(lab.call("Mother") + _link(L["mother"]))
		out.append(lab.call("Father") + (_link(L["father"]) if L["father"] > 0 else "unknown"))
		var gp = []
		for v in L["grandparents"]:
			if v > 0 and not gp.has(v):
				gp.append(v)
		if gp.size() > 0:
			out.append(lab.call("Grandparents") + ", ".join(gp.map(func(v): return _link(v))))
	var ch: Array = L["children"]
	if ch.is_empty():
		out.append(lab.call("Offspring") + "none")
	else:
		var shown = ch.slice(maxi(0, ch.size() - 8))
		var more = "" if ch.size() <= 8 else "  (+%d earlier)" % (ch.size() - 8)
		out.append(lab.call("Offspring") + "%d, %d alive: " % [ch.size(), L["children_alive"]] + ", ".join(shown.map(func(v): return _link(v))) + more)
		out.append(lab.call("Descendants") + "%d, %d alive" % [L["descendants"], L["descendants_alive"]])
	return "\n".join(out)


# ---------------------------------------------------------------- tiles
func tile_info(x: int, y: int) -> Dictionary:
	if not in_world(x, y):
		return {}
	var i = y * w + x
	var rows: Array = []
	rows.append(["Shown as", T_NAME[tile(x, y)]])
	rows.append(["Region", "%s  (%s)" % [land.region_name(i), NatureLand.BIOME_NAME[land.biome[i]].to_lower()]])
	rows.append(["Elevation", "%d m" % int(round(land.elev[i] * ELEV_M))])
	rows.append(["Mean rain", "%d mm / year" % int(round(land.rain0[i] * RAIN_MM))])
	rows.append(["Rain now", "%d%% of this season's normal" % int(round(100.0 * land.tile_rain(i) / maxf(0.001, land.rain0[i] * land.season_factor(land.day))))])
	rows.append(["Temperature", "%d C mean" % int(round(land.temp[i]))])
	rows.append(["Soil water", _pct(land.moist[i])])
	if land.water[i] == 0:
		rows.append(["Grass", _pct(land.grass[i])])
		rows.append(["Tree cover", _pct(land.tree[i])])
	var wtxt = ["dry", "shallow", "deep"][land.water[i]]
	var rn = land.river_name_at(i)
	var lk = land.lake_of(i)
	if not lk.is_empty():
		wtxt += "  %s, %d%% full" % [lk["name"], int(round(100.0 * float(lk["f"])))]
	elif rn != "":
		wtxt += "  %s" % rn
	rows.append(["Water", wtxt])
	if land.water[i] == 0:
		rows.append(["Nearest water", "%d tiles (when flowing)" % land.near_d[i]])
	if land.is_burning(i):
		rows.append(["Fire", "burning now"])
	elif land.burn[i] > -1e8:
		rows.append(["Last burned", format_time(land.burn[i])])
	var holders = []
	for c in claims():
		if Vector2(x + 0.5 - c["cx"], y + 0.5 - c["cy"]).length() <= c["r_tiles"]:
			holders.append("%s #%d" % [species_label(c["sp"]), c["id"]])
	if holders.size() > 0:
		rows.append(["Territory", ", ".join(holders.slice(0, 3))])
	return {"x": x, "y": y, "title": "TILE %d, %d" % [x, y], "rows": rows}


## Short place name for hover labels.
func place_name(x: int, y: int) -> String:
	if not in_world(x, y):
		return ""
	var i = y * w + x
	var lk = land.lake_of(i)
	if not lk.is_empty() and land.water[i] > 0:
		return "%s, %s" % [lk["name"], land.region_name(i)]
	var rn = land.river_name_at(i)
	if rn != "" and land.water[i] > 0:
		return "%s, %s" % [rn, land.region_name(i)]
	return "%s  %s" % [land.region_name(i), NatureLand.BIOME_NAME[land.biome[i]].to_lower()]


# ---------------------------------------------------------------- overlays
func overlays() -> Dictionary:
	return {
		"moisture": {"label": "SOIL WATER", "legend": [["deep", "open water"], ["shallows", "75%+"], ["canopy", "50-75%"], ["grass", "25-50%"], ["dry", "under 25%"]],
			"note": "simulated soil moisture from rain, rivers and lakes"},
		"rain": {"label": "RAINFALL", "legend": [["alert", "under 50% of normal"], ["dry", "50-80%"], ["grass", "80-120%"], ["shallows", "120%+"]],
			"note": "last 60 days of rain against this place's normal"},
		"vegetation": {"label": "VEGETATION", "legend": [["forest", "trees"], ["canopy", "dense grass"], ["grass", "grass"], ["dry", "sparse"], ["rock", "bare"]],
			"note": "grass biomass and tree cover"},
		"elevation": {"label": "ELEVATION", "legend": [["deep", "lowland"], ["grass", "plains"], ["canopy", "upland"], ["dry", "highland"], ["light", "peaks"]],
			"note": "terrain height; rivers drain downhill"},
		"population": {"label": "POPULATION", "legend": [["grass", "1"], ["canopy", "2-3"], ["herbivore", "4-7"], ["light", "8+"]],
			"note": "living animals per %dx%d-tile block" % [POP_BUCKET, POP_BUCKET]},
		"territory": {"label": "TERRITORY", "legend": [["predator", "held"], ["alert", "overlapping (2+)"]],
			"note": "home ranges of lions, leopards, crocodiles and fish eagles"},
	}


func overlay_tier(name: String, x: int, y: int) -> int:
	var i = y * w + x
	match name:
		"moisture":
			if land.water[i] > 0:
				return 0
			var m = land.moist[i]
			return 1 if m >= 0.75 else (2 if m >= 0.5 else (3 if m >= 0.25 else 4))
		"rain":
			var b = ((y / NatureLand.WB) * land.BW) + x / NatureLand.WB
			var r = land.blk_60[b]
			return 0 if r < 0.5 else (1 if r < 0.8 else (2 if r < 1.2 else 3))
		"vegetation":
			if land.water[i] > 0:
				return -1
			if land.tree[i] >= 0.3:
				return 0
			var g = land.grass[i]
			return 1 if g >= 0.6 else (2 if g >= 0.3 else (3 if g >= 0.08 else 4))
		"elevation":
			var e = land.elev[i]
			if e >= land.mountain_e:
				return 4
			if e >= land.highland_e:
				return 3
			var lo = land.highland_e * 0.45
			return 0 if e < lo else (1 if e < land.highland_e * 0.75 else 2)
		"territory":
			var n = territory_n[i]
			return -1 if n == 0 else (0 if n == 1 else 1)
	return -1


# ---------------------------------------------------------------- history
func history(id: int) -> Array:
	return sim.hist.get(id, [])


func chronicle() -> Array:
	return chron


func _ingest(evs: Array) -> void:
	for e in evs:
		if e.get("significant", false):
			chron.append(e)
			if chron.size() > CHRON_CAP:
				chron.pop_front()
		event_committed.emit(e)


## Population samples (every 5 days): [{day, counts}]
func population_history() -> Array:
	return sim.pop_samples
