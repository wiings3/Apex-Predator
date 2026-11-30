class_name Crocodile
extends Animal
## Reusable crocodile (player, rivals, dominant). One exclusive action state
## machine shared by player input and AI (spec 5.1–5.5).

signal feedback(text: String)
signal fed(carcass_species: StringName, xp: int)

enum Act { FREE, LUNGE_TELEGRAPH, LUNGE, BITE_WINDUP, BITE_RECOVERY, GRAPPLE_HOLDER, GRAPPLE_VICTIM, FEEDING, DEAD }
const ACT_NAMES := ["FREE", "LUNGE_TELEGRAPH", "LUNGE", "BITE_WINDUP", "BITE_RECOVERY", "GRAPPLE_HOLDER", "GRAPPLE_VICTIM", "FEEDING", "DEAD"]

var act: int = Act.FREE
var act_time: float = 0.0          # time spent in current state
var act_duration: float = 0.0      # duration of timed states
var recovery_kind: StringName = &""  # bite, lunge, release
var since_lunge_start: float = 99.0
var since_bite_start: float = 99.0
var lunge_heading: float = 0.0
var lunge_target: Animal = null    # NPC early-bite trigger
var bite_from_lunge: bool = false
var grapple_desire: bool = false   # player: LMB held; NPC: explicit intent flag
var npc_sequence_missed: bool = false

# death roll subaction (spec 5.5)
var since_roll_start: float = 99.0
var rolling: bool = false
var roll_hit_done: bool = false

# feeding (spec 5.7)
var feed_carcass = null
var feed_progress: float = 0.0

# victim struggle (spec 5.5)
var since_player_struggle: float = 99.0
var struggle_flash: float = 0.0

# visual cues
var snap_time: float = 0.0
var wake_time: float = 0.0
var miss_snap: bool = false

# player-only modifiers live in AdaptationController; NPCs use null.
var adaptations = null
var growth = null
var home: Vector2 = Vector2.ZERO
# ordinary NPC growth (Ecosystem Spec 7.3)
var npc_stage: int = 2
var npc_xp: int = 0
var npc_start_xp: int = 0


func init_animal(p_eco, p_id: int, p_profile: SpeciesProfile) -> void:
	super.init_animal(p_eco, p_id, p_profile)
	species = &"croc"
	if p_profile and p_profile.is_boss:
		is_boss = true


## Action/adaptation-aware constant lookup (player modifiers override baseline).
func act_value(key: StringName, default_value: float) -> float:
	if adaptations:
		return adaptations.action_value(key, default_value)
	return default_value


func submerged_speed_mult() -> float:
	return act_value(&"submerged_speed_mult", cfg.submerged_speed_mult)


func lunge_cost() -> float:
	return maxf(1.0, act_value(&"lunge_cost", cfg.lunge_cost))


func telegraph_time() -> float:
	return profile.telegraph_time if profile else 0.0


func bite_windup_time() -> float:
	return cfg.player_bite_windup if is_player else profile.bite_windup


func bite_recovery_time() -> float:
	return cfg.player_bite_recovery if is_player else profile.bite_recovery


func is_lunging() -> bool:
	return act == Act.LUNGE


func is_recovering() -> bool:
	return act == Act.BITE_RECOVERY


func is_attack_recovery() -> bool:
	return act == Act.BITE_RECOVERY and (recovery_kind == &"bite" or recovery_kind == &"lunge")


func action_name() -> String:
	return ACT_NAMES[act]


func can_regen() -> bool:
	if grapple != null:
		return false
	return act == Act.FREE or act == Act.BITE_RECOVERY


func _fail(text: String) -> void:
	feedback.emit(text)


func _set_act(a: int, duration: float = 0.0) -> void:
	act = a
	act_time = 0.0
	act_duration = duration
	if a != Act.LUNGE:
		override_velocity = null
	if a != Act.LUNGE and a != Act.LUNGE_TELEGRAPH and a != Act.FREE:
		submerged = false


func _enter_recovery(duration: float, kind: StringName) -> void:
	_set_act(Act.BITE_RECOVERY, duration)
	recovery_kind = kind


func force_surface() -> void:
	submerged = false


# ================================================================ requests
func request_submerge_toggle() -> bool:
	if submerged:
		submerged = false
		if is_player: eco.cue.emit(&"splash", global_position)
		return true
	if act != Act.FREE:
		_fail("Busy")
		return false
	if terrain != TerrainQuery.DEEP:
		_fail("Shallow water" if terrain == TerrainQuery.SHALLOW else "Not in water")
		return false
	submerged = true
	if is_player: eco.cue.emit(&"splash", global_position)
	return true


