extends Node2D
## Draws the authored river exactly from TerrainQuery's 8 px tile grid (spec 2.1, 3.1).
## Black land, contiguous deep water, lighter shallows, broken sandy shoreline,
## decorative reeds and the dominant crocodile's bank markings.

@export var cfg: BalanceConfig
const DEEP := Color("#142936")
const SHALLOW := Color("#244655")
const SAND := Color("#9B845B")
const REED := Color("#526747")
const AMBER := Color("#E0B76D")


func _ready() -> void:
	if cfg and TerrainQuery.cfg == null:
		TerrainQuery.setup(cfg)
	queue_redraw()


func _draw() -> void:
	if TerrainQuery.cfg == null:
		return
	var ts = TerrainQuery.cfg.tile_size
	draw_rect(Rect2(Vector2.ZERO, TerrainQuery.cfg.world_size), Color.BLACK)
	for ty in TerrainQuery.rows():
		var tx = 0
		while tx < TerrainQuery.cols():
			var t = TerrainQuery.tile_at(tx, ty)
			var start = tx
			while tx < TerrainQuery.cols() and TerrainQuery.tile_at(tx, ty) == t:
				tx += 1
			if t != TerrainQuery.LAND:
				draw_rect(Rect2(start * ts, ty * ts, (tx - start) * ts, ts), DEEP if t == TerrainQuery.DEEP else SHALLOW)
	# broken sandy shoreline on land tiles touching shallows
	for ty in TerrainQuery.rows():
		for tx in TerrainQuery.cols():
			if TerrainQuery.tile_at(tx, ty) != TerrainQuery.LAND:
				continue
			var wl = TerrainQuery.tile_at(tx - 1, ty) == TerrainQuery.SHALLOW and tx > 0
			var wr = TerrainQuery.tile_at(tx + 1, ty) == TerrainQuery.SHALLOW and tx < TerrainQuery.cols() - 1
			if (ty * 7 + tx) % 3 == 0:
				continue  # broken line
			if wl:
				draw_rect(Rect2(tx * ts, ty * ts + 1, 1, ts - 3), SAND)
			if wr:
				draw_rect(Rect2(tx * ts + ts - 1, ty * ts + 2, 1, ts - 3), SAND)
	# reeds: short vertical strokes
	for r in TerrainQuery.reeds:
		var x = int(r.position.x)
		while x < int(r.end.x):
			var h = 3 + (x * 13) % 4
			var y0 = int(r.position.y) + (x * 7) % 5
			draw_rect(Rect2(x, y0, 1, h), REED)
			draw_rect(Rect2(x + 1, y0 + 6, 1, h), REED)
			x += 3
	# dominant crocodile territory: three amber bank markings, y 700-840
	var home = TerrainQuery.cfg.boss_home
	for i in 3:
		var y = 712.0 + i * 56.0
		var side = -1.0 if i % 2 == 0 else 1.0
		var x0 = TerrainQuery.center_x(y) + side * (TerrainQuery.cfg.shallow_half_width + 6.0)
		draw_rect(Rect2(x0 - 1, y - 3, 3, 1), AMBER)
		draw_rect(Rect2(x0, y - 2, 1, 5), AMBER.darkened(0.25))
		draw_rect(Rect2(x0 - 2, y + 2, 2, 1), AMBER)
