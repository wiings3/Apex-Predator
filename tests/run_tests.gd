extends SceneTree
## Headless acceptance/unit test runner (spec 11).
## Usage: godot --headless --script res://tests/run_tests.gd
## Exit code 0 = all automated checks passed.

const RUN_WORLD := "res://scenes/world/run_world.tscn"
const DT := 1.0 / 60.0

var results: Array = []   # [id, name, ok, detail]
var current: String = ""
var fails: int = 0


func _initialize() -> void:
	_run_all.call_deferred()


# ------------------------------------------------------------------ harness
func check(name: String, ok: bool, detail: String = "") -> void:
	results.append([current, name, ok, detail])
	if not ok:
		fails += 1
	print("%s %-4s %s %s" % ["PASS" if ok else "FAIL", current, name, ("(" + detail + ")") if detail != "" else ""])


func near(a: float, b: float, eps: float = 0.01) -> bool:
	return absf(a - b) <= eps


func world(seed: int = 7, populate: bool = false):
	var w = load(RUN_WORLD).instantiate()
	root.add_child(w)
	w.start_run(seed, populate)
	w.running = false
	w.player_ctrl.scripted = true
	w.player_ctrl.aim_valid = false
	return w


func done(w) -> void:
	w.teardown()
	root.remove_child(w)
	w.free()


func step(w, secs: float) -> void:
	for i in int(round(secs / DT)):
		w.step(DT)


const DEEP_P := Vector2(608, 128)      # river centreline at y=128
const LAND_P := Vector2(300, 128)


func place(a, p: Vector2, facing: float = 0.0) -> void:
	a.global_position = p
	a.facing = facing
	a.velocity = Vector2.ZERO
	a.terrain = TerrainQuery.at(p)


# ------------------------------------------------------------------ tests
func _run_all() -> void:
	t_terrain()
	t_formula()
	t01_lifecycle()
	t02_movement()
	t03_submerge()
	t04_detection()
	t05_fish()
	t06_gazelle()
	t07_grapple_formula()
	t08_zebra()
	t09_roll_release()
	t10_npc_duel()
	t11_player_grabbed()
	t12_ecosystem()
	t13_feeding()
	t14_growth()
	t15_adaptations()
	t16_population()
	t17_boss_from_start()
	t18_boss_victory()
	t19_defeat()
	t20_pause()
	t22_stability()
	t24_edge_cases()
	print("\n==== %d checks, %d failed ====" % [results.size(), fails])
	_write_report()
	quit(1 if fails > 0 else 0)


func _write_report() -> void:
	var f = FileAccess.open("user://test_results.txt", FileAccess.WRITE)
	if f == null:
		return
	for r in results:
		f.store_line("%s\t%s\t%s\t%s" % [r[0], "PASS" if r[2] else "FAIL", r[1], r[3]])
	f.close()


func t_terrain() -> void:
	current = "U01"
	var w = world()
	check("centre x at control points", near(TerrainQuery.center_x(0), 620) and near(TerrainQuery.center_x(512), 736) and near(TerrainQuery.center_x(896), 672))
	check("centre x interpolates", near(TerrainQuery.center_x(64), 614))
	check("deep at centreline", TerrainQuery.at(Vector2(TerrainQuery.center_x(300), 300)) == TerrainQuery.DEEP)
	check("shallow at +86", TerrainQuery.at(Vector2(TerrainQuery.center_x(300) + 86, 300)) == TerrainQuery.SHALLOW)
	check("land at +120", TerrainQuery.at(Vector2(TerrainQuery.center_x(300) + 120, 300)) == TerrainQuery.LAND)
	check("six reed patches", TerrainQuery.reeds.size() == 6)
	done(w)


func t_formula() -> void:
	current = "U02"
	check("grip full stamina", near(CombatResolver.effective_grip(100, 50, 50, false), 100))
	check("grip zero stamina 55%", near(CombatResolver.effective_grip(100, 0, 50, false), 55))
	check("grip on land x0.80", near(CombatResolver.effective_grip(100, 50, 50, true), 80))
	check("resist min multipliers", near(CombatResolver.effective_resistance(100, 0, 10, 0, 10, -1), 100 * 0.5 * 0.65))
	check("resist deep x0.60", near(CombatResolver.effective_resistance(100, 10, 10, 10, 10, TerrainQuery.DEEP), 60))
	check("resist shallow x0.85", near(CombatResolver.effective_resistance(100, 10, 10, 10, 10, TerrainQuery.SHALLOW), 85))


