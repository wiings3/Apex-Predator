extends SceneTree
## Living-ecosystem acceptance tests E01-E24 (Ecosystem Spec 14). Real run world,
## real 60 Hz ticks, fixed seeds. E25 (readability) is checked from screenshots and
## E26 by tests/soak.gd. Usage: godot --headless --script res://tests/eco_tests.gd

const RUN_WORLD := "res://scenes/world/run_world.tscn"
const DT := 1.0 / 60.0
var results: Array = []
var current: String = ""
var fails: int = 0


func _initialize() -> void:
	_run_all.call_deferred()


func check(name: String, ok: bool, detail: String = "") -> void:
	results.append([current, name, ok, detail])
	if not ok:
		fails += 1
	print("%s %-4s %s %s" % ["PASS" if ok else "FAIL", current, name, ("(" + detail + ")") if detail != "" else ""])


func world(seed: int = 7, populate: bool = false, observer: bool = false):
	var w = load(RUN_WORLD).instantiate()
	root.add_child(w)
	w.start_run(seed, populate, observer)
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


func bank(y: float, side: int, inland: float) -> Vector2:
	return Vector2(TerrainQuery.center_x(y) + side * (98.0 + inland), y)


func calm(a) -> void:
	a.hunger = 0.0
	a.thirst = 0.0
	a.fatigue = 0.0
	a.fear = 0.0


func _run_all() -> void:
	e01_observer()
	e02_e03_idle()
	e04_thirst()
	e05_e10_risk_and_traits()
	e06_memory()
	e07_no_omniscience()
	e08_resources()
	e09_groups()
	e11_drink_slots()
	e12_hunt()
	e13_duel_e14_injury()
	e15_e16_carcass()
	e17_growth()
	e18_territory()
	e19_e20_migration()
	e22_determinism()
	e23_pause_restart()
	e24_boss()
	print("\n==== %d checks, %d failed ====" % [results.size(), fails])
	var f = FileAccess.open("user://eco_test_results.txt", FileAccess.WRITE)
	if f:
		for r in results:
			f.store_line("%s\t%s\t%s\t%s" % [r[0], "PASS" if r[2] else "FAIL", r[1], r[3]])
		f.close()
	quit(1 if fails > 0 else 0)


# --------------------------------------------------------------------------------
func e01_observer() -> void:
	current = "E01"
	var w = world(7, true, true)
	check("observer mode: player not a participant", not w.animals.has(w.player))
	check("habitat validates (no anchor errors)", w.habitat.validation_errors.is_empty(), str(w.habitat.validation_errors))
	var inv = []
	for i in 120:
		step(w, 5.0)
		var b = EcoInvariants.check(w)
		if not b.is_empty() and inv.size() < 3:
			inv.append(b)
	var t = w.telemetry
	check("10 sim minutes ran", w.sim_time >= 599.0, "%.0f" % w.sim_time)
	check("fish forage at patches", t.get_count("forage_seconds_fish") > 0)
	check("herbivores graze", t.get_count("forage_seconds_gazelle") + t.get_count("forage_seconds_zebra") > 0)
	check("herbivores drink", t.get_count("ev_drink_completed") > 0, str(t.get_count("ev_drink_completed")))
	check("animals rest", t.get_count("rest_seconds_gazelle") + t.get_count("rest_seconds_zebra") + t.get_count("rest_seconds_fish") > 0)
	check("prey flee / alarms", t.get_count("ev_alarm") > 0 and t.get_count("escapes") + t.get_count("ev_alarm") > 0)
	check("crocs start real hunts", t.get_count("ev_hunt_started") > 0)
	check("NPC kills and consumes prey", w.npc_kills > 0 and w.npc_meals > 0, "kills %d portions %d" % [w.npc_kills, w.npc_meals])
	check("no invariant failures", inv.is_empty(), str(inv))
	# E21 conservation over the same run
	current = "E21"
	var ok = true
	for l in w.carcass_ledgers:
		if l[0] != l[1] + l[2] + l[3]: ok = false
	for cc in w.carcasses:
		if not cc.ledger_ok(): ok = false
	check("every corpse ledger balances (created = eaten + decayed + remaining)", ok)
	var spawned = 0
	var killed = 0
	var departed = 0
	for sp in ["fish", "gazelle", "zebra", "croc"]:
		departed += int(w.migration.emigrated[sp])
	var initial = 28 + 14 + 8 + 3 + 1
	var immig = 0
	for sp in w.migration.immigrated.keys():
		immig += int(w.migration.immigrated[sp])
	for k in w.deaths_by_cause.keys():
		killed += int(w.deaths_by_cause[k])
	var living = w.animals.size()
	check("population reconciles: initial + immigration - deaths - emigration", living == initial + immig - killed - departed, "%d vs %d+%d-%d-%d" % [living, initial, immig, killed, departed])
	done(w)


