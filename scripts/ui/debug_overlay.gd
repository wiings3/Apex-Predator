extends Control
## Development-only debug overlay (MVP spec 11, Ecosystem Spec 13.1).
## F3: world ecology stats (left) + inspection of the animal nearest the mouse (right).
## F4: world debug draw. Disabled in release exports (OS.is_debug_build()).

var eco
var label: Label
var inspect: Label
var selected: Animal = null


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = UITheme.label("", UITheme.CREAM)
	label.position = Vector2(6, 22)
	label.size = Vector2(300, 330)
	add_child(label)
	inspect = UITheme.label("", UITheme.CREAM)
	inspect.position = Vector2(330, 22)
	inspect.size = Vector2(306, 330)
	add_child(inspect)
	visible = false


func _draw() -> void:
	if visible:
		draw_rect(Rect2(Vector2(2, 18), Vector2(636, 340)), Color(0, 0, 0, 0.72))


func _process(_d: float) -> void:
	if not visible or eco == null or not is_instance_valid(eco) or eco.player == null:
		if eco and is_instance_valid(eco):
			eco.set_meta("debug_selected", null)
		return
	queue_redraw()
	var p: Crocodile = eco.player
	var lines = []
	var m = eco.migration
	lines.append("seed %d  t %.1f  entities %d  cues %d" % [eco.seed_value, eco.sim_time, eco.animals.size(), eco.cues.size()])
	lines.append("YOU %s %s HP %.0f/%.0f ST %.0f XP %d %s" % [p.action_name(), TerrainQuery.NAMES[p.terrain], p.hp, p.max_hp, p.stamina, eco.growth.xp, eco.growth.stage().stage_name])
	lines.append("fish %d  gaz %d  zeb %d  croc %d (+boss)" % [m.living("fish"), m.living("gazelle"), m.living("zebra"), m.living("croc")])
	lines.append("grass %.0f%%  aquatic %.0f%%  (mean stock/cap)" % [eco.habitat.mean_frac(&"grass") * 100.0, eco.habitat.mean_frac(&"aquatic") * 100.0])
	lines.append("budget f%.1f g%.1f z%.1f c%.2f  queued %d" % [m.budgets["fish"], m.budgets["gazelle"], m.budgets["zebra"], m.budgets["croc"], m.total_reserved()])
	lines.append("in %s" % _short(m.immigrated))
	lines.append("out %s" % _short(m.emigrated))
	var portions = 0
	for cc in eco.carcasses:
		portions += cc.portions_left
	lines.append("carcasses %d  portions %d" % [eco.carcasses.size(), portions])
	lines.append("deaths %s" % _short(eco.deaths_by_cause))
	lines.append("npc kills %d  npc portions %d  growth %d" % [eco.npc_kills, eco.npc_meals, eco.growth_events])
	lines.append("claims %d  changes %d  contests %d  hunts %d/%d fail" % [eco.territory.claims.size(), eco.territory.changes, eco.telemetry.get_count("ev_contest"), eco.telemetry.get_count("ev_hunt_started"), eco.telemetry.get_count("ev_hunt_failed")])
	lines.append("groups %d  alarms %d" % [eco.groups.size(), eco.telemetry.get_count("ev_alarm")])
	if eco.presentation:
		var pr = eco.presentation
		var pcn = pr.counters()
		lines.append("PRES icons %d traces %d voices %d obs %d feed %d (merged %d dropped %d)  layers i%s t%s a%s" % [pcn["icons"], pcn["traces"], pcn["voices"], pcn["obs_records"], pcn["feed_entries"], pcn["feed_merged"], pcn["feed_dropped"], "+" if pr.layers["icons"] else "-", "+" if pr.layers["traces"] else "-", "+" if pr.layers["audio"] else "-"])
		lines.append("cue %s" % _short(pr.cues.counters))
		lines.append("aud %s" % _short(pr.audio.counters))
	lines.append("")
	for e in eco.telemetry.last_events(8):
		lines.append("%.0f %s" % [e["t"], e["kind"]])
	label.text = "\n".join(lines)
	# inspection: nearest animal to the mouse
	var mp = eco.get_global_mouse_position()
	var best: Animal = null
	var bd = 60.0
	for a in eco.animals:
		if a.alive and not a.is_player and a.global_position.distance_to(mp) < bd:
			bd = a.global_position.distance_to(mp)
			best = a
	if best:
		selected = best
	if selected and (not is_instance_valid(selected) or not selected.alive):
		selected = null
	eco.set_meta("debug_selected", selected)
	inspect.text = _inspect(selected) if selected else "hover an animal to inspect"


func _short(d: Dictionary) -> String:
	var parts = []
	for k in d.keys():
		parts.append("%s:%s" % [String(k).substr(0, 5), str(d[k])])
	return " ".join(parts)


func _inspect(a: Animal) -> String:
	var L = []
	var stage = ""
	if a is Crocodile and not a.is_boss:
		stage = " %s xp%d" % [eco.eco_cfg.npc_stage_names[a.npc_stage], a.npc_xp]
	L.append("#%d %s%s%s" % [a.entity_id, a.species, " BOSS" if a.is_boss else "", stage])
	L.append("pos %d,%d  %s" % [a.global_position.x, a.global_position.y, TerrainQuery.NAMES[a.terrain]])
	L.append("HP %.1f/%.0f  ST %.0f/%.0f" % [a.hp, a.max_hp, a.stamina, a.max_stamina])
	L.append("hun %.0f thi %.0f fat %.0f fear %.0f" % [a.hunger, a.thirst, a.fatigue, a.fear])
	var t = a.traits
	L.append("bold %.2f aware %.2f aggr %.2f" % [t["bold"], t["aware"], t["aggr"]])
	L.append("social %.2f persist %.2f" % [t["social"], t["persist"]])
	var ctl = a.controller
	if ctl:
		var st = ctl.state_name() if ctl.has_method("state_name") else "-"
		L.append("state %s  act %s  doing %s" % [st, a.action_name(), a.activity])
		if "brain" in ctl and ctl.brain:
			var b: EcoBrain = ctl.brain
			var tgt = "-"
			if typeof(b.target) == TYPE_OBJECT and not is_instance_valid(b.target):
				tgt = "(gone)"
			elif b.target is Animal:
				tgt = "#%d" % b.target.entity_id
			elif b.target is HabitatMap.Site:
				tgt = "%s#%d" % [b.target.kind, b.target.id]
			elif b.target != null and "death_id" in b.target:
				tgt = "body#%d" % b.target.death_id
			L.append("intent %s %.0f  target %s @%d,%d" % [b.intent, b.score, tgt, b.pos.x, b.pos.y])
			var cs = b.candidates.duplicate()
			cs.sort_custom(func(x, y): return x["score"] > y["score"])
			for i in mini(4, cs.size()):
				L.append("  %s %.0f" % [cs[i]["key"], cs[i]["score"]])
			var hs = []
			for h in b.history:
				hs.append("%s>%s" % [h["from"].substr(0, 4), h["to"].substr(0, 4)])
			L.append("hist " + " ".join(hs))
	L.append("group %s  leader %s" % [str(a.group.id) if a.group else "-", "yes" if a.group and a.group.leader == a else "no"])
	if a is Crocodile and ctl is CrocodileAI:
		L.append("home %d,%d claim %s" % [ctl.home.x, ctl.home.y, "yes" if ctl.has_claim else "roaming"])
	L.append("threat mem %d  sites %d  bodies %d" % [a.threat_mem.size(), a.known_sites.size(), a.carcass_mem.size()])
	return "\n".join(L)