func t01_lifecycle() -> void:
	current = "T01"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var ok = true
	for i in 3:
		main.gen_cfg = WorldGenConfig.quick(120); main.start_run(); main.finish_loading()
		var players = 0
		var bosses = 0
		for a in main.world.animals:
			if a.is_player: players += 1
			if a.is_boss: bosses += 1
		ok = ok and players == 1 and bosses == 1 and main.world.growth.xp == 0 and main.world_holder.get_child_count() == 1
		main.world.growth.add_xp(10)
	check("3 restarts: one map/player/boss, XP reset", ok)
	main.go_menu()
	check("menu frees world", main.world == null)
	root.remove_child(main)
	main.free()


func t02_movement() -> void:
	current = "T02"
	var w = world()
	var p = w.player
	var pc = w.player_ctrl
	place(p, DEEP_P)
	pc.move = Vector2(0, 1)
	step(w, 1.0)
	var water_v = p.velocity.length()
	check("water top speed = 83 (juvenile)", near(water_v, 83.0, 0.5), "%.2f" % water_v)
	place(p, LAND_P)
	step(w, 1.0)
	var land_v = p.velocity.length()
	check("land top speed = 49 and slower than water", near(land_v, 49.0, 0.5) and land_v < water_v, "%.2f" % land_v)
	place(p, DEEP_P)
	pc.move = Vector2(1, 1).normalized()
	step(w, 1.0)
	check("diagonal normalized", near(p.velocity.length(), 83.0, 0.5))
	place(p, DEEP_P)
	pc.move = Vector2(0, 1)
	w.step(DT)
	check("acceleration 400 px/s^2", near(p.velocity.length(), 400.0 * DT, 0.01))
	pc.move = Vector2.ZERO
	place(p, DEEP_P)
	p.velocity = Vector2(0, 83)
	w.step(DT)
	check("deceleration 1.4x", near(p.velocity.length(), 83 - 560.0 * DT, 0.01))
	place(p, DEEP_P, 0.0)
	pc.aim_valid = true
	pc.aim = DEEP_P + Vector2(0, -50)
	w.step(DT)
	check("turn rate 620 deg/s", near(rad_to_deg(absf(p.facing)), 620.0 * DT, 0.05))
	pc.aim_valid = false
	place(p, Vector2(4, 4))
	pc.move = Vector2(-1, -1).normalized()
	step(w, 0.5)
	check("world bounds clamp", p.global_position.x >= p.radius - 0.01 and p.global_position.y >= p.radius - 0.01)
	var cam = w.camera_rect()
	check("camera rect inside world", cam.position.x >= 0 and cam.position.y >= 0)
	done(w)


func t03_submerge() -> void:
	current = "T03"
	var w = world()
	var p = w.player
	place(p, DEEP_P)
	check("submerge in deep", p.request_submerge_toggle() and p.submerged)
	check("surface toggle", p.request_submerge_toggle() and not p.submerged)
	place(p, Vector2(TerrainQuery.center_x(128) + 86, 128))
	check("no submerge in shallow", not p.request_submerge_toggle() and not p.submerged)
	place(p, LAND_P)
	check("no submerge on land", not p.request_submerge_toggle())
	place(p, Vector2(TerrainQuery.center_x(128) + 66, 128))
	p.request_submerge_toggle()
	w.player_ctrl.move = Vector2(1, 0)
	step(w, 0.6)
	check("leaving deep auto-surfaces", not p.submerged and p.terrain != TerrainQuery.DEEP)
	place(p, DEEP_P)
	p.request_submerge_toggle()
	w.player_ctrl.move = Vector2(0, 1)
	step(w, 1.0)
	check("submerged speed 0.8x", near(p.velocity.length(), 83 * 0.8, 0.5), "%.2f" % p.velocity.length())
	w.player_ctrl.move = Vector2.ZERO
	var hp = p.hp
	CombatResolver.apply_damage(p, 5.0, null, &"bite")
	check("no immunity + bite forces surface", p.hp < hp and not p.submerged)
	done(w)


func t04_detection() -> void:
	current = "T04"
	var w = world()
	var p = w.player
	var g = w.spawn_herbivore(&"gazelle", Vector2(TerrainQuery.center_x(300) - 104, 300), 0)
	g.facing = 0.0  # facing the river
	g.awareness = g.profile.awareness   # baseline formula; awareness trait tested in E10
	place(p, Vector2(TerrainQuery.center_x(300) - 40, 300))
	p.velocity = Vector2(5, 0)  # slow approach (<10% max -> 0.8)
	var r_surf = Perception.effective_range(g, p)
	p.submerged = true
	var r_sub = Perception.effective_range(g, p)
	check("surfaced slow range = 105*0.8", near(r_surf, 84.0, 0.1), "%.1f" % r_surf)
	check("submerged range much shorter (x0.22)", near(r_sub, 105 * 0.8 * 0.22, 0.1) and r_sub < r_surf * 0.5, "%.1f" % r_sub)
	p.submerged = false
	p.act = Crocodile.Act.LUNGE
	var r_lunge = Perception.effective_range(g, p)
	p.act = Crocodile.Act.FREE
	check("lunging raises visibility x1.2", near(r_lunge, 105 * 1.2, 0.1))
	g.facing = PI
	p.velocity = Vector2(30, 0)
	check("rear facing modifier 0.75", near(Perception.effective_range(g, p), 105 * 0.75, 0.1))
	check("clamped to 1.3x awareness", Perception.effective_range(g, p) <= 105 * 1.3 + 0.001)
	# no omniscience: far undetected croc does not enter memory
	place(p, g.global_position + Vector2(300, 0))
	Perception.perceive(g)
	check("no detection across map", not Perception.is_remembered(g, p))
	done(w)


