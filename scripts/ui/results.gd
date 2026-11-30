extends Control
## End-of-run results panel (spec 9.4).

signal new_run_requested
signal menu_requested
signal replay_requested

var seed_text: String = ""
var b_copy: Button

var l_title: Label
var l_body: Label
var l_vals: Label


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim = ColorRect.new()
	dim.color = Palette.BLACK
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	l_title = UITheme.label("", UITheme.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	l_title.position = Vector2(0, 40)
	l_title.size = Vector2(640, 11)
	add_child(l_title)
	l_body = UITheme.label("", UITheme.MUTED)
	l_body.position = Vector2(170, 62)
	l_body.size = Vector2(100, 200)
	add_child(l_body)
	l_vals = UITheme.label("")
	l_vals.position = Vector2(274, 62)
	l_vals.size = Vector2(250, 200)
	l_vals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l_vals)
	var row = HBoxContainer.new()
	row.position = Vector2(120, 300)
	row.size = Vector2(400, 0)
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var nb = UITheme.button("New Run")
	nb.custom_minimum_size = Vector2(90, 0)
	nb.pressed.connect(func(): new_run_requested.emit())
	row.add_child(nb)
	var rb = UITheme.button("Replay Seed")
	rb.custom_minimum_size = Vector2(90, 0)
	rb.pressed.connect(func(): replay_requested.emit())
	row.add_child(rb)
	b_copy = UITheme.button("Copy Seed")
	b_copy.custom_minimum_size = Vector2(90, 0)
	b_copy.pressed.connect(func():
		DisplayServer.clipboard_set(seed_text)
		b_copy.text = "Copied")
	row.add_child(b_copy)
	var mb = UITheme.button("Main Menu")
	mb.custom_minimum_size = Vector2(90, 0)
	mb.pressed.connect(func(): menu_requested.emit())
	row.add_child(mb)
	visible = false


func open(victory: bool, eco) -> void:
	l_title.text = "APEX DOMINANCE" if victory else "YOUR RUN ENDED"
	var secs = int(floor(eco.player_time()))
	var wsecs = int(floor(eco.sim_time))
	var g = eco.growth
	var pc: Dictionary = eco.player_consumed
	var rows = []
	rows.append(["Survived", "%02d:%02d" % [secs / 60, secs % 60]])
	rows.append(["World age", "%02d:%02d" % [wsecs / 60, wsecs % 60]])
	rows.append(["Stage", g.stage().stage_name])
	rows.append(["Total XP", str(g.xp)])
	rows.append(["Fish eaten", str(pc.get("fish", 0))])
	rows.append(["Gazelle eaten", str(pc.get("gazelle", 0))])
	rows.append(["Zebra eaten", str(pc.get("zebra", 0))])
	rows.append(["Rivals eaten", str(pc.get("rival_croc", 0))])
	var other = 0
	for k in pc.keys():
		if not String(k) in ["fish", "gazelle", "zebra", "rival_croc"]:
			other += int(pc[k])
	if other > 0:
		rows.append(["Other wildlife eaten", str(other)])
	rows.append(["Prey killed", str(eco.player_kills)])
	rows.append(["Dominant croc", "DEFEATED" if victory else ("alive, HP %d/%d" % [roundi(eco.boss.hp), roundi(eco.boss.max_hp)] if eco.boss else "-")])
	var ad = eco.adaptations.names()
	rows.append(["Seed", eco.seed_text])
	seed_text = eco.seed_text
	b_copy.text = "Copy Seed"
	if not victory:
		rows.append(["Death cause", eco.death_cause])
	rows.append(["Adaptations", ", ".join(ad) if ad.size() > 0 else "none"])
	var ks = []
	var vs = []
	for r in rows:
		ks.append(r[0])
		vs.append(r[1])
	l_body.text = "\n".join(ks)
	l_vals.text = "\n".join(vs)
	visible = true
