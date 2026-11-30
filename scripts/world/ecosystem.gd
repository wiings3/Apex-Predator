class_name Ecosystem
extends Node2D
## Self-running river ecosystem (MVP spec 3.2, 1, 7 + Ecosystem Spec v1.0).
## EcosystemWorld role: run-local entity registry, clocks, tick order, RNG streams,
## deaths, carcasses, cues and the habitat / territory / migration services.
## Nothing here depends on the camera, the player's XP or idle status.

signal feedback(text: String)
signal damage_number(pos: Vector2, amount: float, to_player: bool)
signal player_died
signal boss_died
signal meal_eaten(eater: Animal, carcass_species: StringName)
signal grapple_event(kind: StringName)
signal cue(kind: StringName, pos: Vector2)

const TICK := 1.0 / 60.0
const SCN_CROC := preload("res://scenes/animals/crocodile.tscn")
const SCN_FISH := preload("res://scenes/animals/fish.tscn")
const SCN_GAZELLE := preload("res://scenes/animals/gazelle.tscn")
const SCN_ZEBRA := preload("res://scenes/animals/zebra.tscn")
const SCN_CARCASS := preload("res://scenes/world/carcass.tscn")
const NPC_TEX := [preload("res://art/croc_juvenile.png"), preload("res://art/croc_subadult.png"), preload("res://art/croc_rival.png"), preload("res://art/croc_apex.png")]

@export var cfg: BalanceConfig
@export var fish_profile: SpeciesProfile
@export var gazelle_profile: SpeciesProfile
@export var zebra_profile: SpeciesProfile
@export var rival_profile: SpeciesProfile
@export var boss_profile: SpeciesProfile
@export var growth_stages: Array[GrowthStage] = []
@export var adaptation_pool: Array[AdaptationData] = []
@export var player_textures: Array[Texture2D] = []
@export var eco_cfg: EcologyConfig

var rng := RandomNumberGenerator.new()
var seed_value: int = 0
var seed_text: String = "0"          # canonical decimal seed (Procedural World Spec 2.1)
var stream_version: int = 1
var roster: String = "baseline"      # wildlife roster (Species Spec 11); set before start_generated
var layout: WorldLayout = null       # generated world (null on the authored test fixture)
var rng_adapt := RandomNumberGenerator.new()
var arrival_tick: int = -1           # tick at which the player entered (-1: not yet / fixture)
var arrival_time: float = 0.0        # world time of arrival; player time = sim_time - arrival_time
var sim_time: float = 0.0
var tick_count: int = 0
var next_id: int = 1
var frozen: bool = false
var running: bool = false

var animals: Array[Animal] = []
var carcasses: Array = []
var graveyard: Array = []          # dead/departed animal nodes, freed with the world
var grapples: GrappleController
var player: Crocodile
var player_ctrl: PlayerController
var boss: Crocodile
var growth: GrowthController
var adaptations: AdaptationController

# ---- living ecosystem services (Ecosystem Spec 1.1)
var ecology_on: bool = true
var observer: bool = false          # test-only: player absent as a physical participant
var rng_traits := RandomNumberGenerator.new()
var rng_wander := RandomNumberGenerator.new()
var rng_res := RandomNumberGenerator.new()
var rng_mig := RandomNumberGenerator.new()
var habitat: HabitatMap
var traces: TraceManager             # physical evidence (Experience Addendum 7)
var presentation = null              # EcoPresentation (read-only experience layer)
var presentation_enabled: bool = true
var pres_cfg: PresentationConfig = preload("res://resources/balance/presentation.tres")
var spatial: SpatialHash
var telemetry: EcologyTelemetry
var territory: TerritoryManager
var migration: MigrationManager
var groups: Dictionary = {}         # id -> SocialGroup
var next_group_id: int = 1
var group_index: Dictionary = {}    # "fish0" -> SocialGroup (spawn indices)
var cues: Array = []                # {kind, pos, t, range, src}
var need_acc: float = 0.0
var group_acc: float = 0.0
var terr_acc: float = 0.0
var snap_acc: float = 0.0
var deaths_by_cause: Dictionary = {}
var growth_events: int = 0
var player_bodies: Dictionary = {}  # carcass death ids the player has eaten from
var carcass_ledgers: Array = []     # finished bodies: [total, eaten, decayed, remaining]
var peak_cues: int = 0
var peak_animals: int = 0

# results / debug counters
var player_consumed := {"fish": 0, "gazelle": 0, "zebra": 0, "rival_croc": 0}
var player_kills: int = 0
var npc_kills: int = 0
var npc_meals: int = 0             # portions eaten by NPCs
var death_cause: String = ""
var player_dead: bool = false
var boss_dead: bool = false
var entities_layer: Node2D
var carcass_layer: Node2D


func _ready() -> void:
	_ensure_layers()


func _ensure_layers() -> void:
	if entities_layer and carcass_layer:
		return
	entities_layer = get_node_or_null("Entities")
	carcass_layer = get_node_or_null("Carcasses")
	if entities_layer == null:
		entities_layer = Node2D.new()
		entities_layer.name = "Entities"
		add_child(entities_layer)
	if carcass_layer == null:
		carcass_layer = Node2D.new()
		carcass_layer.name = "Carcasses"
		add_child(carcass_layer)
		move_child(carcass_layer, 0)


static func configure_statics(balance: BalanceConfig, eco_c: EcologyConfig = null) -> void:
	TerrainQuery.setup(balance)
	CombatResolver.cfg = balance
	Perception.cfg = balance
	if not Relations.ready():
		Relations.load_catalog()
	if eco_c:
		EcoMemory.cfg = eco_c
		EcoSense.cfg = eco_c
		SpeciesKit.ec = eco_c


## Build a fresh run. Pass seed < 0 for a fresh random seed.
## `p_observer` (tests only) keeps the player out of the simulation entirely.
func start_run(p_seed: int = -1, populate: bool = true, p_observer: bool = false) -> void:
	_ensure_layers()
	if eco_cfg == null:
		eco_cfg = EcologyConfig.new()
	configure_statics(cfg, eco_cfg)
	if p_seed < 0:
		var r = RandomNumberGenerator.new()
		r.randomize()
		p_seed = r.randi() & 0x7fffffff
	seed_value = p_seed
	seed_text = str(p_seed)
	stream_version = 1
	layout = null
	arrival_tick = 0
	arrival_time = 0.0
	rng_adapt.seed = WorldSeed.stream(seed_text, stream_version, "adaptations")
	rng.seed = p_seed
	rng.state = 0
	rng.seed = p_seed
	# independent seeded streams: traits, wandering, resources, migration
	rng_traits.seed = hash([p_seed, "traits"])
	rng_wander.seed = hash([p_seed, "wander"])
	rng_res.seed = hash([p_seed, "res"])
	rng_mig.seed = hash([p_seed, "mig"])
	observer = p_observer
	telemetry = EcologyTelemetry.new(self, eco_cfg.event_ring)
	telemetry.emitted.connect(_on_sim_event)
	traces = TraceManager.new(self, pres_cfg)
	if presentation_enabled:
		presentation = EcoPresentation.new()
		presentation.name = "Presentation"
		add_child(presentation)
		presentation.setup(self)
	spatial = SpatialHash.new()
	habitat = HabitatMap.new(self, eco_cfg)
	habitat.build(rng_res)
	territory = TerritoryManager.new(self)
	_setup_roster()
	if added_species().any(func(sp): return "insects" in wild_profile(sp).diet):
		habitat.build_insects(WorldSeed.rng(str(seed_value), stream_version, "insects", 0))
	migration = MigrationManager.new(self, eco_cfg)
	grapples = GrappleController.new(self)
	_spawn_player()
	if observer:
		animals.erase(player)
		player.visible = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.global_position = Vector2(-500, -500)
	if populate:
		_spawn_boss_and_rivals()
		_spawn_initial_prey()
	spatial.rebuild(animals)
	telemetry.event("run_start", {"seed": seed_value, "observer": observer, "habitat_errors": habitat.validation_errors.size()})
	running = true


