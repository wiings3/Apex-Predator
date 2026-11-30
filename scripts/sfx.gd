extends Node
## Small, soft, procedurally generated sound effects (spec 2.2: generated, optional,
## no loudness spikes). Each sound is a smooth-enveloped sine "thump/plip" with an
## optional low-passed noise breath; quiet by default and rate-limited per sound.

const MIN_INTERVAL := 0.12   # seconds between repeats of the same sound
const BASE_DB := -20.0

var players: Dictionary = {}
var last_play: Dictionary = {}
var muted: bool = false


func _ready() -> void:
	EcologyAudio.ensure_buses(preload("res://resources/balance/presentation.tres"))
	#      key        dur   f_start f_end  noise  gain
	_make(&"snap",    0.07, 520.0, 380.0, 0.00, 0.30)   # soft jaw click
	_make(&"hit",     0.12, 150.0, 90.0,  0.10, 0.45)   # muted thump
	_make(&"splash",  0.22, 260.0, 160.0, 0.35, 0.22)   # soft water swish
	_make(&"consume", 0.14, 220.0, 170.0, 0.00, 0.30)   # low gulp
	_make(&"levelup", 0.45, 330.0, 495.0, 0.00, 0.22)   # gentle rising tone
	_make(&"roll",    0.20, 120.0, 80.0,  0.15, 0.40)   # low rumble


func _make(key: StringName, dur: float, f0: float, f1: float, noise: float, gain: float) -> void:
	var rate = 22050
	var n = int(dur * rate)
	var data = PackedByteArray()
	data.resize(n * 2)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(key)
	var phase = 0.0
	var lp = 0.0
	var attack = 0.010
	for i in n:
		var t = float(i) / rate
		# smooth attack, smooth exponential-ish release that reaches 0 at the end
		var a = clampf(t / attack, 0.0, 1.0)
		var r = 1.0 - t / dur
		var env = a * a * (3.0 - 2.0 * a) * r * r * r
		var f = lerpf(f0, f1, t / dur)
		phase += TAU * f / rate
		var tone = sin(phase) + 0.15 * sin(phase * 2.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08   # one-pole low-pass noise
		var smp = (tone * (1.0 - noise) + lp * 3.0 * noise) * env * gain
		data.encode_s16(i * 2, int(clampf(smp, -1.0, 1.0) * 32767.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	var p = AudioStreamPlayer.new()
	p.stream = w
	p.volume_db = BASE_DB
	p.max_polyphony = 1
	p.bus = &"PlayerSFX" if AudioServer.get_bus_index("PlayerSFX") >= 0 else &"Master"
	add_child(p)
	players[key] = p


func play(key: StringName) -> void:
	if muted or not players.has(key):
		return
	var now = Time.get_ticks_msec() / 1000.0
	if now - float(last_play.get(key, -1.0)) < MIN_INTERVAL:
		return
	last_play[key] = now
	(players[key] as AudioStreamPlayer).play()


func set_muted(m: bool) -> void:
	muted = m
	PresentationSettings.muted = m
	PresentationSettings.save()
	AudioServer.set_bus_mute(0, m)
