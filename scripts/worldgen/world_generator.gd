class_name WorldGenerator
extends RefCounted
## Deterministic river + habitat generator (Procedural World Spec 3, 4, 5).
## Produces WorldLayout data only: no scene nodes, no simulation state. Terrain is
## loaded into TerrainQuery (the single authoritative classification) so that
## validation, placement, movement and rendering read the same tiles.

var cfg: WorldGenConfig
var bal: BalanceConfig
var eco: EcologyConfig
var max_aquatic_radius: float = 12.0
var rejects: Dictionary = {}     # reason -> count (all static attempts made)


func _init(p_cfg: WorldGenConfig, p_bal: BalanceConfig, p_eco: EcologyConfig, p_max_radius: float = 12.0) -> void:
	cfg = p_cfg
	bal = p_bal
	eco = p_eco
	max_aquatic_radius = p_max_radius


func _reject(reason: String) -> void:
	rejects[reason] = int(rejects.get(reason, 0)) + 1


## Up to `static_attempts` deterministic layouts for one world attempt; the first
## that passes every static check is returned (null if none).
func generate(seed_text: String, world_attempt: int) -> WorldLayout:
	for k in cfg.static_attempts:
		var L = try_layout(seed_text, world_attempt, k)
		if L != null and L.errors.is_empty():
			return L
	return null


func try_layout(seed_text: String, world_attempt: int, k: int) -> WorldLayout:
	var idx = world_attempt * 1000 + k
	var v = cfg.generation_version
	var rg = WorldSeed.rng(seed_text, v, "geometry", idx)
	var rh = WorldSeed.rng(seed_text, v, "habitats", idx)
	var rp = WorldSeed.rng(seed_text, v, "population", idx)
	var rr = WorldSeed.rng(seed_text, v, "resources", idx)
	var L = WorldLayout.new()
	L.seed_text = seed_text
	L.generation_version = v
	L.world_attempt = world_attempt
	L.static_attempt = k
	L.shallow_band = cfg.shallow_band
	if not _channel(L, rg):
		return L
	TerrainQuery.setup_layout(bal, L)
	_cache_intervals()
	_bands(L)
	_validate_raster(L)
	if not L.errors.is_empty():
		return L
	if not _habitats(L, rh):
		return L
	if not _territories(L, rh):
		return L
	if not _gates(L, rh):
		return L
	_population(L, rp)
	_stocks(L, rr)
	_validate_sites(L)
	return L


# ================================================================ 3.3 main channel
func _channel(L: WorldLayout, r: RandomNumberGenerator) -> bool:
	L.profile = &"meander" if r.randf() < cfg.meander_weight else &"basin"
	var xs = PackedFloat32Array()
	var x = r.randf_range(cfg.first_x_range.x, cfg.first_x_range.y)
	xs.append(x)
	for i in range(1, cfg.anchor_ys.size()):
		x = clampf(x + r.randf_range(-cfg.anchor_delta, cfg.anchor_delta), cfg.anchor_x_clamp.x, cfg.anchor_x_clamp.y)
		xs.append(x)
	var mn = xs[0]
	var mx = xs[0]
	for v in xs:
		mn = minf(mn, v)
		mx = maxf(mx, v)
	for i in xs.size():
		L.anchors.append(Vector2(roundf(xs[i]), cfg.anchor_ys[i]))
	if mx - mn < cfg.min_excursion:
		_fail(L, "excursion")
		return false
	var lo = cfg.meander_width_range.x if L.profile == &"meander" else cfg.basin_base_range.x
	var hi = cfg.meander_width_range.y if L.profile == &"meander" else cfg.basin_base_range.y
	var w = r.randf_range(lo, hi)
	L.widths.append(roundf(w))
	for i in range(1, cfg.anchor_ys.size()):
		w = clampf(w + r.randf_range(-cfg.width_step, cfg.width_step), lo, hi)
		L.widths.append(roundf(w))
	if L.profile == &"basin":
		var cy = roundf(r.randf_range(cfg.basin_center_range.x, cfg.basin_center_range.y))
		var hl = roundf(r.randf_range(cfg.basin_half_len_range.x, cfg.basin_half_len_range.y))
		var add = roundf(r.randf_range(cfg.basin_widen_range.x, cfg.basin_widen_range.y))
		L.basin = Vector3(cy, hl, add)
		# total wet width clamp (296): limit the widening where base + add would exceed it
		var base_c = _lerp_widths(L, cy)
		if base_c + add > cfg.max_wet_width:
			L.basin.z = cfg.max_wet_width - base_c
		# basin must exceed the mean width of the first/last two reaches by >= 48 px
		var ends = (L.widths[0] + L.widths[1] + L.widths[L.widths.size() - 2] + L.widths[L.widths.size() - 1]) * 0.25
		if base_c + L.basin.z < ends + cfg.basin_min_gain:
			_fail(L, "basin_gain")
			return false
	else:
		var wmn = L.widths[0]
		var wmx = L.widths[0]
		for v in L.widths:
			wmn = minf(wmn, v)
			wmx = maxf(wmx, v)
		if wmx - wmn < cfg.meander_min_range:
			_fail(L, "meander_range")
			return false
	return true


