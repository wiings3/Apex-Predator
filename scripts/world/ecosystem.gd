class_name Ecosystem
extends Node2D
## Self-running river ecosystem (spec 3.2, 1, 7). Owns every entity in a run,
## the run-local RNG, tick ordering, deaths, carcasses and prey replacement.

signal feedback(text: String)
signal damage_number(pos: Vector2, amount: float, to_player: bool)
signal player_died
signal boss_died
signal meal_eaten(eater: Animal, carcass_species: StringName)
signal grapple_event(kind: StringName)
signal cue(kind: StringName, pos: Vector2)

const SCN_CROC := preload("res://scenes/animals/crocodile.tscn")
const SCN_FISH := preload("res://scenes/animals/fish.tscn")
const SCN_GAZELLE := preload("res://scenes/animals/gazelle.tscn")
const SCN_ZEBRA := preload("res://scenes/animals/zebra.tscn")
const SCN_CARCASS := preload("res://scenes/world/carcass.tscn")

@export var cfg: BalanceConfig
@export var fish_profile: SpeciesProfile
@export var gazelle_profile: SpeciesProfile
@export var zebra_profile: SpeciesProfile
@export var rival_profile: SpeciesProfile
@export var boss_profile: SpeciesProfile
@export var growth_stages: Array[GrowthStage] = []
@export var adaptation_pool: Array[AdaptationData] = []
@export var player_textures: Array[Texture2D] = []

var rng := RandomNumberGenerator.new()
var seed_value: int = 0
var sim_time: float = 0.0
var tick_count: int = 0
var next_id: int = 1
var frozen: bool = false
var running: bool = false

var animals: Array[Animal] = []
var carcasses: Array = []
var graveyard: Array = []          # dead animal nodes, freed with the world
var grapples: GrappleController
var player: Crocodile
var player_ctrl: PlayerController
var boss: Crocodile
var growth: GrowthController
var adaptations: AdaptationController

var replace_timer: float = 0.0
var skip_species: Dictionary = {}
var drink_spots: Dictionary = {}   # "gazelle0" -> [Vector2, Vector2]

# results / debug counters
var player_consumed := {"fish": 0, "gazelle": 0, "zebra": 0, "rival_croc": 0}
var player_kills: int = 0
var npc_kills: int = 0
var npc_meals: int = 0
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


static func configure_statics(balance: BalanceConfig) -> void:
	TerrainQuery.setup(balance)
	CombatResolver.cfg = balance
	Perception.cfg = balance


## Build a fresh run. Pass seed < 0 for a fresh random seed.
func start_run(p_seed: int = -1, populate: bool = true) -> void:
	_ensure_layers()
	configure_statics(cfg)
	if p_seed < 0:
		var r = RandomNumberGenerator.new()
		r.randomize()
		p_seed = r.randi() & 0x7fffffff
	seed_value = p_seed
	rng.seed = p_seed
	rng.state = 0
	rng.seed = p_seed
	grapples = GrappleController.new(self)
	_spawn_player()
	_compute_drink_spots()
	if populate:
		_spawn_boss_and_rivals()
		_spawn_initial_prey()
	running = true


# ================================================================ spawning
func _new_id() -> int:
	var i = next_id
	next_id += 1
	return i


func _spawn_player() -> void:
	player = SCN_CROC.instantiate()
	player.is_player = true
	player.name = "Player"
	entities_layer.add_child(player)
	player.global_position = cfg.player_start
	player.init_animal(self, _new_id(), null)
	player.facing = PI * 0.5
	adaptations = AdaptationController.new(adaptation_pool, rng)
	growth = GrowthController.new(player, growth_stages, adaptations, cfg.adaptation_milestones)
	growth.stage_changed.connect(_on_player_stage)
	_apply_player_texture()
	player_ctrl = PlayerController.new(player)
	player.controller = player_ctrl
	player.feedback.connect(func(t): feedback.emit(t))
	animals.append(player)


func _on_player_stage(idx: int, _s: GrowthStage) -> void:
	_apply_player_texture()


func _apply_player_texture() -> void:
	if player and player.sprite and growth and growth.stage_index < player_textures.size():
		player.sprite.texture = player_textures[growth.stage_index]


func spawn_croc(profile: SpeciesProfile, pos: Vector2, home: Vector2, facing: float) -> Crocodile:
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
	c.controller = CrocodileAI.new(c, home)
	animals.append(c)
	return c


func spawn_fish(pos: Vector2, school: int, anchor: Vector2) -> Animal:
	var f: Animal = SCN_FISH.instantiate()
	entities_layer.add_child(f)
	f.global_position = pos
	f.init_animal(self, _new_id(), fish_profile)
	f.facing = rng.randf_range(-PI, PI)
	f.controller = FishAI.new(f, school, anchor)
	animals.append(f)
	return f


func spawn_herbivore(kind: StringName, pos: Vector2, group: int) -> Animal:
	var prof = gazelle_profile if kind == &"gazelle" else zebra_profile
	var scn = SCN_GAZELLE if kind == &"gazelle" else SCN_ZEBRA
	var h: Animal = scn.instantiate()
	entities_layer.add_child(h)
	h.global_position = pos
	h.init_animal(self, _new_id(), prof)
	h.facing = rng.randf_range(-PI, PI)
	var homes = cfg.gazelle_homes if kind == &"gazelle" else cfg.zebra_homes
	var idx = count_group(kind, group)
	h.controller = HerbivoreAI.new(h, group, idx, homes[group], drink_spots["%s%d" % [kind, group]])
	animals.append(h)
	return h


