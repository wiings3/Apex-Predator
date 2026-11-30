extends Control
## Title screen (spec 9.1).

signal start_requested
signal quit_requested
signal seed_requested(seed_text: String)
signal observe_requested

var seed_edit: LineEdit
var seed_msg: Label


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var t = UITheme.label("APEX PREDATOR", UITheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	t.position = Vector2(0, 96)
	t.size = Vector2(320, 11)
	t.scale = Vector2(2, 2)
	add_child(t)
	var s = UITheme.label("Hunt. Grow. Dominate.", UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	s.position = Vector2(0, 126)
	s.size = Vector2(640, 11)
	add_child(s)
	var box = VBoxContainer.new()
	box.position = Vector2(270, 152)
	box.size = Vector2(100, 0)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var b1 = UITheme.button("Start Run")
	b1.pressed.connect(func(): start_requested.emit())
	box.add_child(b1)
	# optional explicit seed (Procedural World Spec 2.1): digits only, no overflow
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "Seed (optional)"
	seed_edit.max_length = 19
	seed_edit.custom_minimum_size = Vector2(100, 0)
	seed_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_edit.text_submitted.connect(func(_t): _play_seed())
	box.add_child(seed_edit)
	var bs = UITheme.button("Play Seed")
	bs.pressed.connect(_play_seed)
	box.add_child(bs)
	var bo = UITheme.button("Observe World")
	bo.pressed.connect(func(): observe_requested.emit())
	box.add_child(bo)
	var b2 = UITheme.button("Quit")
	b2.pressed.connect(func(): quit_requested.emit())
	box.add_child(b2)
	seed_msg = UITheme.label("", UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	seed_msg.position = Vector2(0, 274)
	seed_msg.size = Vector2(640, 11)
	add_child(seed_msg)
	var c = UITheme.label("WASD Move · Mouse Aim · LMB Bite/Hold · RMB Lunge · Space Submerge · E Roll/Feed · Esc Pause · F11 Fullscreen", UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.position = Vector2(60, 300)
	c.size = Vector2(520, 24)
	add_child(c)


func _play_seed() -> void:
	var t = WorldSeed.parse(seed_edit.text)
	if t == "":
		seed_msg.text = "Seeds are whole numbers from 0 to 9223372036854775807."
		return
	seed_msg.text = ""
	seed_requested.emit(t)
