class_name GlyphMap
extends Node2D
## Glyph renderer (visual spec, "Rendering architecture"). Draws an ObsWorld snapshot
## as coloured 8x8 masks in 10x10 cells on pure black, at integer scales only.
##   terrain:   chunked (32x32 cells) cached draw lists; a chunk redraws only when
##              its revision changes, and off-screen chunks are culled by the canvas.
##   overlay:   one analytical layer at a time, same chunking, bounded refresh.
##   evidence:  carcasses / remains (tracks optional), separate layer.
##   wildlife:  one batched layer from the entity snapshot, deterministic order.
##   selection: thin light outline, always above overlays.
## The renderer never writes to the world and runs no movement of its own.

const CELL := 10
const CHUNK := ObsWorld.CHUNK
const OVERLAY_REFRESH := 0.5          # s, bounded cadence for snapshot-driven overlays
# deterministic representative for a crowded cell (higher wins, then lower id)
const SALIENCE := {"croc": 9, "croc_juvenile": 8, "hippo": 8, "lion": 7, "hyena": 6, "monitor": 6, "zebra": 5,
	"gazelle": 5, "warthog": 5, "catfish": 4, "heron": 4, "vulture": 4, "turtle": 3, "frog": 2, "fish": 1}

var world: ObsWorld
var cat: GlyphCatalog
var zoom: int = 2                     # 1..4 screen pixels per native pixel
var agg_k: int = 1                    # tiles per cell; > 1 only in the fit-to-world aggregate view
var cam: Vector2 = Vector2.ZERO       # camera centre, tile units
var view_size: Vector2 = Vector2(640, 360)
var overlay: String = ""              # "" = natural
var overlay_species: String = ""
var show_wildlife: bool = true
var show_wildlife_in_overlay: bool = false
var show_wildlife_in_aggregate: bool = false
var selected_id: int = 0
var selected_tile: Vector2i = Vector2i(-1, -1)
var pop_counts := PackedInt32Array()
var pop_bucket: int = 8

var terrain_layer: Node2D
var overlay_layer: Node2D
var evidence_layer: Node2D
var entity_layer: Node2D
var select_layer: Node2D
var _chunks: Array = []
var _ov_chunks: Array = []
var _layout_key: String = ""
var _ov_acc: float = 0.0
var _agg_rev: int = -1
var drawn_entities: int = 0           # glyphs drawn last frame (benchmark)
var drawn_cells_estimate: int = 0
var stats_chunk_redraws: int = 0


class Chunk:
	extends Node2D
	var map
	var cx: int
	var cy: int
	var rev: int = -1
	var analytic: bool = false

	func _draw() -> void:
		if analytic:
			map._draw_overlay_chunk(self)
		else:
			map._draw_terrain_chunk(self)


class Layer:
	extends Node2D
	var map
	var fn: String

	func _draw() -> void:
		map.call(fn, self)


func setup(p_world: ObsWorld, p_cat: GlyphCatalog) -> void:
	world = p_world
	cat = p_cat
	cat.build()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for n in ["terrain_layer", "overlay_layer"]:
		var l = Node2D.new()
		l.name = n
		add_child(l)
		set(n, l)
	evidence_layer = _layer("_draw_evidence")
	entity_layer = _layer("_draw_entities")
	select_layer = _layer("_draw_selection")
	cam = Vector2(world.w, world.h) * 0.5
	_rebuild_chunks()


func _layer(fn: String) -> Node2D:
	var l = Layer.new()
	l.map = self
	l.fn = fn
	l.name = fn.substr(6)
	add_child(l)
	return l


# ---------------------------------------------------------------- geometry
func cell_px() -> int:
	return CELL if agg_k > 1 else CELL * zoom


## Integer screen offset of tile (0,0) inside the map view.
func origin_px() -> Vector2:
	var c = cell_px()
	return (view_size * 0.5 - cam * float(c) / agg_k).round()


func tile_to_view(t: Vector2) -> Vector2:
	return origin_px() + t * float(cell_px()) / agg_k


## World-to-grid conversion for selection (view pixels, not raw viewport pixels).
func view_to_tile(p: Vector2) -> Vector2i:
	var l = (p - origin_px()) / float(cell_px())
	return Vector2i(int(floor(l.x)) * agg_k, int(floor(l.y)) * agg_k)