# ================================================================ generated worlds (Procedural World Spec)
## Build a player-absent world from a validated layout. The run then advances only
## through step() (WarmupController) until insert_player().
func start_generated(L: WorldLayout, populate: bool = true) -> void:
	_ensure_layers()
	if eco_cfg == null:
		eco_cfg = EcologyConfig.new()
	TerrainQuery.setup_layout(cfg, L)
	CombatResolver.cfg = cfg
	Perception.cfg = cfg
	EcoMemory.cfg = eco_cfg
	EcoSense.cfg = eco_cfg
	SpeciesKit.ec = eco_cfg
	if not Relations.ready():
		Relations.load_catalog()
	layout = L
	seed_text = L.seed_text
	seed_value = WorldSeed.to_int(L.seed_text)
	stream_version = L.generation_version
	var att = L.world_attempt
	rng = WorldSeed.rng(seed_text, stream_version, "population_live", att)
	rng_traits = WorldSeed.rng(seed_text, stream_version, "traits", att)
	rng_wander = WorldSeed.rng(seed_text, stream_version, "wander", att)
	rng_res = WorldSeed.rng(seed_text, stream_version, "resources_live", att)
	rng_mig = WorldSeed.rng(seed_text, stream_version, "migration", att)
	rng_adapt = WorldSeed.rng(seed_text, stream_version, "adaptations", att)
	observer = false
	arrival_tick = -1
	arrival_time = 0.0
	telemetry = EcologyTelemetry.new(self, eco_cfg.event_ring)
	telemetry.emitted.connect(_on_sim_event)
	traces = TraceManager.new(self, pres_cfg)
	spatial = SpatialHash.new()
	habitat = HabitatMap.new(self, eco_cfg)
	habitat.build_from_layout(L)
	territory = TerritoryManager.new(self)
	_setup_roster()
	migration = MigrationManager.new(self, eco_cfg)
	grapples = GrappleController.new(self)
	player = null
	if added_species().any(func(sp): return "insects" in wild_profile(sp).diet):
		habitat.build_insects(WorldSeed.rng(seed_text, stream_version, "insects", att))
	if populate:
		_populate_generated(L)
		_populate_roster(WorldSeed.rng(seed_text, stream_version, "roster", att))
	spatial.rebuild(animals)
	telemetry.event("run_start", {"seed": seed_text, "profile": String(L.profile), "attempt": att, "generated": true})
	var river = get_node_or_null("River")
	if river and river.has_method("rebuild"):
		river.boss_home = L.boss_home
		river.sandbanks = L.sandbanks
		river.rebuild()
	running = false


## Starting community (spec 5): counts from the existing population settings, positions
## from the generated plan; no player, no player-distance rules.
func _populate_generated(L: WorldLayout) -> void:
	boss = spawn_croc(boss_profile, L.boss_home, L.boss_home, rng.randf_range(-PI, PI))
	for h in L.rival_homes:
		spawn_croc(rival_profile, h, h, rng.randf_range(-PI, PI), true, 2, eco_cfg.initial_rival_xp)
	var school = 0
	for fs in L.fish_schools:
		var anchor: Vector2 = fs["anchor"]
		for i in 4:
			for attempt in 40:
				var p = anchor + Vector2(rng.randf_range(-30, 30), rng.randf_range(-25, 25))
				if TerrainQuery.at(p) == TerrainQuery.DEEP and _far_enough(p, 8.0):
					spawn_fish(p, school, anchor)
					break
		school += 1
	var gi = {"gazelle": 0, "zebra": 0}
	for h in L.herds:
		var kind = StringName(h["species"])
		var target = cfg.gazelle_target if kind == &"gazelle" else cfg.zebra_target
		var nh = L.herds.filter(func(x): return x["species"] == h["species"]).size()
		var per = target / maxi(1, nh)
		var c: Vector2 = h["center"]
		for i in per:
			for attempt in 60:
				var p: Vector2 = c + Vector2(rng.randf_range(-36, 36), rng.randf_range(-36, 36))
				if TerrainQuery.at(p) == TerrainQuery.LAND and TerrainQuery.in_bounds(p, 8) and absf(TerrainQuery.lateral(p)) > TerrainQuery.wet_half(p.y) + 12.0 \
						and signf(TerrainQuery.lateral(p)) == float(h["side"]) and _far_enough(p, 8.0):
					spawn_herbivore(kind, p, gi[h["species"]], h["home"])
					break
		gi[h["species"]] += 1


## Player arrival (spec 7): a juvenile at normal starting stats enters an existing world.
## Nothing else is touched; the presentation layer attaches without replaying history.
func insert_player(pos: Vector2, facing: float) -> void:
	_spawn_player(pos, facing)
	arrival_tick = tick_count
	arrival_time = sim_time
	spatial.rebuild(animals)
	telemetry.event("player_arrived", {"id": player.entity_id, "world_t": snappedf(sim_time, 0.01), "player_t": 0.0,
		"x": int(pos.x), "y": int(pos.y)})
	attach_presentation()


func attach_presentation() -> void:
	if presentation_enabled and presentation == null:
		presentation = EcoPresentation.new()
		presentation.name = "Presentation"
		add_child(presentation)
		presentation.setup(self)
	for a in animals:
		a.update_visual()


