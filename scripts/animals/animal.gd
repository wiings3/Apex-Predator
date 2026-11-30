class_name Animal
extends CharacterBody2D
## Common living-animal data and physics (spec 1.1, 4.2, 5.6).
## Owns health, stamina, facing, terrain, detection memory and locomotion.
## Controllers (player input or AI) only write intents; they never hold stats.

signal damaged(animal: Animal, amount: float, attacker: Animal, kind: StringName)
signal died(animal: Animal)

const C_FLASH := Color(1, 1, 1, 1)

var entity_id: int = 0
var species: StringName = &"fish"
var profile: SpeciesProfile
var is_player: bool = false
var is_boss: bool = false
var eco  # Ecosystem (untyped to avoid cyclic class refs)
var cfg: BalanceConfig

# Runtime stats (copied/calculated per instance; profiles are never mutated)
var max_hp: float = 1.0
var max_stamina: float = 1.0
var grip: float = 0.0
var resistance: float = 1.0
var bite_damage: float = 0.0
var water_speed: float = 0.0
var land_speed: float = 0.0
var acceleration: float = 100.0
var turn_rate: float = 360.0
var radius: float = 3.0
var snout_offset: float = 0.0
var bite_reach: float = 0.0
var stamina_regen: float = 10.0
var awareness: float = 50.0
var regen_delay: float = 0.5

var hp: float = 1.0
var stamina: float = 1.0
var alive: bool = true
var facing: float = 0.0          # radians, 0 = +X
var terrain: int = TerrainQuery.DEEP
var submerged: bool = false

## Desired movement as world-space velocity (px/s) requested by the controller.
var desired_velocity: Vector2 = Vector2.ZERO
var burst: float = 1.0                 # one-tick speed-cap multiplier set by species AI (bursts)
## Desired facing (radians) requested by controller; null-equivalent when NAN.
var desired_facing: float = NAN
var move_mult: float = 1.0        # action-state movement multiplier
var turn_mult: float = 1.0
var facing_locked: bool = false
var motion_locked: bool = false   # e.g. grapple victim / feeding / roll
var override_velocity: Variant = null  # Vector2 when an action drives movement (lunge)

var since_stamina_spend: float = 99.0
var deep_time: float = 0.0        # continuous time in deep water (drowning)
var grapple = null                # GrappleLink when held or holding
var last_holder: Animal = null
var last_holder_release_time: float = -99.0
var last_damage_kind: StringName = &""
var last_damage_species: String = ""
var killed_by_player: bool = false
var fleeing: bool = false         # herbivore/fish exhaustion rule
var exhausted: bool = false
var flash_time: float = 0.0
var hp_bar_time: float = 0.0
var anim_time: float = 0.0
var think_offset: int = 0

## Perception memory: id -> {"animal", "pos" (last observed), "seen" (sim time), "forced_until"}
var memory: Dictionary = {}

# ---- living-ecosystem state (Ecosystem Spec 3, 4). NPC-only; never shown in the HUD.
var departed: bool = false
var hunger: float = 0.0
var thirst: float = 0.0
var fatigue: float = 0.0
var fear: float = 0.0
var starve_h_time: float = 0.0
var starve_t_time: float = 0.0
var traits: Dictionary = {"bold": 1.0, "aware": 1.0, "aggr": 1.0, "social": 1.0, "persist": 1.0}
const NOTABLE_ACTIVITY := [&"graze", &"forage", &"drink", &"rest", &"flee"]
var activity: StringName = &""       # graze, forage, drink, rest, flee, combat, travel (set by AI, may flicker per tick)
var committed_activity: StringName = &""   # activity held >= ACTIVITY_HOLD (drives events and poses)
var pending_activity: StringName = &""
var pending_since: float = 0.0
const ACTIVITY_HOLD := 0.2
var injured_flag: bool = false       # visible serious injury (hp below the presentation threshold)
var activity_site = null             # HabitatMap.Site being used
var group = null                     # SocialGroup
var threat_mem: Array = []           # {id, animal, pos, t, conf, decay, kind}
var known_sites: Dictionary = {}     # site id -> {"t", "frac", "free"}
var carcass_mem: Array = []          # {cc, pos, left, t}
var contacts: Array = []             # crocs: {id, animal, pos, t, grip}
var alarm_sent: Dictionary = {}      # threat id -> sim time of last alarm
var last_cue_check: float = 0.0
var spawn_event: int = 0

