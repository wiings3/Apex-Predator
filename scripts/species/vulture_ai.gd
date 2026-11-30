class_name VultureAI
extends WildAI
## Vulture (Species Spec 8.4 + Experience addendum flight/search). Soars over a local
## search area, detects carcasses only within its own sight (110 px flying, 48 px
## grounded), circles 2-4 s at 14-22 px as real movement, lands at a validated safe
## point and eats finite portions through the ledger. Takes off when threatened. A
## guarded carcass is circled briefly then abandoned; a vanished one is checked once
## at its remembered spot, then forgotten. Other vultures can notice a circling or
## feeding vulture they actually see and come to look (an approximate clue only).

const CLUE_RANGE := 150.0
const GUARD_R := 30.0
var circ_cc = null                  # the carcass being circled / approached
var circ_id: int = 0
var circ_wait: float = 0.0           # time spent circling a guarded carcass
var circ_ang: float = 0.0
var search_n: int = 0               # waypoints flown since the last meal / rest
var clue: Vector2 = Vector2.INF
var perch_t: float = 0.0             # sits a while after landing to idle (no hop loops)


func _setup() -> void:
	side = 0


func _strategy_for(_t: Animal) -> String:
	return ""                        # never hunts live animals


# ---------------------------------------------------------------- grounded routine
## On the ground and not eating or resting: get back into the air and search.
func _tick_routine(dt: float) -> bool:
	if a.fatigue > ec.rest_eligible and a.global_position.distance_to(_roost()) > 6.0:
		_go(_roost(), _walk_speed())
		return true
	if a.fatigue > ec.need_satisfied or perch_t > 0.0:
		perch_t -= dt
		a.desired_velocity = Vector2.ZERO
		a.activity = &"rest"
		return false
	_takeoff(_search_point(), S.FLY)
	return false


func _roost() -> Vector2:
	var q = _rest_point()
	return q if SpeciesKit.terrain_ok(a, q) else a.global_position


func _rest_point() -> Vector2:
	var best = home
	var bd = INF
	for s in eco.habitat.rests:
		var d = s.pos.distance_to(a.global_position)
		if d < bd and _ground_ok(s.pos):
			bd = d
			best = s.pos
	return best


func _ground_ok(q: Vector2) -> bool:
	var saved = a.airborne
	a.airborne = false
	var ok = SpeciesKit.terrain_ok(a, q)
	a.airborne = saved
	return ok


## A local search waypoint (spec: search, not global knowledge). Seeded.
## Soaring birds favour the river margins, where animals gather, drink and die.
func _search_point() -> Vector2:
	var base = home if a.global_position.distance_to(home) > 260.0 else a.global_position
	if a.ai_rng.randf() < 0.6:
		var y = clampf(base.y + a.ai_rng.randf_range(-200.0, 200.0), 20.0, cfg.world_size.y - 20.0)
		var sd = -1.0 if a.ai_rng.randf() < 0.5 else 1.0
		return TerrainQuery.clamp_to_world(Vector2(TerrainQuery.center_x(y) + sd * (TerrainQuery.wet_half(y) + a.ai_rng.randf_range(0.0, 60.0)), y), 20.0)
	var q = base + Vector2.from_angle(a.ai_rng.randf_range(-PI, PI)) * a.ai_rng.randf_range(90.0, 200.0)
	return TerrainQuery.clamp_to_world(q, 20.0)


# ---------------------------------------------------------------- flight decisions (1 Hz-ish)
func _flight_think() -> void:
	if state == S.CIRCLE:
		_circle_think()
		return
	# airborne search: real food it can see first, then a clue, then keep searching
	var cc = _best_carcass()
	if cc:
		_begin_circle(cc)
		return
	if a.hunger > ec.need_eligible and clue == Vector2.INF:
		clue = _clue()
		if clue != Vector2.INF:
			fly_to = clue
			_ev("vulture_clue", {"x": int(clue.x), "y": int(clue.y)})


func _best_carcass():
	if a.hunger <= ec.need_eligible * 0.6:
		return null
	var best = null
	var bs = -INF
	for m in a.carcass_mem:
		var cc = m["cc"]
		if SpeciesKit.carcass_gate(a, cc) != "":
			continue
		var sc = float(cc.portions_left) - a.global_position.distance_to(cc.global_position) / 40.0
		if sc > bs:
			bs = sc
			best = cc
	return best


## Another vulture it actually sees circling or feeding nearby is an approximate clue.
func _clue() -> Vector2:
	for e in Perception.remembered(a, func(o: Animal): return o.species == a.species and o.controller is VultureAI):
		var o: Animal = e["animal"]
		var vc: VultureAI = o.controller
		if e["dist"] > CLUE_RANGE:
			continue
		if vc.state == S.CIRCLE or vc.state == S.FEED:
			var j = Vector2(a.ai_rng.randf_range(-25.0, 25.0), a.ai_rng.randf_range(-25.0, 25.0))
			return TerrainQuery.clamp_to_world((e["pos"] as Vector2) + j, 20.0)
	return Vector2.INF


func _begin_circle(cc) -> void:
	circ_cc = cc
	circ_id = cc.death_id
	circ_wait = 0.0
	circle_c = cc.global_position
	circle_r = a.ai_rng.randf_range(14.0, 22.0)
	circle_t = a.ai_rng.randf_range(2.0, 4.0)
	circ_ang = (a.global_position - circle_c).angle()
	clue = Vector2.INF
	state = S.CIRCLE
	_ev("vulture_circle", {"body": cc.death_id, "x": int(circle_c.x), "y": int(circle_c.y)})


