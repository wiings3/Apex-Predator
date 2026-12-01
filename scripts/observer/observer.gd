extends Control
## Observer mode (Natural History Sandbox visual spec): an omniscient, read-only view
## of the existing ecosystem through the glyph renderer. The observer never writes to
## the simulation: camera, selection, follow, overlays and event filters change only
## what is drawn. Time controls only decide how many fixed 60 Hz ticks run per frame.
##
## Launch: main menu "Observe World", or `godot --path . -- --observer [--seed=N]`.
## The default world is the Natural History simulation (NatureWorld); `-- --river`
## observes the original river ecosystem, `-- --fixture` the SYNTHETIC 256x256
## drought / stress fixture.

const RUN_WORLD := "res://scenes/world/run_world.tscn"
const MAIN := "res://scenes/main.tscn"
const SPEEDS := [1, 5, 20]
const SIM_BUDGET_MS := 12.0        # wall time per frame the simulation may use
const PAN_SPEED := 720.0           # view px per second (keyboard)
const FEED_LINES_COLLAPSED := 2
const FEED_LINES_EXPANDED := 9

var cat: GlyphCatalog = preload("res://resources/observer/glyph_catalog.tres")
var world: ObsWorld = null
var map: GlyphMap = null
var init: WorldInit = null
var eco = null
var ui_scale: int = 2
var fixture_mode: bool = false
var seed_text: String = ""
var boundary_mode: String = "closed"   # Natural History: closed (default) or open edges

var speed: int = 1
var paused: bool = false
var tick_acc: float = 0.0
var tick_ms_ema: float = 0.0
var speed_ok: Array = [true, true, true]
var _rate_ticks: int = 0
var _rate_time: float = 0.0
var achieved: float = 0.0

var selected_id: int = 0
var selected_tile := Vector2i(-1, -1)
var following: bool = false
var feed_expanded: bool = false
var feed: Array = []
var _drag: bool = false
var _drag_from: Vector2
var _cam_from: Vector2
var _insp_acc: float = 0.0
var _terrain_acc: float = 0.0
var _saved_scale: Array = []
var notice: String = ""            # e.g. "#48 died: follow stopped"
var view_names: Array = []         # [""] + overlay keys
var species_i: int = 0
var frame_ms: Array = []           # benchmark samples
var _initial_zoom: bool = false
var offline: bool = false           # recordings / tests: run every requested tick, no wall-clock budget
var river_mode: bool = false        # observe the original river ecosystem instead
var _nature_pending: int = 0        # frames left before generating (lets the loading text draw)
var stats_panel: PanelContainer = null
var pop_graph: PopGraph = null
var stats_text: RichTextLabel = null
var place_label: Label = null
var _hover_tile := Vector2i(-1, -1)
var _stats_acc: float = 0.0
## Natural History inspector pages and side panel modes (observer state only).
var insp_mode: String = "record"     # record / traits / family / lineage
var show_genotype: bool = false
var fam_page: int = 0
var fam_expand: bool = false
var lineage_root: int = 0
var lineage_trait: int = 0
var stats_mode: String = "pop"       # pop / lineages / chronicle
var chron_filter: String = "all"     # all / major / species / lineage / variant / climate
var rename_edit: LineEdit = null
const CHRON_FILTERS := ["all", "major", "species", "lineage", "variant", "climate"]
const CLIMATE_KINDS := ["drought", "rains", "lake_dry", "lake_low", "lake_recovered", "fire", "season", "intervention"]
const POP_KINDS := ["extinct", "disappear", "recolonize", "cap", "arrival", "departure"]


func _enter_tree() -> void:
	# The original game renders at 640x360 scaled up; the observer draws at native
	# window resolution with its own integer map zoom and UI scale. Restored on exit.
	var r = get_tree().root
	_saved_scale = [r.content_scale_mode, r.content_scale_aspect, r.content_scale_size, r.content_scale_stretch]
	r.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED


func _exit_tree() -> void:
	if get_viewport().size_changed.is_connected(_apply_ui_scale):
		get_viewport().size_changed.disconnect(_apply_ui_scale)
	var r = get_tree().root
	if _saved_scale.size() == 4:
		r.content_scale_mode = _saved_scale[0]
		r.content_scale_aspect = _saved_scale[1]
		r.content_scale_size = _saved_scale[2]
		r.content_scale_stretch = _saved_scale[3]


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--fixture":
			fixture_mode = true
		elif arg == "--river":
			river_mode = true
		elif arg.begins_with("--seed="):
			seed_text = WorldSeed.parse(arg.substr(7))
		elif arg.begins_with("--boundary="):
			boundary_mode = arg.substr(11)
	if Engine.has_meta("nature_boundary"):
		boundary_mode = String(Engine.get_meta("nature_boundary"))
	if has_meta("boundary"):
		boundary_mode = String(get_meta("boundary"))
	if not boundary_mode in ["closed", "open"]:
		boundary_mode = "closed"
	if has_meta("fixture"):
		fixture_mode = bool(get_meta("fixture"))
	if has_meta("seed"):
		seed_text = String(get_meta("seed"))
	if has_meta("river"):
		river_mode = bool(get_meta("river"))
	_apply_ui_scale()
	get_viewport().size_changed.connect(_apply_ui_scale)
	_wire()
	if fixture_mode:
		_start_world(SyntheticWorld.new(seed_text if seed_text != "" else "8472"))
	elif not river_mode:
		if seed_text == "":
			seed_text = WorldSeed.random_seed()
		_nature_pending = 2
		%Loading.visible = true
		%Loading.text = "GENERATING WORLD  SEED %s  %s EDGES" % [seed_text, boundary_mode.to_upper()]
	else:
		if seed_text == "":
			seed_text = WorldSeed.random_seed()
		init = WorldInit.new(seed_text, true, load("res://resources/balance/world_gen.tres"), self, load(RUN_WORLD))
		init.presentation_enabled = false
		%Loading.visible = true
		%Loading.text = "GENERATING WORLD  SEED %s" % seed_text


