extends Control
## Player animal inspection (Experience Addendum 6). Q selects the nearest visible
## animal under the cursor (sprite bounds + 4 px); Q again on it, or Q on nothing,
## closes. Shows only observed facts; hidden during player combat. Keyboard only, the
## panel never takes pointer input, so it cannot leak a bite.

const PANEL := Rect2(478, 18, 156, 90)

var eco
var selected_id: int = 0
var kept_open: bool = false
var backing: ColorRect
var body: Label
var hover: Label
var hover_id: int = 0
var hover_t: float = 0.0


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing = ColorRect.new()
	backing.color = Palette.BLACK
	backing.position = PANEL.position
	backing.size = PANEL.size
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backing)
	body = UITheme.label("", Palette.MUTED)
	body.position = PANEL.position + Vector2(3, 2)
	body.size = PANEL.size - Vector2(6, 4)
	body.clip_text = true
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	hover = UITheme.label("", Palette.MUTED)
	hover.size = Vector2(140, 11)
	hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hover)
	_close()


func bind(p_eco) -> void:
	eco = p_eco
	_close()


func _close() -> void:
	selected_id = 0
	if eco and is_instance_valid(eco) and eco.presentation:
		eco.presentation.selected_id = 0
		eco.presentation.obs.protect_id = 0
	backing.visible = false
	body.visible = false


static func pick(pres, world_mouse: Vector2) -> Animal:
	var best: Animal = null
	var bd = INF
	for a in pres.eco.animals:
		if not pres.obs.can_see(a):
			continue
		var ext = pres.cue_layer.half_extent(a) + 4.0
		var d = a.global_position.distance_to(world_mouse)
		if absf(a.global_position.x - world_mouse.x) > ext or absf(a.global_position.y - world_mouse.y) > ext:
			continue
		if d < bd or (d == bd and best and a.entity_id < best.entity_id):
			bd = d
			best = a
	return best


func inspect_at(world_mouse: Vector2) -> void:
	if eco == null or eco.presentation == null:
		return
	var a = pick(eco.presentation, world_mouse)
	if a == null or a.entity_id == selected_id:
		_close()
		return
	selected_id = a.entity_id
	eco.presentation.selected_id = selected_id
	eco.presentation.obs.protect_id = selected_id
	eco.presentation.obs.touch(a)


func _process(delta: float) -> void:
	if eco == null or not is_instance_valid(eco) or eco.presentation == null:
		backing.visible = false
		body.visible = false
		hover.visible = false
		return
	var pres = eco.presentation
	_update_hover(pres, delta)
	if selected_id == 0:
		return
	var r = pres.obs.records.get(selected_id)
	if r == null:
		_close()
		return
	var a = pres.animal(selected_id)
	var visible_now = a != null and pres.obs.can_see(a)
	if not visible_now and not r["dead"] and eco.sim_time - float(r["last_seen"]) > pres.pc.inspector_autoclose:
		_close()
		return
	var combat = pres.cues.player_in_combat()
	backing.visible = not combat
	body.visible = not combat
	if combat:
		return
	body.text = describe(pres, selected_id, visible_now)


static func describe(pres, id: int, visible_now: bool) -> String:
	var r = pres.obs.records[id]
	var L = []
	L.append("%s · #%03d" % [PlayerObservations.species_label(r["sp"], r["boss"]), id])
	var line2 = [r["stage"]] if r["stage"] != "" else []
	if r["dead"]:
		line2.append("Dead (observed)")
	elif r["injured"]:
		line2.append("Visible injury")
	if not line2.is_empty():
		L.append(" | ".join(line2))
	if visible_now and not r["dead"]:
		L.append("Currently: %s" % r["activity"])
		L.append("Observed: %s (now)" % ActivityFeed.clock(pres.eco.sim_time))
	else:
		L.append("Last seen %s" % ActivityFeed.clock(float(r["last_seen"])))
	var room = 3
	if int(r["contests"]) >= 2:
		L.append("Often confronts rivals")
		room = 2
	var facts: Array = r["facts"]
	if not facts.is_empty():
		L.append("Recent observations:")
		for i in range(maxi(0, facts.size() - room), facts.size()):
			L.append("%s %s" % [ActivityFeed.clock(float(facts[i]["t"])), facts[i]["text"]])
	return "\n".join(L)


## Optional hover tip (off by default): species + current observable behaviour.
func _update_hover(pres, delta: float) -> void:
	hover.visible = false
	if not PresentationSettings.hover_tips or pres.cues.player_in_combat():
		return
	var a = pick(pres, eco.get_global_mouse_position())
	if a == null:
		hover_id = 0
		return
	if a.entity_id != hover_id:
		hover_id = a.entity_id
		hover_t = 0.0
	hover_t += delta
	if hover_t < pres.pc.hover_delay:
		return
	hover.text = "%s · %s" % [PlayerObservations.species_label(String(a.species), a.is_boss).capitalize(), PlayerObservations.activity_label(a)]
	hover.position = get_local_mouse_position() + Vector2(8, -12)
	hover.visible = true