func _lerp_widths(L: WorldLayout, y: float) -> float:
	for i in range(1, L.anchors.size()):
		if y <= L.anchors[i].y:
			var t = (y - L.anchors[i - 1].y) / (L.anchors[i].y - L.anchors[i - 1].y)
			return lerpf(L.widths[i - 1], L.widths[i], t)
	return L.widths[L.widths.size() - 1]


func _fail(L: WorldLayout, reason: String) -> void:
	L.errors.append(reason)
	_reject(reason)


func _bands(L: WorldLayout) -> void:
	var y = 0.0
	for n in cfg.band_rows:
		L.band_y0.append(y)
		y += n * cfg.tile
		L.band_y1.append(y)


# ================================================================ 3.4 raster checks
var _iv_wet: Array = []
var _iv_deep: Array = []


func _cache_intervals() -> void:
	_iv_wet.clear()
	_iv_deep.clear()
	for ty in TerrainQuery.rows():
		_iv_wet.append(_scan_interval(ty, TerrainQuery.SHALLOW))
		_iv_deep.append(_scan_interval(ty, TerrainQuery.DEEP))


func _row_interval(ty: int, kind_min: int) -> Vector2i:
	return _iv_wet[ty] if kind_min == TerrainQuery.SHALLOW else _iv_deep[ty]


func _scan_interval(ty: int, kind_min: int) -> Vector2i:
	# first/last tile index with classification >= kind_min (SHALLOW=wet, DEEP=deep)
	var l = -1
	var rr = -1
	for tx in TerrainQuery.cols():
		if TerrainQuery.tile_at(tx, ty) >= kind_min:
			if l < 0:
				l = tx
			rr = tx
	return Vector2i(l, rr)