## Player lunge-bite flow (playtest fix): LMB during a lunge queues the bite instead of
## cancelling the dash. The bite starts the moment a target enters the bite zone, or so
## that its windup ends exactly as the dash ends (full reach, momentum carried).
var bite_queued: bool = false
var lunge_carry: Vector2 = Vector2.ZERO
var carry_time: float = 0.0


func request_lunge(target: Animal = null, heading: float = NAN) -> bool:
	if act != Act.FREE:
		if act == Act.BITE_RECOVERY or act == Act.BITE_WINDUP:
			_fail("Recovering")
		return false
	if since_lunge_start < cfg.lunge_cooldown:
		_fail("Lunge %.1f" % (cfg.lunge_cooldown - since_lunge_start))
		return false
	if stamina < lunge_cost():
		_fail("Exhausted")
		return false
	lunge_heading = facing
	if is_player and not is_nan(heading):
		# the lunge goes where the player aims at the press, not where the body has
		# turned to so far (MVP controls table: "lunge toward aim")
		lunge_heading = heading
		facing = heading
	lunge_target = target
	bite_queued = false
	if is_player:
		_commit_lunge()
	else:
		_set_act(Act.LUNGE_TELEGRAPH, telegraph_time())
		# telegraph preserves submersion; voluntary movement stops.
	return true


func _commit_lunge() -> void:
	var was_sub = submerged
	spend_stamina(lunge_cost())
	since_lunge_start = 0.0
	_set_act(Act.LUNGE, cfg.lunge_duration)
	if eco.telemetry:
		eco.telemetry.event("lunge", {"id": entity_id, "sp": "croc", "sub": submerged, "x": int(global_position.x), "y": int(global_position.y)})
	submerged = was_sub
	facing = lunge_heading
	wake_time = 0.25
	npc_sequence_missed = false
	if terrain != TerrainQuery.LAND and eco.eco_cfg:
		eco.add_cue(&"splash", global_position, eco.eco_cfg.cue_splash_range, entity_id)


const LATE_BITE_GRACE := 0.10   # player: a bite pressed just after the dash still counts as the lunge-bite


func request_bite(desire_grapple: bool) -> bool:
	if is_player and act == Act.BITE_RECOVERY and recovery_kind == &"lunge" and act_time <= LATE_BITE_GRACE:
		return _start_bite(desire_grapple)
	if act != Act.FREE and act != Act.LUNGE:
		if act == Act.BITE_RECOVERY:
			_fail("Recovering")
		return false
	if stamina < cfg.bite_cost:
		_fail("Exhausted")
		return false
	if not is_player and since_bite_start < 0.9:
		return false
	if is_player and act == Act.LUNGE and not bite_queued:
		var remaining = act_duration - act_time
		if remaining > bite_windup_time() and CombatResolver.bite_query(self) == null:
			bite_queued = true
			grapple_desire = desire_grapple
			return true
	return _start_bite(desire_grapple)


func _start_bite(desire_grapple: bool) -> bool:
	if stamina < cfg.bite_cost:
		_fail("Exhausted")
		bite_queued = false
		return false
	bite_from_lunge = act == Act.LUNGE
	lunge_carry = Vector2.ZERO
	carry_time = 0.0
	if is_player and bite_from_lunge and override_velocity != null and CombatResolver.bite_query(self) == null:
		# nothing in reach yet: keep the dash going through the windup
		lunge_carry = override_velocity
		carry_time = minf(act_duration - act_time, bite_windup_time())
	bite_queued = false
	spend_stamina(cfg.bite_cost)
	grapple_desire = desire_grapple
	since_bite_start = 0.0
	_set_act(Act.BITE_WINDUP, bite_windup_time())
	submerged = false
	return true


func request_roll() -> bool:
	if act != Act.GRAPPLE_HOLDER or grapple == null:
		return false
	if since_roll_start < cfg.roll_cooldown:
		_fail("Roll %.1f" % (cfg.roll_cooldown - since_roll_start))
		return false
	if stamina < cfg.roll_cost:
		_fail("Exhausted")
		return false
	spend_stamina(cfg.roll_cost)
	since_roll_start = 0.0
	rolling = true
	roll_hit_done = false
	return true


func request_release() -> void:
	if act == Act.GRAPPLE_HOLDER and grapple:
		eco.grapples.break_link(grapple, &"released")


func request_feed(carcass) -> bool:
	if act != Act.FREE:
		return false
	if carcass == null or not carcass.can_claim(self):
		return false
	carcass.claim(self)
	feed_carcass = carcass
	feed_progress = 0.0
	submerged = false
	_set_act(Act.FEEDING, carcass.feed_time())
	desired_facing = (carcass.global_position - global_position).angle()
	return true


