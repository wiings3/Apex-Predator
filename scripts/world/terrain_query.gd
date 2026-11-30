class_name TerrainQuery
extends RefCounted
## Terrain classification for the fixed river map (spec 3.1).
## The river is discretized to 8 px tiles with tile-centre classification; the
## renderer (river_terrain.gd) draws exactly these tiles, so visuals and
## queries always agree.

enum { LAND = 0, SHALLOW = 1, DEEP = 2 }
const NAMES := ["LAND", "SHALLOW", "DEEP"]

static var cfg: BalanceConfig
static var _grid: PackedByteArray = PackedByteArray()
static var _cols: int = 0
static var _rows: int = 0
static var reeds: Array[Rect2] = []
# River shape: centreline anchors (y, x), total wet width per anchor, an optional
# triangular basin widening, and the outer shallow band. The authored MVP map is
# the special case widths = 2 * shallow_half_width, band = shallow - deep.
static var _anchors: PackedVector2Array = PackedVector2Array()
static var _widths: PackedFloat32Array = PackedFloat32Array()
static var _basin: Vector3 = Vector3.ZERO     # (centre y, half length, added width)
static var _band: float = 24.0
static var generated: bool = false


## Authored developer/test fixture map (balance.tres river_points).
static func setup(balance: BalanceConfig) -> void:
	cfg = balance
	_anchors = balance.river_points.duplicate()
	_widths = PackedFloat32Array()
	for i in _anchors.size():
		_widths.append(balance.shallow_half_width * 2.0)
	_basin = Vector3.ZERO
	_band = balance.shallow_half_width - balance.deep_half_width
	generated = false
	_rasterize()
	reeds.clear()
	for i in cfg.reed_ys.size():
		var y: float = cfg.reed_ys[i]
		var side = -1.0 if i % 2 == 0 else 1.0
		var mid = (cfg.deep_half_width + cfg.shallow_half_width) * 0.5
		var cx = center_x(y) + side * mid
		reeds.append(Rect2(Vector2(cx, y) - cfg.reed_size * 0.5, cfg.reed_size))


## Generated world (Procedural World Spec 3): the layout is the one authoritative
## terrain description; tiles, queries, movement and rendering all read it.
static func setup_layout(balance: BalanceConfig, layout) -> void:
	cfg = balance
	_anchors = layout.anchors.duplicate()
	_widths = layout.widths.duplicate()
	_basin = layout.basin
	_band = layout.shallow_band
	generated = true
	_rasterize()
	reeds.clear()
	for r in layout.reeds:
		reeds.append(r)


static func _rasterize() -> void:
	var ts = cfg.tile_size
	_cols = int(ceil(cfg.world_size.x / ts))
	_rows = int(ceil(cfg.world_size.y / ts))
	_grid.resize(_cols * _rows)
	for ty in _rows:
		for tx in _cols:
			var c = Vector2(tx * ts + ts * 0.5, ty * ts + ts * 0.5)
			_grid[ty * _cols + tx] = _classify_analytic(c)


static func _seg(y: float) -> Vector2:
	# (segment index, t) along the anchor list
	var pts = _anchors
	if y <= pts[0].y:
		return Vector2(0, 0.0)
	for i in range(1, pts.size()):
		if y <= pts[i].y:
			return Vector2(i, (y - pts[i - 1].y) / (pts[i].y - pts[i - 1].y))
	return Vector2(pts.size() - 1, 1.0)


static func center_x(y: float) -> float:
	var pts = _anchors
	if y <= pts[0].y:
		return pts[0].x
	for i in range(1, pts.size()):
		if y <= pts[i].y:
			var a = pts[i - 1]
			var b = pts[i]
			return lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
	return pts[pts.size() - 1].x


## Total wet width at row y (both shallow bands + deep), before tile discretization.
static func wet_width(y: float) -> float:
	var s = _seg(y)
	var i = int(s.x)
	var w: float
	if i == 0:
		w = _widths[0]
	else:
		w = lerpf(_widths[i - 1], _widths[i], s.y)
	if _basin.z > 0.0:
		var k = 1.0 - absf(y - _basin.x) / maxf(1.0, _basin.y)
		if k > 0.0:
			w += _basin.z * k
	return w


static func wet_half(y: float) -> float:
	return wet_width(y) * 0.5


static func deep_half(y: float) -> float:
	return wet_width(y) * 0.5 - _band


static func shallow_band() -> float:
	return _band


static func _classify_analytic(p: Vector2) -> int:
	var d = absf(p.x - center_x(p.y))
	var h = wet_width(p.y) * 0.5
	if d <= h - _band:
		return DEEP
	if d <= h:
		return SHALLOW
	return LAND


static func at(p: Vector2) -> int:
	var ts = cfg.tile_size
	var tx = clampi(int(floor(p.x / ts)), 0, _cols - 1)
	var ty = clampi(int(floor(p.y / ts)), 0, _rows - 1)
	return _grid[ty * _cols + tx]


static func tile_at(tx: int, ty: int) -> int:
	return _grid[clampi(ty, 0, _rows - 1) * _cols + clampi(tx, 0, _cols - 1)]


static func cols() -> int:
	return _cols


static func rows() -> int:
	return _rows


static func is_water(p: Vector2) -> bool:
	return at(p) != LAND


static func in_bounds(p: Vector2, margin: float = 0.0) -> bool:
	return p.x >= margin and p.y >= margin and p.x <= cfg.world_size.x - margin and p.y <= cfg.world_size.y - margin


static func clamp_to_world(p: Vector2, r: float) -> Vector2:
	return Vector2(clampf(p.x, r, cfg.world_size.x - r), clampf(p.y, r, cfg.world_size.y - r))


static func in_reeds(p: Vector2) -> bool:
	for r in reeds:
		if r.has_point(p):
			return true
	return false


## Signed lateral offset from the river centreline (negative = west bank).
static func lateral(p: Vector2) -> float:
	return p.x - center_x(p.y)


## Nearest outer-shallow tile centre at row y on the given bank side (-1 west, +1 east).
static func shore_drink_point(y: float, side: float) -> Vector2:
	var ts = float(cfg.tile_size)
	var ty = int(floor(y / ts))
	var cy = ty * ts + ts * 0.5
	var best = Vector2(center_x(cy) + side * wet_half(cy), cy)
	var best_d = INF
	for tx in _cols:
		if tile_at(tx, ty) != SHALLOW:
			continue
		var cx = tx * ts + ts * 0.5
		if signf(cx - center_x(cy)) != side:
			continue
		# outermost shallow tile = adjacent to land on the outward side
		if tile_at(tx + int(side), ty) != LAND:
			continue
		var d = absf(cx - best.x)
		if d < best_d:
			best_d = d
			best = Vector2(cx, cy)
	return best


## Unit direction toward the nearest dry land from p (lateral, away from centre).
static func dry_direction(p: Vector2) -> Vector2:
	var lat = lateral(p)
	return Vector2(signf(lat) if lat != 0.0 else 1.0, 0.0)


## Direction toward river centreline / deeper water.
static func deeper_direction(p: Vector2) -> Vector2:
	var lat = lateral(p)
	return Vector2(-signf(lat) if lat != 0.0 else 0.0, 0.0)
