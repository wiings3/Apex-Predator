class_name ObsWorld
extends RefCounted
## World state adapter for the observer renderer (visual spec, "Rendering architecture").
## Read-only tile / entity / event snapshots taken from an authoritative source with
## stable IDs and per-chunk revision counters. Nothing here owns health, food or
## terrain: subclasses copy them from the simulation (LiveWorld) or from a clearly
## marked synthetic fixture (SyntheticWorld).

signal event_committed(e: Dictionary)   # {t, kind, text, ids: Array, significant: bool}

enum T { NONE, GROUND, GRASS_SPARSE, PLANT, DRY, SAND, ROCK, WOOD, JUNGLE, REEDS, SHALLOW, DEEP, BANK, BURNT }
const T_KEY := ["", "ground", "grass_sparse", "plant", "dry", "sand", "rock", "wood", "jungle", "reeds", "shallow", "deep", "bank", "burnt"]
const T_NAME := ["none", "open ground", "sparse grass", "grass", "dry ground", "sand", "rock", "woodland", "jungle", "reeds", "shallow water", "deep water", "exposed bank", "burnt ground"]
# aggregate view: which class wins a tie inside a block (higher = more salient)
const T_PRIORITY := [0, 1, 2, 4, 3, 3, 6, 5, 5, 6, 7, 8, 4, 5]
const CHUNK := 32

var w: int = 0
var h: int = 0
var synthetic: bool = false
var title: String = ""
var seed_text: String = ""
var terrain := PackedByteArray()        # T per tile
var chunk_rev := PackedInt32Array()     # bumped when any tile in the chunk changes
var revision: int = 0
var tiles_changed: int = 0              # tiles changed by the last refresh (tests)

# entity snapshot (parallel arrays, rebuilt by snapshot())
var e_id := PackedInt32Array()
var e_key: Array = []                   # glyph key per entity
var e_sp: Array = []                    # species key per entity (population overlay)
var e_tx := PackedInt32Array()
var e_ty := PackedInt32Array()
var e_flags := PackedInt32Array()
const F_MIRROR := 1
const F_WATER := 2
const F_JUVENILE := 4
const F_ALBINO := 8                     # inherited coloration (Natural History genetics)
const F_MELANIC := 16
var snapshot_tick: int = -1

# evidence snapshot: {key, tx, ty, id}
var evidence: Array = []


func chunks_x() -> int:
	return int(ceil(float(w) / CHUNK))


func chunks_y() -> int:
	return int(ceil(float(h) / CHUNK))


func _alloc(p_w: int, p_h: int) -> void:
	w = p_w
	h = p_h
	terrain.resize(w * h)
	terrain.fill(T.NONE)
	chunk_rev.resize(chunks_x() * chunks_y())
	chunk_rev.fill(0)


## Write one tile class; bumps its chunk revision only when it changes.
func set_tile(x: int, y: int, t: int) -> bool:
	var i = y * w + x
	if terrain[i] == t:
		return false
	terrain[i] = t
	var c = (y / CHUNK) * chunks_x() + (x / CHUNK)
	chunk_rev[c] += 1
	tiles_changed += 1
	return true


func tile(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h:
		return T.NONE
	return terrain[y * w + x]


func in_world(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func is_water_class(t: int) -> bool:
	return t == T.SHALLOW or t == T.DEEP


# ---------------------------------------------------------------- to override
func sim_time() -> float:
	return 0.0


func tick_count() -> int:
	return 0


func ticks_per_second() -> int:
	return 60


## Advance the source by n fixed ticks (observer time controls).
func advance(_n: int) -> void:
	pass


## Recompute tile classes from the source; returns the number of tiles that changed.
func refresh_terrain() -> int:
	return 0


## Rebuild e_* arrays and evidence from the source.
func snapshot() -> void:
	pass


func species_keys() -> Array:
	return []


func species_label(_key: String) -> String:
	return _key


## Inspector data for an entity (live or archived). Empty when unknown.
func entity_info(_id: int) -> Dictionary:
	return {}


func entity_alive(_id: int) -> bool:
	return false


## Tile inspection: the actual values behind a tile.
func tile_info(_x: int, _y: int) -> Dictionary:
	return {}


## Committed events involving an entity, oldest first: [{t, text}]
func history(_id: int) -> Array:
	return []


## Recent significant events (global chronicle), oldest first.
func chronicle() -> Array:
	return []


# ---- overlays: name -> {label, legend: [[color_name, text]], note} or absent when unsupported
func overlays() -> Dictionary:
	return {}


## Per-tile overlay tier (-1 = draw nothing). Population is bucketed by the renderer.
func overlay_tier(_name: String, _x: int, _y: int) -> int:
	return -1


## Territory claims: [{id, tx, ty, r_tiles}]
func claims() -> Array:
	return []


## Living animals of one species per bucket x bucket block (from the current snapshot).
func population_counts(sp: String, bucket: int) -> PackedInt32Array:
	var bw = int(ceil(float(w) / bucket))
	var bh = int(ceil(float(h) / bucket))
	var out := PackedInt32Array()
	out.resize(bw * bh)
	out.fill(0)
	for i in e_id.size():
		if e_sp[i] == sp:
			out[(e_ty[i] / bucket) * bw + e_tx[i] / bucket] += 1
	return out


## Discrete tier of value v for ascending thresholds, with a hysteresis band: moving
## up past threshold t needs v >= t + hyst, moving down needs v < t - hyst. cur = 255
## means no previous tier. Several tiers can be crossed in one update.
static func tier_with_hysteresis(v: float, thr: Array, cur: int, hyst: float) -> int:
	var raw = 0
	for t in thr:
		if v >= t:
			raw += 1
	if cur == 255 or raw == cur:
		return raw
	var nt = cur
	if raw > cur:
		while nt < raw and v >= thr[nt] + hyst:
			nt += 1
	else:
		while nt > raw and v < thr[nt - 1] - hyst:
			nt -= 1
	return nt


static func population_tier(n: int) -> int:
	if n <= 0:
		return -1
	return 0 if n == 1 else (1 if n <= 3 else (2 if n <= 7 else 3))


## Timestamp text for an event time (same units as sim_time()).
func format_time(t: float) -> String:
	var s = int(floor(maxf(0.0, t)))
	return "%02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


func time_text() -> String:
	var s = int(floor(sim_time()))
	return "%02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
