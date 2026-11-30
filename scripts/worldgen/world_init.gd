class_name WorldInit
extends RefCounted
## Run initialization lifecycle (Procedural World Spec 1, 8.2, 9, 10):
## GENERATE -> POPULATE -> WARMUP -> VALIDATE_LIVE -> INSERT_PLAYER -> DONE
## (or FAILED / CANCELLED). Work is done in bounded slices by advance(), so the
## loading screen stays responsive; slice size never changes simulation state.

enum { GENERATE, POPULATE, WARMUP, VALIDATE_LIVE, INSERT_PLAYER, DONE, FAILED, CANCELLED }
const STAGE_TEXT := ["Generating river", "Populating wildlife", "Simulating ecosystem", "Entering world", "Entering world", "", "", ""]

var state: int = GENERATE
var seed_text: String
var explicit_seed: bool = false
var wcfg: WorldGenConfig
var holder: Node
var world_scene: PackedScene
var world = null
var gen: WorldGenerator
var world_attempt: int = 0
var static_k: int = 0
var layout: WorldLayout
var retry_note: String = ""          # factual retry message for the loading screen
var report: Dictionary = {}
var presentation_enabled: bool = true
var _t_stage: int = 0


func _init(p_seed: String, p_explicit: bool, p_cfg: WorldGenConfig, p_holder: Node, p_scene: PackedScene) -> void:
	seed_text = p_seed
	explicit_seed = p_explicit
	wcfg = p_cfg
	holder = p_holder
	world_scene = p_scene
	report = {"seed": seed_text, "generation_version": wcfg.generation_version, "simulation_version": wcfg.simulation_version,
		"config_hash": wcfg.config_hash(), "attempts": [], "timings_ms": {"terrain_habitat": 0, "populate": 0, "warmup": 0, "validate": 0, "insert": 0},
		"static_tries": 0}
	_t_stage = Time.get_ticks_usec()


func stage_text() -> String:
	if state == WARMUP and world:
		var s = int(floor(world.sim_time))
		return "Simulating ecosystem — %02d:%02d / 05:00" % [s / 60, s % 60]
	if state == GENERATE and static_k > 0:
		return "Establishing habitats"
	return STAGE_TEXT[clampi(state, 0, STAGE_TEXT.size() - 1)]


func _lap(key: String) -> void:
	var now = Time.get_ticks_usec()
	report["timings_ms"][key] = int(report["timings_ms"].get(key, 0)) + int((now - _t_stage) / 1000)
	_t_stage = now


## Do work for about `budget_ms` of wall time. Returns the current state.
func advance(budget_ms: float = 30.0) -> int:
	var t_end = Time.get_ticks_usec() + int(budget_ms * 1000.0)
	while Time.get_ticks_usec() < t_end:
		match state:
			GENERATE:
				_generate_one()
			POPULATE:
				_populate()
			WARMUP:
				_warmup_slice(t_end)
			VALIDATE_LIVE:
				_validate()
			INSERT_PLAYER:
				_insert()
			_:
				return state
	return state


func _generate_one() -> void:
	if gen == null:
		gen = WorldGenerator.new(wcfg, load("res://resources/balance/balance.tres"), load("res://resources/balance/ecology.tres"), _max_aquatic_radius())
	var L = gen.try_layout(seed_text, world_attempt, static_k)
	report["static_tries"] += 1
	static_k += 1
	if L != null and L.errors.is_empty():
		layout = L
		_lap("terrain_habitat")
		state = POPULATE
		return
	if static_k >= wcfg.static_attempts:
		report["attempts"].append({"world_attempt": world_attempt, "result": "static_failed", "reasons": gen.rejects.duplicate()})
		_next_world_attempt("No valid river layout")


