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
var chron: Array = []                 # recent significant events (bounded buffer)
var major: Array = []                 # major events, kept for the whole history (extinctions, returns, droughts...)
var lin: NatureLineage
## Lineage bookmarks: observer metadata only (no effect on the simulation or its RNG).
## root id -> {name, t}. Session-only until world saving exists.
var bookmarks: Dictionary = {}
var _lin_prev: Dictionary = {}        # root -> last lineage summary used for lineage events
var _lin_check_day: int = -1
const MAJOR_KINDS := ["extinct", "disappear", "recolonize", "drought", "rains", "lake_dry", "lake_recovered", "cap", "first_variant", "intervention"]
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
	lin = NatureLineage.new(sim)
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
		if sim.a_col[s] == NatureGenetics.COLOR_ALBINO:
			flags |= F_ALBINO
		elif sim.a_col[s] == NatureGenetics.COLOR_MELANIC:
			flags |= F_MELANIC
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
	return "[url=%d]%s[/url]%s" % [id, sim.name_of(id), status_mark(id)]


## Text mark for an animal's status (alive / dead / departed), not colour alone.
func status_mark(id: int) -> String:
	if sim.slot_of.has(id):
		return ""
	if sim.r_exit[id] >= 0.0:
		return " (left map)"
	return " (dead)"


func status_of(id: int) -> String:
	if sim.slot_of.has(id):
		return "living"
	return "departed" if sim.r_exit[id] >= 0.0 else "dead"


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
	var juv = age < sim.p_mature[si] * (1.0 + 0.5 * (sim.trait_of_record(id, NatureGenetics.LONGEV) - 1.0) if sim.gen.expressed_on() else 1.0)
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
	var col = sim.color_of(id)
	if col != NatureGenetics.COLOR_NORMAL:
		rows.append(["Colour", NatureGenetics.COLOR_WORD[col].to_lower() + " (inherited)"])
	var status = status_of(id)
	var info = {"id": id, "species": d["name"], "sp": sim.keys[si], "key": d["juv_glyph"] if (juv and d["juv_glyph"] != "") else d["glyph"],
		"alive": alive, "status": status, "stage": "young" if juv else "", "role": "",
		"tx": tx, "ty": ty, "rows": rows, "lineage": lineage(id), "color": col}
	if status == "dead":
		info["end_t"] = sim.r_death[id]
		var cause = NatureSim.CAUSE_WORD[sim.r_cause[id]]
		var k = sim.r_killer[id]
		info["end_text"] = "Died: %s%s, aged %s" % [cause, (" by " + sim.name_of(k)) if k > 0 else "", sim.age_text(age)]
		info["killer"] = k
	elif status == "departed":
		info["end_t"] = sim.r_exit[id]
		info["end_text"] = "Left the map, aged %s. Fate beyond the edge unknown (not recorded as dead)." % sim.age_text(age)
	return info


func _gene(v: float) -> String:
	var p = int(round((v - 1.0) * 100.0))
	return "%+d%%" % p if p != 0 else "avg"


## Real recorded family: parents, grandparents, offspring and (counted by the budgeted
## lineage job, -1 while counting) unique descendants.
func lineage(id: int) -> Dictionary:
	var m = sim.r_mother[id]
	var f = sim.r_father[id]
	var ch: Array = sim.kids.get(id, [])
	var living = 0
	for c in ch:
		if sim.slot_of.has(c):
			living += 1
	var desc = -1
	var desc_alive = -1
	if ch.is_empty():
		desc = 0
		desc_alive = 0
	else:
		lin.request(id, 1.0)
		var r = lin.cache.get(id)
		if r != null:
			desc = r["total"]
			desc_alive = r["living"]
	return {"founder": sim.r_founder[id] == 1, "immigrant": sim.r_founder[id] == 2, "generation": sim.r_gen[id], "mother": m, "father": f,
		"grandparents": [sim.r_mother[m] if m > 0 else 0, sim.r_father[m] if m > 0 else 0, sim.r_mother[f] if f > 0 else 0, sim.r_father[f] if f > 0 else 0],
		"children": ch, "children_alive": living, "descendants": desc, "descendants_alive": desc_alive,
		"born": sim.r_birth[id], "born_arrived": _arrival_day(id), "born_region": land.regions[sim.r_region[id]]["name"] if sim.r_region[id] >= 0 else ""}