func count_group(kind: StringName, group: int) -> int:
	var n = 0
	for a in animals:
		if a.alive and a.species == kind and a.controller and a.controller.group_id == group:
			n += 1
	return n


func _compute_drink_spots() -> void:
	for kind in [&"gazelle", &"zebra"]:
		var homes = cfg.gazelle_homes if kind == &"gazelle" else cfg.zebra_homes
		for g in homes.size():
			var h: Vector2 = homes[g]
			var side = signf(h.x - TerrainQuery.center_x(h.y))
			drink_spots["%s%d" % [kind, g]] = [TerrainQuery.shore_drink_point(h.y - 40.0, side), TerrainQuery.shore_drink_point(h.y + 40.0, side)]


func _spawn_boss_and_rivals() -> void:
	boss = spawn_croc(boss_profile, cfg.boss_home, cfg.boss_home, -PI * 0.5)
	for h in cfg.rival_homes:
		spawn_croc(rival_profile, h, h, rng.randf_range(-PI, PI))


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


func living_count(kind: StringName) -> int:
	var n = 0
	for a in animals:
		if a.alive and a.species == kind and not a.is_player:
			n += 1
	return n


func camera_rect() -> Rect2:
	var half = Vector2(320, 180)
	var c = player.global_position if player else cfg.player_start
	c.x = clampf(c.x, half.x, cfg.world_size.x - half.x)
	c.y = clampf(c.y, half.y, cfg.world_size.y - half.y)
	return Rect2(c - half, half * 2.0)


func _valid_replacement(p: Vector2, need_water: bool) -> bool:
	if not TerrainQuery.in_bounds(p, 6):
		return false
	if need_water != TerrainQuery.is_water(p):
		return false
	if not need_water and TerrainQuery.at(p) != TerrainQuery.LAND:
		return false
	if camera_rect().grow(8).has_point(p):
		return false
	if player and p.distance_to(player.global_position) < cfg.replace_min_player_dist:
		return false
	for a in animals:
		if a.alive and a.is_croc() and a.global_position.distance_to(p) < cfg.replace_min_predator_dist:
			return false
	return _far_enough(p, 8.0)


func _replace_prey() -> void:
	if living_count(&"fish") < cfg.fish_target:
		var ok = false
		for i in cfg.replace_attempts:
			var s = rng.randi_range(0, cfg.fish_school_ys.size() - 1)
			var y: float = cfg.fish_school_ys[s]
			var anchor = Vector2(TerrainQuery.center_x(y), y)
			var p = anchor + Vector2(rng.randf_range(-30, 30), rng.randf_range(-25, 25))
			if _valid_replacement(p, true):
				spawn_fish(p, s, anchor)
				ok = true
				break
	for kind in [&"gazelle", &"zebra"]:
		var target = cfg.gazelle_target if kind == &"gazelle" else cfg.zebra_target
		if living_count(kind) >= target:
			continue
		var homes = cfg.gazelle_homes if kind == &"gazelle" else cfg.zebra_homes
		var g = 0 if count_group(kind, 0) <= count_group(kind, 1) else 1
		for i in cfg.replace_attempts:
			var p: Vector2 = homes[g] + Vector2(rng.randf_range(-45, 45), rng.randf_range(-45, 45))
			if _valid_replacement(p, false):
				spawn_herbivore(kind, p, g)
				break


# ================================================================ simulation
func _physics_process(dt: float) -> void:
	if running and not frozen:
		step(dt)


func step(dt: float) -> void:
	if frozen:
		return
	sim_time += dt
	tick_count += 1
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
	# 6. carcasses
	for cc in carcasses.duplicate():
		if cc.tick(dt):
			_remove_carcass(cc)
	# 7. replacement
	replace_timer += dt
	if replace_timer >= cfg.replace_interval:
		replace_timer -= cfg.replace_interval
		_replace_prey()
	# 8. purge dead
	_purge_dead()
	# 9. end-of-tick resolution: defeat beats victory
	if player_dead:
		frozen = true
		player_died.emit()
	elif boss_dead:
		frozen = true
		boss_died.emit()
	for a in animals:
		a.update_visual()


func _soft_separation() -> void:
	var n = animals.size()
	for i in n:
		var a = animals[i]
		if not a.alive or a.grapple != null:
			continue
		for j in range(i + 1, n):
			var b = animals[j]
			if not b.alive or b.grapple != null:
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
	var cc: Carcass = SCN_CARCASS.instantiate()
	carcass_layer.add_child(cc)
	cc.setup(self, a)
	carcasses.append(cc)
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


func on_meal(eater: Animal, cc) -> void:
	if eater.is_player:
		var k = String(cc.carcass_species)
		player_consumed[k] = int(player_consumed.get(k, 0)) + 1
	else:
		npc_meals += 1
	meal_eaten.emit(eater, cc.carcass_species)
	_remove_carcass(cc)


func on_damage(target: Animal, amount: float, attacker: Animal, kind: StringName) -> void:
	if target.is_player or (attacker and attacker.is_player):
		if kind != &"drowning" and kind != &"stranded":
			damage_number.emit(target.global_position, amount, target.is_player)
	# Sound cue only for discrete hits involving the player (never per-tick drowning/stranding).
	if (kind == &"bite" or kind == &"kick") and (target.is_player or (attacker and attacker.is_player)):
		cue.emit(&"hit", target.global_position)


func on_grapple_started(l) -> void:
	if l.holder.is_player or l.victim.is_player:
		grapple_event.emit(&"start")


func on_grapple_ended(l, reason: StringName) -> void:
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
	if grapples:
		grapples.clear()
	animals.clear()
	carcasses.clear()
	graveyard.clear()