## Canonical simulation state digest (Procedural World Spec 6.3): stable IDs, quantized
## numbers (positions 0.01 px, stats/resources 0.001); no node IDs, no cosmetic state.
func state_rows() -> Array:
	var rows: Array = []
	var q2 = func(v: float) -> int: return int(round(v * 100.0))
	var q3 = func(v: float) -> int: return int(round(v * 1000.0))
	rows.append(["t", tick_count, next_id, next_event_id_safe()])
	var list = animals.duplicate()
	list.sort_custom(func(a, b): return a.entity_id < b.entity_id)
	for a in list:
		rows.append(["a", a.entity_id, String(a.species), a.alive, q2.call(a.global_position.x), q2.call(a.global_position.y),
			q2.call(a.velocity.x), q2.call(a.velocity.y), q3.call(a.facing), q3.call(a.hp), q3.call(a.max_hp), q3.call(a.stamina),
			q3.call(a.hunger), q3.call(a.thirst), q3.call(a.fatigue), q3.call(a.fear), a.group.id if a.group else 0,
			int(a.act) if a is Crocodile else -1, a.npc_stage if a is Crocodile else -1, a.npc_xp if a is Crocodile else -1,
			a.grapple != null, a.injured_flag, String(a.activity)])
	for st in habitat.sites:
		rows.append(["s", st.id, q3.call(st.stock), st.slot_holder.map(func(h): return h.entity_id if h and is_instance_valid(h) else 0)])
	var cl = carcasses.duplicate()
	cl.sort_custom(func(a, b): return a.death_id < b.death_id)
	for c in cl:
		rows.append(["c", c.death_id, c.portions_left, c.portions_eaten, c.portions_decayed, q2.call(c.global_position.x), q2.call(c.global_position.y)])
	var ck = territory.claims.keys()
	ck.sort()
	for id in ck:
		rows.append(["claim", id, q2.call(territory.claims[id]["pos"].x), q2.call(territory.claims[id]["pos"].y)])
	var gk = groups.keys()
	gk.sort()
	for id in gk:
		var g = groups[id]
		rows.append(["g", id, g.leader.entity_id if g.leader and is_instance_valid(g.leader) else 0, g.members.map(func(m): return m.entity_id)])
	var bk = migration.budgets.keys()
	bk.sort()
	for k in bk:
		rows.append(["b", k, q3.call(migration.budgets[k]), migration.reserved(k)])
	rows.append(["tr", traces.total()])
	return rows


func next_event_id_safe() -> int:
	return telemetry.next_event_id if telemetry else 0


func state_digest() -> String:
	return var_to_str(state_rows()).sha256_text().substr(0, 16)


func event_digest() -> String:
	return "%016x" % (telemetry.ev_digest & 0xFFFFFFFFFFFF) if telemetry else ""


func player_time() -> float:
	return maxf(0.0, sim_time - arrival_time) if arrival_tick >= 0 else 0.0


## Physical evidence that belongs to the simulation, not the presentation layer:
## disturbance marks from lunges and depleted remains (Experience Addendum 7).
func _on_sim_event(raw: Dictionary) -> void:
	match String(raw.get("kind", "")):
		"lunge":
			traces.on_disturbance(Vector2(float(raw.get("x", 0)), float(raw.get("y", 0))), int(raw["ev"]))


# ================================================================ spawning
func _new_id() -> int:
	var i = next_id
	next_id += 1
	return i


func _spawn_player(pos: Vector2 = Vector2.INF, facing: float = PI * 0.5) -> void:
	player = SCN_CROC.instantiate()
	player.is_player = true
	player.name = "Player"
	entities_layer.add_child(player)
	player.global_position = cfg.player_start if pos == Vector2.INF else pos
	player.init_animal(self, _new_id(), null)
	player.facing = facing
	adaptations = AdaptationController.new(adaptation_pool, rng_adapt)
	growth = GrowthController.new(player, growth_stages, adaptations, cfg.adaptation_milestones)
	growth.stage_changed.connect(_on_player_stage)
	_apply_player_texture()
	player_ctrl = PlayerController.new(player)
	player.controller = player_ctrl
	player.feedback.connect(func(t): feedback.emit(t))
	animals.append(player)


func _on_player_stage(_idx: int, _s: GrowthStage) -> void:
	_apply_player_texture()


func _apply_player_texture() -> void:
	if player and player.sprite and growth and growth.stage_index < player_textures.size():
		player.sprite.texture = player_textures[growth.stage_index]


func spawn_croc(profile: SpeciesProfile, pos: Vector2, home: Vector2, facing: float, claim: bool = true, stage: int = 2, xp: int = -1) -> Crocodile:
	var c: Crocodile = SCN_CROC.instantiate()
	entities_layer.add_child(c)
	c.global_position = pos
	c.init_animal(self, _new_id(), profile)
	c.facing = facing
	c.home = home
	if profile.is_boss:
		c.name = "DominantCroc"
		c.sprite.texture = preload("res://art/croc_dominant.png")
	else:
		c.sprite.texture = preload("res://art/croc_rival.png")
	_init_ecology(c, null)
	if not profile.is_boss:
		npc_set_stage(c, stage, xp if xp >= 0 else eco_cfg.npc_thresholds[stage], true)
		c.npc_start_xp = c.npc_xp
	var own_claim = claim and not profile.is_boss
	c.controller = CrocodileAI.new(c, home, own_claim)
	animals.append(c)
	if own_claim and territory:
		territory.claim(c, home)
	EcoMemory.seed_knowledge(c, home, eco_cfg.known_site_radius, [&"deep", &"aquatic", &"drink"], 99)
	return c


func spawn_fish(pos: Vector2, school: int, anchor: Vector2) -> Animal:
	var g = _group_for_index(&"fish", school, anchor)
	return _spawn_fish_in(pos, g, anchor)


func _spawn_fish_in(pos: Vector2, g: SocialGroup, anchor: Vector2) -> Animal:
	var f: Animal = SCN_FISH.instantiate()
	entities_layer.add_child(f)
	f.global_position = pos
	f.init_animal(self, _new_id(), fish_profile)
	f.facing = rng.randf_range(-PI, PI)
	_init_ecology(f, g)
	f.controller = FishAI.new(f, g, anchor)
	animals.append(f)
	EcoMemory.seed_knowledge(f, anchor, eco_cfg.known_site_radius, [&"aquatic", &"deep"], 99)
	return f


func spawn_herbivore(kind: StringName, pos: Vector2, group: int, p_home: Vector2 = Vector2.INF) -> Animal:
	var homes = cfg.gazelle_homes if kind == &"gazelle" else cfg.zebra_homes
	var home: Vector2 = homes[clampi(group, 0, homes.size() - 1)] if p_home == Vector2.INF else p_home
	if signf(TerrainQuery.lateral(home)) != signf(TerrainQuery.lateral(pos)):
		home = pos
	var g = _group_for_index(kind, group, home)
	return _spawn_herbivore_in(kind, pos, g, home)


func _spawn_herbivore_in(kind: StringName, pos: Vector2, g: SocialGroup, home: Vector2) -> Animal:
	var prof = gazelle_profile if kind == &"gazelle" else zebra_profile
	var scn = SCN_GAZELLE if kind == &"gazelle" else SCN_ZEBRA
	var h: Animal = scn.instantiate()
	entities_layer.add_child(h)
	h.global_position = pos
	h.init_animal(self, _new_id(), prof)
	h.facing = rng.randf_range(-PI, PI)
	_init_ecology(h, g)
	h.controller = HerbivoreAI.new(h, g, home)
	animals.append(h)
	var side = -1 if TerrainQuery.lateral(home) < 0.0 else 1
	EcoMemory.seed_knowledge(h, home, eco_cfg.known_site_radius, [&"grass", &"drink", &"rest"], side)
	return h


