extends Node2D
## Minimal line-art river (retro visual pass). Drawn from TerrainQuery's 8 px tile
## grid so visuals always match gameplay terrain:
##   black everywhere, a solid bank line where water meets land, a dotted line at
##   the deep/shallow edge, sparse drifting dashes on deep water and fine dots on
##   the shallows. Reeds are short strokes; the dominant croc's bank marks are amber.

@export var cfg: BalanceConfig

const PHASE_TIME := 0.6

var _bank: PackedVector2Array = PackedVector2Array()      # pairs of points
var _edge_dots: PackedVector2Array = PackedVector2Array()
var _deep_marks: PackedVector2Array = PackedVector2Array()
var _shallow_dots: PackedVector2Array = PackedVector2Array()
var _phase: int = 0
var _t: float = 0.0


func _ready() -> void:
	if cfg and TerrainQuery.cfg == null:
		TerrainQuery.setup(cfg)
	_build()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _t >= PHASE_TIME:
		_t -= PHASE_TIME
		_phase = (_phase + 1) % 2
		queue_redraw()


func _build() -> void:
	if TerrainQuery.cfg == null:
		return
	var ts := TerrainQuery.cfg.tile_size
	var cols := TerrainQuery.cols()
	var rows := TerrainQuery.rows()
	for ty in rows:
		for tx in cols:
			var t := TerrainQuery.tile_at(tx, ty)
			if t == TerrainQuery.LAND:
				continue
			var x0 := tx * ts
			var y0 := ty * ts
			# bank line where water touches land (tile-stepped)
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = tx + d.x
				var ny: int = ty + d.y
				if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
					continue
				var nt := TerrainQuery.tile_at(nx, ny)
				var a := Vector2.ZERO
				var b := Vector2.ZERO
				if d.x == -1: a = Vector2(x0, y0); b = Vector2(x0, y0 + ts)
				elif d.x == 1: a = Vector2(x0 + ts - 1, y0); b = Vector2(x0 + ts - 1, y0 + ts)
				elif d.y == -1: a = Vector2(x0, y0); b = Vector2(x0 + ts, y0)
				else: a = Vector2(x0, y0 + ts - 1); b = Vector2(x0 + ts, y0 + ts - 1)
				if nt == TerrainQuery.LAND:
					_bank.append(a); _bank.append(b)
				elif t == TerrainQuery.DEEP and nt == TerrainQuery.SHALLOW:
					# dotted deep/shallow edge: every other pixel
					var steps := int(a.distance_to(b))
					var dir := (b - a).normalized()
					for i in range(0, steps, 2):
						_edge_dots.append(a + dir * i)
			if t == TerrainQuery.DEEP:
				# sparse staggered dashes
				if (tx + (ty % 2) * 2) % 4 == 0 and ty % 2 == 0:
					_deep_marks.append(Vector2(x0 + 1, y0 + 3))
			elif (tx + ty) % 2 == 0:
				_shallow_dots.append(Vector2(x0 + 3, y0 + 3))


func _draw() -> void:
	if TerrainQuery.cfg == null:
		return
	var P := Palette
	draw_rect(Rect2(Vector2.ZERO, TerrainQuery.cfg.world_size), P.BLACK)
	var sh := Vector2(_phase * 2, 0)
	for p in _deep_marks:
		draw_rect(Rect2(p + sh, Vector2(3, 1)), P.NAVY)
	for p in _shallow_dots:
		draw_rect(Rect2(p, Vector2(1, 1)), P.NAVY)
	for p in _edge_dots:
		draw_rect(Rect2(p, Vector2(1, 1)), P.NAVY)
	for i in range(0, _bank.size(), 2):
		var a := _bank[i]
		var b := _bank[i + 1]
		draw_rect(Rect2(a, Vector2(maxf(1.0, b.x - a.x), maxf(1.0, b.y - a.y))), P.BLUE)
	# reeds: short vertical strokes
	for r in TerrainQuery.reeds:
		var x := int(r.position.x) + 1
		while x < int(r.end.x):
			var h := 3 + (x * 7) % 3
			var y0 := int(r.position.y) + (x * 5) % 6
			draw_rect(Rect2(x, y0, 1, h), P.OLIVE)
			draw_rect(Rect2(x + 1, y0 + 7, 1, h - 1), P.OLIVE)
			x += 4
	# dominant crocodile territory: three amber bank ticks, y 700-840
	for i in 3:
		var y := 712.0 + i * 56.0
		var side := -1.0 if i % 2 == 0 else 1.0
		var x0 := TerrainQuery.center_x(y) + side * (TerrainQuery.cfg.shallow_half_width + 6.0)
		draw_rect(Rect2(x0 - 2, y, 5, 1), P.AMBER)
		draw_rect(Rect2(x0, y - 2, 1, 5), P.AMBER)