func _validate_raster(L: WorldLayout) -> void:
	var ts = cfg.tile
	var cols = TerrainQuery.cols()
	var rows = TerrainQuery.rows()
	var wet = 0
	var bad_width = 0
	var bad_deep = 0
	var bad_shallow = 0
	var bad_dry = 0
	var min_w = INF
	var max_w = 0.0
	var min_deep = INF
	var prev_deep = Vector2i(-1, -1)
	var nav_bad = 0
	for ty in rows:
		var wi = _row_interval(ty, TerrainQuery.SHALLOW)
		var di = _row_interval(ty, TerrainQuery.DEEP)
		var row_wet = 0
		for tx in cols:
			if TerrainQuery.tile_at(tx, ty) != TerrainQuery.LAND:
				row_wet += 1
		wet += row_wet
		var ww = row_wet * ts
		min_w = minf(min_w, ww)
		max_w = maxf(max_w, ww)
		if ww < cfg.row_wet_width.x or ww > cfg.row_wet_width.y or wi.x < 0 or (wi.y - wi.x + 1) != row_wet:
			bad_width += 1
		var dw = 0 if di.x < 0 else (di.y - di.x + 1) * ts
		min_deep = minf(min_deep, dw)
		if dw < cfg.min_deep_width:
			bad_deep += 1
		if wi.x >= 0 and di.x >= 0:
			if (di.x - wi.x) * ts < cfg.min_shallow_strip or (wi.y - di.y) * ts < cfg.min_shallow_strip:
				bad_shallow += 1
			if wi.x * ts < cfg.min_dry_side or (cols - 1 - wi.y) * ts < cfg.min_dry_side:
				bad_dry += 1
		# navigation: consecutive deep rows must overlap by the largest aquatic body
		if prev_deep.x >= 0 and di.x >= 0:
			var ov = (mini(prev_deep.y, di.y) - maxi(prev_deep.x, di.x) + 1) * ts
			if ov < max_aquatic_radius * 2.0 + ts:
				nav_bad += 1
		prev_deep = di
	var cov = float(wet) / float(cols * rows)
	L.stats = {"coverage": snappedf(cov, 0.001), "min_wet": min_w, "max_wet": max_w, "min_deep": min_deep}
	if cov < cfg.wet_coverage.x or cov > cfg.wet_coverage.y:
		_fail(L, "coverage")
	if bad_width > 0:
		_fail(L, "wet_width")
	if bad_deep > 0:
		_fail(L, "deep_width")
	if bad_shallow > 0:
		_fail(L, "shallow_strip")
	if bad_dry > 0:
		_fail(L, "dry_space")
	if nav_bad > 0:
		_fail(L, "navigation")
	if not _connected(TerrainQuery.SHALLOW):
		_fail(L, "water_continuity")
	if not _connected(TerrainQuery.DEEP):
		_fail(L, "deep_continuity")
	var length = 0.0
	for i in range(1, L.anchors.size()):
		length += L.anchors[i - 1].distance_to(L.anchors[i])
	L.stats["length"] = int(length)
	if length < cfg.river_length.x or length > cfg.river_length.y:
		_fail(L, "river_length")


## One 4-connected component of tiles >= kind_min touching both the north and south rows,
## containing every such tile.
func _connected(kind_min: int) -> bool:
	var cols = TerrainQuery.cols()
	var rows = TerrainQuery.rows()
	var total = 0
	var start = -1
	for ty in rows:
		for tx in cols:
			if TerrainQuery.tile_at(tx, ty) >= kind_min:
				total += 1
				if start < 0:
					start = ty * cols + tx
	if start < 0:
		return false
	var seen = PackedByteArray()
	seen.resize(cols * rows)
	var q = PackedInt32Array([start])
	seen[start] = 1
	var n = 0
	var north = false
	var south = false
	var head = 0
	while head < q.size():
		var c = q[head]
		head += 1
		n += 1
		var tx = c % cols
		var ty = c / cols
		north = north or ty == 0
		south = south or ty == rows - 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx = tx + d.x
			var ny = ty + d.y
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var ni = ny * cols + nx
			if seen[ni] == 0 and TerrainQuery.tile_at(nx, ny) >= kind_min:
				seen[ni] = 1
				q.append(ni)
	return n == total and north and south


# ================================================================ terrain distances
func dist_to_wet(p: Vector2) -> float:
	return _dist_to(p, TerrainQuery.SHALLOW, false)


## Distance from a deep point to the nearest non-deep tile.
func dist_to_nondeep(p: Vector2) -> float:
	return _dist_to(p, TerrainQuery.DEEP, true)


func _dist_to(p: Vector2, kind_min: int, complement: bool) -> float:
	var ts = float(cfg.tile)
	var best = INF
	var ty0 = int(floor(p.y / ts))
	for dy in range(-12, 13):
		var ty = ty0 + dy
		if ty < 0 or ty >= TerrainQuery.rows():
			continue
		var iv = _row_interval(ty, kind_min)
		var y0 = ty * ts
		var gy = maxf(0.0, maxf(y0 - p.y, p.y - (y0 + ts)))
		var gx: float
		if not complement:
			if iv.x < 0:
				continue
			gx = maxf(0.0, maxf(iv.x * ts - p.x, p.x - (iv.y + 1) * ts))
		else:
			if iv.x < 0:
				gx = 0.0
			else:
				var l = iv.x * ts
				var r = (iv.y + 1) * ts
				gx = 0.0 if (p.x < l or p.x > r) else minf(p.x - l, r - p.x)
		best = minf(best, Vector2(gx, gy).length())
	return best