## Advance lineage counting by a bounded number of records (called once per frame by
## the observer; never by the simulation).
func lineage_tick(budget: int = 3000) -> int:
	return lin.step(budget)


# ---------------------------------------------------------------- genetics view
## Nine inherited loci (1.00 = species baseline), two columns; colour; optional
## genotype detail (alleles and colour carrier status).
func traits_text(id: int, muted: String, show_genotype: bool) -> String:
	var out = []
	var names = NatureGenetics.LABEL
	var expressed = sim.gen.expressed_on()
	out.append("[color=#%s]TRAITS (1.00 = species baseline%s)[/color]" % [muted, "" if expressed else "; NEUTRAL TEST CONFIG: not expressed"])
	for k in range(0, NatureGenetics.L, 2):
		var a = "%-11s %4.2f" % [names[k], sim.trait_of_record(id, k)]
		var b = ("%-11s %4.2f" % [names[k + 1], sim.trait_of_record(id, k + 1)]) if k + 1 < NatureGenetics.L else ""
		out.append(a + "  |  " + b)
	var c = sim.r_cos[id]
	var col = NatureGenetics.COLOR_WORD[NatureGenetics.color_of(c)]
	if show_genotype:
		out.append("Colour      %s  (%s)" % [col, NatureGenetics.carrier_text(c)])
		var al = []
		for k in NatureGenetics.L:
			var v = sim.alleles_of(id, k)
			al.append("%s %.2f/%.2f" % [names[k].substr(0, 4).to_lower(), v.x, v.y])
		out.append("[color=#%s]alleles  %s[/color]" % [muted, "  ".join(al)])
	else:
		out.append("Colour      %s  [color=#%s](carrier status: [url=act:genes]show genotype[/url])[/color]" % [col, muted])
	return "\n".join(out)


# ---------------------------------------------------------------- family view
## Parents, the animal, and its children (paged, 50 per page) with both parents of
## each child; optionally one more generation (grandchildren per child, capped).
func family_text(id: int, page: int, expand: bool, muted: String) -> String:
	var out = []
	var m = sim.r_mother[id]
	var f = sim.r_father[id]
	if sim.r_founder[id] == 1:
		out.append("[color=#%s]Parents[/color]  founder: unknown" % muted)
	elif sim.r_founder[id] == 2:
		out.append("[color=#%s]Parents[/color]  immigrant: unknown, never invented" % muted)
	else:
		out.append("[color=#%s]Parents[/color]  %s  +  %s" % [muted, _link(m), _link(f) if f > 0 else "unknown"])
	out.append("      |")
	out.append("  %s%s  [color=#%s]gen %d[/color]" % [sim.name_of(id), status_mark(id), muted, sim.r_gen[id]])
	var fp = lin.family_page(id, page)
	if fp["total"] == 0:
		out.append("[color=#%s]No recorded offspring.[/color]" % muted)
		return "\n".join(out)
	out.append("      |  [color=#%s]%d offspring, page %d of %d[/color]" % [muted, fp["total"], fp["page"] + 1, fp["pages"]])
	var shown = 0
	for r in fp["rows"]:
		var other = r["father"] if r["mother"] == id else r["mother"]
		var line = "  %s %s  [color=#%s]with %s, %d young[/color]" % [_glyph_mark(r["id"]), _link(r["id"]), muted, sim.name_of(other) if other > 0 else "unknown", r["kids"]]
		out.append(line)
		shown += 1
		if expand and r["kids"] > 0 and shown < 50:
			var gk: Array = sim.kids.get(r["id"], [])
			var lst = gk.slice(0, 6).map(func(g): return _link(g))
			out.append("      [color=#%s]->[/color] %s%s" % [muted, ", ".join(lst), "  (+%d)" % (gk.size() - 6) if gk.size() > 6 else ""])
			shown += 1
	var nav = []
	if fp["page"] > 0:
		nav.append("[url=act:fampage:%d][PREV][/url]" % (fp["page"] - 1))
	if fp["page"] < fp["pages"] - 1:
		nav.append("[url=act:fampage:%d][NEXT][/url]" % (fp["page"] + 1))
	nav.append("[url=act:famexpand][%s][/url]" % ("COLLAPSE" if expand else "NEXT GENERATION"))
	out.append("  ".join(nav))
	return "\n".join(out)


