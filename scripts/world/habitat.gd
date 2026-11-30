class_name HabitatMap
extends RefCounted
## Logical habitat layer over the existing river (Ecosystem Spec 2). Invisible data:
## grass and aquatic food patches, rest/ambush anchors, shore drinking accesses with
## reservable slots, territory candidates and boundary gates. Built from TerrainQuery
## at run start and validated; nothing here is drawn except in the debug view.


class Site:
	extends RefCounted
	var id: int = 0
	var kind: StringName = &"grass"   # grass, aquatic, rest, deep, drink
	var pos: Vector2
	var radius: float = 10.0
	var side: int = 0                 # -1 west bank, +1 east bank, 0 river
	var zone: int = 0                 # river segment index
	var stock: float = 0.0
	var cap: float = 0.0
	var regen: float = 0.0
	var slot_pos: Array = []          # drink slots
	var slot_holder: Array = []       # Animal or null
	var slot_since: Array = []        # sim time reserved (arrival timeout)
	var consumed_total: float = 0.0
	var min_frac: float = 1.0

	func frac() -> float:
		return stock / cap if cap > 0.0 else 1.0

	func free_slots() -> int:
		var n = 0
		for h in slot_holder:
			if h == null:
				n += 1
		return n


class Gate:
	extends RefCounted
	var id: int = 0
	var name: String = ""
	var pos: Vector2
	var inward: Vector2              # unit direction into the map
	var water: bool = false
	var side: int = 0


var eco
var cfg: EcologyConfig
var sites: Array = []        # every Site, index == id
var grass: Array = []
var aquatic: Array = []
var rests: Array = []
var deeps: Array = []
var drinks: Array = []
var insects: Array = []      # insect patches (Species Spec 7): renewable, finite, local
var gates: Array = []
var territory_sites: Array = []   # Vector2 candidates for ordinary claims
var segments: int = 0
var validation_errors: Array = []


func _init(p_eco, p_cfg: EcologyConfig) -> void:
	eco = p_eco
	cfg = p_cfg


func _add(kind: StringName, pos: Vector2, radius: float, side: int, zone: int) -> Site:
	var s = Site.new()
	s.id = sites.size()
	s.kind = kind
	s.pos = pos
	s.radius = radius
	s.side = side
	s.zone = zone
	sites.append(s)
	match kind:
		&"grass": grass.append(s)
		&"aquatic": aquatic.append(s)
		&"rest": rests.append(s)
		&"deep": deeps.append(s)
		&"drink": drinks.append(s)
		&"insects": insects.append(s)
	return s


## Inland offset from the shoreline (outer shallow edge) on the given bank.
func _bank_point(y: float, side: int, inland: float) -> Vector2:
	var bal: BalanceConfig = eco.cfg
	var x = TerrainQuery.center_x(y) + side * (TerrainQuery.wet_half(y) + inland)
	return Vector2(x, y)


