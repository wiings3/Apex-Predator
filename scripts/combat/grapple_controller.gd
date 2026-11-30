class_name GrappleController
extends RefCounted
## Owns every active grapple pair: ratio contest, stamina drain, linking,
## dragging, death roll impact and victim counters (spec 5.4, 5.5).


class GrappleLink:
	extends RefCounted
	var holder: Animal
	var victim: Animal
	var ratio: float = 1.0
	var controlled: bool = false
	var low_time: float = 0.0
	var time: float = 0.0
	var start_offset: Vector2 = Vector2.ZERO
	var heading: float = 0.0
	var active: bool = true
	var next_kick: float = 0.0
	var kick_windup: float = -1.0
	var next_struggle: float = 0.0
	var struggle_tel: bool = false
	var escape_dir: Vector2 = Vector2.ZERO
	var player_escape: Vector2 = Vector2.ZERO


var eco
var cfg: BalanceConfig
var links: Array = []


func _init(p_eco) -> void:
	eco = p_eco
	cfg = p_eco.cfg


func start(holder: Crocodile, victim: Animal) -> GrappleLink:
	var l = GrappleLink.new()
	l.holder = holder
	l.victim = victim
	l.heading = holder.facing
	var off = victim.global_position - holder.snout_pos()
	l.start_offset = off.limit_length(victim.radius + 3.0)
	l.ratio = CombatResolver.ratio_of(holder, victim)
	l.controlled = l.ratio >= cfg.grapple_control_ratio
	l.next_kick = cfg.zebra_kick_first
	l.next_struggle = cfg.croc_struggle_first
	links.append(l)
	holder.on_grapple_start_holder(l)
	victim.on_grapple_start_victim(l)
	victim.velocity = Vector2.ZERO
	eco.on_grapple_started(l)
	return l


func break_link(l: GrappleLink, reason: StringName) -> void:
	if not l.active:
		return
	l.active = false
	links.erase(l)
	var h = l.holder
	var v = l.victim
	v.last_holder = h
	v.last_holder_release_time = eco.sim_time
	h.on_grapple_end(l, true)
	v.on_grapple_end(l, false)
	eco.on_grapple_ended(l, reason)


func break_all_for(a: Animal) -> void:
	for l in links.duplicate():
		if l.holder == a or l.victim == a:
			break_link(l, &"death")


func clear() -> void:
	links.clear()


func holder_drain_mult(h: Animal) -> float:
	if h is Crocodile:
		return (h as Crocodile).act_value(&"holder_drain_mult", 1.0)
	return 1.0


## Escape direction used by a contested victim (spec 5.4).
func escape_direction(l: GrappleLink) -> Vector2:
	var v = l.victim
	var away = (v.global_position - l.holder.global_position).normalized()
	if v.is_land_animal():
		if v.terrain != TerrainQuery.LAND:
			return TerrainQuery.dry_direction(v.global_position)
		return away
	if v.is_aquatic():
		var dd = TerrainQuery.deeper_direction(v.global_position)
		return dd if v.terrain != TerrainQuery.DEEP and dd != Vector2.ZERO else away
	if v.is_player and l.player_escape.length_squared() > 0.01:
		return l.player_escape.normalized()
	return away


func apply_roll(l: GrappleLink) -> void:
	if l == null or not l.active:
		return
	var h = l.holder as Crocodile
	var mult = h.act_value(&"roll_damage_mult", cfg.roll_damage_mult)
	var sdmg = h.act_value(&"roll_stamina_damage", cfg.roll_stamina_damage)
	var v = l.victim
	CombatResolver.apply_damage(v, h.bite_damage * mult, h, &"roll")
	if v.alive:
		v.stamina = maxf(0.0, v.stamina - sdmg)
		v.since_stamina_spend = 0.0
	eco.on_roll_hit(l)


func apply_croc_struggle(l: GrappleLink) -> void:
	if l == null or not l.active:
		return
	var v = l.victim
	var drain = 14.0
	if v.profile:
		drain = v.profile.counter_struggle_holder_drain
	v.spend_stamina(cfg.croc_struggle_cost)
	l.holder.stamina = maxf(0.0, l.holder.stamina - drain)
	l.holder.since_stamina_spend = 0.0
	if v is Crocodile:
		(v as Crocodile).struggle_flash = 0.18
	if l.holder.stamina <= 0.0:
		break_link(l, &"exhausted")