func _footprint(p: Vector2, radius: float, kind: int) -> float:
	var n = 0
	var ok = 0
	var step = 4.0
	var y = -radius
	while y <= radius:
		var x = -radius
		while x <= radius:
			if x * x + y * y <= radius * radius:
				n += 1
				var q = p + Vector2(x, y)
				if TerrainQuery.in_bounds(q, 1.0) and TerrainQuery.at(q) == kind:
					ok += 1
			x += step
		y += step
	return float(ok) / maxf(1.0, n)


## Straight land route a -> b (b may be the shallow drinking edge).
func land_route(a: Vector2, b: Vector2) -> bool:
	var d = a.distance_to(b)
	var n = int(ceil(d / 4.0))
	for i in n + 1:
		var q = a.lerp(b, float(i) / maxf(1.0, n))
		if q.distance_to(b) <= 12.0:
			continue
		if not TerrainQuery.in_bounds(q, 6.0) or TerrainQuery.at(q) != TerrainQuery.LAND:
			return false
	return true


# ================================================================ 4.1 habitats
func _zone_cells(L: WorldLayout, band: int, side: int, kind: int) -> Array:
	var ts = cfg.tile
	var out = []
	var ty0 = int(L.band_y0[band] / ts)
	var ty1 = int(L.band_y1[band] / ts)
	for ty in range(ty0, ty1):
		for tx in TerrainQuery.cols():
			if TerrainQuery.tile_at(tx, ty) != kind:
				continue
			var c = Vector2(tx * ts + ts * 0.5, ty * ts + ts * 0.5)
			var lat = TerrainQuery.lateral(c)
			if side != 0 and signf(lat) != side:
				continue
			out.append(c)
	return out


## Stable seeded candidate order (Fisher-Yates over a stable cell list).
func _shuffled(cells: Array, r: RandomNumberGenerator) -> Array:
	var a = cells.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j = r.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a


func _add_site(L: WorldLayout, kind: StringName, pos: Vector2, radius: float, side: int, band: int, n: int, fp: float = 1.0) -> WorldLayout.SiteDef:
	var s = WorldLayout.SiteDef.new()
	s.id = "b%d_%s_%s%d" % [band, "w" if side < 0 else ("e" if side > 0 else "r"), kind, n]
	s.kind = kind
	s.pos = pos
	s.radius = radius
	s.side = side
	s.band = band
	s.footprint = fp
	L.sites.append(s)
	return s


## Choose the best-scoring valid candidate among the first `candidates_per_site`
## valid ones in stable seeded order. `valid` returns a score or -INF.
func _pick(cells: Array, r: RandomNumberGenerator, valid: Callable) -> Variant:
	var best = null
	var best_s = -INF
	var seen = 0
	for c in _shuffled(cells, r):
		var sc = valid.call(c)
		if sc == -INF:
			continue
		seen += 1
		if sc > best_s:
			best_s = sc
			best = c
		if seen >= cfg.candidates_per_site:
			break
	return best


