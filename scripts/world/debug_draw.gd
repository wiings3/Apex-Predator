extends Node2D
## F4 world debug draw: bite query, awareness circles, terrain centre, grapple links.

var eco
var enabled: bool = false


func _process(_d: float) -> void:
	if enabled:
		queue_redraw()


func _draw() -> void:
	if not enabled or eco == null or not is_instance_valid(eco):
		return
	for a in eco.animals:
		if not a.alive:
			continue
		if a.awareness > 0.0:
			draw_arc(a.global_position, a.awareness, 0, TAU, 32, Color(0.47, 0.49, 0.46, 0.4), 1.0)
		draw_rect(Rect2(a.global_position - Vector2(1, 1), Vector2(2, 2)), Color("#E0B76D") if a.terrain == TerrainQuery.DEEP else Color("#C65D4F"))
		if a is Crocodile and a.bite_reach > 0.0:
			var r = a.bite_reach
			var c = a.snout_pos() + a.facing_vec() * (r * 0.5)
			draw_arc(c, r * 0.5 + 2.0, 0, TAU, 16, Color(0.9, 0.9, 0.8, 0.6), 1.0)
	for l in eco.grapples.links:
		draw_line(l.holder.global_position, l.victim.global_position, Color(1, 1, 1, 0.7), 1.0)
