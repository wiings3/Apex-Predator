class_name WarthogAI
extends WildAI
## Warthog (Species Spec 8.10): defensive forager. Grazes and roots for insects from
## the real resource ledger, drinks, rests in reachable cover, and keeps loose family
## cohesion. Flees larger predators with quick turns; only when cornered or caught
## does it use a short tusk strike, then goes straight back to escaping. It never
## pursues predators.

const CORNER_R := 6.0         # px gap at which a pursuer counts as "on it"
var corner_t: float = 0.0


func _strategy_for(_t: Animal) -> String:
	return ""


## Cornered: a predator is on top of it and there is no legal way out (or no stamina).
func _escape_think() -> void:
	super._escape_think()
	if threat == null or not is_instance_valid(threat) or atk_cd > 0.0:
		return
	var gap = threat_d - threat.radius - a.radius
	var boxed = flee_dir == Vector2.ZERO or a.exhausted or a.stamina < a.max_stamina * 0.15
	if gap <= CORNER_R and boxed:
		_ev("cornered", {"threat": threat.entity_id})
		_start_attack(threat, &"tusk", S.FLEE)


func _after_attack(_t: Animal) -> void:
	state = S.FLEE                           # resume the escape immediately
	flee_t = 0.0
	_pick_flee_dir()


## Caught by a croc (or any holder): tusk the holder on a cooldown.
func _held_tick(_dt: float) -> void:
	if a.grapple == null or atk_cd > 0.0:
		return
	var h = a.grapple.holder
	if h == null or not is_instance_valid(h) or not h.alive:
		return
	atk_cd = p.attack_cooldown
	_ev("strike", {"target": h.entity_id, "tsp": String(h.species), "hit": true, "move": "tusk"})
	CombatResolver.apply_damage(h, p.attack_damage, a, &"tusk")


func _tick_escape(dt: float) -> void:
	var spd = a.terrain_max_speed()
	a.desired_velocity = flee_dir * spd
	a.desired_facing = flee_dir.angle()
	a.spend_stamina(cfg.flee_cost_herbivore * dt * 0.7)
	a.activity = &"flee"


func pose_override() -> int:
	if state == S.ATTACK and atk_t >= 0.0 and atk_t < p.attack_windup + 0.1:
		return 3
	if a.activity == &"graze" or a.activity == &"forage":
		return 2
	if a.velocity.length() >= 2.0:
		return int(a.anim_time * (7.0 if a.velocity.length() > 50.0 else 4.0)) % 2
	return 0