func e02_e03_idle() -> void:
	current = "E02"
	var w = world(8, true)
	w.player.global_position = Vector2(1240, 40)
	var p0 = w.player.global_position
	step(w, 300.0)
	check("events happen off camera while player idles", w.npc_kills > 0 or w.telemetry.get_count("ev_hunt_started") > 0)
	check("idle player gets no free XP", w.growth.xp == 0)
	check("idle player stays put", w.player.global_position.distance_to(p0) < 2.0)
	done(w)
	current = "E03"
	w = world(9)
	var r = w.spawn_croc(w.rival_profile, Vector2(608, 200), Vector2(608, 200), -PI / 2)
	r.hunger = 90.0
	w.player.global_position = Vector2(608, 160)
	var hp0 = w.player.hp
	for i in 60 * 20:
		w.step(DT)
		if w.player.hp < hp0 or w.player_dead:
			break
	check("hungry rival detects and harms an idle player normally", w.player.hp < hp0 or w.player_dead, "hp %.1f" % w.player.hp)
	done(w)


func e04_thirst() -> void:
	current = "E04"
	var w = world(10)
	var g1 = w.spawn_herbivore(&"gazelle", bank(330, -1, 60), 0)
	var g2 = w.spawn_herbivore(&"gazelle", bank(330, -1, 70), 0)
	calm(g1)
	calm(g2)
	g1.thirst = 90.0
	g2.thirst = 10.0
	var drank2 = false
	var min1 = 100.0
	for i in 60 * 45:
		w.step(DT)
		g1.hunger = 0.0
		g2.hunger = 0.0
		g2.thirst = minf(g2.thirst, 10.0)  # control stays below every water threshold
		if g2.controller.state == HerbivoreAI.S.DRINK:
			drank2 = true
		min1 = minf(min1, g1.thirst)
	check("high-thirst gazelle reaches real water and drinks", w.telemetry.get_count("ev_drink_started") >= 1 and min1 <= 20.0, "min thirst %.1f" % min1)
	check("low-thirst control has no forced visit", not drank2)
	check("drinking reduction comes from actual drinking seconds", w.telemetry.get_count("drink_seconds_gazelle") >= 3)
	done(w)


