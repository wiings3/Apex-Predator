class_name WorldGenConfig
extends Resource
## Editable generation/validation parameters (Procedural World Spec 3-9).
## Initial implementation values, not playtested tuning.

@export var generation_version: int = 1
@export var simulation_version: int = 1

# ---- map (3.1)
@export var world_size: Vector2 = Vector2(1280, 896)
@export var tile: int = 8

# ---- profiles (3.2)
@export var meander_weight: float = 0.7

# ---- main channel (3.3)
@export var anchor_ys: PackedFloat32Array = PackedFloat32Array([0, 128, 256, 384, 512, 640, 768, 896])
@export var first_x_range: Vector2 = Vector2(520, 760)
@export var anchor_delta: float = 96.0
@export var anchor_x_clamp: Vector2 = Vector2(440, 840)
@export var min_excursion: float = 96.0
@export var meander_width_range: Vector2 = Vector2(160, 248)
@export var width_step: float = 32.0
@export var basin_base_range: Vector2 = Vector2(160, 208)
@export var basin_center_range: Vector2 = Vector2(288, 608)
@export var basin_half_len_range: Vector2 = Vector2(96, 160)
@export var basin_widen_range: Vector2 = Vector2(64, 104)
@export var max_wet_width: float = 296.0
@export var shallow_band: float = 24.0
@export var basin_min_gain: float = 48.0
@export var meander_min_range: float = 24.0

# ---- static validation (3.4)
@export var wet_coverage: Vector2 = Vector2(0.12, 0.23)
@export var row_wet_width: Vector2 = Vector2(152, 304)
@export var min_deep_width: float = 104.0
@export var min_shallow_strip: float = 16.0
@export var min_dry_side: float = 280.0
@export var river_length: Vector2 = Vector2(896, 1200)

# ---- habitats (4)
@export var band_rows: PackedInt32Array = PackedInt32Array([19, 19, 18, 19, 19, 18])
@export var grass_min_sep: float = 60.0
@export var footprint_min_frac: float = 0.8
@export var aquatic_min_sep: float = 48.0
@export var deep_min_sep: float = 48.0
@export var drink_route_max: float = 340.0
@export var alt_drink_max: float = 480.0
@export var reed_size: Vector2 = Vector2(24, 16)
@export var sandbank_dist: Vector2 = Vector2(8, 32)
@export var candidates_per_site: int = 48

# ---- territories and gates (4.2)
@export var boss_home_radius: float = 135.0
@export var rival_min_sep: float = 140.0
@export var gate_corridor: float = 35.0
@export var land_gate_bands: PackedInt32Array = PackedInt32Array([0, 1, 4, 5])

# ---- retries (8.2)
@export var world_attempts: int = 4
@export var static_attempts: int = 16

# ---- warmup (6)
@export var warmup_ticks: int = 18000
@export var batch_ticks: int = 240
@export var batch_budget_ms: float = 25.0

# ---- post-warmup viability (8.1)
@export var min_fish: int = 8
@export var min_gazelle: int = 3
@export var min_zebra: int = 2
@export var min_grass_patches: int = 4
@export var min_aquatic_patches: int = 3
@export var min_patch_units: float = 5.0

# ---- player entry (7.1)
@export var entry_bands: int = 4
@export var entry_escape_len: float = 40.0
@export var entry_escape_sep_deg: float = 60.0
@export var entry_boss_home_pad: float = 24.0
@export var entry_boss_dist: float = 100.0
@export var entry_predator_dist: float = 65.0
@export var entry_attack_pad: float = 24.0
@export var entry_gate_dist: float = 32.0
@export var entry_min_water_reach: float = 120.0

# ---- wildlife roster (Species Instincts Spec 7.1, 11): "expanded" = every implemented
# species (approved for standard runs 2026-11-30); "baseline" = the original community;
# or a comma list of added species ids. Part of the config hash, recorded with the seed.
@export var roster: String = "expanded"

# ---- history (6.4)
@export var chronicle_cap: int = 2048


func config_hash() -> String:
	var parts: Array = []
	for p in get_property_list():
		if p["usage"] & PROPERTY_USAGE_STORAGE and p["name"] != "script" and not String(p["name"]).begins_with("resource_"):
			parts.append("%s=%s" % [p["name"], var_to_str(get(p["name"]))])
	return ("|".join(parts)).sha256_text().substr(0, 12)


## Test/tool helper: the shipped configuration with a shorter warmup.
static func quick(ticks: int) -> WorldGenConfig:
	var c: WorldGenConfig = load("res://resources/balance/world_gen.tres").duplicate()
	c.warmup_ticks = ticks
	return c
