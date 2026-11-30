class_name LiveWorld
extends ObsWorld
## Read-only adapter over the existing Ecosystem (generated river world). One glyph
## cell = one 8 px simulation tile (TerrainQuery's grid). Terrain classes come from
## TerrainQuery, reeds and sandbanks from the layout, grass density from the actual
## stock of each HabitatMap grass patch. Events come from the committed telemetry
## stream (chronicle backfill + live subscription). Nothing here writes to the world.

const GRASS_HYST := 0.05          # hysteresis band on grass density thresholds
const POP_BUCKET := 8             # population overlay bucket, tiles
const SPECIES_GLYPH := {"croc": "croc", "fish": "fish", "gazelle": "gazelle", "zebra": "zebra", "bigfish": "catfish",
	"heron": "heron", "vulture": "vulture", "hyena": "hyena", "lion": "lion", "hippo": "hippo", "frog": "frog",
	"turtle": "turtle", "warthog": "warthog", "monitor": "monitor"}
const SPECIES_NAME := {"croc": "Crocodile", "fish": "Fish", "gazelle": "Gazelle", "zebra": "Zebra", "bigfish": "Catfish",
	"heron": "Heron", "vulture": "Vulture", "hyena": "Hyena", "lion": "Lion", "hippo": "Hippo", "frog": "Frog",
	"turtle": "Turtle", "warthog": "Warthog", "monitor": "Monitor lizard"}
const ACTIVITY_WORDS := {"graze": "grazing", "forage": "foraging", "drink": "drinking", "rest": "resting", "flee": "fleeing",
	"combat": "fighting", "travel": "travelling", "hunt": "hunting", "feed": "feeding", "bask": "basking", "fly": "flying",
	"soar": "soaring", "wallow": "wallowing", "patrol": "patrolling", "": "idle"}
const SIGNIFICANT := ["kill", "depart", "growth", "territory_claim", "territory_lost", "contest", "migration_start", "injured"]

var eco                          # Ecosystem
var show_tracks: bool = false
var base := PackedByteArray()    # TerrainQuery class per tile (static: no hydrology in this simulation)
var static_t := PackedByteArray()  # terrain class before grass (ground / sand / reeds / water)
var water_dist := PackedInt32Array()   # tiles to nearest wet tile (static)
var grass_tiles := PackedInt32Array()  # tile index of every tile inside a grass patch
var grass_site := PackedInt32Array()   # habitat.grass index per grass tile
var grass_thr := PackedFloat32Array()  # per-tile sparse threshold (stable, seeded)
var grass_tier := PackedByteArray()    # current density tier per grass tile (0 bare, 1 sparse, 2 grass)
var territory_n := PackedByteArray()   # claims covering each tile
var _claims_sig: String = ""
var _mirror: Dictionary = {}           # id -> facing-left latch (visual hysteresis only)
var _live: Dictionary = {}             # id -> Animal (this snapshot)
var sp_of: Dictionary = {}             # id -> species (every id ever seen)
var origin: Dictionary = {}            # id -> {"t", "gate"}
var archive: Dictionary = {}           # id -> final info dictionary (dead / departed)
var hist: Dictionary = {}              # id -> Array[{t, text}]
var chron: Array = []                  # significant events {t, text, ids}
const HIST_CAP := 240
const CHRON_CAP := 600


func _init(p_eco) -> void:
	eco = p_eco
	title = "LIVE SIMULATION"
	seed_text = str(eco.seed_text)
	_alloc(TerrainQuery.cols(), TerrainQuery.rows())
	_build_static()
	refresh_terrain()
	for a in eco.animals:
		sp_of[a.entity_id] = String(a.species)
	# backfill: committed history since world start (bounded chronicle, oldest first)
	for e in eco.telemetry.chronicle:
		_on_event(e, false)
	eco.telemetry.emitted.connect(_on_event.bind(true))
	snapshot()


