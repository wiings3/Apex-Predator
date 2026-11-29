extends Control
## Adaptation choice overlay (spec 9.3): dim, three cards, 1/2/3 or single click.

signal picked(a: AdaptationData)

var offer: Array = []
var locked: bool = false
var cards: Array = []
var l_title: Label
var l_sub: Label


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	l_title = UITheme.label("CHOOSE AN ADAPTATION", UITheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	l_title.position = Vector2(0, 92)
	l_title.size = Vector2(640, 11)
	add_child(l_title)
	l_sub = UITheme.label("", UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	l_sub.position = Vector2(0, 106)
	l_sub.size = Vector2(640, 11)
	add_child(l_sub)
	for i in 3:
		var b = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(38 + i * 192, 126)
		b.size = Vector2(180, 96)
		b.clip_text = true
		b.pressed.connect(_choose.bind(i))
		add_child(b)
		var name_l = UITheme.label("", UITheme.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
		name_l.position = Vector2(4, 8)
		name_l.size = Vector2(172, 11)
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(name_l)
		var desc = UITheme.label("")
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.position = Vector2(8, 26)
		desc.size = Vector2(164, 56)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(desc)
		var key = UITheme.label("[%d]" % (i + 1), UITheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		key.position = Vector2(4, 82)
		key.size = Vector2(172, 11)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(key)
		cards.append({"button": b, "name": name_l, "desc": desc})
	visible = false


func open(p_offer: Array, stage_name: String, milestone_xp: int) -> void:
	offer = p_offer
	locked = false
	l_sub.text = "%s · %d XP milestone" % [stage_name, milestone_xp]
	for i in 3:
		var c = cards[i]
		var has = i < offer.size()
		c["button"].visible = has
		c["button"].disabled = false
		if has:
			c["name"].text = offer[i].display_name
			c["desc"].text = offer[i].description
	visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible or locked:
		return
	for i in 3:
		if event.is_action_pressed("pick_%d" % (i + 1)):
			_choose(i)
			get_viewport().set_input_as_handled()


func _choose(i: int) -> void:
	if locked or i >= offer.size():
		return
	locked = true
	for c in cards:
		c["button"].disabled = true
	picked.emit(offer[i])