func e05_e10_risk_and_traits() -> void:
	current = "E05"
	var w = world(11)
	var g = w.spawn_herbivore(&"gazelle", bank(300, -1, 40), 0)
	calm(g)
	g.thirst = 70.0
	var hab = w.habitat
	var drinks = hab.drinks.filter(func(s): return s.side == -1)
	drinks.sort_custom(func(a, b): return a.pos.distance_to(g.global_position) < b.pos.distance_to(g.global_position))
	for s in drinks:
		g.known_sites[s.id] = {"t": 0.0, "frac": -1.0, "free": 3}
	g.controller._decide()
	var near_site = drinks[0]
	check("without memory: nearest access chosen", g.controller.brain.target == near_site)
	# witnessed kill at the nearest access
	EcoMemory.add_threat(g, null, near_site.pos, 1.0, 70.0, &"kill_site")
	g.controller.brain.since_switch = 99.0
	g.controller._decide()
	check("after witnessed kill: safer reachable alternative chosen", g.controller.brain.target != near_site and g.controller.brain.intent == &"water")
	var g_far = w.spawn_herbivore(&"gazelle", bank(300, -1, 45), 0)
	g_far.threat_mem.clear()
	check("uninformed animal has no danger memory of it", EcoMemory.risk_at(g_far, near_site.pos) == 0.0)
	done(w)
	current = "E10"
	w = world(12)
	var bold = w.spawn_herbivore(&"gazelle", bank(300, -1, 40), 0)
	var timid = w.spawn_herbivore(&"gazelle", bank(300, -1, 40) + Vector2(0, 2), 0)
	drinks = w.habitat.drinks.filter(func(s): return s.side == -1)
	drinks.sort_custom(func(a, b): return a.pos.distance_to(bold.global_position) < b.pos.distance_to(bold.global_position))
	for a in [bold, timid]:
		calm(a)
		a.thirst = 70.0
		a.threat_mem.clear()
		for s in drinks:
			a.known_sites[s.id] = {"t": 0.0, "frac": -1.0, "free": 3}
		EcoMemory.add_threat(a, null, drinks[0].pos, 0.30, 70.0, &"kill_site")
	bold.traits["bold"] = 1.2
	timid.traits["bold"] = 0.8
	bold.controller._decide()
	timid.controller._decide()
	var sb = 0.0
	var st = 0.0
	for c in bold.controller.brain.candidates:
		if c["target"] == drinks[0]: sb = c["score"]
	for c in timid.controller.brain.candidates:
		if c["target"] == drinks[0]: st = c["score"]
	check("bolder individual scores the riskier site higher", sb > st + 1.0, "%.1f vs %.1f" % [sb, st])
	# direct threat still overrides for both
	var r = w.spawn_croc(w.rival_profile, Vector2(TerrainQuery.center_x(300) - 96, 300), Vector2(560, 300), PI)
	r.controller = null
	r.velocity = Vector2(40, 0)
	w.spatial.rebuild(w.animals)
	bold.controller.think()
	timid.controller.think()
	check("direct lethal threat overrides traits (both flee)", bold.controller.state == HerbivoreAI.S.FLEE and timid.controller.state == HerbivoreAI.S.FLEE)
	done(w)


func e06_memory() -> void:
	current = "E06"
	var w = world(13)
	var g = w.spawn_herbivore(&"gazelle", bank(300, -1, 40), 0)
	EcoMemory.add_threat(g, null, g.global_position, 1.0, 35.0, &"direct")
	var rec = g.threat_mem[0]
	step(w, 17.5)
	check("direct threat confidence decays linearly (0.5 at 17.5 s)", absf(EcoMemory.conf(rec, w.sim_time) - 0.5) < 0.01, "%.3f" % EcoMemory.conf(rec, w.sim_time))
	EcoMemory.add_threat(g, null, g.global_position + Vector2(200, 0), 0.65, 20.0, &"alarm")
	step(w, 18.0)
	EcoMemory.purge(g)
	check("expired direct record purged at 35 s", g.threat_mem.size() == 1 and g.threat_mem[0]["kind"] == &"alarm")
	step(w, 3.0)
	EcoMemory.purge(g)
	check("alarm record expires at 20 s", g.threat_mem.is_empty())
	check("formerly avoided site is usable again (risk 0)", EcoMemory.risk_at(g, g.global_position) == 0.0)
	done(w)


func e07_no_omniscience() -> void:
	current = "E07"
	var w = world(14)
	var r = w.spawn_croc(w.rival_profile, Vector2(608, 300), Vector2(608, 300), PI / 2)
	r.hunger = 90.0
	var f = w.spawn_fish(Vector2(608, 345), 3, Vector2(608, 345))
	f.controller.pinned = true
	var hunting = false
	for i in 60 * 3:
		w.step(DT)
		if r.controller.brain.intent == &"hunt" and r.controller.target == f:
			hunting = true
			break
	check("rival starts a hunt on a detected fish", hunting)
	var last = r.controller.target_pos
	f.global_position = Vector2(TerrainQuery.center_x(800), 800)   # far outside perception
	var tracked = false
	var abandoned = false
	for i in 60 * 6:
		w.step(DT)
		if r.controller.target == f and r.controller.target_pos.distance_to(f.global_position) < 50.0:
			tracked = true
		if r.controller.target != f:
			abandoned = true
			break
	check("pursuer never reads the unseen live position", not tracked)
	check("goes to last-known position, searches, then abandons", abandoned and w.telemetry.get_count("ev_hunt_failed") >= 1)
	done(w)


