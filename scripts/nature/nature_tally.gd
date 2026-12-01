class_name NatureTally
extends RefCounted
## Cumulative outcome counters for the Natural History simulation (research telemetry).
## The simulation only ever increments these; nothing in the simulation reads them, so
## they cannot change what happens. Telemetry readers keep their own previous copy and
## take differences, so no counter is ever reset.
##
## Counters record actual outcomes, not intentions: a hunt that starts is "hunt_start",
## a rush is "rush", a kill is "kill"; food is recorded when it is actually removed.

const DIET_PLANT := 0        # grass / browse removed from the landscape
const DIET_AQUATIC := 1      # aquatic food (fish / turtles feeding in water)
const DIET_INSECT := 2       # insects (frogs, omnivore share)
const DIET_FILTER := 3       # filter feeding in shallow lakes
const DIET_NURSE := 4        # milk / parental feeding
const DIET_X := 5            # extra columns before the per-prey-species columns

## abandoned hunt reasons
const AB_STALK_TIMEOUT := 0  # never got close enough to rush
const AB_TARGET_GONE := 1    # target died / left / vanished before the strike
const AB_UNREACHABLE := 2    # prey moved onto ground the hunter cannot follow (water, air)
const AB_RUSH_FAILED := 3    # rush did not end in a kill (outrun, broke free)
const AB_DISTRACTED := 4     # hunter broke off for fire / thirst / a threat
const AB_N := 5
const AB_WORD := ["stalk timed out", "target gone", "unreachable", "rush failed", "broke off"]

var S: int = 0
var NC: int = 0
var births := PackedInt32Array()          # live births (children actually created)
var litters := PackedInt32Array()
var deaths := PackedInt32Array()
var arrivals := PackedInt32Array()        # admitted immigrants
var departures := PackedInt32Array()      # emigrants that left the map
var cause := PackedInt32Array()           # [si * NC + cause]
var conceptions := PackedInt32Array()
var miscarriages := PackedInt32Array()
var cap_blocked := PackedInt32Array()     # births blocked by the technical live cap (children not created)
var mate_no_partner := PackedInt32Array() # eligible female found no eligible male in range
var mate_approach := PackedInt32Array()   # female travelling toward a detected male
var hunt_start := PackedInt32Array()      # a target was chosen
var rush := PackedInt32Array()
var kill := PackedInt32Array()
var abandon := PackedInt32Array()         # [si * AB_N + reason]
var pp_attempt := PackedInt32Array()      # [pred * S + prey] rushes
var pp_kill := PackedInt32Array()         # [pred * S + prey]
var diet := PackedFloat32Array()          # [si * (DIET_X + S) + col]: energy gained (fraction of a full store)
var meat_eaten := PackedFloat32Array()    # [si]: kg of carcass removed
var carc_created: float = 0.0             # kg of meat put into carcasses
var carc_eaten: float = 0.0               # kg removed by feeding
var carc_decayed: float = 0.0             # kg lost to decay
var carc_n: int = 0
var cap_hits: int = 0
var cap_denied_entry: int = 0             # open-world admissions refused by the live cap (source not debited)


func setup(p_s: int, p_nc: int) -> void:
	S = p_s
	NC = p_nc
	for a in [births, litters, deaths, arrivals, departures, conceptions, miscarriages, cap_blocked, mate_no_partner, mate_approach, hunt_start, rush, kill, meat_eaten]:
		a.resize(S)
		a.fill(0)
	cause.resize(S * NC)
	cause.fill(0)
	abandon.resize(S * AB_N)
	abandon.fill(0)
	pp_attempt.resize(S * S)
	pp_attempt.fill(0)
	pp_kill.resize(S * S)
	pp_kill.fill(0)
	diet.resize(S * (DIET_X + S))
	diet.fill(0.0)


func add_diet(si: int, col: int, energy: float) -> void:
	if energy > 0.0:
		diet[si * (DIET_X + S) + col] += energy


func add_abandon(si: int, reason: int) -> void:
	abandon[si * AB_N + reason] += 1


## A deep copy of every counter (telemetry takes differences between snapshots).
func snapshot() -> Dictionary:
	return {
		"births": births.duplicate(), "litters": litters.duplicate(), "deaths": deaths.duplicate(),
		"arrivals": arrivals.duplicate(), "departures": departures.duplicate(), "cause": cause.duplicate(),
		"conceptions": conceptions.duplicate(), "miscarriages": miscarriages.duplicate(), "cap_blocked": cap_blocked.duplicate(),
		"mate_no_partner": mate_no_partner.duplicate(), "mate_approach": mate_approach.duplicate(), "hunt_start": hunt_start.duplicate(), "rush": rush.duplicate(),
		"kill": kill.duplicate(), "abandon": abandon.duplicate(), "pp_attempt": pp_attempt.duplicate(), "pp_kill": pp_kill.duplicate(),
		"diet": diet.duplicate(), "meat_eaten": meat_eaten.duplicate(),
		"carc_created": carc_created, "carc_eaten": carc_eaten, "carc_decayed": carc_decayed, "carc_n": carc_n, "cap_hits": cap_hits, "cap_denied_entry": cap_denied_entry,
	}


## b - a for every counter.
static func diff(a: Dictionary, b: Dictionary) -> Dictionary:
	var out = {}
	for k in b:
		var vb = b[k]
		var va = a.get(k)
		if vb is PackedInt32Array:
			var r := PackedInt32Array()
			r.resize(vb.size())
			for i in vb.size():
				r[i] = vb[i] - (va[i] if va != null and i < va.size() else 0)
			out[k] = r
		elif vb is PackedFloat32Array:
			var r := PackedFloat32Array()
			r.resize(vb.size())
			for i in vb.size():
				r[i] = vb[i] - (va[i] if va != null and i < va.size() else 0.0)
			out[k] = r
		else:
			out[k] = vb - (va if va != null else 0)
	return out
