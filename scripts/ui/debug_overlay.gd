extends Control
## Development-only debug overlay (spec 11). F3 text, F4 world debug draw.
## Disabled in release exports (OS.is_debug_build()).

var eco
var show_text: bool = false
var label: Label


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = UITheme.label("", UITheme.CREAM)
	label.position = Vector2(8, 44)
	label.size = Vector2(300, 260)
	add_child(label)
	visible = false


func _process(_d: float) -> void:
	if not visible or eco == null or not is_instance_valid(eco) or eco.player == null:
		return
	var p: Crocodile = eco.player
	var counts = {"fish": 0, "gazelle": 0, "zebra": 0, "croc": 0}
	for a in eco.animals:
		if a.alive and not a.is_player:
			counts[String(a.species)] = counts.get(String(a.species), 0) + 1
	var near: Animal = null
	var nd = INF
	for a in eco.animals:
		if a.alive and not a.is_player:
			var d = a.global_position.distance_to(p.global_position)
			if d < nd:
				nd = d
				near = a
	var lines = []
	lines.append("seed %d  t %.1f" % [eco.seed_value, eco.sim_time])
	lines.append("act %s  terrain %s  sub %s" % [p.action_name(), TerrainQuery.NAMES[p.terrain], p.submerged])
	lines.append("HP %.1f/%.0f  ST %.1f/%.0f  XP %d  %s" % [p.hp, p.max_hp, p.stamina, p.max_stamina, eco.growth.xp, eco.growth.stage().stage_name])
	lines.append("grip %.1f res %.1f bite %.1f" % [p.grip, p.resistance, p.bite_damage])
	lines.append("living fish %d gaz %d zeb %d croc %d" % [counts["fish"], counts["gazelle"], counts["zebra"], counts["croc"]])
	lines.append("carcasses %d  npc kills %d  npc meals %d" % [eco.carcasses.size(), eco.npc_kills, eco.npc_meals])
	if p.grapple:
		lines.append("grapple ratio %.2f %s" % [p.grapple.ratio, "CONTROLLED" if p.grapple.controlled else "CONTESTED"])
	if near:
		var st = near.controller.state_name() if near.controller and near.controller.has_method("state_name") else "-"
		lines.append("nearest %s#%d %s d=%.0f" % [near.species, near.entity_id, st, nd])
		if near.awareness > 0.0:
			lines.append("its detection range on you %.1f" % Perception.effective_range(near, p))
	label.text = "\n".join(lines)