func view_to_tile_f(p: Vector2) -> Vector2:
	return (p - origin_px()) * float(agg_k) / float(cell_px())


## Aggregate block size that fits the whole world in the view at 10 px cells (1 = fits at 1x).
func fit_k() -> int:
	var k = 1
	while (world.w * CELL) / k > view_size.x or (world.h * CELL) / k > view_size.y:
		k += 1
	return k


## Clamp the camera: a margin of two cells around the world, never more; a world
## smaller than the view is centred.
func clamp_cam() -> void:
	if world == null:
		return
	var half = view_size * 0.5 * float(agg_k) / float(cell_px())
	var margin = 2.0 * agg_k
	for ax in 2:
		var size = float(world.w if ax == 0 else world.h)
		if half[ax] * 2.0 >= size + margin * 2.0:
			cam[ax] = size * 0.5
		else:
			cam[ax] = clampf(cam[ax], half[ax] - margin, size - half[ax] + margin)


## Zoom to a new level keeping the tile under `anchor` (view px) fixed. level 0 = aggregate.
func set_zoom_level(level: int, anchor: Vector2) -> void:
	var before = view_to_tile_f(anchor)
	if level <= 0:
		agg_k = maxi(1, fit_k())
		zoom = 1
	else:
		agg_k = 1
		zoom = clampi(level, 1, 4)
	cam = before - (anchor - view_size * 0.5) * float(agg_k) / float(cell_px())
	clamp_cam()
	_rebuild_chunks()


func zoom_level() -> int:
	return 0 if agg_k > 1 else zoom


# ---------------------------------------------------------------- frame
func refresh(dt: float) -> void:
	position = Vector2.ZERO
	var key = "%d:%d" % [zoom, agg_k]
	if key != _layout_key:
		_rebuild_chunks()
	var o = origin_px()
	for l in [terrain_layer, overlay_layer, evidence_layer, entity_layer, select_layer]:
		l.position = o
	terrain_layer.visible = overlay == ""
	overlay_layer.visible = overlay != ""
	# terrain: redraw only chunks whose revision changed
	if agg_k == 1:
		for ch in _chunks:
			var r = world.chunk_rev[ch.cy * world.chunks_x() + ch.cx]
			if r != ch.rev:
				ch.rev = r
				ch.queue_redraw()
				stats_chunk_redraws += 1
	else:
		var s = 0
		for r in world.chunk_rev:
			s += r
		if s != _agg_rev:
			_agg_rev = s
			for ch in _chunks:
				ch.queue_redraw()
				stats_chunk_redraws += 1
	# overlays: data revision or bounded cadence
	if overlay != "":
		_ov_acc += dt
		var due = _ov_acc >= OVERLAY_REFRESH
		var orev = world.revision
		for ch in _ov_chunks:
			if due or ch.rev != orev:
				ch.rev = orev
				ch.queue_redraw()
		if due:
			_ov_acc = 0.0
			if overlay == "population":
				pop_counts = world.population_counts(overlay_species, pop_bucket)
	entity_layer.visible = wildlife_wanted()
	evidence_layer.visible = entity_layer.visible
	evidence_layer.queue_redraw()
	entity_layer.queue_redraw()
	select_layer.queue_redraw()


func wildlife_wanted() -> bool:
	if overlay != "":
		return show_wildlife_in_overlay
	if agg_k > 1:
		return show_wildlife_in_aggregate
	return show_wildlife


func set_overlay(name: String) -> void:
	overlay = name
	_ov_acc = OVERLAY_REFRESH
	if name == "population":
		pop_counts = world.population_counts(overlay_species, pop_bucket)
	for ch in _ov_chunks:
		ch.rev = -1