func t05_fish() -> void:
	current = "T05"
	var w = world()
	var p = w.player
	place(p, DEEP_P, 0.0)
	var f = w.spawn_fish(DEEP_P + Vector2(14, 0), 0, DEEP_P)
	f.controller.state = FishAI.S.RECOVER
	# aim away: face opposite direction
	p.facing = PI
	p.request_bite(false)
	step(w, 0.12)
	check("miss does no damage", f.alive and near(f.hp, 8.0))
	step(w, 0.5)
	place(f, p.global_position + Vector2(p.snout_offset + 4, 0))
	f.velocity = Vector2.ZERO
	p.facing = 0.0
	p.request_bite(false)
	step(w, 0.12)
	check("accurate bite kills fish (9 dmg > 8 HP)", not f.alive)
	check("no XP for kill", w.growth.xp == 0)
	check("carcass created", w.carcasses.size() == 1)
	step(w, 0.5)
	var cc = w.carcasses[0]
	place(p, cc.global_position + Vector2(-4, 0))
	w.player_ctrl.e_pressed = true
	w.player_ctrl.e_held = true
	step(w, 0.6)
	check("feeding gives 5 XP", w.growth.xp == 5, str(w.growth.xp))
	check("player kill counted, fish consumed", w.player_kills == 1 and w.player_consumed["fish"] == 1)
	done(w)


func t06_gazelle() -> void:
	current = "T06"
	var w = world()
	var p = w.player
	var gp = Vector2(TerrainQuery.center_x(300) - 104, 300)
	var g = w.spawn_herbivore(&"gazelle", gp, 0)
	g.controller.state = HerbivoreAI.S.DRINK
	g.controller.pinned = true
	g.controller.drink_time = 99.0
	g.facing = 0.0
	place(p, gp + Vector2(60, 0), PI)
	p.velocity = Vector2(-50, 0)
	step(w, 0.25)
	check("visible approach provokes flee", g.controller.state == HerbivoreAI.S.FLEE)
	var start = g.global_position
	step(w, 2.0)
	check("fleeing gazelle moves away on land", g.global_position.distance_to(p.global_position) > 60.0 and TerrainQuery.at(g.global_position) == TerrainQuery.LAND)
	done(w)
	# submerged ambush
	w = world()
	p = w.player
	g = w.spawn_herbivore(&"gazelle", gp, 0)
	g.controller.state = HerbivoreAI.S.DRINK
	g.controller.pinned = true
	g.controller.drink_time = 99.0
	g.facing = 0.0
	var start_p = Vector2(TerrainQuery.center_x(300) - 60, 300)
	place(p, start_p, PI)
	p.request_submerge_toggle()
	w.player_ctrl.move = Vector2(-1, 0)
	var detected_at = -1.0
	for i in 60:
		w.player_ctrl.move = Vector2(-0.12, 0)
		w.step(DT)
	check("slow submerged approach undetected", g.controller.state == HerbivoreAI.S.DRINK, "dist %.1f" % p.global_position.distance_to(g.global_position))
	w.player_ctrl.move = Vector2.ZERO
	p.facing = (g.global_position - p.global_position).angle()
	p.request_lunge()
	var bitten = false
	for i in 30:
		if p.act == Crocodile.Act.LUNGE and CombatResolver.bite_query(p) == g and not bitten:
			w.player_ctrl.lmb_pressed = true
			w.player_ctrl.lmb_held = true
			bitten = true
		w.step(DT)
	check("timed lunge + bite lands", g.hp < 25.0 or not g.alive, "hp %.1f" % g.hp)
	check("bite+hold grapples gazelle", p.is_holding() and p.grapple.victim == g)
	w.player_ctrl.lmb_held = false
	done(w)