## Largest aquatic body in the roster (navigation check, spec 3.4): the dominant croc
## or the largest ordinary croc stage, whichever is bigger.
func _max_aquatic_radius() -> float:
	var r = 0.0
	var eco: EcologyConfig = load("res://resources/balance/ecology.tres")
	for v in eco.npc_stats["radius"]:
		r = maxf(r, float(v))
	var boss: SpeciesProfile = load("res://resources/species/dominant_croc.tres")
	return maxf(r, boss.radius)


func _next_world_attempt(why: String) -> void:
	world_attempt += 1
	static_k = 0
	if world_attempt >= wcfg.world_attempts:
		state = FAILED
		retry_note = "Seed %s failed validation" % seed_text
		return
	retry_note = "%s — retrying (attempt %d of %d)" % [why, world_attempt + 1, wcfg.world_attempts]
	state = GENERATE


func _populate() -> void:
	world = world_scene.instantiate()
	world.presentation_enabled = false      # no presentation during warmup (spec 6.2)
	world.visible = false
	holder.add_child(world)
	world.roster = wcfg.roster
	world.start_generated(layout)
	_lap("populate")
	report["roster"] = {"fish": world.living_count(&"fish"), "gazelle": world.living_count(&"gazelle"), "zebra": world.living_count(&"zebra"),
		"croc": world.living_count(&"croc"), "boss": 1 if world.boss else 0}
	report["initial_digest"] = world.state_digest()
	state = WARMUP


func _warmup_slice(t_end: int) -> void:
	# step in small fixed batches; the batch size affects wall-time only
	var n = 0
	while world.tick_count < wcfg.warmup_ticks and Time.get_ticks_usec() < t_end:
		world.step(Ecosystem.TICK)
		n += 1
	if world.tick_count >= wcfg.warmup_ticks:
		_lap("warmup")
		state = VALIDATE_LIVE


func _validate() -> void:
	var inv = WorldViability.invariants(world)
	var why = WorldViability.viability(world, wcfg)
	var entry = {}
	if inv.is_empty() and why.is_empty():
		var jr = world.growth_stages[0].radius if world.growth_stages.size() > 0 else 5.0
		entry = WorldViability.choose_entry(world, wcfg, jr, WorldSeed.rng(seed_text, wcfg.generation_version, "entry", world_attempt))
		if entry.is_empty():
			why.append("no_entry_candidate")
	_lap("validate")
	var rec = {"world_attempt": world_attempt, "static_attempt": layout.static_attempt, "profile": String(layout.profile),
		"warm_digest": world.state_digest(), "event_digest": world.event_digest(), "invariants": inv, "viability": why}
	report["attempts"].append(rec)
	if not inv.is_empty() or not why.is_empty():
		if not inv.is_empty():
			push_error("World init: simulation invariant failed (bug, not bad luck): %s" % str(inv))
		_free_world()
		_next_world_attempt("Ecosystem not viable" if inv.is_empty() else "Simulation check failed")
		return
	report["entry"] = {"x": int(entry["pos"].x), "y": int(entry["pos"].y), "candidates": entry["count"]}
	report["layout"] = layout.summary()
	report["entry_pos"] = entry["pos"]
	report["entry_facing"] = entry["facing"]
	state = INSERT_PLAYER


func _insert() -> void:
	world.presentation_enabled = presentation_enabled
	world.insert_player(report["entry_pos"], report["entry_facing"])
	world.visible = true
	_lap("insert")
	report["accepted_attempt"] = world_attempt
	state = DONE


func _free_world() -> void:
	if world and is_instance_valid(world):
		world.teardown()
		if world.get_parent():
			world.get_parent().remove_child(world)
		world.free()
	world = null


func cancel() -> void:
	if state == DONE:
		return
	_free_world()
	state = CANCELLED


## Generate + populate only (tests / tools): returns with the world at tick 0.
func prepare() -> int:
	while state == GENERATE:
		_generate_one()
	if state == POPULATE:
		_populate()
	return state


## Run to completion synchronously (tests / tools).
func run_blocking() -> int:
	while state < DONE:
		advance(1000.0)
	return state
