class_name NatureLand
extends RefCounted
## Natural History Sandbox: the authoritative landscape. Generates elevation, climate,
## drainage, rivers, lakes, biomes and named regions from a seed, then advances the
## living environment: seasons, yearly rainfall anomalies, regional weather, river
## discharge, lake levels, soil moisture, grass, trees and fire.
##
## Causes, not outcomes: nothing here schedules a drought or a flood. Rainfall comes
## from a seasonal cycle times a random yearly anomaly times regional weather noise;
## rivers, lakes, soil and plants respond through the rules below, and the renderer
## only reads the result (`cls`).

enum B { LAKE, RIVER, WETLAND, DESERT, SAVANNA, WOODLAND, JUNGLE, HIGHLAND, MOUNTAIN }
const BIOME_NAME := ["Lake", "River", "Wetland", "Desert", "Savanna", "Woodland", "Jungle", "Highlands", "Mountains"]
const REGION_NOUN := ["Lake", "River", "Marsh", "Desert", "Plains", "Woods", "Forest", "Highlands", "Peaks"]
const SEASONS := ["Long rains", "Early dry", "Dry season", "Short rains"]
const WB := 16                       # weather block size, tiles
const D8 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const QLEVELS := 16384

# display classes (ObsWorld.T values, duplicated here so the land has no renderer dependency)
const C_GROUND := 1
const C_SPARSE := 2
const C_PLANT := 3
const C_DRY := 4
const C_SAND := 5
const C_ROCK := 6
const C_WOOD := 7
const C_JUNGLE := 8
const C_REEDS := 9
const C_SHALLOW := 10
const C_DEEP := 11
const C_BANK := 12
const C_BURNT := 13

var cfg: NatureConfig
var seed_text: String = "0"
var W: int = 0
var H: int = 0
var N: int = 0

# ---- static geography (generation)
var elev := PackedFloat32Array()
var fill := PackedFloat32Array()
var down := PackedInt32Array()        # downstream tile, -1 = leaves the map
var order := PackedInt32Array()       # downstream-first (reverse it for upstream-first)
var temp := PackedFloat32Array()      # mean temperature, C
var rain0 := PackedFloat32Array()     # mean annual rainfall, normalised 0..1
var acc0 := PackedFloat32Array()      # mean flow accumulation (tiles x mean rain)
var biome := PackedByteArray()
var region := PackedInt32Array()
var regions: Array = []               # {id, name, biome, n, cx, cy}
var lake := PackedInt32Array()        # lake id or -1
var lakes: Array = []                 # see _build_lakes
var chan := PackedInt32Array()        # channel index or -1
var chan_tile := PackedInt32Array()
var chan_down := PackedInt32Array()   # downstream channel or -1
var chan_lake := PackedInt32Array()   # lake the channel drains into, or -1
var chan_local := PackedFloat32Array()
var chan_blk := PackedInt32Array()
var chan_class := PackedByteArray()   # 0 stream (seasonal), 1 river, 2 great river
var chan_river := PackedInt32Array()  # named river id or -1
var rivers: Array = []                # {id, name, mouth_chan, length}
var graph := PackedInt32Array()       # channel c >= 0, lake l as -(l + 1); upstream first
var wet_src := PackedInt32Array()     # channel feeding this tile's water, -1 = none
var wet_need := PackedFloat32Array()  # discharge ratio that wets it
var wet_deep := PackedFloat32Array()  # ratio that makes it deep
var wet_tiles := PackedInt32Array()   # every tile with wet_src >= 0
var bed := PackedByteArray()          # 1 = river bed / lake bed (shows as exposed bank when dry)
var near_w := PackedInt32Array()      # nearest water-capable tile
var near_d := PackedByteArray()       # distance to it (tiles, capped 255)

# ---- dynamic state
var tick: int = 0
var day: int = 0
var water := PackedByteArray()        # 0 dry, 1 shallow, 2 deep
var moist := PackedFloat32Array()     # soil moisture 0..1
var grass := PackedFloat32Array()     # grass biomass 0..1
var tree := PackedFloat32Array()      # tree cover 0..1
var burn := PackedFloat32Array()      # day the tile last burned (-1e9 = never)
var cls := PackedByteArray()          # display class (hysteresis applied)
var changed := PackedInt32Array()     # tiles whose cls changed since the adapter last drained
var chan_q := PackedFloat32Array()    # current discharge
var chan_r := PackedFloat32Array()    # current discharge / mean discharge
var BW: int = 0
var BH: int = 0
var weather := PackedFloat32Array()   # today's regional rain multiplier per weather block
var blk_fast := PackedFloat32Array()  # quickflow memory per block (x normal)
var blk_slow := PackedFloat32Array()  # baseflow memory per block (x normal)
var blk_60 := PackedFloat32Array()    # 60-day mean rain ratio per block
var year_anom: float = 1.0
var next_anom: float = 1.0
var rain_today: float = 1.0           # global factor today (season x anomaly)
## DEVELOPER TEST FIXTURE ONLY (research interventions, spec 8.1): per weather block
## precipitation multiplier. Empty = no intervention. Never set by the game.
var rain_mod := PackedFloat32Array()
var fires: Dictionary = {}            # burning tile -> ticks left
var fire_queue := PackedInt32Array()
var region_drought := PackedByteArray()
var wet8 := PackedInt32Array()        # wet tiles per 8x8 block (animal water search)
var W8: int = 0
var H8: int = 0
var _veg_cursor: int = 0
var _water_cursor: int = 0
var _wet_pending: bool = false
var rng_clim := RandomNumberGenerator.new()
var rng_fire := RandomNumberGenerator.new()
var noise_weather := FastNoiseLite.new()
var events: Array = []                # pending {kind, text, ...}; drained by the simulation
var gen_ms: Dictionary = {}
var mountain_e: float = 0.8
var highland_e: float = 0.7
var thr := PackedFloat32Array()       # per-tile seeded display threshold 0..1
var suit := PackedFloat32Array()      # per-tile tree suitability (soil patchiness)