func _build_static() -> void:
	var ts = float(eco.cfg.tile_size)
	base.resize(w * h)
	static_t.resize(w * h)
	territory_n.resize(w * h)
	territory_n.fill(0)
	for y in h:
		for x in w:
			var c = TerrainQuery.tile_at(x, y)
			base[y * w + x] = c
			static_t[y * w + x] = T.DEEP if c == TerrainQuery.DEEP else (T.SHALLOW if c == TerrainQuery.SHALLOW else T.GROUND)
	# reeds: tiles whose centre lies in a reed bed
	for r in TerrainQuery.reeds:
		for y in range(int(floor(r.position.y / ts)), int(ceil(r.end.y / ts)) + 1):
			for x in range(int(floor(r.position.x / ts)), int(ceil(r.end.x / ts)) + 1):
				if in_world(x, y) and r.has_point(Vector2(x * ts + ts * 0.5, y * ts + ts * 0.5)):
					static_t[y * w + x] = T.REEDS
	# sandbanks: the layout's sandbank anchors, dry tiles within one tile
	if eco.layout:
		for sb in eco.layout.sandbanks:
			var cx = int(floor(sb.x / ts))
			var cy = int(floor(sb.y / ts))
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if in_world(cx + dx, cy + dy) and static_t[(cy + dy) * w + cx + dx] == T.GROUND:
						static_t[(cy + dy) * w + cx + dx] = T.SAND
	# grass patches: every open-ground tile whose centre is inside a patch
	var gl: Array = eco.habitat.grass
	for i in gl.size():
		var s = gl[i]
		var r: float = s.radius
		for y in range(int(floor((s.pos.y - r) / ts)), int(ceil((s.pos.y + r) / ts)) + 1):
			for x in range(int(floor((s.pos.x - r) / ts)), int(ceil((s.pos.x + r) / ts)) + 1):
				if not in_world(x, y) or static_t[y * w + x] != T.GROUND:
					continue
				var c = Vector2(x * ts + ts * 0.5, y * ts + ts * 0.5)
				var d = c.distance_to(s.pos)
				if d > r:
					continue
				var ti = y * w + x
				if grass_tiles.has(ti):
					continue
				grass_tiles.append(ti)
				grass_site.append(i)
				# stable seeded variant: density threshold rises toward the patch edge
				var hv = float(hash([seed_text, "grass", x, y]) & 0xffff) / 65535.0
				grass_thr.append(0.08 + 0.32 * hv + 0.25 * (d / r))
				grass_tier.append(255)
	# water access (static): BFS distance in tiles from the nearest wet tile
	water_dist.resize(w * h)
	water_dist.fill(1 << 20)
	var q := PackedInt32Array()
	for i in w * h:
		if base[i] != TerrainQuery.LAND:
			water_dist[i] = 0
			q.append(i)
	var head = 0
	while head < q.size():
		var i = q[head]
		head += 1
		var x = i % w
		var y = i / w
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx = x + d.x
			var ny = y + d.y
			if in_world(nx, ny) and water_dist[ny * w + nx] > water_dist[i] + 1:
				water_dist[ny * w + nx] = water_dist[i] + 1
				q.append(ny * w + nx)
	for i in w * h:
		set_tile(i % w, i / w, static_t[i])


# ---------------------------------------------------------------- time
func sim_time() -> float:
	return eco.sim_time


func tick_count() -> int:
	return eco.tick_count


func advance(n: int) -> void:
	for i in n:
		eco.step(Ecosystem.TICK)


# ---------------------------------------------------------------- terrain
## Grass density per tile from the patch's real stock fraction: a tile shows grass
## when stock >= its threshold + 0.30, sparse grass when >= its threshold, bare ground
## below. Thresholds are fixed per tile; crossing them needs GRASS_HYST of margin.
func refresh_terrain() -> int:
	tiles_changed = 0
	var gl: Array = eco.habitat.grass
	for k in grass_tiles.size():
		var f: float = gl[grass_site[k]].frac()
		var a = grass_thr[k]
		var b = minf(0.97, a + 0.30)
		var nt = ObsWorld.tier_with_hysteresis(f, [a, b], grass_tier[k], GRASS_HYST)
		grass_tier[k] = nt
		var ti = grass_tiles[k]
		set_tile(ti % w, ti / w, [T.GROUND, T.GRASS_SPARSE, T.PLANT][nt])
	_refresh_claims()
	return tiles_changed