func new_group(species: StringName, home: Vector2) -> SocialGroup:
	var g = SocialGroup.new()
	g.id = next_group_id
	next_group_id += 1
	g.species = species
	g.home = home
	g.center = home
	groups[g.id] = g
	var sp = eco_cfg.herd_need_spread
	g.set_meta("mean_h", rng_traits.randf_range(15.0 + sp, 75.0 - sp))
	g.set_meta("mean_t", rng_traits.randf_range(10.0 + sp, 85.0 - sp))
	g.set_meta("mean_f", rng_traits.randf_range(sp, 35.0))
	return g


func _group_for_index(species: StringName, idx: int, home: Vector2) -> SocialGroup:
	var k = "%s%d" % [species, idx]
	var g = group_index.get(k)
	if g == null or (g.living().is_empty() and not g.members.is_empty()):
		g = new_group(species, home)
		group_index[k] = g
	return g


## Traits (fixed for the run), initial needs, group membership (spec 3.1, 3.2).
func _init_ecology(a: Animal, g: SocialGroup) -> void:
	if a.is_boss:
		for k in a.traits.keys():
			a.traits[k] = 1.0
		a.hunger = rng_traits.randf_range(35.0, 55.0)
	else:
		for k in ["bold", "aware", "aggr", "social", "persist"]:
			a.traits[k] = rng_traits.randf_range(eco_cfg.trait_min, eco_cfg.trait_max)
		a.awareness *= a.traits["aware"]
		var sp = eco_cfg.herd_need_spread
		if g:
			a.hunger = clampf(g.get_meta("mean_h") + rng_traits.randf_range(-sp, sp), 15.0, 75.0)
			a.thirst = clampf(g.get_meta("mean_t") + rng_traits.randf_range(-sp, sp), 10.0, 85.0) if (a.profile and a.profile.drinks) else 0.0
			a.fatigue = clampf(g.get_meta("mean_f") + rng_traits.randf_range(-sp, sp), 0.0, 35.0)
		else:
			a.hunger = rng_traits.randf_range(15.0, 75.0)
			a.thirst = 0.0
			a.fatigue = rng_traits.randf_range(0.0, 35.0)
	if g:
		a.group = g
		g.members.append(a)
		if g.leader == null:
			g.leader = a
		else:
			g.elect()
	if telemetry:
		a.spawn_event = telemetry.event("spawn", {"id": a.entity_id, "sp": String(a.species), "group": g.id if g else 0, "x": int(a.global_position.x), "y": int(a.global_position.y)})


func _spawn_boss_and_rivals() -> void:
	boss = spawn_croc(boss_profile, cfg.boss_home, cfg.boss_home, -PI * 0.5)
	for h in cfg.rival_homes:
		spawn_croc(rival_profile, h, h, rng.randf_range(-PI, PI), true, 2, eco_cfg.initial_rival_xp)


func _far_enough(p: Vector2, min_d: float) -> bool:
	for a in animals:
		if a.alive and a.global_position.distance_to(p) < min_d:
			return false
	return true


func _spawn_initial_prey() -> void:
	var school = 0
	for y in cfg.fish_school_ys:
		var anchor = Vector2(TerrainQuery.center_x(y), y)
		for i in 4:
			for attempt in 30:
				var p = anchor + Vector2(rng.randf_range(-30, 30), rng.randf_range(-25, 25))
				if TerrainQuery.is_water(p) and p.distance_to(cfg.player_start) >= 45.0 and _far_enough(p, 8.0):
					spawn_fish(p, school, anchor)
					break
		school += 1
	for kind in [&"gazelle", &"zebra"]:
		var homes = cfg.gazelle_homes if kind == &"gazelle" else cfg.zebra_homes
		var per = (cfg.gazelle_target if kind == &"gazelle" else cfg.zebra_target) / homes.size()
		for g in homes.size():
			for i in per:
				for attempt in 40:
					var p: Vector2 = homes[g] + Vector2(rng.randf_range(-45, 45), rng.randf_range(-45, 45))
					if TerrainQuery.at(p) == TerrainQuery.LAND and TerrainQuery.in_bounds(p, 8) and _far_enough(p, 8.0):
						spawn_herbivore(kind, p, g)
						break


# ---------------------------------------------------------------- NPC growth (spec 7.3)
func npc_set_stage(c: Crocodile, stage: int, xp: int, fresh: bool = false) -> void:
	var st: Dictionary = eco_cfg.npc_stats
	var old_hp = c.max_hp
	var old_st = c.max_stamina
	var hp_def = old_hp - c.hp
	var st_def = old_st - c.stamina
	c.npc_stage = stage
	c.npc_xp = xp
	c.max_hp = st["max_hp"][stage]
	c.max_stamina = st["max_stamina"][stage]
	c.grip = st["grip"][stage]
	c.resistance = st["resistance"][stage]
	c.bite_damage = st["bite_damage"][stage]
	c.water_speed = st["water_speed"][stage]
	c.land_speed = st["land_speed"][stage]
	c.acceleration = st["acceleration"][stage]
	c.turn_rate = st["turn_rate"][stage]
	c.snout_offset = st["snout_offset"][stage]
	c.bite_reach = st["bite_reach"][stage]
	c.stamina_regen = st["stamina_regen"][stage]
	c.awareness = st["awareness"][stage] * float(c.traits.get("aware", 1.0))
	c.set_radius(st["radius"][stage])
	if c.sprite:
		c.sprite.texture = NPC_TEX[clampi(stage, 0, 3)]
	if fresh:
		c.hp = c.max_hp
		c.stamina = c.max_stamina
	else:
		# preserve deficits exactly: new max minus prior deficit
		c.hp = clampf(c.max_hp - hp_def, 0.1, c.max_hp)
		c.stamina = clampf(c.max_stamina - st_def, 0.0, c.max_stamina)


## Credit consumed food XP to an ordinary croc; stage changes apply once it is FREE.
func npc_add_xp(c: Crocodile, xp: int) -> void:
	if xp <= 0 or c.is_boss or c.is_player:
		return
	c.npc_xp += xp
	telemetry.count("npc_xp", xp)


func _apply_npc_growth(c: Crocodile) -> void:
	if c.act != Crocodile.Act.FREE:
		return
	var th = eco_cfg.npc_thresholds
	var target = c.npc_stage
	while target + 1 < th.size() and c.npc_xp >= th[target + 1]:
		target += 1
	if target == c.npc_stage:
		return
	var from = c.npc_stage
	npc_set_stage(c, target, c.npc_xp)
	growth_events += 1
	telemetry.event("growth", {"id": c.entity_id, "from": eco_cfg.npc_stage_names[from], "to": eco_cfg.npc_stage_names[target], "xp": c.npc_xp, "earned": c.npc_xp - c.npc_start_xp})