func _init(p_cfg: NatureConfig, p_seed: String) -> void:
	cfg = p_cfg
	seed_text = p_seed
	W = cfg.world_w
	H = cfg.world_h
	N = W * H


func idx(x: int, y: int) -> int:
	return y * W + x


func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < H


func rng(label: String) -> RandomNumberGenerator:
	return WorldSeed.rng(seed_text, cfg.generation_version, "nature_" + label)


# =====================================================================================
# generation
# =====================================================================================
func generate() -> void:
	var t0 = Time.get_ticks_usec()
	_gen_elevation()
	_mark("elevation", t0)
	_gen_drainage()
	_mark("drainage", t0)
	_gen_climate()
	_mark("climate", t0)
	_gen_accumulation()
	_build_lakes()
	_build_channels()
	_build_wet_map()
	_mark("hydrology", t0)
	_gen_biomes()
	_build_regions()
	_name_rivers()
	_mark("biomes", t0)
	_init_dynamic()
	_mark("dynamic", t0)


func _mark(k: String, t0: int) -> void:
	gen_ms[k] = (Time.get_ticks_usec() - t0) / 1000.0


func _noise(r: RandomNumberGenerator, freq: float, oct: int, type: int = FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> FastNoiseLite:
	var n = FastNoiseLite.new()
	n.seed = r.randi()
	n.noise_type = type
	n.frequency = freq
	n.fractal_octaves = oct
	return n


func _gen_elevation() -> void:
	var r = rng("elev")
	# features keep their size in tiles; bigger worlds simply hold more of them
	var base = _noise(r, 0.0075, 5)
	var ridge = _noise(r, 0.010, 4)
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var mmask = _noise(r, 0.0045, 2)
	var warp = _noise(r, 0.012, 2)
	var dent = _noise(r, 0.006, 2)
	# gentle tilt so the main drainage leaves through one side of the map
	var ang = r.randf() * TAU
	var tilt = Vector2(cos(ang), sin(ang))
	elev.resize(N)
	var lo = INF
	var hi = -INF
	for y in H:
		for x in W:
			var wx = x + 18.0 * warp.get_noise_2d(x, y)
			var wy = y + 18.0 * warp.get_noise_2d(x + 500.0, y - 300.0)
			var e = 0.5 + 0.32 * base.get_noise_2d(wx, wy)
			var rg = clampf(ridge.get_noise_2d(wx, wy) * 0.5 + 0.5, 0.0, 1.0)
			var mm = smoothstep(-0.05, 0.4, mmask.get_noise_2d(wx, wy))
			e += 0.55 * rg * rg * rg * mm
			e -= 0.07 * smoothstep(0.25, 0.6, dent.get_noise_2d(wx, wy))       # basins that can hold lakes
			var p = Vector2(float(x) / W - 0.5, float(y) / H - 0.5)
			e += 0.22 * p.dot(tilt)
			elev[y * W + x] = e
			lo = minf(lo, e)
			hi = maxf(hi, e)
	var span = maxf(0.0001, hi - lo)
	for i in N:
		elev[i] = (elev[i] - lo) / span
	var sorted = elev.duplicate()
	sorted.sort()
	mountain_e = sorted[int(N * (1.0 - cfg.mountain_share))]
	highland_e = sorted[int(N * (1.0 - cfg.highland_share))]
	# stable per-tile display thresholds: density reads as the share of tiles showing a plant
	var hr = rng("tile_thr")
	thr.resize(N)
	for i in N:
		thr[i] = hr.randf()
	var pn = _noise(r, 0.03, 3)
	suit.resize(N)
	for y in H:
		for x in W:
			suit[y * W + x] = clampf(1.0 + 0.55 * pn.get_noise_2d(x, y), 0.3, 1.6)


## Priority-flood from the map edge with a bucket queue (quantised elevation).
## Fills depressions (lakes), gives every tile a downstream neighbour, and records the
## pop order (downstream first). Flats drain breadth-first toward their spill point.
func _gen_drainage() -> void:
	fill.resize(N)
	down.resize(N)
	down.fill(-1)
	order.resize(N)
	var seen := PackedByteArray()
	seen.resize(N)
	var head := PackedInt32Array()
	var tail := PackedInt32Array()
	head.resize(QLEVELS)
	head.fill(-1)
	tail.resize(QLEVELS)
	tail.fill(-1)
	var nxt := PackedInt32Array()
	nxt.resize(N)
	nxt.fill(-1)
	var lvl := PackedInt32Array()
	lvl.resize(N)
	var cur = QLEVELS
	for y in H:
		for x in W:
			if x == 0 or y == 0 or x == W - 1 or y == H - 1:
				var i = y * W + x
				var q = mini(QLEVELS - 1, int(elev[i] * (QLEVELS - 1)))
				lvl[i] = q
				fill[i] = elev[i]
				seen[i] = 1
				if tail[q] < 0:
					head[q] = i
				else:
					nxt[tail[q]] = i
				tail[q] = i
				cur = mini(cur, q)
	var n_out = 0
	var dx := PackedInt32Array([1, -1, 0, 0, 1, -1, 1, -1])
	var dy := PackedInt32Array([0, 0, 1, -1, 1, 1, -1, -1])
	while cur < QLEVELS:
		var i = head[cur]
		if i < 0:
			cur += 1
			continue
		head[cur] = nxt[i]
		if head[cur] < 0:
			tail[cur] = -1
		order[n_out] = i
		n_out += 1
		var x = i % W
		var y = i / W
		var fi = fill[i]
		for k in 8:
			var nx = x + dx[k]
			var ny = y + dy[k]
			if nx < 0 or ny < 0 or nx >= W or ny >= H:
				continue
			var j = ny * W + nx
			if seen[j]:
				continue
			seen[j] = 1
			down[j] = i
			var fj = maxf(elev[j], fi)
			fill[j] = fj
			var q = maxi(cur, mini(QLEVELS - 1, int(fj * (QLEVELS - 1))))
			lvl[j] = q
			nxt[j] = -1
			if tail[q] < 0:
				head[q] = j
			else:
				nxt[tail[q]] = j
			tail[q] = j


func _gen_climate() -> void:
	var r = rng("climate")
	var rn = _noise(r, 0.006, 3)
	var tn = _noise(r, 0.01, 2)
	# prevailing moist wind from one side; it rains out over rising ground (rain shadow)
	var side = r.randi() % 4
	var wind = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)][side]
	rain0.resize(N)
	temp.resize(N)
	var oro := PackedFloat32Array()
	oro.resize(N)
	var lines = H if side < 2 else W
	var steps = W if side < 2 else H
	for l in lines:
		var carry = 1.0
		var prev_e = -1.0
		for s in steps:
			var x: int
			var y: int
			match side:
				0: x = s; y = l
				1: x = W - 1 - s; y = l
				2: x = l; y = s
				_: x = l; y = H - 1 - s
			var i = y * W + x
			var e = elev[i]
			if prev_e < 0.0:
				prev_e = e
			var up = maxf(0.0, e - prev_e) * 60.0
			var p = carry * (0.010 + 0.06 * up)
			oro[i] = p
			carry = clampf(carry - p * 0.55 + 0.0035, 0.05, 1.0)
			prev_e = e
	var mean_o = 0.0
	for i in N:
		mean_o += oro[i]
	mean_o /= N
	var lat_sign = 1.0 if r.randf() < 0.5 else -1.0
	for y in H:
		for x in W:
			var i = y * W + x
			var v = 0.62 * rn.get_noise_2d(x, y)
			var o = oro[i] / maxf(0.0001, mean_o)
			var p = Vector2(float(x) / W - 0.5, float(y) / H - 0.5)
			var g = -p.dot(wind)          # windward side wetter, far side drier
			rain0[i] = clampf(0.42 + v + 0.55 * g + 0.16 * (o - 1.0) + 0.1 * elev[i], 0.02, 1.0)
			var lat = (float(y) / H - 0.5) * lat_sign
			temp[i] = 29.0 - 17.0 * maxf(0.0, elev[i] - 0.35) - 5.0 * lat + 1.5 * tn.get_noise_2d(x, y)