func _refresh_claims() -> void:
	var sig = ""
	var keys = eco.territory.claims.keys()
	keys.sort()
	for id in keys:
		var p: Vector2 = eco.territory.claims[id]["pos"]
		sig += "%d:%d:%d;" % [id, int(p.x), int(p.y)]
	if sig == _claims_sig:
		return
	_claims_sig = sig
	territory_n.fill(0)
	for c in claims():
		var r = float(c["r_tiles"])
		for y in range(int(floor(c["cy"] - r)), int(ceil(c["cy"] + r)) + 1):
			for x in range(int(floor(c["cx"] - r)), int(ceil(c["cx"] + r)) + 1):
				if in_world(x, y) and Vector2(x + 0.5, y + 0.5).distance_to(Vector2(c["cx"], c["cy"])) <= r:
					territory_n[y * w + x] = mini(255, territory_n[y * w + x] + 1)
	revision += 1


func claims() -> Array:
	var out = []
	var ts = float(eco.cfg.tile_size)
	var keys = eco.territory.claims.keys()
	keys.sort()
	for id in keys:
		var p: Vector2 = eco.territory.claims[id]["pos"]
		out.append({"id": id, "tx": int(floor(p.x / ts)), "ty": int(floor(p.y / ts)), "cx": p.x / ts, "cy": p.y / ts,
			"r_tiles": eco.eco_cfg.claim_radius / ts})
	return out


# ---------------------------------------------------------------- entities
func snapshot() -> void:
	var ts = float(eco.cfg.tile_size)
	e_id.resize(0)
	e_key.clear()
	e_sp.clear()
	e_tx.resize(0)
	e_ty.resize(0)
	e_flags.resize(0)
	_live.clear()
	var list = eco.animals.duplicate()
	list.sort_custom(func(a, b): return a.entity_id < b.entity_id)
	for a in list:
		if not is_instance_valid(a) or not a.alive or a.departed:
			continue
		var id: int = a.entity_id
		_live[id] = a
		var sp = String(a.species)
		var key = SPECIES_GLYPH.get(sp, sp)
		var flags = 0
		if a is Crocodile and not a.is_boss and a.npc_stage == 0:
			key = "croc_juvenile"
			flags |= F_JUVENILE
		var cx = cos(a.facing)
		var m = bool(_mirror.get(id, cx < 0.0))
		if cx < -0.35:
			m = true
		elif cx > 0.35:
			m = false
		_mirror[id] = m
		if m:
			flags |= F_MIRROR
		var p: Vector2 = a.global_position
		var tx = clampi(int(floor(p.x / ts)), 0, w - 1)
		var ty = clampi(int(floor(p.y / ts)), 0, h - 1)
		if base[ty * w + tx] != TerrainQuery.LAND:
			flags |= F_WATER
		e_id.append(id)
		e_key.append(key)
		e_sp.append(sp)
		e_tx.append(tx)
		e_ty.append(ty)
		e_flags.append(flags)
	evidence.clear()
	var cl = eco.carcasses.duplicate()
	cl.sort_custom(func(a, b): return a.death_id < b.death_id)
	for cc in cl:
		if is_instance_valid(cc):
			var p: Vector2 = cc.global_position
			evidence.append({"key": "carcass", "tx": clampi(int(floor(p.x / ts)), 0, w - 1), "ty": clampi(int(floor(p.y / ts)), 0, h - 1), "id": cc.death_id})
	var kinds = [&"remains", &"track"] if show_tracks else [&"remains"]
	for k in kinds:
		for m in eco.traces.marks[k]:
			var p: Vector2 = m["pos"]
			evidence.append({"key": String(k), "tx": clampi(int(floor(p.x / ts)), 0, w - 1), "ty": clampi(int(floor(p.y / ts)), 0, h - 1), "id": 0})
	snapshot_tick = eco.tick_count


func species_keys() -> Array:
	var out = []
	for sp in ["croc"] + Array(eco.enabled_species()):
		var s = String(sp)
		if SPECIES_GLYPH.has(s) and not out.has(s):
			out.append(s)
	for s in ["fish", "gazelle", "zebra"]:
		if not out.has(s):
			out.append(s)
	return out


func species_label(sp: String) -> String:
	return SPECIES_NAME.get(sp, sp.capitalize())


