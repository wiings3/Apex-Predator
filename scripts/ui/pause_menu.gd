extends Control
## Pause panel (spec 9.4).

signal resume_requested
signal restart_requested
signal menu_requested
signal quit_requested
signal mute_toggled(muted: bool)
signal controls_toggled(show: bool)
signal presentation_changed

var b_cues: Button
var b_feed: Button
var hover_cb: CheckBox
var b_wild: Button
var b_amb: Button
const VOL_STEPS := [0.0, 0.25, 0.5, 0.65, 0.85, 1.0]

var confirm_action: StringName = &""
var box: VBoxContainer
var confirm_box: VBoxContainer
var l_adapt: Label
var mute_cb: CheckBox
var ctrl_cb: CheckBox


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim = ColorRect.new()
	dim.color = Palette.BLACK
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var title = UITheme.label("PAUSED", UITheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(0, 40)
	title.size = Vector2(640, 11)
	add_child(title)
	box = VBoxContainer.new()
	box.position = Vector2(250, 64)
	box.size = Vector2(140, 0)
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	for pair in [["Resume", "_on_resume"], ["Restart Run", "_on_restart"], ["Main Menu", "_on_menu"], ["Quit", "_on_quit"]]:
		var b = UITheme.button(pair[0])
		b.pressed.connect(Callable(self, pair[1]))
		box.add_child(b)
	mute_cb = CheckBox.new()
	mute_cb.text = "Mute"
	mute_cb.focus_mode = Control.FOCUS_NONE
	mute_cb.toggled.connect(func(v): mute_toggled.emit(v))
	box.add_child(mute_cb)
	ctrl_cb = CheckBox.new()
	ctrl_cb.text = "Show controls"
	ctrl_cb.focus_mode = Control.FOCUS_NONE
	ctrl_cb.toggled.connect(func(v): controls_toggled.emit(v))
	box.add_child(ctrl_cb)
	# experience settings (persist across runs; Experience Addendum 11)
	var col2 = VBoxContainer.new()
	col2.position = Vector2(410, 64)
	col2.size = Vector2(170, 0)
	col2.add_theme_constant_override("separation", 4)
	add_child(col2)
	b_cues = UITheme.button("")
	b_cues.pressed.connect(func(): PresentationSettings.cues = (PresentationSettings.cues + 1) % 3; _changed())
	col2.add_child(b_cues)
	b_feed = UITheme.button("")
	b_feed.pressed.connect(func(): PresentationSettings.feed = (PresentationSettings.feed + 1) % 3; _changed())
	col2.add_child(b_feed)
	b_wild = UITheme.button("")
	b_wild.pressed.connect(func(): PresentationSettings.vol_wildlife = _next_vol(PresentationSettings.vol_wildlife, 0.65); _changed())
	col2.add_child(b_wild)
	b_amb = UITheme.button("")
	b_amb.pressed.connect(func(): PresentationSettings.vol_ambience = _next_vol(PresentationSettings.vol_ambience, 0.25); _changed())
	col2.add_child(b_amb)
	hover_cb = CheckBox.new()
	hover_cb.text = "Hover tips"
	hover_cb.focus_mode = Control.FOCUS_NONE
	hover_cb.toggled.connect(func(v): PresentationSettings.hover_tips = v; _changed())
	col2.add_child(hover_cb)
	var controls = UITheme.label("WASD Move · Mouse Aim · LMB Bite (hold to grapple) · RMB Lunge\nSpace Submerge · E Death roll / Hold E Feed · Q Inspect · Tab Activity · Esc Pause", UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	controls.position = Vector2(0, 230)
	controls.size = Vector2(640, 24)
	add_child(controls)
	l_adapt = UITheme.label("", UITheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	l_adapt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l_adapt.position = Vector2(40, 262)
	l_adapt.size = Vector2(560, 24)
	add_child(l_adapt)
	confirm_box = VBoxContainer.new()
	confirm_box.position = Vector2(230, 120)
	confirm_box.size = Vector2(180, 0)
	confirm_box.add_theme_constant_override("separation", 4)
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.position = Vector2(220, 110)
	bg.size = Vector2(200, 70)
	bg.name = "ConfirmBG"
	add_child(bg)
	add_child(confirm_box)
	confirm_box.add_child(UITheme.label("Abandon current run?", UITheme.AMBER, HORIZONTAL_ALIGNMENT_CENTER))
	var bc = UITheme.button("Cancel")
	bc.pressed.connect(_on_cancel)
	confirm_box.add_child(bc)
	var bk = UITheme.button("Confirm")
	bk.pressed.connect(_on_confirm)
	confirm_box.add_child(bk)
	_show_confirm(false)
	visible = false


func open(adaptations: PackedStringArray, muted: bool, show_controls: bool, seed_text: String = "") -> void:
	l_adapt.text = "Adaptations: " + (", ".join(adaptations) if adaptations.size() > 0 else "none") + ("\nSeed " + seed_text if seed_text != "" else "")
	mute_cb.set_pressed_no_signal(muted)
	ctrl_cb.set_pressed_no_signal(show_controls)
	_refresh_settings()
	_show_confirm(false)
	visible = true


func _next_vol(cur: float, def: float) -> float:
	var v = cur if cur >= 0.0 else def
	var best = 0
	for i in VOL_STEPS.size():
		if absf(VOL_STEPS[i] - v) < absf(VOL_STEPS[best] - v):
			best = i
	return VOL_STEPS[(best + 1) % VOL_STEPS.size()]


func _changed() -> void:
	PresentationSettings.save()
	_refresh_settings()
	presentation_changed.emit()


func _refresh_settings() -> void:
	var pc: PresentationConfig = preload("res://resources/balance/presentation.tres")
	var wl = PresentationSettings.vol_wildlife if PresentationSettings.vol_wildlife >= 0.0 else pc.vol_wildlife
	var am = PresentationSettings.vol_ambience if PresentationSettings.vol_ambience >= 0.0 else pc.vol_ambience
	b_cues.text = "Cues: " + PresentationSettings.cue_name()
	b_feed.text = "Activity: " + PresentationSettings.feed_name()
	b_wild.text = "Wildlife vol: %d%%" % roundi(wl * 100.0)
	b_amb.text = "Ambience vol: %d%%" % roundi(am * 100.0)
	hover_cb.set_pressed_no_signal(PresentationSettings.hover_tips)


func _show_confirm(v: bool) -> void:
	confirm_box.visible = v
	get_node("ConfirmBG").visible = v
	box.visible = not v
	if b_cues:
		b_cues.get_parent().visible = not v


func _on_resume() -> void: resume_requested.emit()
func _on_restart() -> void: _ask(&"restart")
func _on_menu() -> void: _ask(&"menu")
func _on_quit() -> void: _ask(&"quit")


func _ask(a: StringName) -> void:
	confirm_action = a
	_show_confirm(true)


func _on_cancel() -> void:
	_show_confirm(false)


func _on_confirm() -> void:
	_show_confirm(false)
	match confirm_action:
		&"restart": restart_requested.emit()
		&"menu": menu_requested.emit()
		&"quit": quit_requested.emit()