## Runs after action state ticks, before locomotion.
func tick_pre(dt: float) -> void:
	for l in links.duplicate():
		if not l.active:
			continue
		var h: Animal = l.holder
		var v: Animal = l.victim
		if not h.alive or not v.alive:
			break_link(l, &"death")
			continue
		l.time += dt
		l.ratio = CombatResolver.ratio_of(h, v)
		l.controlled = l.ratio >= cfg.grapple_control_ratio
		# drain (regen disabled through can_regen)
		var hd = cfg.holder_drain_controlled if l.controlled else cfg.holder_drain_contested
		h.spend_stamina(hd * holder_drain_mult(h) * dt)
		var vd = cfg.victim_drain_controlled if l.controlled else cfg.victim_drain_contested
		if v.is_aquatic():
			vd = cfg.fish_victim_drain
		v.spend_stamina(vd * dt)
		if h.stamina <= 0.0:
			break_link(l, &"exhausted")
			continue
		if l.ratio < cfg.grapple_break_ratio:
			l.low_time += dt
			if l.low_time >= cfg.grapple_break_time:
				break_link(l, &"escaped")
				continue
		else:
			l.low_time = 0.0
		_tick_counters(l, dt)
		if not l.active:
			continue
		_drive_holder(l, dt)


func _tick_counters(l: GrappleLink, dt: float) -> void:
	var v = l.victim
	var h = l.holder
	if v.species == &"zebra":
		if l.kick_windup >= 0.0:
			l.kick_windup += dt
			if l.kick_windup >= cfg.zebra_kick_windup:
				l.kick_windup = -1.0
				if v.terrain != TerrainQuery.DEEP and v.stamina >= cfg.zebra_kick_cost:
					v.spend_stamina(cfg.zebra_kick_cost)
					var dmg = cfg.zebra_kick_damage if v.terrain == TerrainQuery.LAND else cfg.zebra_kick_shallow_damage
					h.stamina = maxf(0.0, h.stamina - cfg.zebra_kick_stamina)
					h.since_stamina_spend = 0.0
					CombatResolver.apply_damage(h, dmg, v, &"kick")
					eco.on_kick(v, h)
					if l.active and h.alive and h.stamina <= 0.0:
						break_link(l, &"exhausted")
		elif l.time >= l.next_kick:
			l.next_kick += cfg.zebra_kick_interval
			if v.terrain != TerrainQuery.DEEP and v.stamina >= cfg.zebra_kick_cost:
				l.kick_windup = 0.0
	elif v.is_croc() and not v.is_player:
		if not l.struggle_tel and l.time >= l.next_struggle - cfg.croc_struggle_telegraph:
			if v.stamina >= cfg.croc_struggle_cost:
				l.struggle_tel = true
				(v as Crocodile).struggle_flash = cfg.croc_struggle_telegraph
			else:
				l.next_struggle += cfg.croc_struggle_interval
		if l.struggle_tel and l.time >= l.next_struggle:
			l.struggle_tel = false
			l.next_struggle += cfg.croc_struggle_interval
			if v.stamina >= cfg.croc_struggle_cost:
				apply_croc_struggle(l)


func _drive_holder(l: GrappleLink, dt: float) -> void:
	var h = l.holder as Crocodile
	var v = l.victim
	var base = h.terrain_max_speed(false)
	var want = h.desired_velocity
	var factor = cfg.holder_speed_controlled if l.controlled else cfg.holder_speed_contested
	var vel = want.limit_length(base * factor)
	if not l.controlled:
		l.escape_dir = escape_direction(l)
		vel += l.escape_dir * cfg.contest_escape_factor * v.terrain_max_speed(false)
		vel = vel.limit_length(cfg.contest_speed_cap * base)
	if h.rolling:
		vel = Vector2.ZERO
	h.velocity = h.velocity.move_toward(vel, h.acceleration * dt)
	h.override_velocity = h.velocity
	h.facing = l.heading


## Runs after locomotion: keep victim attached to snout and both inside the world.
func tick_post(_dt: float) -> void:
	for l in links:
		if not l.active:
			continue
		var h: Animal = l.holder
		var v: Animal = l.victim
		var fv = Vector2.from_angle(l.heading)
		var final_off = fv * (v.radius + 2.0)
		var a = clampf(l.time / 0.10, 0.0, 1.0)
		var off = l.start_offset.lerp(final_off, a)
		var want = h.snout_pos() + off
		var clamped = TerrainQuery.clamp_to_world(want, v.radius)
		if clamped != want:
			h.global_position += clamped - want
			h.global_position = TerrainQuery.clamp_to_world(h.global_position, h.radius)
			want = h.snout_pos() + off
		v.global_position = TerrainQuery.clamp_to_world(want, v.radius)
		v.velocity = h.velocity
		v.terrain = TerrainQuery.at(v.global_position)
		h.terrain = TerrainQuery.at(h.global_position)


func link_of(a: Animal) -> GrappleLink:
	for l in links:
		if l.holder == a or l.victim == a:
			return l
	return null