## Alive / dead / departed glyph-free marks (text, not colour only).
func _glyph_mark(id: int) -> String:
	if sim.slot_of.has(id):
		return "o"
	return ">" if sim.r_exit[id] >= 0.0 else "x"


# ---------------------------------------------------------------- lineages
func bookmark(id: int, name: String = "") -> void:
	if id <= 0 or id >= sim.r_sp.size():
		return
	if name == "":
		name = "%s line" % sim.name_of(id)
	bookmarks[id] = {"name": name, "t": sim.day_f()}
	lin.request(id, -1.0)


func rename_bookmark(id: int, name: String) -> void:
	if bookmarks.has(id) and name.strip_edges() != "":
		bookmarks[id]["name"] = name.strip_edges()


func remove_bookmark(id: int) -> void:
	bookmarks.erase(id)
	_lin_prev.erase(id)


## BBCode lineage summary for a root (budgeted: shows progress while counting).
func lineage_view_text(root: int, muted: String, trait_k: int) -> String:
	lin.request(root, 1.0)
	var r = lin.cache.get(root)
	var out = []
	var nm = bookmarks[root]["name"] if bookmarks.has(root) else "Descendants of %s" % sim.name_of(root)
	out.append("%s  [color=#%s]root %s%s[/color]" % [nm.to_upper(), muted, _link(root), " (bookmarked %s)" % format_time(bookmarks[root]["t"]) if bookmarks.has(root) else ""])
	if r == null:
		out.append("[color=#%s]Counting recorded descendants... %d so far[/color]" % [muted, maxi(0, lin.progress(root))])
		return "\n".join(out)
	if lin.job.has(root):
		out.append("[color=#%s](refreshing; figures from %s)[/color]" % [muted, format_time(r["day"])])
	out.append("Recorded descendants %d    On map %d" % [r["total"], r["living"]])
	out.append("Deceased %d    Left map / fate unknown %d" % [r["dead"], r["emigrated"]])
	var regs = r["regions"]
	out.append("Deepest known descent %d    Regions occupied %d" % [r["max_depth"], regs.size()])
	out.append("Status: %s" % r["status"])
	if r["oldest"] > 0:
		out.append("Oldest recorded %s, %s" % [_link(r["oldest"]), sim.age_text(r["oldest_age"])])
	if r["largest"] > 0:
		out.append("Largest recorded %s, peak %.1f kg (observed)" % [_link(r["largest"]), r["largest_mass"]])
	if r["albino"] + r["melanistic"] > 0:
		out.append("Rare colour: %d albino (%d living), %d melanistic (%d living)" % [r["albino"], r["albino_living"], r["melanistic"], r["melanistic_living"]])
	if regs.size() > 0:
		var rk = regs.keys()
		rk.sort_custom(func(a, b): return regs[a] > regs[b])
		out.append("[color=#%s]Where:[/color] %s" % [muted, ", ".join(rk.slice(0, 5).map(func(x): return "%s %d" % [land.regions[x]["name"], regs[x]]))])
	var tk = NatureGenetics.LOCI[trait_k]
	out.append("[color=#%s]TRAIT[/color] %s  [url=act:trait:%d][NEXT TRAIT][/url]" % [muted, NatureGenetics.LABEL[trait_k].to_upper(), (trait_k + 1) % NatureGenetics.L])
	if r["living_n"] >= 10 and r["peer_n"] >= 10:
		out.append("Living descendants %.2f (n %d)  vs species %.2f (n %d)" % [r["living_means"][trait_k], r["living_n"], r["peer_means"][trait_k], r["peer_n"]])
	else:
		out.append("Living descendants vs species: insufficient sample (n %d vs %d; needs 10)" % [r["living_n"], r["peer_n"]])
	var coh: Array = r["cohorts"]
	if coh.size() > 0:
		out.append("[color=#%s]Birth cohorts (mean %s at birth)[/color]" % [muted, tk])
		var step = maxi(1, int(ceil(coh.size() / 6.0)))
		for i in range(0, coh.size(), step):
			var c = coh[i]
			var v = c["means"][trait_k]
			var bar = "-".repeat(clampi(int(round((v - 0.8) / 0.05)), 0, 12))
			out.append("Year %-4d %4.2f %-12s n %d%s" % [c["year"], v, bar, c["n"], "" if c["n"] >= 10 else " (small)"])
	var liv: Array = r["living_ids"]
	if liv.size() > 0:
		out.append("[color=#%s]Follow a living descendant:[/color] %s" % [muted, ", ".join(liv.slice(maxi(0, liv.size() - 5)).map(func(x): return "[url=act:followid:%d]#%d[/url]" % [x, x]))])
	return "\n".join(out)