func stop_feed() -> void:
	if act == Act.FEEDING:
		_interrupt_feeding()


func _interrupt_feeding() -> void:
	if feed_carcass and is_instance_valid(feed_carcass):
		feed_carcass.release_claim(self)
	feed_carcass = null
	feed_progress = 0.0
	if act == Act.FEEDING:
		_set_act(Act.FREE)


## Victim counter-struggle (spec 5.5). Player uses input; NPCs auto-timer in GrappleController.
func request_struggle() -> bool:
	if act != Act.GRAPPLE_VICTIM or grapple == null:
		return false
	if is_player and since_player_struggle < cfg.player_struggle_cooldown:
		return false
	if stamina < cfg.croc_struggle_cost:
		_fail("Exhausted")
		return false
	since_player_struggle = 0.0
	eco.grapples.apply_croc_struggle(grapple)
	if is_player:
		feedback.emit("Struggle")
	return true


# ================================================================ hooks
func on_hit_interrupt(kind: StringName) -> void:
	force_surface()
	if act == Act.FEEDING:
		_interrupt_feeding()


func on_grapple_start_holder(link) -> void:
	grapple = link
	_set_act(Act.GRAPPLE_HOLDER)
	since_roll_start = 99.0 if since_roll_start > 99.0 else since_roll_start
	rolling = false


func on_grapple_start_victim(link) -> void:
	if act == Act.FEEDING:
		_interrupt_feeding()
	grapple = link
	lunge_target = null
	_set_act(Act.GRAPPLE_VICTIM)


func on_grapple_end(link, was_holder: bool) -> void:
	grapple = null
	rolling = false
	if not alive:
		return
	if was_holder:
		_enter_recovery(cfg.holder_release_recovery, &"release")
	else:
		_enter_recovery(cfg.victim_release_recovery, &"release")


func on_death() -> void:
	if act == Act.FEEDING:
		_interrupt_feeding()
	_set_act(Act.DEAD)
	submerged = false


# ================================================================ tick
func tick_action(dt: float) -> void:
	since_lunge_start += dt
	since_bite_start += dt
	since_roll_start += dt
	since_player_struggle += dt
	if snap_time > 0.0: snap_time -= dt
	if wake_time > 0.0: wake_time -= dt
	if struggle_flash > 0.0: struggle_flash -= dt
	act_time += dt
	move_mult = 1.0
	turn_mult = 1.0
	facing_locked = false
	motion_locked = false
	match act:
		Act.FREE:
			pass
		Act.LUNGE_TELEGRAPH:
			facing_locked = true
			motion_locked = true
			facing = lunge_heading
			if act_time >= act_duration:
				if stamina >= lunge_cost() and since_lunge_start >= cfg.lunge_cooldown:
					_commit_lunge()
				else:
					_set_act(Act.FREE)
		Act.LUNGE:
			facing_locked = true
			facing = lunge_heading
			var spd = terrain_max_speed(false) * act_value(&"lunge_speed_mult", cfg.lunge_speed_mult)
			override_velocity = Vector2.from_angle(lunge_heading) * spd
			if is_player and bite_queued:
				var remaining = act_duration - act_time
				if remaining <= bite_windup_time() or CombatResolver.bite_query(self) != null:
					_start_bite(grapple_desire)
					return
			if not is_player:
				var trigger = act_time >= act_duration * cfg.npc_lunge_bite_fraction
				if not trigger and lunge_target and lunge_target.alive and CombatResolver.bite_query(self) == lunge_target:
					trigger = true
				if trigger:
					override_velocity = null
					request_bite(grapple_desire)
					return
			if act_time >= act_duration:
				override_velocity = null
				submerged = false
				_enter_recovery(cfg.lunge_recovery, &"lunge")
		Act.BITE_WINDUP:
			facing_locked = true
			move_mult = cfg.windup_move_mult
			if carry_time > 0.0 and act_time < carry_time:
				override_velocity = lunge_carry
			else:
				override_velocity = null
			if act_time >= act_duration:
				_resolve_bite()
		Act.BITE_RECOVERY:
			move_mult = cfg.recovery_move_mult
			turn_mult = cfg.recovery_turn_mult
			if act_time >= act_duration:
				_set_act(Act.FREE)
		Act.GRAPPLE_HOLDER:
			facing_locked = true
			if rolling:
				motion_locked = true
				if not roll_hit_done and since_roll_start >= cfg.roll_impact:
					roll_hit_done = true
					eco.grapples.apply_roll(grapple)
				if since_roll_start >= cfg.roll_duration:
					rolling = false
		Act.GRAPPLE_VICTIM:
			facing_locked = true
			motion_locked = true
		Act.FEEDING:
			motion_locked = true
			if feed_carcass == null or not is_instance_valid(feed_carcass) or feed_carcass.portions_left <= 0:
				_interrupt_feeding()
			else:
				feed_progress += dt
				if feed_progress >= act_duration:
					_complete_feed()
		Act.DEAD:
			motion_locked = true
	if act != Act.FREE and act != Act.LUNGE and act != Act.LUNGE_TELEGRAPH:
		submerged = false
	if submerged and terrain != TerrainQuery.DEEP:
		submerged = false


