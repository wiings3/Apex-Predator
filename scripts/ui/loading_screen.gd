extends Control
## Restrained loading screen (Procedural World Spec 9): honest stage text and the
## actual simulated world time, a factual retry note, cancel. No percentages.

signal cancel_requested
signal new_seed_requested
signal retry_requested
signal menu_requested

var l_stage: Label
var l_note: Label
var l_seed: Label
var b_cancel: Button
var fail_row: HBoxContainer
var _last_ui: int = 0


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg = ColorRect.new()
	bg.color = Palette.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	l_stage = UITheme.label("", UITheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	l_stage.position = Vector2(0, 160)
	l_stage.size = Vector2(640, 11)
	add_child(l_stage)
	l_note = UITheme.label("", UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	l_note.position = Vector2(0, 178)
	l_note.size = Vector2(640, 11)
	add_child(l_note)
	l_seed = UITheme.label("", UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	l_seed.position = Vector2(0, 330)
	l_seed.size = Vector2(640, 11)
	add_child(l_seed)
	b_cancel = UITheme.button("Cancel")
	b_cancel.position = Vector2(280, 204)
	b_cancel.size = Vector2(80, 0)
	b_cancel.pressed.connect(func(): cancel_requested.emit())
	add_child(b_cancel)
	fail_row = HBoxContainer.new()
	fail_row.position = Vector2(170, 204)
	fail_row.size = Vector2(300, 0)
	fail_row.add_theme_constant_override("separation", 10)
	add_child(fail_row)
	for pair in [["New Seed", new_seed_requested], ["Retry Seed", retry_requested], ["Main Menu", menu_requested]]:
		var b = UITheme.button(pair[0])
		b.custom_minimum_size = Vector2(90, 0)
		var sig: Signal = pair[1]
		b.pressed.connect(func(): sig.emit())
		fail_row.add_child(b)
	visible = false


func open(seed_text: String) -> void:
	l_stage.text = "Generating river"
	l_note.text = ""
	l_seed.text = "Seed " + seed_text
	b_cancel.visible = true
	fail_row.visible = false
	_last_ui = 0
	visible = true


## Throttled to ~10 Hz wall time (UI only).
func show_stage(stage: String, note: String) -> void:
	var now = Time.get_ticks_msec()
	if now - _last_ui < 100:
		return
	_last_ui = now
	l_stage.text = stage
	l_note.text = note


func show_failed(msg: String, explicit: bool) -> void:
	l_stage.text = msg
	l_note.text = "No world was entered." if explicit else "All four world attempts failed validation."
	b_cancel.visible = false
	fail_row.visible = true
	fail_row.get_child(1).visible = explicit
	visible = true