# ---- species capabilities (Species Instincts Spec 2, 5). Simulation state, not visuals.
var airborne: bool = false           # completed takeoff: ineligible for ground attacks/feeding
var shell: bool = false              # turtle retracted: approved defensive modifiers apply
var route_mask: int = 0              # SpeciesKit terrain bits for routine movement (0 = legacy rules)
var emerg_mask: int = 0              # extra cells allowed while escaping
var emergency: bool = false          # set by the AI while escaping (emergency terrain allowed)
var pursuit_cd: Dictionary = {}      # target id -> sim time the pursuit cooldown ends
var fail_log: Dictionary = {}        # target id -> [failure times within 30 s]
var neg_mem: Array = []              # bounded failed-strategy memory (8 entries, 30 s)

var sprite: Sprite2D
var overlay: Node2D
var controller = null             # PlayerController / *AI node driving intents


# Default grapple/death hooks for non-crocodile animals; Crocodile overrides.
func on_grapple_start_victim(link) -> void:
	grapple = link
	if controller and controller.has_method("on_grabbed"):
		controller.on_grabbed()


func on_grapple_start_holder(link) -> void:
	grapple = link


func on_grapple_end(_link, _was_holder: bool) -> void:
	grapple = null
	if alive and controller and controller.has_method("on_released"):
		controller.on_released()


func on_hit_interrupt(_kind: StringName) -> void:
	pass


func on_death() -> void:
	pass


var ai_rng := RandomNumberGenerator.new()   # per-animal AI stream, seeded from the stable entity ID


func init_animal(p_eco, p_id: int, p_profile: SpeciesProfile) -> void:
	eco = p_eco
	cfg = p_eco.cfg
	entity_id = p_id
	ai_rng.seed = WorldSeed.stream(p_eco.seed_text, p_eco.stream_version, "ai", p_id)
	profile = p_profile
	if profile:
		species = profile.species
		is_boss = profile.is_boss
		max_hp = profile.max_hp
		max_stamina = profile.max_stamina
		grip = profile.grip
		resistance = profile.resistance
		bite_damage = profile.bite_damage
		water_speed = profile.water_speed
		land_speed = profile.land_speed
		acceleration = profile.acceleration
		turn_rate = profile.turn_rate
		radius = profile.radius
		snout_offset = profile.snout_offset
		bite_reach = profile.bite_reach
		stamina_regen = profile.stamina_regen
		awareness = profile.awareness
		route_mask = SpeciesKit.mask_of(profile.routine_terrain) if profile.body != &"" and not profile.body in [&"fish", &"croc"] and not is_herbivore() else 0
		emerg_mask = SpeciesKit.mask_of(profile.emergency_terrain) if route_mask != 0 else 0
	regen_delay = cfg.regen_delay
	hp = max_hp
	stamina = max_stamina
	think_offset = p_id % 12
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_build_collision()
	terrain = TerrainQuery.at(global_position)


func _build_collision() -> void:
	var cs = get_node_or_null("Body") as CollisionShape2D
	if cs == null:
		cs = CollisionShape2D.new()
		cs.name = "Body"
		add_child(cs)
	var c = CircleShape2D.new()
	c.radius = radius
	cs.shape = c
	sprite = get_node_or_null("Sprite") as Sprite2D
	overlay = get_node_or_null("Overlay") as Node2D


func set_radius(r: float) -> void:
	radius = r
	var cs = get_node_or_null("Body") as CollisionShape2D
	if cs and cs.shape is CircleShape2D:
		(cs.shape as CircleShape2D).radius = r


# ---------------------------------------------------------------- queries
func carcass_key() -> String:
	return String(species)


## Ordinary NPC subject to needs/starvation (not the player, not the protected boss).
func is_ordinary_npc() -> bool:
	return not is_player and not is_boss


func is_croc() -> bool:
	return species == &"croc"


func is_herbivore() -> bool:
	return species == &"gazelle" or species == &"zebra"


func is_fish() -> bool:
	return species == &"fish"


## Terrestrial mammal (drowns in deep water; land escape rules): gazelle, zebra and the
## land trial species. Driven by the profile body class, not species names.
func is_land_animal() -> bool:
	return is_herbivore() or (profile != null and profile.body == &"land")


## Gill-breathing animal that is hurt when stranded on land.
func is_aquatic() -> bool:
	return is_fish() or (profile != null and profile.body == &"bigfish")


func facing_vec() -> Vector2:
	return Vector2.from_angle(facing)


func snout_pos() -> Vector2:
	return global_position + facing_vec() * snout_offset


func hp_frac() -> float:
	return hp / max_hp if max_hp > 0 else 0.0


func is_held() -> bool:
	return grapple != null and grapple.victim == self


func is_holding() -> bool:
	return grapple != null and grapple.holder == self