func t07_grapple_formula() -> void:
	current = "T07"
	var w = world()
	var p = w.player
	var z = w.spawn_herbivore(&"zebra", LAND_P + Vector2(12, 0), 0)
	var g = w.spawn_herbivore(&"gazelle", LAND_P + Vector2(12, 40), 0)
	place(p, Vector2(TerrainQuery.center_x(128) - 70, 128))  # player in water
	# post-bite values: player spent 6 stamina, victim took 9 HP
	p.stamina = p.max_stamina - 6.0
	z.hp -= 9.0
	g.hp -= 9.0
	z.terrain = TerrainQuery.LAND
	g.terrain = TerrainQuery.LAND
	var rz = CombatResolver.ratio_of(p, z)
	var rg = CombatResolver.ratio_of(p, g)
	check("juvenile vs zebra < 0.65", rz < 0.65, "%.3f" % rz)
	check("juvenile vs gazelle >= 0.65", rg >= 0.65, "%.3f" % rg)
	# failure keeps bite damage: real bite on a fresh zebra
	z.hp = z.max_hp
	place(p, LAND_P + Vector2(-8, 0), 0.0)
	place(z, LAND_P + Vector2(12, 0))
	z.controller.state = HerbivoreAI.S.GRAZE
	z.controller.pinned = true
	z.controller.graze_wait = 99.0
	p.request_bite(true)
	step(w, 0.11)
	check("too strong: damage kept, no grapple", z.hp < z.max_hp and not p.is_holding(), "hp %.1f" % z.hp)
	done(w)
	# thresholds 0.65 / 1.20 and 0.50 break timing
	w = world()
	p = w.player
	var f = w.spawn_fish(DEEP_P + Vector2(10, 0), 0, DEEP_P)
	f.controller.state = FishAI.S.RECOVER
	place(p, DEEP_P, 0.0)
	w.grapples.start(p, f)
	var l = p.grapple
	f.resistance = p.grip / 1.20 / (0.5 + 0.5 * f.stamina / f.max_stamina) / (0.65 + 0.35 * f.hp_frac()) * (0.55 + 0.45 * p.stamina / p.max_stamina)
	w.player_ctrl.lmb_held = true
	w.step(DT)
	check("ratio >= 1.20 controlled", l.controlled, "%.3f" % l.ratio)
	f.resistance *= 2.2   # ratio ~0.55 -> contested, no break
	w.step(DT)
	check("0.50-1.20 contested", not l.controlled and l.active, "%.3f" % l.ratio)
	f.resistance *= 1.3   # ratio < 0.50
	step(w, 0.2)
	check("below 0.50 for <0.25 s holds", l.active)
	step(w, 0.1)
	check("below 0.50 for 0.25 s breaks", not l.active)
	done(w)


func t08_zebra() -> void:
	current = "T08"
	var w = world()
	var p = w.player
	w.growth.add_xp(120)  # adult (real milestone code)
	w.growth.pending_picks = 0
	place(p, LAND_P + Vector2(0, 200), 0.0)
	p.terrain = TerrainQuery.LAND
	var z = w.spawn_herbivore(&"zebra", p.snout_pos() + Vector2(10, 0), 0)
	w.grapples.start(p, z)
	w.player_ctrl.lmb_held = true
	var hp0 = p.hp
	var st0 = p.stamina
	step(w, 0.70 + 0.22 + 0.02)
	check("land kick: 9 HP to holder", near(hp0 - p.hp, 9.0, 0.01), "%.2f" % (hp0 - p.hp))
	check("kick drains holder stamina", p.stamina < st0 - 8.0)
	done(w)
	# deep water: no kick, drowning, reduced resistance
	w = world()
	p = w.player
	w.growth.add_xp(120)
	w.growth.pending_picks = 0
	place(p, DEEP_P, 0.0)
	z = w.spawn_herbivore(&"zebra", p.snout_pos() + Vector2(10, 0), 0)
	z.terrain = TerrainQuery.DEEP
	var rd = CombatResolver.ratio_of(p, z)
	z.terrain = TerrainQuery.LAND
	var rl = CombatResolver.ratio_of(p, z)
	check("deep water lowers zebra resistance (x0.60)", near(rl / rd, 0.60, 0.001))
	w.grapples.start(p, z)
	w.player_ctrl.lmb_held = true
	hp0 = p.hp
	var zhp = z.hp
	step(w, 2.5)
	check("no kick in deep water", near(p.hp, hp0))
	check("drowning damages zebra (4 HP/s after 0.75 s)", z.hp < zhp - 5.0 and z.hp > zhp - 9.0, "%.2f" % (zhp - z.hp))
	p.stamina = 0.01
	w.step(DT)
	check("holder exhaustion breaks grapple", not p.is_holding())
	done(w)