# ================================================================ trial wildlife (Species Instincts Spec)
const BASELINE_SPECIES := ["fish", "gazelle", "zebra", "croc"]
## development order (spec 11): shoreline/aquatic, land predators/pressure, small wildlife
const WILD_ORDER := ["heron", "bigfish", "vulture", "hyena", "lion", "hippo", "frog", "turtle", "warthog", "monitor"]
var _added: Array = []
var _wild_profiles: Dictionary = {}
var _wild_scenes: Dictionary = {}
var _wild_ai: Dictionary = {}


func _setup_roster() -> void:
	_added.clear()
	var r = roster.strip_edges()
	if r == "" or r == "baseline":
		return
	var want: Array = WILD_ORDER.duplicate() if r == "expanded" else Array(r.split(",", false)).map(func(x): return x.strip_edges())
	for sp in WILD_ORDER:
		if sp in want:
			_added.append(sp)


func added_species() -> Array:
	return _added


func enabled_species() -> Array:
	return BASELINE_SPECIES + _added


func wild_profile(sp: String) -> SpeciesProfile:
	if not _wild_profiles.has(sp):
		_wild_profiles[sp] = load("res://resources/species/%s.tres" % sp)
	return _wild_profiles[sp]


## Every enabled species' profile, for developer validation (spec 1.1, S29).
func enabled_profiles() -> Dictionary:
	var d = {"fish": fish_profile, "gazelle": gazelle_profile, "zebra": zebra_profile, "croc": rival_profile}
	for sp in _added:
		d[sp] = wild_profile(sp)
	return d


## Spawn one trial animal through the same registry, needs and telemetry as everyone else.
func spawn_wild(sp: String, pos: Vector2, g: SocialGroup = null, p_home: Vector2 = Vector2.INF) -> Animal:
	if not _wild_scenes.has(sp):
		_wild_scenes[sp] = load("res://scenes/animals/%s.tscn" % sp)
		_wild_ai[sp] = load("res://scripts/species/%s_ai.gd" % sp)
	var prof = wild_profile(sp)
	var w: Animal = _wild_scenes[sp].instantiate()
	entities_layer.add_child(w)
	w.global_position = pos
	w.init_animal(self, _new_id(), prof)
	w.facing = w.ai_rng.randf_range(-PI, PI)
	_init_ecology(w, g)
	if prof.drinks and w.thirst <= 0.0:
		w.thirst = rng_traits.randf_range(10.0, 60.0)
	var home = pos if p_home == Vector2.INF else p_home
	w.controller = _wild_ai[sp].new(w, g, home)
	animals.append(w)
	var kinds: Array = []
	for k in prof.diet:
		kinds.append(StringName(k))
	kinds.append(&"rest")
	if prof.drinks:
		kinds.append(&"drink")
	if prof.body == &"bigfish" or prof.body == &"hippo" or "swim" in prof.modes:
		kinds.append(&"deep")
	var sd = int(signf(TerrainQuery.lateral(home)))
	EcoMemory.seed_knowledge(w, home, eco_cfg.known_site_radius, kinds, sd if prof.body == &"land" else 99)
	return w


## A legal spawn point for `sp` near `around` (seeded), or INF.
func _wild_point(sp: String, around: Vector2, spread: float, r: RandomNumberGenerator) -> Vector2:
	var prof = wild_profile(sp)
	var mask = SpeciesKit.mask_of(prof.routine_terrain)
	for i in 60:
		var q = around + Vector2(r.randf_range(-spread, spread), r.randf_range(-spread, spread))
		if not TerrainQuery.in_bounds(q, prof.radius + 6.0):
			continue
		if SpeciesKit.cell_bit(q) & mask == 0:
			continue
		if prof.max_shore_dist >= 0.0 and TerrainQuery.at(q) == TerrainQuery.LAND and Relations.shore_dist(q) > prof.max_shore_dist:
			continue
		if prof.body == &"land" and Relations.shore_dist(q) < 20.0:
			continue
		if _far_enough(q, prof.radius + 10.0):
			return q
	return Vector2.INF


func _shore_point(r: RandomNumberGenerator, inland: float) -> Vector2:
	var y = r.randf_range(40.0, cfg.world_size.y - 40.0)
	var sd = -1.0 if r.randf() < 0.5 else 1.0
	return Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) + inland), y)


## Initial trial community (spec 7.1): counts from the population bands, positions
## from the generated habitat, seeded by the world's own "roster" stream.
func _populate_roster(r: RandomNumberGenerator) -> void:
	for sp in _added:
		var n = int(eco_cfg.bands[sp][0])
		var prof = wild_profile(sp)
		var social = prof.social == &"clan" or prof.social == &"pride" or prof.social == &"herd"
		var g: SocialGroup = null
		var center = Vector2.INF
		match sp:
			"hyena", "lion", "warthog":
				var opts = habitat.rests if sp != "warthog" else habitat.grass
				var s = opts[r.randi_range(0, opts.size() - 1)]
				center = s.pos
			"hippo":
				var s = habitat.grass[r.randi_range(0, habitat.grass.size() - 1)]
				center = Vector2(TerrainQuery.center_x(s.pos.y) + signf(TerrainQuery.lateral(s.pos)) * (TerrainQuery.wet_half(s.pos.y) - 10.0), s.pos.y)
		if social and center != Vector2.INF:
			g = new_group(StringName(sp), center)
		for i in n:
			var q = Vector2.INF
			for attempt in 8:
				var around: Vector2
				match sp:
					"heron":
						around = _shore_point(r, -8.0)
					"bigfish", "turtle":
						var s = habitat.aquatic[r.randi_range(0, habitat.aquatic.size() - 1)]
						around = s.pos if sp == "bigfish" else Vector2(TerrainQuery.center_x(s.pos.y) + signf(TerrainQuery.lateral(s.pos) + 0.01) * (TerrainQuery.wet_half(s.pos.y) - 8.0), s.pos.y)
					"vulture":
						around = habitat.rests[r.randi_range(0, habitat.rests.size() - 1)].pos
					"frog", "monitor":
						around = habitat.insects[r.randi_range(0, habitat.insects.size() - 1)].pos if not habitat.insects.is_empty() else _shore_point(r, 4.0)
					_:
						around = center
				q = _wild_point(sp, around, 40.0 if center != Vector2.INF else 20.0, r)
				if q != Vector2.INF:
					break
			if q == Vector2.INF:
				push_warning("roster: no legal start for %s" % sp)
				continue
			spawn_wild(sp, q, g, center if center != Vector2.INF else q)