func lineages_text(muted: String) -> String:
	if bookmarks.is_empty():
		return "[color=#%s]No bookmarked lineages. Select an animal and choose [BOOKMARK].[/color]" % muted
	var out = []
	var ks = bookmarks.keys()
	ks.sort()
	for root in ks:
		var r = lin.cache.get(root)
		var tail = "counting..." if r == null else "%d recorded, %d on map" % [r["total"], r["living"]]
		out.append("[url=act:lineage:%d]%s[/url]  [color=#%s]%s[/color]" % [root, bookmarks[root]["name"], muted, tail])
	return "\n".join(out)


## Lineage events for bookmarked roots (observer metadata, from real records): the
## death of the root, a new largest descendant, a change in occupied regions, and the
## absence of all known living members. Checked at most once per simulated 5 days.
func _check_lineages() -> void:
	var d = int(sim.day_f())
	if bookmarks.is_empty() or d / 5 == _lin_check_day:
		return
	_lin_check_day = d / 5
	for root in bookmarks:
		lin.request(root, 4.0)
		var r = lin.cache.get(root)
		if r == null:
			continue
		var nm = bookmarks[root]["name"]
		var prev = _lin_prev.get(root)
		var regs = r["regions"].keys()
		regs.sort()
		if prev != null and prev["day"] != r["day"]:
			if r["largest"] != prev["largest"] and r["largest"] > 0:
				_lin_event("%s: new largest recorded descendant %s (%.1f kg)" % [nm, sim.name_of(r["largest"]), r["largest_mass"]], [root, r["largest"]])
			if r["living"] == 0 and not r["root_alive"] and (prev["living"] > 0 or prev["root_alive"]):
				_lin_event("%s: no known living members on the map" % nm, [root])
			elif regs != prev["regs"] and d - int(prev.get("reg_day", -1000)) >= 30:
				var gained = regs.filter(func(x): return not prev["regs"].has(x)).map(func(x): return land.regions[x]["name"])
				var lost = prev["regs"].filter(func(x): return not regs.has(x)).map(func(x): return land.regions[x]["name"])
				if gained.size() + lost.size() > 0:
					_lin_event("%s: now in %d regions%s%s" % [nm, regs.size(), (", reached " + ", ".join(gained.slice(0, 3))) if gained else "",
						(", gone from " + ", ".join(lost.slice(0, 3))) if lost else ""], [root])
					r["reg_day"] = d
		if prev == null or prev["day"] != r["day"]:
			_lin_prev[root] = {"day": r["day"], "largest": r["largest"], "living": r["living"], "root_alive": r["root_alive"], "regs": regs,
				"reg_day": r.get("reg_day", prev.get("reg_day", -1000) if prev != null else -1000)}


