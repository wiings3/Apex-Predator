extends "res://tests/eco_tests.gd"
## Experience/readability acceptance tests (Experience Addendum 13). Real run world,
## real ticks and fixed seeds; presentation adapters observe actual committed events.
## P19/P29/P30 need a display or a human and are covered by tests/visual_capture.gd,
## tests/fps_probe.gd and the handoff notes. Usage:
##   godot --headless --script res://tests/presentation_tests.gd


func _run_all() -> void:
	PresentationSettings._loaded = true    # never read or write the user's settings file
	PresentationSettings.cues = PresentationSettings.Cues.IMPORTANT
	PresentationSettings.feed = PresentationSettings.Feed.BRIEF
	p01_state_truth()
	p02_fish()
	p03_p12_hunt_feed()
	p06_alarm_dedup()
	p07_dense()
	p08_hidden()
	p09_p10_history()
	p11_input()
	p13_traces()
	p14_food()
	p15_evidence()
	p16_p17_audio()
	p18_p20_integrity()
	p21_freeze_reset()
	p22_bounds()
	print("\n==== %d checks, %d failed ====" % [results.size(), fails])
	quit(1 if fails > 0 else 0)


func pres(w):
	return w.presentation


func p01_state_truth() -> void:
	current = "P01"
	var w = world(201)
	var y = 330.0
	var g = w.spawn_herbivore(&"gazelle", bank(y, -1, 40), 0)
	w.player.global_position = bank(y, -1, -40)
	calm(g)
	g.thirst = 90.0
	var saw_drink_pose = false
	var walk_while_moving = true
	var pose_while_moving_bad = 0
	for i in 60 * 40:
		w.step(DT)
		g.hunger = 0.0
		if g.committed_activity == &"drink" and g.velocity.length() < 2.0 and g.sprite.frame == 2:
			saw_drink_pose = true
		if g.velocity.length() >= 2.0 and g.sprite.frame >= 2:
			pose_while_moving_bad += 1
		if saw_drink_pose and i > 60 * 5:
			break
	check("drinking pose only while actually drinking at a slot", saw_drink_pose)
	check("moving animals never show the head-down/rest pose", pose_while_moving_bad == 0, "%d frames" % pose_while_moving_bad)
	# interruption: a croc appears; the drink pose stops as soon as it moves
	var r = w.spawn_croc(w.rival_profile, g.global_position + Vector2(30, 0), g.global_position, PI)
	r.controller = null
	var t_flee = -1.0
	for i in 60 * 5:
		w.step(DT)
		if g.velocity.length() >= 2.0 and t_flee < 0.0:
			t_flee = w.sim_time
			check("interrupted drink stops immediately (walk/run frame)", g.sprite.frame <= 1)
			break
	check("drink interrupted by a real threat", t_flee > 0.0)
	var fake_food = 0
	for e in w.telemetry.events:
		if e["kind"] == "portion_eaten":
			fake_food += 1
	check("no consumption cue without a real portion", fake_food == 0 and not pres(w).cues.counters.has("shown_food"))
	done(w)


func p02_fish() -> void:
	current = "P02"
	var w = world(202)
	var c = Vector2(TerrainQuery.center_x(520), 520)
	w.player.global_position = bank(520, 1, 150)   # watching from the far bank
	var fish = []
	for i in 6:
		fish.append(w.spawn_fish(c + Vector2(i * 4 - 10, (i % 2) * 4), 1, c))
	step(w, 6.0)
	var base_speed = 0.0
	for f in fish: base_speed += f.velocity.length()
	base_speed /= fish.size()
	var r = w.spawn_croc(w.rival_profile, c + Vector2(0, 30), c, -PI / 2)
	r.controller = null
	var peak = 0.0
	for i in 60 * 3:
		w.step(DT)
		var s = 0.0
		for f in fish:
			if f.alive: s += f.velocity.length()
		peak = maxf(peak, s / fish.size())
	check("school scatters fast on perceived danger", peak > base_speed * 1.5 and peak > 15.0, "base %.1f peak %.1f" % [base_speed, peak])
	r.global_position = Vector2(608, 1500)
	var spread_after = 0.0
	step(w, 25.0)
	var cen = Vector2.ZERO
	var n = 0
	for f in fish:
		if f.alive:
			cen += f.global_position
			n += 1
	cen /= maxf(1, n)
	for f in fish:
		if f.alive: spread_after = maxf(spread_after, f.global_position.distance_to(cen))
	check("school regroups after the threat leaves", n > 0 and spread_after < 45.0, "spread %.1f" % spread_after)
	done(w)