func _gen_accumulation() -> void:
	acc0.resize(N)
	for i in N:
		acc0[i] = rain0[i] * 2.0
	for k in range(N - 1, -1, -1):
		var i = order[k]
		var d = down[i]
		if d >= 0:
			acc0[d] += acc0[i]


func _build_lakes() -> void:
	lake.resize(N)
	lake.fill(-1)
	lakes.clear()
	var cand := PackedByteArray()
	cand.resize(N)
	for i in N:
		cand[i] = 1 if fill[i] - elev[i] > cfg.lake_min_depth else 0
	var stack := PackedInt32Array()
	var lab := PackedInt32Array()
	lab.resize(N)
	lab.fill(-1)
	for s in N:
		if cand[s] == 0 or lab[s] >= 0:
			continue
		var tiles := PackedInt32Array()
		stack.resize(0)
		stack.append(s)
		lab[s] = -2
		var level = fill[s]
		while stack.size() > 0:
			var i = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			tiles.append(i)
			var x = i % W
			var y = i / W
			for d in D8:
				var nx = x + d.x
				var ny = y + d.y
				if inside(nx, ny):
					var j = ny * W + nx
					if cand[j] == 1 and lab[j] == -1 and absf(fill[j] - level) < 0.0005:
						lab[j] = -2
						stack.append(j)
		if tiles.size() < cfg.lake_min_area:
			continue
		var id = lakes.size()
		var maxd = 0.0
		var spill = -1
		var sx = 0.0
		var sy = 0.0
		for i in tiles:
			lake[i] = id
			lab[i] = id
			maxd = maxf(maxd, fill[i] - elev[i])
			sx += i % W
			sy += i / W
		# spill: the lake tile whose downstream leaves the lake (latest in drainage order)
		for i in tiles:
			var d = down[i]
			if d < 0 or lake[d] != id:
				if spill < 0 or acc0[i] > acc0[spill]:
					spill = i
		lakes.append({"id": id, "tiles": tiles, "level": level, "max_depth": maxd, "area": tiles.size(), "spill": spill,
			"f": 1.0, "base_in": acc0[spill] if spill >= 0 else 1.0, "local": 0.0, "out_chan": -1, "out_lake": -1,
			"cx": sx / tiles.size(), "cy": sy / tiles.size(), "name": "", "wet": tiles.size(), "blk": 0})


func _build_channels() -> void:
	chan.resize(N)
	chan.fill(-1)
	var thr = cfg.river_threshold
	var tiles := PackedInt32Array()
	# upstream-first order so a channel's index is known before its downstream neighbour links to it
	for k in range(N - 1, -1, -1):
		var i = order[k]
		if acc0[i] >= thr and lake[i] < 0:
			chan[i] = tiles.size()
			tiles.append(i)
	var n = tiles.size()
	chan_tile = tiles
	chan_down.resize(n)
	chan_lake.resize(n)
	chan_local.resize(n)
	chan_blk.resize(n)
	chan_class.resize(n)
	chan_river.resize(n)
	chan_river.fill(-1)
	chan_q.resize(n)
	chan_r.resize(n)
	chan_r.fill(1.0)
	BW = int(ceil(float(W) / WB))
	BH = int(ceil(float(H) / WB))
	for c in n:
		var i = tiles[c]
		chan_local[c] = acc0[i]
		var d = down[i]
		chan_down[c] = chan[d] if d >= 0 else -1
		chan_lake[c] = lake[d] if d >= 0 else -1
		chan_blk[c] = ((i / W) / WB) * BW + (i % W) / WB
		var a = acc0[i]
		chan_class[c] = 2 if a >= thr * cfg.huge_river_mult else (1 if a >= thr * cfg.big_river_mult else 0)
	for c in n:
		if chan_down[c] >= 0:
			chan_local[chan_down[c]] -= acc0[tiles[c]]
	for l in lakes:
		l["local"] = l["base_in"]
		l["blk"] = (int(l["cy"]) / WB) * BW + int(l["cx"]) / WB
		var s = int(l["spill"])
		if s >= 0 and down[s] >= 0:
			var d = down[s]
			l["out_chan"] = chan[d]
			l["out_lake"] = lake[d] if lake[d] != l["id"] else -1
			if chan[d] >= 0:
				chan_local[chan[d]] -= acc0[s]
	for c in n:
		var lid = chan_lake[c]
		if lid >= 0:
			lakes[lid]["local"] = float(lakes[lid]["local"]) - acc0[tiles[c]]
	for l in lakes:
		if l["out_lake"] >= 0:
			var o = lakes[l["out_lake"]]
			o["local"] = float(o["local"]) - float(l["base_in"])
	for c in n:
		chan_local[c] = maxf(0.0, chan_local[c])
	for l in lakes:
		l["local"] = maxf(0.0, float(l["local"]))
	# processing graph: upstream first; a lake is processed at its spill tile
	graph.resize(0)
	for k in range(N - 1, -1, -1):
		var i = order[k]
		if chan[i] >= 0:
			graph.append(chan[i])
		elif lake[i] >= 0 and int(lakes[lake[i]]["spill"]) == i:
			graph.append(-(lake[i] + 1))


