extends Node
## Boot/menu and run lifecycle (spec 9.1):
## BOOT -> MAIN_MENU -> LOADING (generate, populate, 5-minute warmup, validate,
## insert player; Procedural World Spec 10) -> RUNNING <-> PAUSED / ADAPTATION_PICK
## -> VICTORY / DEFEAT.

enum RunState { BOOT, MAIN_MENU, RUNNING, PAUSED, ADAPTATION_PICK, VICTORY, DEFEAT, LOADING }
const RUN_WORLD := preload("res://scenes/world/run_world.tscn")
const WORLD_GEN := preload("res://resources/balance/world_gen.tres")

var state: int = RunState.BOOT
var world = null
var forced_seed: int = -1
var forced_seed_text: String = ""
var init: WorldInit = null
var gen_cfg: WorldGenConfig = WORLD_GEN   # tests may substitute a shorter warmup
var loading: Control
var last_seed: String = ""
var last_explicit: bool = false
var muted: bool = false
var show_controls: bool = false
var pending_growth_notice: String = ""

@onready var world_holder: Node = $WorldHolder
@onready var hud = $UI/HUD
@onready var picker = $UI/AdaptationPicker
@onready var pause_menu = $UI/PauseMenu
@onready var results = $UI/Results
@onready var menu = $UI/MainMenu
@onready var debug_overlay = $UI/DebugOverlay
@onready var sfx = $Sfx
var feed_panel: Control
var presentation_enabled: bool = true   # tests/probes only: compare with the layer absent
var inspector: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().min_size = Vector2i(640, 360)
	world_holder.process_mode = Node.PROCESS_MODE_PAUSABLE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			forced_seed_text = WorldSeed.parse(arg.substr(7))
	menu.start_requested.connect(start_run)
	menu.seed_requested.connect(func(t): start_seed(t, true))
	menu.quit_requested.connect(func(): get_tree().quit())
	menu.observe_requested.connect(go_observer)
	picker.picked.connect(_on_picked)
	pause_menu.resume_requested.connect(_resume)
	pause_menu.restart_requested.connect(start_run)
	pause_menu.menu_requested.connect(go_menu)
	pause_menu.quit_requested.connect(func(): get_tree().quit())
	pause_menu.mute_toggled.connect(func(m): muted = m; sfx.set_muted(m))
	pause_menu.controls_toggled.connect(func(v): show_controls = v; hud.show_controls_pref = v)
	results.new_run_requested.connect(start_run)
	results.replay_requested.connect(func(): start_seed(last_seed, true))
	results.menu_requested.connect(go_menu)
	PresentationSettings.load_once()
	muted = PresentationSettings.muted
	sfx.set_muted(muted)
	feed_panel = Control.new()
	feed_panel.set_script(preload("res://scripts/ui/activity_feed_panel.gd"))
	feed_panel.name = "ActivityFeed"
	$UI.add_child(feed_panel)
	$UI.move_child(feed_panel, hud.get_index() + 1)
	inspector = Control.new()
	inspector.set_script(preload("res://scripts/ui/animal_inspector.gd"))
	inspector.name = "Inspector"
	$UI.add_child(inspector)
	$UI.move_child(inspector, feed_panel.get_index() + 1)
	pause_menu.presentation_changed.connect(_on_presentation_changed)
	loading = Control.new()
	loading.set_script(preload("res://scripts/ui/loading_screen.gd"))
	loading.name = "Loading"
	$UI.add_child(loading)
	loading.cancel_requested.connect(go_menu)
	loading.menu_requested.connect(go_menu)
	loading.new_seed_requested.connect(start_run)
	loading.retry_requested.connect(func(): start_seed(last_seed, true))
	go_menu()
	var args = OS.get_cmdline_user_args()
	if (args.has("--observer") or args.has("--fixture")) and not Engine.has_meta("observer_launched"):
		Engine.set_meta("observer_launched", true)
		go_observer.call_deferred()


## Observer mode (Natural History Sandbox visual spec): a separate scene that reads
## a fresh generated world through the glyph renderer. The run state is left as is.
func go_observer() -> void:
	_cancel_init()
	_free_world()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/observer/observer.tscn")


# ---------------------------------------------------------------- lifecycle
func go_menu() -> void:
	_cancel_init()
	_free_world()
	get_tree().paused = false
	state = RunState.MAIN_MENU
	_hide_panels()
	hud.visible = false
	if feed_panel:
		feed_panel.visible = false
		inspector.visible = false
	menu.visible = true


