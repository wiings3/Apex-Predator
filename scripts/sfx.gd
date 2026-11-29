extends Node
## Tiny procedurally generated sound effects (spec 2.2: original/generated, optional).

var players: Dictionary = {}
var muted: bool = false


func _ready() -> void:
	_make(&"snap", 0.06, 900.0, 0.0, 0.35)
	_make(&"hit", 0.09, 160.0, 0.6, 0.45)
	_make(&"splash", 0.16, 0.0, 1.0, 0.25)
	_make(&"consume", 0.12, 300.0, 0.2, 0.3)
	_make(&"levelup", 0.30, 520.0, 0.0, 0.3, true)
	_make(&"roll", 0.18, 120.0, 0.7, 0.4)


func _make(key: StringName, dur: float, freq: float, noise: float, vol: float, rising: bool = false) -> void:
	var rate = 22050
	var n = int(dur * rate)
	var data = PackedByteArray()
	data.resize(n * 2)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(key)
	var phase = 0.0
	for i in n:
		var t = float(i) / rate
		var env = (1.0 - t / dur)
		env *= env
		var f = freq * (1.0 + (t / dur if rising else -0.4 * t / dur))
		phase += TAU * f / rate
		var s = sin(phase) * (1.0 - noise) + rng.randf_range(-1.0, 1.0) * noise
		var v = int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	var p = AudioStreamPlayer.new()
	p.stream = w
	p.volume_db = -8.0
	add_child(p)
	players[key] = p


func play(key: StringName) -> void:
	if muted or not players.has(key):
		return
	var p: AudioStreamPlayer = players[key]
	p.play()


func set_muted(m: bool) -> void:
	muted = m
	AudioServer.set_bus_mute(0, m)
