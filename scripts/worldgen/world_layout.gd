class_name WorldLayout
extends RefCounted
## Pure generated world data (Procedural World Spec 3-5). Built by WorldGenerator,
## read by TerrainQuery, HabitatMap, Ecosystem population and the renderer.

class SiteDef:
	extends RefCounted
	var id: String = ""             # stable: "b<band>_<side>_<kind><n>"
	var kind: StringName
	var pos: Vector2
	var radius: float
	var side: int                   # -1 west, +1 east, 0 river
	var band: int
	var footprint: float = 1.0      # fraction of the nominal area in compatible terrain

var seed_text: String = ""
var generation_version: int = 1
var world_attempt: int = 0
var static_attempt: int = 0
var profile: StringName = &"meander"   # meander | basin
var anchors: PackedVector2Array = PackedVector2Array()   # (y, x) -> stored as Vector2(x, y)
var widths: PackedFloat32Array = PackedFloat32Array()
var basin: Vector3 = Vector3.ZERO                         # (centre y, half length, added width)
var shallow_band: float = 24.0
var band_y0: PackedFloat32Array = PackedFloat32Array()    # band pixel bounds
var band_y1: PackedFloat32Array = PackedFloat32Array()

var sites: Array = []           # SiteDef, stable order
var reeds: Array[Rect2] = []
var sandbanks: PackedVector2Array = PackedVector2Array()
var gates: Array = []           # {name, pos, inward, water, side}
var boss_home: Vector2
var rival_homes: PackedVector2Array = PackedVector2Array()
var territory_sites: PackedVector2Array = PackedVector2Array()
var fish_schools: Array = []    # {band, anchor}
var herds: Array = []           # {species, band, side, center, home}
var grass_stock: PackedFloat32Array = PackedFloat32Array()    # seeded starting stocks (site order)
var aquatic_stock: PackedFloat32Array = PackedFloat32Array()

var errors: PackedStringArray = PackedStringArray()   # static validation failures
var stats: Dictionary = {}                            # measured raster values


func sites_of(kind: StringName) -> Array:
	var out = []
	for s in sites:
		if s.kind == kind:
			out.append(s)
	return out


func band_of(y: float) -> int:
	for b in band_y0.size():
		if y < band_y1[b]:
			return b
	return band_y0.size() - 1


## Terrain digest: anchors, widths, basin and the rasterized tile grid.
func terrain_digest(grid: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(var_to_str([profile, anchors, widths, basin]).to_utf8_buffer())
	ctx.update(grid)
	return ctx.finish().hex_encode().substr(0, 16)


func summary() -> Dictionary:
	return {"seed": seed_text, "profile": String(profile), "world_attempt": world_attempt, "static_attempt": static_attempt,
		"anchors_x": Array(anchors).map(func(v): return int(v.x)), "widths": Array(widths).map(func(w): return int(w)),
		"basin": [int(basin.x), int(basin.y), int(basin.z)], "boss_home": [int(boss_home.x), int(boss_home.y)]}