# ---------------------------------------------------------------- migration hooks
func spawn_immigrant(sp: String, gate, r: Dictionary) -> Animal:
	var idx = int(r["spawned"])
	var lateral_off = (idx - int(r["count"]) / 2.0) * 9.0
	var along = Vector2(-gate.inward.y, gate.inward.x)
	var pos = TerrainQuery.clamp_to_world(gate.pos + along * lateral_off + gate.inward * 4.0, 5.0)
	var inner = gate.pos + gate.inward * 90.0
	if sp == "fish" or sp == "croc":
		inner = Vector2(TerrainQuery.center_x(inner.y), inner.y)
	var a: Animal = null
	match sp:
		"fish":
			if r["group"] == null:
				r["group"] = new_group(&"fish", inner)
			a = _spawn_fish_in(pos, r["group"], inner)
			a.facing = gate.inward.angle()
		"gazelle", "zebra":
			var kind = StringName(sp)
			if r["group"] == null:
				var rest = null
				var bd = INF
				for s in habitat.rests:
					if s.side == gate.side and s.pos.distance_to(gate.pos) < bd:
						bd = s.pos.distance_to(gate.pos)
						rest = s
				r["group"] = new_group(kind, rest.pos if rest else inner)
			a = _spawn_herbivore_in(kind, pos, r["group"], r["group"].home)
			a.facing = gate.inward.angle()
			# inherited group route: they know the corridor from their gate inward
			EcoMemory.seed_knowledge(a, gate.pos.lerp(r["group"].home, 0.5), eco_cfg.known_site_radius, [&"grass", &"drink", &"rest"], gate.side)
		"croc":
			var stage = int(r["stage"])
			a = spawn_croc(rival_profile, pos, inner, gate.inward.angle(), false, stage, eco_cfg.npc_thresholds[stage])
		_:
			# trial species: physical entry through a compatible gate (birds fly in)
			var prof = wild_profile(sp)
			var social = prof.social == &"clan" or prof.social == &"pride" or prof.social == &"herd"
			if social and r["group"] == null:
				r["group"] = new_group(StringName(sp), inner)
			a = spawn_wild(sp, pos, r["group"] if social else null, inner)
			a.facing = gate.inward.angle()
			if "flight" in prof.modes:
				a.airborne = true
				a.controller.state = WildAI.S.FLY
				a.controller.fly_to = Vector2.INF
	return a


func depart(a: Animal, g) -> void:
	a.departed = true
	a.alive = false
	a.velocity = Vector2.ZERO
	habitat.release_slots(a)
	if a is Crocodile:
		territory.release(a, "departed")
	if a.group:
		a.group.remove(a)
	telemetry.count("emigrated_" + String(a.species))
	telemetry.event("depart", {"id": a.entity_id, "sp": String(a.species), "gate": g.name, "hunger": int(a.hunger), "hp": snappedf(a.hp, 0.1)})


func living_count(kind: StringName) -> int:
	var n = 0
	for a in animals:
		if a.alive and a.species == kind and not a.is_player:
			n += 1
	return n


func camera_rect() -> Rect2:
	var half = Vector2(320, 180)
	var c = player.global_position if player and not observer else (layout.boss_home if layout else cfg.player_start)
	c.x = clampf(c.x, half.x, cfg.world_size.x - half.x)
	c.y = clampf(c.y, half.y, cfg.world_size.y - half.y)
	return Rect2(c - half, half * 2.0)


# ================================================================ cues
func add_cue(kind: StringName, pos: Vector2, rng_px: float, src: int) -> void:
	cues.append({"kind": kind, "pos": pos, "t": sim_time, "range": rng_px, "src": src})
	if cues.size() > eco_cfg.max_cues:
		cues.pop_front()


# ================================================================ simulation
func _physics_process(dt: float) -> void:
	if running and not frozen:
		step(dt)


func step(dt: float) -> void:
	if frozen:
		return
	tick_count += 1
	# world time derives from the integer tick index at the fixed 60 Hz step
	# (Procedural World Spec 6.1); other step sizes (tools) accumulate.
	if dt == TICK:
		sim_time = float(tick_count) * TICK
	else:
		sim_time += dt
	spatial.rebuild(animals)
	# 1. controllers: perception/decisions at 5 Hz staggered by ID; intents every tick
	for a in animals:
		if not a.alive or a.controller == null:
			continue
		if not a.is_player and (tick_count + a.think_offset) % 12 == 0:
			a.controller.think()
		a.controller.tick(dt)
	# 2. action state machines
	for a in animals:
		if a.alive and a is Crocodile:
			(a as Crocodile).tick_action(dt)
	# 3. grapple contest + holder driving
	grapples.tick_pre(dt)
	# 4. locomotion
	for a in animals:
		if a.alive and not a.is_held():
			a.tick_locomotion(dt)
			a.apply_motion(dt)
	grapples.tick_post(dt)
	# 5. stamina, drowning, stranding
	for a in animals:
		if a.alive:
			a.tick_common(dt)
	_soft_separation()
	# 6. carcasses (portion decay)
	for cc in carcasses.duplicate():
		if cc.tick(dt):
			_remove_carcass(cc)
	# 7. ecology clocks: struggle cues, needs/resources 1 Hz, groups 1 Hz, territory 2 s, migration
	if ecology_on:
		_tick_ecology(dt)
	# 8. purge dead / departed
	_purge_dead()
	# 9. end-of-tick resolution: defeat beats victory (observer tests never freeze)
	if not observer and player != null:
		if player_dead:
			frozen = true
			player_died.emit()
		elif boss_dead:
			frozen = true
			boss_died.emit()
	# 10. physical evidence and the read-only experience layer (simulation time)
	traces.step(dt)
	if presentation:
		presentation.sim_step(dt)
	if visible:   # presentation only; hidden during the warmup (spec 6.2)
		for a in animals:
			a.update_visual()


func _tick_ecology(dt: float) -> void:
	for l in grapples.links:
		if floor(l.time) != floor(l.time - dt):
			add_cue(&"struggle", l.victim.global_position, eco_cfg.cue_struggle_range, l.holder.entity_id)
	if not cues.is_empty() and sim_time - float(cues[0]["t"]) > 1.0:
		cues = cues.filter(func(c): return sim_time - float(c["t"]) <= 1.0)
	peak_cues = maxi(peak_cues, cues.size())
	for a in animals:
		if a is Crocodile and a.alive and not a.is_player and not a.is_boss:
			_apply_npc_growth(a)
	need_acc += dt
	while need_acc >= eco_cfg.need_interval:
		need_acc -= eco_cfg.need_interval
		_tick_needs(eco_cfg.need_interval)
	group_acc += dt
	if group_acc >= eco_cfg.group_interval:
		group_acc -= eco_cfg.group_interval
		_tick_groups(eco_cfg.group_interval)
	terr_acc += dt
	if terr_acc >= eco_cfg.territory_interval:
		terr_acc -= eco_cfg.territory_interval
		territory.purge()
		for a in animals:
			if a.alive and a is Crocodile and not a.is_player and a.controller is CrocodileAI:
				a.controller.evaluate_territory(eco_cfg.territory_interval)
	migration.tick(dt)
	snap_acc += dt
	if snap_acc >= eco_cfg.snapshot_interval:
		snap_acc -= eco_cfg.snapshot_interval
		telemetry.snapshot(snapshot_row())