func _wire() -> void:
	%PauseBtn.pressed.connect(func(): set_paused(not paused))
	%Speed1.pressed.connect(func(): set_speed(1))
	%Speed5.pressed.connect(func(): set_speed(5))
	%Speed20.pressed.connect(func(): set_speed(20))
	%FollowBtn.pressed.connect(toggle_follow)
	%CloseBtn.pressed.connect(clear_selection)
	%ResumeBtn.pressed.connect(func(): %Menu.visible = false)
	%MainMenuBtn.pressed.connect(func(): get_tree().change_scene_to_file(MAIN))
	%QuitBtn.pressed.connect(func(): get_tree().quit())
	%FixtureBtn.pressed.connect(_toggle_drought)
	%SpeciesBtn.pressed.connect(func(): cycle_species(1))
	%WildlifeBtn.pressed.connect(toggle_wildlife)
	%MapView.gui_input.connect(_on_map_input)
	# long texts (random seeds, place names, the speed note) shrink with an ellipsis
	# instead of pushing the layout wider than the window
	for l in [%SeedLabel, %SourceLabel, %RateLabel]:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 0
	%SeedLabel.size_flags_stretch_ratio = 0.6
	%SourceLabel.size_flags_stretch_ratio = 0.6
	%RateLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	%MapView.resized.connect(func(): if map: _sync_view_size())
	%InspBody.meta_clicked.connect(_on_link)
	# world switch lives in the pause menu (both worlds stay available)
	var sw = Button.new()
	sw.name = "WorldSwitchBtn"
	sw.flat = true
	sw.focus_mode = Control.FOCUS_NONE
	sw.text = "OBSERVE NATURAL HISTORY WORLD" if (river_mode or fixture_mode) else "OBSERVE RIVER WORLD"
	sw.pressed.connect(_switch_world)
	%ResumeBtn.get_parent().add_child(sw)
	%ResumeBtn.get_parent().move_child(sw, %ResumeBtn.get_index() + 1)
	place_label = Label.new()
	place_label.name = "PlaceLabel"
	place_label.clip_text = true
	place_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var spacer = $Root/TopBar/TopRow/Spacer
	spacer.add_sibling(place_label)
	spacer.visible = false


## UI scale is separate from map zoom: 2x at 720p, 3x at 1080p (14 / 21 px caps).
func _apply_ui_scale() -> void:
	var vs = get_viewport_rect().size
	# scale from both sides of the window, so a short-but-narrow window never overflows
	ui_scale = 3 if (vs.y >= 1000 and vs.x >= 1700) else (2 if (vs.y >= 600 and vs.x >= 1000) else 1)
	theme = ObserverTheme.make(cat, ui_scale)
	%Inspector.custom_minimum_size = Vector2(190 * ui_scale, 0)
	%Chooser.custom_minimum_size = Vector2(0, 0)


func _switch_world() -> void:
	var o = load("res://scenes/observer/observer.tscn").instantiate()
	o.set_meta("river", not (river_mode or fixture_mode))
	o.set_meta("fixture", false)
	var tree = get_tree()
	tree.root.add_child(o)
	tree.current_scene = o
	queue_free()


func _start_world(w: ObsWorld) -> void:
	world = w
	%Loading.visible = false
	map = GlyphMap.new()
	map.name = "Map"
	%MapView.add_child(map)
	map.setup(world, cat)
	_initial_zoom = true
	world.event_committed.connect(_on_event)
	for e in world.chronicle():
		feed.append(e)
	%SeedLabel.text = "SEED %s" % world.seed_text
	%SeedLabel.tooltip_text = "Seed %s" % world.seed_text
	%SeedLabel.mouse_filter = Control.MOUSE_FILTER_PASS
	%SourceLabel.text = world.title
	%SourceLabel.add_theme_color_override("font_color", cat.pal("alert") if world.synthetic else cat.pal("rock"))
	%FixtureBtn.visible = world.synthetic
	view_names = [""] + world.overlays().keys()
	var keys = world.species_keys()
	species_i = 0
	map.overlay_species = keys[0] if keys.size() > 0 else ""
	_build_view_buttons()
	_refresh_feed()
	_refresh_speed_buttons()
	_build_stats_panel()


