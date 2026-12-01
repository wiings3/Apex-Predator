class_name NatureBoundary
extends RefCounted
## Open-world boundary exchange (spec "Stability and Genetics" 4.2). The visible map is
## one region of a wider wilderness, represented by coarse external reservoirs indexed
## by species and edge (north, east, south, west). Reservoirs are an abstract
## neighbouring wilderness, not simulated terrain: they hold aggregate counts of adult
## females and males only, with no individual pedigrees.
##
## Disclosed simplifications (shown in research output and the observer help):
## - Each season a reservoir recruits up to recruit_rate * N * max(0, 1 - N/K), scaled by
##   the recent rainfall along that edge, and loses mortality_rate * N; both are
##   stochastically rounded from the boundary stream. Zero or single-sex reservoirs
##   cannot recruit.
## - Immigration needs a living source, suitable edge habitat and a physical entrance;
##   it never depends on how many of the species live on the map.
## - Emigrants are final archival exits in this version: they keep their record with
##   status EMIGRATED and join the reservoir's aggregate count; later immigrants are new
##   individuals with unknown parents, never the same animal returning.

const EDGE_NAME := ["north", "east", "south", "west"]
const STRIP := 2                   # depth of the entry strip, tiles
const MIN_EDGE_TILES := 4          # suitable strip tiles an edge needs to be an entrance
const SEG := 16                    # edge segment for water access checks

var sim: NatureSim
var land: NatureLand
var rng: RandomNumberGenerator
var S: int = 0
var entry_p: float = 0.02
var recruit_rate: float = 0.10
var mortality_rate: float = 0.03
var cap_mult: float = 2.0
var seed_frac: float = 0.5

var eligible := PackedByteArray()      # [si * 4 + e] edge was a suitable entrance at world creation
var res_f := PackedInt32Array()        # adult females in the reservoir
var res_m := PackedInt32Array()
var res_k := PackedInt32Array()        # capacity (food-limited) for recruitment
var res_init := PackedInt32Array()
# cumulative accounting per reservoir
var res_births := PackedInt32Array()
var res_deaths := PackedInt32Array()
var res_in := PackedInt32Array()       # emigrants received
var res_out := PackedInt32Array()      # immigrants admitted to the map
var cap_denied: int = 0
var log: Array = []                    # migration attempts {day, sp, edge, ...} (telemetry drains it)
var _edge_tiles: Array = []            # per edge: PackedInt32Array of strip tiles


func _init(p_sim: NatureSim, p_rng: RandomNumberGenerator) -> void:
	sim = p_sim
	land = sim.land
	rng = p_rng
	S = sim.S
	var c = sim.cfg
	if "open_entry_p" in c:
		entry_p = c.open_entry_p
		recruit_rate = c.open_recruit_rate
		mortality_rate = c.open_mortality_rate
		cap_mult = c.open_capacity_mult
		seed_frac = c.open_seed_frac
	for arr in [res_f, res_m, res_k, res_init, res_births, res_deaths, res_in, res_out]:
		arr.resize(S * 4)
		arr.fill(0)
	eligible.resize(S * 4)
	for e in 4:
		var t := PackedInt32Array()
		for u in land.W if e % 2 == 0 else land.H:
			for d in STRIP:
				var x: int
				var y: int
				match e:
					0: x = u; y = d
					1: x = land.W - 1 - d; y = u
					2: x = u; y = land.H - 1 - d
					_: x = d; y = u
				t.append(y * land.W + x)
		_edge_tiles.append(t)


## Seed reservoirs at world creation: only species whose habitat reaches an edge.
func setup() -> void:
	for si in S:
		var edges = []
		for e in 4:
			if _suitable_tiles(si, e) >= MIN_EDGE_TILES:
				eligible[si * 4 + e] = 1
				edges.append(e)
		if edges.is_empty():
			continue
		var total = int(round(float(sim.sdata[si]["founders"]) * sim.cfg.start_density * seed_frac))
		# split the rounded total across eligible edges (remainder to the first edges in
		# N, E, S, W order); at least 1 for each eligible source
		var base = total / edges.size()
		var rem = total % edges.size()
		for k in edges.size():
			var e = edges[k]
			var n = maxi(1, base + (1 if k < rem else 0))
			var i = si * 4 + e
			res_f[i] = n / 2
			res_m[i] = n - n / 2
			res_init[i] = n
			res_k[i] = int(round(n * cap_mult))


func _suitable(si: int, ti: int) -> bool:
	var x = ti % land.W
	var y = ti / land.W
	return sim._valid_home(si, x, y) and sim.biome_w[si][land.biome[ti]] > 0.0


func _suitable_tiles(si: int, e: int) -> int:
	var n = 0
	for ti in _edge_tiles[e]:
		if _suitable(si, ti):
			n += 1
	return n