func _guarded(cc) -> bool:
	for o in eco.spatial.query(cc.global_position, GUARD_R):
		if o != a and o.alive and not o.airborne and Relations.is_threat(a, o):
			return true
	return false


func _circle_think() -> void:
	var cc = circ_cc
	if SpeciesKit.carcass_gate(a, cc) != "":
		_stop_circle("gone")          # depleted/removed while circling: search elsewhere (S20)
		return
	if a.hunger <= ec.need_satisfied:
		_stop_circle("sated")
		return
	if _guarded(cc):
		circ_wait += cfg.perception_interval
		if circ_wait > 6.0:
			a.pursuit_cd[cc.death_id + 1000000] = eco.sim_time + 20.0
			_stop_circle("guarded")
		return
	if circle_t > 0.0:
		return
	var q = _feed_landing(cc)
	if q == Vector2.INF:
		a.pursuit_cd[cc.death_id + 1000000] = eco.sim_time + 20.0
		_stop_circle("no_landing")
		return
	feed_cc = cc
	feed_t = 0.0
	wait_t = 0.0
	state = S.FLY
	fly_to = q
	after_land = S.FEED
	brain.force(brain.cand(&"scavenge", 80.0, cc, cc.global_position, "scav%d" % cc.death_id))


func _stop_circle(why: String) -> void:
	if circ_id != 0:   # not circ_cc: a freed node compares equal to null (frame-dependent)
		_ev("circle_end", {"body": circ_id, "why": why})
	circ_id = 0
	circ_cc = null
	state = S.FLY
	fly_to = _search_point()
	after_land = S.ROUTINE


## A legal grounded point beside the carcass, clear of threats and other animals.
func _feed_landing(cc) -> Vector2:
	var reach = a.radius + cc.radius + 3.0
	for k in 8:
		var q = cc.global_position + Vector2.from_angle(circ_ang + k * TAU / 8.0) * reach
		if _landing_ok(q):
			return q
	return Vector2.INF


func _tick_circle(dt: float) -> void:
	# real circling: tangential flight around the carcass at the chosen radius
	a.activity = &"travel"
	var off = a.global_position - circle_c
	if absf(off.length() - circle_r) > 5.0:
		# still joining the ring: fly to the nearest ring point (the timer waits)
		var j = circle_c + (off.normalized() if off.length() > 0.1 else Vector2.RIGHT) * circle_r
		circ_ang = (j - circle_c).angle()
		a.desired_velocity = (j - a.global_position).normalized() * p.air_speed * 0.8
		a.desired_facing = a.desired_velocity.angle()
		return
	circle_t -= dt
	circ_ang += (p.air_speed * 0.5 / circle_r) * dt
	var q = circle_c + Vector2.from_angle(circ_ang) * circle_r
	var dir = (q - a.global_position)
	if dir.length() > 0.5:
		a.desired_velocity = dir.normalized() * minf(p.air_speed * 0.6, dir.length() * 8.0)
		a.desired_facing = dir.angle()


## Flying search: on reaching a waypoint pick another; tired or sated birds land.
func _tick_fly(dt: float) -> void:
	if after_land == S.FEED or a.fatigue > ec.rest_eligible or (fly_to != Vector2.INF and a.hunger <= ec.need_satisfied and search_n > 3):
		if after_land != S.FEED and fly_to != Vector2.INF and a.global_position.distance_to(fly_to) <= 4.0:
			fly_to = _landing_site(fly_to)
		super._tick_fly(dt)
		return
	if fly_to == Vector2.INF or a.global_position.distance_to(fly_to) <= 6.0:
		if clue != Vector2.INF:
			clue = Vector2.INF          # investigated: nothing seen, carry on searching
		search_n += 1
		fly_to = _search_point()
	var dir = (fly_to - a.global_position).normalized()
	a.desired_velocity = dir * p.air_speed * 0.7
	a.desired_facing = dir.angle()
	a.activity = &"travel"


func _landing_site(not_here: Vector2 = Vector2.INF) -> Vector2:
	if after_land == S.FEED and SpeciesKit.cc_live(feed_cc):
		var q = _feed_landing(feed_cc)
		if q != Vector2.INF and q != not_here:
			return q
		after_land = S.ROUTINE
		_release_claims()
		feed_cc = null
	search_n = 0
	perch_t = a.ai_rng.randf_range(5.0, 12.0)
	for i in 8:
		var q = a.global_position + Vector2.from_angle(a.ai_rng.randf_range(-PI, PI)) * a.ai_rng.randf_range(20.0, 90.0)
		if (not_here == Vector2.INF or q.distance_to(not_here) > 12.0) and _landing_ok(q):
			return q
	return _roost()


## Eating ended: back to the sky (no permanent sitting at an empty site).
func _end_feed() -> void:
	super._end_feed()
	search_n = 0


# ---------------------------------------------------------------- escape: take flight
func _begin_escape() -> void:
	if _takeoff(_search_point(), S.FLY):
		a.fear = maxf(a.fear, ec.fear_direct)
		brain.force(brain.cand(&"flee", 999.0, threat, fly_to, "flee"))
		return
	super._begin_escape()


func _escape_think() -> void:
	if state == S.FLEE:
		super._escape_think()


func _escape_over() -> bool:
	return state != S.FLEE or super._escape_over()


func pose_override() -> int:
	if a.airborne or state == S.TAKEOFF or state == S.LAND:
		return 3                          # wings spread: soaring, circling, landing
	if state == S.FEED:
		return 1
	return 0