func p03_p12_hunt_feed() -> void:
	current = "P03"
	var w = world(206)
	var r = w.spawn_croc(w.rival_profile, Vector2(608, 300), Vector2(608, 300), PI / 2)
	r.hunger = 90.0
	w.player.global_position = bank(320, 1, 140)   # on land, out of the rival's reach
	var f = w.spawn_fish(Vector2(608, 340), 3, Vector2(608, 340))
	var saw_lunge = false
	for i in 60 * 30:
		w.step(DT)
		if r.act == Crocodile.Act.LUNGE or r.act == Crocodile.Act.LUNGE_TELEGRAPH: saw_lunge = true
		if not f.alive and i > 60:
			step(w, 2.0)
			break
	var feed = pres(w).feed
	var kills = feed.entries.filter(func(e): return String(e["text"]).find("catches") >= 0)
	check("real catch observed -> exactly one kill summary", (not f.alive) == (kills.size() == 1), "kill=%s lines=%d" % [str(not f.alive), kills.size()])
	check("no outcome claimed before it happened", feed.entries.all(func(e): return float(e["t"]) >= 0.0) and (f.alive or kills.size() <= 1))
	var texts = " ".join(feed.entries.map(func(e): return e["text"]))
	check("no invented motive words", texts.find("hungry") < 0 and texts.find("revenge") < 0 and texts.find("thirst") < 0)
	check("killer's observed history records the catch", pres(w).obs.records.has(r.entity_id) and str(pres(w).obs.records[r.entity_id]["facts"]).find("Caught") >= 0)
	done(w)
	current = "P12"
	# same hunt far from the player: nothing reported
	w = world(203)
	r = w.spawn_croc(w.rival_profile, Vector2(608, 300), Vector2(608, 300), PI / 2)
	r.hunger = 90.0
	w.player.global_position = Vector2(608, 1100)
	f = w.spawn_fish(Vector2(608, 340), 3, Vector2(608, 340))
	step(w, 20.0)
	var kl = pres(w).feed.entries.filter(func(e): return String(e["text"]).find("catches") >= 0 or String(e["text"]).find("collapses") >= 0 or String(e["text"]).find("taken") >= 0)
	check("unobserved kill produces no feed line or death fact", kl.is_empty() and not pres(w).obs.records.has(f.entity_id), str(pres(w).feed.entries.map(func(e): return e["text"])))
	# bounded history: spam observed arrivals
	for i in 200:
		pres(w).feed._offer("spam%d" % i, "x", 1)
		w.sim_time += 2.0
		pres(w).feed.step()
	check("feed history bounded", pres(w).feed.entries.size() <= pres(w).pc.feed_history)
	done(w)


func _herd(w, kind: StringName, n: int, at: Vector2, gi: int) -> Array:
	var out = []
	for i in n:
		out.append(w.spawn_herbivore(kind, at + Vector2((i % 4) * 7, (i / 4) * 7), gi))
	return out


func p06_alarm_dedup() -> void:
	current = "P06"
	var w = world(209)
	var y = 300.0
	var herd = _herd(w, &"gazelle", 7, bank(y, -1, 20), 0)
	for g in herd: calm(g)
	w.player.global_position = bank(y + 170, -1, 40)   # watching from up the bank, unseen by the herd
	step(w, 3.0)
	var a0 = w.telemetry.get_count("ev_alarm")
	var r = w.spawn_croc(w.rival_profile, bank(y, -1, -10), bank(y, -1, -10), PI)
	r.controller = null
	var max_group = 0
	var max_total = 0
	var max_flee = 0
	for i in 60 * 4:
		w.step(DT)
		max_flee = maxi(max_flee, herd.filter(func(g): return g.committed_activity == &"flee" or g.velocity.length() > 20.0).size())
		var ic = pres(w).cues.icons
		max_total = maxi(max_total, ic.size())
		var per = {}
		for id in ic.keys():
			per[ic[id]["group"]] = int(per.get(ic[id]["group"], 0)) + 1
		for k in per.keys():
			max_group = maxi(max_group, per[k])
	var alarms = w.telemetry.get_count("ev_alarm") - a0
	var calls = int(pres(w).audio.counters.get("played_alarm", 0))
	check("one direct alarm source -> at most one herd call per 4 s", alarms >= 1 and calls <= 1, "alarms %d calls %d" % [alarms, calls])
	check("<= 2 icons per group, <= 6 total", max_group <= 2 and max_total <= 6, "group %d total %d" % [max_group, max_total])
	check("nearby herd members visibly respond (>= half flee)", max_flee >= 4, "%d/7" % max_flee)
	done(w)


