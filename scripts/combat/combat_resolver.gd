class_name CombatResolver
extends RefCounted
## Centralized bite queries, damage, and grapple-ratio math (spec 5.3, 5.4).
## Pure helpers are static so headless tests can call them directly.

static var cfg: BalanceConfig


# ------------------------------------------------------------- pure math
static func effective_grip(grip: float, stamina: float, max_stamina: float, on_land: bool) -> float:
	var g = grip * (0.55 + 0.45 * (stamina / maxf(max_stamina, 0.0001)))
	if on_land:
		g *= 0.80
	return g


static func effective_resistance(resistance: float, stamina: float, max_stamina: float, hp: float, max_hp: float, herbivore_terrain: int) -> float:
	var r = resistance * (0.50 + 0.50 * (stamina / maxf(max_stamina, 0.0001)))
	r *= 0.65 + 0.35 * (hp / maxf(max_hp, 0.0001))
	if herbivore_terrain == TerrainQuery.DEEP:
		r *= 0.60
	elif herbivore_terrain == TerrainQuery.SHALLOW:
		r *= 0.85
	return r


static func ratio_of(holder: Animal, victim: Animal) -> float:
	var g = effective_grip(holder.grip, holder.stamina, holder.max_stamina, holder.is_croc() and holder.terrain == TerrainQuery.LAND)
	var ht = victim.terrain if victim.is_land_animal() else -1
	var r = effective_resistance(victim.resistance, victim.stamina, victim.max_stamina, victim.hp, victim.max_hp, ht)
	if victim.shell:
		r *= cfg_shell_resist()
	return g / maxf(r, 1.0)


## Turtle shell (Species Spec 8.9): a state-specific defence, trial values pending
## approval. Retracted: grip resistance x3, incoming bite/strike damage x0.35.
static func cfg_shell_resist() -> float:
	return 3.0


static func cfg_shell_damage() -> float:
	return 0.35


static func angle_between(a: Vector2, b: Vector2) -> float:
	if a.length_squared() < 0.0001 or b.length_squared() < 0.0001:
		return 0.0
	return absf(a.angle_to(b))


## Directional multiplier for a bite by attacker on target (spec 5.3).
static func vulnerability(attacker: Animal, target: Animal) -> float:
	if not target.is_croc():
		return 1.0
	var to_att = attacker.global_position - target.global_position
	var ang = rad_to_deg(angle_between(target.facing_vec(), to_att))
	if (target as Crocodile).is_attack_recovery() and ang > cfg.flank_angle_deg:
		return cfg.flank_vulnerability
	if ang <= cfg.frontal_arc_deg * 0.5:
		return cfg.frontal_protection
	return 1.0


# ------------------------------------------------------------- queries
static func bite_reach_of(a: Animal) -> float:
	return maxf(0.1, a.bite_reach)


static func bite_query(att: Animal) -> Animal:
	var reach = bite_reach_of(att)
	var fv = att.facing_vec()
	var center = att.snout_pos() + fv * (reach * 0.5)
	var r = reach * 0.5 + 2.0
	var best: Animal = null
	var best_d = INF
	for a in att.eco.animals:
		if a == att or not a.alive:
			continue
		if a.airborne:
			continue   # flying birds are not eligible for ground melee (Species Spec 2.1)
		if att.grapple and att.grapple.victim == a:
			continue
		var d = a.global_position.distance_to(center)
		if d > r + a.radius:
			continue
		var to = a.global_position - att.global_position
		if rad_to_deg(angle_between(fv, to)) > cfg.bite_arc_deg:
			continue
		if d < best_d or (is_equal_approx(d, best_d) and best and a.entity_id < best.entity_id):
			best = a
			best_d = d
	return best


static func can_be_grappled(target: Animal) -> bool:
	if not target.alive or target.grapple != null or target.airborne:
		return false
	if target.is_croc():
		var c = target as Crocodile
		return c.act == Crocodile.Act.FREE or c.act == Crocodile.Act.BITE_RECOVERY
	return true


## Applies a landed bite; returns true if a grapple started.
static func resolve_bite_hit(att: Crocodile, target: Animal, want_grapple: bool) -> bool:
	var dmg = att.bite_damage * vulnerability(att, target)
	apply_damage(target, maxf(0.0, dmg), att, &"bite")
	if not target.alive:
		return false
	if not want_grapple:
		return false
	if not can_be_grappled(target):
		return false
	var ratio = ratio_of(att, target)
	if ratio < cfg.grapple_fail_ratio:
		if att.is_player:
			att.feedback.emit("Too strong")
		return false
	att.eco.grapples.start(att, target)
	return true


# ------------------------------------------------------------- damage
static func apply_damage(target: Animal, amount: float, attacker: Animal, kind: StringName) -> void:
	if target == null or not target.alive or amount <= 0.0:
		return
	if target.is_player and target is Crocodile and (kind == &"bite" or kind == &"kick" or kind == &"roll"):
		amount *= (target as Crocodile).act_value(&"incoming_hp_mult", 1.0)
	if target.shell and (kind == &"bite" or kind == &"roll" or kind == &"strike"):
		amount *= cfg_shell_damage()
	var by_player = attacker != null and attacker.is_player
	if target.is_boss and not by_player:
		amount = minf(amount, target.hp - 1.0)
		if amount <= 0.0:
			return
	target.hp -= amount
	target.last_damage_kind = kind
	if kind == &"drowning":
		target.last_damage_species = "Drowning"
	elif attacker:
		target.last_damage_species = attacker.profile.display_name if attacker.profile else "Crocodile"
	else:
		target.last_damage_species = String(kind).capitalize()
	if by_player:
		target.killed_by_player = true
	elif attacker != null:
		target.killed_by_player = false
	if kind == &"bite" or kind == &"roll" or kind == &"kick" or kind == &"strike" or kind == &"tusk":
		target.on_hit_interrupt(kind)
	target.on_damaged(amount, attacker, kind)
	target.eco.on_damage(target, amount, attacker, kind)
	if target.hp <= 0.0:
		target.hp = 0.0
		target.eco.kill(target, attacker)