## Which tiles a channel can wet, and at what discharge ratio. River width grows with
## mean discharge; low flat ground beside a river floods at high discharge.
func _build_wet_map() -> void:
	wet_src.resize(N)
	wet_src.fill(-1)
	wet_need.resize(N)
	wet_need.fill(INF)
	wet_deep.resize(N)
	wet_deep.fill(INF)
	bed.resize(N)
	bed.fill(0)
	var dist := PackedByteArray()
	dist.resize(N)
	dist.fill(255)
	var q := PackedInt32Array()
	# biggest channels claim first
	var cs = range(chan_tile.size())
	cs.sort_custom(func(a, b): return acc0[chan_tile[a]] > acc0[chan_tile[b]])
	for c in cs:
		var i = chan_tile[c]
		wet_src[i] = c
		dist[i] = 0
		bed[i] = 1
		match chan_class[c]:
			2:
				wet_need[i] = 0.05
				wet_deep[i] = 0.30
			1:
				wet_need[i] = 0.12
				wet_deep[i] = 0.9
			_:
				wet_need[i] = 0.62
		q.append(i)
	var head = 0
	while head < q.size():
		var i = q[head]
		head += 1
		var c = wet_src[i]
		var cl = chan_class[c]
		var d0 = dist[i]
		var maxd = 1 + cl + 1       # river half-width (cl) plus a floodplain fringe
		if d0 >= maxd:
			continue
		var x = i % W
		var y = i / W
		var ce = elev[chan_tile[c]]
		for k in 4:
			var d = D8[k]
			var nx = x + d.x
			var ny = y + d.y
			if not inside(nx, ny):
				continue
			var j = ny * W + nx
			if dist[j] <= d0 + 1 or lake[j] >= 0 or chan[j] >= 0:
				continue
			var nd = d0 + 1
			var need = INF
			var deep = INF
			if nd <= cl:
				need = 0.10 + 0.25 * nd if cl == 2 else 0.6
				deep = 0.65 if (cl == 2 and nd == 1) else INF
				bed[j] = 1
			elif elev[j] - ce < 0.012:
				need = 1.45 + 0.25 * (nd - cl - 1)      # floodplain: only at high water
			else:
				continue
			dist[j] = nd
			wet_src[j] = c
			wet_need[j] = need
			wet_deep[j] = deep
			q.append(j)
	wet_tiles = PackedInt32Array()
	for i in N:
		if wet_src[i] >= 0:
			wet_tiles.append(i)
	for l in lakes:
		for i in l["tiles"]:
			bed[i] = 1
	# nearest water-capable tile (multi-source BFS, D4), for moisture and animal search
	near_w.resize(N)
	near_w.fill(-1)
	near_d.resize(N)
	near_d.fill(255)
	q.resize(0)
	for i in N:
		if bed[i] == 1 or (wet_src[i] >= 0 and wet_need[i] < 2.0):
			near_w[i] = i
			near_d[i] = 0
			q.append(i)
	head = 0
	while head < q.size():
		var i = q[head]
		head += 1
		var nd = near_d[i] + 1
		if nd >= 255:
			continue
		var x = i % W
		var y = i / W
		for k in 4:
			var d = D8[k]
			var nx = x + d.x
			var ny = y + d.y
			if inside(nx, ny):
				var j = ny * W + nx
				if near_d[j] > nd:
					near_d[j] = nd
					near_w[j] = near_w[i]
					q.append(j)


func _gen_biomes() -> void:
	biome.resize(N)
	for i in N:
		var e = elev[i]
		var r = rain0[i]
		var b: int
		if lake[i] >= 0:
			b = B.LAKE
		elif chan[i] >= 0 and chan_class[chan[i]] >= 1:
			b = B.RIVER
		elif e >= mountain_e:
			b = B.MOUNTAIN
		elif e >= highland_e:
			b = B.HIGHLAND
		elif near_d[i] <= 2 and wet_src[i] >= 0 and r > 0.3:
			b = B.WETLAND
		elif r < 0.22:
			b = B.DESERT
		elif r < 0.46:
			b = B.SAVANNA
		elif r < 0.66 or temp[i] < 22.0:
			b = B.WOODLAND
		else:
			b = B.JUNGLE
		biome[i] = b
	# majority smoothing so regions are contiguous, not speckled
	var tmp := biome.duplicate()
	for pass_i in 2:
		for y in range(1, H - 1):
			for x in range(1, W - 1):
				var i = y * W + x
				var b0 = biome[i]
				if b0 == B.LAKE or b0 == B.RIVER:
					continue
				var cnt := PackedInt32Array()
				cnt.resize(9)
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						cnt[biome[i + dy * W + dx]] += 1
				var best = b0
				for b in 9:
					if b != B.LAKE and b != B.RIVER and cnt[b] > cnt[best]:
						best = b
				tmp[i] = best if cnt[best] >= 5 else b0
		biome = tmp.duplicate()