func _lin_event(text: String, ids: Array) -> void:
	var e = {"t": sim.day_f(), "kind": "lineage", "text": text, "ids": ids, "significant": true}
	chron.append(e)
	if chron.size() > CHRON_CAP:
		chron.pop_front()
	event_committed.emit(e)


## Is `id` a recorded descendant of a bookmarked root? (bounded upward walk)
func _bookmarked_ancestor(id: int) -> int:
	var q = [sim.r_mother[id], sim.r_father[id]]
	var seen = {}
	while q.size() > 0 and seen.size() < 3000:
		var a = q.pop_back()
		if a <= 0 or seen.has(a):
			continue
		seen[a] = true
		if bookmarks.has(a):
			return a
		q.append(sim.r_mother[a])
		q.append(sim.r_father[a])
	return 0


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
		out.append(lab.call("Origin") + "immigrant, arrived across the map edge %s; parents unknown" % format_time(L["born_arrived"]))
	else:
		out.append(lab.call("Born") + "%s in %s" % [format_time(L["born"]), L["born_region"]])
	out.append(lab.call("Known gen") + str(L["generation"]) + ("  (pedigree depth; unknown ancestry before)" if L["generation"] == 0 else ""))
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
		if L["descendants"] < 0:
			out.append(lab.call("Descendants") + "counting...")
		else:
			out.append(lab.call("Descendants") + "%d recorded, %d on map" % [L["descendants"], L["descendants_alive"]])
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
		var k = e["kind"]
		if e.get("significant", false):
			chron.append(e)
			if chron.size() > CHRON_CAP:
				chron.pop_front()
			if k in MAJOR_KINDS:
				major.append(e)
		if not bookmarks.is_empty():
			if k == "death" and bookmarks.has(int(e["ids"][0])):
				_lin_event("Lineage root %s died: %s" % [sim.name_of(int(e["ids"][0])), NatureSim.CAUSE_WORD[int(e["cause"])]], [int(e["ids"][0])])
			elif k == "departure" and bookmarks.has(int(e["ids"][0])):
				_lin_event("Lineage root %s left the map; fate unknown" % sim.name_of(int(e["ids"][0])), [int(e["ids"][0])])
			elif k == "variant" or k == "first_variant":
				var root = _bookmarked_ancestor(int(e["ids"][0]))
				if root > 0:
					_lin_event("%s: %s" % [bookmarks[root]["name"], e["text"]], [root, int(e["ids"][0])])
		event_committed.emit(e)
	_check_lineages()


## Major events kept for the whole history, merged with the recent buffer.
func chronicle_all() -> Array:
	var seen = {}
	var out = []
	for e in major + chron:
		var key = "%s|%s|%s" % [e["t"], e["kind"], e["text"]]
		if seen.has(key):
			continue
		seen[key] = true
		out.append(e)
	out.sort_custom(func(a, b): return float(a["t"]) < float(b["t"]))
	return out


## Population samples (every 5 days): [{day, counts}]
func population_history() -> Array:
	# seasonal samples before the fine window, then the 5-day samples; each sample
	# carries its resolution so plots can label it
	var out = []
	var first_fine = int(sim.pop_samples[0]["day"]) if sim.pop_samples.size() > 0 else 1 << 30
	for smp in sim.pop_seasons:
		if int(smp["day"]) < first_fine:
			out.append({"day": smp["day"], "counts": smp["counts"], "res": "season"})
	for smp in sim.pop_samples:
		out.append({"day": smp["day"], "counts": smp["counts"], "res": "5d"})
	return out


## How the population history is sampled (shown with the graph).
func population_resolution_text() -> String:
	if sim.pop_seasons.size() > 0 and sim.pop_samples.size() > 0 and int(sim.pop_seasons[0]["day"]) < int(sim.pop_samples[0]["day"]):
		return "seasonal samples to %s, then every 5 days" % format_time(float(sim.pop_samples[0]["day"]))
	return "sampled every 5 days"
