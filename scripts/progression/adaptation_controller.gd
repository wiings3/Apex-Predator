class_name AdaptationController
extends RefCounted
## Player-only adaptation selection and modifier lookup (spec 8.2).

var pool: Array[AdaptationData] = []
var selected: Array[AdaptationData] = []
var rng: RandomNumberGenerator


func _init(p_pool: Array[AdaptationData], p_rng: RandomNumberGenerator) -> void:
	pool = p_pool
	rng = p_rng


func has(id: StringName) -> bool:
	for a in selected:
		if a.id == id:
			return true
	return false


func remaining() -> Array[AdaptationData]:
	var out: Array[AdaptationData] = []
	for a in pool:
		if not has(a.id):
			out.append(a)
	return out


## Three distinct, uniformly random, unselected adaptations.
func roll_offer(count: int = 3) -> Array[AdaptationData]:
	var rem = remaining()
	var out: Array[AdaptationData] = []
	for i in mini(count, rem.size()):
		var j = rng.randi_range(0, rem.size() - 1)
		out.append(rem[j])
		rem.remove_at(j)
	return out


func select(a: AdaptationData) -> bool:
	if has(a.id):
		return false
	selected.append(a)
	return true


## Sum of percentage bonuses for one base stat.
func stat_pct(stat: String) -> float:
	var t = 0.0
	for a in selected:
		t += float(a.stat_pct.get(stat, 0.0))
	return t


## Action multiplier/override (each adaptation appears once, so no compounding).
func action_value(key: StringName, default_value: float) -> float:
	for a in selected:
		if a.action.has(String(key)):
			return float(a.action[String(key)])
	return default_value


func names() -> PackedStringArray:
	var out = PackedStringArray()
	for a in selected:
		out.append(a.display_name)
	return out
