class_name WorldSeed
extends RefCounted
## Run seeds and derived random streams (Procedural World Spec 2).
##
## A seed is a decimal string for a non-negative 63-bit integer (0 ..
## 9223372036854775807). Streams are derived with SHA-256 over the UTF-8 text
## "apex|<seed>|g<generation_version>|<label>|<index>"; the first 8 bytes of the
## digest, big-endian, masked to 63 bits, seed a Godot RandomNumberGenerator.
## Nothing here depends on process-randomized hashing, wall-clock time or
## renderer order.

const MAX_TEXT := "9223372036854775807"


## Fresh seed from the OS entropy source (independent of every run stream).
static func random_seed() -> String:
	var b := Crypto.new().generate_random_bytes(8)
	return str(_bytes_to_int63(b))


## Digits only, no sign, no overflow. Leading zeros are normalised ("007" -> "7").
## Returns "" when the text is not a valid seed.
static func parse(text: String) -> String:
	var t := text.strip_edges()
	if t.is_empty() or t.length() > 40:
		return ""
	for ch in t:
		if ch < "0" or ch > "9":
			return ""
	while t.length() > 1 and t.begins_with("0"):
		t = t.substr(1)
	if t.length() > MAX_TEXT.length() or (t.length() == MAX_TEXT.length() and t > MAX_TEXT):
		return ""
	return t


static func to_int(seed_text: String) -> int:
	return parse(seed_text).to_int()


## Deterministic 63-bit stream seed.
static func stream(seed_text: String, version: int, label: String, index: int = 0) -> int:
	var s := "apex|%s|g%d|%s|%d" % [seed_text, version, label, index]
	return _bytes_to_int63(s.sha256_buffer())


static func rng(seed_text: String, version: int, label: String, index: int = 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = stream(seed_text, version, label, index)
	return r


static func _bytes_to_int63(b: PackedByteArray) -> int:
	var v := 0
	for i in 8:
		v = (v << 8) | int(b[i])
	return v & 0x7FFFFFFFFFFFFFFF