## Population panel: real counts sampled by the simulation every few days.
func _build_stats_panel() -> void:
	var btn = Button.new()
	btn.name = "StatsBtn"
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = "[POPULATIONS]"
	btn.pressed.connect(toggle_stats)
	btn.visible = world is NatureWorld
	%WildlifeBtn.add_sibling(btn)
	stats_panel = PanelContainer.new()
	stats_panel.name = "StatsPanel"
	stats_panel.visible = false
	stats_panel.custom_minimum_size = Vector2(170 * ui_scale, 0)
	var box = VBoxContainer.new()
	stats_panel.add_child(box)
	var t = RichTextLabel.new()
	t.name = "StatsModes"
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.meta_clicked.connect(func(m): _on_stats_meta(String(m)))
	box.add_child(t)
	pop_graph = PopGraph.new()
	pop_graph.cat = cat
	pop_graph.custom_minimum_size = Vector2(160 * ui_scale, 70 * ui_scale)
	box.add_child(pop_graph)
	stats_text = RichTextLabel.new()
	stats_text.bbcode_enabled = true
	stats_text.fit_content = true
	stats_text.scroll_active = false
	stats_text.meta_clicked.connect(func(m): _on_stats_meta(String(m)))
	var sc = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stats_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(stats_text)
	box.add_child(sc)
	%Inspector.add_sibling(stats_panel)


func toggle_stats() -> void:
	if stats_panel == null or not (world is NatureWorld):
		return
	stats_panel.visible = not stats_panel.visible
	# the population panel and the inspector share the side column
	if stats_panel.visible:
		%Inspector.visible = false
	elif selected_id != 0 or selected_tile.x >= 0:
		%Inspector.visible = true
		_refresh_inspector()
	_refresh_stats()


func _on_stats_meta(m: String) -> void:
	if m.begins_with("mode:"):
		stats_mode = m.substr(5)
		_refresh_stats()
	elif m.begins_with("filter:"):
		chron_filter = m.substr(7)
		_refresh_stats()
	elif m.begins_with("act:"):
		_on_link(m)
	elif m.is_valid_int():
		_on_link(m)
	else:
		_focus_species(m)


func _focus_species(key: String) -> void:
	var keys = world.species_keys()
	var i = keys.find(key)
	if i >= 0:
		species_i = i
		map.overlay_species = key
		if map.overlay == "population":
			map.set_overlay("population")
		_refresh_view_row()
		_refresh_stats()


func _refresh_stats() -> void:
	if stats_panel == null or not stats_panel.visible or not (world is NatureWorld):
		return
	var sim: NatureSim = world.sim
	var focus = sim.keys.find(map.overlay_species)
	var modes = []
	for m in [["pop", "POPULATIONS"], ["lineages", "LINEAGES"], ["chronicle", "CHRONICLE"]]:
		modes.append("[url=mode:%s][color=#%s]%s[/color][/url]" % [m[0], _hex("light") if stats_mode == m[0] else _hex("rock"), m[1]])
	var hdr = stats_panel.find_child("StatsModes", true, false)
	hdr.text = " ".join(modes)
	pop_graph.visible = stats_mode == "pop"
	if stats_mode == "lineages":
		stats_text.text = world.lineages_text(_hex("rock"))
		return
	if stats_mode == "chronicle":
		stats_text.text = _chronicle_text(focus)
		return
	pop_graph.samples = world.population_history()
	pop_graph.focus = focus
	pop_graph.kinds = sim.p_kind
	pop_graph.queue_redraw()
	var muted = _hex("rock")
	var lines = ["[color=#%s]%s  %d animals  %d born, %d died  %s world[/color]" % [muted, world.time_text().to_lower(), sim.alive_count(), sim.births_total, sim.deaths_total, sim.cfg.boundary_mode],
		"[color=#%s]%s[/color]" % [muted, world.population_resolution_text()]]
	for si in sim.S:
		var k = sim.keys[si]
		var c = sim.pop[si]
		var col = _hex("light") if si == focus else (_hex("alert") if c == 0 else _hex(PopGraph.kind_color(sim.p_kind[si])))
		var note = "  gone" if c == 0 else ""
		lines.append("[url=%s][color=#%s]%-14s[/color][/url] %4d  [color=#%s]peak %d%s[/color]" % [k, col, sim.sdata[si]["name"], c, muted, sim.pop_peak[si], note])
	stats_text.text = "\n".join(lines)


## Chronicle (major events for the whole history plus the recent buffer), filtered.
func _chronicle_text(focus: int) -> String:
	var muted = _hex("rock")
	var f = []
	for k in CHRON_FILTERS:
		var label = k.to_upper() if k != "species" else (world.sim.sdata[focus]["name"].to_upper() if focus >= 0 else "SPECIES")
		f.append("[url=filter:%s][color=#%s]%s[/color][/url]" % [k, _hex("light") if chron_filter == k else muted, label])
	var out = [" ".join(f)]
	var all: Array = world.chronicle_all()
	var shown = []
	var sim: NatureSim = world.sim
	for i in range(all.size() - 1, -1, -1):
		var e = all[i]
		var k = String(e["kind"])
		var ok = true
		match chron_filter:
			"major":
				ok = k in NatureWorld.MAJOR_KINDS
			"species":
				ok = focus >= 0 and (int(e.get("sp", -1)) == focus or e["ids"].any(func(x): return x > 0 and x < sim.r_sp.size() and sim.r_sp[x] == focus))
			"lineage":
				ok = k == "lineage"
			"variant":
				ok = k in ["variant", "first_variant"]
			"climate":
				ok = k in CLIMATE_KINDS
		if ok:
			shown.append(e)
			if shown.size() >= 120:
				break
	for e in shown:
		var link = ""
		if e["ids"].size() > 0 and int(e["ids"][0]) > 0:
			link = " [url=%d][color=#%s]>[/color][/url]" % [int(e["ids"][0]), muted]
		out.append("[color=#%s]%s[/color]  %s%s" % [muted, world.format_time(e["t"]), e["text"], link])
	if shown.is_empty():
		out.append("[color=#%s]Nothing recorded for this filter yet.[/color]" % muted)
	return "\n".join(out)


