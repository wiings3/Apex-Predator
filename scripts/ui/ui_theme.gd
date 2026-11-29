class_name UITheme
extends RefCounted
## Minimal flat pixel UI theme (spec 2.1, 9). Palette colors only.

const CREAM := Color("#E6E4D6")
const MUTED := Color("#777C76")
const RED := Color("#C65D4F")
const AMBER := Color("#E0B76D")
const STAMINA := Color("#75A8B3")
const BLACK := Color("#000000")
const FONT_SIZE := 11  # bitmap font line height (7 px caps)

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	var f: Font = load("res://art/font/apex_pixel.fnt")
	t.default_font = f
	t.set_color("font_color", "Label", CREAM)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = BLACK
		sb.border_color = MUTED if st == "normal" or st == "disabled" else AMBER
		sb.set_border_width_all(1)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		sb.anti_aliasing = false
		t.set_stylebox(st, "Button", sb)
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", AMBER)
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_focus_color", "Button", CREAM)
	t.set_color("font_disabled_color", "Button", MUTED)
	t.set_color("font_color", "CheckBox", CREAM)
	t.set_color("font_hover_color", "CheckBox", AMBER)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		t.set_stylebox(st, "CheckBox", empty)
	var panel := StyleBoxFlat.new()
	panel.bg_color = BLACK
	panel.border_color = MUTED
	panel.set_border_width_all(1)
	panel.anti_aliasing = false
	t.set_stylebox("panel", "PanelContainer", panel)
	_theme = t
	return t


static func label(text: String, color: Color = CREAM, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


static func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	return b