## Named regions: connected areas of one biome (rivers excluded) above a minimum size.
## Every other tile joins the nearest named region, so names cover the whole map.
func _build_regions() -> void:
	var r = rng("names")
	var used = {}
	var comp := PackedInt32Array()
	comp.resize(N)
	comp.fill(-1)
	region.resize(N)
	region.fill(-1)
	regions.clear()
	var stack := PackedInt32Array()
	var min_n = maxi(80, N / 400)
	var n_comp = 0
	for s in N:
		if comp[s] >= 0:
			continue
		var b = biome[s]
		var tiles := PackedInt32Array()
		stack.resize(0)
		stack.append(s)
		comp[s] = n_comp
		while stack.size() > 0:
			var i = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			tiles.append(i)
			var x = i % W
			var y = i / W
			for k in 4:
				var d = D8[k]
				var nx = x + d.x
				var ny = y + d.y
				if inside(nx, ny):
					var j = ny * W + nx
					if comp[j] < 0 and biome[j] == b:
						comp[j] = n_comp
						stack.append(j)
		n_comp += 1
		if tiles.size() >= min_n and b != B.RIVER:
			var rid = regions.size()
			for i in tiles:
				region[i] = rid
			regions.append({"id": rid, "biome": b, "name": "", "n": 0, "cx": 0.0, "cy": 0.0})
	if regions.is_empty():
		regions.append({"id": 0, "biome": B.SAVANNA, "name": "", "n": 0, "cx": 0.0, "cy": 0.0})
		region.fill(0)
	# nearest named region for everything else (multi-source BFS)
	var q := PackedInt32Array()
	for i in N:
		if region[i] >= 0:
			q.append(i)
	var head = 0
	while head < q.size():
		var i = q[head]
		head += 1
		var x = i % W
		var y = i / W
		for k in 4:
			var d = D8[k]
			var nx = x + d.x
			var ny = y + d.y
			if inside(nx, ny):
				var j = ny * W + nx
				if region[j] < 0:
					region[j] = region[i]
					q.append(j)
	for i in N:
		var rg = regions[region[i]]
		rg["n"] += 1
		rg["cx"] += i % W
		rg["cy"] += i / W
	for rg in regions:
		rg["cx"] /= maxf(1.0, rg["n"])
		rg["cy"] /= maxf(1.0, rg["n"])
		var b = int(rg["biome"])
		var w = NatureNames.unique(r, used)
		rg["name"] = ("Lake " + w) if b == B.LAKE else ("%s %s" % [w, REGION_NOUN[b]])
	for l in lakes:
		var rid = region[l["tiles"][0]]
		l["name"] = regions[rid]["name"] if int(regions[rid]["biome"]) == B.LAKE else "Lake " + NatureNames.unique(r, used)
	region_drought.resize(regions.size())
	region_drought.fill(0)


## Major rivers: walk up from each mouth along the largest tributary.
func _name_rivers() -> void:
	var r = rng("rivers")
	var used = {}
	for rg in regions:
		used[String(rg["name"]).get_slice(" ", 0)] = true
	var ups: Array = []
	ups.resize(chan_tile.size())
	for c in chan_tile.size():
		ups[c] = []
	for c in chan_tile.size():
		if chan_down[c] >= 0:
			ups[chan_down[c]].append(c)
	var mouths = []
	for c in chan_tile.size():
		if chan_down[c] < 0 and chan_class[c] >= 1:
			mouths.append(c)
	mouths.sort_custom(func(a, b): return acc0[chan_tile[a]] > acc0[chan_tile[b]])
	rivers.clear()
	for m in mouths:
		var id = rivers.size()
		var nm = NatureNames.unique(r, used) + " River"
		var c = m
		var length = 0
		while c >= 0 and chan_river[c] < 0 and chan_class[c] >= 1:
			chan_river[c] = id
			length += 1
			var best = -1
			for u in ups[c]:
				if best < 0 or acc0[chan_tile[u]] > acc0[chan_tile[best]]:
					best = u
			c = best
		if length >= 12:
			rivers.append({"id": id, "name": nm, "mouth": m, "length": length})
		else:
			var cc = m
			while cc >= 0 and chan_river[cc] == id:
				chan_river[cc] = -1
				var best = -1
				for u in ups[cc]:
					if chan_river[u] == id:
						best = u
				cc = best
			rivers.append({"id": id, "name": "", "mouth": m, "length": 0})


func _init_dynamic() -> void:
	rng_clim = rng("weather")
	rng_fire = rng("fire")
	noise_weather.seed = rng_clim.randi()
	noise_weather.frequency = 0.09
	noise_weather.fractal_octaves = 2
	weather.resize(BW * BH)
	weather.fill(1.0)
	blk_fast.resize(BW * BH)
	blk_fast.fill(1.0)
	blk_slow.resize(BW * BH)
	blk_slow.fill(1.0)
	blk_60.resize(BW * BH)
	blk_60.fill(1.0)
	year_anom = 1.0
	next_anom = _draw_anomaly(1.0)
	water.resize(N)
	water.fill(0)
	W8 = int(ceil(W / 8.0))
	H8 = int(ceil(H / 8.0))
	wet8.resize(W8 * H8)
	wet8.fill(0)
	moist.resize(N)
	grass.resize(N)
	tree.resize(N)
	burn.resize(N)
	burn.fill(-1e9)
	cls.resize(N)
	cls.fill(0)
	# hydrology at the founding day, then lakes at their equilibrium for it
	_daily_climate()
	_hydrology()
	for l in lakes:
		l["f"] = 1.0
	_hydrology()
	for i in wet_tiles:
		_update_wet_tile(i)
	for l in lakes:
		_update_lake_tiles(l)
	events.clear()
	for i in N:
		var m = _moist_target(i)
		moist[i] = m
		var t = _tree_target(i)
		tree[i] = t * (0.85 + 0.3 * fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0))
		tree[i] = clampf(tree[i], 0.0, 1.0)
		grass[i] = _grass_cap(i)
		_classify(i)
	changed.resize(0)


