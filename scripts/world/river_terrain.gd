extends Node2D
## Minimal line-art river (retro visual pass).
##   Black everywhere; a smooth 1 px bank line and a dotted deep/shallow edge traced
##   along the analytic river curve (the same curve TerrainQuery's 8 px tiles are
##   classified from, so the line never strays more than half a tile from the
##   gameplay edge); sparse drifting dashes on deep tiles, fine dots on shallow
##   tiles. Reeds are short strokes; the dominant croc's bank marks are amber.

@export var cfg: BalanceConfig

const PHASE_TIME := 0.6

var _bank: PackedVector2Array = PackedVector2Array()      # (pos, size) pairs
var _edge_dots: PackedVector2Array = PackedVector2Array()
var _deep_marks: PackedVector2Array = PackedVector2Array()
var _shallow_dots: PackedVector2Array = PackedVector2Array()
var _phase: int = 0
var boss_home: Vector2 = Vector2.INF        # generated worlds set this
var sandbanks: PackedVector2Array = PackedVector2Array()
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


func rebuild() -> void:
	_bank.clear(); _edge_dots.clear(); _deep_marks.clear(); _shallow_dots.clear()
	_build()
	queue_redraw()


func _build() -> void:
	if TerrainQuery.cfg == null:
		return
	var c := TerrainQuery.cfg
	var ts := c.tile_size
	# smooth pixel lines: one run per pixel row, joined horizontally where the
	# curve moves more than 1 px between rows so the line never breaks
	for side in [-1.0, 1.0]:
		var prev_b := INF
		var row := 0
		for y in int(c.world_size.y):
			var cx := TerrainQuery.center_x(y + 0.5)
			var bx := roundf(cx + side * TerrainQuery.wet_half(y + 0.5))
			var x0 := bx
			var x1 := bx
			if prev_b != INF:
				if bx > prev_b + 1.0: x0 = prev_b + 1.0
				elif bx < prev_b - 1.0: x1 = prev_b - 1.0
			_bank.append(Vector2(x0, y)); _bank.append(Vector2(x1 - x0 + 1.0, 1.0))
			prev_b = bx
			if row % 3 == 0:
				_edge_dots.append(Vector2(roundf(cx + side * TerrainQuery.deep_half(y + 0.5)), y))
			row += 1
	for ty in TerrainQuery.rows():
		for tx in TerrainQuery.cols():
			var t := TerrainQuery.tile_at(tx, ty)
			var x0 := tx * ts
			var y0 := ty * ts
			if t == TerrainQuery.DEEP:
				if (tx + (ty % 2) * 2) % 4 == 0 and ty % 2 == 0 \
						and TerrainQuery.tile_at(tx + 1, ty) == TerrainQuery.DEEP:
					_deep_marks.append(Vector2(x0 + 1, y0 + 3))
			elif t == TerrainQuery.SHALLOW and (tx + ty) % 2 == 0:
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
		draw_rect(Rect2(_bank[i], _bank[i + 1]), P.BLUE)
	# reeds: short vertical strokes
	for r in TerrainQuery.reeds:
		var x := int(r.position.x) + 1
		while x < int(r.end.x):
			var h := 3 + (x * 7) % 3
			var y0 := int(r.position.y) + (x * 5) % 6
			draw_rect(Rect2(x, y0, 1, h), P.OLIVE)
			draw_rect(Rect2(x + 1, y0 + 7, 1, h - 1), P.OLIVE)
			x += 4
	# dominant crocodile territory: three amber bank ticks around its home
	var home: Vector2 = boss_home if boss_home != Vector2.INF else TerrainQuery.cfg.boss_home
	for i in 3:
		var y := home.y - 64.0 + i * 56.0
		var side := -1.0 if i % 2 == 0 else 1.0
		var x0 := TerrainQuery.center_x(y) + side * (TerrainQuery.wet_half(y) + 6.0)
		draw_rect(Rect2(x0 - 2, y, 5, 1), P.AMBER)
		draw_rect(Rect2(x0, y - 2, 1, 5), P.AMBER)
	# sandbanks: sparse bank-colour pixels on dry ground beside the water
	for sb in sandbanks:
		for k in 4:
			draw_rect(Rect2(sb + Vector2((k % 2) * 4 - 2, (k / 2) * 3 - 1), Vector2(1, 1)), P.BLUE)