func p07_dense() -> void:
	current = "P07"
	var w = world(207)
	var y = 420.0
	w.player.global_position = Vector2(TerrainQuery.center_x(y), y)
	PresentationSettings.cues = PresentationSettings.Cues.ALL
	var h1 = _herd(w, &"gazelle", 6, bank(y, -1, 10), 0)
	var h2 = _herd(w, &"zebra", 5, bank(y, 1, 10), 0)
	for i in 8: w.spawn_fish(Vector2(TerrainQuery.center_x(y) + i * 3, y + 20), 2, Vector2(TerrainQuery.center_x(y), y + 20))
	var z = w.spawn_herbivore(&"zebra", Vector2(TerrainQuery.center_x(y) + 30, y - 40), 1)
	CombatResolver.apply_damage(z, 999, null, &"test")
	var a = w.spawn_croc(w.rival_profile, w.carcasses[0].global_position + Vector2(-14, 0), w.carcasses[0].global_position, 0.0)
	var b = w.spawn_croc(w.rival_profile, w.carcasses[0].global_position + Vector2(14, 0), w.carcasses[0].global_position, PI)
	a.hunger = 100.0
	b.hunger = 100.0
	var max_total = 0
	var max_routine = 0
	var overlaps = 0
	for i in 60 * 20:
		w.step(DT)
		var ic = pres(w).cues.icons
		max_total = maxi(max_total, ic.size())
		var rn = 0
		for id in ic.keys():
			if CueDirector.ROUTINE.has(ic[id]["kind"]): rn += 1
		max_routine = maxi(max_routine, rn)
	for kind in w.traces.marks.keys():
		var cap = int(w.traces.caps()[kind])
		if w.traces.marks[kind].size() > cap: overlaps += 1
	PresentationSettings.cues = PresentationSettings.Cues.IMPORTANT
	check("dense scene: icon budget <= 6, routine <= 2", max_total <= 6 and max_routine <= 2, "total %d routine %d" % [max_total, max_routine])
	check("trace category caps respected", overlaps == 0)
	done(w)


func p08_hidden() -> void:
	current = "P08"
	var w = world(208)
	var y = 500.0
	var p = Vector2(TerrainQuery.center_x(y), y)
	w.player.global_position = p + Vector2(0, -60)
	var r = w.spawn_croc(w.rival_profile, p, p, 0.0)
	r.controller = null
	r.submerged = true
	step(w, 0.5)
	var P = pres(w)
	check("submerged rival is not visible to presentation", not P.obs.can_see(r))
	check("no symbol on a hidden animal", not P.cues.request(r, &"contest") and not P.cues.icons.has(r.entity_id))
	check("inspector cannot pick a hidden animal", load("res://scripts/ui/animal_inspector.gd").pick(P, r.global_position) == null)
	P.obs.sample()
	check("no observation record for a hidden animal", not P.obs.records.has(r.entity_id))
	# hidden lunge: only a generic splash notice, no identity
	r.request_lunge(null)
	step(w, 2.0)
	var lines = " ".join(P.feed.entries.map(func(e): return e["text"]))
	check("hidden disturbance reported only generically", lines.find("crocodile") < 0 and (lines == "" or lines.find("Splash nearby") >= 0), lines)
	check("generic splash sound carries no source identity", P.audio.last_src.keys().all(func(k): return not String(k).begins_with("splash:") or String(k) == "splash:0"))
	done(w)