func _draw_anomaly(prev: float) -> float:
	var a = 1.0 + cfg.rain_year_persist * (prev - 1.0) + cfg.rain_year_sd * rng_clim.randfn(0.0, 1.0)
	return clampf(a, 0.25, 1.9)


# =====================================================================================
# time
# =====================================================================================
func day_of_year() -> int:
	return day % cfg.days_per_year


func year() -> int:
	return day / cfg.days_per_year + 1


## Seasons follow the rainfall cycle: the long rains are centred on the rainfall peak.
func season_index() -> int:
	var ph = fposmod(float(day_of_year()) / cfg.days_per_year - 0.125 + 0.125, 1.0)
	return clampi(int(ph * 4.0), 0, 3)


func season_name() -> String:
	return SEASONS[season_index()]


## Seasonal rainfall multiplier (peak in the middle of the long rains).
func season_factor(d: float) -> float:
	var ph = (d / cfg.days_per_year - 0.125) * TAU
	return maxf(0.05, 1.0 + cfg.season_amplitude * cos(ph))


func anomaly_at(d: float) -> float:
	var f = fposmod(d, cfg.days_per_year) / cfg.days_per_year
	return lerpf(year_anom, next_anom, smoothstep(0.0, 1.0, f))


func tile_rain(i: int) -> float:
	var b = ((i / W) / WB) * BW + (i % W) / WB
	return rain0[i] * rain_today * weather[b]


## One fixed simulation tick. Daily work is spread over the first ticks of the day.
func step() -> void:
	tick += 1
	var tpd = cfg.ticks_per_day
	var phase = tick % tpd
	if phase == 0:
		day += 1
		if day_of_year() == 0:
			year_anom = next_anom
			next_anom = _draw_anomaly(year_anom)
		_daily_climate()
		_hydrology()
		_water_cursor = 0
		_wet_pending = true
		_daily_lightning()
	if _wet_pending:
		_water_slice(tpd)
	_veg_slice()
	if not fires.is_empty():
		_fire_step()


func _daily_climate() -> void:
	rain_today = season_factor(day) * anomaly_at(day)
	var sd = cfg.weather_sd
	for by in BH:
		for bx in BW:
			var b = by * BW + bx
			var n = noise_weather.get_noise_3d(bx * 1.0, by * 1.0, day * 0.35)
			weather[b] = maxf(0.0, 1.0 + sd * 2.2 * n)
			if not rain_mod.is_empty():
				weather[b] *= rain_mod[b]
			var today = rain_today * weather[b]
			blk_fast[b] += (today - blk_fast[b]) / cfg.quickflow_days
			blk_slow[b] += (today - blk_slow[b]) / cfg.baseflow_days
			blk_60[b] += (today - blk_60[b]) / 60.0
	_check_droughts()


## DEVELOPER TEST FIXTURE: scale precipitation in the weather blocks whose centre lies
## in one of `regs` (Array of region ids) or everywhere ("all"). 1.0 restores normal
## weather for those blocks. Only research interventions call this.
func set_rain_mod(regs, v: float) -> void:
	if rain_mod.is_empty():
		rain_mod.resize(BW * BH)
		rain_mod.fill(1.0)
	for by in BH:
		for bx in BW:
			var cx = mini(W - 1, bx * WB + WB / 2)
			var cy = mini(H - 1, by * WB + WB / 2)
			if regs is String or int(region[cy * W + cx]) in regs:
				rain_mod[by * BW + bx] = v
	var all_one = true
	for m in rain_mod:
		if m != 1.0:
			all_one = false
	if all_one:
		rain_mod = PackedFloat32Array()


func _check_droughts() -> void:
	for rg in regions:
		var b = (int(rg["cy"]) / WB) * BW + int(rg["cx"]) / WB
		var v = blk_60[b]
		var rid = int(rg["id"])
		if int(rg["n"]) < 200:
			continue
		if region_drought[rid] == 0 and v < cfg.drought_threshold and day > 30:
			region_drought[rid] = 1
			events.append({"kind": "drought", "region": rid, "text": "Drought in %s: rainfall %d%% of normal over 60 days" % [rg["name"], int(round(v * 100.0))]})
		elif region_drought[rid] == 1 and v > cfg.drought_threshold + 0.2:
			region_drought[rid] = 0
			events.append({"kind": "rains", "region": rid, "text": "Rains returned to %s (%d%% of normal)" % [rg["name"], int(round(v * 100.0))]})


func _flow_factor(b: int) -> float:
	var s = cfg.baseflow_share
	return s * blk_slow[b] + (1.0 - s) * blk_fast[b]


## River discharge through the channel graph (upstream first) and lake water balance.
func _hydrology() -> void:
	var n = chan_tile.size()
	var qin := PackedFloat32Array()
	qin.resize(n)
	var lin := PackedFloat32Array()
	lin.resize(lakes.size())
	for g in graph:
		if g >= 0:
			var q = chan_local[g] * _flow_factor(chan_blk[g]) + qin[g]
			chan_q[g] = q
			chan_r[g] = q / maxf(0.001, acc0[chan_tile[g]])
			var dc = chan_down[g]
			if dc >= 0:
				qin[dc] += q
			elif chan_lake[g] >= 0:
				lin[chan_lake[g]] += q
		else:
			var lid = -g - 1
			var l = lakes[lid]
			var total = lin[lid] + float(l["local"]) * _flow_factor(int(l["blk"]))
			var r_in = total / maxf(0.001, float(l["base_in"]))
			var f = float(l["f"])
			# evaporation scales with exposed area; inflow at the mean rate keeps it full
			f += (cfg.lake_supply * r_in - f) / cfg.lake_days
			f = clampf(f, 0.0, 1.0)
			l["f"] = f
			l["r_in"] = r_in
			var out = total * smoothstep(0.82, 1.0, f)
			if int(l["out_chan"]) >= 0:
				qin[int(l["out_chan"])] += out
			elif int(l["out_lake"]) >= 0:
				lin[int(l["out_lake"])] += out