func t09_roll_release() -> void:
	current = "T09"
	var w = world()
	var p = w.player
	place(p, DEEP_P, 0.0)
	var f = w.spawn_fish(p.snout_pos() + Vector2(5, 0), 0, DEEP_P)
	f.max_hp = 500.0
	f.hp = 500.0
	f.resistance = 1.0
	w.grapples.start(p, f)
	w.player_ctrl.lmb_held = true
	var st0 = p.stamina
	w.player_ctrl.e_pressed = true
	w.step(DT)
	check("roll costs 20", near(st0 - p.stamina, 20.0, 0.2))
	w.player_ctrl.e_pressed = true
	w.step(DT)
	check("second roll within cooldown blocked", near(st0 - p.stamina, 20.0, 0.3))
	step(w, 0.15)
	check("roll hits once for 1.65x bite", near(500.0 - f.hp, 9.0 * 1.65, 0.01), "%.2f" % (500.0 - f.hp))
	step(w, 1.0)
	var hp1 = f.hp
	w.player_ctrl.e_pressed = true
	w.step(DT)
	w.player_ctrl.lmb_held = false   # release mid-roll
	step(w, 0.3)
	check("release mid-roll: no impact", near(f.hp, hp1))
	check("both recover properly", p.act == Crocodile.Act.FREE and f.grapple == null)
	done(w)


func t10_npc_duel() -> void:
	current = "T10"
	var w = world()
	var p = w.player
	w.growth.add_xp(120)
	w.growth.pending_picks = 0
	var r = w.spawn_croc(w.rival_profile, DEEP_P + Vector2(0, 200), DEEP_P + Vector2(0, 200), -PI / 2)
	place(p, r.global_position + Vector2(0, -36), PI / 2)
	r.facing = -PI / 2
	r.request_lunge(p)
	check("NPC lunge telegraphs first", r.act == Crocodile.Act.LUNGE_TELEGRAPH)
	step(w, 0.15)
	check("telegraph keeps facing locked", near(r.facing, -PI / 2, 0.001))
	# dodge sideways
	place(p, r.global_position + Vector2(60, 0), PI)
	var hp0 = p.hp
	step(w, 0.30 + 0.20 * 0.6 + 0.25)
	check("missed lunge-bite gives >=0.55 s recovery", r.act == Crocodile.Act.BITE_RECOVERY and r.act_duration >= 0.55, "%s %.2f" % [r.action_name(), r.act_duration])
	check("dodge avoids damage", near(p.hp, hp0))
	# flank during recovery
	place(p, r.global_position + Vector2(-r.radius - 9, 0), 0.0)
	check("flank multiplier 1.25 during recovery", near(CombatResolver.vulnerability(p, r), 1.25))
	r.act = Crocodile.Act.FREE
	place(p, r.global_position + Vector2.from_angle(r.facing) * 20.0, r.facing + PI)
	check("frontal protection 0.75", near(CombatResolver.vulnerability(p, r), 0.75))
	# rival can damage player
	place(p, r.global_position + Vector2.from_angle(r.facing) * (r.snout_offset + 6), 0.0)
	r.since_bite_start = 5.0
	r.request_bite(false)
	step(w, 0.25)
	check("rival bite damages player", p.hp < hp0)
	done(w)


func t11_player_grabbed() -> void:
	current = "T11"
	var w = world()
	var p = w.player
	var r = w.spawn_croc(w.rival_profile, DEEP_P, DEEP_P, 0.0)
	r.controller = null
	place(r, DEEP_P, 0.0)
	place(p, r.snout_pos() + Vector2(6, 0), 0.0)
	w.grapples.start(r, p)
	check("player is victim", p.act == Crocodile.Act.GRAPPLE_VICTIM)
	var hs = r.stamina
	w.player_ctrl.lmb_pressed = true
	w.step(DT)
	check("struggle subtracts 14 holder stamina", near(hs - r.stamina, 14.0, 0.5), "%.2f" % (hs - r.stamina))
	var hs2 = r.stamina
	w.player_ctrl.e_pressed = true
	w.step(DT)
	check("shared 0.8 s cooldown", near(hs2 - r.stamina, 0.0, 0.5))
	for i in 10:
		step(w, 0.8)
		w.player_ctrl.lmb_pressed = true
		w.step(DT)
		if not p.is_held():
			break
	check("escape possible, no stuck state", not p.is_held() and p.act != Crocodile.Act.GRAPPLE_VICTIM)
	done(w)


func t12_ecosystem() -> void:
	current = "T12"
	var w = world(2024, true)
	place(w.player, Vector2(1240, 40))
	step(w, 120.0)
	check("NPC kills > 0 in 2-minute seeded run", w.npc_kills > 0, str(w.npc_kills))
	check("NPC meals > 0 in 2-minute seeded run", w.npc_meals > 0, str(w.npc_meals))
	check("player gains no XP while idle", w.growth.xp == 0)
	done(w)