func _on_link(meta) -> void:
	var m = String(meta)
	if m.begins_with("act:"):
		_on_action(m.substr(4))
		return
	var id = int(m)
	if id <= 0:
		return
	select_entity(id)
	var i = world.e_id.find(id)
	if i >= 0:
		map.cam = Vector2(world.e_tx[i] + 0.5, world.e_ty[i] + 0.5)
		map.clamp_cam()


## Inspector actions (Natural History lineage and genetics views).
func _on_action(a: String) -> void:
	var parts = a.split(":")
	match parts[0]:
		"mode":
			insp_mode = parts[1]
			fam_page = 0
			if insp_mode == "lineage":
				lineage_root = selected_id
		"genes":
			show_genotype = not show_genotype
		"fampage":
			fam_page = int(parts[1])
		"famexpand":
			fam_expand = not fam_expand
		"trait":
			lineage_trait = int(parts[1])
		"bookmark":
			if world.bookmarks.has(selected_id):
				world.remove_bookmark(selected_id)
			else:
				world.bookmark(selected_id)
		"rename":
			_show_rename(int(parts[1]))
			return
		"lineage":
			# open a bookmarked lineage from the side panel
			lineage_root = int(parts[1])
			insp_mode = "lineage"
			select_entity(lineage_root)
			return
		"followid":
			# explicit: follow a chosen living descendant (never automatic)
			var id = int(parts[1])
			insp_mode = "record"
			_on_link(str(id))
			if world.entity_alive(id):
				following = true
				_update_follow()
	_refresh_inspector()


func _show_rename(root: int) -> void:
	if rename_edit == null:
		rename_edit = LineEdit.new()
		rename_edit.name = "RenameEdit"
		rename_edit.placeholder_text = "lineage name"
		rename_edit.max_length = 40
		rename_edit.text_submitted.connect(func(t):
			world.rename_bookmark(int(rename_edit.get_meta("root")), t)
			rename_edit.visible = false
			_refresh_inspector()
			_refresh_stats())
		%InspBody.add_sibling(rename_edit)
	rename_edit.set_meta("root", root)
	rename_edit.text = world.bookmarks[root]["name"] if world.bookmarks.has(root) else ""
	rename_edit.visible = true
	rename_edit.grab_focus()


func _sync_view_size() -> void:
	map.view_size = %MapView.size
	map.clamp_cam()


# ---------------------------------------------------------------- frame
func _process(dt: float) -> void:
	var t0 = Time.get_ticks_usec()
	if world == null:
		if _nature_pending > 0:
			_nature_pending -= 1
			if _nature_pending == 0:
				# the boundary mode is fixed when the world is created
				var ncfg: NatureConfig = load("res://resources/nature/nature.tres").duplicate()
				ncfg.boundary_mode = boundary_mode
				_start_world(NatureWorld.new(seed_text, ncfg))
			return
		if init:
			var st = ObserverBoot.step(init, 30.0)
			if st == WorldInit.WARMUP and init.world:
				eco = init.world
				eco.visible = false            # original sprite nodes are never drawn here
				_start_world(LiveWorld.new(eco))
			elif st == WorldInit.FAILED:
				%Loading.text = init.retry_note
		return
	if _initial_zoom:
		if %MapView.size.x < 8.0:
			return
		_initial_zoom = false
		_sync_view_size()
		# large worlds open on the fit-to-world aggregate view, the river world at 2x
		map.set_zoom_level(0 if map.fit_k() > 2 else 2, map.view_size * 0.5)
	if map.view_size != %MapView.size:
		_sync_view_size()
	_run_sim(dt)
	_terrain_acc += dt
	if _terrain_acc >= 0.2:
		_terrain_acc = 0.0
		world.refresh_terrain()
	world.snapshot()
	_update_follow()
	_keyboard_pan(dt)
	map.selected_id = selected_id
	map.selected_tile = selected_tile
	map.refresh(dt)
	_insp_acc += dt
	if _insp_acc >= 0.25:
		_insp_acc = 0.0
		_refresh_inspector()
	_refresh_top()
	if world is NatureWorld:
		world.lineage_tick(4000)          # bounded lineage counting per frame
	_stats_acc += dt
	if _stats_acc >= 1.0:
		_stats_acc = 0.0
		_refresh_stats()
	frame_ms.append((Time.get_ticks_usec() - t0) / 1000.0)
	if frame_ms.size() > 600:
		frame_ms.pop_front()