## Maximum locomotion speed on current terrain (surfaced base unless asked otherwise).
func terrain_max_speed(include_submerge: bool = true) -> float:
	match species:
		&"fish":
			return water_speed if terrain != TerrainQuery.LAND else 0.0
		&"gazelle", &"zebra":
			if terrain == TerrainQuery.LAND:
				return land_speed
			if terrain == TerrainQuery.SHALLOW:
				return land_speed * cfg.herbivore_shallow_mult
			return water_speed
		&"croc":
			var s = land_speed if terrain == TerrainQuery.LAND else water_speed
			if include_submerge and submerged:
				s *= submerged_speed_mult()
			return s
		_:
			if airborne:
				return profile.air_speed
			if profile and profile.body == &"bigfish":
				return water_speed if terrain != TerrainQuery.LAND else 0.0
			if terrain == TerrainQuery.LAND:
				return land_speed
			if terrain == TerrainQuery.SHALLOW:
				return maxf(land_speed * profile.shallow_mult, water_speed) if profile else water_speed
			return water_speed


func submerged_speed_mult() -> float:
	return cfg.submerged_speed_mult


func current_speed() -> float:
	return velocity.length()


## Overridden by Crocodile.
func is_lunging() -> bool:
	return false


func action_name() -> String:
	return "FREE"


# ---------------------------------------------------------------- stamina
func spend_stamina(amount: float) -> void:
	if amount <= 0.0:
		return
	stamina = maxf(0.0, stamina - amount)
	since_stamina_spend = 0.0


func can_regen() -> bool:
	return grapple == null


func tick_stamina(dt: float) -> void:
	since_stamina_spend += dt
	if since_stamina_spend >= regen_delay and can_regen():
		stamina = minf(max_stamina, stamina + stamina_regen * dt)


# ---------------------------------------------------------------- damage
func on_damaged(amount: float, attacker: Animal, kind: StringName) -> void:
	flash_time = 0.08
	if attacker and attacker.is_player:
		hp_bar_time = cfg.npc_bar_time
	if attacker:
		remember_forced(attacker)
		if controller and controller.has_method("on_damaged_by"):
			controller.on_damaged_by(attacker)
	damaged.emit(self, amount, attacker, kind)


func remember_forced(a: Animal) -> void:
	memory[a.entity_id] = {"animal": a, "pos": a.global_position, "seen": eco.sim_time, "forced_until": eco.sim_time + cfg.attacked_memory_time}


# ---------------------------------------------------------------- per-tick
## Common simulation that is not controller-specific: stamina, drowning, flopping.
func tick_common(dt: float) -> void:
	terrain = TerrainQuery.at(global_position)
	tick_stamina(dt)
	if flash_time > 0.0:
		flash_time -= dt
	if hp_bar_time > 0.0:
		hp_bar_time -= dt
	anim_time += dt
	_commit_activity()
	if injured_flag and hp_frac() >= 0.4:
		injured_flag = false
	# drowning (spec 5.4): land herbivores in deep water, held or free
	if is_land_animal() and terrain == TerrainQuery.DEEP and not airborne:
		deep_time += dt
		if deep_time >= cfg.drown_delay:
			stamina = maxf(0.0, stamina - cfg.drown_stamina * dt)
			since_stamina_spend = 0.0
			var credit: Animal = null
			if grapple and grapple.victim == self:
				credit = grapple.holder
			elif last_holder and eco.sim_time - last_holder_release_time <= 5.0:
				credit = last_holder
			CombatResolver.apply_damage(self, cfg.drown_hp * dt, credit, &"drowning")
	else:
		deep_time = 0.0
	# fish stranded on land (spec 6.1)
	if alive and is_aquatic() and terrain == TerrainQuery.LAND and grapple == null:
		CombatResolver.apply_damage(self, cfg.fish_land_hp * dt, null, &"stranded")


## Debounce the AI's per-tick activity into real transitions (Experience Addendum 1.1:
## "actual transition, not each utility reevaluation").
func _commit_activity() -> void:
	var v = activity if NOTABLE_ACTIVITY.has(activity) else &""
	if v == committed_activity:
		pending_activity = v
		return
	if v != pending_activity:
		pending_activity = v
		pending_since = eco.sim_time
		return
	if eco.sim_time - pending_since < ACTIVITY_HOLD:
		return
	var old = committed_activity
	committed_activity = v
	if eco.telemetry:
		eco.telemetry.event("activity", {"id": entity_id, "sp": String(species), "to": String(v), "from": String(old),
			"group": group.id if group else 0, "x": int(global_position.x), "y": int(global_position.y)})