func t13_feeding() -> void:
	current = "T13"
	var w = world()
	var p = w.player
	place(p, DEEP_P, 0.0)
	var f = w.spawn_fish(DEEP_P + Vector2(8, 0), 0, DEEP_P)
	CombatResolver.apply_damage(f, 99, p, &"bite")
	var cc = w.carcasses[0]
	place(p, cc.global_position + Vector2(-5, 0))
	w.player_ctrl.e_pressed = true
	w.player_ctrl.e_held = true
	step(w, 0.3)
	w.player_ctrl.e_held = false
	w.step(DT)
	check("interrupted feeding resets & releases claim", p.feed_progress == 0.0 and cc.claimant == null and w.growth.xp == 0)
	# NPC claims first
	var r = w.spawn_croc(w.rival_profile, cc.global_position + Vector2(8, 8), DEEP_P, 0.0)
	r.controller = null
	check("NPC claim", r.request_feed(cc))
	check("second claimant refused", not p.request_feed(cc))
	r.stop_feed()
	check("claim released on NPC interruption", cc.claimant == null)
	w.player_ctrl.e_pressed = true
	w.player_ctrl.e_held = true
	step(w, 0.6)
	check("completed feed: XP once", w.growth.xp == 5)
	w.player_ctrl.e_held = true
	step(w, 1.0)
	check("no duplicate XP", w.growth.xp == 5)
	w.player_ctrl.e_held = false
	# portioned zebra: holding E continues portion by portion (Ecosystem Spec 8)
	var z = w.spawn_herbivore(&"zebra", DEEP_P + Vector2(0, 60), 0)
	CombatResolver.apply_damage(z, 999, p, &"bite")
	var zc = w.carcasses[w.carcasses.size() - 1]
	check("zebra carcass has 4 portions", zc.portions_total == 4 and zc.portions_left == 4)
	place(p, zc.global_position + Vector2(-6, 0))
	w.step(DT)
	w.player_ctrl.e_pressed = true
	w.player_ctrl.e_held = true
	step(w, 0.325 * 2 + 0.05)
	check("two portions eaten while holding E: 2 x 8 XP", w.growth.xp == 5 + 16, str(w.growth.xp))
	w.player_ctrl.e_held = false
	w.step(DT)
	check("release keeps completed portions, frees claim", zc.portions_left == 2 and zc.claimant == null)
	# decay: first portion at 60 s, then every 15 s; body gone by 120 s
	var f2 = w.spawn_fish(DEEP_P + Vector2(0, 120), 0, DEEP_P)
	CombatResolver.apply_damage(f2, 99, p, &"bite")
	var c2 = w.carcasses[w.carcasses.size() - 1]
	step(w, 59.0)
	check("fish carcass intact before 60 s", w.carcasses.has(c2) and c2.portions_left == 1)
	step(w, 1.5)
	check("uneaten fish portion decays at 60 s", not w.carcasses.has(c2) and c2.portions_decayed == 1)
	check("zebra decays to 0 left with no XP", zc.portions_left <= 1 and w.growth.xp == 21)
	step(w, 61.0)
	check("all bodies removed by 120 s", w.carcasses.is_empty())
	done(w)


func t14_growth() -> void:
	current = "T14"
	var w = world()
	var p = w.player
	p.hp = 30.0
	p.stamina = 50.0
	w.growth.add_xp(45)
	check("subadult at 45 XP", w.growth.stage().stage_name == "SUBADULT")
	check("subadult stats", near(p.max_hp, 80) and near(p.grip, 60) and near(p.radius, 7) and near(p.bite_damage, 17))
	check("deficit preserved (30+35)", near(p.hp, 65.0) and near(p.stamina, 70.0))
	check("sprite texture swapped", p.sprite.texture == w.player_textures[1])
	w.growth.add_xp(75)
	check("adult at 120", w.growth.stage().stage_name == "ADULT" and near(p.max_hp, 135))
	w.growth.add_xp(90)
	check("apex at 210", w.growth.stage().stage_name == "APEX" and near(p.radius, 13) and w.growth.is_max_stage())
	var r0 = p.radius
	w.growth.add_xp(500)
	check("no further growth after apex; radius never shrinks", near(p.radius, r0) and w.growth.xp == 710)
	done(w)