func _water_slice(tpd: int) -> void:
	# spread the per-tile water update over the first quarter of the day
	var parts = maxi(1, tpd / 4)
	var per = int(ceil(float(wet_tiles.size()) / parts))
	var a = _water_cursor
	var b = mini(wet_tiles.size(), a + per)
	for k in range(a, b):
		_update_wet_tile(wet_tiles[k])
	_water_cursor = b
	if b >= wet_tiles.size():
		_wet_pending = false
		for l in lakes:
			_update_lake_tiles(l)


func _update_wet_tile(i: int) -> void:
	var r = chan_r[wet_src[i]]
	var cur = water[i]
	var need = wet_need[i]
	var deep = wet_deep[i]
	var nw: int
	# hysteresis: 8% band around each threshold
	if cur == 2:
		nw = 2 if r >= deep * 0.92 else (1 if r >= need * 0.92 else 0)
	elif cur == 1:
		nw = 2 if r >= deep * 1.08 else (1 if r >= need * 0.92 else 0)
	else:
		nw = 2 if r >= deep * 1.08 else (1 if r >= need * 1.08 else 0)
	if nw != cur:
		_set_water(i, nw)


func _set_water(i: int, nw: int) -> void:
	var cur = water[i]
	if (cur > 0) != (nw > 0):
		wet8[((i / W) >> 3) * W8 + ((i % W) >> 3)] += 1 if nw > 0 else -1
	water[i] = nw
	_classify(i)


func _update_lake_tiles(l: Dictionary) -> void:
	var f = float(l["f"])
	var md = float(l["max_depth"])
	var lvl = float(l["level"])
	var dry_above = (1.0 - f) * md          # water surface lies this far below the spill level
	var wet = 0
	for i in l["tiles"]:
		var depth = lvl - elev[i] - dry_above
		var cur = water[i]
		var nw: int
		var band = md * 0.03
		if depth > md * 0.3 + (band if cur < 2 else -band):
			nw = 2
		elif depth > (band if cur == 0 else -band):
			nw = 1
		else:
			nw = 0
		if nw > 0:
			wet += 1
		if nw != cur:
			_set_water(i, nw)
	var prev = int(l["wet"])
	l["wet"] = wet
	var a = int(l["area"])
	if prev * 100 / maxi(1, a) >= 50 and wet * 100 / maxi(1, a) < 50:
		events.append({"kind": "lake_low", "text": "%s has shrunk below half its full extent" % l["name"]})
	elif prev * 100 / maxi(1, a) < 50 and wet * 100 / maxi(1, a) >= 50:
		events.append({"kind": "lake_recovered", "text": "%s has refilled past half its full extent" % l["name"]})
	if prev > 0 and wet == 0:
		events.append({"kind": "lake_dry", "text": "%s has dried up completely" % l["name"]})


# =====================================================================================
# soil and vegetation
# =====================================================================================
func water_bonus(i: int) -> float:
	var d = near_d[i]
	if d > 6:
		return 0.0
	var w = near_w[i]
	var wet = 1.0 if water[w] > 0 else 0.25
	return wet * (1.0 - d / 7.0) * 0.55


func _moist_target(i: int) -> float:
	var b = ((i / W) / WB) * BW + (i % W) / WB
	var rain = rain0[i] * (0.65 * blk_fast[b] + 0.35 * blk_slow[b])
	var evap = clampf((temp[i] - 10.0) / 25.0, 0.2, 1.2)
	return clampf(rain * 0.95 / (0.6 + 0.4 * evap) + water_bonus(i), 0.0, 1.0)


func _grass_cap(i: int) -> float:
	if elev[i] >= mountain_e or water[i] > 0:
		return 0.0
	var m = moist[i]
	return clampf(smoothstep(0.08, 0.55, m), 0.02, 1.0) * (1.0 - 0.55 * tree[i])


func _tree_target(i: int) -> float:
	if elev[i] >= mountain_e or bed[i] == 1:
		return 0.0
	var m = clampf(rain0[i] * 1.1 + water_bonus(i) * 0.6, 0.0, 1.0)
	if temp[i] < 14.0:
		m *= 0.6
	return clampf(smoothstep(0.38, 0.8, m) * suit[i], 0.0, 1.0)


func _veg_slice() -> void:
	var per_tick = int(ceil(float(N) / (cfg.veg_slice_days * cfg.ticks_per_day)))
	var dt = cfg.veg_slice_days
	var a = _veg_cursor
	var b = mini(N, a + per_tick)
	var gg = cfg.grass_growth
	var gs = cfg.grass_seed
	var gw = cfg.grass_wilt
	var tg = cfg.tree_growth
	var td = cfg.tree_dieback
	for i in range(a, b):
		var mt = _moist_target(i)
		var m = moist[i]
		m += (mt - m) * minf(1.0, dt / 8.0)
		moist[i] = m
		if water[i] > 0:
			grass[i] = 0.0
			_classify(i)
			continue
		var k = _grass_cap(i)
		var g = grass[i]
		if g < k:
			g += (gg * g * (1.0 - g / maxf(0.01, k)) + gs) * dt
			g = minf(g, k)
		else:
			g -= gw * (g - k) * dt + 0.0
			g = maxf(g, k)
		grass[i] = g
		var t = tree[i]
		var tt = _tree_target(i)
		if m < 0.16:
			t -= td * dt * (1.0 - m / 0.16)
		elif t < tt:
			t += tg * dt * (0.3 + t)
		elif t > tt + 0.15:
			t -= tg * 0.5 * dt
		tree[i] = clampf(t, 0.0, 1.0)
		_classify(i)
	_veg_cursor = 0 if b >= N else b


