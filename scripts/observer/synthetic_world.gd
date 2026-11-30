class_name SyntheticWorld
extends ObsWorld
## SYNTHETIC DATA FIXTURE (visual spec, "Show a changing landscape" and "Stress").
## Not the ecosystem simulation. A seeded 256x256 multi-biome field with simple,
## documented cause rules, used to validate renderer transitions (drought: water
## drops below the wet threshold, vegetation tiers fall, glyphs change) and to
## stress the renderer with 2,000 moving entities. Its animals have no needs, AI,
## births or deaths; they only random-walk inside a habitat mask. Nothing here is
## shown as live-world data: the UI labels it SYNTHETIC FIXTURE everywhere.
##
## Cause rules (all per fixture tick, dt = 0.1 s):
##   rain      -> follows rain_target with a 20 s time constant (the only control)
##   level L   -> follows rain^1.5 with a 30 s time constant
##   depth     = channel_depth * L;  >= 0.5 deep, >= 0.18 shallow, else exposed bank
##   moisture  = 0.95 * base_moisture * rain + 0.45 * proximity to a currently wet channel
##   biomass   -> relaxes toward smoothstep(0.15, 0.85, moisture) (grow 0.02/s, decline 0.04/s)
##   class     = rock above 0.78 elevation, else from biomass tier (+ moisture for jungle,
##               desert, reeds); tiers use hysteresis so they never flicker.

const DT := 0.1
const WET := 0.18
const DEEP_T := 0.5
const ROWS_PER_TICK := 8
const V_TIERS := [0.15, 0.40, 0.70]
const V_HYST := 0.04
const LAKE := 0.28
const DROUGHT_RAIN := 0.45
const ROCK_E := 0.78
const SPECIES := ["gazelle", "zebra", "warthog", "lion", "hyena", "vulture", "croc", "fish", "catfish", "hippo", "heron", "frog", "turtle", "monitor"]
const SHARE := [0.17, 0.14, 0.08, 0.03, 0.04, 0.04, 0.05, 0.18, 0.05, 0.04, 0.05, 0.05, 0.04, 0.04]
const NAMES := {"gazelle": "Gazelle", "zebra": "Zebra", "warthog": "Warthog", "lion": "Lion", "hyena": "Hyena", "vulture": "Vulture",
	"croc": "Crocodile", "fish": "Fish", "catfish": "Catfish", "hippo": "Hippo", "heron": "Heron", "frog": "Frog", "turtle": "Turtle", "monitor": "Monitor lizard"}

var rng := RandomNumberGenerator.new()
var elev := PackedFloat32Array()
var m_base := PackedFloat32Array()
var depth_base := PackedFloat32Array()   # 0 = never water
var near_dist := PackedFloat32Array()    # tiles to nearest channel tile
var near_depth := PackedFloat32Array()   # that channel's base depth
var moisture := PackedFloat32Array()
var biomass := PackedFloat32Array()
var v_tier := PackedByteArray()
var rain: float = 1.0
var rain_target: float = 1.0
var level: float = 1.0
var ticks: int = 0
var _row: int = 0
var _last_wet: int = -1
var wet_count: int = 0
var stranded := PackedByteArray()
var _events: Array = []
var _sp_index := PackedInt32Array()
var _settle: bool = false


func _init(p_seed: String = "8472", p_w: int = 256, p_h: int = 256, n_entities: int = 2000) -> void:
	synthetic = true
	title = "SYNTHETIC FIXTURE"
	seed_text = p_seed
	rng.seed = hash(["fixture", p_seed])
	_alloc(p_w, p_h)
	_generate()
	# settle the fields at full rain before anything is shown
	_settle = true
	for i in (h / ROWS_PER_TICK + 1) * 2:
		_terrain_slice()
	_settle = false
	_spawn(n_entities)
	snapshot()
	_log("Synthetic fixture created: %dx%d tiles, %d entities, rainfall 100%%" % [w, h, n_entities], [])


