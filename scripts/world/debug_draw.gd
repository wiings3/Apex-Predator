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
	# habitat anchors (Ecosystem Spec 13.1): grass/aquatic arcs scale with stock
	if eco.habitat:
		for s in eco.habitat.sites:
			var col = Palette.OLIVE
			match s.kind:
				&"aquatic": col = Palette.BLUE
				&"rest": col = Palette.MUTED
				&"deep": col = Palette.NAVY
				&"drink": col = Palette.CREAM
			draw_arc(s.pos, s.radius, 0, TAU, 20, Color(col, 0.5), 1.0)
			if s.cap > 0.0:
				draw_arc(s.pos, maxf(1.0, s.radius * s.frac()), 0, TAU, 16, Color(col, 0.9), 1.0)
			for i in s.slot_pos.size():
				draw_rect(Rect2(s.slot_pos[i] - Vector2(1, 1), Vector2(3, 3)), Palette.RED if s.slot_holder[i] else Palette.CREAM)
		for g in eco.habitat.gates:
			draw_rect(Rect2(g.pos - Vector2(3, 3), Vector2(6, 6)), Palette.AMBER, false, 1.0)
	# generated-world preview (Procedural World Spec 3.5): centreline anchors, bands,
	# territory candidates, boss home, reeds, sandbanks
	if eco.layout:
		var L = eco.layout
		for i in range(1, L.anchors.size()):
			draw_line(L.anchors[i - 1], L.anchors[i], Color(Palette.MUTED, 0.6), 1.0)
		for an in L.anchors:
			draw_rect(Rect2(an - Vector2(2, 2), Vector2(4, 4)), Palette.CREAM, false, 1.0)
		for y in L.band_y0:
			draw_line(Vector2(0, y), Vector2(eco.cfg.world_size.x, y), Color(Palette.MUTED, 0.25), 1.0)
		for t in L.territory_sites:
			draw_line(t - Vector2(3, 3), t + Vector2(3, 3), Palette.AMBER, 1.0)
			draw_line(t - Vector2(3, -3), t + Vector2(3, -3), Palette.AMBER, 1.0)
		draw_arc(L.boss_home, 135.0, 0, TAU, 48, Color(Palette.RED, 0.6), 1.0)
		for r in L.reeds:
			draw_rect(r, Color(Palette.OLIVE, 0.8), false, 1.0)
		for sb in L.sandbanks:
			draw_arc(sb, 6.0, 0, TAU, 12, Color(Palette.BLUE, 0.8), 1.0)
	if eco.territory:
		for id in eco.territory.claims.keys():
			draw_arc(eco.territory.claims[id]["pos"], eco.eco_cfg.claim_radius, 0, TAU, 32, Color(Palette.AMBER, 0.35), 1.0)
	var sel = eco.get_meta("debug_selected") if eco.has_meta("debug_selected") else null
	if sel and is_instance_valid(sel) and sel.alive:
		draw_arc(sel.global_position, sel.awareness * eco.cfg.scan_factor, 0, TAU, 40, Color(Palette.CREAM, 0.8), 1.0)
		for r in sel.threat_mem:
			var c = EcoMemory.conf(r, eco.sim_time)
			draw_arc(r["pos"], 4.0 + 10.0 * c, 0, TAU, 12, Color(Palette.RED, 0.4 + 0.6 * c), 1.0)
		var ctl = sel.controller
		if ctl and "brain" in ctl and ctl.brain and ctl.brain.intent != &"none":
			draw_line(sel.global_position, ctl.brain.pos, Color(Palette.GREEN, 0.9), 1.0)
		if sel.group:
			for m in sel.group.members:
				if is_instance_valid(m) and m.alive:
					draw_line(m.global_position, sel.group.center, Color(Palette.MUTED, 0.6), 1.0)