func _rebuild_chunks() -> void:
	_layout_key = "%d:%d" % [zoom, agg_k]
	for ch in _chunks + _ov_chunks:
		ch.queue_free()
	_chunks.clear()
	_ov_chunks.clear()
	_agg_rev = -1
	var cells_w = int(ceil(float(world.w) / agg_k))
	var cells_h = int(ceil(float(world.h) / agg_k))
	var c = cell_px()
	for cy in int(ceil(float(cells_h) / CHUNK)):
		for cx in int(ceil(float(cells_w) / CHUNK)):
			for analytic in [false, true]:
				var ch = Chunk.new()
				ch.map = self
				ch.cx = cx
				ch.cy = cy
				ch.analytic = analytic
				ch.position = Vector2(cx * CHUNK * c, cy * CHUNK * c)
				(overlay_layer if analytic else terrain_layer).add_child(ch)
				(_ov_chunks if analytic else _chunks).append(ch)


# ---------------------------------------------------------------- terrain
func _glyph(ci: CanvasItem, key: String, pos: Vector2, size: int, mirrored: bool = false, col = null) -> void:
	var idx = cat.cell_of(key, mirrored)
	ci.draw_texture_rect_region(cat.atlas, Rect2(pos, Vector2(size, size)), cat.src(idx), cat.color_of(key) if col == null else col)


func _draw_terrain_chunk(ch: Chunk) -> void:
	var c = cell_px()
	var cells_w = int(ceil(float(world.w) / agg_k))
	var cells_h = int(ceil(float(world.h) / agg_k))
	for ly in CHUNK:
		var by = ch.cy * CHUNK + ly
		if by >= cells_h:
			break
		for lx in CHUNK:
			var bx = ch.cx * CHUNK + lx
			if bx >= cells_w:
				break
			var t = world.terrain[by * world.w + bx] if agg_k == 1 else _dominant(bx, by)
			if t == ObsWorld.T.NONE:
				continue
			_glyph(ch, ObsWorld.T_KEY[t], Vector2(lx * c, ly * c), c)


## Dominant class inside an aggregate block (most tiles; ties by salience).
func _dominant(bx: int, by: int) -> int:
	var hist := PackedInt32Array()
	hist.resize(ObsWorld.T_KEY.size())
	for y in range(by * agg_k, mini(world.h, (by + 1) * agg_k)):
		for x in range(bx * agg_k, mini(world.w, (bx + 1) * agg_k)):
			hist[world.terrain[y * world.w + x]] += 1
	var best = 0
	for t in range(1, hist.size()):
		if hist[t] > hist[best] or (hist[t] == hist[best] and hist[t] > 0 and ObsWorld.T_PRIORITY[t] > ObsWorld.T_PRIORITY[best]):
			best = t
	return best


# ---------------------------------------------------------------- overlays
func _draw_overlay_chunk(ch: Chunk) -> void:
	if overlay == "":
		return
	var info: Dictionary = world.overlays().get(overlay, {})
	if info.is_empty():
		return
	var legend: Array = info["legend"]
	var c = cell_px()
	var gap = maxi(1, c / CELL)
	var cells_w = int(ceil(float(world.w) / agg_k))
	var cells_h = int(ceil(float(world.h) / agg_k))
	var bw = int(ceil(float(world.w) / pop_bucket))
	for ly in CHUNK:
		var by = ch.cy * CHUNK + ly
		if by >= cells_h:
			break
		for lx in CHUNK:
			var bx = ch.cx * CHUNK + lx
			if bx >= cells_w:
				break
			var tx = bx * agg_k
			var ty = by * agg_k
			var tier = -1
			if overlay == "population":
				if pop_counts.size() > 0:
					tier = ObsWorld.population_tier(pop_counts[(ty / pop_bucket) * bw + tx / pop_bucket])
			else:
				tier = world.overlay_tier(overlay, tx, ty)
			if tier < 0 or tier >= legend.size():
				continue
			var r = Rect2(lx * c, ly * c, c - gap, c - gap)
			ch.draw_rect(r, cat.pal(legend[tier][0]))
			if overlay == "territory" and tier == 1:
				# contested: shape, not colour alone (a black bar across the cell)
				ch.draw_rect(Rect2(r.position + Vector2(0, (c - gap) / 2 - gap / 2), Vector2(c - gap, gap)), Color.BLACK)


# ---------------------------------------------------------------- evidence / wildlife
func _visible_cells() -> Rect2i:
	var a = view_to_tile(Vector2.ZERO)
	var b = view_to_tile(view_size)
	return Rect2i(a.x / agg_k - 1, a.y / agg_k - 1, (b.x - a.x) / agg_k + 3, (b.y - a.y) / agg_k + 3)