func glyph_of_species(sp: String) -> String:
	return SPECIES_GLYPH.get(sp, sp)


func entity_alive(id: int) -> bool:
	return _live.has(id)


func entity_info(id: int) -> Dictionary:
	if _live.has(id) and is_instance_valid(_live[id]):
		return _info_of(_live[id])
	return archive.get(id, {})


func _pct(v: float) -> String:
	return "%d" % int(round(v))


func _info_of(a) -> Dictionary:
	var ts = float(eco.cfg.tile_size)
	var sp = String(a.species)
	var rows: Array = []
	var role = ""
	var stage = ""
	if a is Crocodile:
		stage = String(eco.eco_cfg.npc_stage_names[clampi(a.npc_stage, 0, 3)]) if not a.is_boss else "dominant adult"
		role = "dominant" if a.is_boss else ""
	var act = String(a.committed_activity if a.committed_activity != &"" else a.activity)
	if a is Crocodile and a.act != Crocodile.Act.FREE:
		act = Crocodile.ACT_NAMES[a.act].to_lower().replace("_", " ")
	var p: Vector2 = a.global_position
	var tx = clampi(int(floor(p.x / ts)), 0, w - 1)
	var ty = clampi(int(floor(p.y / ts)), 0, h - 1)
	rows.append(["Activity", ACTIVITY_WORDS.get(act, act)])
	rows.append(["Location", "%d, %d  %s" % [tx, ty, T_NAME[tile(tx, ty)]]])
	rows.append(["Health", "%s%%" % _pct(100.0 * a.hp / maxf(0.001, a.max_hp))])
	rows.append(["Hunger", _pct(a.hunger)])
	rows.append(["Thirst", _pct(a.thirst)])
	rows.append(["Fatigue", _pct(a.fatigue)])
	rows.append(["Fear", _pct(a.fear)])
	if a.group:
		rows.append(["Group", "#%d  %d members" % [a.group.id, a.group.members.size()]])
	if a is Crocodile:
		rows.append(["Territory", "held" if eco.territory.claims.has(a.entity_id) else "none"])
	if a.injured_flag:
		rows.append(["Injury", "serious"])
	var o = origin.get(a.entity_id, {})
	if o.has("gate"):
		rows.append(["Origin", "arrived via %s at %s" % [o["gate"], _clock(o["t"])]])
	elif o.has("t"):
		rows.append(["Origin", "founder, present at %s" % _clock(o["t"])])
	else:
		rows.append(["Origin", "unknown (before the recorded history)"])
	if o.has("t"):
		rows.append(["In world", _clock(eco.sim_time - float(o["t"]))])
	rows.append(["Lineage", "unavailable: no births are simulated"])
	return {"id": a.entity_id, "species": species_label(sp), "sp": sp, "key": "croc_juvenile" if (a is Crocodile and not a.is_boss and a.npc_stage == 0) else glyph_of_species(sp),
		"alive": true, "status": "living", "stage": stage, "role": role, "tx": tx, "ty": ty, "rows": rows}


func _clock(t: float) -> String:
	var s = int(floor(maxf(0.0, t)))
	return "%02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


# ---------------------------------------------------------------- tiles
func tile_info(x: int, y: int) -> Dictionary:
	if not in_world(x, y):
		return {}
	var ts = float(eco.cfg.tile_size)
	var c = Vector2(x * ts + ts * 0.5, y * ts + ts * 0.5)
	var rows: Array = []
	rows.append(["Shown as", T_NAME[tile(x, y)]])
	rows.append(["Sim tile", TerrainQuery.NAMES[base[y * w + x]].to_lower()])
	rows.append(["Water dist", "%d tiles" % water_dist[y * w + x]])
	if static_t[y * w + x] == T.REEDS:
		rows.append(["Cover", "reed bed"])
	for kind in [&"grass", &"aquatic", &"insects"]:
		var s = eco.habitat.site_at(c, kind)
		if s:
			rows.append([String(kind).capitalize(), "%.1f / %.1f  (%d%%)" % [s.stock, s.cap, int(round(100.0 * s.frac()))]])
	var d = eco.habitat.site_at(c, &"drink")
	if d:
		rows.append(["Drinking", "%d of %d slots free" % [d.free_slots(), d.slot_pos.size()]])
	if eco.layout:
		rows.append(["River band", "%d of %d" % [eco.layout.band_of(c.y) + 1, eco.layout.band_y0.size()]])
	var holders = []
	for cl in claims():
		if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(cl["cx"], cl["cy"])) <= cl["r_tiles"]:
			holders.append("#%d" % cl["id"])
	rows.append(["Territory", ", ".join(holders) if holders else "unclaimed"])
	return {"x": x, "y": y, "title": "TILE %d, %d" % [x, y], "rows": rows}