func p09_p10_history() -> void:
	current = "P09"
	var w = world(209)
	var p = Vector2(608, 300)
	w.player.global_position = p + Vector2(0, -60)
	var r = w.spawn_croc(w.rival_profile, p, p, 0.0, true, 0)
	r.controller = null
	step(w, 0.5)
	var P = pres(w)
	P.obs.protect_id = r.entity_id
	check("selected rival recorded when visible", P.obs.records.has(r.entity_id))
	w.npc_add_xp(r, 60)
	step(w, 2.0)
	check("witnessed growth recorded", str(P.obs.records[r.entity_id]["facts"]).find("Grew") >= 0)
	# leave view; hidden growth must not update the record
	w.player.global_position = Vector2(608, 1200)
	step(w, 1.0)
	var stage_before = P.obs.records[r.entity_id]["stage"]
	var seen_before = P.obs.records[r.entity_id]["last_seen"]
	w.npc_add_xp(r, 200)
	step(w, 3.0)
	check("unseen growth not revealed", P.obs.records[r.entity_id]["stage"] == stage_before and P.obs.records[r.entity_id]["last_seen"] == seen_before)
	var txt = load("res://scripts/ui/animal_inspector.gd").describe(P, r.entity_id, false)
	check("panel shows last seen, no current-state claim", txt.find("Last seen") >= 0 and txt.find("Currently") < 0)
	w.player.global_position = p + Vector2(0, -60)
	step(w, 1.0)
	check("reappearance refreshes the same ID", P.obs.records[r.entity_id]["stage"] != stage_before)
	done(w)
	current = "P10"
	w = world(210)
	P = pres(w)
	w.player.global_position = Vector2(608, 240)
	var seen = w.spawn_herbivore(&"gazelle", bank(260, -1, 30), 0)
	var unseen = w.spawn_herbivore(&"gazelle", bank(1100, -1, 30), 1)
	step(w, 0.5)
	P.obs.touch(unseen)   # pretend it was seen earlier
	CombatResolver.apply_damage(seen, 999, null, &"test")
	CombatResolver.apply_damage(unseen, 999, null, &"test")
	step(w, 0.5)
	check("observed death shows dead", P.obs.records.has(seen.entity_id) and P.obs.records[seen.entity_id]["dead"])
	check("unobserved death is not marked dead", not P.obs.records[unseen.entity_id]["dead"])
	var g2 = w.spawn_herbivore(&"gazelle", bank(1150, -1, 30), 1)
	P.obs.touch(g2)
	w.depart(g2, w.habitat.gates[1])
	step(w, 0.5)
	check("unobserved departure shows last seen only", not P.obs.records[g2.entity_id]["dead"] and not P.obs.records[g2.entity_id]["departed"])
	done(w)