func count(si: int) -> int:
	var t = 0
	for e in 4:
		t += res_f[si * 4 + e] + res_m[si * 4 + e]
	return t


func edge_count(si: int, e: int) -> int:
	return res_f[si * 4 + e] + res_m[si * 4 + e]


## Recent rainfall along an edge (60-day ratio of the weather blocks it touches), the
## external climate proxy for recruitment.
func edge_climate(e: int) -> float:
	var s = 0.0
	var n = 0
	var bw = land.BW
	var bh = land.BH
	for k in (bw if e % 2 == 0 else bh):
		var b: int
		match e:
			0: b = k
			1: b = k * bw + bw - 1
			2: b = (bh - 1) * bw + k
			_: b = k * bw
		s += land.blk_60[b]
		n += 1
	return s / maxf(1, n)


## Seasonal reservoir demography (logistic recruitment, constant mortality).
func season_update() -> void:
	var clim = []
	for e in 4:
		clim.append(clampf(edge_climate(e), 0.0, 1.0))
	for si in S:
		for e in 4:
			var i = si * 4 + e
			var f = res_f[i]
			var m = res_m[i]
			var n = f + m
			if n == 0:
				continue
			var births = 0
			if f > 0 and m > 0:
				births = _sround(recruit_rate * n * maxf(0.0, 1.0 - float(n) / maxf(1.0, res_k[i])) * clim[e])
			var deaths = _sround(mortality_rate * n)
			for k in deaths:
				if f + m == 0:
					break
				if rng.randf() * (f + m) < f:
					f -= 1
				else:
					m -= 1
				res_deaths[i] += 1
			for k in births:
				if rng.randf() < 0.5:
					f += 1
				else:
					m += 1
				res_births[i] += 1
			res_f[i] = f
			res_m[i] = m


func _sround(x: float) -> int:
	var b = int(floor(x))
	return b + (1 if rng.randf() < x - b else 0)


## Edge habitat quality in [0, 1] from the current landscape: suitable strip tiles
## (weighted by the species' biome preference), food on them, water access for
## drinkers, prey near the edge for hunters, and fire risk.
func habitat_quality(si: int, e: int, prey_near: PackedInt32Array) -> float:
	var tiles: PackedInt32Array = _edge_tiles[e]
	var bw: PackedFloat32Array = sim.biome_w[si]
	var maxw = 0.0
	for v in bw:
		maxw = maxf(maxw, v)
	var hab = 0.0
	var food = 0.0
	var water = 0.0
	var fire = 0.0
	var n_ok = 0
	var kind = sim.p_kind[si]
	var drinker = sim.p_thirst[si] >= 0.08
	for ti in tiles:
		if not _suitable(si, ti):
			continue
		n_ok += 1
		hab += bw[land.biome[ti]] / maxf(0.001, maxw)
		match kind:
			NatureSim.K.GRAZER:
				food += clampf(land.grass[ti] / 0.5, 0.0, 1.0)
			NatureSim.K.BROWSER:
				food += clampf(land.tree[ti] / 0.4, 0.0, 1.0)
			NatureSim.K.MIXED, NatureSim.K.OMNIVORE:
				food += clampf(maxf(land.grass[ti], land.tree[ti]) / 0.5, 0.0, 1.0)
			_:
				food += 1.0
		if drinker:
			water += 1.0 if _water_near(ti) else 0.0
		else:
			water += 1.0
		if land.fires.has(ti) or sim.day_f() - land.burn[ti] < 10.0:
			fire += 1.0
	if n_ok < MIN_EDGE_TILES:
		return 0.0
	var q = (hab / tiles.size()) * (food / n_ok) * (water / n_ok) * (1.0 - fire / n_ok)
	if kind == NatureSim.K.CARNIVORE:
		q *= clampf(prey_near[e] / 10.0, 0.0, 1.0)
	# habitat share is scaled so a fully suitable edge scores 1
	return clampf(q * 2.0, 0.0, 1.0)


func _water_near(ti: int) -> bool:
	var x = ti % land.W
	var y = ti / land.W
	var bx = clampi(x >> 3, 0, land.W8 - 1)
	var by = clampi(y >> 3, 0, land.H8 - 1)
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var cx = bx + dx
			var cy = by + dy
			if cx >= 0 and cy >= 0 and cx < land.W8 and cy < land.H8 and land.wet8[cy * land.W8 + cx] > 0:
				return true
	return false


