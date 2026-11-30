class_name PlayerController
extends RefCounted
## Translates player input into the same Crocodile action requests the AI uses (spec 4.1).
## In tests, set `scripted = true` and write the input fields directly.

var c: Crocodile
var eco
var cfg: BalanceConfig
var scripted: bool = false

# input snapshot (filled from Input each tick unless scripted)
var move: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2.ZERO
var aim_valid: bool = false
var lmb_pressed: bool = false
var lmb_held: bool = false
var rmb_pressed: bool = false
var space_pressed: bool = false
var e_pressed: bool = false
var e_held: bool = false

## After a panel closes, ignore held buttons until they are released (spec 4.1).
var _block_lmb: bool = false
var _block_e: bool = false
var _block_rmb: bool = false

## Short input buffer (playtest fix): a bite/lunge pressed up to BUFFER s before it
## becomes legal (end of recovery or lunge cooldown) fires on the first legal tick,
## instead of being dropped with a "Recovering" message. One press = one action.
const BUFFER := 0.15
var buf_bite_t: float = -99.0
var buf_bite_grapple: bool = false
var buf_lunge_t: float = -99.0


func _init(p_croc: Crocodile) -> void:
	c = p_croc
	eco = c.eco
	cfg = c.cfg


func clear_latches() -> void:
	_block_lmb = true
	_block_e = true
	_block_rmb = true
	lmb_pressed = false
	rmb_pressed = false
	e_pressed = false
	space_pressed = false
	move = Vector2.ZERO


func poll_input() -> void:
	if scripted:
		return
	move = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if move.length() > 1.0:
		move = move.normalized()
	aim = c.get_global_mouse_position()
	aim_valid = true
	lmb_held = Input.is_action_pressed(&"bite_grapple")
	lmb_pressed = Input.is_action_just_pressed(&"bite_grapple")
	rmb_pressed = Input.is_action_just_pressed(&"lunge")
	space_pressed = Input.is_action_just_pressed(&"submerge")
	e_pressed = Input.is_action_just_pressed(&"interact")
	e_held = Input.is_action_pressed(&"interact")


const DT_SLACK := 0.02


## True when a lunge press would fail only because recovery/cooldown ends within BUFFER.
func _lunge_soon() -> bool:
	var wait = 0.0
	if c.act == Crocodile.Act.BITE_RECOVERY:
		wait = c.act_duration - c.act_time
	elif c.act != Crocodile.Act.FREE:
		return false
	wait = maxf(wait, cfg.lunge_cooldown - c.since_lunge_start)
	return wait > 0.0 and wait <= BUFFER


func think() -> void:
	pass


func tick(_dt: float) -> void:
	poll_input()
	# release blocks once the physical button is up
	if _block_lmb and not lmb_held: _block_lmb = false
	if _block_e and not e_held: _block_e = false
	if _block_rmb and not rmb_pressed: _block_rmb = false
	var lp = lmb_pressed and not _block_lmb
	var lh = lmb_held and not _block_lmb
	var ep = e_pressed and not _block_e
	var eh = e_held and not _block_e
	var rp = rmb_pressed and not _block_rmb
	if not c.alive:
		return
	c.desired_velocity = move * c.terrain_max_speed()
	if aim_valid and aim.distance_to(c.global_position) > 2.0:
		c.desired_facing = (aim - c.global_position).angle()
	match c.act:
		Crocodile.Act.GRAPPLE_VICTIM:
			if c.grapple:
				c.grapple.player_escape = move
			if lp or ep:
				c.request_struggle()
		Crocodile.Act.GRAPPLE_HOLDER:
			if not lh:
				c.request_release()
			elif ep:
				c.request_roll()
		Crocodile.Act.FEEDING:
			if not eh or move.length_squared() > 0.01:
				c.stop_feed()
		Crocodile.Act.BITE_WINDUP:
			c.grapple_desire = lh
		_:
			if space_pressed:
				c.request_submerge_toggle()
			var now: float = eco.sim_time
			var heading = (aim - c.global_position).angle() if aim_valid and aim.distance_to(c.global_position) > 2.0 else NAN
			if rp:
				if _lunge_soon():
					buf_lunge_t = now
				else:
					c.request_lunge(null, heading)
			elif c.act == Crocodile.Act.FREE and now - buf_lunge_t <= BUFFER and c.since_lunge_start >= cfg.lunge_cooldown:
				buf_lunge_t = -99.0
				c.request_lunge(null, heading)
			if lp:
				if c.act == Crocodile.Act.BITE_RECOVERY and c.act_duration - c.act_time <= BUFFER:
					buf_bite_t = now
					buf_bite_grapple = lh
				else:
					c.request_bite(lh)
			elif c.act == Crocodile.Act.FREE and now - buf_bite_t <= BUFFER + DT_SLACK:
				buf_bite_t = -99.0
				c.request_bite(lh)
			elif ep and c.act == Crocodile.Act.FREE:
				var cc = eco.nearest_carcass(c.global_position, c.radius + cfg.feed_range_bonus, c)
				if cc:
					c.request_feed(cc)
				else:
					c.feedback.emit("Nothing to eat")
	lmb_pressed = false if scripted else lmb_pressed
	rmb_pressed = false if scripted else rmb_pressed
	e_pressed = false if scripted else e_pressed
	space_pressed = false if scripted else space_pressed