func e08_resources() -> void:
	current = "E08"
	var w = world(15)
	var hab = w.habitat
	var s = hab.grass[0]
	s.stock = 12.0
	var gs = []
	for i in 3:
		var g = w.spawn_herbivore(&"gazelle", s.pos + Vector2(i * 6 - 6, 0), 0)
		calm(g)
		g.hunger = 95.0
		g.known_sites.clear()
		g.known_sites[s.id] = {"t": 0.0, "frac": 0.12, "free": -1}
		for o in hab.grass:
			if o != s and o.side == s.side and o.pos.distance_to(s.pos) < 260.0:
				g.known_sites[o.id] = {"t": 0.0, "frac": -1.0, "free": -1}
		gs.append(g)
	var min_stock = 99.0
	var taken0 = s.consumed_total
	for i in 60 * 12:
		w.step(DT)
		min_stock = minf(min_stock, s.stock)
	check("patch never overdrawn", min_stock >= 0.0)
	check("consumption bounded by stock + regrowth", s.consumed_total - taken0 <= 12.0 + 0.4 * 12.0 + 0.01, "%.2f" % (s.consumed_total - taken0))
	var moved_on = 0
	for g in gs:
		if g.controller.brain.target != s:
			moved_on += 1
	check("grazers seek alternatives once depleted", moved_on >= 1, str(moved_on))
	for g in gs:
		CombatResolver.apply_damage(g, 999, null, &"test")
	s.stock = 0.0
	step(w, 10.0)
	check("abandoned patch regrows at 0.4/s", absf(s.stock - 4.0) < 0.5, "%.2f" % s.stock)
	done(w)


func e09_groups() -> void:
	current = "E09"
	var w = world(16)
	var herd = []
	for i in 6:
		herd.append(w.spawn_herbivore(&"gazelle", bank(300, -1, 120) + Vector2(i * 7 - 20, (i % 2) * 8), 0))
	var g: SocialGroup = herd[0].group
	for a in herd:
		calm(a)
	check("herd shares one group", herd.all(func(a): return a.group == g))
	var leader = g.leader
	CombatResolver.apply_damage(leader, 999, null, &"test")
	step(w, 1.1)
	check("leader death elects a replacement, group persists", w.groups.has(g.id) and g.leader != null and g.leader != leader and g.leader.alive)
	var r = w.spawn_croc(w.rival_profile, g.center + Vector2(40, 0), g.center, PI)
	r.controller = null
	r.velocity = Vector2(30, 0)
	step(w, 0.5)
	var fled = 0
	for a in herd:
		if a.alive and a.controller.state == HerbivoreAI.S.FLEE: fled += 1
	check("group disperses on a real threat", fled >= 3, str(fled))
	r.global_position = Vector2(TerrainQuery.center_x(800), 800)
	for a in herd:
		a.memory.clear()
	step(w, 40.0)
	var c = g.compute_center()
	var near = 0
	for a in herd:
		if a.alive and a.global_position.distance_to(c) < 70.0: near += 1
	var dd = []
	for a in herd:
		if a.alive: dd.append("%d:%s/%s" % [int(a.global_position.distance_to(c)), a.controller.state_name(), a.controller.intent_name()])
	check("members regain cohesion later", near >= 4, str(dd))
	done(w)


func e11_drink_slots() -> void:
	current = "E11"
	var w = world(17)
	var s = w.habitat.drinks[2]
	var gs = []
	for i in 5:
		var g = w.spawn_herbivore(&"gazelle", s.pos + Vector2(s.side * (40 + i * 6), i * 4), 0)
		gs.append(g)
	var got = 0
	for g in gs:
		if w.habitat.reserve_slot(s, g) >= 0: got += 1
	check("at most 3 reservations per access", got == 3 and s.free_slots() == 0)
	CombatResolver.apply_damage(gs[0], 999, null, &"test")
	check("dead drinker releases its slot", s.free_slots() == 1)
	w.habitat.release_slots(gs[1])
	check("released reservation frees a slot", s.free_slots() == 2)
	# partial thirst reduction persists after an interruption
	var g = gs[3]
	calm(g)
	g.thirst = 80.0
	g.controller.state = HerbivoreAI.S.DRINK
	g.controller.pinned = true
	step(w, 2.05)
	var mid = g.thirst
	g.controller.pinned = false
	g.controller.state = HerbivoreAI.S.FLEE
	step(w, 1.0)
	check("partial thirst reduction persists after interruption", mid < 80.0 - 20.0 and g.thirst <= mid + 1.0, "%.1f -> %.1f" % [mid, g.thirst])
	done(w)