## Fixed-step time control. The tick size never changes; when the machine cannot run
## the requested number of ticks inside the frame budget the backlog is dropped
## (simulation runs slower than requested) and the achieved rate is shown.
func _run_sim(dt: float) -> void:
	_rate_time += dt
	if _rate_time >= 1.0:
		achieved = _rate_ticks / _rate_time / world.ticks_per_second()
		_rate_ticks = 0
		_rate_time = 0.0
		_update_speed_availability()
	if paused:
		tick_acc = 0.0
		return
	tick_acc += minf(dt, 0.1) * speed * world.ticks_per_second()
	var n = int(tick_acc)
	if n <= 0:
		return
	tick_acc -= n
	var t_end = Time.get_ticks_usec() + int(SIM_BUDGET_MS * 1000.0)
	var done = 0
	while done < n:
		var t1 = Time.get_ticks_usec()
		world.advance(1)
		done += 1
		var ms = (Time.get_ticks_usec() - t1) / 1000.0
		tick_ms_ema = ms if tick_ms_ema == 0.0 else lerpf(tick_ms_ema, ms, 0.05)
		if Time.get_ticks_usec() >= t_end and not offline:
			break
	if done < n:
		tick_acc = 0.0
	_rate_ticks += done


## A speed is offered only if this machine can run it inside the frame budget,
## measured from the actual cost of a tick (with hysteresis).
func _update_speed_availability() -> void:
	if tick_ms_ema <= 0.0 or offline:
		return
	var max_speed = SIM_BUDGET_MS * 60.0 / (tick_ms_ema * world.ticks_per_second())
	for i in SPEEDS.size():
		var s = float(SPEEDS[i])
		if speed_ok[i] and max_speed < s * 0.8 and s > 1.0:
			speed_ok[i] = false
		elif not speed_ok[i] and max_speed > s * 1.1:
			speed_ok[i] = true
	if not speed_ok[SPEEDS.find(speed)]:
		for i in range(SPEEDS.size() - 1, -1, -1):
			if speed_ok[i] and SPEEDS[i] < speed:
				speed = SPEEDS[i]
				break
	_refresh_speed_buttons()


func max_speed_estimate() -> float:
	return SIM_BUDGET_MS * 60.0 / (maxf(0.001, tick_ms_ema) * world.ticks_per_second()) if tick_ms_ema > 0.0 else 0.0


func set_speed(s: int) -> void:
	var i = SPEEDS.find(s)
	if i < 0 or not speed_ok[i]:
		return
	speed = s
	paused = false
	_refresh_speed_buttons()


func set_paused(p: bool) -> void:
	paused = p
	_refresh_speed_buttons()


# ---------------------------------------------------------------- camera
func _keyboard_pan(dt: float) -> void:
	if %Menu.visible:
		return
	var v = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1
	if v != Vector2.ZERO:
		pan_by(v * PAN_SPEED * dt)


## Manual pan in view pixels; exits follow (zooming does not).
func pan_by(view_px: Vector2) -> void:
	following = false
	map.cam += view_px * float(map.agg_k) / float(map.cell_px())
	map.clamp_cam()


func zoom_step(dir: int, anchor: Vector2) -> void:
	var lvl = map.zoom_level()
	var lo = 0 if map.fit_k() > 1 else 1
	var nl = clampi(lvl + dir, lo, 4)
	if nl == lvl:
		return
	map.set_zoom_level(nl, anchor)
	_refresh_view_row()
	if following:
		_update_follow()


func go_home() -> void:
	following = false
	map.cam = Vector2(world.w, world.h) * 0.5
	map.clamp_cam()


func toggle_follow() -> void:
	if following:
		following = false
	elif selected_id != 0 and world.entity_alive(selected_id):
		following = true
		notice = ""
		_update_follow()
	_refresh_inspector()


func _update_follow() -> void:
	if not following or selected_id == 0:
		return
	var i = world.e_id.find(selected_id)
	if i < 0:
		# death or departure: stop tracking, keep the archived record selected
		following = false
		var info = world.entity_info(selected_id)
		notice = "%s %s: follow stopped" % [info.get("species", "Animal"), "died" if info.get("status", "") == "dead" else "left"]
		_refresh_inspector()
		return
	map.cam = Vector2(world.e_tx[i] + 0.5, world.e_ty[i] + 0.5)
	map.clamp_cam()


