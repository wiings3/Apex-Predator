class_name GrowthController
extends RefCounted
## Player XP, growth stages and adaptation milestones (spec 4.3, 8.1).

signal stage_changed(stage_index: int, stage: GrowthStage)
signal milestones_queued(count: int)

const STAT_KEYS := ["max_hp", "max_stamina", "grip", "resistance", "bite_damage", "water_speed", "land_speed",
	"acceleration", "turn_rate", "radius", "snout_offset", "bite_reach", "stamina_regen"]

var c: Crocodile
var stages: Array[GrowthStage] = []
var adaptations: AdaptationController
var milestones: PackedInt32Array
var xp: int = 0
var stage_index: int = 0
var next_milestone: int = 0
var pending_picks: int = 0


func _init(p_croc: Crocodile, p_stages: Array[GrowthStage], p_adapt: AdaptationController, p_milestones: PackedInt32Array) -> void:
	c = p_croc
	stages = p_stages
	adaptations = p_adapt
	milestones = p_milestones
	c.growth = self
	c.adaptations = p_adapt
	apply_stats(true)


func stage() -> GrowthStage:
	return stages[stage_index]


func is_max_stage() -> bool:
	return stage_index >= stages.size() - 1


func next_threshold() -> int:
	return stages[stage_index + 1].xp_threshold if not is_max_stage() else -1


## Recalculate from stage base + adaptation percentages; deficits preserved (spec 4.3).
func apply_stats(fresh: bool = false) -> void:
	var s = stage()
	var old_max_hp = c.max_hp
	var old_max_st = c.max_stamina
	var vals = {}
	for k in STAT_KEYS:
		var base: float = s.get(k)
		vals[k] = base * (1.0 + adaptations.stat_pct(k))
	c.max_hp = maxf(1.0, vals["max_hp"])
	c.max_stamina = maxf(1.0, vals["max_stamina"])
	c.grip = vals["grip"]
	c.resistance = vals["resistance"]
	c.bite_damage = maxf(0.0, vals["bite_damage"])
	c.water_speed = vals["water_speed"]
	c.land_speed = vals["land_speed"]
	c.acceleration = vals["acceleration"]
	c.turn_rate = vals["turn_rate"]
	c.snout_offset = vals["snout_offset"]
	c.bite_reach = maxf(0.1, vals["bite_reach"])
	c.stamina_regen = vals["stamina_regen"]
	c.regen_delay = adaptations.action_value(&"regen_delay", c.cfg.regen_delay)
	c.awareness = 0.0
	if vals["radius"] > c.radius or fresh:
		c.set_radius(maxf(c.radius, vals["radius"]) if not fresh else vals["radius"])
	if fresh:
		c.hp = c.max_hp
		c.stamina = c.max_stamina
	else:
		c.hp = minf(c.max_hp, c.hp + maxf(0.0, c.max_hp - old_max_hp))
		c.stamina = minf(c.max_stamina, c.stamina + maxf(0.0, c.max_stamina - old_max_st))


func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	var grew = false
	while not is_max_stage() and xp >= stages[stage_index + 1].xp_threshold:
		stage_index += 1
		grew = true
	if grew:
		apply_stats()
		stage_changed.emit(stage_index, stage())
	var q = 0
	while next_milestone < milestones.size() and xp >= milestones[next_milestone]:
		next_milestone += 1
		q += 1
	if q > 0:
		pending_picks += q
		milestones_queued.emit(q)


## Milestone XP value of the pick currently being offered.
func current_pick_milestone() -> int:
	var idx = next_milestone - pending_picks
	return milestones[clampi(idx, 0, milestones.size() - 1)]


func resolve_pick(a: AdaptationData) -> bool:
	if pending_picks <= 0:
		return false
	if not adaptations.select(a):
		return false
	pending_picks -= 1
	apply_stats()
	return true
