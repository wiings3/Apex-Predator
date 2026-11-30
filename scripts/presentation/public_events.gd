class_name PublicEvents
extends RefCounted
## Splits a canonical ecology event into its externally observable part (Addendum 1.1).
## The presentation layer only ever sees the result of public(): needs, utility, HP,
## damage amounts, thirst/hunger and other hidden motives are stripped here.

const COMMON := ["ev", "t", "kind", "cause_ev", "x", "y"]
const FIELDS := {
	"activity": ["id", "sp", "to", "from", "group"],
	"alarm": ["from", "sp", "threat"],
	"kill": ["id", "sp", "by", "by_sp"],
	"contest": ["id", "vs", "why", "body"],
	"growth": ["id", "to"],
	"spawn": ["id", "sp", "gate", "group"],
	"depart": ["id", "sp", "gate"],
	"portion_eaten": ["body", "eater", "sp", "left"],
	"corpse_removed": ["body"],
	"attack_hit": ["by", "target", "kind"],
	"grapple": ["holder", "victim"],
	"grapple_end": ["holder", "victim", "victim_sp", "reason"],
	"lunge": ["id", "sp", "sub"],
	"bite": ["id", "sp", "hit", "target"],
	"injured": ["id", "sp"],
	"investigate": ["id", "sp"],
	"drink_started": ["id", "sp", "site"],
	"territory_claim": ["id"],
	"territory_lost": ["id"],
}


static func public(e: Dictionary) -> Dictionary:
	var k = String(e.get("kind", ""))
	if not FIELDS.has(k):
		return {}
	var out = {}
	for f in COMMON:
		if e.has(f):
			out[f] = e[f]
	for f in FIELDS[k]:
		if e.has(f):
			out[f] = e[f]
	return out