func _habitats(L: WorldLayout, r: RandomNumberGenerator) -> bool:
	var ok = true
	for band in cfg.band_rows.size():
		var sb_side = -1 if r.randf() < 0.5 else 1
		for side in [-1, 1]:
			var land = _zone_cells(L, band, side, TerrainQuery.LAND)
			var shallow = _zone_cells(L, band, side, TerrainQuery.SHALLOW)
			# drinking site: outermost shallow tile (land on the outward side)
			var outer = shallow.filter(func(c): return TerrainQuery.at(c + Vector2(side * cfg.tile, 0)) == TerrainQuery.LAND \
				and TerrainQuery.at(c + Vector2(side * cfg.tile, -cfg.tile)) == TerrainQuery.LAND \
				and TerrainQuery.at(c + Vector2(side * cfg.tile, cfg.tile)) == TerrainQuery.LAND)
			var mid_y = (L.band_y0[band] + L.band_y1[band]) * 0.5
			var dpos = _pick(outer, r, func(c): return -absf(c.y - mid_y) * 0.5 + r.randf() * 20.0 if absf(c.y - mid_y) < 52.0 else -INF)
			if dpos == null:
				_fail(L, "drink_site")
				return false
			var drink = _add_site(L, &"drink", dpos, eco.drink_radius, side, band, 0)
			# grass x2: centre >= 35 px from wet shore, whole patch dry, >= 60 px apart,
			# within the routine drinking range of this zone's drink site
			var g1 = null
			for gi in 2:
				var target = r.randf_range(50.0, 150.0)
				var first = g1
				var gpos = _pick(land, r, func(c):
					if not TerrainQuery.in_bounds(c, eco.grass_radius + 8.0):
						return -INF
					var dw = dist_to_wet(c)
					if dw < eco.grass_shore_min + 0.0 or dw < eco.grass_radius + 4.0:
						return -INF
					if first != null and c.distance_to(first) < cfg.grass_min_sep:
						return -INF
					if c.distance_to(dpos) > cfg.drink_route_max or not land_route(c, dpos):
						return -INF
					return -absf(dw - target) - absf(c.y - mid_y) * 0.15)
				if gpos == null:
					_fail(L, "grass_site")
					return false
				_add_site(L, &"grass", gpos, eco.grass_radius, side, band, gi, _footprint(gpos, eco.grass_radius, TerrainQuery.LAND))
				g1 = gpos
			# rest site: >= 55 px inland, away from the drinking edge, reachable
			var rpos = _pick(land, r, func(c):
				if not TerrainQuery.in_bounds(c, eco.rest_radius + 8.0):
					return -INF
				var dw = dist_to_wet(c)
				if dw < eco.rest_inland_min + eco.rest_radius * 0.5:
					return -INF
				if c.distance_to(dpos) > cfg.drink_route_max or not land_route(c, dpos):
					return -INF
				return -absf(dw - 130.0) * 0.5 + c.distance_to(dpos) * 0.1)
			if rpos == null:
				_fail(L, "rest_site")
				return false
			_add_site(L, &"rest", rpos, eco.rest_radius, side, band, 0, _footprint(rpos, eco.rest_radius, TerrainQuery.LAND))
			# sandbank (visual basking anchor; no bask mechanic exists): one per band, seeded side
			if side == sb_side:
				var sb = _pick(land, r, func(c):
					var dw = dist_to_wet(c)
					return -absf(dw - 18.0) if dw >= cfg.sandbank_dist.x and dw <= cfg.sandbank_dist.y and absf(c.y - mid_y) < 60.0 else -INF)
				if sb != null:
					L.sandbanks.append(sb)
		# river zone: two aquatic food patches and two deep anchors
		var deep = _zone_cells(L, band, 0, TerrainQuery.DEEP)
		var a1 = null
		for ai in 2:
			var first_a = a1
			var apos = _pick(deep, r, func(c):
				if dist_to_nondeep(c) < eco.aquatic_radius * 0.45:
					return -INF
				if first_a != null and c.distance_to(first_a) < cfg.aquatic_min_sep:
					return -INF
				var fp = _footprint(c, eco.aquatic_radius, TerrainQuery.DEEP)
				return -INF if fp < cfg.footprint_min_frac else fp * 10.0 + r.randf() * 4.0)
			if apos == null:
				_fail(L, "aquatic_site")
				return false
			_add_site(L, &"aquatic", apos, eco.aquatic_radius, 0, band, ai, _footprint(apos, eco.aquatic_radius, TerrainQuery.DEEP))
			a1 = apos
		var d1 = null
		for di in 2:
			var first_d = d1
			var want_side = -1.0 if di == 0 else 1.0
			var kpos = _pick(deep, r, func(c):
				if dist_to_nondeep(c) < eco.deep_anchor_radius:
					return -INF
				if first_d != null and c.distance_to(first_d) < cfg.deep_min_sep:
					return -INF
				return (8.0 if signf(TerrainQuery.lateral(c)) == want_side else 0.0) + r.randf() * 4.0)
			if kpos == null:
				_fail(L, "deep_anchor")
				return false
			_add_site(L, &"deep", kpos, eco.deep_anchor_radius, int(signf(TerrainQuery.lateral(kpos))) if TerrainQuery.lateral(kpos) != 0.0 else 1, band, di)
			d1 = kpos
		# reeds: alternate banks by band, fitted to the outer shallow strip
		var rside = -1 if band % 2 == 0 else 1
		var ry = roundf(r.randf_range(L.band_y0[band] + 20.0, L.band_y1[band] - 20.0))
		var rx = TerrainQuery.center_x(ry) + rside * (TerrainQuery.wet_half(ry) - TerrainQuery.shallow_band() * 0.5)
		L.reeds.append(Rect2(Vector2(rx, ry) - cfg.reed_size * 0.5, cfg.reed_size))
	# every grass/rest reaches a drink site within the routine range; alternative drink nearby
	for s in L.sites:
		if s.kind != &"grass" and s.kind != &"rest":
			continue
		var n_ok = 0
		var alt = 0
		for d in L.sites:
			if d.kind != &"drink" or d.side != s.side:
				continue
			var dd = s.pos.distance_to(d.pos)
			if dd <= cfg.drink_route_max and land_route(s.pos, d.pos):
				n_ok += 1
			if d.band != s.band and dd <= cfg.alt_drink_max and land_route(s.pos, d.pos):
				alt += 1
		if n_ok == 0:
			_fail(L, "drink_route")
			ok = false
			break
		if s.kind == &"grass" and alt == 0:
			_fail(L, "alt_drink")
			ok = false
			break
	return ok


