extends Control
## Title screen (spec 9.1).

signal start_requested
signal quit_requested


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
	var b2 = UITheme.button("Quit")
	b2.pressed.connect(func(): quit_requested.emit())
	box.add_child(b2)
	var c = UITheme.label("WASD Move · Mouse Aim · LMB Bite/Hold · RMB Lunge · Space Submerge · E Roll/Feed · Esc Pause · F11 Fullscreen", UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.position = Vector2(60, 300)
	c.size = Vector2(520, 24)
	add_child(c)
