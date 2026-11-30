extends Node2D
## Draws contextual symbols (one 1-bit 7x7 mask, one palette colour each) 3 px above
## the sprite, plus the inspector's selection bracket. Lower-priority icons that would
## overlap a higher one are skipped rather than pushed or stacked.

var pres

const MASKS := {
	&"q": [".###...", "#...#..", "...#...", "..#....", "..#....", ".......", "..#...."],
	&"bang": ["..#....", "..#....", "..#....", "..#....", "..#....", ".......", "..#...."],
	&"drop": ["...#...", "...#...", "..###..", ".#####.", ".#####.", "..###..", "......."],
	&"z": ["#####..", "...#...", "..#....", ".#.....", "#####..", ".......", "......."],
	&"food": [".#.#.#.", ".#.#.#.", ".#####.", "...#...", "...#...", ".......", "......."],
	&"injury": [".......", "...#...", "...#...", ".#####.", "...#...", "...#...", "......."],
	&"contest": ["#.....#", ".#...#.", "..#.#..", ".#...#.", "#.....#", ".......", "......."],
	&"growth": [".......", "...#...", "..#.#..", ".#...#.", "#.....#", ".......", "......."],
}


func _color(kind: StringName) -> Color:
	match kind:
		&"bang", &"contest": return Palette.AMBER
		&"drop": return Palette.BLUE
		&"z": return Palette.MUTED
		&"food": return Palette.TAN
		&"injury": return Palette.RED
	return Palette.CREAM


static func half_extent(a: Animal) -> float:
	if a.sprite and a.sprite.texture:
		var w = a.sprite.texture.get_width() / float(a.sprite.hframes)
		var h = float(a.sprite.texture.get_height())
		return maxf(w, h) * 0.5 - 2.0
	return a.radius


func _draw() -> void:
	if pres == null:
		return
	var placed: Array = []   # Rect2 of drawn icons
	var order = pres.cues.icons.keys()
	order.sort_custom(func(x, y): return int(pres.cues.icons[x]["pri"]) > int(pres.cues.icons[y]["pri"]))
	if pres.layers["icons"]:
		for id in order:
			var a: Animal = pres.animal(id)
			if a == null:
				continue
			var ic = pres.cues.icons[id]
			var top = a.global_position + Vector2(-3, -_extent_y(a) - 3 - 7)
			top = top.round()
			var r = Rect2(top, Vector2(7, 7))
			var clash = false
			for q in placed:
				if q.intersects(r):
					clash = true
					break
			if clash:
				continue
			placed.append(r)
			var mask: Array = MASKS[ic["kind"]]
			var col = _color(ic["kind"])
			for y in mask.size():
				var row: String = mask[y]
				for x in row.length():
					if row[x] == "#":
						draw_rect(Rect2(top + Vector2(x, y), Vector2(1, 1)), col)
	# selection bracket: only while the selected animal is actually visible
	if pres.selected_id > 0:
		var s: Animal = pres.animal(pres.selected_id)
		if s and pres.obs.can_see(s) and not pres.cues.player_in_combat():
			var e = int(ceil(half_extent(s))) + 3
			var c = s.global_position.round()
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					var corner = c + Vector2(sx * e, sy * e)
					draw_rect(Rect2(corner.x - (1 if sx > 0 else 0), corner.y, 2, 1), Palette.CREAM)
					draw_rect(Rect2(corner.x, corner.y - (1 if sy > 0 else 0), 1, 2), Palette.CREAM)


func _extent_y(a: Animal) -> float:
	return half_extent(a) * 0.8 + 1.0