# ================================================================ 4.2 territories
func _territories(L: WorldLayout, r: RandomNumberGenerator) -> bool:
	var deeps = L.sites_of(&"deep")
	var drinks = L.sites_of(&"drink")
	var aquatic = L.sites_of(&"aquatic")
	var nb = cfg.band_rows.size()
	var boss_opts = []
	for s in deeps:
		if s.band < nb - 2:
			continue
		var nd = 0
		for d in drinks:
			if s.pos.distance_to(d.pos) <= eco.known_site_radius:
				nd += 1
		var na = 0
		for a in aquatic:
			if s.pos.distance_to(a.pos) <= eco.known_site_radius:
				na += 1
		if nd >= 2 and na >= 1:
			boss_opts.append(s)
	if boss_opts.is_empty():
		_fail(L, "boss_home")
		return false
	var boss_site = boss_opts[r.randi_range(0, boss_opts.size() - 1)]
	L.boss_home = boss_site.pos
	for s in deeps:
		if s.pos.distance_to(L.boss_home) > cfg.boss_home_radius:
			L.territory_sites.append(s.pos)
	# three ordinary homes from three different bands (not the boss band), pairwise >= 140 px
	var cand = deeps.filter(func(s): return s.band != boss_site.band and s.pos.distance_to(L.boss_home) > cfg.boss_home_radius)
	cand = _shuffled(cand, r)
	var need = bal.rival_homes.size()
	var pick = _choose_homes(cand, [], need)
	if pick.size() < need:
		_fail(L, "rival_homes")
		return false
	pick.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for s in pick:
		L.rival_homes.append(s.pos)
	return true


func _choose_homes(cand: Array, chosen: Array, need: int) -> Array:
	if chosen.size() == need:
		return chosen
	for s in cand:
		var good = true
		for c in chosen:
			if c.band == s.band or c.pos.distance_to(s.pos) < cfg.rival_min_sep:
				good = false
				break
		if good and not chosen.has(s):
			var res = _choose_homes(cand, chosen + [s], need)
			if res.size() == need:
				return res
	return chosen


