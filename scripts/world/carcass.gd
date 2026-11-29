class_name Carcass
extends Node2D
## A dead animal's remains (spec 5.7). No collision; one claimant at a time.

var eco
var carcass_species: StringName
var profile: SpeciesProfile
var death_id: int = 0
var killer_was_player: bool = false
var life: float = 35.0
var claimant: Animal = null
var consumed: bool = false
var radius: float = 3.0
var sprite: Sprite2D


func setup(p_eco, dead: Animal) -> void:
	eco = p_eco
	profile = dead.profile
	carcass_species = &"rival_croc" if dead.is_croc() else dead.species
	death_id = dead.entity_id
	killer_was_player = dead.killed_by_player
	life = eco.cfg.carcass_lifetime
	radius = dead.radius
	global_position = dead.global_position
	if dead.sprite:
		sprite = Sprite2D.new()
		sprite.texture = dead.sprite.texture
		sprite.hframes = dead.sprite.hframes
		sprite.frame = 0
		sprite.rotation = dead.facing
		sprite.modulate = Color(0.55, 0.5, 0.48, 0.9)
		add_child(sprite)


func feed_time() -> float:
	return profile.feed_time


func can_claim(a: Animal) -> bool:
	return not consumed and (claimant == null or claimant == a)


func claim(a: Animal) -> void:
	claimant = a


func release_claim(a: Animal) -> void:
	if claimant == a:
		claimant = null


func consume(_a: Animal) -> void:
	consumed = true
	claimant = null


func tick(dt: float) -> bool:
	## Returns true when expired.
	if consumed:
		return true
	if claimant == null or not is_instance_valid(claimant) or not claimant.alive:
		claimant = null
		life -= dt
	return life <= 0.0
