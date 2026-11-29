extends Control
## End-of-run results panel (spec 9.4).

signal new_run_requested
signal menu_requested

var l_title: Label
var l_body: Label


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	l_title = UITheme.label("", UITheme.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	l_title.position = Vector2(0, 40)
	l_title.size = Vector2(640, 11)
	add_child(l_title)
	l_body = UITheme.label("")
	l_body.position = Vector2(180, 62)
	l_body.size = Vector2(300, 200)
	l_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l_body)
	var row = HBoxContainer.new()
	row.position = Vector2(220, 300)
	row.size = Vector2(200, 0)
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var nb = UITheme.button("New Run")
	nb.custom_minimum_size = Vector2(90, 0)
	nb.pressed.connect(func(): new_run_requested.emit())
	row.add_child(nb)
	var mb = UITheme.button("Main Menu")
	mb.custom_minimum_size = Vector2(90, 0)
	mb.pressed.connect(func(): menu_requested.emit())
	row.add_child(mb)
	visible = false


func open(victory: bool, eco) -> void:
	l_title.text = "APEX DOMINANCE" if victory else "YOUR RUN ENDED"
	var secs = int(floor(eco.sim_time))
	var g = eco.growth
	var pc: Dictionary = eco.player_consumed
	var lines = []
	lines.append("Survived       %02d:%02d" % [secs / 60, secs % 60])
	lines.append("Stage          %s" % g.stage().stage_name)
	lines.append("Total XP       %d" % g.xp)
	lines.append("Fish eaten     %d" % pc.get("fish", 0))
	lines.append("Gazelle eaten  %d" % pc.get("gazelle", 0))
	lines.append("Zebra eaten    %d" % pc.get("zebra", 0))
	lines.append("Rivals eaten   %d" % pc.get("rival_croc", 0))
	lines.append("Prey killed    %d" % eco.player_kills)
	lines.append("Dominant croc  %s" % ("DEFEATED" if victory else ("alive, HP %d/%d" % [roundi(eco.boss.hp), roundi(eco.boss.max_hp)] if eco.boss else "-")))
	var ad = eco.adaptations.names()
	lines.append("Adaptations    %s" % (", ".join(ad) if ad.size() > 0 else "none"))
	lines.append("Seed           %d" % eco.seed_value)
	if not victory:
		lines.append("Death cause    %s" % eco.death_cause)
	l_body.text = "\n".join(lines)
	visible = true