func e12_hunt() -> void:
	current = "E12"
	var w = world(22)
	var r = w.spawn_croc(w.rival_profile, Vector2(608, 300), Vector2(608, 300), PI / 2)
	r.hunger = 90.0
	var xp0 = r.npc_xp
	var f = w.spawn_fish(Vector2(608, 340), 3, Vector2(608, 340))
	var saw_tel = false
	var saw_feed = false
	var xp_before_feed = -1
	for i in 60 * 30:
		w.step(DT)
		if r.act == Crocodile.Act.LUNGE_TELEGRAPH: saw_tel = true
		if r.act == Crocodile.Act.FEEDING and not saw_feed:
			saw_feed = true
			xp_before_feed = r.npc_xp
		if saw_feed and r.act == Crocodile.Act.FREE:
			break
	check("rival kills via shared bite geometry", not f.alive and w.npc_kills >= 1)
	check("rival uses the readable telegraph or a direct bite", saw_tel or w.telemetry.get_count("ev_attack_hit") >= 1)
	check("kill alone grants no XP; feeding action does", xp_before_feed == xp0 and r.npc_xp == xp0 + 5, "%d -> %d" % [xp0, r.npc_xp])
	check("hunger relieved by the portion", r.hunger < 90.0)
	done(w)
	# failed hunt grants nothing
	w = world(19)
	r = w.spawn_croc(w.rival_profile, Vector2(608, 300), Vector2(608, 300), PI / 2)
	r.hunger = 90.0
	xp0 = r.npc_xp
	var hp0 = r.hp
	f = w.spawn_fish(Vector2(608, 360), 3, Vector2(608, 360))
	step(w, 0.6)
	f.global_position = Vector2(TerrainQuery.center_x(800), 800)
	step(w, 8.0)
	check("failed hunt: no food, XP or healing", r.npc_xp == xp0 and r.hp <= hp0 and w.carcasses.is_empty())
	done(w)


func e13_duel_e14_injury() -> void:
	current = "E13"
	var w = world(20)
	var a = w.spawn_croc(w.rival_profile, Vector2(608, 300), Vector2(608, 300), PI / 2)
	var b = w.spawn_croc(w.rival_profile, Vector2(600, 345), Vector2(600, 520), -PI / 2, false)
	b.controller.has_claim = false
	calm(a)
	calm(b)
	var hp_a = a.hp
	var hp_b = b.hp
	var outcome = ""
	for i in 60 * 40:
		w.step(DT)
		a.hunger = 0.0
		b.hunger = 0.0
		if not a.alive or not b.alive:
			outcome = "kill"
			break
	var damaged = a.hp < hp_a or b.hp < hp_b or outcome == "kill"
	check("territorial contest happens between ordinary rivals", w.telemetry.get_count("ev_contest") >= 1)
	check("contest uses real duel damage", damaged, "a %.0f b %.0f" % [a.hp, b.hp])
	check("ends by retreat, disengage or kill (no stuck fight)", outcome == "kill" or a.controller.state != CrocodileAI.S.DUEL or b.controller.state != CrocodileAI.S.DUEL)
	current = "E14"
	var loser = a if a.hp_frac() < b.hp_frac() else b
	if loser.alive:
		var id = loser.entity_id
		var hp = loser.hp
		loser.hunger = 0.0
		step(w, 30.0)
		check("injured rival persists as the same entity", loser.alive and loser.entity_id == id)
		check("HP does not heal without food", loser.hp <= hp + 0.001, "%.1f -> %.1f" % [hp, loser.hp])
	else:
		check("injured rival persists as the same entity (killed instead; carcass exists)", w.carcasses.size() >= 1)
	done(w)