# ---------------------------------------------------------------- overlays
func overlays() -> Dictionary:
	return {
		"water": {"label": "WATER ACCESS", "legend": [["deep", "deep water"], ["shallows", "shallow water"], ["forest", "1-2 tiles"], ["grass", "3-8 tiles"], ["dry", "9+ tiles"]],
			"note": "distance to river tiles; soil moisture is not simulated"},
		"population": {"label": "POPULATION", "legend": [["grass", "1"], ["canopy", "2-3"], ["herbivore", "4-7"], ["light", "8+"]],
			"note": "living animals per %dx%d-tile block" % [POP_BUCKET, POP_BUCKET]},
		"territory": {"label": "TERRITORY", "legend": [["croc", "claimed"], ["alert", "contested (2+)"]],
			"note": "crocodile claims, %d px radius" % int(eco.eco_cfg.claim_radius)},
	}


func overlay_tier(name: String, x: int, y: int) -> int:
	var i = y * w + x
	match name:
		"water":
			var d = water_dist[i]
			if d == 0:
				return 0 if base[i] == TerrainQuery.DEEP else 1
			return 2 if d <= 2 else (3 if d <= 8 else 4)
		"territory":
			var n = territory_n[i]
			return -1 if n == 0 else (0 if n == 1 else 1)
	return -1


# ---------------------------------------------------------------- history
func history(id: int) -> Array:
	return hist.get(id, [])


func chronicle() -> Array:
	return chron


func _name(id: int) -> String:
	if id <= 0:
		return "unknown"
	return "%s #%d" % [species_label(String(sp_of.get(id, "animal"))), id]


func _on_event(e: Dictionary, live: bool) -> void:
	var k = String(e.get("kind", ""))
	if k == "activity" or k == "run_start" or k == "player_arrived":
		return
	if k == "spawn":
		var id = int(e["id"])
		sp_of[id] = String(e.get("sp", sp_of.get(id, "")))
		origin[id] = {"t": float(e["t"])}
		if e.has("gate"):
			origin[id]["gate"] = String(e["gate"])
	var d = describe(e)
	if d.is_empty():
		return
	var rec = {"t": float(e["t"]), "text": d["text"], "kind": k, "ids": d["ids"], "ev": int(e.get("ev", 0))}
	# archive the final state of an animal at the moment it dies or leaves
	if live and (k == "kill" or k == "depart"):
		var id = int(e["id"])
		var a = _find_live(id)
		var info: Dictionary = _info_of(a) if a else {"id": id, "species": species_label(String(sp_of.get(id, ""))), "sp": String(sp_of.get(id, "")), "rows": []}
		info["alive"] = false
		info["status"] = "dead" if k == "kill" else "departed"
		info["end_t"] = float(e["t"])
		info["end_text"] = d["text"]
		info["rows"] = info["rows"].filter(func(r): return r[0] in ["Location", "Group", "Origin", "Lineage"])
		archive[id] = info
	for id in d["ids"]:
		if not hist.has(id):
			hist[id] = []
		hist[id].append(rec)
		if hist[id].size() > HIST_CAP:
			hist[id].pop_front()
	if d["significant"]:
		chron.append(rec)
		if chron.size() > CHRON_CAP:
			chron.pop_front()
	if live:
		event_committed.emit({"t": rec["t"], "kind": k, "text": rec["text"], "ids": d["ids"], "significant": d["significant"]})


func _find_live(id: int):
	for a in eco.animals:
		if is_instance_valid(a) and a.entity_id == id:
			return a
	return null