## New Run: a fresh random seed every time (spec 9), unless a debug --seed= was given.
func start_run() -> void:
	if forced_seed_text != "" and OS.is_debug_build():
		start_seed(forced_seed_text, true)
	else:
		start_seed(WorldSeed.random_seed(), false)


## Generate, warm up and enter a world for this exact seed (spec 1, 8.2, 9).
func start_seed(seed_text: String, explicit: bool) -> void:
	_cancel_init()
	_free_world()
	get_tree().paused = false
	_hide_panels()
	menu.visible = false
	hud.visible = false
	feed_panel.visible = false
	inspector.visible = false
	last_seed = seed_text
	last_explicit = explicit
	init = WorldInit.new(seed_text, explicit, gen_cfg, world_holder, RUN_WORLD)
	init.presentation_enabled = presentation_enabled
	loading.open(seed_text)
	state = RunState.LOADING


func _process(_dt: float) -> void:
	if state != RunState.LOADING or init == null:
		return
	var st = init.advance(gen_cfg.batch_budget_ms)
	loading.show_stage(init.stage_text(), init.retry_note)
	if st == WorldInit.DONE:
		var w = init.world
		print("World ready: ", JSON.stringify({"seed": init.seed_text, "attempt": init.report.get("accepted_attempt"), "timings_ms": init.report["timings_ms"]}))
		init = null
		loading.visible = false
		_enter_world(w)
	elif st == WorldInit.FAILED:
		push_warning("World init failed: " + JSON.stringify(init.report["attempts"]))
		loading.show_failed(init.retry_note, init.explicit_seed)
		init = null


## Tests/tools: drive the loading lifecycle to completion synchronously.
func finish_loading() -> void:
	while state == RunState.LOADING and init != null:
		_process(0.0)


func _cancel_init() -> void:
	if init:
		init.cancel()
		init = null
	if loading:
		loading.visible = false


func _enter_world(w) -> void:
	world = w
	world.running = true                 # real-time play continues from world time 05:00
	world.player_ctrl.clear_latches()   # held input from loading must not bite
	world.player_died.connect(_on_player_died)
	world.boss_died.connect(_on_boss_died)
	world.growth.milestones_queued.connect(_on_milestones)
	world.growth.stage_changed.connect(_on_stage_changed)
	world.meal_eaten.connect(func(e, _s): if e.is_player: sfx.play(&"consume"))
	world.cue.connect(_on_cue)
	world.player.feedback.connect(func(t): if t == "Struggle": sfx.play(&"hit"))
	hud.bind(world)
	hud.show_controls_pref = show_controls
	hud.visible = true
	debug_overlay.eco = world
	feed_panel.bind(world)
	feed_panel.visible = true
	inspector.bind(world)
	inspector.visible = true
	var dd = world.get_node_or_null("DebugDraw")
	if dd:
		dd.eco = world
	state = RunState.RUNNING


func _free_world() -> void:
	if world and is_instance_valid(world):
		world.teardown()
		world_holder.remove_child(world)
		world.queue_free()
	world = null
	hud.eco = null
	if feed_panel:
		feed_panel.eco = null
		inspector.eco = null
	debug_overlay.eco = null


func _hide_panels() -> void:
	picker.visible = false
	pause_menu.visible = false
	results.visible = false


func _pause() -> void:
	if state != RunState.RUNNING:
		return
	state = RunState.PAUSED
	get_tree().paused = true
	pause_menu.open(world.adaptations.names(), muted, show_controls, world.seed_text)


func _resume() -> void:
	if state != RunState.PAUSED:
		return
	pause_menu.visible = false
	state = RunState.RUNNING
	get_tree().paused = false
	world.player_ctrl.clear_latches()


# ---------------------------------------------------------------- progression
func _on_stage_changed(_idx: int, s: GrowthStage) -> void:
	pending_growth_notice = s.stage_name
	sfx.play(&"levelup")
	_flush_growth_notice.call_deferred()


func _flush_growth_notice() -> void:
	if pending_growth_notice != "" and state == RunState.RUNNING:
		hud.show_growth(pending_growth_notice)
		pending_growth_notice = ""


func _on_milestones(_count: int) -> void:
	if state == RunState.ADAPTATION_PICK or world.frozen:
		return
	state = RunState.ADAPTATION_PICK
	feed_panel.collapse()
	# release a feeding claim safely; resuming needs a new E press (Ecosystem Spec 8)
	world.player.stop_feed()
	world.player_ctrl.clear_latches()
	get_tree().paused = true
	_offer_next()