func e15_e16_carcass() -> void:
	current = "E15"
	var w = world(21)
	var z = w.spawn_herbivore(&"zebra", Vector2(608, 300), 0)
	CombatResolver.apply_damage(z, 999, null, &"test")
	var cc = w.carcasses[0]
	var a = w.spawn_croc(w.rival_profile, cc.global_position + Vector2(-12, 0), Vector2(608, 300), 0.0)
	var b = w.spawn_croc(w.rival_profile, cc.global_position + Vector2(12, 0), Vector2(608, 300), PI)
	a.controller = null
	b.controller = null
	a.hunger = 100.0
	b.hunger = 100.0
	var xa = a.npc_xp
	var xb = b.npc_xp
	check("first eater claims", a.request_feed(cc))
	check("claim blocks simultaneous double consumption", not b.request_feed(cc))
	step(w, 0.4)
	a.stop_feed()
	check("A ate one portion, interruption keeps it", cc.portions_left == 3 and a.npc_xp == xa + 8)
	check("another eater gets the remaining food", b.request_feed(cc))
	step(w, 1.5)
	check("ledger balances exactly; total XP equals the body", cc.ledger_ok() and (a.npc_xp - xa) + (b.npc_xp - xb) == 32 and cc.portions_left == 0, "a+%d b+%d" % [a.npc_xp - xa, b.npc_xp - xb])
	done(w)
	current = "E16"
	w = world(22)
	z = w.spawn_herbivore(&"zebra", Vector2(608, 300), 0)
	CombatResolver.apply_damage(z, 999, null, &"test")
	cc = w.carcasses[0]
	var xp_before = w.npc_meals
	step(w, 60.05)
	check("first uneaten portion decays at 60 s", cc.portions_decayed == 1 and cc.portions_left == 3)
	step(w, 15.0)
	check("next portion at 75 s", cc.portions_decayed == 2)
	a = w.spawn_croc(w.rival_profile, cc.global_position + Vector2(-12, 0), Vector2(608, 300), 0.0)
	a.controller = null
	a.hunger = 100.0
	step(w, 14.8)   # age ~89.85: 2 left, next decay due at 90 s
	check("decay grants nothing", w.npc_meals == xp_before)
	a.request_feed(cc)
	step(w, 0.25)
	check("active portion protected while legitimately feeding (only the spare decays)", cc.portions_decayed == 3 and cc.portions_left == 1 and cc.active_portion)
	step(w, 0.2)
	check("protected portion is eaten, then the body is removed", cc.portions_eaten == 1 and cc.portions_left == 0 and not w.carcasses.has(cc) and cc.ledger_ok())
	done(w)


func e17_growth() -> void:
	current = "E17"
	var w = world(23)
	var r = w.spawn_croc(w.rival_profile, Vector2(608, 300), Vector2(608, 300), 0.0, false, 0, 40)
	r.controller = null
	check("juvenile NPC stats from table", is_equal_approx(r.max_hp, 45.0) and is_equal_approx(r.radius, 5.0) and r.npc_stage == 0)
	r.hp = 30.0
	var pxp = w.growth.xp
	var f = w.spawn_fish(r.snout_pos() + Vector2(4, 0), 0, Vector2(608, 300))
	CombatResolver.apply_damage(f, 99, null, &"test")
	r.request_feed(w.carcasses[0])
	step(w, 0.6)
	check("crossed 45 XP from a real meal -> subadult", r.npc_stage == 1 and r.npc_xp == 45, "stage %d xp %d" % [r.npc_stage, r.npc_xp])
	check("max stats, radius, snout match the subadult row", is_equal_approx(r.max_hp, 72.0) and is_equal_approx(r.radius, 7.0) and is_equal_approx(r.snout_offset, 10.0) and is_equal_approx(r.grip, 48.0))
	check("HP deficit preserved (30+3 heal, +27 max)", absf(r.hp - (72.0 - (45.0 - 33.0))) < 0.01, "%.2f" % r.hp)
	check("sprite swapped with size", r.sprite.texture == w.NPC_TEX[1])
	check("no player XP from NPC meals", w.growth.xp == pxp)
	r.npc_xp = 5000
	w._apply_npc_growth(r)
	check("large rival is the cap", r.npc_stage == 3 and is_equal_approx(r.max_hp, 160.0))
	done(w)


