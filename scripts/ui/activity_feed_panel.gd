extends Control
## River activity feed view (Experience Addendum 5). Brief: one fading line,
## bottom-left; Expanded (Tab, explicit): up to 5 rows in a 220x64 black box. Collapses
## during player combat / adaptation and does not reopen itself. Never pauses the world.

const ROW_H := 11
const BOX := Rect2(8, 246, 220, 64)

var eco
var expanded: bool = false
var scroll: int = 0
var labels: Array = []
var backing: ColorRect


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing = ColorRect.new()
	backing.color = Palette.BLACK
	backing.position = BOX.position
	backing.size = BOX.size
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backing)
	for i in 5:
		var l = UITheme.label("", Palette.MUTED)
		l.position = Vector2(BOX.position.x + 2, BOX.position.y + 2 + i * ROW_H)
		l.size = Vector2(BOX.size.x - 4, ROW_H)
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		labels.append(l)


func bind(p_eco) -> void:
	eco = p_eco
	expanded = PresentationSettings.feed == PresentationSettings.Feed.EXPANDED
	scroll = 0


func toggle() -> void:
	if PresentationSettings.feed == PresentationSettings.Feed.OFF:
		return
	expanded = not expanded
	scroll = 0


func collapse() -> void:
	expanded = false


func _hud_hint_visible() -> bool:
	var hud = get_parent().get_node_or_null("HUD")
	return hud != null and hud.l_hint.visible and hud.l_hint.text != ""


func _process(_d: float) -> void:
	var show_lines: Array = []
	backing.visible = false
	if eco and is_instance_valid(eco) and eco.presentation and PresentationSettings.feed != PresentationSettings.Feed.OFF:
		var pres = eco.presentation
		var combat = pres.cues.player_in_combat()
		if combat:
			expanded = false     # auto-collapse; the player reopens it deliberately
		if expanded:
			var ent: Array = pres.feed.entries
			var n = mini(5, ent.size())
			var start = maxi(0, ent.size() - n - scroll)
			for i in range(start, mini(ent.size(), start + 5)):
				show_lines.append("%s  %s" % [ActivityFeed.clock(float(ent[i]["t"])), ent[i]["text"]])
			if show_lines.is_empty():
				show_lines.append("No activity observed yet.")
			backing.visible = true
		elif not combat and not _hud_hint_visible() and pres.feed.live_line != "" and eco.sim_time - pres.feed.live_t < pres.pc.feed_brief_time:
			show_lines.append(pres.feed.live_line)
	for i in labels.size():
		var l: Label = labels[i]
		if expanded:
			l.position.y = BOX.position.y + 2 + i * ROW_H
		else:
			l.position.y = 300   # brief line just above the HUD hint row
		l.text = show_lines[i] if i < show_lines.size() else ""
		l.visible = i < show_lines.size()
		l.add_theme_color_override("font_color", Palette.CREAM if expanded and i == show_lines.size() - 1 else Palette.MUTED)


func scroll_by(d: int) -> void:
	if not expanded or eco == null or eco.presentation == null:
		return
	scroll = clampi(scroll + d, 0, maxi(0, eco.presentation.feed.entries.size() - 5))
