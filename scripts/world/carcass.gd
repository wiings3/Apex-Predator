class_name Carcass
extends Node2D
## A dead animal's remains as a finite meal (Ecosystem Spec 8). One body, one ID,
## an owner-independent ledger of edible portions. One active eater claim at a time;
## each completed portion credits exactly 1/N of the body's XP/HP/stamina.
## Uneaten portions decay from 60 s; the body is gone by 120 s.

var eco
var carcass_species: StringName      # fish, gazelle, zebra, rival_croc (results key)
var table_key: String = "fish"       # EcologyConfig.carcass_table key
var profile: SpeciesProfile
var death_id: int = 0
var killer_was_player: bool = false
var claimant: Animal = null
var consumed: bool = false           # true once no edible portions remain
var radius: float = 3.0
var sprite: Sprite2D
var death_time: float = 0.0
var cause_event: int = 0

var portions_total: int = 1
var portions_left: int = 1
var portions_eaten: int = 0
var portions_decayed: int = 0
var xp_total: int = 0
var hp_total: float = 0.0
var st_total: float = 0.0
var relief: float = 0.0
var portion_secs: float = 0.5
var active_portion: bool = false     # a portion is currently being eaten (decay-protected)
var next_decay: float = 0.0


func setup(p_eco, dead: Animal) -> void:
	eco = p_eco
	profile = dead.profile
	carcass_species = &"rival_croc" if dead.is_croc() else dead.species
	table_key = dead.carcass_key()
	death_id = dead.entity_id
	killer_was_player = dead.killed_by_player
	radius = dead.radius
	global_position = dead.global_position
	death_time = eco.sim_time
	var row: Array = eco.eco_cfg.carcass_table.get(table_key, [1, profile.food_xp if profile else 0, 0.0, 0.0, 18.0, 0.5])
	portions_total = int(row[0])
	portions_left = portions_total
	xp_total = int(row[1])
	hp_total = float(row[2])
	st_total = float(row[3])
	relief = float(row[4])
	portion_secs = float(row[5])
	next_decay = eco.eco_cfg.decay_start
	if dead.sprite:
		sprite = Sprite2D.new()
		sprite.texture = dead.sprite.texture
		sprite.hframes = dead.sprite.hframes
		sprite.frame = 0
		sprite.rotation = snappedf(dead.facing, TAU / 16.0)
		sprite.modulate = Palette.MUTED
		add_child(sprite)


func age() -> float:
	return eco.sim_time - death_time


func feed_time() -> float:
	return portion_secs


func portion_xp() -> int:
	return xp_total / portions_total


func portion_hp() -> float:
	return hp_total / portions_total


func portion_stamina() -> float:
	return st_total / portions_total


func can_claim(a: Animal) -> bool:
	if consumed or portions_left <= 0:
		return false
	if claimant != null and is_instance_valid(claimant) and claimant.alive and claimant != a:
		return false
	return true


func claim(a: Animal) -> void:
	claimant = a
	active_portion = true
	if eco.telemetry:
		eco.telemetry.event("corpse_claim", {"body": death_id, "eater": a.entity_id, "left": portions_left}, cause_event)


func release_claim(a: Animal) -> void:
	if claimant == a:
		claimant = null
		active_portion = false
		if eco.telemetry:
			eco.telemetry.event("corpse_release", {"body": death_id, "eater": a.entity_id, "left": portions_left}, cause_event)


## Complete one portion for `a`. Returns false if nothing could be eaten.
func eat_portion(a: Animal) -> bool:
	if portions_left <= 0:
		return false
	portions_left -= 1
	portions_eaten += 1
	active_portion = false
	if portions_left <= 0:
		consumed = true
		claimant = null
	return true


## Ledger invariant (spec 8): created = eaten + decayed + remaining.
func ledger_ok() -> bool:
	return portions_total == portions_eaten + portions_decayed + portions_left


func tick(_dt: float) -> bool:
	## Returns true when the body should be removed.
	if claimant != null and (not is_instance_valid(claimant) or not claimant.alive):
		claimant = null
		active_portion = false
	if consumed or portions_left <= 0:
		return not active_portion
	var cfg: EcologyConfig = eco.eco_cfg
	var a = age()
	while a >= next_decay and next_decay < cfg.decay_expire:
		_decay_one()
		next_decay += cfg.decay_interval
	if a >= cfg.decay_expire:
		while portions_left > (1 if active_portion else 0):
			_decay_one(true)
		if not active_portion:
			return true
	_update_stage()
	return portions_left <= 0 and not active_portion


## Three coarse silhouettes from the real portion ledger (Experience Addendum 7):
## full > 2/3, partly eaten > 1/3, scraps otherwise. Hard pixels, no alpha fades.
var stage: int = 0


func _update_stage() -> void:
	var f = float(portions_left) / maxf(1.0, portions_total)
	var s = 0 if f > 2.0 / 3.0 else (1 if f > 1.0 / 3.0 else 2)
	if s == stage:
		return
	stage = s
	if sprite:
		sprite.modulate = Palette.MUTED
		sprite.scale = Vector2.ONE * (1.0 if s == 0 else 0.7)
		sprite.visible = s < 2
	queue_redraw()


func _draw() -> void:
	if stage < 2:
		return
	var r = maxi(2, int(radius))
	var c = Palette.MUTED
	draw_rect(Rect2(-r, 0, 2, 1), c)
	draw_rect(Rect2(r - 2, -1, 2, 1), c)
	draw_rect(Rect2(-1, 1, 1, 1), c)
	draw_rect(Rect2(0, -2, 1, 1), c)


func _decay_one(force: bool = false) -> void:
	# the portion currently being eaten is protected; any other remaining portion may decay
	var spare = portions_left - (1 if active_portion else 0)
	if spare <= 0:
		return
	portions_left -= 1
	portions_decayed += 1
	if eco.telemetry:
		eco.telemetry.event("portion_decay", {"body": death_id, "left": portions_left, "expire": force}, cause_event)
	if portions_left <= 0:
		consumed = true