# ================================================================ 4.2 gates
func _gates(L: WorldLayout, r: RandomNumberGenerator) -> bool:
	var W = cfg.world_size.x
	var H = cfg.world_size.y
	L.gates.append({"name": "north", "pos": Vector2(TerrainQuery.center_x(6.0), 6.0), "inward": Vector2.DOWN, "water": true, "side": 0})
	L.gates.append({"name": "south", "pos": Vector2(TerrainQuery.center_x(H - 6.0), H - 6.0), "inward": Vector2.UP, "water": true, "side": 0})
	var bands = cfg.land_gate_bands
	for side in [-1, 1]:
		for half in 2:
			var b0 = bands[half * 2]
			var b1 = bands[half * 2 + 1]
			var y0 = L.band_y0[b0] + 24.0
			var y1 = L.band_y1[b1] - 24.0
			var x = 6.0 if side < 0 else W - 6.0
			var inward = Vector2.RIGHT if side < 0 else Vector2.LEFT
			var found = false
			for t in 24:
				var y = roundf(r.randf_range(y0, y1))
				var p = Vector2(x, y)
				var good = true
				for k in range(0, int(cfg.gate_corridor) + 1, 4):
					if TerrainQuery.at(p + inward * k) != TerrainQuery.LAND:
						good = false
						break
				# reachable route to habitat: a straight land line to the nearest rest site
				var best = null
				var bd = INF
				for s in L.sites:
					if s.kind == &"rest" and s.side == side and s.pos.distance_to(p) < bd:
						bd = s.pos.distance_to(p)
						best = s
				if good and best != null and land_route(p + inward * cfg.gate_corridor, best.pos):
					L.gates.append({"name": ("west_" if side < 0 else "east_") + ("n" if half == 0 else "s"), "pos": p, "inward": inward, "water": false, "side": side})
					found = true
					break
			if not found:
				_fail(L, "land_gate")
				return false
	return true


# ================================================================ 5 starting community plan
func _population(L: WorldLayout, r: RandomNumberGenerator) -> void:
	var aquatic = L.sites_of(&"aquatic")
	var nb = cfg.band_rows.size()
	var schools = bal.fish_school_ys.size()
	var extra_band = r.randi_range(0, nb - 1)
	for b in nb:
		var pats = aquatic.filter(func(s): return s.band == b)
		L.fish_schools.append({"band": b, "anchor": pats[0].pos})
		if b == extra_band and schools > nb:
			L.fish_schools.append({"band": b, "anchor": pats[1].pos})
	# herds: one of each species on each bank, all in distinct land zones
	var used = {}
	var grass = L.sites_of(&"grass")
	for sp in ["gazelle", "zebra"]:
		for side in [-1, 1]:
			var bands = range(nb)
			bands = _shuffled(bands, r)
			for b in bands:
				var key = "%d_%d" % [b, side]
				if used.has(key):
					continue
				used[key] = true
				var g = grass.filter(func(s): return s.band == b and s.side == side)[0]
				L.herds.append({"species": sp, "band": b, "side": side, "center": g.pos, "home": g.pos})
				break


func _stocks(L: WorldLayout, r: RandomNumberGenerator) -> void:
	for s in L.sites:
		if s.kind == &"grass":
			L.grass_stock.append(r.randf_range(eco.grass_start_min, eco.grass_capacity))
		elif s.kind == &"aquatic":
			L.aquatic_stock.append(r.randf_range(eco.aquatic_start_min, eco.aquatic_capacity))


# ================================================================ final site validation
func _validate_sites(L: WorldLayout) -> void:
	for s in L.sites:
		var t = TerrainQuery.at(s.pos)
		match s.kind:
			&"grass", &"rest":
				if t != TerrainQuery.LAND or s.footprint < cfg.footprint_min_frac:
					_fail(L, "site_terrain")
			&"aquatic", &"deep":
				if t != TerrainQuery.DEEP:
					_fail(L, "site_terrain")
			&"drink":
				if t != TerrainQuery.SHALLOW:
					_fail(L, "site_terrain")
	for g in L.gates:
		var t = TerrainQuery.at(g["pos"])
		if g["water"] != (t != TerrainQuery.LAND):
			_fail(L, "gate_terrain")