## Daily entry attempts: at most one candidate group per eligible species and edge.
func daily() -> void:
	var day = sim.day_f()
	# prey living near each edge (within 12 tiles), per predator species, from one pass
	var near_n := PackedInt32Array()
	near_n.resize(S * 4)
	for s in sim.n:
		if sim.a_alive[s] == 0:
			continue
		var x = sim.a_x[s]
		var y = sim.a_y[s]
		var sp = sim.a_sp[s]
		if y < 12.0:
			near_n[sp * 4 + 0] += 1
		if x > land.W - 12.0:
			near_n[sp * 4 + 1] += 1
		if y > land.H - 12.0:
			near_n[sp * 4 + 2] += 1
		if x < 12.0:
			near_n[sp * 4 + 3] += 1
	for si in S:
		var prey := PackedInt32Array([0, 0, 0, 0])
		if sim.p_kind[si] == NatureSim.K.CARNIVORE:
			for q in S:
				if sim.eats[si * S + q] > 0:
					for e in 4:
						prey[e] += near_n[q * 4 + e]
		for e in 4:
			var i = si * 4 + e
			var n = res_f[i] + res_m[i]
			if eligible[i] == 0 or n == 0:
				continue
			var hq = habitat_quality(si, e, prey)
			var pressure = clampf(float(n) / maxf(1.0, res_k[i]), 0.0, 1.0)
			var p = entry_p * hq * pressure
			if p <= 0.0 or rng.randf() >= p:
				continue
			_admit(si, e, n, hq, day)


func _admit(si: int, e: int, n: int, hq: float, day: float) -> void:
	var i = si * 4 + e
	var gmin = int(sim.sdata[si]["group"][0])
	var gmax = int(sim.sdata[si]["group"][1])
	var want: int
	match sim.p_social[si]:
		1, 2, 3:
			want = rng.randi_range(gmin, gmax)
		4:
			want = 2
		_:
			want = 1
	want = mini(want, n)
	var rec = {"day": day, "sp": sim.keys[si], "edge": EDGE_NAME[e], "source": n, "quality": snappedf(hq, 0.001), "group": want}
	# entrance: a suitable strip tile
	var tiles: PackedInt32Array = _edge_tiles[e]
	var spot = -1
	for t in 24:
		var ti = tiles[rng.randi() % tiles.size()]
		if _suitable(si, ti) and (sim.p_thirst[si] < 0.08 or _water_near(ti)):
			spot = ti
			break
	if spot < 0:
		rec["outcome"] = "rejected"
		rec["reason"] = "no usable entrance tile found"
		log.append(rec)
		return
	var room = sim.cfg.max_animals - sim.slot_of.size()
	if room <= 0:
		cap_denied += 1
		rec["outcome"] = "rejected"
		rec["reason"] = "technical live cap"
		log.append(rec)
		sim.tally.cap_denied_entry += 1
		return
	var admit = mini(want, room)
	var sx = spot % land.W + 0.5
	var sy = spot / land.W + 0.5
	var ids = sim.admit_immigrants(si, sx, sy, admit, i, rng)
	rec["outcome"] = "admitted"
	rec["admitted"] = ids.size()
	if ids.size() < want:
		rec["partial_reason"] = "technical live cap" if admit < want else "no valid tile for all members"
	log.append(rec)


## Draw the sex of one admitted animal from the source composition and debit it.
func debit(i: int) -> int:
	var f = res_f[i]
	var m = res_m[i]
	var sex = 0 if rng.randf() * (f + m) < f else 1
	if sex == 0:
		res_f[i] -= 1
	else:
		res_m[i] -= 1
	res_out[i] += 1
	return sex


## An emigrant reaching the edge joins the reservoir's aggregate count (capacity limits
## recruitment, not the arrival of actual emigrants).
func receive(si: int, e: int, sex: int) -> void:
	var i = si * 4 + e
	if sex == 0:
		res_f[i] += 1
	else:
		res_m[i] += 1
	res_in[i] += 1


## Reservoir accounting: now = initial + births - deaths + received - admitted.
func check() -> Array:
	var bad = []
	for i in S * 4:
		var now = res_f[i] + res_m[i]
		var exp = res_init[i] + res_births[i] - res_deaths[i] + res_in[i] - res_out[i]
		if now != exp or res_f[i] < 0 or res_m[i] < 0:
			bad.append("reservoir %s/%s: %d != %d" % [sim.keys[i / 4], EDGE_NAME[i % 4], now, exp])
		if eligible[i] == 0 and res_init[i] == 0 and res_births[i] > 0:
			bad.append("reservoir %s/%s recruited without a source" % [sim.keys[i / 4], EDGE_NAME[i % 4]])
	return bad


func summary() -> Dictionary:
	var out = {}
	for si in S:
		var edges = {}
		for e in 4:
			var i = si * 4 + e
			if eligible[i] == 1 or res_f[i] + res_m[i] > 0 or res_in[i] > 0:
				edges[EDGE_NAME[e]] = {"f": res_f[i], "m": res_m[i], "k": res_k[i], "init": res_init[i], "births": res_births[i],
					"deaths": res_deaths[i], "received": res_in[i], "admitted": res_out[i]}
		if not edges.is_empty():
			out[sim.keys[si]] = edges
	return out