# ---------------------------------------------------------------- input
func _on_map_input(ev: InputEvent) -> void:
	if world == null:
		return
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_step(1, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_step(-1, mb.position)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = mb.pressed
			_drag_from = mb.position
			_cam_from = map.cam
			if mb.pressed:
				following = false
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			%Chooser.visible = false
			click_at(mb.position, mb.global_position)
		%MapView.accept_event()
	elif ev is InputEventMouseMotion and _drag:
		map.cam = _cam_from - (ev.position - _drag_from) * float(map.agg_k) / float(map.cell_px())
		map.clamp_cam()
		%MapView.accept_event()
	elif ev is InputEventMouseMotion:
		_hover(map.view_to_tile(ev.position))


## Selection through world-to-grid conversion. One occupant selects it, several open
## a chooser, none selects the tile.
func click_at(view_pos: Vector2, global_pos: Vector2 = Vector2.ZERO) -> void:
	var t = map.view_to_tile(view_pos)
	if not world.in_world(t.x, t.y):
		return
	var occ = map.occupants_at(t)
	if occ.size() == 1:
		select_entity(occ[0])
	elif occ.size() > 1:
		_open_chooser(occ, global_pos)
	else:
		select_tile(t)


## Place names under the pointer (regions, rivers, lakes are named by the world).
func _hover(t: Vector2i) -> void:
	if t == _hover_tile or place_label == null:
		return
	_hover_tile = t
	place_label.text = ("  " + world.place_name(t.x, t.y)) if world is NatureWorld else ""


func select_entity(id: int) -> void:
	if id != selected_id:
		following = false
		fam_page = 0
		if insp_mode == "lineage" and id != lineage_root:
			lineage_root = id
	selected_id = id
	selected_tile = Vector2i(-1, -1)
	notice = ""
	%Chooser.visible = false
	%Inspector.visible = true
	if stats_panel:
		stats_panel.visible = false
	_refresh_inspector()


func select_tile(t: Vector2i) -> void:
	selected_id = 0
	following = false
	selected_tile = t
	notice = ""
	%Inspector.visible = true
	if stats_panel:
		stats_panel.visible = false
	_refresh_inspector()


func clear_selection() -> void:
	selected_id = 0
	selected_tile = Vector2i(-1, -1)
	following = false
	notice = ""
	%Inspector.visible = false


func _open_chooser(ids: Array, at: Vector2) -> void:
	var box = %ChooserBox
	for c in box.get_children():
		c.queue_free()
	var head = Label.new()
	head.text = "%d HERE" % ids.size()
	head.add_theme_color_override("font_color", cat.pal("rock"))
	box.add_child(head)
	for id in ids:
		var info = world.entity_info(id)
		var act = ""
		for r in info.get("rows", []):
			if r[0] == "Activity":
				act = "  " + r[1]
		var b = Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s #%d%s" % [info.get("species", "?"), id, act]
		b.pressed.connect(select_entity.bind(id))
		box.add_child(b)
	%Chooser.visible = true
	%Chooser.reset_size()
	var vp = get_viewport_rect().size
	await get_tree().process_frame
	var sz = %Chooser.size
	%Chooser.position = Vector2(clampf(at.x + 8, 0, vp.x - sz.x), clampf(at.y + 8, 0, vp.y - sz.y))


func _unhandled_input(ev: InputEvent) -> void:
	if world == null or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var k: int = ev.physical_keycode
	match k:
		KEY_ESCAPE:
			if %Chooser.visible:
				%Chooser.visible = false
			elif %Menu.visible:
				%Menu.visible = false
			elif following:
				following = false
				_refresh_inspector()
			elif selected_id != 0 or selected_tile.x >= 0:
				clear_selection()
			else:
				%Menu.visible = true
		KEY_SPACE:
			set_paused(not paused)
		KEY_1:
			set_speed(1)
		KEY_2:
			set_speed(5)
		KEY_3:
			set_speed(20)
		KEY_HOME:
			go_home()
		KEY_F:
			toggle_follow()
		KEY_EQUAL, KEY_KP_ADD:
			zoom_step(1, map.view_size * 0.5)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom_step(-1, map.view_size * 0.5)
		KEY_V:
			set_view(view_names[(view_names.find(map.overlay) + 1) % view_names.size()])
		KEY_BRACKETLEFT:
			cycle_species(-1)
		KEY_BRACKETRIGHT:
			cycle_species(1)
		KEY_TAB:
			feed_expanded = not feed_expanded
			_refresh_feed()
		KEY_L:
			toggle_wildlife()
		KEY_P:
			toggle_stats()
		KEY_T:
			if world is LiveWorld:
				world.show_tracks = not world.show_tracks
		_:
			return
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- views
func set_view(name: String) -> void:
	map.set_overlay(name)
	_refresh_view_row()


## Optional wildlife layer. Shown by default only in the natural view at 1x-4x; the
## aggregate view and analytical overlays show habitat / data unless toggled on.
func toggle_wildlife() -> void:
	if map.overlay != "":
		map.show_wildlife_in_overlay = not map.show_wildlife_in_overlay
	elif map.agg_k > 1:
		map.show_wildlife_in_aggregate = not map.show_wildlife_in_aggregate
	else:
		map.show_wildlife = not map.show_wildlife
	_refresh_view_row()


func cycle_species(d: int) -> void:
	var keys = world.species_keys()
	if keys.is_empty():
		return
	species_i = posmod(species_i + d, keys.size())
	map.overlay_species = keys[species_i]
	map.set_overlay(map.overlay)
	_refresh_view_row()


func _toggle_drought() -> void:
	if world is SyntheticWorld:
		world.set_rain(SyntheticWorld.DROUGHT_RAIN if world.rain_target > 0.7 else 1.0)
		_refresh_view_row()


func _build_view_buttons() -> void:
	var row = %ViewButtons
	for c in row.get_children():
		c.queue_free()
	for v in view_names:
		var b = Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.name = "View_" + (v if v != "" else "natural")
		b.text = "NATURAL" if v == "" else world.overlays()[v]["label"]
		b.pressed.connect(set_view.bind(v))
		row.add_child(b)
	_refresh_view_row()


func _refresh_view_row() -> void:
	var accent = cat.pal("croc")
	var muted = cat.pal("rock")
	for b in %ViewButtons.get_children():
		var v = String(b.name).substr(5)
		var on = (v == "natural" and map.overlay == "") or v == map.overlay
		b.add_theme_color_override("font_color", accent if on else muted)
	var ov = map.overlay
	%SpeciesBtn.visible = ov == "population"
	%SpeciesBtn.text = "[%s]" % world.species_label(map.overlay_species).to_upper()
	%WildlifeBtn.visible = true
	%WildlifeBtn.add_theme_color_override("font_color", accent if map.wildlife_wanted() else muted)
	if world is SyntheticWorld:
		%FixtureBtn.text = "[RAIN %d%%]" % int(round(world.rain_target * 100.0))
	var lr = %LegendRow
	for c in lr.get_children():
		c.queue_free()
	lr.visible = ov != ""
	if ov == "":
		return
	var info = world.overlays()[ov]
	for item in info["legend"]:
		var sw = ColorRect.new()
		sw.color = cat.pal(item[0])
		sw.custom_minimum_size = Vector2(8, 8) * ui_scale
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lr.add_child(sw)
		var l = Label.new()
		l.text = item[1]
		lr.add_child(l)
	var n = Label.new()
	n.text = "  " + info["note"]
	n.add_theme_color_override("font_color", muted)
	n.clip_text = true
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(n)


# ---------------------------------------------------------------- panels
func _refresh_top() -> void:
	%TimeLabel.text = "WORLD %s" % world.time_text()
	var r = "PAUSED" if paused else "%.1fx" % achieved
	var ms = max_speed_estimate()
	if not speed_ok[2] and ms > 0.0:
		r += "  max %dx here" % int(ms)
	%RateLabel.text = r


func _refresh_speed_buttons() -> void:
	var accent = cat.pal("croc")
	var muted = cat.pal("rock")
	%PauseBtn.add_theme_color_override("font_color", accent if paused else muted)
	for i in SPEEDS.size():
		var b: Button = [%Speed1, %Speed5, %Speed20][i]
		b.disabled = not speed_ok[i]
		b.add_theme_color_override("font_color", accent if (SPEEDS[i] == speed and not paused) else muted)
		b.tooltip_text = "" if speed_ok[i] else "Not available: one tick costs %.2f ms here" % tick_ms_ema


func _clock(t: float) -> String:
	var s = int(floor(t))
	return "%02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


func _hex(name: String) -> String:
	return cat.pal(name).to_html(false)


## Natural History inspector: page links, then the chosen page.
func _nature_pages(info: Dictionary) -> String:
	var muted = _hex("rock")
	var light = _hex("light")
	var tabs = []
	for m in [["record", "RECORD"], ["traits", "TRAITS"], ["family", "FAMILY"], ["lineage", "LINEAGE"]]:
		tabs.append("[url=act:mode:%s][color=#%s]%s[/color][/url]" % [m[0], light if insp_mode == m[0] else muted, m[1]])
	var marked = world.bookmarks.has(selected_id)
	tabs.append("[url=act:bookmark][color=#%s]%s[/color][/url]" % [_hex("croc"), "[UNMARK]" if marked else "[BOOKMARK]"])
	if marked:
		tabs.append("[url=act:rename:%d][color=#%s][RENAME][/color][/url]" % [selected_id, muted])
	var body = " ".join(tabs) + "\n"
	match insp_mode:
		"traits":
			body += world.traits_text(selected_id, muted, show_genotype) + "\n"
		"family":
			body += world.family_text(selected_id, fam_page, fam_expand, muted) + "\n"
		"lineage":
			if lineage_root == 0:
				lineage_root = selected_id
			body += world.lineage_view_text(lineage_root, muted, lineage_trait) + "\n"
		_:
			body += "[color=#%s]FAMILY[/color]\n%s\n" % [light, world.lineage_text(selected_id, muted, light)]
	# an archived (dead or departed) animal: offer, never impose, a living descendant
	if not info.get("alive", false) and world.sim.kids.has(selected_id):
		world.lin.request(selected_id, 1.0)
		var r = world.lin.cache.get(selected_id)
		if r != null and r["living_ids"].size() > 0:
			var d = r["living_ids"][r["living_ids"].size() - 1]
			body += "[url=act:followid:%d][color=#%s][FOLLOW LIVING DESCENDANT #%d][/color][/url]\n" % [d, _hex("croc"), d]
	return body


func _refresh_inspector() -> void:
	if not %Inspector.visible or world == null:
		return
	var body = ""
	var hist_text = ""
	%InspGlyph.texture = null
	%FollowBtn.visible = false
	if selected_id != 0:
		var info = world.entity_info(selected_id)
		if info.is_empty():
			%InspTitle.text = "#%d" % selected_id
			body = "[color=#%s]No record.[/color]" % _hex("rock")
		else:
			var status = String(info.get("status", ""))
			%InspTitle.text = "%s #%d" % [String(info["species"]).to_upper(), selected_id]
			%InspGlyph.texture = _glyph_tex(info.get("key", "fallback"))
			var sub = []
			if info.get("stage", "") != "":
				sub.append(String(info["stage"]).to_upper())
			if status == "dead":
				sub.append("DECEASED %s" % world.format_time(info.get("end_t", 0.0)))
			elif status == "departed":
				sub.append("LEFT THE AREA %s" % world.format_time(info.get("end_t", 0.0)))
			elif status == "synthetic":
				sub.append("SYNTHETIC")
			if sub:
				body += "[color=#%s]%s[/color]\n" % [_hex("alert") if status in ["dead", "departed"] else _hex("light"), "  |  ".join(sub)]
			if info.has("end_text"):
				body += "[color=#%s]%s[/color]\n" % [_hex("alert"), info["end_text"]]
			for r in info.get("rows", []):
				body += "[color=#%s]%s[/color]  %s\n" % [_hex("rock"), r[0], r[1]]
			if world is NatureWorld:
				body += _nature_pages(info)
			elif status in ["dead", "departed"]:
				body += "[color=#%s]Descendants[/color]  none recorded\n" % _hex("rock")
			if notice != "":
				body += "[color=#%s]%s[/color]\n" % [_hex("alert"), notice]
			%FollowBtn.visible = info.get("alive", false)
			%FollowBtn.text = "[STOP FOLLOW]" if following else "[FOLLOW]"
			%FollowBtn.add_theme_color_override("font_color", cat.pal("croc"))
			var h = world.history(selected_id)
			hist_text = _history_text(h)
	elif selected_tile.x >= 0:
		var ti = world.tile_info(selected_tile.x, selected_tile.y)
		%InspTitle.text = ti.get("title", "TILE")
		for r in ti.get("rows", []):
			body += "[color=#%s]%s[/color]  %s\n" % [_hex("rock"), r[0], r[1]]
		var occ = map.occupants_at(selected_tile)
		body += "[color=#%s]Occupants[/color]  %d\n" % [_hex("rock"), occ.size()]
	%InspBody.text = body.strip_edges()
	%HistTitle.visible = selected_id != 0 and not world.synthetic
	%HistBody.visible = %HistTitle.visible
	%HistBody.text = hist_text


const ROUTINE := {"hunt_started": "hunts", "hunt_failed": "hunts abandoned", "bite": "bites", "lunge": "lunges",
	"drink_completed": "drinks", "drink_interrupted": "drinks interrupted", "alarm": "alarms", "portion_eaten": "meals",
	"attack_hit": "hits", "grapple": "grapples", "grapple_end": "releases", "yield": "yields", "group_change": "group moves"}


## Committed events for the selected ID, newest first, with their real timestamps.
## Routine actions are summarised as counts over the recorded window; significant
## events are listed, and consecutive repeats are shown once as "xN".
func _history_text(h: Array) -> String:
	if h.is_empty():
		return "[color=#%s]None recorded yet.[/color]" % _hex("rock")
	var counts = {}
	var life = []
	for e in h:
		if ROUTINE.has(e["kind"]):
			counts[ROUTINE[e["kind"]]] = int(counts.get(ROUTINE[e["kind"]], 0)) + 1
		else:
			life.append(e)
	var out = []
	var i = life.size() - 1
	while i >= 0 and out.size() < 8:
		var e = life[i]
		var n = 1
		while i - n >= 0 and life[i - n]["text"] == e["text"]:
			n += 1
		var col = _hex("alert") if e["kind"] in ["kill", "injured", "territory_lost", "death", "extinct"] else _hex("light")
		out.append("[color=#%s]%s[/color]  [color=#%s]%s%s[/color]" % [_hex("rock"), world.format_time(e["t"]), col, e["text"], "  x%d" % n if n > 1 else ""])
		i -= n
	if not counts.is_empty():
		var parts = []
		for k in counts:
			parts.append("%s %d" % [k, counts[k]])
		out.append("[color=#%s]Routine since %s:[/color] %s" % [_hex("rock"), world.format_time(h[0]["t"]), ", ".join(parts)])
	return "\n".join(out)


var _glyph_cache: Dictionary = {}


func _glyph_tex(key: String) -> Texture2D:
	if _glyph_cache.has(key):
		return _glyph_cache[key]
	var img = cat.atlas.get_image().get_region(Rect2i(cat.src(cat.cell_of(key))))
	var col = cat.color_of(key)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				img.set_pixel(x, y, col)
	img.resize(img.get_width() * 2 * ui_scale, img.get_height() * 2 * ui_scale, Image.INTERPOLATE_NEAREST)
	var t = ImageTexture.create_from_image(img)
	_glyph_cache[key] = t
	return t


func _on_event(e: Dictionary) -> void:
	if not e.get("significant", false):
		return
	feed.append(e)
	if feed.size() > 400:
		feed.pop_front()
	_refresh_feed()


func _refresh_feed() -> void:
	var n = FEED_LINES_EXPANDED if feed_expanded else FEED_LINES_COLLAPSED
	var lines = []
	for i in range(maxi(0, feed.size() - n), feed.size()):
		var e = feed[i]
		lines.append("[color=#%s]%s[/color]  %s" % [_hex("rock"), world.format_time(e["t"]), e["text"]])
	if lines.is_empty():
		lines.append("[color=#%s]No significant events yet.[/color]" % _hex("rock"))
	%Feed.text = "\n".join(lines)