## Display class with hysteresis so tiles near a threshold never flicker.
func _classify(i: int) -> void:
	var c: int
	var cur = cls[i]
	var w = water[i]
	if w == 2:
		c = C_DEEP
	elif w == 1:
		c = C_SHALLOW
	elif bed[i] == 1:
		c = C_BANK
	elif elev[i] >= mountain_e:
		c = C_ROCK
	elif day - burn[i] < 12.0 and grass[i] < 0.2:
		c = C_BURNT
	else:
		var t = tree[i]
		var g = grass[i]
		var m = moist[i]
		var h = 0.04
		var u = thr[i]
		# seeded per-tile thresholds: a stand at 50% cover shows trees on about half its tiles
		var tw = 0.18 + 0.5 * u
		var tj = 0.55 + 0.35 * u
		var was_tree = cur == C_WOOD or cur == C_JUNGLE
		if m >= 0.5 and t >= tj + (-h if cur == C_JUNGLE else h):
			c = C_JUNGLE
		elif t >= tw + (-h if was_tree else h):
			c = C_WOOD
		elif m >= (0.8 if cur != C_REEDS else 0.74) and near_d[i] <= 2:
			c = C_REEDS
		elif g >= 0.5 + 0.45 * u + (-h if cur == C_PLANT else h):
			c = C_PLANT
		elif g >= 0.15 + 0.4 * u + (-h if (cur == C_SPARSE or cur == C_PLANT) else h):
			c = C_SPARSE
		elif m < 0.12 + (h if cur == C_SAND or cur == C_DRY else -h):
			c = C_SAND if rain0[i] < 0.24 else C_DRY
		else:
			c = C_GROUND
	if c != cur:
		cls[i] = c
		changed.append(i)


# =====================================================================================
# fire: lightning in the dry season ignites dry, grassy ground; fire spreads through
# fuel, burns grass and damages trees. Nothing chooses where it burns.
# =====================================================================================
func _daily_lightning() -> void:
	var s = season_index()
	if s != 1 and s != 2:
		return
	var n = 0
	var p = cfg.lightning_per_dry_day
	while rng_fire.randf() < p and n < 3:
		p *= 0.4
		n += 1
		var i = rng_fire.randi_range(0, N - 1)
		if _flammable(i):
			_ignite(i, true)


func _flammable(i: int) -> bool:
	return water[i] == 0 and elev[i] < mountain_e and grass[i] > 0.35 and moist[i] < 0.32


func _ignite(i: int, natural: bool) -> void:
	if fires.has(i):
		return
	fires[i] = 3
	if natural:
		events.append({"kind": "fire", "tile": i, "region": region[i], "text": "Lightning started a fire in %s" % regions[region[i]]["name"]})


func _fire_step() -> void:
	if tick % 2 != 0:
		return
	var keys = fires.keys()
	keys.sort()
	var spread := PackedInt32Array()
	for i in keys:
		var left = int(fires[i]) - 1
		grass[i] = 0.03
		tree[i] = maxf(0.0, tree[i] - 0.12)
		burn[i] = day
		if left <= 0:
			fires.erase(i)
			_classify(i)
		else:
			fires[i] = left
			var x = i % W
			var y = i / W
			for k in 4:
				var d = D8[k]
				if inside(x + d.x, y + d.y):
					var j = (y + d.y) * W + x + d.x
					if not fires.has(j) and _flammable(j) and rng_fire.randf() < 0.32 * grass[j]:
						spread.append(j)
	for j in spread:
		if fires.size() < 4000:
			_ignite(j, false)


func is_burning(i: int) -> bool:
	return fires.has(i)


# =====================================================================================
# queries
# =====================================================================================
func region_name(i: int) -> String:
	if region.is_empty():
		return ""
	return regions[region[i]]["name"]


func river_name_at(i: int) -> String:
	var c = wet_src[i]
	if c < 0:
		return ""
	var rid = chan_river[c]
	if rid < 0 or rid >= rivers.size():
		return ""
	return rivers[rid]["name"]


func lake_of(i: int) -> Dictionary:
	return lakes[lake[i]] if lake[i] >= 0 else {}


func is_wet(i: int) -> bool:
	return water[i] > 0


func wet_count() -> int:
	var n = 0
	for v in water:
		if v > 0:
			n += 1
	return n


func mean_rain_ratio() -> float:
	var s = 0.0
	for v in blk_60:
		s += v
	return s / maxf(1.0, blk_60.size())


func wet_in_cell(cx: int, cy: int, cell: int) -> int:
	if cell == 8:
		return wet8[cy * W8 + cx] if cx < W8 and cy < H8 else 0
	return 0


## Nearest currently wet tile within max_r tiles (searches 8x8 blocks ring by ring).
## pred: 0 any water, 1 shallow lake water only.
func find_water(x: int, y: int, max_r: int, pred: int = 0) -> int:
	var bx = clampi(x >> 3, 0, W8 - 1)
	var by = clampi(y >> 3, 0, H8 - 1)
	var rings = max_r / 8 + 1
	var best = -1
	var bd = INF
	for r in rings + 1:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var cx = bx + dx
				var cy = by + dy
				if cx < 0 or cy < 0 or cx >= W8 or cy >= H8 or wet8[cy * W8 + cx] == 0:
					continue
				for ty in range(cy * 8, mini(H, cy * 8 + 8)):
					for tx in range(cx * 8, mini(W, cx * 8 + 8)):
						var i = ty * W + tx
						if water[i] == 0 or (pred == 1 and (water[i] != 1 or lake[i] < 0)):
							continue
						var d = float((tx - x) * (tx - x) + (ty - y) * (ty - y))
						if d < bd:
							bd = d
							best = i
		# a hit in ring r cannot be beaten by ring r + 2 or later
		if best >= 0 and r >= 1 and sqrt(bd) < (r - 0.5) * 8.0:
			return best
	return best if sqrt(bd) <= max_r else -1


func find_shallow_lake(x: int, y: int, max_r: int) -> int:
	return find_water(x, y, max_r, 1)


func drain_changes() -> PackedInt32Array:
	var c = changed
	changed = PackedInt32Array()
	return c


## Digest of the landscape state (determinism checks).
func digest() -> String:
	var ctx = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(water)
	ctx.update(cls)
	ctx.update(grass.to_byte_array())
	ctx.update(tree.to_byte_array())
	ctx.update(chan_q.to_byte_array())
	return ctx.finish().hex_encode().substr(0, 16)
