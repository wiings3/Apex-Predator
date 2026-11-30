extends Control
## In-run HUD at logical 640x360 (spec 9.2) plus world-anchored feedback text
## and damage numbers (spec 2.2).

const CONTROLS_TEXT := "WASD Move · Mouse Aim · LMB Bite/Hold · RMB Lunge · Space Submerge · E Roll/Feed"

var eco
var show_controls_pref: bool = false
var growth_notice: String = ""
var growth_notice_time: float = 0.0
var territory_time: float = 0.0
var was_in_territory: bool = false
var fail_texts: Array = []      # {text, t, pos}
var last_fail_time: Dictionary = {}
var numbers: Array = []         # {amount, t, pos, to_player}
var seen_hints: Dictionary = {}

var l_hp: Label
var l_st: Label
var l_xp: Label
var l_goal: Label
var l_timer: Label
var l_controls: Label
var l_hint: Label
var l_state: Label
var l_boss: Label
var l_notice: Label
var l_territory: Label
var float_labels: Array = []


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Minimal HUD: three hairline bars + one muted stage/XP readout, timer top-right.
	l_hp = _lbl(Vector2(-200, -200))
	l_st = _lbl(Vector2(-200, -200))
	l_hp.visible = false
	l_st.visible = false
	l_xp = _lbl(Vector2(72, 4))
	l_xp.add_theme_color_override("font_color", Palette.MUTED)
	l_goal = UITheme.label("", Palette.MUTED)
	l_goal.visible = false
	add_child(l_goal)
	l_timer = UITheme.label("00:00", Palette.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	l_timer.position = Vector2(332, 4)
	l_timer.size = Vector2(302, 11)
	add_child(l_timer)
	l_controls = UITheme.label(CONTROLS_TEXT)
	l_controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l_controls.position = Vector2(8, 330)
	l_controls.size = Vector2(380, 24)
	add_child(l_controls)
	l_hint = UITheme.label("", Palette.MUTED)
	l_hint.position = Vector2(8, 316)
	l_hint.size = Vector2(380, 11)
	add_child(l_hint)
	l_state = UITheme.label("", Palette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	l_state.position = Vector2(170, 340)
	l_state.size = Vector2(300, 11)
	add_child(l_state)
	l_boss = UITheme.label("DOMINANT", Palette.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	l_boss.position = Vector2(176, 4)
	l_boss.size = Vector2(100, 11)
	add_child(l_boss)
	l_notice = UITheme.label("", UITheme.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	l_notice.position = Vector2(170, 24)
	l_notice.size = Vector2(300, 11)
	add_child(l_notice)
	l_territory = UITheme.label("Dominant crocodile territory", Palette.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	l_territory.position = Vector2(170, 36)
	l_territory.size = Vector2(300, 11)
	add_child(l_territory)
	for i in 24:
		var fl = UITheme.label("", UITheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		fl.size = Vector2(80, 11)
		fl.visible = false
		add_child(fl)
		float_labels.append(fl)


func _lbl(p: Vector2) -> Label:
	var l = UITheme.label("")
	l.position = p
	l.size = Vector2(150, 11)
	add_child(l)
	return l


func bind(p_eco) -> void:
	eco = p_eco
	fail_texts.clear()
	numbers.clear()
	last_fail_time.clear()
	seen_hints.clear()
	growth_notice_time = 0.0
	territory_time = 0.0
	was_in_territory = false
	eco.feedback.connect(_on_feedback)
	eco.damage_number.connect(_on_damage_number)


func show_growth(stage_name: String) -> void:
	growth_notice = "GROWN: " + stage_name
	growth_notice_time = 1.5


func _on_feedback(text: String) -> void:
	if eco == null or eco.player == null:
		return
	var now: float = eco.sim_time
	if now - float(last_fail_time.get(text, -99.0)) < eco.cfg.fail_text_rate:
		return
	last_fail_time[text] = now
	fail_texts.append({"text": text, "t": eco.cfg.fail_text_time, "pos": eco.player.global_position})


func _on_damage_number(pos: Vector2, amount: float, to_player: bool) -> void:
	numbers.append({"amount": amount, "t": eco.cfg.damage_number_time, "pos": pos, "to_player": to_player})


func _process(delta: float) -> void:
	if eco == null or not is_instance_valid(eco) or eco.player == null:
		return
	var running: bool = not get_tree().paused and not eco.frozen
	var dt = delta if running else 0.0
	var p: Crocodile = eco.player
	var g = eco.growth
	l_hp.text = "HP %d/%d" % [roundi(p.hp), roundi(p.max_hp)]
	l_st.text = "ST %d/%d" % [roundi(p.stamina), roundi(p.max_stamina)]
	if g.is_max_stage():
		l_xp.text = "APEX %d" % g.xp
	else:
		l_xp.text = "%s %d/%d" % [g.stage().stage_name, g.xp, g.next_threshold()]
	var secs = int(floor(eco.player_time()))
	l_timer.text = "%02d:%02d" % [secs / 60, secs % 60]
	# Controls are not shown permanently; available from the pause menu toggle.
	l_controls.visible = show_controls_pref
	# context hints (first encounters)
	var hint = ""
	if p.alive:
		if p.act == Crocodile.Act.GRAPPLE_VICTIM:
			hint = ""
		elif p.is_holding():
			hint = _hint_once("hold", "Hold LMB · WASD Drag · E Roll · Release LMB")
		elif p.act == Crocodile.Act.FREE and eco.nearest_carcass(p.global_position, p.radius + eco.cfg.feed_range_bonus, p) != null:
			hint = _hint_once("feed", "Hold E — Feed")
		elif p.terrain == TerrainQuery.DEEP and not p.submerged and eco.sim_time > 1.0:
			hint = _hint_once("sub", "SPACE — Submerge")
	l_hint.text = hint
	l_hint.position.y = 316 if l_controls.visible else 344
	# bottom-center state
	var st = ""
	match p.act:
		Crocodile.Act.GRAPPLE_HOLDER:
			st = "GRAPPLING — " + ("CONTROLLED" if p.grapple and p.grapple.controlled else "CONTESTED")
		Crocodile.Act.GRAPPLE_VICTIM:
			st = "GRABBED — LMB / E to struggle"
		Crocodile.Act.FEEDING:
			st = "FEEDING %d%%" % int(100.0 * p.feed_progress / maxf(p.act_duration, 0.01))
		_:
			if p.submerged:
				st = "SUBMERGED"
	var cds = []
	if p.since_lunge_start < eco.cfg.lunge_cooldown:
		cds.append("Lunge %.1f" % (eco.cfg.lunge_cooldown - p.since_lunge_start))
	if p.is_holding() and p.since_roll_start < eco.cfg.roll_cooldown:
		cds.append("Roll %.1f" % (eco.cfg.roll_cooldown - p.since_roll_start))
	if not cds.is_empty():
		st = (st + "   " if st != "" else "") + "  ".join(cds)
	l_state.text = st
	l_state.position.y = 344 if not l_controls.visible else 300
	# boss bar
	var b: Animal = eco.boss
	var show_boss = b != null and b.alive and p.global_position.distance_to(b.global_position) <= eco.cfg.boss_bar_range
	l_boss.visible = show_boss
	# territory message
	var in_terr = p.global_position.distance_to(eco.boss.home if eco.boss else eco.cfg.boss_home) <= eco.cfg.boss_territory_hint_radius
	if in_terr and not was_in_territory:
		territory_time = 2.0
	was_in_territory = in_terr
	territory_time -= dt
	l_territory.visible = territory_time > 0.0
	growth_notice_time -= dt
	l_notice.visible = growth_notice_time > 0.0
	l_notice.text = growth_notice
	# floating texts
	for f in fail_texts:
		f["t"] -= dt
	fail_texts = fail_texts.filter(func(f): return f["t"] > 0.0)
	for n in numbers:
		n["t"] -= dt
	numbers = numbers.filter(func(n): return n["t"] > 0.0)
	var cam: Rect2 = eco.camera_rect()
	var i = 0
	for f in fail_texts:
		if i >= float_labels.size(): break
		var fl: Label = float_labels[i]
		fl.visible = true
		fl.text = f["text"]
		fl.add_theme_color_override("font_color", Palette.CREAM)
		fl.position = (p.global_position - cam.position + Vector2(-40, -p.radius - 18)).round()
		i += 1
	for n in numbers:
		if i >= float_labels.size(): break
		var fl: Label = float_labels[i]
		fl.visible = true
		fl.text = str(roundi(n["amount"])) if n["amount"] >= 1.0 else "%.1f" % n["amount"]
		fl.add_theme_color_override("font_color", Palette.RED if n["to_player"] else Palette.AMBER)
		var rise = (eco.cfg.damage_number_time - n["t"]) * 16.0
		fl.position = (n["pos"] - cam.position + Vector2(-40, -14 - rise)).round()
		i += 1
	while i < float_labels.size():
		float_labels[i].visible = false
		i += 1
	queue_redraw()


func _hint_once(key: String, text: String) -> String:
	# show each context hint during its first encounter (first 6 s of exposure)
	var t = float(seen_hints.get(key, 0.0))
	if t > 6.0:
		return ""
	if not get_tree().paused:
		seen_hints[key] = t + get_process_delta_time()
	return text


func _bar(pos: Vector2, w: int, h: int, frac: float, col: Color) -> void:
	draw_rect(Rect2(pos, Vector2(w, h)), Palette.NAVY)
	draw_rect(Rect2(pos, Vector2(roundi(w * clampf(frac, 0.0, 1.0)), h)), col)


func _draw() -> void:
	if eco == null or not is_instance_valid(eco) or eco.player == null:
		return
	var p: Crocodile = eco.player
	var g = eco.growth
	_bar(Vector2(6, 6), 60, 2, p.hp / p.max_hp, Palette.RED)
	_bar(Vector2(6, 10), 60, 2, p.stamina / p.max_stamina, Palette.BLUE)
	var xf = 1.0
	if not g.is_max_stage():
		var lo = g.stage().xp_threshold
		xf = float(g.xp - lo) / float(g.next_threshold() - lo)
	_bar(Vector2(6, 14), 60, 1, xf, Palette.AMBER)
	if l_boss.visible:
		_bar(Vector2(282, 8), 120, 2, eco.boss.hp / eco.boss.max_hp, Palette.RED)