func e18_territory() -> void:
	current = "E18"
	var w = world(24)
	var site = Vector2(TerrainQuery.center_x(300), 300)
	var holder = w.spawn_croc(w.rival_profile, site, site, 0.0)
	check("holder has a claim", w.territory.claims.has(holder.entity_id))
	var roamer = w.spawn_croc(w.rival_profile, Vector2(TerrainQuery.center_x(470), 470), Vector2(TerrainQuery.center_x(470), 470), -PI / 2, false, 1, 45)
	calm(roamer)
	CombatResolver.apply_damage(holder, 999, null, &"test")
	step(w, 2.1)
	check("loser's claim released (dead)", not w.territory.claims.has(holder.entity_id))
	var start = roamer.global_position
	roamer.controller.relocate_target = site
	var claimed = false
	for i in 60 * 30:
		w.step(DT)
		roamer.hunger = 0.0
		if w.territory.claims.has(roamer.entity_id):
			claimed = true
			break
	check("another croc physically travels and claims (no teleport)", claimed and roamer.global_position.distance_to(site) <= 16.0 and start.distance_to(site) > 100.0, "%s %s d=%.0f rt=%s" % [roamer.controller.state_name(), roamer.controller.intent_name(), roamer.global_position.distance_to(site), str(roamer.controller.relocate_target)])
	done(w)


func e19_e20_migration() -> void:
	current = "E19"
	var w = world(25, true, true)
	var killed = 0
	for a in w.animals.duplicate():
		if a.is_fish() and killed < 14:
			CombatResolver.apply_damage(a, 99, null, &"test")
			killed += 1
	var before = w.migration.living("fish")
	step(w, 120.0)
	var arrivals = w.migration.immigrated["fish"]
	check("low population with suitable habitat admits bounded arrivals", arrivals >= 3 and arrivals <= 4 + int(0.16 * 120) + 1, "arrived %d" % arrivals)
	var gate_ok = true
	for e in w.telemetry.events:
		if e["kind"] == "spawn" and e.has("gate") and e["sp"] == "fish":
			var g = null
			for gg in w.habitat.gates:
				if gg.name == e["gate"]: g = gg
			if g == null or not g.water: gate_ok = false
	check("fish arrive only through river gates", gate_ok)
	done(w)
	# full cap prevents arrivals
	w = world(26, true, true)
	while w.migration.living("fish") < 42:
		var y = 100.0 + w.migration.living("fish") * 15.0
		w.spawn_fish(Vector2(TerrainQuery.center_x(y), y), 50, Vector2(TerrainQuery.center_x(y), y))
	var a0 = w.migration.immigrated["fish"]
	for a in w.animals:
		if a.is_croc(): a.hunger = 0.0
	step(w, 60.0)
	check("full cap / no deficit prevents new arrivals", w.migration.immigrated["fish"] == a0)
	done(w)
	# blocked gates postpone
	w = world(27, true, true)
	for a in w.animals.duplicate():
		if a.is_fish():
			CombatResolver.apply_damage(a, 99, null, &"test")
	for g in w.habitat.gates:
		if g.water:
			var c = w.spawn_croc(w.rival_profile, g.pos + g.inward * 10.0, g.pos, 0.0, false)
			c.controller = null
	step(w, 30.0)
	check("blocked gates postpone arrivals", w.migration.immigrated["fish"] == 0 and int(w.migration.deferred.get("fish:gate_blocked", 0)) >= 1, str(w.migration.deferred))
	done(w)
	current = "E20"
	w = world(28)
	var g = w.spawn_herbivore(&"gazelle", bank(170, -1, 60), 0)
	calm(g)
	w.migration.request_departure(g, "test")
	var gate = g.controller.migrate_gate
	check("departure gate is on its own bank", gate != null and not gate.water and gate.side == -1)
	var nc = w.carcasses.size()
	for i in 60 * 40:
		w.step(DT)
		calm(g)
		if g.departed: break
	check("qualified animal walks to the gate and exits", g.departed and not w.animals.has(g))
	check("emigration leaves no carcass and no XP", w.carcasses.size() == nc and w.growth.xp == 0 and w.migration.emigrated["gazelle"] == 1)
	done(w)
	# pursuit blocks escape through the gate
	w = world(29)
	g = w.spawn_herbivore(&"gazelle", Vector2(10, 150), 0)
	calm(g)
	w.migration.request_departure(g, "test")
	var r = w.spawn_croc(w.rival_profile, Vector2(40, 150), Vector2(40, 150), PI, false)
	r.controller = null
	g.global_position = g.controller.migrate_gate.pos
	w.spatial.rebuild(w.animals)
	Perception.perceive(g)
	w.migration._process_departures()
	check("a directly detected threat within 50 px blocks the exit", not g.departed)
	done(w)


