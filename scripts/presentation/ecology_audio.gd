class_name EcologyAudio
extends Node2D
## Wildlife and ambience audio (Addendum 8). Plays only from committed events or active
## real actions, positionally, under voice budgets and per-source cooldowns. Sound is
## cosmetic: it never emits a perception stimulus and never runs on simulation RNG.
## Sounds are small generated samples kept soft (low pitch, smooth envelopes).

const BUSES := ["PlayerSFX", "Wildlife", "Ambience"]

var eco
var pc: PresentationConfig
var obs: PlayerObservations
var streams: Dictionary = {}
var pool: Array = []             # AudioStreamPlayer2D
var voice_info: Dictionary = {}  # player -> {pri, t}
var last_src: Dictionary = {}    # "key:src" -> sim time
var played_ev: Dictionary = {}   # event id -> true (once per event)
var amb_land: AudioStreamPlayer
var amb_water: AudioStreamPlayer
var hoof_acc: float = 0.0
var counters: Dictionary = {}
var cos_rng := RandomNumberGenerator.new()   # cosmetic only, never ecological


static func ensure_buses(p: PresentationConfig) -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	apply_volumes(p)


static func apply_volumes(p: PresentationConfig) -> void:
	var wl = PresentationSettings.vol_wildlife if PresentationSettings.vol_wildlife >= 0.0 else p.vol_wildlife
	var am = PresentationSettings.vol_ambience if PresentationSettings.vol_ambience >= 0.0 else p.vol_ambience
	AudioServer.set_bus_volume_db(0, linear_to_db(p.vol_master))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("PlayerSFX"), linear_to_db(p.vol_player))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Wildlife"), linear_to_db(maxf(0.0001, wl)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Wildlife"), wl <= 0.001)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), linear_to_db(maxf(0.0001, am)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Ambience"), am <= 0.001)
	AudioServer.set_bus_mute(0, PresentationSettings.muted)


func setup(p_eco, p_pc: PresentationConfig, p_obs: PlayerObservations) -> void:
	eco = p_eco
	pc = p_pc
	obs = p_obs
	cos_rng.seed = 7
	ensure_buses(pc)
	#             key        dur   f0     f1    noise gain
	streams[&"snap"] = _tone(0.06, 420.0, 330.0, 0.05, 0.22)
	streams[&"miss"] = _tone(0.05, 300.0, 280.0, 0.30, 0.10)
	streams[&"splash"] = _tone(0.26, 220.0, 140.0, 0.55, 0.20)
	streams[&"struggle"] = _tone(0.18, 140.0, 110.0, 0.45, 0.18)
	streams[&"alarm"] = _call(0.22, 360.0, 300.0, 0.16)
	streams[&"hiss"] = _tone(0.30, 160.0, 150.0, 0.85, 0.09)
	streams[&"hoof"] = _tone(0.04, 120.0, 90.0, 0.25, 0.14)
	streams[&"drink"] = _tone(0.07, 520.0, 430.0, 0.10, 0.10)
	streams[&"feed"] = _tone(0.10, 190.0, 150.0, 0.10, 0.16)
	streams[&"wake"] = _tone(0.20, 180.0, 160.0, 0.80, 0.07)
	for i in pc.max_voices:
		var v = AudioStreamPlayer2D.new()
		v.bus = &"Wildlife"
		v.panning_strength = 0.35
		v.attenuation = 1.0
		add_child(v)
		pool.append(v)
	amb_land = _loop(_bed(false), &"Ambience")
	amb_water = _loop(_bed(true), &"Ambience")


func _loop(w: AudioStreamWAV, bus: StringName) -> AudioStreamPlayer:
	var p = AudioStreamPlayer.new()
	p.stream = w
	p.bus = bus
	p.volume_db = -80.0
	p.autoplay = true
	add_child(p)
	return p


func _wav(data: PackedByteArray, rate: int, loop: bool = false) -> AudioStreamWAV:
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size() / 2
	return w


## Smooth-enveloped tone with optional low-passed noise (same soft style as Sfx).
func _tone(dur: float, f0: float, f1: float, noise: float, gain: float) -> AudioStreamWAV:
	var rate = 22050
	var n = int(dur * rate)
	var data = PackedByteArray()
	data.resize(n * 2)
	var r = RandomNumberGenerator.new()
	r.seed = int(f0 * 31.0 + dur * 1000.0)
	var ph = 0.0
	var lp = 0.0
	for i in n:
		var t = float(i) / rate
		var a = clampf(t / 0.012, 0.0, 1.0)
		var rel = 1.0 - t / dur
		var env = a * a * (3.0 - 2.0 * a) * rel * rel * rel
		ph += TAU * lerpf(f0, f1, t / dur) / rate
		lp += (r.randf_range(-1.0, 1.0) - lp) * 0.06
		var smp = (sin(ph) * (1.0 - noise) + lp * 3.0 * noise) * env * gain
		data.encode_s16(i * 2, int(clampf(smp, -1.0, 1.0) * 32767.0))
	return _wav(data, rate)


## Two soft low notes: a short herd call, not a beep.
func _call(dur: float, f0: float, f1: float, gain: float) -> AudioStreamWAV:
	var rate = 22050
	var n = int(dur * rate)
	var data = PackedByteArray()
	data.resize(n * 2)
	var ph = 0.0
	for i in n:
		var t = float(i) / rate
		var half = t < dur * 0.45
		var lt = t if half else t - dur * 0.5
		var seg = dur * 0.45
		var env = 0.0
		if lt >= 0.0 and lt <= seg:
			var x = lt / seg
			env = sin(x * PI) * sin(x * PI)
		ph += TAU * (f0 if half else f1) / rate
		var smp = (sin(ph) + 0.25 * sin(ph * 2.0)) * env * gain
		data.encode_s16(i * 2, int(clampf(smp, -1.0, 1.0) * 32767.0))
	return _wav(data, rate)


## Quiet seamless bed: filtered noise (water: lower and slightly pulsing; land: airier).
func _bed(water: bool) -> AudioStreamWAV:
	var rate = 11025
	var n = rate * 4
	var data = PackedByteArray()
	data.resize(n * 2)
	var r = RandomNumberGenerator.new()
	r.seed = 99 if water else 98
	var lp = 0.0
	var lp2 = 0.0
	var k = 0.03 if water else 0.08
	for i in n:
		var t = float(i) / n
		lp += (r.randf_range(-1.0, 1.0) - lp) * k
		lp2 += (lp - lp2) * k
		var swell = 0.75 + 0.25 * sin(TAU * t * (2.0 if water else 1.0))
		var smp = lp2 * 4.0 * swell * 0.12
		data.encode_s16(i * 2, int(clampf(smp, -1.0, 1.0) * 32767.0))
	# crossfade the loop seam
	var fade = 600
	for i in fade:
		var a = data.decode_s16(i * 2)
		var b = data.decode_s16((n - fade + i) * 2)
		var x = float(i) / fade
		data.encode_s16(i * 2, int(a * x + b * (1.0 - x)))
	return _wav(data, rate, true)


# ---------------------------------------------------------------- playback
func listener_pos() -> Vector2:
	return obs.viewer_pos()


func play_at(key: StringName, p: Vector2, src: int, ev: int = 0) -> bool:
	if not streams.has(key):
		return false
	if ev and played_ev.has(ev):
		_count("dup_event")
		return false
	var spec: Array = pc.sounds.get(key, [40.0, 1.0, 0])
	var rng_px = float(spec[0])
	var d = p.distance_to(listener_pos())
	if d > rng_px:
		_count("out_of_range")
		return false
	var ck = "%s:%d" % [key, src]
	if eco.sim_time - float(last_src.get(ck, -99.0)) < float(spec[1]):
		_count("cooldown")
		return false
	var pri = int(spec[2])
	var v = _alloc(pri)
	if v == null:
		_count("culled")
		return false
	last_src[ck] = eco.sim_time
	if ev:
		played_ev[ev] = true
		if played_ev.size() > 400:
			played_ev.clear()
	# full volume within 12 px, smooth fade to silence at the allowed range
	var g = 1.0 if d <= pc.full_volume_radius else clampf(1.0 - (d - pc.full_volume_radius) / maxf(1.0, rng_px - pc.full_volume_radius), 0.0, 1.0)
	g = g * g * (3.0 - 2.0 * g)
	if eco.player and not eco.observer and eco.player.submerged and key != &"splash" and key != &"struggle":
		g *= pc.submerged_mix
	v.stream = streams[key]
	v.global_position = p
	v.max_distance = rng_px * 4.0
	v.volume_db = linear_to_db(maxf(0.0001, g))
	v.pitch_scale = 1.0 + cos_rng.randf_range(-0.04, 0.04)
	if not v.is_inside_tree():
		return false
	v.play()
	voice_info[v] = {"pri": pri, "t": eco.sim_time}
	_count("played_" + String(key))
	return true


func _alloc(pri: int) -> AudioStreamPlayer2D:
	var low_busy = 0
	for v in pool:
		if v.playing and int(voice_info.get(v, {"pri": 0})["pri"]) == 0:
			low_busy += 1
	if pri == 0 and low_busy >= pc.max_low_voices:
		return null
	for v in pool:
		if not v.playing:
			return v
	# interrupt the oldest low-priority voice for a more important sound
	var best = null
	var bt = INF
	for v in pool:
		var info = voice_info.get(v, {"pri": 0, "t": 0.0})
		if int(info["pri"]) < pri and float(info["t"]) < bt:
			bt = float(info["t"])
			best = v
	if best:
		best.stop()
		_count("interrupted")
	return best


func voices() -> int:
	var n = 0
	for v in pool:
		if v.playing:
			n += 1
	return n


func _count(k: String) -> void:
	counters[k] = int(counters.get(k, 0)) + 1


func stop_all() -> void:
	for v in pool:
		v.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		stop_all()   # no stale wildlife voices after resume


# ---------------------------------------------------------------- triggers
func on_event(e: Dictionary) -> void:
	var P = eco.presentation
	var pid = eco.player.entity_id if eco.player and is_instance_valid(eco.player) else -1
	var ev = int(e["ev"])
	match String(e["kind"]):
		"bite":
			var c = P.animal(int(e.get("id", 0)))
			if c and c.entity_id != pid and obs.can_see(c):
				play_at(&"snap" if bool(e.get("hit", false)) else &"miss", c.global_position, c.entity_id, ev)
		"lunge":
			var l = P.animal(int(e.get("id", 0)))
			if l and l.entity_id != pid:
				# generic splash: audible even from a hidden source, no identity attached
				play_at(&"splash", l.global_position, 0, ev)
		"alarm":
			var s = P.animal(int(e.get("from", 0)))
			if s and obs.can_see(s):
				var gid = s.group.id if s.group else s.entity_id
				play_at(&"alarm", s.global_position, gid, ev)
		"contest":
			var a = P.animal(int(e.get("id", 0)))
			if a and obs.can_see(a):
				play_at(&"hiss", a.global_position, a.entity_id, ev)
		"activity":
			if String(e.get("to", "")) == "drink":
				var d = P.animal(int(e.get("id", 0)))
				if d and obs.can_see(d):
					play_at(&"drink", d.global_position, d.entity_id, ev)
		"portion_eaten":
			var f = P.animal(int(e.get("eater", 0)))
			if f and f.entity_id != pid and obs.can_see(f):
				play_at(&"feed", f.global_position, f.entity_id, ev)


## 5 Hz: active real actions (struggle, footsteps, surface wake) near the listener.
func sample() -> void:
	var lp = listener_pos()
	var pid = eco.player.entity_id if eco.player and is_instance_valid(eco.player) else -1
	for l in eco.grapples.links:
		if l.holder.entity_id == pid or l.victim.entity_id == pid:
			continue   # player combat keeps its own feedback
		play_at(&"struggle", l.victim.global_position, l.victim.entity_id)
	var per_group = {}
	for a in eco.spatial.query(lp, 42.0):
		if not a.alive or a.entity_id == pid or not obs.can_see(a):
			continue
		var moving = a.velocity.length() > 8.0
		if moving and a.is_herbivore() and a.terrain != TerrainQuery.DEEP:
			var gid = a.group.id if a.group else a.entity_id
			if int(per_group.get(gid, 0)) >= 2:
				continue
			if play_at(&"hoof", a.global_position, gid):
				per_group[gid] = int(per_group.get(gid, 0)) + 1
		elif moving and a.is_croc() and a.terrain != TerrainQuery.LAND and not a.submerged:
			play_at(&"wake", a.global_position, a.entity_id)


## Per frame: crossfade the two ambience loops by the listener's terrain (0.5 s).
func update_ambience(dt: float) -> void:
	if amb_land == null:
		return
	var wet = 0.0
	if eco.player and is_instance_valid(eco.player) and not eco.observer:
		wet = 1.0 if eco.player.terrain != TerrainQuery.LAND else 0.0
		if eco.player.submerged:
			wet = 1.0
	else:
		wet = 1.0 if TerrainQuery.is_water(listener_pos()) else 0.3
	var cur_w = db_to_linear(amb_water.volume_db)
	var cur_l = db_to_linear(amb_land.volume_db)
	var k = clampf(dt / 0.5, 0.0, 1.0)
	cur_w = lerpf(cur_w, wet, k)
	cur_l = lerpf(cur_l, (1.0 - wet) * (pc.submerged_mix if eco.player and eco.player.submerged else 1.0), k)
	amb_water.volume_db = linear_to_db(maxf(0.0001, cur_w))
	amb_land.volume_db = linear_to_db(maxf(0.0001, cur_l))