func _generate() -> void:
	var n1 = FastNoiseLite.new()
	n1.seed = rng.randi()
	n1.frequency = 0.012
	n1.fractal_octaves = 4
	var n2 = FastNoiseLite.new()
	n2.seed = rng.randi()
	n2.frequency = 0.008
	n2.fractal_octaves = 3
	var N = w * h
	for arr in [elev, m_base, depth_base, near_dist, near_depth, moisture, biomass]:
		arr.resize(N)
		arr.fill(0.0)
	v_tier.resize(N)
	v_tier.fill(255)
	for y in h:
		for x in w:
			var e = 0.5 + 0.55 * n1.get_noise_2d(x, y) + 0.22 * (1.0 - float(y) / h) * (float(x) / w)
			elev[y * w + x] = clampf(e, 0.0, 1.0)
			m_base[y * w + x] = clampf(0.5 + 0.8 * n2.get_noise_2d(x + 999, y), 0.0, 1.0)
	# lakes in depressions
	for i in N:
		if elev[i] < LAKE:
			depth_base[i] = clampf((LAKE - elev[i]) * 5.0 + 0.3, 0.0, 0.9)
	# rivers: steepest descent from high sources until water or the edge
	var sources = []
	for k in 400:
		var x = rng.randi_range(8, w - 9)
		var y = rng.randi_range(8, h - 9)
		if elev[y * w + x] > 0.6 and elev[y * w + x] < ROCK_E:
			sources.append(Vector2i(x, y))
		if sources.size() >= 10:
			break
	for s in sources:
		var p: Vector2i = s
		var steps = 0
		while steps < 900:
			steps += 1
			var i = p.y * w + p.x
			var prog = minf(1.0, steps / 140.0)
			depth_base[i] = maxf(depth_base[i], 0.35 + 0.45 * prog)
			if prog > 0.4:
				for d in [Vector2i(1, 0), Vector2i(0, 1)]:
					var q = p + d
					if in_world(q.x, q.y):
						depth_base[q.y * w + q.x] = maxf(depth_base[q.y * w + q.x], 0.3 + 0.3 * prog)
			if p.x <= 0 or p.y <= 0 or p.x >= w - 1 or p.y >= h - 1:
				break
			if elev[i] < LAKE and steps > 3:
				break
			var best = p
			var be = INF
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var q = p + Vector2i(dx, dy)
					if not in_world(q.x, q.y) or (depth_base[q.y * w + q.x] > 0.0 and elev[q.y * w + q.x] >= LAKE):
						continue
					var qe = elev[q.y * w + q.x] + rng.randf() * 0.004
					if qe < be:
						be = qe
						best = q
			if best == p:
				break
			# carve: never climb, so channels follow drainage
			elev[best.y * w + best.x] = minf(elev[best.y * w + best.x], elev[i])
			p = best
	# nearest channel (multi-source BFS, once)
	near_dist.fill(1e9)
	var q := PackedInt32Array()
	for i in N:
		if depth_base[i] > 0.0:
			near_dist[i] = 0.0
			near_depth[i] = depth_base[i]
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
			if in_world(nx, ny) and near_dist[ny * w + nx] > near_dist[i] + 1.0:
				near_dist[ny * w + nx] = near_dist[i] + 1.0
				near_depth[ny * w + nx] = near_depth[i]
				q.append(ny * w + nx)


func _spawn(n: int) -> void:
	var r = RandomNumberGenerator.new()
	r.seed = hash(["fixture_entities", seed_text])
	var cum = []
	var acc = 0.0
	for s in SHARE:
		acc += s
		cum.append(acc)
	for k in n:
		var u = r.randf() * acc
		var si = 0
		while si < cum.size() - 1 and u > cum[si]:
			si += 1
		var sp: String = SPECIES[si]
		var placed = false
		for attempt in 400:
			var x = r.randi_range(0, w - 1)
			var y = r.randi_range(0, h - 1)
			if _habitat_ok(sp, tile(x, y)):
				e_id.append(k + 1)
				e_key.append(sp)
				e_sp.append(sp)
				e_tx.append(x)
				e_ty.append(y)
				e_flags.append(F_MIRROR if r.randf() < 0.5 else 0)
				_sp_index.append(si)
				stranded.append(0)
				placed = true
				break
		if not placed:
			pass