func build(rng: RandomNumberGenerator) -> void:
	var bal: BalanceConfig = eco.cfg
	var H = bal.world_size.y
	segments = int(ceil(H / cfg.segment_height))
	for z in segments:
		var y0 = z * cfg.segment_height
		var y1 = minf(H, y0 + cfg.segment_height)
		var h = y1 - y0
		for side in [-1, 1]:
			# two grass patches, >=35 px from shore (+radius so the whole patch is dry)
			var g1 = _snap_land(_bank_point(y0 + h * 0.27, side, cfg.grass_shore_min + 8.0), side)
			var g2 = _snap_land(_bank_point(y0 + h * 0.73, side, cfg.grass_shore_min + 70.0), side)
			for gp in [g1, g2]:
				var s = _add(&"grass", gp, cfg.grass_radius, side, z)
				s.cap = cfg.grass_capacity
				s.regen = cfg.grass_regen
				s.stock = rng.randf_range(cfg.grass_start_min, cfg.grass_capacity)
			# rest anchor well inland
			_add(&"rest", _snap_land(_bank_point(y0 + h * 0.5, side, cfg.rest_inland_min + 85.0), side), cfg.rest_radius, side, z)
			# one outer-shallow drinking access on this bank
			var d = _add(&"drink", TerrainQuery.shore_drink_point(y0 + h * 0.5, float(side)), cfg.drink_radius, side, z)
			for i in cfg.drink_slots:
				var off = (i - (cfg.drink_slots - 1) * 0.5) * cfg.drink_slot_spacing
				d.slot_pos.append(TerrainQuery.shore_drink_point(d.pos.y + off, float(side)))
				d.slot_holder.append(null)
				d.slot_since.append(0.0)
		# river zone: two aquatic patches in deep water, two deep anchors
		for f in [0.27, 0.73]:
			var y = y0 + h * f
			var lat = -24.0 if f < 0.5 else 24.0
			var s = _add(&"aquatic", Vector2(TerrainQuery.center_x(y) + lat, y), cfg.aquatic_radius, 0, z)
			s.cap = cfg.aquatic_capacity
			s.regen = cfg.aquatic_regen
			s.stock = rng.randf_range(cfg.aquatic_start_min, cfg.aquatic_capacity)
		for side in [-1, 1]:
			var y = y0 + h * 0.5
			_add(&"deep", Vector2(TerrainQuery.center_x(y) + side * 48.0, y), cfg.deep_anchor_radius, side, z)
	# territory candidates: deep anchors outside the boss home, plus the original rival homes
	for s in deeps:
		if s.pos.distance_to(bal.boss_home) > cfg.boss_exclusion:
			territory_sites.append(s.pos)
	for p in bal.rival_homes:
		if not territory_sites.has(p):
			territory_sites.append(p)
	_build_gates()
	validate()


## Generated world (Procedural World Spec 4): sites, stocks, territories and gates come
## from the validated layout; the same data drives AI, resources and the debug view.
func build_from_layout(L: WorldLayout) -> void:
	segments = L.band_y0.size()
	var gi = 0
	var ai = 0
	for d in L.sites:
		var s = _add(d.kind, d.pos, d.radius, d.side, d.band)
		s.set_meta("sid", d.id)
		match d.kind:
			&"grass":
				s.cap = cfg.grass_capacity
				s.regen = cfg.grass_regen
				s.stock = L.grass_stock[gi]
				gi += 1
			&"aquatic":
				s.cap = cfg.aquatic_capacity
				s.regen = cfg.aquatic_regen
				s.stock = L.aquatic_stock[ai]
				ai += 1
			&"drink":
				for i in cfg.drink_slots:
					var off = (i - (cfg.drink_slots - 1) * 0.5) * cfg.drink_slot_spacing
					s.slot_pos.append(TerrainQuery.shore_drink_point(d.pos.y + off, float(d.side)))
					s.slot_holder.append(null)
					s.slot_since.append(0.0)
	for p in L.territory_sites:
		territory_sites.append(p)
	for gd in L.gates:
		var g = Gate.new()
		g.id = gates.size()
		g.name = gd["name"]
		g.pos = gd["pos"]
		g.inward = gd["inward"]
		g.water = gd["water"]
		g.side = gd["side"]
		gates.append(g)
	validate()