## Needs and renewable resources at 1 Hz (spec 2, 3.1). Food is allocated from real
## patch stock in stable ID order; drinking is the only thirst reduction.
func _tick_needs(dt: float) -> void:
	habitat.regrow(dt)
	habitat.upkeep_slots()
	var ec = eco_cfg
	for a in animals:
		if not a.alive or a.is_player:
			continue
		var key = "boss" if a.is_boss else String(a.species)
		var r: Array = ec.need_rates[key]
		a.hunger += float(r[0]) * dt
		if a.profile and a.profile.drinks:
			if a.activity == &"drink":
				a.thirst -= float(ec.drink_rate[String(a.species)]) * dt
			else:
				a.thirst += float(r[1]) * dt
		var exert = a.activity == &"flee" or a.activity == &"combat" or a.grapple != null
		if a.activity == &"rest" and a.fear < 10.0:
			a.fatigue -= float(r[3]) * dt
		else:
			a.fatigue += (float(r[2]) + (ec.exertion_fatigue if exert else 0.0)) * dt
		if (a.activity == &"graze" or a.activity == &"forage") and a.activity_site != null:
			var s = a.activity_site
			if a.global_position.distance_to(s.pos) <= s.radius + a.radius:
				var units = habitat.take(s, float(ec.consume_rate.get(String(a.species), 1.0)) * dt)
				var per = a.profile.insect_relief if s.kind == &"insects" else float(r[4])
				a.hunger -= units * per
				telemetry.count("food_units_" + String(a.species), int(round(units * 100.0)))
				if units > 0.0:
					telemetry.count("forage_seconds_" + String(a.species))
		if a.activity == &"drink":
			telemetry.count("drink_seconds_" + String(a.species))
		if a.activity == &"rest":
			telemetry.count("rest_seconds_" + String(a.species))
		a.hunger = clampf(a.hunger, 0.0, 100.0)
		a.thirst = clampf(a.thirst, 0.0, 100.0)
		a.fatigue = clampf(a.fatigue, 0.0, 100.0)
		# survival consequences for ordinary NPCs only (not player / original boss)
		if a.is_ordinary_npc():
			a.starve_h_time = a.starve_h_time + dt if a.hunger >= 100.0 else 0.0
			a.starve_t_time = a.starve_t_time + dt if a.thirst >= 100.0 else 0.0
			var dmg = 0.0
			var kind = &""
			if a.starve_h_time > ec.starve_delay:
				dmg += ec.starve_hp * dt
				kind = &"starvation"
			if a.starve_t_time > ec.starve_delay:
				dmg += ec.dehydrate_hp * dt
				kind = &"dehydration" if kind == &"" else kind
			if dmg > 0.0:
				CombatResolver.apply_damage(a, dmg, null, kind)


func _tick_groups(dt: float) -> void:
	var ec = eco_cfg
	for id in groups.keys():
		var g: SocialGroup = groups[id]
		var live = g.living()
		g.members = live
		if live.is_empty():
			groups.erase(id)
			continue
		if g.leader == null or not is_instance_valid(g.leader) or not g.leader.alive or g.leader.departed or not live.has(g.leader):
			g.elect()
			telemetry.event("leader_elected", {"group": g.id, "sp": String(g.species), "leader": g.leader.entity_id if g.leader else 0})
		g.compute_center()
		# leader separated far from the herd for 10 s is replaced
		var near = 0
		for m in live:
			if m != g.leader and m.global_position.distance_to(g.leader.global_position) <= ec.leader_sep_replace:
				near += 1
		if live.size() > 1 and near == 0:
			g.leader_far_time += dt
			if g.leader_far_time >= ec.leader_sep_time:
				var old = g.leader
				g.members.erase(old)
				g.elect()
				g.members.append(old)
				telemetry.event("leader_elected", {"group": g.id, "sp": String(g.species), "leader": g.leader.entity_id if g.leader else 0, "why": "separated"})
		else:
			g.leader_far_time = 0.0
		if g.shared_until < sim_time:
			g.shared_site = null
	# stragglers separated > 140 px for 20 s adopt a nearby group or found a new one
	for a in animals:
		if not a.alive or a.group == null or a.is_croc():
			continue
		var g: SocialGroup = a.group
		var far = a.global_position.distance_to(g.center) > ec.adopt_sep and g.leader != a
		var t = float(a.get_meta("sep_t", 0.0))
		t = t + dt if far else 0.0
		a.set_meta("sep_t", t)
		if t < ec.adopt_time:
			continue
		a.set_meta("sep_t", 0.0)
		var best: SocialGroup = null
		var bd = INF
		for id in groups.keys():
			var o: SocialGroup = groups[id]
			if o == g or o.species != a.species or o.living().size() >= int(ec.max_group.get(String(a.species), 8)):
				continue
			var d = a.global_position.distance_to(o.center)
			if d <= ec.adopt_range and d < bd:
				bd = d
				best = o
		g.remove(a)
		if best == null:
			best = new_group(a.species, a.global_position)
		a.group = best
		best.members.append(a)
		if best.leader == null:
			best.elect()
		if a.controller and "group_id" in a.controller:
			a.controller.group_id = best.id
		if a.controller and "school_id" in a.controller:
			a.controller.school_id = best.id
		telemetry.event("group_change", {"id": a.entity_id, "from": g.id, "to": best.id})


func snapshot_row() -> Dictionary:
	var counts = {"fish": 0, "gazelle": 0, "zebra": 0, "croc": 0}
	var stages = [0, 0, 0, 0]
	for a in animals:
		if a.alive and not a.is_player and not a.is_boss:
			counts[String(a.species)] = int(counts.get(String(a.species), 0)) + 1
			if a is Crocodile:
				stages[a.npc_stage] += 1
	var portions = 0
	for cc in carcasses:
		portions += cc.portions_left
	peak_animals = maxi(peak_animals, animals.size())
	return {"t": snappedf(sim_time, 0.1), "seed": seed_value, "fish": counts["fish"], "gazelle": counts["gazelle"], "zebra": counts["zebra"],
		"croc": counts["croc"], "croc_stages": stages, "grass": snappedf(habitat.mean_frac(&"grass"), 0.001), "aquatic": snappedf(habitat.mean_frac(&"aquatic"), 0.001),
		"carcasses": carcasses.size(), "portions": portions, "claims": territory.claims.size(), "groups": groups.size(),
		"budget_fish": snappedf(migration.budgets["fish"], 0.01), "budget_gazelle": snappedf(migration.budgets["gazelle"], 0.01),
		"budget_zebra": snappedf(migration.budgets["zebra"], 0.01), "budget_croc": snappedf(migration.budgets["croc"], 0.01),
		"reserved": migration.total_reserved(), "cues": cues.size(), "entities": animals.size()}