func _offer_next() -> void:
	var g = world.growth
	picker.open(world.adaptations.roll_offer(world.cfg.adaptation_offer_count), g.stage().stage_name, g.current_pick_milestone())


func _on_picked(a: AdaptationData) -> void:
	if state != RunState.ADAPTATION_PICK:
		return
	world.growth.resolve_pick(a)
	if world.growth.pending_picks > 0:
		_offer_next()   # refresh cards without resuming the world
		return
	picker.visible = false
	state = RunState.RUNNING
	get_tree().paused = false
	world.player_ctrl.clear_latches()
	_flush_growth_notice()


# ---------------------------------------------------------------- end of run
func _on_player_died() -> void:
	_end(false)


func _on_boss_died() -> void:
	_end(true)


func _end(victory: bool) -> void:
	if state == RunState.VICTORY or state == RunState.DEFEAT:
		return
	state = RunState.VICTORY if victory else RunState.DEFEAT
	picker.visible = false
	pause_menu.visible = false
	get_tree().paused = true
	results.open(victory, world)


func _on_presentation_changed() -> void:
	EcologyAudio.apply_volumes(preload("res://resources/balance/presentation.tres"))
	if world and feed_panel:
		feed_panel.expanded = PresentationSettings.feed == PresentationSettings.Feed.EXPANDED


func _on_cue(kind: StringName, _pos: Vector2) -> void:
	if world == null or world.player == null:
		return
	if _pos.distance_to(world.player.global_position) > 360.0:
		return
	match kind:
		&"hit": sfx.play(&"hit")
		&"roll": sfx.play(&"roll")
		&"kick": sfx.play(&"hit")
		&"snap": sfx.play(&"snap")
		&"splash": sfx.play(&"splash")


# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fullscreen"):
		var w = get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause"):
		if state == RunState.RUNNING:
			_pause()
		elif state == RunState.PAUSED:
			_resume()
		get_viewport().set_input_as_handled()
		return
	if state == RunState.RUNNING and world != null and not event.is_echo():
		if event.is_action_pressed(&"toggle_activity"):
			feed_panel.toggle()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"inspect_animal"):
			inspector.inspect_at(world.get_global_mouse_position())
			get_viewport().set_input_as_handled()
			return
	if not OS.is_debug_build() or world == null:
		return
	if event.is_action_pressed(&"debug_overlay"):
		debug_overlay.visible = not debug_overlay.visible
	elif event.is_action_pressed(&"debug_draw"):
		var dd = world.get_node_or_null("DebugDraw")
		if dd:
			dd.enabled = not dd.enabled
			dd.queue_redraw()
	elif state == RunState.RUNNING and event is InputEventKey and event.pressed and not event.echo:
		_debug_key(event.physical_keycode)


## Debug-build-only test commands (spec 11). Not bound in release builds.
func _debug_key(code: int) -> void:
	var g = world.growth
	var p: Crocodile = world.player
	match code:
		KEY_F5:  # set XP to next stage threshold (real milestone code)
			var nt = g.next_threshold()
			if nt > 0:
				g.add_xp(nt - g.xp)
		KEY_F6:
			_debug_spawn(&"gazelle")
		KEY_F7:
			_debug_spawn(&"zebra")
		KEY_F8:
			_debug_spawn(&"fish")
		KEY_F9:
			p.hp = p.max_hp
			p.stamina = p.max_stamina
		KEY_F2:  # developer view: cycle presentation layers (all / no icons / no traces / no audio / none)
			if world.presentation:
				var L = world.presentation.layers
				var order = [[true, true, true], [false, true, true], [true, false, true], [true, true, false], [false, false, false]]
				var cur = order.find([L["icons"], L["traces"], L["audio"]])
				var nx = order[(cur + 1) % order.size()]
				L["icons"] = nx[0]
				L["traces"] = nx[1]
				L["audio"] = nx[2]
				world.feedback.emit("Layers: icons %s traces %s audio %s" % nx)
		KEY_F10:
			start_seed(WorldSeed.random_seed(), false)


func _debug_spawn(kind: StringName) -> void:
	var p: Crocodile = world.player
	var pos = p.global_position + p.facing_vec() * 40.0
	if kind == &"fish":
		if not TerrainQuery.is_water(pos):
			return
		world.spawn_fish(pos, 0, pos)
	else:
		# nearest land point on the facing side
		for i in 40:
			var q = pos + p.facing_vec() * i * 4.0
			if TerrainQuery.at(q) == TerrainQuery.LAND and TerrainQuery.in_bounds(q, 8):
				world.spawn_herbivore(kind, q, 0)
				return