## Insect patches on reed / shoreline anchors (Species Spec 7): 12 patches, capacity
## 12, initial 6-12 seeded, +0.08/s. Placed on land within 14 px of the wet edge or in
## reeds (shallow), spread along both banks. Only built when an insect eater is enabled.
func build_insects(rng: RandomNumberGenerator) -> void:
	var bal: BalanceConfig = eco.cfg
	var anchors: Array = []
	for r in TerrainQuery.reeds:
		anchors.append(r.get_center())
	var n = cfg.insect_patches
	var tries = 0
	while anchors.size() < n * 3 and tries < 400:
		tries += 1
		var y = rng.randf_range(24.0, bal.world_size.y - 24.0)
		var sd = -1.0 if rng.randf() < 0.5 else 1.0
		anchors.append(Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) + rng.randf_range(3.0, 12.0)), y))
	var made = 0
	for q in anchors:
		if made >= n:
			break
		if not TerrainQuery.in_bounds(q, 12.0) or TerrainQuery.at(q) == TerrainQuery.DEEP:
			continue
		var clash = false
		for s in insects:
			if s.pos.distance_to(q) < 48.0:
				clash = true
				break
		if clash:
			continue
		var sd2 = int(signf(TerrainQuery.lateral(q)))
		var s = _add(&"insects", q, cfg.insect_radius, sd2, int(q.y / maxf(1.0, cfg.segment_height)))
		s.cap = cfg.insect_capacity
		s.regen = cfg.insect_regen
		s.stock = rng.randf_range(cfg.insect_start.x, cfg.insect_start.y)
		made += 1
	_grid_r = -1.0   # site grid includes the new patches


func _snap_land(p: Vector2, side: int) -> Vector2:
	var bal: BalanceConfig = eco.cfg
	p = TerrainQuery.clamp_to_world(p, 40.0)
	for i in 20:
		if TerrainQuery.at(p) == TerrainQuery.LAND and absf(TerrainQuery.lateral(p)) >= TerrainQuery.wet_half(p.y) + cfg.grass_shore_min:
			return p
		p.x += side * 4.0
	return p


func _build_gates() -> void:
	var bal: BalanceConfig = eco.cfg
	var W = bal.world_size.x
	var H = bal.world_size.y
	var defs = [
		["north", Vector2(TerrainQuery.center_x(6.0), 6.0), Vector2.DOWN, true, 0],
		["south", Vector2(TerrainQuery.center_x(H - 6.0), H - 6.0), Vector2.UP, true, 0],
		["west_n", Vector2(6.0, 150.0), Vector2.RIGHT, false, -1],
		["west_s", Vector2(6.0, 700.0), Vector2.RIGHT, false, -1],
		["east_n", Vector2(W - 6.0, 150.0), Vector2.LEFT, false, 1],
		["east_s", Vector2(W - 6.0, 700.0), Vector2.LEFT, false, 1],
	]
	for d in defs:
		var g = Gate.new()
		g.id = gates.size()
		g.name = d[0]
		g.pos = d[1]
		g.inward = d[2]
		g.water = d[3]
		g.side = d[4]
		gates.append(g)


func validate() -> void:
	validation_errors.clear()
	var bal: BalanceConfig = eco.cfg
	for s in sites:
		if not TerrainQuery.in_bounds(s.pos, 4.0):
			validation_errors.append("%s#%d out of bounds" % [s.kind, s.id])
		match s.kind:
			&"grass", &"rest":
				if TerrainQuery.at(s.pos) != TerrainQuery.LAND:
					validation_errors.append("%s#%d not on land" % [s.kind, s.id])
			&"aquatic", &"deep":
				if TerrainQuery.at(s.pos) != TerrainQuery.DEEP:
					validation_errors.append("%s#%d not in deep water" % [s.kind, s.id])
			&"insects":
				if TerrainQuery.at(s.pos) == TerrainQuery.DEEP:
					validation_errors.append("insects#%d in deep water" % s.id)
			&"drink":
				for sp in s.slot_pos:
					if TerrainQuery.at(sp) != TerrainQuery.SHALLOW:
						validation_errors.append("drink#%d slot not shallow" % s.id)
	for g in gates:
		var t = TerrainQuery.at(g.pos)
		if g.water and t == TerrainQuery.LAND:
			validation_errors.append("gate %s not in water" % g.name)
		if not g.water and t != TerrainQuery.LAND:
			validation_errors.append("gate %s not on land" % g.name)
	for e in validation_errors:
		push_warning("Habitat: " + e)


