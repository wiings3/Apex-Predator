class_name Relations
extends RefCounted
## Read-only queries over the relationship catalog (Species Instincts Spec 3).
## Parsed once into per-pair records; lookups are dictionary reads keyed by species.
## Neutral never disables collision, self-defence or alarm investigation.

const PREY := 1
const COND := 2
const THREAT := 4
const THREAT_NEAR := 8
const THREAT_WATER := 16
const THREAT_BIGGER := 32
const COMP := 64
const SOCIAL := 128
const DEFEND := 256

static var catalog: RelationshipCatalog
static var _rec: Dictionary = {}       # obs -> {tgt -> [flags, conds:PackedStringArray]}
static var errors: Array = []


static func load_catalog(c: RelationshipCatalog = null) -> void:
	catalog = c if c else load("res://resources/balance/relationships.tres")
	_rec.clear()
	errors.clear()
	for k in catalog.pairs.keys():
		var parts = String(k).split(">")
		if parts.size() != 2:
			errors.append("bad pair key %s" % k)
			continue
		var f = 0
		var conds = PackedStringArray()
		for tok in String(catalog.pairs[k]).split("|", false):
			tok = tok.strip_edges()
			if tok.begins_with("cond_prey:"):
				f |= COND
				conds = tok.substr(10).split(",", false)
				continue
			match tok:
				"neutral": pass
				"prey": f |= PREY
				"threat": f |= THREAT
				"threat_near": f |= THREAT_NEAR
				"threat_water": f |= THREAT_WATER
				"threat_bigger": f |= THREAT_BIGGER
				"comp": f |= COMP
				"social": f |= SOCIAL
				"defend": f |= DEFEND
				_: errors.append("unknown flag %s in %s" % [tok, k])
		var obs = StringName(parts[0])
		if not _rec.has(obs):
			_rec[obs] = {}
		_rec[obs][StringName(parts[1])] = [f, conds]


static func ready() -> bool:
	return catalog != null


## Developer validation (spec 1.1, S29): every ordered pair of `enabled` species has an
## entry, every flag parses, and every enabled species has a usable profile.
static func validate(enabled: Array, profiles: Dictionary) -> Array:
	if catalog == null:
		load_catalog()
	var bad: Array = errors.duplicate()
	for o in enabled:
		for t in enabled:
			if not catalog.pairs.has("%s>%s" % [o, t]):
				bad.append("missing relationship %s>%s" % [o, t])
	for sp in enabled:
		var p: SpeciesProfile = profiles.get(String(sp))
		if p == null:
			bad.append("no profile for %s" % sp)
			continue
		if p.body == &"":
			bad.append("%s: body class unset" % sp)
		if p.modes.is_empty():
			bad.append("%s: no movement modes" % sp)
		if p.routine_terrain.is_empty():
			bad.append("%s: no routine terrain" % sp)
		if p.color == &"":
			bad.append("%s: no palette colour" % sp)
		for s in p.strategies:
			if not s in ["bank_ambush", "water_intercept", "wade_strike", "aquatic_pursuit", "short_pursuit", "group_pursuit", "stalk", "scavenge", "hop_strike"]:
				bad.append("%s: unknown strategy %s" % [sp, s])
			if s != "scavenge" and p.attack_damage <= 0.0 and p.bite_damage <= 0.0:
				bad.append("%s: strategy %s without an attack" % [sp, s])
		for e in p.escapes:
			if e == "fly" and not "flight" in p.modes:
				bad.append("%s: fly escape without flight mode" % sp)
	return bad


static func flags(obs: Animal, tgt: Animal) -> int:
	var r = _rec.get(obs.species)
	if r == null:
		return 0
	var e = r.get(tgt.species)
	return int(e[0]) if e != null else 0


static func _conds(obs: Animal, tgt: Animal) -> PackedStringArray:
	var r = _rec.get(obs.species)
	if r == null:
		return PackedStringArray()
	var e = r.get(tgt.species)
	return e[1] if e != null else PackedStringArray()


## Distance from the wet edge (0 inside water).
static func shore_dist(p: Vector2) -> float:
	return maxf(0.0, absf(TerrainQuery.lateral(p)) - TerrainQuery.wet_half(p.y))


static func cond_ok(obs: Animal, tgt: Animal, c: String) -> bool:
	match c:
		"grounded":
			return not tgt.airborne
		"near_water":
			return shore_dist(tgt.global_position) <= 24.0
		"in_water":
			return TerrainQuery.is_water(tgt.global_position)
		"vulnerable":
			return tgt.hp_frac() < 0.5 or tgt.exhausted or tgt.is_held()
		"group":
			return SpeciesKit.allies_near(obs, 90.0) >= 1
		"close":
			return obs.global_position.distance_to(tgt.global_position) <= 30.0
		"smaller":
			return tgt.radius < obs.radius * 0.8
	return false


## 0 = not food, 1 = routine prey, 2 = conditional prey whose conditions hold now.
## The observer's hunger never changes this (spec 4.1: desperation cannot override).
static func live_food(obs: Animal, tgt: Animal) -> int:
	var f = flags(obs, tgt)
	if f & PREY:
		return 1
	if f & COND:
		for c in _conds(obs, tgt):
			if not cond_ok(obs, tgt, c):
				return 0
		return 2
	return 0


## Is `tgt` a threat to `obs` right now (observed state only)?
static func is_threat(obs: Animal, tgt: Animal) -> bool:
	var f = flags(obs, tgt)
	if f & THREAT:
		return true
	var d = obs.global_position.distance_to(tgt.global_position)
	var dr = obs.profile.danger_radius if obs.profile else 60.0
	if (f & THREAT_NEAR) and d <= dr * 0.5:
		return true
	if (f & THREAT_WATER) and shore_dist(tgt.global_position) <= 24.0 and d <= dr:
		return true
	if (f & THREAT_BIGGER) and tgt.radius > obs.radius * 1.2:
		return true
	return false


static func has(obs: Animal, tgt: Animal, flag: int) -> bool:
	return flags(obs, tgt) & flag != 0


static func carrion_ok(obs: Animal, table_key: String) -> bool:
	if obs.profile == null:
		return false
	if obs.is_croc():
		return true   # existing crocodile scavenging rules (all bodies)
	return table_key in obs.profile.carrion