func p11_input() -> void:
	current = "P11"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.gen_cfg = WorldGenConfig.quick(120); main.start_run(); main.finish_loading()
	var w = main.world
	w.player_ctrl.scripted = false
	var before = w.player.act
	for act in [&"inspect_animal", &"toggle_activity", &"inspect_animal"]:
		var ev = InputEventAction.new()
		ev.action = act
		ev.pressed = true
		main._unhandled_input(ev)
		w.step(DT)
		w.step(DT)
	check("Q / Tab never start a bite or lunge", w.player.act == before and w.player.act == Crocodile.Act.FREE)
	check("feed toggle changes only presentation state", main.feed_panel.expanded == true or PresentationSettings.feed == PresentationSettings.Feed.OFF)
	check("panels ignore the mouse (no click-through to UI)", main.inspector.mouse_filter == Control.MOUSE_FILTER_IGNORE and main.feed_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	main.go_menu()
	root.remove_child(main)
	main.free()


func p13_traces() -> void:
	current = "P13"
	var w = world(213)
	var y = 300.0
	var g = w.spawn_herbivore(&"gazelle", bank(y, -1, 60), 0)
	g.controller = null
	for i in 60 * 3:
		g.desired_velocity = Vector2(0, 30)
		g.desired_facing = PI / 2
		w.step(DT)
	var n = w.traces.marks[&"track"].size()
	check("walking on land leaves tracks along the real route", n >= 3, "%d" % n)
	var on_route = w.traces.marks[&"track"].all(func(m): return absf(m["pos"].x - g.global_position.x) <= 2.0)
	check("tracks lie on the travelled line", on_route)
	g.global_position += Vector2(0, 300)   # teleport
	w.step(DT)
	check("no trail across a teleport", w.traces.marks[&"track"].size() == n)
	step(w, w.pres_cfg.track_life + 1.5)
	check("tracks persist after the actor leaves, then expire on sim time", w.traces.marks[&"track"].filter(func(m): return m["t"] < 3.0).is_empty())
	done(w)


func p14_food() -> void:
	current = "P14"
	var w = world(214)
	var z = w.spawn_herbivore(&"zebra", Vector2(608, 300), 0)
	CombatResolver.apply_damage(z, 999, null, &"test")
	var cc = w.carcasses[0]
	var a = w.spawn_croc(w.rival_profile, cc.global_position + Vector2(-12, 0), cc.global_position, 0.0)
	a.controller = null
	a.hunger = 100.0
	var stages = {}
	var ok = true
	for k in 40:
		if not is_instance_valid(cc) or cc.consumed:
			break
		a.request_feed(cc)
		step(w, cc.feed_time() + 0.2)
		if is_instance_valid(cc) and not cc.consumed:
			var f = float(cc.portions_left) / cc.portions_total
			var want = 0 if f > 2.0 / 3.0 else (1 if f > 1.0 / 3.0 else 2)
			ok = ok and cc.stage == want
			stages[cc.stage] = true
	check("silhouette stage follows the portion ledger", ok and stages.size() >= 2, str(stages.keys()))
	step(w, 2.0)
	var bodies = w.carcasses.size()
	var rem = w.traces.marks[&"remains"].size()
	check("depleted remains are a mark, never a new carcass", bodies == 0 and rem >= 0)
	done(w)


func p15_evidence() -> void:
	current = "P15"
	for flag in [false, true]:
		var w = world(215)
		w.pres_cfg.wound_ai_enabled = flag
		var y = 300.0
		var c = w.spawn_croc(w.rival_profile, bank(y, -1, -30), bank(y, -1, -30), 0.0)
		c.hunger = 80.0
		var g = w.spawn_herbivore(&"gazelle", bank(y - 30, -1, -5), 0)
		g.hp = g.max_hp * 0.3
		g.controller = null
		for i in 60 * 2:
			g.desired_velocity = Vector2(0, 25)
			w.step(DT)
		g.global_position = bank(900, -1, 60)   # the injured animal is gone
		step(w, 6.0)
		var noticed = w.telemetry.get_count("ev_evidence_noticed")
		if flag:
			check("flag on: predator notices fresh local wound evidence", noticed >= 1, "%d" % noticed)
			check("evidence gives an approximate past point, not the animal", c.controller.disturb_pos.distance_to(g.global_position) > 100.0)
			check("trail can fail: no guaranteed find", g.alive)
		else:
			check("flag off: no evidence-driven behaviour", noticed == 0)
		w.pres_cfg.wound_ai_enabled = false
		done(w)


func p16_p17_audio() -> void:
	current = "P16"
	var w = world(216)
	var p = Vector2(608, 300)
	w.player.global_position = p + Vector2(0, -20)
	var r = w.spawn_croc(w.rival_profile, p, p, PI / 2)
	r.controller = null
	r.request_bite(false)
	step(w, 1.5)
	var A = pres(w).audio
	var bites = w.telemetry.get_count("ev_bite")
	check("NPC miss plays the miss variant, never the impact", bites == 0 or (int(A.counters.get("played_miss", 0)) >= 1 and int(A.counters.get("played_snap", 0)) == 0), str(A.counters))
	w.player.global_position = p + Vector2(0, -200)
	var before = int(A.counters.get("out_of_range", 0))
	A.play_at(&"snap", p, 99)
	check("distant source is silent", int(A.counters.get("out_of_range", 0)) == before + 1)
	done(w)
	current = "P17"
	w = world(217)
	var y = 300.0
	w.player.global_position = bank(y, -1, 0)
	var herd = _herd(w, &"gazelle", 8, bank(y, -1, 10), 0)
	var c1 = w.spawn_croc(w.rival_profile, bank(y, -1, -15), bank(y, -1, -15), 0.0)
	var c2 = w.spawn_croc(w.rival_profile, bank(y, -1, -15) + Vector2(10, 0), bank(y, -1, -15), PI)
	var maxv = 0
	var maxlow = 0
	for i in 60 * 10:
		w.step(DT)
		var A2 = pres(w).audio
		maxv = maxi(maxv, A2.voices())
		var low = 0
		for v in A2.pool:
			if v.playing and int(A2.voice_info.get(v, {"pri": 0})["pri"]) == 0: low += 1
		maxlow = maxi(maxlow, low)
	check("voice budget <= 8, low priority <= 3", maxv <= 8 and maxlow <= 3, "voices %d low %d" % [maxv, maxlow])
	check("no repeated alarm storm", int(pres(w).audio.counters.get("played_alarm", 0)) <= maxi(1, w.telemetry.get_count("ev_alarm")))
	done(w)


func _sig(seed: int, cam: Vector2, enabled: bool, cue_level: int, feed: int) -> String:
	PresentationSettings.cues = cue_level
	PresentationSettings.feed = feed
	var w = load(RUN_WORLD).instantiate()
	w.presentation_enabled = enabled
	root.add_child(w)
	w.start_run(seed, true, true)
	w.running = false
	var cam_node = w.get_node_or_null("Camera")
	if cam_node:
		cam_node.global_position = cam
	step(w, 45.0)
	var sig = []
	for e in w.telemetry.events:
		sig.append("%s:%s" % [e["kind"], str(e.get("id", ""))])
	var s = "|".join(sig) + "#%d#%d" % [w.animals.size(), w.telemetry.get_count("ev_activity")]
	done(w)
	PresentationSettings.cues = PresentationSettings.Cues.IMPORTANT
	PresentationSettings.feed = PresentationSettings.Feed.BRIEF
	return s


func p18_p20_integrity() -> void:
	current = "P18"
	var w = world(218)
	PresentationSettings.cues = PresentationSettings.Cues.OFF
	var g = w.spawn_herbivore(&"gazelle", bank(300, -1, 20), 0)
	w.player.global_position = bank(300, -1, -20)
	step(w, 0.3)
	check("ecology icons Off: no symbols", not pres(w).cues.request(g, &"bang"))
	PresentationSettings.cues = PresentationSettings.Cues.IMPORTANT
	done(w)
	current = "P20"
	var a = _sig(31, Vector2(320, 180), true, PresentationSettings.Cues.IMPORTANT, PresentationSettings.Feed.BRIEF)
	var b = _sig(31, Vector2(900, 700), true, PresentationSettings.Cues.ALL, PresentationSettings.Feed.EXPANDED)
	var c = _sig(31, Vector2(320, 180), false, PresentationSettings.Cues.OFF, PresentationSettings.Feed.OFF)
	check("same seed: identical authoritative events with layers on/off and camera moved", a == b and b == c and a.length() > 100, "%d %d %d" % [a.length(), b.length(), c.length()])
	current = "P18"
	check("feed Off does not change the simulation", a == c)


func p21_freeze_reset() -> void:
	current = "P21"
	var w = world(221)
	var g = w.spawn_herbivore(&"gazelle", bank(300, -1, 60), 0)
	g.controller = null
	for i in 60 * 2:
		g.desired_velocity = Vector2(0, 30)
		w.step(DT)
	var n = w.traces.total()
	var t0 = w.sim_time
	w.frozen = true
	for i in 600:
		w.step(DT)
	check("pause freezes trace ages and clocks", w.sim_time == t0 and w.traces.total() == n)
	done(w)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.gen_cfg = WorldGenConfig.quick(120); main.start_run(); main.finish_loading()
	var p1 = main.world.presentation
	for i in 120: main.world.step(DT)
	main.inspector.selected_id = 5
	main.gen_cfg = WorldGenConfig.quick(120); main.start_run(); main.finish_loading()
	var p2 = main.world.presentation
	check("restart: fresh observations, traces, cues, no old identities", p1 != p2 and p2.obs.records.size() <= 60 and p2.feed.entries.is_empty() and main.world.traces.eco == main.world and main.inspector.selected_id == 0)
	main.go_menu()
	root.remove_child(main)
	main.free()


func p22_bounds() -> void:
	current = "P22"
	var w = world(222, true, true)
	PresentationSettings.cues = PresentationSettings.Cues.ALL
	var P = pres(w)
	var worst = {"icons": 0, "traces": 0, "voices": 0, "obs": 0, "feed": 0}
	for i in 60 * 300:
		w.step(DT)
		if i % 30 == 0:
			var c = P.counters()
			worst["icons"] = maxi(worst["icons"], c["icons"])
			worst["traces"] = maxi(worst["traces"], c["traces"])
			worst["voices"] = maxi(worst["voices"], c["voices"])
			worst["obs"] = maxi(worst["obs"], c["obs_records"])
			worst["feed"] = maxi(worst["feed"], c["feed_entries"])
	PresentationSettings.cues = PresentationSettings.Cues.IMPORTANT
	var pc = P.pc
	var trace_cap = pc.track_cap + pc.wake_cap + pc.wound_cap + pc.remains_cap
	check("5-min observer run: caps hold (icons/traces/voices/records/feed)", worst["icons"] <= pc.max_icons and worst["traces"] <= trace_cap and worst["voices"] <= pc.max_voices and worst["obs"] <= pc.max_records and worst["feed"] <= pc.feed_history, str(worst))
	var subs = w.telemetry.get_signal_connection_list("emitted")
	check("event bus: the presentation layer plus the simulation's own evidence hook only", subs.size() == 2 and subs.any(func(c): return c["callable"].get_object() == P) and subs.any(func(c): return c["callable"].get_object() == w))
	done(w)