func _resolve_bite() -> void:
	var target = CombatResolver.bite_query(self)
	snap_time = 0.12
	if is_player: eco.cue.emit(&"snap", global_position)
	if eco.telemetry:
		eco.telemetry.event("bite", {"id": entity_id, "sp": "croc", "hit": target != null, "target": target.entity_id if target else 0,
			"x": int(global_position.x), "y": int(global_position.y)})
	if target == null:
		miss_snap = true
		npc_sequence_missed = true
		var rec = bite_recovery_time()
		if not is_player:
			rec = maxf(rec, profile.miss_recovery)
		_enter_recovery(rec, &"bite")
		return
	miss_snap = false
	var started = CombatResolver.resolve_bite_hit(self, target, grapple_desire)
	if not started:
		_enter_recovery(bite_recovery_time(), &"bite")


func _complete_feed() -> void:
	## One portion finished (Ecosystem Spec 8): credit exactly 1/N of the body once.
	var c = feed_carcass
	if c == null or not is_instance_valid(c) or c.portions_left <= 0:
		_interrupt_feeding()
		return
	var hp_gain: float = c.portion_hp()
	var st_gain: float = c.portion_stamina()
	var xp: int = c.portion_xp()
	if adaptations:
		hp_gain = hp_gain * adaptations.action_value(&"food_hp_mult", 1.0)
		xp = int(floor(xp * adaptations.action_value(&"food_xp_mult", 1.0)))
	c.eat_portion(self)
	hp = minf(max_hp, hp + hp_gain)
	stamina = minf(max_stamina, stamina + st_gain)
	if not is_player:
		hunger = maxf(0.0, hunger - c.relief)
	eco.on_portion(self, c, xp)
	fed.emit(c.carcass_species, xp if is_player else 0)
	if is_player and growth:
		growth.add_xp(xp)
	elif not is_player and npc_growth_enabled():
		eco.npc_add_xp(self, xp)
	# continue to the next portion of the same body while the eater still wants it
	var more = c.portions_left > 0 and alive and feed_continue_wanted()
	if is_player and growth and growth.pending_picks > 0:
		more = false   # adaptation picker opens: release safely, resume needs a new E press
	if more:
		c.active_portion = true
		feed_progress = 0.0
		act_time = 0.0
		act_duration = c.feed_time()
	else:
		feed_carcass = null
		c.release_claim(self)
		feed_progress = 0.0
		_set_act(Act.FREE)


## Player: E still held (PlayerController stops feeding otherwise). NPC: still hungry or hurt.
func feed_continue_wanted() -> bool:
	if is_player:
		return true
	return hunger > eco.eco_cfg.need_satisfied or hp_frac() <= 0.70


func carcass_key() -> String:
	var idx = npc_stage
	if is_player and growth:
		idx = growth.stage_index
	if is_boss:
		idx = 3
	return "croc_" + ["juvenile", "subadult", "adult", "large"][clampi(idx, 0, 3)]


func npc_growth_enabled() -> bool:
	return not is_boss and not is_player


func update_visual() -> void:
	super.update_visual()
	if sprite and sprite.hframes >= 3 and snap_time > 0.0:
		sprite.frame = 2
	elif sprite and sprite.hframes >= 3 and act == Act.FEEDING:
		sprite.frame = 2 if fmod(anim_time, 0.4) < 0.2 else 0   # jaw synced to the feeding action
	if sprite and act == Act.GRAPPLE_HOLDER and rolling:
		sprite.scale.y = -1.0 if int(since_roll_start * 25.0) % 2 == 0 else 1.0
		sprite.modulate = Palette.CREAM if since_roll_start < 0.1 else sprite.modulate
	elif sprite:
		sprite.scale.y = 1.0
	if sprite and act == Act.GRAPPLE_VICTIM and is_player == false and struggle_flash > 0.0:
		sprite.modulate = Palette.AMBER