func _signature(seed: int, cam: Vector2) -> String:
	var w = world(seed, true, true)
	var cam_node = w.get_node_or_null("Camera")
	if cam_node:
		cam_node.global_position = cam
	step(w, 60.0)
	var sig = []
	for e in w.telemetry.events:
		sig.append("%s:%s" % [e["kind"], str(e.get("id", ""))])
	var s = "|".join(sig) + "#%d" % w.animals.size()
	done(w)
	return s


func e22_determinism() -> void:
	current = "E22"
	var a = _signature(31, Vector2(320, 180))
	var b = _signature(31, Vector2(900, 700))
	check("same seed, different camera: identical ecology event sequence", a == b and a.length() > 100, "len %d/%d" % [a.length(), b.length()])


func e23_pause_restart() -> void:
	current = "E23"
	var w = world(32, true)
	step(w, 5.0)
	var g = null
	for a in w.animals:
		if a.is_herbivore():
			g = a
			break
	var h0 = g.hunger
	var t0 = w.sim_time
	var s0 = w.habitat.grass[0].stock
	var b0 = w.migration.budgets["fish"]
	w.frozen = true   # pause / adaptation pick / end screen all stop the world's step
	for i in 120:
		w.step(DT)
	check("needs, resources, budgets and clocks freeze while paused", w.sim_time == t0 and g.hunger == h0 and w.habitat.grass[0].stock == s0 and w.migration.budgets["fish"] == b0)
	done(w)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.gen_cfg = WorldGenConfig.quick(120); main.start_run(); main.finish_loading()
	var w1 = main.world
	main.gen_cfg = WorldGenConfig.quick(120); main.start_run(); main.finish_loading()
	var w2 = main.world
	check("restart builds a fresh world (new registry, events, groups)", w1 != w2 and w2.telemetry.events.size() < 200 and w2.next_id < 120)
	main.go_menu()
	root.remove_child(main)
	main.free()


func e24_boss() -> void:
	current = "E24"
	var w = world(33, true, true)
	var b = w.boss
	b.hunger = 95.0
	b.hp = b.max_hp - 10.0
	var f = w.spawn_fish(b.snout_pos() + Vector2.from_angle(b.facing) * 30.0, 9, b.global_position)
	var ate = false
	for i in 60 * 40:
		w.step(DT)
		if b.hunger < 90.0 and b.npc_xp == 0:
			ate = true
			break
	check("boss hunts and eats independently (no XP growth)", ate and b.npc_xp == 0 and is_equal_approx(b.max_hp, 245.0), "hunger %.0f" % b.hunger)
	# ordinary rivals never select the boss as food or rival
	var r = null
	for a in w.animals:
		if a.is_croc() and not a.is_boss:
			r = a
			break
	r.hunger = 100.0
	r.memory[b.entity_id] = {"animal": b, "pos": b.global_position, "seen": w.sim_time, "forced_until": -1.0}
	r.controller._decide([])
	var targets_boss = false
	for c in r.controller.brain.candidates:
		if c["target"] == b: targets_boss = true
	check("ordinary rival never targets the boss", not targets_boss)
	CombatResolver.apply_damage(b, 9999.0, r, &"bite")
	check("NPCs cannot win the run (boss protected)", b.alive and not w.boss_dead)
	done(w)