func _habitat_ok(sp: String, t: int) -> bool:
	match sp:
		"fish", "catfish":
			return t == T.SHALLOW or t == T.DEEP
		"croc", "hippo", "turtle":
			return t == T.SHALLOW or t == T.DEEP or t == T.BANK or t == T.REEDS
		"heron":
			return t == T.SHALLOW or t == T.REEDS or t == T.BANK
		"frog":
			return t == T.REEDS or t == T.SHALLOW or t == T.BANK
		"vulture":
			return t != T.NONE
		_:
			return t != T.NONE and t != T.SHALLOW and t != T.DEEP and t != T.ROCK


# ---------------------------------------------------------------- time
func sim_time() -> float:
	return ticks * DT


func tick_count() -> int:
	return ticks


func ticks_per_second() -> int:
	return 10


func set_rain(v: float) -> void:
	rain_target = clampf(v, 0.0, 1.2)
	_log("Fixture control: rainfall target set to %d%%" % int(round(rain_target * 100.0)), [])


func advance(n: int) -> void:
	for k in n:
		ticks += 1
		rain += (rain_target - rain) * DT / 20.0
		level += (pow(rain, 1.5) - level) * DT / 30.0
		_terrain_slice()
		_move_entities()
		if ticks % 50 == 0:
			_count_water()


func _count_water() -> void:
	var c = 0
	for t in terrain:
		if t == T.SHALLOW or t == T.DEEP:
			c += 1
	wet_count = c
	if _last_wet >= 0 and absi(c - _last_wet) * 20 >= maxi(1, _last_wet):
		_log("Water tiles %d -> %d (rainfall %d%%)" % [_last_wet, c, int(round(rain * 100.0))], [])
		_last_wet = c
	elif _last_wet < 0:
		_last_wet = c


func _terrain_slice() -> void:
	var y0 = _row
	var y1 = mini(h, _row + ROWS_PER_TICK)
	_row = 0 if y1 >= h else y1
	for y in range(y0, y1):
		for x in w:
			var i = y * w + x
			var db = depth_base[i]
			var t: int
			if db > 0.0:
				var d = db * level
				t = T.DEEP if d >= DEEP_T else (T.SHALLOW if d >= WET else T.BANK)
			else:
				t = T.GROUND
			var wet_near = clampf((near_depth[i] * level - 0.05) / 0.2, 0.0, 1.0)
			var prox = maxf(0.0, 1.0 - near_dist[i] / 10.0) * wet_near
			var m = clampf(0.95 * m_base[i] * rain + 0.45 * prox, 0.0, 1.0)
			moisture[i] = m
			var cap = smoothstep(0.15, 0.85, m)
			var v = biomass[i]
			v = cap if _settle else v + (cap - v) * (0.02 if cap > v else 0.04) * DT * float(h / ROWS_PER_TICK)
			biomass[i] = v
			var nt = ObsWorld.tier_with_hysteresis(v, V_TIERS, v_tier[i], V_HYST)
			v_tier[i] = nt
			if t == T.GROUND:
				if elev[i] > ROCK_E:
					t = T.ROCK
				elif near_dist[i] <= 1.0 and m > 0.8 and nt >= 1:
					t = T.REEDS
				else:
					match nt:
						0:
							t = (T.SAND if (hash([x, y]) & 3) == 0 else T.DRY) if m < 0.22 else T.GROUND
						1:
							t = T.GRASS_SPARSE
						2:
							t = T.PLANT
						_:
							t = T.JUNGLE if m > 0.78 else T.WOOD
			set_tile(x, y, t)