func _soft_separation() -> void:
	for a in animals:
		if not a.alive or a.grapple != null or a.airborne:
			continue
		for b in spatial.query(a.global_position, a.radius + 16.0):
			if b.entity_id <= a.entity_id or not b.alive or b.grapple != null or b.airborne:
				continue
			var d = b.global_position - a.global_position
			var min_d = a.radius + b.radius
			var dl = d.length()
			if dl >= min_d or dl < 0.0001:
				continue
			var push = d / dl * (min_d - dl) * 0.25
			if a.is_player:
				b.global_position += push * 2.0
			elif b.is_player:
				a.global_position -= push * 2.0
			else:
				a.global_position -= push
				b.global_position += push


func _purge_dead() -> void:
	var i = 0
	while i < animals.size():
		var a = animals[i]
		if not a.alive:
			animals.remove_at(i)
			# Keep the node alive (hidden, inert) until the run is torn down, so AI
			# memories/targets that still reference it read alive == false instead
			# of touching a freed instance. Freed together with the run world.
			a.visible = false
			a.process_mode = Node.PROCESS_MODE_DISABLED
			a.collision_layer = 0
			graveyard.append(a)
		else:
			i += 1


# ================================================================ events
func kill(a: Animal, attacker: Animal) -> void:
	if not a.alive:
		return
	if a.is_boss and not a.killed_by_player:
		a.hp = 1.0
		return
	a.alive = false
	a.velocity = Vector2.ZERO
	a.on_death()
	grapples.break_all_for(a)
	var cause = String(a.last_damage_kind) if a.last_damage_kind != &"" else "unknown"
	deaths_by_cause[cause] = int(deaths_by_cause.get(cause, 0)) + 1
	var ev = 0
	if telemetry:
		ev = telemetry.event("kill", {"id": a.entity_id, "sp": String(a.species), "key": a.carcass_key(), "how": cause,
			"by": attacker.entity_id if attacker else 0, "by_sp": String(attacker.species) if attacker else "",
			"x": int(a.global_position.x), "y": int(a.global_position.y)}, a.get_meta("last_attack_ev", 0))
	var cc: Carcass = SCN_CARCASS.instantiate()
	carcass_layer.add_child(cc)
	cc.setup(self, a)
	cc.cause_event = ev
	carcasses.append(cc)
	if habitat:
		habitat.release_slots(a)
	if a is Crocodile and territory:
		territory.release(a, "dead")
	if a.group:
		a.group.remove(a)
	if ecology_on and spatial:
		EcoSense.witness_kill(a)
	if a.is_player:
		player_dead = true
		death_cause = a.last_damage_species if a.last_damage_species != "" else "Unknown"
	elif a.is_boss:
		boss_dead = true
	if a.killed_by_player and not a.is_player:
		player_kills += 1
	elif not a.is_player and attacker != null:
		npc_kills += 1
	a.died.emit(a)


func _remove_carcass(cc) -> void:
	carcasses.erase(cc)
	carcass_ledgers.append([cc.portions_total, cc.portions_eaten, cc.portions_decayed, cc.portions_left])
	if telemetry:
		var ev = telemetry.event("corpse_removed", {"body": cc.death_id, "eaten": cc.portions_eaten, "decayed": cc.portions_decayed, "left": cc.portions_left}, cc.cause_event)
		if traces:
			traces.on_remains(cc.global_position, ev)
	if is_instance_valid(cc):
		cc.queue_free()


func nearest_carcass(p: Vector2, max_d: float, claimant: Animal):
	var best = null
	var best_d = INF
	for cc in carcasses:
		if cc.consumed or not cc.can_claim(claimant):
			continue
		var d: float = p.distance_to(cc.global_position)
		if d <= max_d and (d < best_d or (d == best_d and best and cc.death_id < best.death_id)):
			best = cc
			best_d = d
	return best


## One completed portion (spec 8). Counts bodies for the results screen.
func on_portion(eater: Animal, cc, xp: int) -> void:
	if eater.is_player:
		if not player_bodies.has(cc.death_id):
			player_bodies[cc.death_id] = true
			var k = String(cc.carcass_species)
			player_consumed[k] = int(player_consumed.get(k, 0)) + 1
	else:
		npc_meals += 1
	if telemetry:
		telemetry.event("portion_eaten", {"body": cc.death_id, "eater": eater.entity_id, "sp": String(eater.species), "xp": xp, "left": cc.portions_left}, cc.cause_event)
	meal_eaten.emit(eater, cc.carcass_species)


func on_damage(target: Animal, amount: float, attacker: Animal, kind: StringName) -> void:
	if telemetry and target.alive and not target.injured_flag and target.hp_frac() < 0.4 and target.hp > 0.0:
		target.injured_flag = true
		telemetry.event("injured", {"id": target.entity_id, "sp": String(target.species), "x": int(target.global_position.x), "y": int(target.global_position.y)})
	if target.is_player or (attacker and attacker.is_player):
		if kind != &"drowning" and kind != &"stranded" and kind != &"starvation" and kind != &"dehydration":
			damage_number.emit(target.global_position, amount, target.is_player)
	if (kind == &"bite" or kind == &"kick") and (target.is_player or (attacker and attacker.is_player)):
		cue.emit(&"hit", target.global_position)
	if telemetry and (kind == &"bite" or kind == &"roll" or kind == &"kick"):
		var ev = telemetry.event("attack_hit", {"by": attacker.entity_id if attacker else 0, "target": target.entity_id, "kind": String(kind), "dmg": snappedf(amount, 0.1)})
		target.set_meta("last_attack_ev", ev)


func on_grapple_started(l) -> void:
	if telemetry:
		telemetry.event("grapple", {"holder": l.holder.entity_id, "victim": l.victim.entity_id, "ratio": snappedf(l.ratio, 0.01)})
	if l.holder.is_player or l.victim.is_player:
		grapple_event.emit(&"start")


func on_grapple_ended(l, reason: StringName) -> void:
	if telemetry and is_instance_valid(l.holder) and is_instance_valid(l.victim):
		telemetry.event("grapple_end", {"holder": l.holder.entity_id, "victim": l.victim.entity_id, "victim_sp": String(l.victim.species),
			"reason": String(reason), "x": int(l.victim.global_position.x), "y": int(l.victim.global_position.y)})
	if l.holder.is_player or l.victim.is_player:
		grapple_event.emit(reason)


func on_roll_hit(l) -> void:
	if l.holder.is_player or l.victim.is_player:
		cue.emit(&"roll", l.victim.global_position)


func on_kick(_z: Animal, target: Animal) -> void:
	cue.emit(&"kick", target.global_position)


func teardown() -> void:
	running = false
	frozen = true
	if presentation and is_instance_valid(presentation):
		presentation.audio.stop_all()
	if grapples:
		grapples.clear()
	if telemetry:
		telemetry.close()
	animals.clear()
	carcasses.clear()
	graveyard.clear()
	groups.clear()
	cues.clear()