func _draw_evidence(ci: CanvasItem) -> void:
	var c = cell_px()
	var vis = _visible_cells()
	var seen := {}
	for ev in world.evidence:
		var cx = int(ev["tx"]) / agg_k
		var cy = int(ev["ty"]) / agg_k
		var k = cy * 100000 + cx
		if seen.has(k) or not vis.has_point(Vector2i(cx, cy)):
			continue
		seen[k] = true
		ci.draw_rect(Rect2(cx * c, cy * c, c, c), Color.BLACK)
		_glyph(ci, ev["key"], Vector2(cx * c, cy * c), c)


## Representative per occupied cell: the selected animal if present, else the most
## salient species, then the lowest ID. Every entity still exists in the snapshot.
func cell_groups() -> Dictionary:
	var groups := {}
	for i in world.e_id.size():
		var cx = world.e_tx[i] / agg_k
		var cy = world.e_ty[i] / agg_k
		var k = cy * 100000 + cx
		var g = groups.get(k)
		if g == null:
			groups[k] = {"best": i, "n": 1, "cx": cx, "cy": cy}
			continue
		g["n"] += 1
		var b = g["best"]
		if world.e_id[b] == selected_id:
			continue
		if world.e_id[i] == selected_id:
			g["best"] = i
			continue
		var si = SALIENCE.get(world.e_key[i], 0)
		var sb = SALIENCE.get(world.e_key[b], 0)
		if si > sb or (si == sb and world.e_id[i] < world.e_id[b]):
			g["best"] = i
	return groups


func _draw_entities(ci: CanvasItem) -> void:
	var c = cell_px()
	var vis = _visible_cells()
	var backing = cat.pal("water_backing")
	var marker = cat.pal("rock")
	var px = maxi(1, c / CELL)
	drawn_entities = 0
	var groups = cell_groups()
	var keys = groups.keys()
	keys.sort()
	for k in keys:
		var g = groups[k]
		if not vis.has_point(Vector2i(g["cx"], g["cy"])):
			continue
		var i = g["best"]
		var p = Vector2(g["cx"] * c, g["cy"] * c)
		var f = world.e_flags[i]
		ci.draw_rect(Rect2(p, Vector2(c, c)), backing if f & ObsWorld.F_WATER else Color.BLACK)
		var vc = null
		if f & (ObsWorld.F_ALBINO | ObsWorld.F_MELANIC):
			vc = cat.variant_color(world.e_key[i], (f & ObsWorld.F_ALBINO) != 0, (f & ObsWorld.F_MELANIC) != 0)
		_glyph(ci, world.e_key[i], p, c, (f & ObsWorld.F_MIRROR) != 0, vc)
		if g["n"] > 1:
			# crowd marker: one native pixel in the top-right padding
			ci.draw_rect(Rect2(p + Vector2(c - px, 0), Vector2(px, px)), marker)
		drawn_entities += 1


func _draw_selection(ci: CanvasItem) -> void:
	var cellpos = Vector2i(-1, -1)
	if selected_id != 0:
		var i = world.e_id.find(selected_id)
		if i >= 0:
			cellpos = Vector2i(world.e_tx[i] / agg_k, world.e_ty[i] / agg_k)
	elif selected_tile.x >= 0:
		cellpos = selected_tile / agg_k
	if cellpos.x < 0:
		return
	var c = cell_px()
	var px = maxi(1, c / CELL)
	var r = Rect2(cellpos.x * c - px, cellpos.y * c - px, c + px * 2, c + px * 2)
	var col = cat.pal("light")
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, px)), col)
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - px), Vector2(r.size.x, px)), col)
	ci.draw_rect(Rect2(r.position, Vector2(px, r.size.y)), col)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - px, 0), Vector2(px, r.size.y)), col)


## Entities (snapshot indices) in the cell containing `tile` at the current scale.
func occupants_at(tile: Vector2i) -> Array:
	var out = []
	var cx = tile.x / agg_k
	var cy = tile.y / agg_k
	for i in world.e_id.size():
		if world.e_tx[i] / agg_k == cx and world.e_ty[i] / agg_k == cy:
			out.append(world.e_id[i])
	out.sort()
	return out