func t15_adaptations() -> void:
	current = "T15"
	var w = world(99)
	var g = w.growth
	g.add_xp(70)   # crosses 25 and 65 in one meal
	check("two milestones queued from one meal", g.pending_picks == 2)
	var seen = {}
	var ok = true
	var picks = 0
	while g.pending_picks > 0:
		var offer = w.adaptations.roll_offer(3)
		var ids = {}
		for a in offer:
			ids[a.id] = true
			if w.adaptations.has(a.id): ok = false
		if ids.size() != 3: ok = false
		g.resolve_pick(offer[0])
		picks += 1
	check("distinct, unselected offers; one pick per milestone", ok and picks == 2 and w.adaptations.selected.size() == 2)
	g.add_xp(200)
	check("remaining milestones queued (105,155,210)", g.pending_picks == 3)
	while g.pending_picks > 0:
		var offer = w.adaptations.roll_offer(3)
		check("offer has 3 at pick %d" % (w.adaptations.selected.size() + 1), offer.size() == 3)
		g.resolve_pick(offer[0])
	check("5 picks total, no repeats", w.adaptations.selected.size() == 5)
	check("no more picks after 210", (func(): g.add_xp(100); return g.pending_picks == 0).call())
	done(w)
	# exact effects
	w = world()
	var pool = {}
	for a in w.adaptation_pool:
		pool[a.id] = a
	g = w.growth
	g.add_xp(45)
	g.pending_picks = 1
	g.resolve_pick(pool[&"iron_grip"])
	check("Iron Grip: subadult 60 -> 81", near(w.player.grip, 81.0))
	g.pending_picks = 1
	g.resolve_pick(pool[&"river_born"])
	check("River Born: water 88*1.18, land 51*0.9", near(w.player.water_speed, 88 * 1.18) and near(w.player.land_speed, 51 * 0.9))
	g.pending_picks = 1
	g.resolve_pick(pool[&"plated_scales"])
	check("Plated+River sum: water 88*(1+0.18-0.08)", near(w.player.water_speed, 88 * 1.10))
	var hp0 = w.player.hp
	CombatResolver.apply_damage(w.player, 10.0, null, &"bite")
	check("Plated Scales x0.80 bite damage", near(hp0 - w.player.hp, 8.0))
	g.pending_picks = 1
	g.resolve_pick(pool[&"explosive_lunge"])
	check("Explosive Lunge cost 22", near(w.player.lunge_cost(), 22.0))
	g.pending_picks = 1
	g.resolve_pick(pool[&"second_wind"])
	check("Second Wind regen 16*1.45, delay 0.30", near(w.player.stamina_regen, 16 * 1.45) and near(w.player.regen_delay, 0.30))
	done(w)


func t16_population() -> void:
	current = "T16"
	var w = world(5, true)
	place(w.player, Vector2(620, 100))
	var killed = 0
	var dead_ids = []
	for a in w.animals.duplicate():
		if a.is_fish() and killed < 12:
			dead_ids.append(a.entity_id)
			CombatResolver.apply_damage(a, 99, null, &"test")
			killed += 1
	var max_id = w.next_id
	step(w, 90.0)
	var new_fish = []
	var at_gate = true
	for e in w.telemetry.events:
		if e["kind"] == "spawn" and e.has("gate"):
			new_fish.append(e["id"])
	for id in new_fish:
		if id < max_id or dead_ids.has(id): at_gate = false
	check("immigrants arrive through gates with new IDs (no resurrection)", new_fish.size() >= 1 and at_gate, "arrivals %d" % new_fish.size())
	check("counts bounded by caps", w.living_count(&"fish") <= 42 and w.animals.size() <= 82)
	done(w)


func t17_boss_from_start() -> void:
	current = "T17"
	var w = world(11, true)
	var b = w.boss
	check("boss exists at home from start", b != null and b.global_position.distance_to(w.cfg.boss_home) < 1.0)
	check("boss fixed stats", near(b.max_hp, 245) and near(b.grip, 165) and near(b.radius, 15))
	place(w.player, b.global_position + Vector2.from_angle(b.facing + PI) * 22.0, b.facing)
	w.player.facing = (b.global_position - w.player.global_position).angle()
	var hp0 = b.hp
	w.player.request_bite(false)
	step(w, 0.12)
	check("juvenile can damage boss", b.hp < hp0)
	done(w)


func t18_boss_victory() -> void:
	current = "T18"
	var w = world(12, true)
	var b = w.boss
	var fired = [false]
	w.boss_died.connect(func(): fired[0] = true)
	var r = null
	for a in w.animals:
		if a.is_croc() and not a.is_player and not a.is_boss:
			r = a
			break
	b.hp = 5.0
	CombatResolver.apply_damage(b, 50.0, r, &"bite")
	check("NPC damage cannot kill boss", b.alive and b.hp >= 1.0)
	place(w.player, b.global_position + Vector2(-30, 0), 0.0)
	b.controller = null
	b.act = Crocodile.Act.FREE
	w.player.facing = (b.global_position - w.player.global_position).angle()
	place(w.player, b.global_position - Vector2.from_angle(w.player.facing) * 20.0, w.player.facing)
	w.player.request_bite(false)
	step(w, 0.12)
	check("player bite kills boss -> victory", fired[0] and w.frozen)
	var t = w.sim_time
	step(w, 1.0)
	check("world frozen after victory", near(w.sim_time, t))
	done(w)


func t19_defeat() -> void:
	current = "T19"
	var w = world(13, true)
	var fired = [false]
	w.player_died.connect(func(): fired[0] = true)
	var r = null
	for a in w.animals:
		if a.is_croc() and not a.is_player and not a.is_boss:
			r = a
			break
	CombatResolver.apply_damage(w.player, 999.0, r, &"bite")
	w.step(DT)
	check("defeat signalled", fired[0] and w.frozen)
	check("death cause = attacker species", w.death_cause == "Rival crocodile", w.death_cause)
	done(w)