const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _move_entities() -> void:
	for i in e_id.size():
		var sp: String = e_sp[i]
		var here = tile(e_tx[i], e_ty[i])
		var ok_here = _habitat_ok(sp, here)
		if ok_here and rng.randf() > 0.3:
			stranded[i] = 0
			continue
		var d: Vector2i = DIRS[rng.randi() & 3]
		var nx = e_tx[i] + d.x
		var ny = e_ty[i] + d.y
		if in_world(nx, ny) and _habitat_ok(sp, tile(nx, ny)):
			e_tx[i] = nx
			e_ty[i] = ny
			if d.x != 0:
				e_flags[i] = (e_flags[i] & ~F_MIRROR) | (F_MIRROR if d.x < 0 else 0)
			stranded[i] = 0
		elif not ok_here:
			stranded[i] = 1


func refresh_terrain() -> int:
	return 0


func snapshot() -> void:
	for i in e_id.size():
		var f = e_flags[i] & F_MIRROR
		var t = tile(e_tx[i], e_ty[i])
		if t == T.SHALLOW or t == T.DEEP:
			f |= F_WATER
		e_flags[i] = f
	snapshot_tick = ticks


func species_keys() -> Array:
	return SPECIES.duplicate()


func species_label(sp: String) -> String:
	return NAMES.get(sp, sp)


func entity_alive(id: int) -> bool:
	return e_id.find(id) >= 0


func entity_info(id: int) -> Dictionary:
	var i = e_id.find(id)
	if i < 0:
		return {}
	var x = e_tx[i]
	var y = e_ty[i]
	var rows = [["Location", "%d, %d  %s" % [x, y, T_NAME[tile(x, y)]]],
		["Habitat", "outside its mask (stranded)" if stranded[i] else "inside its mask"],
		["Data", "synthetic: no needs, health, AI or history"]]
	return {"id": id, "species": species_label(e_sp[i]), "sp": e_sp[i], "key": e_key[i], "alive": true, "status": "synthetic",
		"stage": "", "role": "", "tx": x, "ty": y, "rows": rows}


func tile_info(x: int, y: int) -> Dictionary:
	if not in_world(x, y):
		return {}
	var i = y * w + x
	var rows = [["Shown as", T_NAME[tile(x, y)]], ["Elevation", "%.2f" % elev[i]],
		["Water depth", "%.2f (wet >= %.2f)" % [depth_base[i] * level, WET] if depth_base[i] > 0.0 else "no channel"],
		["Moisture", "%.2f" % moisture[i]], ["Biomass", "%.2f (tier %d)" % [biomass[i], v_tier[i]]],
		["Rainfall", "%d%% (target %d%%)" % [int(round(rain * 100.0)), int(round(rain_target * 100.0))]],
		["Water level", "%d%%" % int(round(level * 100.0))]]
	return {"x": x, "y": y, "title": "TILE %d, %d" % [x, y], "rows": rows}


func overlays() -> Dictionary:
	return {
		"moisture": {"label": "MOISTURE", "legend": [["dry", "0-0.2"], ["grass", "0.2-0.4"], ["forest", "0.4-0.6"], ["shallows", "0.6-0.8"], ["deep", "0.8-1"]],
			"note": "fixture moisture, normalized 0-1"},
		"population": {"label": "POPULATION", "legend": [["grass", "1"], ["canopy", "2-3"], ["herbivore", "4-7"], ["light", "8+"]],
			"note": "synthetic entities per 8x8-tile block"},
	}


func overlay_tier(name: String, x: int, y: int) -> int:
	if name == "moisture":
		return clampi(int(moisture[y * w + x] * 5.0), 0, 4)
	return -1


func history(_id: int) -> Array:
	return []


func chronicle() -> Array:
	return _events


func _log(text: String, ids: Array) -> void:
	var rec = {"t": sim_time(), "text": text, "kind": "fixture", "ids": ids}
	_events.append(rec)
	if _events.size() > 200:
		_events.pop_front()
	event_committed.emit({"t": rec["t"], "kind": "fixture", "text": text, "ids": ids, "significant": true})


func count_class(t: int) -> int:
	var c = 0
	for v in terrain:
		if v == t:
			c += 1
	return c
