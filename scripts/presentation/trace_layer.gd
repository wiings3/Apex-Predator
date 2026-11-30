extends Node2D
## Draws physical traces under the animals: hard 1-px marks, discrete aging, viewport
## culled and capped. Rendering never changes the records.

var pres


func _draw() -> void:
	if pres == null or not pres.layers["traces"]:
		return
	var eco = pres.eco
	var pc: PresentationConfig = pres.pc
	var rect: Rect2 = pres.obs.view_rect.grow(8.0)
	var now: float = eco.sim_time
	var drawn = 0
	for kind in [&"remains", &"wound", &"wake", &"track"]:
		var list: Array = eco.traces.marks[kind]
		var cap = int(pc.visible_caps.get(kind, 12))
		var n = 0
		# newest first when dense
		for i in range(list.size() - 1, -1, -1):
			if n >= cap or drawn >= pc.visible_trace_cap:
				break
			var m = list[i]
			var p: Vector2 = m["pos"]
			if pres.obs.view_valid and not rect.has_point(p):
				continue
			var age = (now - float(m["t"])) / float(m["life"])
			if age >= 1.0:
				continue
			n += 1
			drawn += 1
			match kind:
				&"track":
					var o = Vector2(m["dir"]).orthogonal().round()
					var c = Palette.MUTED if age < 0.5 else Palette.NAVY
					draw_rect(Rect2(p + o, Vector2(1, 1)), c)
					draw_rect(Rect2(p - o + Vector2(m["dir"]).round(), Vector2(1, 1)), c)
				&"wake":
					var r = 1 + int(age * 3.0)   # discrete expanding arcs
					var c2 = Palette.BLUE if age < 0.5 else Palette.NAVY
					draw_rect(Rect2(p + Vector2(-r, -1), Vector2(1, 1)), c2)
					draw_rect(Rect2(p + Vector2(r, -1), Vector2(1, 1)), c2)
					if r > 1:
						draw_rect(Rect2(p + Vector2(-1, -r), Vector2(2, 1)), c2)
				&"wound":
					draw_rect(Rect2(p, Vector2(1, 1)), Palette.RED if age < 0.5 else Palette.MUTED)
				&"remains":
					var c3 = Palette.MUTED
					draw_rect(Rect2(p + Vector2(-2, 0), Vector2(2, 1)), c3)
					draw_rect(Rect2(p + Vector2(1, -1), Vector2(1, 2)), c3)
					draw_rect(Rect2(p + Vector2(0, 2), Vector2(3, 1)), c3)