func t20_pause() -> void:
	current = "T20"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.gen_cfg = WorldGenConfig.quick(120); main.start_run(); main.finish_loading()
	main._pause()
	check("pause sets tree paused + PAUSED", paused and main.state == main.RunState.PAUSED)
	check("world holder is pausable", main.world_holder.process_mode == Node.PROCESS_MODE_PAUSABLE)
	main._resume()
	check("resume unpauses", not paused and main.state == main.RunState.RUNNING)
	main.world.growth.add_xp(25)
	check("picker pauses world", paused and main.state == main.RunState.ADAPTATION_PICK and main.picker.visible)
	main._on_picked(main.picker.offer[0])
	check("pick resumes", not paused and main.state == main.RunState.RUNNING)
	main.go_menu()
	root.remove_child(main)
	main.free()


func t22_stability() -> void:
	current = "T22"
	for seed in [31, 32]:
		var w = world(seed, true)
		place(w.player, Vector2(1240, 40))
		var t0 = Time.get_ticks_msec()
		step(w, 300.0)
		var ms = Time.get_ticks_msec() - t0
		var orphan = 0
		for l in w.grapples.links:
			if not l.holder.alive or not l.victim.alive: orphan += 1
		var stuck = 0
		for a in w.animals:
			if a.is_held() and (a.grapple == null or not a.grapple.active): stuck += 1
			if a is Crocodile and a.act == Crocodile.Act.GRAPPLE_VICTIM and a.grapple == null: stuck += 1
		check("seed %d: 5 min sim, no orphan grapples/stuck victims" % seed, orphan == 0 and stuck == 0)
		check("seed %d: population bounded (<=80 NPC) carcasses < 60" % seed, w.animals.size() <= 81 and w.carcasses.size() < 60, "%d animals %d carcasses" % [w.animals.size(), w.carcasses.size()])
		check("seed %d: sim speed (%.1f ms per sim-second, headless)" % [seed, ms / 300.0], ms / 300.0 < 1000.0 / 1.0)
		done(w)


func t24_edge_cases() -> void:
	current = "T24"
	var w = world()
	var p = w.player
	w.growth.add_xp(120)
	w.growth.pending_picks = 0
	place(p, DEEP_P, 0.0)
	var f = w.spawn_fish(p.snout_pos() + Vector2(8, 0), 0, DEEP_P)
	f.max_hp = 100.0
	f.hp = 100.0
	w.grapples.start(p, f)
	w.player_ctrl.lmb_held = true
	w.player_ctrl.e_pressed = true
	w.step(DT)
	CombatResolver.apply_damage(f, 999, p, &"bite")   # victim dies mid-roll
	var nc = w.carcasses.size()
	step(w, 0.3)
	check("victim death mid-roll: one carcass, grapple cleared", nc == 1 and w.carcasses.size() == 1 and p.grapple == null and w.grapples.links.is_empty())
	CombatResolver.apply_damage(f, 999, p, &"bite")
	check("dead target takes no more damage/no 2nd carcass", w.carcasses.size() == 1)
	done(w)
	# holder dies mid-roll frees victim
	w = world()
	p = w.player
	var r = w.spawn_croc(w.rival_profile, DEEP_P, DEEP_P, 0.0)
	r.controller = null
	place(r, DEEP_P, 0.0)
	place(p, r.snout_pos() + Vector2(6, 0), 0.0)
	w.grapples.start(r, p)
	r.request_roll()
	CombatResolver.apply_damage(r, 999, p, &"bite")
	step(w, 0.2)
	check("holder death frees victim", not p.is_held() and p.act != Crocodile.Act.GRAPPLE_VICTIM)
	done(w)
	# simultaneous death: defeat beats victory
	w = world(14, true)
	var res = []
	w.player_died.connect(func(): res.append("defeat"))
	w.boss_died.connect(func(): res.append("victory"))
	w.boss.hp = 1.0
	CombatResolver.apply_damage(w.boss, 5.0, w.player, &"bite")
	CombatResolver.apply_damage(w.player, 999.0, w.boss, &"bite")
	w.step(DT)
	check("same-tick death: defeat wins", res == ["defeat"], str(res))
	done(w)
	# two attackers same target: single death / carcass
	w = world()
	var fish = w.spawn_fish(DEEP_P, 0, DEEP_P)
	var deaths = [0]
	fish.died.connect(func(_x): deaths[0] += 1)
	CombatResolver.apply_damage(fish, 99, w.player, &"bite")
	CombatResolver.apply_damage(fish, 99, null, &"bite")
	check("simultaneous attacks: one death signal, one carcass", deaths[0] == 1 and w.carcasses.size() == 1)
	done(w)
