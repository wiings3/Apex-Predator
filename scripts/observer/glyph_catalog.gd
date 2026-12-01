class_name GlyphCatalog
extends Resource
## Editable glyph catalog (Natural History Sandbox visual spec, "Glyph catalog").
## Maps terrain / evidence / species keys to an 8x8 mask and one palette colour.
## The atlas is built from these masks at native resolution (10x10 cells: centred
## 8x8 mask, one pixel of padding) and only ever sampled with nearest filtering.
## A missing key draws the explicit fallback glyph and is logged once.

@export var cell: int = 10
@export var mask_size: int = 8
@export var palette: Dictionary = {}     # name -> Color
@export var glyphs: Dictionary = {}      # key -> {"color": palette name, "mask": PackedStringArray(8), "note"}

var atlas: ImageTexture
var _index: Dictionary = {}              # key -> atlas cell (mirrored copy at +1)
var _colors: Dictionary = {}             # key -> Color
var _missing: Dictionary = {}            # keys already reported
var missing_log: Array = []              # keys that fell back (tests read this)
var _built: bool = false


## Build the atlas once. Cells are laid out in one row: [key, key mirrored, ...].
func build() -> void:
	if _built:
		return
	_built = true
	var keys = glyphs.keys()
	keys.sort()
	if not keys.has("fallback"):
		keys.append("fallback")
		glyphs["fallback"] = {"color": "alert", "mask": PackedStringArray(["########", "#......#", "#......#", "#......#", "#......#", "#......#", "#......#", "########"])}
	var n = keys.size() * 2
	var img = Image.create(n * cell, cell, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pad = (cell - mask_size) / 2
	for i in keys.size():
		var k: String = keys[i]
		var rows: PackedStringArray = glyphs[k]["mask"]
		for y in mask_size:
			var r: String = rows[y] if y < rows.size() else ""
			for x in mask_size:
				if x < r.length() and r[x] == "#":
					img.set_pixel(i * 2 * cell + pad + x, pad + y, Color.WHITE)
					img.set_pixel((i * 2 + 1) * cell + pad + (mask_size - 1 - x), pad + y, Color.WHITE)
		_index[k] = i * 2
		_colors[k] = palette.get(String(glyphs[k].get("color", "light")), Color.WHITE)
	atlas = ImageTexture.create_from_image(img)


func has_glyph(key: String) -> bool:
	return glyphs.has(key)


## Atlas cell for a key (mirrored = facing left). Unknown keys use the fallback, logged once.
func cell_of(key: String, mirrored: bool = false) -> int:
	if not _built:
		build()
	var i = _index.get(key, -1)
	if i < 0:
		if not _missing.has(key):
			_missing[key] = true
			missing_log.append(key)
			push_warning("GlyphCatalog: no glyph for '%s'; drawing the debug fallback" % key)
		i = _index["fallback"]
		return i
	return i + (1 if mirrored else 0)


func color_of(key: String) -> Color:
	if not _built:
		build()
	return _colors.get(key, palette.get("alert", Color.RED))


## Inherited colour variants drawn from the same fixed palette (no new colours):
## albino animals are drawn in the pale "light" entry; melanistic animals use the
## darker neighbour of their role colour.
const MELANIC_OF := {"herbivore": "dry", "predator": "alert", "aquatic": "shallows", "croc": "grass", "light": "rock"}


func variant_color(key: String, albino: bool, melanic: bool) -> Color:
	if not _built:
		build()
	if albino:
		return palette.get("light", Color.WHITE)
	if melanic:
		var role = String(glyphs.get(key, {}).get("color", ""))
		return palette.get(MELANIC_OF.get(role, "rock"), Color.GRAY)
	return color_of(key)


func pal(name: String) -> Color:
	return palette.get(name, Color.MAGENTA)


## Source rect of an atlas cell.
func src(cell_index: int) -> Rect2:
	return Rect2(cell_index * cell, 0, cell, cell)


## Mask pixel count (tests: every glyph has a visible, non-empty mask).
func mask_pixels(key: String) -> int:
	var n = 0
	for r in glyphs[key]["mask"]:
		n += r.count("#")
	return n