# ---------------------------------------------------------------- resources (1 Hz)
func regrow(dt: float) -> void:
	for s in insects:
		s.stock = minf(s.cap, s.stock + s.regen * dt)
	for s in grass:
		s.stock = minf(s.cap, s.stock + s.regen * dt)
	for s in aquatic:
		s.stock = minf(s.cap, s.stock + s.regen * dt)


## Allocate up to `amount` units from a patch; never more than available.
func take(s: Site, amount: float) -> float:
	var g = clampf(amount, 0.0, s.stock)
	s.stock -= g
	s.consumed_total += g
	s.min_frac = minf(s.min_frac, s.frac())
	return g


func site_at(p: Vector2, kind: StringName) -> Site:
	var list = grass if kind == &"grass" else (aquatic if kind == &"aquatic" else (rests if kind == &"rest" else (deeps if kind == &"deep" else (insects if kind == &"insects" else drinks))))
	for s in list:
		if p.distance_to(s.pos) <= s.radius:
			return s
	return null


func mean_frac(kind: StringName) -> float:
	var list = grass if kind == &"grass" else aquatic
	var t = 0.0
	for s in list:
		t += s.frac()
	return t / maxf(1.0, list.size())


# ---------------------------------------------------------------- drink slots
func reserve_slot(s: Site, a) -> int:
	var cur = slot_of(s, a)
	if cur >= 0:
		return cur
	for i in s.slot_holder.size():
		if s.slot_holder[i] == null:
			s.slot_holder[i] = a
			s.slot_since[i] = eco.sim_time
			return i
	return -1


func slot_of(s: Site, a) -> int:
	for i in s.slot_holder.size():
		if s.slot_holder[i] == a:
			return i
	return -1


func release_slots(a) -> void:
	for s in drinks:
		for i in s.slot_holder.size():
			if s.slot_holder[i] == a:
				s.slot_holder[i] = null


## Release reservations held by dead/departed animals or stale arrivals (> timeout, not arrived).
func upkeep_slots() -> void:
	for s in drinks:
		for i in s.slot_holder.size():
			var h = s.slot_holder[i]
			if h == null:
				continue
			if not is_instance_valid(h) or not h.alive or h.departed:
				s.slot_holder[i] = null
				continue
			var arrived = h.global_position.distance_to(s.slot_pos[i]) <= 4.0
			if arrived:
				s.slot_since[i] = eco.sim_time
			elif eco.sim_time - float(s.slot_since[i]) > cfg.slot_arrival_timeout:
				s.slot_holder[i] = null


## Sites whose discs could lie within `r` of p, in site-ID order (coarse 128 px grid
## built lazily; sites never move). Same result set and order as scanning all sites
## with the exact distance test applied by the caller.
var _grid_cells: Dictionary = {}
var _grid_r: float = -1.0
const GRID := 128.0


func sites_in_reach(p: Vector2, r: float) -> Array:
	if _grid_r != r:
		_grid_r = r
		_grid_cells.clear()
		var max_rad = 0.0
		for s in sites:
			max_rad = maxf(max_rad, s.radius)
		var reach = r + max_rad
		for s in sites:
			var x0 = int(floor((s.pos.x - reach) / GRID))
			var x1 = int(floor((s.pos.x + reach) / GRID))
			var y0 = int(floor((s.pos.y - reach) / GRID))
			var y1 = int(floor((s.pos.y + reach) / GRID))
			for cy in range(y0, y1 + 1):
				for cx in range(x0, x1 + 1):
					var k = Vector2i(cx, cy)
					if not _grid_cells.has(k):
						_grid_cells[k] = []
					_grid_cells[k].append(s)
	return _grid_cells.get(Vector2i(int(floor(p.x / GRID)), int(floor(p.y / GRID))), [])


func sites_near(p: Vector2, r: float, kind: StringName, side: int = 99) -> Array:
	var out = []
	for s in sites:
		if s.kind == kind and (side == 99 or s.side == side) and s.pos.distance_to(p) <= r:
			out.append(s)
	return out