## Plain-language text for a committed event and the entity IDs it involves.
func describe(e: Dictionary) -> Dictionary:
	var k = String(e.get("kind", ""))
	var gi = func(key: String) -> int: return int(e.get(key, 0))
	var id = gi.call("id")
	var t = ""
	var ids: Array = []
	match k:
		"spawn":
			ids = [id]
			if e.has("gate"):
				t = "%s arrived via %s" % [_name(id), e["gate"]]
			else:
				t = "%s present at world founding" % _name(id)
		"kill":
			var by = gi.call("by")
			ids = [id] if by == 0 else [id, by]
			t = "%s died (%s)" % [_name(id), String(e.get("how", "unknown"))]
			if by:
				t += ", killed by %s" % _name(by)
		"depart":
			ids = [id]
			t = "%s left the area via %s" % [_name(id), e.get("gate", "an edge")]
		"growth":
			ids = [id]
			t = "%s grew from %s to %s" % [_name(id), e.get("from", "?"), e.get("to", "?")]
		"territory_claim":
			ids = [id]
			t = "%s claimed territory" % _name(id)
			if gi.call("prev_holder"):
				t += " from %s" % _name(gi.call("prev_holder"))
				ids.append(gi.call("prev_holder"))
		"territory_lost":
			ids = [id]
			t = "%s lost its territory (%s)" % [_name(id), e.get("why", "")]
		"contest":
			ids = [id, gi.call("vs")]
			t = "%s challenged %s (%s)" % [_name(id), _name(gi.call("vs")), e.get("why", "")]
		"migration_start":
			ids = [id]
			t = "%s began to leave (%s)" % [_name(id), String(e.get("why", "")).replace("_", " ")]
		"injured":
			ids = [id]
			t = "%s was seriously injured" % _name(id)
		"relocate":
			ids = [id]
			t = "%s moved its home range" % _name(id)
		"group_change":
			ids = [id]
			t = "%s moved from group #%d to #%d" % [_name(id), gi.call("from"), gi.call("to")]
		"hunt_started":
			ids = [id, gi.call("target")]
			t = "%s started hunting %s" % [_name(id), _name(gi.call("target"))]
		"hunt_failed":
			ids = [id]
			t = "%s gave up a hunt" % _name(id)
		"attack_hit":
			ids = [gi.call("by"), gi.call("target")]
			t = "%s hit %s (%s)" % [_name(gi.call("by")), _name(gi.call("target")), e.get("kind", "")]
		"grapple":
			ids = [gi.call("holder"), gi.call("victim")]
			t = "%s seized %s" % [_name(gi.call("holder")), _name(gi.call("victim"))]
		"grapple_end":
			ids = [gi.call("holder"), gi.call("victim")]
			t = "%s released %s" % [_name(gi.call("holder")), _name(gi.call("victim"))]
		"portion_eaten":
			ids = [gi.call("eater")]
			t = "%s fed on a carcass" % _name(gi.call("eater"))
		"drink_completed":
			ids = [id]
			t = "%s drank" % _name(id)
		"drink_interrupted":
			ids = [id]
			t = "%s stopped drinking" % _name(id)
		"alarm":
			ids = [gi.call("from")]
			t = "%s raised an alarm at %s" % [_name(gi.call("from")), _name(gi.call("threat"))]
		"yield":
			ids = [id, gi.call("vs")]
			t = "%s yielded to %s" % [_name(id), _name(gi.call("vs"))]
		"lunge":
			ids = [id]
			t = "%s lunged" % _name(id)
		"bite":
			ids = [id]
			t = "%s bit%s" % [_name(id), "" if e.get("hit", false) else " and missed"]
		"leader_elected":
			if gi.call("leader"):
				ids = [gi.call("leader")]
				t = "%s now leads group #%d" % [_name(gi.call("leader")), gi.call("group")]
		"corpse_claim", "corpse_release", "portion_decay", "corpse_removed", "drink_started", "arrival_reserved", \
				"arrival_cancelled", "migration_deferred", "investigate", "evidence_noticed":
			return {}
		_:
			if id:
				ids = [id]
				t = "%s: %s" % [_name(id), k.replace("_", " ")]
	if t == "":
		return {}
	ids = ids.filter(func(x): return int(x) > 0)
	return {"text": t, "ids": ids, "significant": k in SIGNIFICANT}