## Integrate velocity toward desired velocity and rotate facing (spec 4.2).
func tick_locomotion(dt: float) -> void:
	if not alive:
		return
	if override_velocity != null:
		velocity = override_velocity
	elif motion_locked:
		velocity = Vector2.ZERO
	else:
		var target = desired_velocity * move_mult
		var cap = terrain_max_speed() * move_mult * burst
		burst = 1.0
		if is_aquatic() and terrain == TerrainQuery.LAND:
			cap = cfg.fish_flop_speed
		if target.length() > cap:
			target = target.normalized() * cap
		var rate = acceleration if target.length_squared() > 0.0001 else acceleration * cfg.decel_factor
		velocity = velocity.move_toward(target, rate * dt)
	if not facing_locked and not is_nan(desired_facing):
		var max_turn = deg_to_rad(turn_rate * turn_mult) * dt
		var diff = wrapf(desired_facing - facing, -PI, PI)
		facing = wrapf(facing + clampf(diff, -max_turn, max_turn), -PI, PI)


func apply_motion(dt: float) -> void:
	if not alive:
		return
	# No static obstacles exist inside the MVP map; the world boundary is the only
	# blocker, so integrate directly (deterministic, physics-space independent).
	if velocity.length_squared() > 0.0:
		var old = global_position
		global_position += velocity * dt
		# capability-driven species: movement itself enforces legal terrain every tick
		# (spec 2.2); grapples and forced displacement are exempt, then recover.
		if route_mask != 0 and not airborne and grapple == null and override_velocity == null:
			if not SpeciesKit.terrain_ok(self, global_position, emergency) and SpeciesKit.terrain_ok(self, old, emergency):
				var slide_x = Vector2(global_position.x, old.y)
				var slide_y = Vector2(old.x, global_position.y)
				if SpeciesKit.terrain_ok(self, slide_y, emergency):
					global_position = slide_y
					velocity.x = 0.0
				elif SpeciesKit.terrain_ok(self, slide_x, emergency):
					global_position = slide_x
					velocity.y = 0.0
				else:
					global_position = old
					velocity = Vector2.ZERO
	var clamped = TerrainQuery.clamp_to_world(global_position, radius)
	if clamped != global_position:
		global_position = clamped
	terrain = TerrainQuery.at(global_position)


# ---------------------------------------------------------------- visuals
## Flat palette colour for this animal's white silhouette sprite.
func base_color() -> Color:
	if profile and profile.color != &"" and not is_croc():
		return Palette.named(profile.color)
	match species:
		&"fish": return Palette.BLUE
		&"gazelle": return Palette.TAN
		&"zebra": return Palette.CREAM
		_: return Palette.GREEN if is_player else Palette.OLIVE


## Body language (Experience Addendum 3): read-only mapping from actual motion,
## physical action and committed activity to a frame / 1-px offset. Never feeds back
## into movement or AI. Idle phase is derived from the ID (no RNG).
func pose_frame() -> int:
	if controller and controller.has_method("pose_override"):
		var f = controller.pose_override()
		if f >= 0:
			return f
	var spd = velocity.length()
	var phase = anim_time + float(entity_id % 17) * 0.37
	var n = sprite.hframes
	if is_held():
		return int(phase * 6.0) % 2                      # struggle: 2 poses at 6 fps
	if spd >= 2.0:
		var maxs = maxf(1.0, terrain_max_speed(false))
		var k = clampf(spd / maxs, 0.0, 1.0)
		var fps = lerpf(4.0, 7.0, k) if is_fish() else lerpf(4.0, 9.0, k)
		if committed_activity == &"flee":
			fps = maxf(fps, 8.0)
		var cyc = phase * fps
		if hp_frac() < 0.4 and not is_fish():
			# limp: asymmetric gait from the real HP state (no speed change)
			return 0 if fmod(cyc, 2.0) < 1.3 else 1
		return int(cyc) % 2
	if n >= 4:
		match committed_activity:
			&"graze", &"forage":
				return 2 if fmod(phase, 0.8) < 0.6 else 0     # head down 0.6 s, up 0.2 s
			&"drink":
				return 2 if fmod(phase, 0.75) < 0.375 else 0  # 2-frame head motion, 0.75 s cycle
			&"rest":
				if int(phase / 1.75) % 2 == 1:
					sprite.position = facing_vec().orthogonal().round()   # one-pixel settle
				return 3
	return 0


func update_visual() -> void:
	if sprite == null:
		return
	# visual only: 16 headings keep 1-bit silhouettes crisp (no shimmer while turning)
	sprite.rotation = snappedf(facing, TAU / 16.0)
	sprite.position = Vector2.ZERO
	if sprite.hframes > 1:
		sprite.frame = pose_frame()
	var m = base_color()
	if submerged:
		m = Color(Palette.BLUE, 0.45)
	if flash_time > 0.0:
		m = Palette.CREAM
	sprite.modulate = m
	if overlay:
		overlay.queue_redraw()
