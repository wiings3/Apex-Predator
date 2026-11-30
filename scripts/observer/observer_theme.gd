class_name ObserverTheme
extends RefCounted
## Flat terminal-style theme for the observer: black fills, one-pixel rules, the
## project's 5x7 pixel font at an integer UI scale, palette colours only.

static var _cache: Dictionary = {}


static func make(cat: GlyphCatalog, s: int) -> Theme:
	if _cache.has(s):
		return _cache[s]
	var t := Theme.new()
	t.default_font = load("res://art/font/apex_pixel.fnt")
	t.default_font_size = 11 * s
	var light = cat.pal("light")
	var muted = cat.pal("rock")
	var rule = cat.pal("grass")
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color.BLACK
	panel.border_color = rule
	panel.set_border_width_all(1)
	panel.anti_aliasing = false
	panel.set_content_margin_all(4 * s)
	t.set_stylebox("panel", "PanelContainer", panel)
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		var sb := StyleBoxEmpty.new()
		sb.set_content_margin_all(s)
		t.set_stylebox(st, "Button", sb)
	t.set_color("font_color", "Button", muted)
	t.set_color("font_hover_color", "Button", light)
	t.set_color("font_pressed_color", "Button", light)
	t.set_color("font_hover_pressed_color", "Button", light)
	t.set_color("font_focus_color", "Button", muted)
	t.set_color("font_disabled_color", "Button", Color(muted, 0.35))
	t.set_color("font_color", "Label", light)
	t.set_color("default_color", "RichTextLabel", light)
	t.set_font("normal_font", "RichTextLabel", t.default_font)
	t.set_font_size("normal_font_size", "RichTextLabel", 11 * s)
	t.set_constant("line_separation", "RichTextLabel", s)
	t.set_constant("separation", "HBoxContainer", 4 * s)
	t.set_constant("separation", "VBoxContainer", 2 * s)
	var tip := StyleBoxFlat.new()
	tip.bg_color = Color.BLACK
	tip.border_color = rule
	tip.set_border_width_all(1)
	tip.set_content_margin_all(3 * s)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", light)
	var sbar := StyleBoxFlat.new()
	sbar.bg_color = rule
	t.set_stylebox("grabber", "VScrollBar", sbar)
	t.set_stylebox("grabber_highlight", "VScrollBar", sbar)
	t.set_stylebox("grabber_pressed", "VScrollBar", sbar)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	_cache[s] = t
	return t
