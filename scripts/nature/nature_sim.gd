class_name NatureSim
extends RefCounted
## Natural History Sandbox: the living world. Owns the landscape (NatureLand) and every
## animal, stored as parallel packed arrays (no scene node per animal), so a 256x256
## world can hold thousands of animals. Each animal is born (or is a founder), ages,
## eats, drinks, flees, hunts, mates, gives birth and dies; every birth records its
## parents, so the lineage graph is real and survives the death of its members.
##
## Behaviour is decided from the animal's own state and its surroundings; nothing here
## scripts a population outcome. One fixed tick = 1/ticks_per_day of a day. Decisions
## are staggered (each animal thinks every few ticks); movement, eating and metabolism
## run every tick. All randomness comes from seeded streams and the iteration order is
## fixed, so the same seed and the same number of ticks give the same world, whether
## or not anything is observing it.

enum K { GRAZER, BROWSER, MIXED, CARNIVORE, SCAVENGER, OMNIVORE, FISH, FILTER, INSECTIVORE }
enum HB { LAND, WATER, AMPHI, AIR }
enum ST { IDLE, WANDER, GRAZE, DRINK, FLEE, HUNT, EAT, REST, FOLLOW, TRAVEL, SWIM, SOAR, STALK }
const ST_WORD := ["idle", "wandering", "grazing", "drinking", "fleeing", "hunting", "feeding on a carcass", "resting", "following", "travelling", "swimming", "soaring", "stalking"]
const KIND_KEYS := ["grazer", "browser", "mixed", "carnivore", "scavenger", "omnivore", "fish", "filter", "insectivore"]
const HAB_KEYS := ["land", "water", "amphibious", "air"]
const SOCIAL_KEYS := ["solitary", "herd", "pack", "school", "pair", "loose"]
enum C { NONE, PREDATION, STARVATION, THIRST, OLD_AGE, STRANDED, FIRE, INJURY, ORPHANED, DROWNED, DISEASE }
const CAUSE_WORD := ["", "predation", "starvation", "thirst", "old age", "stranded as the water receded", "fire", "injuries", "orphaned", "drowned", "disease"]
const CELL := 8                     # spatial grid cell, tiles
const AQ_PER_TILE := 0.08           # fish a wet tile feeds fully
const ANG_C := [1.0, 0.764842, 0.764842, 0.169967, 0.169967]
const ANG_S := [0.0, 0.644218, -0.644218, 0.98545, -0.98545]
const BREED := {"wet": 0, "rains": 1, "any": 2}
## Days of water need met by one full meal of meat (F3, provisional).
const MEAT_WATER_DAYS := 2.0
const TERR_R := {"lion": 16.0, "leopard": 9.0, "croc": 6.0, "fisheagle": 7.0}

var cfg: NatureConfig
var land: NatureLand
var tab: NatureSpeciesTable
var seed_text: String
var tpd: int = 20

# ---- species parameters (index = species id)
var S: int = 0
var keys := PackedStringArray()
var sdata: Array = []
var p_mass := PackedFloat32Array()
var p_sprint := PackedFloat32Array()
var p_cruise := PackedFloat32Array()
var p_life := PackedFloat32Array()
var p_mature := PackedFloat32Array()
var p_gest := PackedFloat32Array()
var p_inter := PackedFloat32Array()
var p_intake := PackedFloat32Array()
var p_thirst := PackedFloat32Array()
var p_sense := PackedFloat32Array()
var p_cost := PackedFloat32Array()
var p_wean := PackedFloat32Array()
var p_def := PackedFloat32Array()
var p_terr := PackedFloat32Array()
var p_kind := PackedInt32Array()
var p_hab := PackedInt32Array()
var p_social := PackedInt32Array()
var p_think := PackedInt32Array()
var p_lmin := PackedInt32Array()
var p_lmax := PackedInt32Array()
var p_gmax := PackedInt32Array()
var p_breed := PackedInt32Array()
var p_scav := PackedByteArray()
var p_haspred := PackedByteArray()
var p_swim := PackedFloat32Array()     # amphibious speed factor in water (0 = none)
var p_walk := PackedFloat32Array()     # amphibious speed factor on land
var p_hthr := PackedFloat32Array()     # energy below which the animal looks for food
var p_whunt := PackedByteArray()       # hunts along the water's edge
var p_climber := PackedByteArray()      # can use rock / mountain tiles at full speed
var p_ambush := PackedByteArray()       # waits and strikes instead of chasing
var p_travel := PackedFloat32Array()    # purposeful travel speed (tiles per tick)
var p_mealk := PackedFloat32Array()     # meat that fills the stomach = mealk * mass^0.75 (cold-blooded: less)
var eats := PackedByteArray()          # [pred * S + prey]: 0 no, 1 any, 2 juveniles / weak only
var biome_w: Array = []                # per species PackedFloat32Array(9)

# ---- animals (slot arrays)
var n: int = 0                         # slots in use (high-water mark)
var a_id := PackedInt32Array()
var a_sp := PackedInt32Array()
var a_sex := PackedByteArray()         # 0 female, 1 male
var a_alive := PackedByteArray()
var a_state := PackedInt32Array()
var a_tgt := PackedInt32Array()        # hunt / follow target id
var a_group := PackedInt32Array()
var a_mother := PackedInt32Array()
var a_think := PackedInt32Array()      # ticks until next decision
var a_timer := PackedInt32Array()      # ticks left in the current action
var a_x := PackedFloat32Array()
var a_y := PackedFloat32Array()
var a_tx := PackedFloat32Array()
var a_ty := PackedFloat32Array()
var a_age := PackedFloat32Array()      # days
var a_energy := PackedFloat32Array()
var a_hydr := PackedFloat32Array()
var a_health := PackedFloat32Array()
var a_preg := PackedFloat32Array()     # days left, < 0 = not pregnant
var a_mate := PackedInt32Array()       # father of the current pregnancy
var a_lastb := PackedFloat32Array()    # day of last birth
var a_gsize := PackedFloat32Array()     # expressed size multiplier (cached from genotype)
var a_gspeed := PackedFloat32Array()    # expressed speed multiplier
var a_gdry := PackedFloat32Array()      # expressed drought-tolerance multiplier
var a_ph := PackedFloat32Array()        # [slot * 9 + locus] expressed multipliers (1.0 = species baseline)
var a_sprint := PackedFloat32Array()    # sprint multiplier: speed x (1 - 0.25 d_metabolism)
var a_mat := PackedFloat32Array()       # this animal's maturity age, days (longevity locus)
var a_col := PackedByteArray()          # inherited coloration shown (0 normal, 1 albino, 2 melanistic)
var a_hx := PackedFloat32Array()       # home (territory centre)
var a_sdir := PackedFloat32Array()     # heading of a long search (correlated walk)
var a_hy := PackedFloat32Array()
var a_wx := PackedFloat32Array()       # remembered water
var a_wy := PackedFloat32Array()
var a_region := PackedInt32Array()
var a_face := PackedByteArray()        # 1 = facing left
var a_carc := PackedInt32Array()       # carcass index being eaten
var a_cf := PackedFloat32Array()       # metabolic cost factor (size gene ^ 0.75)
var a_goal := PackedByteArray()        # 0 none, 1 food, 2 water, 3 carcass
var a_last := PackedInt32Array()       # tick of the last upkeep
var a_rush := PackedByteArray()        # 1 = this rush will end in a kill (rolled at its start)
var a_exit := PackedByteArray()        # open worlds: 1 + edge this travel leads out across, 0 = none
var free_slots := PackedInt32Array()
var slot_of: Dictionary = {}           # id -> slot (living animals)
var dead_slots := PackedInt32Array()   # freed at the end of the tick

# ---- records: one entry per id ever (index = id), kept after death
var r_sp := PackedInt32Array([-1])
var r_sex := PackedByteArray([0])
var r_mother := PackedInt32Array([0])
var r_father := PackedInt32Array([0])
var r_gen := PackedInt32Array([0])
var r_birth := PackedFloat32Array([0.0])   # day (founders: day 0 minus their age)
var r_death := PackedFloat32Array([-1.0])
var r_cause := PackedByteArray([0])
var r_killer := PackedInt32Array([0])
var r_founder := PackedByteArray([0])
var r_region := PackedInt32Array([-1])     # where born / founded
var r_al := PackedFloat32Array()          # [id * 18 + 2 * locus + 0/1] alleles, fixed at conception
var r_cos := PackedByteArray([0])          # cosmetic genotype bits (NatureGenetics.ALB_* / MEL_*)
var preg_store: Dictionary = {}            # mother id -> {father, n, al: PackedFloat32Array, cos: PackedByteArray}
var gen: NatureGenetics
var rng_gen := RandomNumberGenerator.new()  # inheritance stream
var rng_fgen := RandomNumberGenerator.new() # founder / immigrant genotype stream
var variant_seen: Dictionary = {}          # "species:color" -> first id (chronicle "first" notices once per world)
var kids: Dictionary = {}                  # id -> Array[int]
var r_exit := PackedFloat32Array([-1.0])   # day the animal left the map (open worlds), -1 = never
var r_dx := PackedFloat32Array([0.0])      # where it died / left
var r_dy := PackedFloat32Array([0.0])
var r_dage := PackedFloat32Array([0.0])    # age (days) at death / departure
var r_peak := PackedFloat32Array([0.0])    # observed peak body mass, kg (updated daily while alive)
var hist: Dictionary = {}                  # id -> Array[{t, kind, text, ids}]
const HIST_CAP := 60

# ---- groups
var g_leader: Dictionary = {}              # group id -> leader id
var next_group: int = 1
var g_moved: Dictionary = {}               # group id -> day its last migration was reported

# ---- carcasses
var carc: Array = []                       # {id (dead animal), sp, x, y, meat, mass, day}

# ---- time and bookkeeping
var tick: int = 0
var next_id: int = 1
var history_rev: int = 0                    # bumped by every birth, arrival, death and departure (lineage caches)
var rng := RandomNumberGenerator.new()      # behaviour
var rng_life := RandomNumberGenerator.new() # births, genes, ageing
var events: Array = []                      # committed this tick (drained by the adapter)
var births_total: int = 0
var deaths_total: int = 0
var deaths_by: PackedInt32Array = PackedInt32Array()
var season_births: PackedInt32Array = PackedInt32Array()
var season_deaths: PackedInt32Array = PackedInt32Array()
var season_cause: PackedInt32Array = PackedInt32Array()
var pop := PackedInt32Array()               # living per species
var pop_peak := PackedInt32Array()          # all-time maximum (actual, updated on every arrival / birth)
var pop_peak_day := PackedFloat32Array()
var pop_low := PackedInt32Array()           # all-time minimum since founding (actual)
var pop_low_day := PackedFloat32Array()
var pop_seasons: Array = []                 # [{day, counts}] every season, all time (reduced resolution)
var pop_years: Array = []                   # [{day, counts}] every year, all time
const FINE_YEARS := 5                       # 5-day samples kept for the most recent years
var pop_samples: Array = []                 # [{day, counts: PackedInt32Array}]
var cap_reached: bool = false
var extinct := PackedByteArray()           # no living members on the map right now
var ext_day := PackedFloat32Array()         # day the species last disappeared from the map (-1 = never)
var ext_last := PackedInt32Array()          # last individual's id at that moment
var boundary: NatureBoundary = null         # open worlds only
var rng_bnd := RandomNumberGenerator.new()  # boundary exchange stream
const SCHEMA_VERSION := 2
var stat: Dictionary = {}                  # dev counters: "<species>:<what>" -> n
var tally := NatureTally.new()             # research counters (write-only from the simulation)

# ---- spatial grid (rebuilt every tick)
var GW: int = 0
var GH: int = 0
var g_head := PackedInt32Array()
var g_next := PackedInt32Array()
var g_aq := PackedInt32Array()         # aquatic feeders per cell (this tick)
var g_fr := PackedInt32Array()         # insect eaters per cell (this tick)


func _init(p_cfg: NatureConfig, p_seed: String, p_tab: NatureSpeciesTable = null) -> void:
	cfg = p_cfg
	seed_text = p_seed
	tab = p_tab if p_tab else load("res://resources/nature/species.tres")
	tpd = cfg.ticks_per_day
	land = NatureLand.new(cfg, seed_text)
	rng = land.rng("behaviour")
	rng_life = land.rng("life")
	rng_bnd = land.rng("boundary")
	rng_gen = land.rng("genetics")
	rng_fgen = land.rng("founder_genetics")
	gen = NatureGenetics.new(rng_gen, cfg)
	r_al.resize(NatureGenetics.A)
	r_al.fill(1.0)
	_load_species()


func _load_species() -> void:
	keys = tab.order
	S = keys.size()
	for arr in [p_mass, p_sprint, p_cruise, p_life, p_mature, p_gest, p_inter, p_intake, p_thirst, p_sense, p_cost, p_wean, p_def, p_terr]:
		arr.resize(S)
	for arr in [p_kind, p_hab, p_social, p_think, p_lmin, p_lmax, p_gmax, p_breed]:
		arr.resize(S)
	p_scav.resize(S)
	p_haspred.resize(S)
	p_climber.resize(S)
	p_swim.resize(S)
	p_hthr.resize(S)
	p_whunt.resize(S)
	p_walk.resize(S)
	p_ambush.resize(S)
	p_travel.resize(S)
	p_mealk.resize(S)
	eats.resize(S * S)
	eats.fill(0)
	for i in S:
		var d: Dictionary = tab.table[keys[i]]
		sdata.append(d)
		p_mass[i] = d["mass"]
		p_sprint[i] = d["sprint"]
		p_cruise[i] = d["cruise"]
		p_life[i] = d["life"]
		p_mature[i] = d["mature"]
		p_gest[i] = d["gest"]
		p_inter[i] = d["inter"]
		p_intake[i] = d["intake"]
		p_thirst[i] = d["thirst"]
		p_sense[i] = d["sense"]
		p_cost[i] = d["cost"]
		p_wean[i] = d["wean"]
		p_def[i] = d["defense"]
		p_terr[i] = TERR_R.get(keys[i], 0.0) if d["territorial"] else 0.0
		p_kind[i] = KIND_KEYS.find(d["kind"])
		p_hthr[i] = 0.9 if p_kind[i] in [K.GRAZER, K.BROWSER, K.MIXED, K.FILTER, K.INSECTIVORE, K.FISH] else 0.6
		p_hab[i] = HAB_KEYS.find(d["habitat"])
		p_social[i] = SOCIAL_KEYS.find(d["social"])
		p_think[i] = int(round(d["think"] * 1.6))
		p_lmin[i] = d["litter"][0]
		p_lmax[i] = d["litter"][1]
		p_gmax[i] = d["group"][1]
		p_breed[i] = BREED.get(d["breed"], 2)
		p_scav[i] = 1 if d["scav"] else 0
		p_climber[i] = 1 if keys[i] in ["ibex", "leopard", "baboon"] else 0
		p_swim[i] = 1.8 if keys[i] in ["croc", "turtle", "hippo"] else 0.0
		p_walk[i] = 1.0 if keys[i] == "hippo" else 0.6
		p_whunt[i] = 1 if keys[i] in ["heron", "fisheagle", "croc", "monitor"] else 0
		p_ambush[i] = 1 if d.get("ambush", false) else 0
		p_mealk[i] = {"croc": 0.12, "monitor": 0.3, "catfish": 0.3, "turtle": 0.3}.get(keys[i], 0.6)
		p_travel[i] = maxf(0.15, maxf(p_cruise[i] * 1.6, p_sprint[i] * 0.75))
		var bw := PackedFloat32Array()
		bw.resize(9)
		for b in d["biomes"]:
			bw[NatureLand.B[b]] = d["biomes"][b]
		biome_w.append(bw)
	for i in S:
		var prey: Dictionary = sdata[i]["prey"]
		for k in prey:
			var j = keys.find(k)
			if j >= 0:
				eats[i * S + j] = 2 if prey[k] == "juv" else 1
				p_haspred[j] = 1
	deaths_by.resize(C.size())
	season_births.resize(S)
	season_deaths.resize(S)
	season_cause.resize(C.size())
	pop.resize(S)
	pop_peak.resize(S)
	pop_peak_day.resize(S)
	pop_low.resize(S)
	pop_low_day.resize(S)
	extinct.resize(S)
	ext_day.resize(S)
	ext_day.fill(-1.0)
	ext_last.resize(S)
	tally.setup(S, C.size())


# =====================================================================================
# founding
# =====================================================================================
func generate() -> void:
	land.generate()
	GW = int(ceil(float(land.W) / CELL))
	GH = int(ceil(float(land.H) / CELL))
	g_head.resize(GW * GH)
	g_aq.resize(GW * GH)
	g_fr.resize(GW * GH)
	populate()
	if cfg.boundary_mode == "open":
		boundary = NatureBoundary.new(self, rng_bnd)
		boundary.setup()


func populate() -> void:
	var r = land.rng("founders")
	var area = float(land.N) / 65536.0
	for si in S:
		var want = int(round(float(sdata[si]["founders"]) * cfg.start_density * area))
		var placed = 0
		var guard = 0
		while placed < want and guard < want * 40:
			guard += 1
			var gmin = int(sdata[si]["group"][0])
			var gmax = int(sdata[si]["group"][1])
			var gsize = r.randi_range(gmin, gmax) if p_social[si] in [1, 2, 3] else (2 if p_social[si] == 4 else 1)
			gsize = mini(gsize, want - placed)
			var c = _sample_home(si, r)
			if c.x < 0:
				continue
			var gid = next_group if gsize > 1 else 0
			if gsize > 1:
				next_group += 1
			var made = 0
			for k in gsize:
				var p = c
				for t in 12:
					var q = c + Vector2(r.randf_range(-2.5, 2.5), r.randf_range(-2.5, 2.5))
					if q.x >= 0.0 and q.y >= 0.0 and q.x < land.W and q.y < land.H and _valid_home(si, int(q.x), int(q.y)):
						p = q
						break
				var age: float
				var juv = r.randf() < 0.18 and k > 0
				if juv:
					age = r.randf_range(0.05, 0.9) * p_mature[si]
				else:
					age = r.randf_range(p_mature[si], p_life[si] * 0.75)
				# solitary founders alternate sex across the species (a coin flip per animal
				# could found a species of one sex); the draw is kept so the stream is unchanged
				var coin = r.randi() % 2
				var sex = k % 2 if gsize > 1 else (placed + made) % 2
				var id = _spawn(si, p.x, p.y, sex, age, 0, 0, 0, gid, _founder_al(), _founder_cos())
				r_founder[id] = 1
				var s = slot_of[id]
				a_energy[s] = r.randf_range(0.65, 0.95)
				a_hydr[s] = r.randf_range(0.7, 1.0)
				if gid > 0 and made == 0:
					g_leader[gid] = id
				made += 1
			placed += made
	_rebuild_grid()
	_count_pop()
	for id in range(1, next_id):
		var c = NatureGenetics.color_of(r_cos[id])
		if c != NatureGenetics.COLOR_NORMAL and not variant_seen.has("%d:%d" % [r_sp[id], c]):
			variant_seen["%d:%d" % [r_sp[id], c]] = id
			_commit("first_variant", "A %s %s is among the founding animals: %s" % [NatureGenetics.COLOR_WORD[c].to_lower(), sdata[r_sp[id]]["name"].to_lower(), name_of(id)], [id], true, {"sp": r_sp[id]})
	for si in S:
		pop_peak[si] = pop[si]
		pop_low[si] = pop[si]
	_sample_pop()


func _sample_home(si: int, r: RandomNumberGenerator) -> Vector2:
	var bw: PackedFloat32Array = biome_w[si]
	var best = Vector2(-1, -1)
	var best_w = 0.0
	for t in 24:
		var x = r.randi_range(2, land.W - 3)
		var y = r.randi_range(2, land.H - 3)
		if not _valid_home(si, x, y):
			continue
		if p_thirst[si] >= 0.08 and land.near_d[y * land.W + x] > 16:
			continue
		var w = bw[land.biome[y * land.W + x]] * r.randf()
		if w > best_w:
			best_w = w
			best = Vector2(x + 0.5, y + 0.5)
	return best


func _valid_home(si: int, x: int, y: int) -> bool:
	if not land.inside(x, y):
		return false
	var i = y * land.W + x
	var w = land.water[i]
	match p_hab[si]:
		HB.WATER:
			return w > 0
		HB.AMPHI:
			return w > 0 or land.near_d[i] <= 1
		HB.AIR:
			return w < 2
		_:
			return w == 0 and (land.elev[i] < land.mountain_e or p_climber[si] == 1)


## Founder / immigrant genotypes come from their own seeded stream (unknown parents).
func _founder_al() -> PackedFloat32Array:
	var g = gen.rng
	gen.rng = rng_fgen
	var a = gen.founder_alleles()
	gen.rng = g
	return a


func _founder_cos() -> int:
	var g = gen.rng
	gen.rng = rng_fgen
	var c = gen.founder_cosmetic()
	gen.rng = g
	return c


## Create an animal and its permanent record. Returns its id.
func _spawn(si: int, x: float, y: float, sex: int, age: float, mother: int, father: int, generation: int, gid: int, al: PackedFloat32Array, cos: int) -> int:
	var s: int
	if free_slots.size() > 0:
		s = free_slots[free_slots.size() - 1]
		free_slots.resize(free_slots.size() - 1)
	else:
		s = n
		n += 1
		for arr in [a_id, a_sp, a_state, a_tgt, a_group, a_mother, a_think, a_timer, a_mate, a_region, a_carc, a_last]:
			arr.append(0)
		for arr in [a_x, a_y, a_tx, a_ty, a_age, a_energy, a_hydr, a_health, a_preg, a_lastb, a_gsize, a_gspeed, a_gdry, a_hx, a_hy, a_wx, a_wy, a_cf, a_sprint, a_mat, a_sdir]:
			arr.append(0.0)
		a_ph.resize(a_ph.size() + NatureGenetics.L)
		a_col.append(0)
		a_sex.append(0)
		a_alive.append(0)
		a_face.append(0)
		a_goal.append(0)
		a_rush.append(0)
		a_exit.append(0)
		g_next.append(-1)
	var id = next_id
	next_id += 1
	history_rev += 1
	a_id[s] = id
	a_sp[s] = si
	a_sex[s] = sex
	a_alive[s] = 1
	a_state[s] = ST.IDLE
	a_tgt[s] = 0
	a_group[s] = gid
	a_mother[s] = mother
	a_think[s] = (id * 7) % maxi(1, p_think[si])
	a_timer[s] = 0
	a_x[s] = x
	a_y[s] = y
	a_tx[s] = x
	a_ty[s] = y
	a_age[s] = age
	a_energy[s] = 0.8
	a_hydr[s] = 1.0
	a_health[s] = 1.0
	a_preg[s] = -1.0
	a_mate[s] = 0
	a_lastb[s] = -1e6
	_set_phenotype(s, si, al)
	a_col[s] = NatureGenetics.color_of(cos)
	a_hx[s] = x
	a_hy[s] = y
	a_sdir[s] = float((id * 2654435761) % 6283) * 0.001
	a_wx[s] = -1.0
	a_wy[s] = -1.0
	a_face[s] = 0
	a_carc[s] = -1
	a_goal[s] = 0
	a_last[s] = tick
	a_exit[s] = 0
	a_rush[s] = 0
	var ti = _tile(x, y)
	a_region[s] = land.region[ti]
	slot_of[id] = s
	r_sp.append(si)
	r_sex.append(sex)
	r_mother.append(mother)
	r_father.append(father)
	r_gen.append(generation)
	r_birth.append(day_f() - age)
	r_death.append(-1.0)
	r_cause.append(0)
	r_killer.append(0)
	r_founder.append(0)
	r_region.append(land.region[ti])
	r_exit.append(-1.0)
	r_dx.append(0.0)
	r_dy.append(0.0)
	r_dage.append(0.0)
	r_peak.append(_mass_s(s))
	r_al.append_array(al)
	r_cos.append(cos)
	return id


# =====================================================================================
# time
# =====================================================================================
func day_f() -> float:
	return float(tick) / tpd


var profile: bool = false
var prof: Dictionary = {"land": 0, "grid": 0, "think": 0, "act": 0, "meta": 0, "daily": 0}


func step() -> void:
	tick += 1
	var t0 = Time.get_ticks_usec() if profile else 0
	land.step()
	for e in land.events:
		_commit(e["kind"], e["text"], [], true)
	land.events.clear()
	if profile:
		prof["land"] += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
	if tick % tpd == 0:
		_daily()
	if profile:
		prof["daily"] += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
	_rebuild_grid()
	if profile:
		prof["grid"] += Time.get_ticks_usec() - t0
	if profile:
		_step_animals_profiled()
	else:
		for s in n:
			if a_alive[s] == 0:
				continue
			a_think[s] -= 1
			if a_think[s] <= 0:
				_upkeep(s, float(tick - a_last[s]))
				a_last[s] = tick
				if a_alive[s] == 0:
					continue
				a_think[s] = p_think[a_sp[s]]
				_think(s)
			if a_alive[s] == 1:
				var st = a_state[s]
				if st == ST.GRAZE or st == ST.DRINK or st == ST.EAT or st == ST.REST or st == ST.IDLE:
					if a_timer[s] > 0:
						a_timer[s] -= 1
				else:
					_tick(s)
	for s in dead_slots:
		free_slots.append(s)
	dead_slots.resize(0)


func _step_animals_profiled() -> void:
	for s in n:
		if a_alive[s] == 0:
			continue
		a_think[s] -= 1
		var t0 = Time.get_ticks_usec()
		if a_think[s] <= 0:
			_upkeep(s, float(tick - a_last[s]))
			a_last[s] = tick
			var t1 = Time.get_ticks_usec()
			prof["meta"] += t1 - t0
			t0 = t1
			if a_alive[s] == 0:
				continue
			a_think[s] = p_think[a_sp[s]]
			_think(s)
		var t2 = Time.get_ticks_usec()
		prof["think"] += t2 - t0
		if a_alive[s] == 1:
			_tick(s)
		prof["act"] += Time.get_ticks_usec() - t2


## Body mass on the existing growth curve (young are 0.3 of adult size): adult target
## mass x size multiplier.
func _mass_s(s: int) -> float:
	return p_mass[a_sp[s]] * a_gsize[s] * (0.3 if a_age[s] < a_mat[s] else 1.0)


## Cache the expressed multipliers and derived costs for a slot (computed once, at
## birth / arrival; never per neighbour query). See NatureGenetics for the loci and
## docs/NATURE_GENETICS.md for the formulas.
func _set_phenotype(s: int, si: int, al: PackedFloat32Array) -> void:
	var ph = gen.phenotype(al)
	for k in NatureGenetics.L:
		a_ph[s * NatureGenetics.L + k] = ph[k]
	a_gsize[s] = ph[NatureGenetics.SIZE]
	a_gspeed[s] = ph[NatureGenetics.SPEED]
	a_gdry[s] = ph[NatureGenetics.DROUGHT]
	var d_met = ph[NatureGenetics.METAB] - 1.0
	a_sprint[s] = ph[NatureGenetics.SPEED] * (1.0 - 0.25 * d_met)
	a_mat[s] = p_mature[si] * (1.0 + 0.5 * (ph[NatureGenetics.LONGEV] - 1.0))
	# baseline energy expenditure: size^0.75, drought-tolerance cost (drinkers only),
	# awareness cost, divided by metabolic efficiency
	var cf = pow(ph[NatureGenetics.SIZE], 0.75)
	if p_thirst[si] > 0.0:
		cf *= 1.0 + 0.12 * (ph[NatureGenetics.DROUGHT] - 1.0)
	cf *= 1.0 + 0.08 * (ph[NatureGenetics.AWARE] - 1.0)
	cf /= ph[NatureGenetics.METAB]
	a_cf[s] = cf


func ph(s: int, k: int) -> float:
	return a_ph[s * NatureGenetics.L + k]


## Visual detectability of animal o: camouflage helps in cover (trees, reeds, jungle,
## deep water) and costs in the open. Not invisibility; only visual detection.
func _visibility(o: int) -> float:
	var d = a_ph[o * NatureGenetics.L + NatureGenetics.CAMO] - 1.0
	if d == 0.0:
		return 1.0
	var i = _tile(a_x[o], a_y[o])
	var c = land.cls[i]
	if land.tree[i] >= 0.35 or c == NatureLand.C_REEDS or c == NatureLand.C_JUNGLE or c == NatureLand.C_WOOD or land.water[i] == 2:
		return 1.0 - 0.5 * d
	return 1.0 + 0.25 * d


func _rebuild_grid() -> void:
	g_head.fill(-1)
	g_aq.fill(0)
	g_fr.fill(0)
	for s in n:
		if a_alive[s] == 0:
			continue
		var c = clampi(int(a_y[s]) / CELL, 0, GH - 1) * GW + clampi(int(a_x[s]) / CELL, 0, GW - 1)
		g_next[s] = g_head[c]
		g_head[c] = s
		var kk = p_kind[a_sp[s]]
		if p_hab[a_sp[s]] == HB.WATER:
			g_aq[c] += 1
		elif kk == K.INSECTIVORE or kk == K.OMNIVORE:
			g_fr[c] += 1


func _tile(x: float, y: float) -> int:
	return clampi(int(y), 0, land.H - 1) * land.W + clampi(int(x), 0, land.W - 1)


# =====================================================================================
# decisions
# =====================================================================================
func _is_juvenile(s: int) -> bool:
	return a_age[s] < a_mat[s]


func _nursing(s: int) -> bool:
	return a_age[s] < p_wean[a_sp[s]] * a_mat[s]


func _vulnerable(s: int) -> bool:
	var si = a_sp[s]
	return a_age[s] < a_mat[s] * 0.6 or a_health[s] < 0.45 or a_age[s] > p_life[si] * ph(s, NatureGenetics.LONGEV) * 1.05


func _think(s: int) -> void:
	var was = a_state[s]
	var tg = a_tgt[s]
	_think_inner(s)
	if (was == ST.HUNT or was == ST.STALK) and a_alive[s] == 1 and a_state[s] != ST.HUNT and a_state[s] != ST.STALK and a_state[s] != ST.EAT and slot_of.has(tg):
		tally.add_abandon(a_sp[s], NatureTally.AB_DISTRACTED)


func _think_inner(s: int) -> void:
	var si = a_sp[s]
	var x = a_x[s]
	var y = a_y[s]
	var ti = _tile(x, y)
	# region change (history)
	var rg = land.region[ti]
	if rg != a_region[s]:
		a_region[s] = rg
		if p_social[si] != 3 and (a_group[s] == 0 or g_leader.get(a_group[s], 0) == a_id[s]):
			var gn = _group_size(a_group[s]) if a_group[s] > 0 else 1
			# a big herd moving between regions makes the chronicle, at most every 20 days
			var big = gn >= 10 and p_hab[si] != HB.WATER and day_f() - float(g_moved.get(a_group[s], -1e9)) >= 20.0
			if big:
				g_moved[a_group[s]] = day_f()
			var unit = ["group", "herd", "pack", "school", "group", "group"][p_social[si]]
			var txt = "%s led a %s of %d into %s" % [name_of(a_id[s]), unit, gn, land.regions[rg]["name"]] if gn > 1 else "%s entered %s" % [name_of(a_id[s]), land.regions[rg]["name"]]
			_commit("moved", txt, [a_id[s]], big, {"group_n": gn})
	# land animals only wade near the shore and cross deep water briefly, and birds only
	# fly over it: anyone who finds itself in deep water or far out in the shallows (a
	# rising river, the end of a crossing) heads for the shore before doing anything else
	if (land.water[ti] == 2 and (p_hab[si] == HB.LAND or p_hab[si] == HB.AIR)) or (p_hab[si] == HB.LAND and _offshore(ti)):
		var st = a_state[s]
		var moving = st == ST.FLEE or (p_hab[si] == HB.AIR and (st == ST.SOAR or st == ST.TRAVEL or st == ST.HUNT or st == ST.WANDER)) \
			or (p_hab[si] == HB.LAND and (st == ST.TRAVEL or st == ST.FOLLOW) and a_goal[s] != 0)
		if not moving and _leave_deep(s):
			return
	# fire nearby: everyone runs from it
	if not land.fires.is_empty() and _fire_near(x, y, 3):
		_flee_from(s, _fire_center(x, y, 3), 10)
		return
	# fleeing continues for a while
	if a_state[s] == ST.FLEE and a_timer[s] > 0:
		return
	# predators
	if p_haspred[si] == 1:
		var p = _nearest_threat(s)
		if p >= 0:
			_flee_from(s, Vector2(a_x[p], a_y[p]), 8)
			_alarm_group(s)
			return
	match p_hab[si]:
		HB.WATER:
			_think_aquatic(s, ti)
			return
	var parched = p_thirst[si] > 0.0 and a_hydr[s] < 0.2
	if (a_state[s] == ST.HUNT or a_state[s] == ST.STALK) and a_timer[s] > 0 and slot_of.has(a_tgt[s]) and not parched:
		return
	if a_state[s] == ST.EAT and a_carc[s] >= 0 and a_carc[s] < carc.size() and carc[a_carc[s]]["meat"] > 0.0 and a_energy[s] < 0.97 and not parched:
		return
	# juveniles stay with their mother while nursing
	if _nursing(s) and slot_of.has(a_mother[s]):
		var m = slot_of[a_mother[s]]
		if Vector2(a_x[m] - x, a_y[m] - y).length() > 1.5:
			_go(s, a_x[m] + rng.randf_range(-0.8, 0.8), a_y[m] + rng.randf_range(-0.8, 0.8), ST.FOLLOW)
		else:
			_rest(s)
		return
	# thirst
	if p_thirst[si] > 0.0 and a_hydr[s] < 0.45:
		if _seek_water(s, ti):
			return
	# hunger
	var hungry = a_energy[s] < p_hthr[si]
	if hungry and _seek_food(s, ti):
		return
	# breeding
	if a_sex[s] == 0 and a_preg[s] < 0.0 and not _is_juvenile(s) and _try_mate(s):
		return
	if a_sex[s] == 1 and not _is_juvenile(s) and _male_seek(s):
		return
	# social cohesion / home range / rest
	_idle(s, ti)


func _group_size(gid: int) -> int:
	var c = 0
	var lid = g_leader.get(gid, 0)
	if lid == 0:
		return 0
	# members are counted lazily from the leader's neighbourhood (cheap, approximate)
	var ls = slot_of.get(lid, -1)
	if ls < 0:
		return 0
	for s2 in _near(a_x[ls], a_y[ls], 10.0):
		if a_group[s2] == gid:
			c += 1
	return c


## Living slots within r tiles of (x, y) (spatial grid).
func _near(x: float, y: float, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var c0x = clampi(int(x - r) / CELL, 0, GW - 1)
	var c1x = clampi(int(x + r) / CELL, 0, GW - 1)
	var c0y = clampi(int(y - r) / CELL, 0, GH - 1)
	var c1y = clampi(int(y + r) / CELL, 0, GH - 1)
	var r2 = r * r
	for cy in range(c0y, c1y + 1):
		for cx in range(c0x, c1x + 1):
			var s = g_head[cy * GW + cx]
			while s >= 0:
				var dx = a_x[s] - x
				var dy = a_y[s] - y
				if dx * dx + dy * dy <= r2 and a_alive[s] == 1:
					out.append(s)
				s = g_next[s]
	return out


func _nearest_threat(s: int) -> int:
	var si = a_sp[s]
	var r = maxf(4.0, p_sense[si] * 0.7) * _aware(s)
	var best = -1
	var bd = INF
	var vul = _vulnerable(s)
	var x = a_x[s]
	var y = a_y[s]
	var c0x = clampi(int(x - r) / CELL, 0, GW - 1)
	var c1x = clampi(int(x + r) / CELL, 0, GW - 1)
	var c0y = clampi(int(y - r) / CELL, 0, GH - 1)
	var c1y = clampi(int(y + r) / CELL, 0, GH - 1)
	for cy in range(c0y, c1y + 1):
		for cx in range(c0x, c1x + 1):
			var o = g_head[cy * GW + cx]
			while o >= 0:
				var e = eats[a_sp[o] * S + si]
				if e > 0 and (e == 1 or vul) and a_alive[o] == 1 and not _nursing(o):
					var dx = a_x[o] - x
					var dy = a_y[o] - y
					var d = dx * dx + dy * dy
					# a hunting predator is fled from at range; a resting one only up close
					# a rushing hunter is fled from when it targets this animal or is close;
					# a resting or stalking one is noticed only up close
					var lim = 2.25
					if a_state[o] == ST.HUNT and p_ambush[a_sp[o]] == 0:
						lim = r * r if a_tgt[o] == a_id[s] else r * r * 0.25
					var vis = _visibility(o)
					if d < lim * vis * vis and d < bd:
						bd = d
						best = o
				o = g_next[o]
	return best


func _flee_from(s: int, from: Vector2, dist: float) -> void:
	var v = Vector2(a_x[s], a_y[s]) - from
	if v.length() < 0.01:
		v = Vector2.from_angle(rng.randf() * TAU)
	v = v.normalized()
	# pick the best of a few escape headings that stays on usable ground
	var best = Vector2(a_x[s], a_y[s]) + v * dist
	for k in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var d = v.rotated(k)
		var p = Vector2(a_x[s], a_y[s]) + d * dist
		if _can_stand(a_sp[s], int(p.x), int(p.y)):
			best = p
			break
	_go(s, best.x, best.y, ST.FLEE)
	a_timer[s] = 20


func _alarm_group(s: int) -> void:
	var gid = a_group[s]
	for o in _near(a_x[s], a_y[s], 6.0):
		if o != s and (a_sp[o] == a_sp[s] or (gid > 0 and a_group[o] == gid)) and a_state[o] != ST.FLEE:
			a_think[o] = mini(a_think[o], 1)


func _fire_near(x: float, y: float, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var tx = int(x) + dx
			var ty = int(y) + dy
			if land.inside(tx, ty) and land.fires.has(ty * land.W + tx):
				return true
	return false


func _fire_center(x: float, y: float, r: int) -> Vector2:
	var c = Vector2.ZERO
	var k = 0
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var tx = int(x) + dx
			var ty = int(y) + dy
			if land.inside(tx, ty) and land.fires.has(ty * land.W + tx):
				c += Vector2(tx + 0.5, ty + 0.5)
				k += 1
	return c / maxf(1.0, k)


# ---- water
func _drinkable(i: int) -> bool:
	return land.water[i] > 0


func _adjacent_water(x: float, y: float) -> int:
	var tx = int(x)
	var ty = int(y)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if land.inside(tx + dx, ty + dy):
				var j = (ty + dy) * land.W + tx + dx
				if land.water[j] > 0:
					return j
	return -1


func _seek_water(s: int, ti: int) -> bool:
	var x = a_x[s]
	var y = a_y[s]
	if land.water[ti] == 2 and (p_hab[a_sp[s]] == HB.LAND or p_hab[a_sp[s]] == HB.AIR):
		return _leave_deep(s)                     # drink from the edge, not mid-river
	var j = _adjacent_water(x, y)
	if j >= 0 and p_hab[a_sp[s]] == HB.LAND and land.water[ti] > 0:
		# standing in the water: step back onto the bank to drink, if there is one
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var bx = int(x) + dx
				var by = int(y) + dy
				if land.inside(bx, by) and land.water[by * land.W + bx] == 0:
					_go(s, bx + 0.5, by + 0.5, ST.TRAVEL)
					a_goal[s] = 2
					return true
	if j >= 0:
		a_state[s] = ST.DRINK
		a_timer[s] = 12
		a_wx[s] = j % land.W + 0.5
		a_wy[s] = j / land.W + 0.5
		a_face[s] = 1 if (j % land.W) < int(x) else a_face[s]
		return true
	# remembered water, if it is still there
	if a_wx[s] >= 0.0:
		var mi = _tile(a_wx[s], a_wy[s])
		if land.water[mi] > 0:
			if not (a_goal[s] == 2 and a_state[s] == ST.TRAVEL):
				_go_near_water(s, a_wx[s], a_wy[s])
			a_goal[s] = 2
			return true
		a_wx[s] = -1.0
	var w = land.find_water(int(x), int(y), int(p_sense[a_sp[s]] * 4.0) + 24)
	if w >= 0:
		a_wx[s] = w % land.W + 0.5
		a_wy[s] = w / land.W + 0.5
		_go_near_water(s, a_wx[s], a_wy[s])
		a_goal[s] = 2
		return true
	# none known within reach: wander far (thirst drives dispersal)
	var ang = rng.randf() * TAU
	_go(s, x + cos(ang) * 20.0, y + sin(ang) * 20.0, ST.TRAVEL)
	return true


func _go_near_water(s: int, wx: float, wy: float) -> void:
	# stop on the bank: the travel step ends next to the water
	var d = Vector2(wx - a_x[s], wy - a_y[s])
	var l = d.length()
	if l > 1.2 and p_hab[a_sp[s]] == HB.LAND:
		d = d * ((l - 0.9) / l)
	_go(s, a_x[s] + d.x, a_y[s] + d.y, ST.TRAVEL)


# ---- food
func _seek_food(s: int, ti: int) -> bool:
	var si = a_sp[s]
	match p_kind[si]:
		K.GRAZER, K.BROWSER, K.MIXED:
			return _forage(s, ti)
		K.OMNIVORE:
			if _scavenge(s, p_sense[si]):
				return true
			if a_energy[s] < 0.5 * _aggr(s) and _hunt(s):
				return true
			return _forage(s, ti)
		K.CARNIVORE:
			# go back to a known kill or carrion first; hunt only when really hungry
			if p_scav[si] == 1 and _scavenge(s, p_sense[si] * 1.6 * _aware(s)):
				return true
			if a_energy[s] > 0.5 * _aggr(s) and p_hab[si] == HB.LAND:
				return false
			if keys[si] == "catfish":
				if a_energy[s] < 0.5 * _aggr(s) and _hunt(s):
					return true
				a_state[s] = ST.SWIM
				return false
			if _hunt(s):
				return true
			return _search(s)
		K.SCAVENGER:
			if _scavenge(s, p_sense[si]):
				return true
			return false
		K.FILTER:
			return _filter_feed(s, ti)
		K.INSECTIVORE:
			return _insects(s, ti)
		K.FISH:
			return _graze_water(s, ti)
	return false


func _food_at(si: int, i: int) -> float:
	if p_hab[si] == HB.LAND and land.water[i] > 0:
		return 0.0                                # land grazers feed on dry ground
	match p_kind[si]:
		K.GRAZER:
			return land.grass[i]
		K.BROWSER:
			var t = land.tree[i]
			return t if keys[si] != "colobus" or t > 0.45 else 0.0
		_:
			return maxf(land.grass[i], land.tree[i] * 0.8)


func _forage(s: int, ti: int) -> bool:
	var si = a_sp[s]
	var here = _food_at(si, ti)
	if here > 0.18:
		a_state[s] = ST.GRAZE
		a_goal[s] = 0
		a_timer[s] = 10
		return true
	# keep going to food already chosen
	if a_goal[s] == 1 and a_state[s] == ST.TRAVEL and Vector2(a_tx[s] - a_x[s], a_ty[s] - a_y[s]).length() > 0.6:
		return true
	# sample nearby ground (and the herd's direction) for better food
	var x = a_x[s]
	var y = a_y[s]
	var best = Vector2(-1, -1)
	var bs = here
	var rad = 6.0 if a_energy[s] > 0.4 else 14.0
	for k in 10:
		var px = x + rng.randf_range(-rad, rad)
		var py = y + rng.randf_range(-rad, rad)
		if not land.inside(int(px), int(py)) or not _can_stand(si, int(px), int(py)):
			continue
		var v = _food_at(si, _tile(px, py)) - 0.01 * Vector2(px - x, py - y).length()
		if v > bs:
			bs = v
			best = Vector2(px, py)
	if best.x >= 0.0:
		_go(s, best.x, best.y, ST.TRAVEL)
		a_goal[s] = 1
		return true
	if here > 0.05:
		a_state[s] = ST.GRAZE
		a_timer[s] = 6
		return true
	# nothing here: move on in a random direction (hunger drives range shifts)
	var ang = rng.randf() * TAU
	_go(s, x + cos(ang) * rad * 1.5, y + sin(ang) * rad * 1.5, ST.TRAVEL)
	a_goal[s] = 1
	return true


func _graze_water(s: int, ti: int) -> bool:
	# fish and turtles feed in the water they are in; they move to find less crowded water
	if land.water[ti] > 0:
		a_state[s] = ST.SWIM
		return false
	# a hungry turtle on the bank goes back into the water to feed
	var w = land.find_water(int(a_x[s]), int(a_y[s]), 24)
	if w >= 0:
		_go(s, w % land.W + 0.5, w / land.W + 0.5, ST.TRAVEL)
		a_goal[s] = 1
		return true
	return false


func _filter_feed(s: int, ti: int) -> bool:
	if land.water[ti] == 1 and land.lake[ti] >= 0:
		a_state[s] = ST.GRAZE
		a_timer[s] = 10
		return true
	var w = land.find_shallow_lake(int(a_x[s]), int(a_y[s]), 90)
	if w >= 0:
		_go(s, w % land.W + 0.5, w / land.W + 0.5, ST.TRAVEL)
		return true
	var ang = rng.randf() * TAU
	_go(s, a_x[s] + cos(ang) * 30.0, a_y[s] + sin(ang) * 30.0, ST.TRAVEL)
	return true


func _insects(s: int, ti: int) -> bool:
	if land.moist[ti] > 0.45 or land.water[ti] > 0 or land.near_d[ti] <= 1:
		a_state[s] = ST.GRAZE
		a_timer[s] = 8
		return true
	var w = land.find_water(int(a_x[s]), int(a_y[s]), 30)
	if w >= 0:
		_go(s, w % land.W + 0.5, w / land.W + 0.5, ST.TRAVEL)
		return true
	return false


## No prey in sight: range out to look for it (or follow the pack leader).
func _search(s: int) -> bool:
	var si = a_sp[s]
	if a_goal[s] == 1 and a_state[s] == ST.TRAVEL and Vector2(a_tx[s] - a_x[s], a_ty[s] - a_y[s]).length() > 0.6:
		return true
	if a_group[s] > 0 and g_leader.get(a_group[s], 0) != a_id[s] and slot_of.has(g_leader.get(a_group[s], 0)):
		return false
	var ang = rng.randf() * TAU
	var d = p_sense[si] * 1.2
	var tx = a_x[s] + cos(ang) * d
	var ty = a_y[s] + sin(ang) * d
	if _water_hunter(si):
		# fishers look along the water
		var w = land.find_water(int(tx), int(ty), 40)
		if w < 0:
			return false
		tx = w % land.W + 0.5
		ty = w / land.W + 0.5
	if p_terr[si] > 0.0 and Vector2(tx - a_hx[s], ty - a_hy[s]).length() > p_terr[si] * 1.6:
		tx = a_hx[s] + (a_hx[s] - a_x[s]) * 0.5
		ty = a_hy[s] + (a_hy[s] - a_y[s]) * 0.5
	if not _can_stand(si, int(tx), int(ty)):
		return false
	_go(s, tx, ty, ST.TRAVEL)
	a_goal[s] = 1
	return true


func _scavenge(s: int, r: float) -> bool:
	var best = -1
	var bd = r * r
	var x = a_x[s]
	var y = a_y[s]
	for ci in carc.size():
		var c = carc[ci]
		if c["meat"] <= 0.0:
			continue
		var dx = c["x"] - x
		var dy = c["y"] - y
		var d = dx * dx + dy * dy
		if d < bd and _can_stand(a_sp[s], int(c["x"]), int(c["y"])):
			bd = d
			best = ci
	if best < 0:
		return false
	a_carc[s] = best
	if bd < 0.8:
		a_state[s] = ST.EAT
		a_timer[s] = 20
	else:
		_go(s, carc[best]["x"], carc[best]["y"], ST.TRAVEL)
	return true


func _hunt(s: int) -> bool:
	var si = a_sp[s]
	if p_hab[si] == HB.LAND and land.water[_tile(a_x[s], a_y[s])] > 0:
		return false                              # get out of the water first
	var r = p_sense[si] * _aware(s)
	var x = a_x[s]
	var y = a_y[s]
	var best = -1
	var bv = -INF
	var mass = p_mass[si] * a_gsize[s] * (0.3 if _is_juvenile(s) else 1.0)
	var meal = p_mealk[si] * pow(mass, 0.75)
	var seen := {}
	var cand := PackedInt32Array()
	var big = 3.0 * _aggr(s)
	for o in _near(x, y, r * 1.15):
		var e = eats[si * S + a_sp[o]]
		if e == 0 or o == s:
			continue
		# camouflage: prey in cover is spotted only closer, prey in the open farther
		var dd = Vector2(a_x[o] - x, a_y[o] - y).length()
		if dd > r * _visibility(o):
			continue
		if e == 2 and not _vulnerable(o):
			continue
		if not _reachable_prey(s, o):
			continue
		seen[a_sp[o]] = int(seen.get(a_sp[o], 0)) + 1
		cand.append(o)
	for o in cand:
		var d = Vector2(a_x[o] - x, a_y[o] - y).length()
		var pm = p_mass[a_sp[o]] * (0.3 if _is_juvenile(o) else 1.0)
		if pm < meal * 0.04:
			continue                                # not worth the effort
		# prefer close, weak, and prey worth the effort (not far bigger than the hunter group)
		# search image: hunters key on the prey they keep meeting, so a species that has
		# become locally rare is passed over more often (prey switching)
		var v = -d + (3.0 if _vulnerable(o) else 0.0) + 2.0 * minf(1.0, pm / meal) - maxf(0.0, pm / maxf(1.0, mass) - big)
		v += 3.0 * log(float(seen[a_sp[o]]))
		if v > bv:
			bv = v
			best = o
	if best < 0:
		return false
	a_tgt[s] = a_id[best]
	_stat(si, "hunt")
	tally.hunt_start[si] += 1
	if p_ambush[si] == 1:
		a_state[s] = ST.HUNT
		a_timer[s] = 30
	else:
		# approach unseen first; the chase starts close
		a_state[s] = ST.STALK
		a_timer[s] = 80
	# pack members join the hunt
	if p_social[si] == 2 and a_group[s] > 0:
		for o in _near(x, y, 8.0):
			if o != s and a_group[o] == a_group[s] and a_state[o] != ST.HUNT and a_state[o] != ST.STALK and not _nursing(o) and a_energy[o] < 0.9 \
					and land.water[_tile(a_x[o], a_y[o])] == 0:
				a_state[o] = ST.STALK
				a_tgt[o] = a_id[best]
				a_timer[o] = 80
	return true


## Habitat rules for who can catch whom: crocodiles strike only at the water's edge,
## fish and herons only in or by water, land hunters only on ground they can stand on.
func _reachable_prey(s: int, o: int) -> bool:
	var si = a_sp[s]
	var oi = _tile(a_x[o], a_y[o])
	# a bird in flight is out of reach of anything that cannot fly
	if p_hab[si] != HB.AIR and _airborne(o):
		return false
	match keys[si]:
		"croc":
			return land.water[oi] > 0 or land.near_d[oi] <= 1
		"catfish":
			return land.water[oi] > 0
		"heron":
			# wades and strikes in the shallows, or from the shallows / bank into the
			# edge of deep water (never out in open deep water)
			return land.water[oi] < 2 or _deep_edge(oi)
		"fisheagle":
			return land.water[oi] < 2 or p_hab[a_sp[o]] == HB.WATER
		"monitor":
			return land.near_d[oi] <= 3
	if p_hab[a_sp[o]] == HB.WATER:
		return false
	if p_hab[si] == HB.LAND:
		# land hunters follow prey into the shallows by the shore (Tyler, 2026-12-01),
		# never into deep water or out across a lake: there the prey is out of reach
		return land.water[oi] == 0 or (land.water[oi] == 1 and _near_dry(oi % land.W, oi / land.W))
	if p_hab[a_sp[o]] == HB.AIR and land.water[oi] > 0:
		return false
	return _can_stand(si, oi % land.W, oi / land.W)


## A bird that is flying (moving, soaring, fleeing, or a fish eagle's dive).
func _airborne(o: int) -> bool:
	if p_hab[a_sp[o]] != HB.AIR:
		return false
	var st = a_state[o]
	return st == ST.SOAR or st == ST.TRAVEL or st == ST.FLEE or st == ST.WANDER or st == ST.FOLLOW or (st == ST.HUNT and keys[a_sp[o]] == "fisheagle")


## A deep-water tile next to shallows or dry ground (reachable from the edge).
func _deep_edge(i: int) -> bool:
	var x = i % land.W
	var y = i / land.W
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if land.inside(x + dx, y + dy) and land.water[(y + dy) * land.W + x + dx] < 2:
				return true
	return false


func _think_aquatic(s: int, ti: int) -> void:
	var si = a_sp[s]
	if land.water[ti] == 0:
		_strand_escape(s)
		return
	if keys[si] == "catfish" and a_energy[s] < 0.6 * _aggr(s) and _hunt(s):
		return
	if a_sex[s] == 0 and a_preg[s] < 0.0 and not _is_juvenile(s) and _try_mate(s):
		return
	# schools drift together; everyone moves toward less crowded, deeper water
	var x = a_x[s]
	var y = a_y[s]
	var best = Vector2(x, y)
	var bv = -INF
	for k in 6:
		var px = x + rng.randf_range(-6.0, 6.0)
		var py = y + rng.randf_range(-6.0, 6.0)
		var j = _tile(px, py)
		if not land.inside(int(px), int(py)) or land.water[j] == 0:
			continue
		var v = float(land.water[j]) + rng.randf() * 0.5
		var cj = clampi(int(py) / CELL, 0, GH - 1) * GW + clampi(int(px) / CELL, 0, GW - 1)
		v -= float(g_aq[cj]) / maxf(1.0, land.wet_in_cell(cj % GW, cj / GW, CELL) * AQ_PER_TILE) * 0.5
		if a_group[s] > 0:
			var lid = g_leader.get(a_group[s], 0)
			var ls = slot_of.get(lid, -1)
			if ls >= 0 and ls != s:
				v -= 0.15 * Vector2(a_x[ls] - px, a_y[ls] - py).length()
		if v > bv:
			bv = v
			best = Vector2(px, py)
	_go(s, best.x, best.y, ST.SWIM)


func _strand_escape(s: int) -> void:
	# a fish left on drying ground flops toward water it can reach (within 2 tiles),
	# a bounded distance per decision: no instant relocation. Out of water it loses
	# health (see _metabolism) and dies stranded if it does not make it.
	var tx = int(a_x[s])
	var ty = int(a_y[s])
	var best = Vector2(-1, -1)
	var bd = INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if land.inside(tx + dx, ty + dy) and land.water[(ty + dy) * land.W + tx + dx] > 0:
				var c = Vector2(tx + dx + 0.5, ty + dy + 0.5)
				var d = c.distance_squared_to(Vector2(a_x[s], a_y[s]))
				if d < bd:
					bd = d
					best = c
	a_state[s] = ST.IDLE
	if best.x < 0.0:
		return                                   # trapped: no water within reach
	var here = Vector2(a_x[s], a_y[s])
	var to = here.move_toward(best, 0.6)
	a_x[s] = to.x
	a_y[s] = to.y
	a_tx[s] = to.x
	a_ty[s] = to.y
	a_think[s] = mini(a_think[s], 2)


# ---- breeding
func _season_ok(si: int) -> bool:
	match p_breed[si]:
		0:
			return land.season_index() == 0 or land.season_index() == 3
		1:
			return land.season_index() == 3
	return true


## A receptive female looks for an unrelated adult male. Mates are detected farther
## than prey or threats (calls, scent, display): up to mate_range(); one in contact
## range mates, one farther away is approached (the female travels to him, and mating
## needs another decision once they meet). Returns true while approaching.
func _try_mate(s: int) -> bool:
	var si = a_sp[s]
	if a_energy[s] < 0.6 or a_health[s] < 0.6 or day_f() - a_lastb[s] < p_inter[si] or not _season_ok(si):
		return false
	# keep going to a male already detected
	var moving = ST.SWIM if p_hab[si] == HB.WATER else ST.TRAVEL
	if a_goal[s] == 4 and a_state[s] == moving and Vector2(a_tx[s] - a_x[s], a_ty[s] - a_y[s]).length() > 0.6 and rng_life.randf() > 0.3:
		return true
	# fertility scales the chance at each eligible evaluation (0.3 at the species baseline)
	if rng_life.randf() > minf(1.0, 0.3 * ph(s, NatureGenetics.FERT)):
		return false
	var best = -1
	var bd = INF
	var contact = maxf(4.0, p_sense[si] * 0.8)
	for o in _near(a_x[s], a_y[s], mate_range(si)):
		if a_sp[o] == si and a_sex[o] == 1 and not _is_juvenile(o) and a_health[o] > 0.4 and not _close_kin(a_id[s], a_id[o]) \
				and _can_stand(si, int(a_x[o]), int(a_y[o])):
			var d = Vector2(a_x[o] - a_x[s], a_y[o] - a_y[s]).length_squared()
			if d < bd:
				bd = d
				best = o
	if best < 0:
		tally.mate_no_partner[si] += 1
		return false
	if bd > contact * contact:
		_go(s, a_x[best], a_y[best], ST.SWIM if p_hab[si] == HB.WATER else ST.TRAVEL)
		a_goal[s] = 4
		tally.mate_approach[si] += 1
		return true
	a_preg[s] = p_gest[si]
	a_mate[s] = a_id[best]
	tally.conceptions[si] += 1
	_conceive(s, a_id[best])
	_commit("mate", "%s mated with %s" % [name_of(a_id[s]), name_of(a_id[best])], [a_id[s], a_id[best]], false)
	return false


## An adult male in condition roams toward an unrelated receptive female he can sense
## (scent marks, calls: up to twice the female's own detection range) when none is
## already within her range of him. He only goes to her; mating is still her decision
## (_try_mate). Nothing places or creates mates.
func _male_seek(s: int) -> bool:
	var si = a_sp[s]
	if a_energy[s] < 0.6 or a_health[s] < 0.6 or not _season_ok(si):
		return false
	var moving = ST.SWIM if p_hab[si] == HB.WATER else ST.TRAVEL
	if a_goal[s] == 4 and a_state[s] == moving and Vector2(a_tx[s] - a_x[s], a_ty[s] - a_y[s]).length() > 0.6:
		return true
	if rng_life.randf() > 0.3:
		return false
	var rf = mate_range(si)
	var rm = clampf(rf * 2.0, 20.0, 60.0)
	var best = -1
	var bd = INF
	var d_now = day_f()
	for o in _near(a_x[s], a_y[s], rm):
		if a_sp[o] != si or a_sex[o] != 0 or _is_juvenile(o) or a_preg[o] >= 0.0 or d_now - a_lastb[o] < p_inter[si] \
				or a_health[o] < 0.4 or _close_kin(a_id[s], a_id[o]):
			continue
		var d = Vector2(a_x[o] - a_x[s], a_y[o] - a_y[s]).length_squared()
		if d <= rf * rf:
			return false                        # she can find him from where she is
		if d < bd and _can_stand(si, int(a_x[o]), int(a_y[o])):
			bd = d
			best = o
	if best < 0:
		if p_hab[si] == HB.LAND and p_kind[si] == K.CARNIVORE:
			# no female in reach: range widely on a steady heading (a correlated walk)
			var ang = a_sdir[s] + rng_life.randf_range(-0.6, 0.6)
			var leg = maxf(10.0, p_sense[si] * 2.5)
			for k in 3:
				var tx = clampf(a_x[s] + cos(ang) * leg, 2.0, land.W - 2.0)
				var ty = clampf(a_y[s] + sin(ang) * leg, 2.0, land.H - 2.0)
				if _can_stand(si, int(tx), int(ty)) and land.water[int(ty) * land.W + int(tx)] == 0:
					a_sdir[s] = ang
					_go(s, tx, ty, moving)
					a_goal[s] = 4
					return true
				ang += PI * 0.5
			a_sdir[s] = ang
		return false
	_go(s, a_x[best], a_y[best], moving)
	a_goal[s] = 4
	tally.mate_approach[si] += 1
	return true


## How far a receptive female can detect a potential mate (tiles).
func mate_range(si: int) -> float:
	return clampf(p_sense[si] * 2.5, 10.0, 30.0)


## Rest where it stands, unless that is deep water (then move to the edge first).
func _rest(s: int) -> void:
	var h = p_hab[a_sp[s]]
	var w = land.water[_tile(a_x[s], a_y[s])]
	if (h == HB.LAND or h == HB.AIR) and w == 2 and _leave_deep(s):
		return
	if h == HB.LAND and w == 1:
		# land animals wade to drink or cross, but rest on dry ground
		var j = _nearest_not_deep(int(a_x[s]), int(a_y[s]), 6, 0)
		if j >= 0:
			_go(s, j % land.W + 0.5, j / land.W + 0.5, ST.WANDER)
			return
	a_state[s] = ST.REST


## Head for the nearest tile that is not deep water (dry ground, for a land animal).
func _leave_deep(s: int) -> bool:
	var best = _nearest_not_deep(int(a_x[s]), int(a_y[s]), 128, 0 if p_hab[a_sp[s]] == HB.LAND else 1)
	if best < 0:
		return false
	a_goal[s] = 0
	_go(s, best % land.W + 0.5, best / land.W + 0.5, ST.SOAR if p_hab[a_sp[s]] == HB.AIR else ST.TRAVEL)
	return true


func _nearest_not_deep(x: int, y: int, max_r: int, max_w: int = 1) -> int:
	for r in range(1, max_r + 1):
		var best = -1
		var bd = INF
		# perimeter of the ring only
		for k in 8 * r:
			var dx: int
			var dy: int
			var side = k / (2 * r)
			var t = k % (2 * r) - r
			match side:
				0: dx = t; dy = -r
				1: dx = r; dy = t
				2: dx = -t; dy = r
				_: dx = -r; dy = -t
			if not land.inside(x + dx, y + dy):
				continue
			var j = (y + dy) * land.W + x + dx
			if land.water[j] <= max_w:
				var d = float(dx * dx + dy * dy)
				if d < bd:
					bd = d
					best = j
		if best >= 0:
			return best
	return -1


## Parent / offspring or siblings (shared mother or father): animals avoid them as mates.
func _close_kin(a: int, b: int) -> bool:
	var ma = r_mother[a]
	var fa = r_father[a]
	var mb = r_mother[b]
	var fb = r_father[b]
	return ma == b or fa == b or mb == a or fb == a or (ma > 0 and ma == mb) or (fa > 0 and fa == fb)


# ---- idle: herds follow their leader, territorial animals keep to their range
func _idle(s: int, ti: int) -> void:
	var si = a_sp[s]
	var x = a_x[s]
	var y = a_y[s]
	var gid = a_group[s]
	if gid > 0:
		var lid = g_leader.get(gid, 0)
		var ls = slot_of.get(lid, -1)
		if ls < 0:
			# leader gone: the oldest member nearby takes over
			_elect_leader(gid, s)
			ls = slot_of.get(g_leader.get(gid, 0), -1)
		if ls >= 0 and ls != s:
			var d = Vector2(a_x[ls] - x, a_y[ls] - y).length()
			if d > 3.0:
				_go(s, a_x[ls] + rng.randf_range(-2.0, 2.0), a_y[ls] + rng.randf_range(-2.0, 2.0), ST.FOLLOW)
				return
	if p_terr[si] > 0.0 and not _is_juvenile(s):
		var hd = Vector2(a_hx[s] - x, a_hy[s] - y).length()
		if hd > p_terr[si]:
			_go(s, a_hx[s] + rng.randf_range(-3, 3), a_hy[s] + rng.randf_range(-3, 3), ST.TRAVEL)
			return
	# dispersal: young males leave the natal group at maturity
	if gid > 0 and a_sex[s] == 1 and p_social[si] in [1, 2] and a_age[s] > a_mat[s] and a_age[s] < a_mat[s] * 1.5 and g_leader.get(gid, 0) != a_id[s] and rng.randf() < 0.01:
		var ng = next_group
		next_group += 1
		a_group[s] = ng
		g_leader[ng] = a_id[s]
		var ang = rng.randf() * TAU
		_go(s, x + cos(ang) * 30.0, y + sin(ang) * 30.0, ST.TRAVEL)
		a_hx[s] = a_tx[s]
		a_hy[s] = a_ty[s]
		_commit("disperse", "%s left its group to find its own range" % name_of(a_id[s]), [a_id[s]], false)
		return
	if p_kind[si] == K.SCAVENGER or (p_hab[si] == HB.AIR and keys[si] == "vulture"):
		if a_state[s] != ST.SOAR or Vector2(a_tx[s] - x, a_ty[s] - y).length() < 1.0:
			var ang = rng.randf() * TAU
			_go(s, clampf(x + cos(ang) * 18.0, 2, land.W - 3), clampf(y + sin(ang) * 18.0, 2, land.H - 3), ST.SOAR)
		return
	if rng.randf() < 0.45:
		_rest(s)
		return
	var cx = x
	var cy = y
	if p_hab[si] == HB.AMPHI and keys[si] in ["croc", "hippo", "turtle"]:
		# basking and resting stay at the water
		var w = _adjacent_water(x, y)
		if w < 0:
			var f = land.find_water(int(x), int(y), 20)
			if f >= 0:
				_go(s, f % land.W + 0.5, f / land.W + 0.5, ST.TRAVEL)
				return
	for k in 4:
		var px = cx + rng.randf_range(-4.0, 4.0)
		var py = cy + rng.randf_range(-4.0, 4.0)
		if land.inside(int(px), int(py)) and _can_stand(si, int(px), int(py)) and (p_hab[si] != HB.LAND or land.water[int(py) * land.W + int(px)] == 0):
			_go(s, px, py, ST.WANDER)
			return
	_rest(s)


func _elect_leader(gid: int, s: int) -> void:
	var best = s
	for o in _near(a_x[s], a_y[s], 12.0):
		if a_group[o] == gid and a_age[o] > a_age[best]:
			best = o
	g_leader[gid] = a_id[best]


func _go(s: int, tx: float, ty: float, st: int) -> void:
	a_exit[s] = 0
	if boundary != null and (st == ST.TRAVEL or st == ST.SWIM):
		# open world: a purposeful route that leads past the map edge is a way out
		var e = -1
		if ty < -1.0:
			e = 0
		elif tx > land.W + 1.0:
			e = 1
		elif ty > land.H + 1.0:
			e = 2
		elif tx < -1.0:
			e = 3
		if e >= 0 and boundary.eligible[a_sp[s] * 4 + e] == 1:
			a_exit[s] = e + 1
	a_tx[s] = clampf(tx, 0.5, land.W - 0.5)
	a_ty[s] = clampf(ty, 0.5, land.H - 0.5)
	a_state[s] = st


# =====================================================================================
# acting (every tick)
# =====================================================================================
func _can_stand(si: int, x: int, y: int) -> bool:
	if not land.inside(x, y):
		return false
	var i = y * land.W + x
	var w = land.water[i]
	match p_hab[si]:
		HB.WATER:
			return w > 0
		HB.AIR:
			return w < 2                # birds land on ground or in the shallows
		HB.AMPHI:
			return true
	return w < 2


## Per tick: only what needs every tick (movement, chases). Eating, drinking and the
## body's budget are settled at each decision for the ticks since the last one.
func _tick(s: int) -> void:
	if a_timer[s] > 0:
		a_timer[s] -= 1
	var st = a_state[s]
	if st == ST.GRAZE or st == ST.DRINK or st == ST.EAT or st == ST.REST or st == ST.IDLE:
		return
	var si = a_sp[s]
	if st == ST.HUNT:
		_chase(s)
		return
	if st == ST.STALK:
		_stalk(s)
		return
	_move(s, p_sprint[si] if st == ST.FLEE else (p_travel[si] if st == ST.TRAVEL or st == ST.FOLLOW else p_cruise[si]))
	if st == ST.TRAVEL and a_carc[s] >= 0 and a_carc[s] < carc.size():
		var c = carc[a_carc[s]]
		if c["meat"] > 0.0 and Vector2(c["x"] - a_x[s], c["y"] - a_y[s]).length() < 0.9:
			a_state[s] = ST.EAT
			a_timer[s] = 20
			a_think[s] = mini(a_think[s], 1)


func _upkeep(s: int, dt: float) -> void:
	var si = a_sp[s]
	match a_state[s]:
		ST.GRAZE:
			_eat_plants(s, dt)
		ST.DRINK:
			a_hydr[s] = minf(1.0, a_hydr[s] + 0.04 * dt)
		ST.EAT:
			_eat_carcass(s, dt)
		ST.SWIM, ST.REST, ST.IDLE, ST.WANDER:
			if p_hab[si] == HB.WATER or p_kind[si] == K.FISH:
				_feed_in_water(s, dt)
	_metabolism(s, dt)


func _move(s: int, speed: float) -> bool:
	var si = a_sp[s]
	var x = a_x[s]
	var y = a_y[s]
	var dx = a_tx[s] - x
	var dy = a_ty[s] - y
	var d = sqrt(dx * dx + dy * dy)
	if d < 0.05:
		var st = a_state[s]
		if a_exit[s] > 0 and (st == ST.TRAVEL or st == ST.SWIM) and _at_edge(x, y, a_exit[s] - 1):
			_depart(s, a_exit[s] - 1)
			return false
		if st == ST.WANDER or st == ST.TRAVEL or st == ST.FOLLOW or st == ST.FLEE or st == ST.SOAR:
			a_state[s] = ST.IDLE
			a_think[s] = mini(a_think[s], 2)
			# never settle in deep water: keep going to the nearest edge
			var h = p_hab[a_sp[s]]
			if ((h == HB.LAND or h == HB.AIR) and land.water[_tile(x, y)] == 2) or (h == HB.LAND and _offshore(_tile(x, y))):
				_leave_deep(s)
		return false
	var ti = _tile(x, y)
	var hab = p_hab[si]
	var mult = a_sprint[s] if (a_state[s] == ST.FLEE or a_state[s] == ST.HUNT) else a_gspeed[s]
	if hab == HB.LAND:
		var w = land.water[ti]
		if w == 1:
			mult *= 0.55
		elif w == 2:
			mult *= 0.35
		if land.elev[ti] >= land.mountain_e and p_climber[si] == 0:
			mult *= 0.45
		elif land.cls[ti] == NatureLand.C_JUNGLE and p_mass[si] > 300.0:
			mult *= 0.7
	elif hab == HB.AMPHI and p_swim[si] > 0.0:
		# faster swimming than walking
		mult *= p_swim[si] if land.water[ti] > 0 else p_walk[si]
	var step = minf(d, speed * mult)
	var ux = dx / d
	var uy = dy / d
	for k in 5:
		var ca: float = ANG_C[k]
		var sa: float = ANG_S[k]
		var vx = ux * ca - uy * sa
		var vy = ux * sa + uy * ca
		var nx = x + vx * step
		var ny = y + vy * step
		if _passable(s, si, x, y, nx, ny, vx, vy):
			a_x[s] = clampf(nx, 0.01, land.W - 0.01)
			a_y[s] = clampf(ny, 0.01, land.H - 0.01)
			if absf(vx) > 0.3:
				a_face[s] = 1 if vx < 0.0 else 0
			return true
	# blocked: decide again soon
	a_think[s] = mini(a_think[s], 1)
	return false


func _passable(s: int, si: int, x: float, y: float, nx: float, ny: float, vx: float, vy: float) -> bool:
	var ix = int(nx)
	var iy = int(ny)
	if not land.inside(ix, iy):
		return false
	var i = iy * land.W + ix
	var w = land.water[i]
	match p_hab[si]:
		HB.WATER:
			return w > 0
		HB.AIR, HB.AMPHI:
			return true
	var st = a_state[s]
	if st == ST.HUNT or st == ST.STALK:
		# a hunting land animal may run through shallows by the shore, never into deep
		# water or out across a lake
		return w == 0 or (w == 1 and _near_dry(ix, iy)) or w < land.water[_tile(x, y)]
	if w == 0:
		return true
	var ci = _tile(x, y)
	if ci == i:
		return true
	# water: wade near the shore, or make a short crossing (a river) that ends on dry
	# ground; never walk out into a lake, deep or shallow
	if w == 1 and _near_dry(ix, iy):
		return true
	for k in [1.0, 2.0, 3.0, 4.0]:
		var px = int(nx + vx * k)
		var py = int(ny + vy * k)
		if land.inside(px, py) and land.water[py * land.W + px] == 0:
			return true
	# already out in the water (a rising river): any step that is no farther from dry ground
	return land.water[ci] > 0 and _dry_dist(ix, iy) <= _dry_dist(int(x), int(y))


const WADE_R := 2


## Dry ground within WADE_R tiles: shallow water a land animal can wade into.
func _near_dry(x: int, y: int) -> bool:
	for dy in range(-WADE_R, WADE_R + 1):
		for dx in range(-WADE_R, WADE_R + 1):
			if land.inside(x + dx, y + dy) and land.water[(y + dy) * land.W + x + dx] == 0:
				return true
	return false


## Distance in tiles (ring) to the nearest dry ground, capped at 8.
func _dry_dist(x: int, y: int) -> int:
	if land.water[y * land.W + x] == 0:
		return 0
	for r in range(1, 8):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and land.inside(x + dx, y + dy) and land.water[(y + dy) * land.W + x + dx] == 0:
					return r
	return 8


## Water too far from the shore for a land animal to stand in.
func _offshore(i: int) -> bool:
	var w = land.water[i]
	return w == 2 or (w == 1 and not _near_dry(i % land.W, i / land.W))


func _eat_plants(s: int, dt: float) -> void:
	var si = a_sp[s]
	var i = _tile(a_x[s], a_y[s])
	var k = p_kind[si]
	var want = p_intake[si] * 3.0 / tpd * a_gsize[s] * dt
	var got = 0.0
	if k == K.GRAZER or k == K.MIXED or k == K.OMNIVORE:
		var g = land.grass[i]
		got = minf(g, want)
		land.grass[i] = g - got
		if got < want and p_mass[si] >= 150.0:
			var tx = i % land.W
			var ty = i / land.W
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if got >= want or not land.inside(tx + dx, ty + dy):
						continue
					var j = (ty + dy) * land.W + tx + dx
					var gj = land.grass[j]
					var t = minf(gj, want - got)
					land.grass[j] = gj - t
					got += t
	if (k == K.BROWSER or k == K.MIXED or k == K.OMNIVORE) and got < want * 0.5:
		var t = land.tree[i]
		var b = minf(t * 0.5, want - got)
		got += b
		# leaves regrow; elephants also break trees
		land.tree[i] = maxf(0.0, t - b * (0.12 if keys[si] == "elephant" else 0.03))
	if k == K.FILTER:
		got = 1.0 if land.water[i] == 1 else 0.0
	if k == K.INSECTIVORE:
		got = want * clampf(land.moist[i] * 1.5, 0.0, 1.0) if p_intake[si] > 0.0 else 0.0
		if p_intake[si] <= 0.0:
			var c = clampi(int(a_y[s]) / CELL, 0, GH - 1) * GW + clampi(int(a_x[s]) / CELL, 0, GW - 1)
			var share = clampf(5.0 / maxf(1.0, g_fr[c]), 0.0, 1.0)     # insects are shared
			var e0 = a_energy[s]
			a_energy[s] = minf(1.0, a_energy[s] + share * p_cost[si] * 3.0 / tpd * dt * clampf(land.moist[i] * 1.6 + (0.5 if land.near_d[i] <= 1 else 0.0), 0.0, 1.0))
			tally.add_diet(si, NatureTally.DIET_INSECT, a_energy[s] - e0)
			if a_energy[s] > 0.97:
				a_think[s] = 0
			return
	if k == K.FILTER:
		var e1 = a_energy[s]
		a_energy[s] = minf(1.0, a_energy[s] + (p_cost[si] * 3.0 / tpd * dt if got > 0.0 else 0.0))
		tally.add_diet(si, NatureTally.DIET_FILTER, a_energy[s] - e1)
		if got <= 0.0 or a_energy[s] > 0.97:
			a_think[s] = 0
		return
	elif p_intake[si] > 0.0:
		var f = got / (p_intake[si] * a_gsize[s])
		if k == K.OMNIVORE:
			# fruit, roots and insects are shared with everything else foraging here
			var c = clampi(int(a_y[s]) / CELL, 0, GH - 1) * GW + clampi(int(a_x[s]) / CELL, 0, GW - 1)
			f *= clampf(4.0 / maxf(1.0, g_fr[c]), 0.0, 1.0) * (0.35 if p_mass[si] < 15.0 else 0.75)
		var e2 = a_energy[s]
		a_energy[s] = minf(1.0, a_energy[s] + f * p_cost[si])
		tally.add_diet(si, NatureTally.DIET_PLANT, a_energy[s] - e2)
		# green forage carries water
		a_hydr[s] = minf(1.0, a_hydr[s] + f * p_thirst[si] * 0.5 * land.moist[i])
	if got < want * 0.2 or a_energy[s] > 0.97:
		a_think[s] = 0


func _feed_in_water(s: int, dt: float) -> void:
	var si = a_sp[s]
	var i = _tile(a_x[s], a_y[s])
	if land.water[i] == 0:
		return
	if p_kind[si] != K.FISH and keys[si] != "catfish":
		return
	if p_hab[si] != HB.WATER:
		# turtles graze water plants: no competition with the fish
		var e0 = a_energy[s]
		a_energy[s] = minf(1.0, a_energy[s] + p_cost[si] * 1.8 / tpd * dt)
		tally.add_diet(si, NatureTally.DIET_AQUATIC, a_energy[s] - e0)
		return
	# aquatic food per tile is shared: crowding in the local water lowers each share
	var cx = clampi(int(a_x[s]) / CELL, 0, GW - 1)
	var cy = clampi(int(a_y[s]) / CELL, 0, GH - 1)
	var crowd = 0
	var wet = 0
	for yy in range(maxi(0, cy - 1), mini(GH, cy + 2)):
		for xx in range(maxi(0, cx - 1), mini(GW, cx + 2)):
			crowd += g_aq[yy * GW + xx]
			wet += land.wet_in_cell(xx, yy, CELL)
	var share = clampf(float(wet) * AQ_PER_TILE / maxf(1.0, crowd), 0.0, 1.0)
	var rate = (1.0 if keys[si] != "catfish" else 0.8) * share
	var e1 = a_energy[s]
	a_energy[s] = minf(1.0, a_energy[s] + p_cost[si] * 1.8 / tpd * rate * dt)
	tally.add_diet(si, NatureTally.DIET_AQUATIC, a_energy[s] - e1)


func _eat_carcass(s: int, dt: float) -> void:
	var ci = a_carc[s]
	if ci < 0 or ci >= carc.size():
		a_state[s] = ST.IDLE
		return
	var c = carc[ci]
	if c["meat"] <= 0.0:
		a_state[s] = ST.IDLE
		a_think[s] = 0
		return
	var si = a_sp[s]
	var m = p_mass[si] * a_gsize[s]
	var meal = p_mealk[si] * pow(m, 0.75)    # meat that fills an empty stomach
	var bite = maxf(0.05, meal * 0.1) * dt
	var take = minf(bite, float(c["meat"]))
	c["meat"] = float(c["meat"]) - take
	var e0 = a_energy[s]
	a_energy[s] = minf(1.0, a_energy[s] + take / maxf(0.05, meal))
	tally.add_diet(si, NatureTally.DIET_X + int(c["sp"]), a_energy[s] - e0)
	# F3: prey bodies are mostly water. A full meal covers about MEAT_WATER_DAYS days of
	# the eater's water need (grazers already get water from green forage).
	a_hydr[s] = minf(1.0, a_hydr[s] + take / maxf(0.05, meal) * p_thirst[si] * MEAT_WATER_DAYS)
	tally.meat_eaten[si] += take
	tally.carc_eaten += take
	if a_energy[s] > 0.97:
		_rest(s)
		a_think[s] = p_think[si] * 3


func _stalk(s: int) -> void:
	var si = a_sp[s]
	var ts = slot_of.get(a_tgt[s], -1)
	if ts < 0 or a_timer[s] <= 0:
		tally.add_abandon(si, NatureTally.AB_TARGET_GONE if ts < 0 else NatureTally.AB_STALK_TIMEOUT)
		_rest(s)
		a_think[s] = p_think[si] * 2
		return
	if not _reachable_prey(s, ts) or (p_hab[si] == HB.LAND and land.water[_tile(a_x[s], a_y[s])] > 1):
		tally.add_abandon(si, NatureTally.AB_UNREACHABLE)
		a_state[s] = ST.IDLE
		a_think[s] = mini(a_think[s], 2)
		return
	var d = Vector2(a_x[ts] - a_x[s], a_y[ts] - a_y[s]).length()
	if d <= 3.5:
		_stat(si, "rush")
		tally.rush[si] += 1
		tally.pp_attempt[si * S + a_sp[ts]] += 1
		a_state[s] = ST.HUNT
		a_rush[s] = 1 if rng.randf() < _hunt_odds(s, ts) else 0
		a_timer[s] = 40 if a_rush[s] == 1 else 14
		a_think[ts] = mini(a_think[ts], 2)          # the prey sees the rush
		return
	a_tx[s] = a_x[ts]
	a_ty[s] = a_y[ts]
	_move(s, p_travel[si] * 1.05)


func _chase(s: int) -> void:
	var si = a_sp[s]
	var ts = slot_of.get(a_tgt[s], -1)
	if ts < 0 or a_timer[s] <= 0:
		tally.add_abandon(si, NatureTally.AB_TARGET_GONE if ts < 0 else NatureTally.AB_RUSH_FAILED)
		_rest(s)
		a_think[s] = p_think[si] * (1 if p_ambush[si] == 1 else 4)   # rest after a failed chase
		return
	var d = Vector2(a_x[ts] - a_x[s], a_y[ts] - a_y[s]).length()
	if p_ambush[si] == 1:
		# waits where it is; strikes when the prey comes within reach
		if d <= 1.6:
			a_x[s] = lerpf(a_x[s], a_x[ts], 0.7)
			a_y[s] = lerpf(a_y[s], a_y[ts], 0.7)
			_attack(s, ts)
		elif d > p_sense[si] * 1.5:
			a_timer[s] = 0
		return
	a_tx[s] = a_x[ts]
	a_ty[s] = a_y[ts]
	if d <= 0.9:
		_attack(s, ts)
		return
	# the outcome was decided by the odds at the start of the rush (speed, size, pack,
	# the prey's age and health); the run itself shows it: a successful rush closes in,
	# a failed one falls behind and is given up
	var speed = p_sprint[si] * 0.9
	if a_rush[s] == 1:
		speed = maxf(p_sprint[si] * 1.2, p_sprint[a_sp[ts]] * a_sprint[ts] * 1.35)
	if not _reachable_prey(s, ts) or (p_hab[si] == HB.LAND and land.water[_tile(a_x[s], a_y[s])] > 1):
		# the prey reached water (or other ground the hunter can't follow): give up,
		# whatever the odds were at the start of the rush
		tally.add_abandon(si, NatureTally.AB_UNREACHABLE)
		a_rush[s] = 0
		a_timer[s] = 0
		a_state[s] = ST.IDLE
		a_think[s] = mini(a_think[s], 2)
		return
	_move(s, speed)


## Chance that a rush on this prey ends in a kill.
func _hunt_odds(s: int, ts: int) -> float:
	var si = a_sp[s]
	var oi = a_sp[ts]
	var power = p_mass[si] * a_gsize[s] * (0.3 if _is_juvenile(s) else 1.0)
	for o in _near(a_x[s], a_y[s], 4.0):
		if o != s and (a_state[o] == ST.HUNT or a_state[o] == ST.STALK) and a_tgt[o] == a_tgt[s]:
			power += p_mass[a_sp[o]] * a_gsize[o]
	var juv = _is_juvenile(ts)
	var pm = p_mass[oi] * a_gsize[ts] * (0.3 if juv else 1.0)
	var spd = clampf((p_sprint[si] * a_sprint[s]) / maxf(0.01, p_sprint[oi] * a_sprint[ts] * (0.6 if juv else 1.0)), 0.35, 1.6)
	if p_hab[oi] == HB.WATER or keys[si] == "croc":
		spd = 1.0                                   # strikes from cover / in water
	if keys[si] == "heron" and land.water[_tile(a_x[ts], a_y[ts])] == 2:
		spd = 0.5                                   # out of easy reach in deep water
	var p = 0.42 * spd * sqrt(clampf(power / maxf(0.1, pm), 0.05, 4.0))
	if _vulnerable(ts):
		p *= 1.6
	if not juv:
		p *= 1.0 - 0.6 * p_def[oi]
	return clampf(p, 0.03, 0.85)


## Aggression scales the utility of starting a hunt and of tackling large prey:
## 1 + 0.5 d. It never bypasses habitat, reachability or danger gates.
func _aggr(s: int) -> float:
	return 1.0 + 0.5 * (ph(s, NatureGenetics.AGGR) - 1.0)


## Awareness scales local detection radius: 1 + 0.5 d.
func _aware(s: int) -> float:
	return 1.0 + 0.5 * (ph(s, NatureGenetics.AWARE) - 1.0)


func _water_hunter(si: int) -> bool:
	return p_whunt[si] == 1


func _endurance(si: int) -> bool:
	return keys[si] == "hyena" or keys[si] == "wilddog"


func _attack(s: int, ts: int) -> void:
	var si = a_sp[s]
	var oi = a_sp[ts]
	_stat(si, "attack")
	# hunters nearby on the same target add their weight
	var power = p_mass[si] * a_gsize[s]
	for o in _near(a_x[s], a_y[s], 2.0):
		if o != s and a_state[o] == ST.HUNT and a_tgt[o] == a_tgt[s]:
			power += p_mass[a_sp[o]] * a_gsize[o]
	if a_rush[s] == 1 or (p_ambush[si] == 1 and rng.randf() < _hunt_odds(s, ts)):
		var cid = a_id[ts]
		_stat(si, "kill")
		tally.kill[si] += 1
		tally.pp_kill[si * S + oi] += 1
		_die(ts, C.PREDATION, a_id[s])
		a_state[s] = ST.EAT
		a_carc[s] = carc.size() - 1 if carc.size() > 0 and int(carc[carc.size() - 1]["id"]) == cid else -1
		a_timer[s] = 30
		for o in _near(a_x[s], a_y[s], 4.0):
			if o != s and a_state[o] == ST.HUNT and a_tgt[o] == cid:
				a_state[o] = ST.EAT
				a_carc[o] = a_carc[s]
	else:
		# the prey fights back or breaks free
		if p_def[oi] > 0.3 and rng.randf() < p_def[oi] * 0.25 and not _is_juvenile(ts):
			a_health[s] -= 0.25 * p_def[oi]
			_commit("injured", "%s was injured by %s" % [name_of(a_id[s]), name_of(a_id[ts])], [a_id[s], a_id[ts]], false)
			if a_health[s] <= 0.0:
				_die(s, C.INJURY, a_id[ts])
				return
		_flee_from(ts, Vector2(a_x[s], a_y[s]), 8)
		a_timer[s] = 0
		tally.add_abandon(si, NatureTally.AB_RUSH_FAILED)


# =====================================================================================
# body
# =====================================================================================
func _metabolism(s: int, dt: float) -> void:
	var si = a_sp[s]
	var c = p_cost[si] / tpd * a_cf[s] * dt
	if a_preg[s] >= 0.0:
		c *= 1.0 + 0.3 * ph(s, NatureGenetics.FERT)
	if a_state[s] == ST.FLEE or (a_state[s] == ST.HUNT and p_ambush[si] == 0):
		c *= 2.0 * pow(a_gspeed[s], 1.3)
	var i = _tile(a_x[s], a_y[s])
	# nursing young are fed by their mother
	if _nursing(s):
		var ms = slot_of.get(a_mother[s], -1)
		if ms >= 0 and a_energy[ms] > 0.25:
			var e0 = a_energy[s]
			a_energy[s] = minf(1.0, a_energy[s] + c * 1.5)
			tally.add_diet(si, NatureTally.DIET_NURSE, a_energy[s] - e0)
			a_hydr[s] = minf(1.0, a_hydr[s] + p_thirst[si] / tpd * 1.2 * dt)
			a_energy[ms] -= c * 0.6 * ph(ms, NatureGenetics.FERT)
	a_energy[s] -= c
	if p_thirst[si] > 0.0:
		var heat = clampf((land.temp[i] - 12.0) / 18.0, 0.4, 1.4)
		# drought tolerance lowers water loss (it raised it before: inverted formula fixed)
		a_hydr[s] -= p_thirst[si] / tpd * heat / a_gdry[s] * dt
	if p_hab[si] == HB.WATER and land.water[i] == 0:
		a_health[s] -= 0.5 / tpd * dt
		if a_health[s] <= 0.0:
			_die(s, C.STRANDED, 0)
			return
	if p_kind[si] == K.INSECTIVORE and land.water[i] == 0 and land.moist[i] < 0.2:
		a_health[s] -= 0.25 / tpd * dt
	if land.fires.has(i) and p_hab[si] != HB.AIR and land.water[i] == 0:
		a_health[s] -= 0.12 * dt
		if a_health[s] <= 0.0:
			_die(s, C.FIRE, 0)
			return
	if a_energy[s] <= 0.0:
		a_energy[s] = 0.0
		a_health[s] -= 0.2 / tpd * dt
		if a_health[s] <= 0.0:
			var orphan = p_wean[si] > 0.0 and _is_juvenile(s) and a_mother[s] > 0 and not slot_of.has(a_mother[s]) and a_age[s] < a_mat[s] * 0.5
			_die(s, C.ORPHANED if orphan else C.STARVATION, 0)
			return
	if a_hydr[s] <= 0.0:
		a_hydr[s] = 0.0
		a_health[s] -= 0.35 / tpd * dt
		if a_health[s] <= 0.0:
			_die(s, C.THIRST, 0)
			return
	if a_energy[s] > 0.4 and a_hydr[s] > 0.3 and a_health[s] < 1.0:
		a_health[s] = minf(1.0, a_health[s] + 0.08 / tpd * dt)


func _die(s: int, cause: int, killer: int) -> void:
	if a_alive[s] == 0:
		return
	var id = a_id[s]
	var si = a_sp[s]
	r_dx[id] = a_x[s]
	r_dy[id] = a_y[s]
	r_dage[id] = a_age[s]
	a_alive[s] = 0
	slot_of.erase(id)
	dead_slots.append(s)
	preg_store.erase(id)                     # a pregnancy dies with its mother: no phantom births
	history_rev += 1
	r_death[id] = day_f()
	r_cause[id] = cause
	r_killer[id] = killer
	deaths_total += 1
	deaths_by[cause] += 1
	tally.deaths[si] += 1
	tally.cause[si * tally.NC + cause] += 1
	_stat(si, "died_" + CAUSE_WORD[cause].get_slice(" ", 0))
	season_deaths[si] += 1
	season_cause[cause] += 1
	pop[si] -= 1
	_track_extrema(si)
	var m = p_mass[si] * a_gsize[s] * (0.3 if _is_juvenile(s) else 1.0)
	if m >= 2.0 or cause == C.PREDATION:
		var cx = a_x[s]
		var cy = a_y[s]
		var ks = slot_of.get(killer, -1)
		if ks >= 0 and p_hab[a_sp[ks]] == HB.AIR and land.water[_tile(cx, cy)] == 2:
			# a bird carries its catch out of deep water to the nearest perch
			var j = _nearest_not_deep(int(cx), int(cy), 40)
			if j >= 0:
				cx = j % land.W + 0.5
				cy = j / land.W + 0.5
				a_x[ks] = cx
				a_y[ks] = cy
		carc.append({"id": id, "sp": si, "x": cx, "y": cy, "meat": m * 0.6, "mass": m, "day": day_f()})
		tally.carc_created += m * 0.6
		tally.carc_n += 1
	var where = land.region_name(_tile(a_x[s], a_y[s]))
	var txt: String
	if cause == C.PREDATION:
		txt = "%s was killed by %s in %s" % [name_of(id), name_of(killer), where]
	elif cause == C.INJURY:
		txt = "%s died of injuries from %s" % [name_of(id), name_of(killer)]
	else:
		txt = "%s died: %s, aged %s" % [name_of(id), CAUSE_WORD[cause], age_text(a_age[s])]
	var ids = [id] if killer == 0 else [id, killer]
	_commit("death", txt, ids, _notable_death(si), {"cause": cause, "sp": si})
	if pop[si] == 0 and extinct[si] == 0:
		_vanished(si, id, "died (%s)" % CAUSE_WORD[cause])
	if g_leader.get(a_group[s], 0) == id:
		g_leader.erase(a_group[s])
		# the group re-elects lazily when a member next decides


## The species has no living members on the map. Closed worlds: extinction is final.
## Open worlds: absence from the map; it may return only through actual immigration.
func _vanished(si: int, last_id: int, how: String) -> void:
	extinct[si] = 1
	ext_day[si] = day_f()
	ext_last[si] = last_id
	var nm = sdata[si]["name"]
	if cfg.boundary_mode == "closed":
		_commit("extinct", "%s extinct in this world: the last one, %s, %s in %s" % [nm, name_of(last_id), how, land.region_name(_tile(r_dx[last_id], r_dy[last_id]))],
			[last_id], true, {"sp": si})
	else:
		var outside = boundary.count(si) if boundary != null else -1
		_commit("disappear", "No %s remain on the map: the last one, %s, %s%s" % [nm.to_lower(), name_of(last_id), how,
			("; about %d live beyond the edges (estimate)" % outside) if outside > 0 else ("; none known beyond the edges" if outside == 0 else "")], [last_id], true, {"sp": si})


func _day_text(d: float) -> String:
	var di = int(floor(d))
	return "Y%d D%02d" % [di / cfg.days_per_year + 1, di % cfg.days_per_year + 1]


func _at_edge(x: float, y: float, e: int) -> bool:
	match e:
		0: return y < 1.5
		1: return x > land.W - 1.5
		2: return y > land.H - 1.5
	return x < 1.5


## Open worlds: an animal (with any nursing young) walks off the map. It is not dead:
## its record is closed as EMIGRATED with its pedigree intact, it leaves the live
## counts, and it joins the edge reservoir's aggregate count. Its fate outside is unknown.
func _depart(s: int, e: int) -> void:
	var movers = [s]
	for o in _near(a_x[s], a_y[s], 3.0):
		if o != s and _nursing(o) and a_mother[o] == a_id[s]:
			movers.append(o)
	var lead = a_id[s]
	var gid = a_group[s]
	for m in movers:
		_remove_emigrant(m, e)
	var nm = name_of(lead)
	var extra = "" if movers.size() == 1 else " with %d young" % (movers.size() - 1)
	_commit("departure", "%s%s left the map across the %s edge" % [nm, extra, NatureBoundary.EDGE_NAME[e]], [lead], _notable_death(r_sp[lead]),
		{"sp": r_sp[lead], "n": movers.size()})
	# the rest of a group led out heads for the same way out
	if gid > 0:
		for o in _near(r_dx[lead], r_dy[lead], 12.0):
			if a_group[o] == gid and a_state[o] != ST.FLEE and not _nursing(o):
				var ox = r_dx[lead] + (r_dx[lead] - a_x[o]) * 0.0
				var oy = r_dy[lead]
				var v = [Vector2(0, -3), Vector2(3, 0), Vector2(0, 3), Vector2(-3, 0)][e]
				_go(o, ox + v.x, oy + v.y, ST.TRAVEL)


func _remove_emigrant(s: int, e: int) -> void:
	if a_alive[s] == 0:
		return
	var id = a_id[s]
	var si = a_sp[s]
	r_dx[id] = a_x[s]
	r_dy[id] = a_y[s]
	r_dage[id] = a_age[s]
	r_exit[id] = day_f()
	preg_store.erase(id)                     # an emigrant's pregnancy leaves with her (fate unknown)
	history_rev += 1
	a_alive[s] = 0
	slot_of.erase(id)
	dead_slots.append(s)
	pop[si] -= 1
	_track_extrema(si)
	tally.departures[si] += 1
	if boundary != null:
		boundary.receive(si, e, a_sex[s])
	if g_leader.get(a_group[s], 0) == id:
		g_leader.erase(a_group[s])
	if pop[si] == 0 and extinct[si] == 0:
		_vanished(si, id, "left across the %s edge" % NatureBoundary.EDGE_NAME[e])


## Open worlds: admit up to n immigrants of species si near (x, y) from reservoir i.
## Each member needs a valid tile; the source is debited only per admitted animal.
## Immigrants have unknown parents and known generation 0 (no invented ancestry).
func admit_immigrants(si: int, x: float, y: float, n: int, i: int, r: RandomNumberGenerator) -> Array:
	var gid = next_group if p_social[si] in [1, 2, 3] and n > 1 else 0
	if gid > 0:
		next_group += 1
	var ids = []
	for k in n:
		var p = Vector2(-1, -1)
		for t in 12:
			var q = Vector2(x + r.randf_range(-1.5, 1.5), y + r.randf_range(-1.5, 1.5))
			# int() truncates toward zero: a point just past the edge must not pass as tile 0
			if q.x >= 0.0 and q.y >= 0.0 and q.x < land.W and q.y < land.H and _valid_home(si, int(q.x), int(q.y)):
				p = q
				break
		if p.x < 0:
			continue
		var sex = boundary.debit(i)
		var age = r.randf_range(p_mature[si], p_life[si] * 0.5)
		var id = _spawn(si, p.x, p.y, sex, age, 0, 0, 0, gid, _founder_al(), _founder_cos())
		r_founder[id] = 2
		var s = slot_of[id]
		a_energy[s] = r.randf_range(0.6, 0.9)
		a_hydr[s] = r.randf_range(0.6, 0.9)
		if gid > 0 and ids.is_empty():
			g_leader[gid] = id
		ids.append(id)
		pop[si] += 1
		_track_extrema(si)
		tally.arrivals[si] += 1
	if ids.is_empty():
		return ids
	var nm = sdata[si]["name"].to_lower()
	var plural = "" if nm.ends_with("s") or nm.ends_with("fish") else "s"
	var e = NatureBoundary.EDGE_NAME[i % 4]
	if extinct[si] == 1:
		extinct[si] = 0
		_commit("recolonize", "%s returned: %d arrived across the %s edge into %s (absent since %s)" % [sdata[si]["name"], ids.size(), e,
			land.region_name(_tile(x, y)), _day_text(ext_day[si])], ids, true, {"sp": si})
	else:
		_commit("arrival", "%d %s%s arrived across the %s edge into %s" % [ids.size(), nm, plural, e, land.region_name(_tile(x, y))], ids,
			ids.size() >= 4 or pop[si] <= ids.size() * 2, {"sp": si})
	return ids


func _notable_death(si: int) -> bool:
	return p_mass[si] >= 150.0 and keys[si] not in ["zebra", "wildebeest", "buffalo"] or pop[si] <= 3


# =====================================================================================
# daily: ageing, births, carcass decay, population records
# =====================================================================================
func _daily() -> void:
	var d = day_f()
	for s in n:
		if a_alive[s] == 0:
			continue
		var si = a_sp[s]
		a_age[s] += 1.0
		# water rising under a resting / grazing / drinking land animal or bird: it
		# decides again this tick (and leaves deep water) instead of staying put
		if (p_hab[si] == HB.LAND or p_hab[si] == HB.AIR) and (a_state[s] == ST.REST or a_state[s] == ST.GRAZE or a_state[s] == ST.DRINK) \
				and (land.water[_tile(a_x[s], a_y[s])] == 2 or (p_hab[si] == HB.LAND and _offshore(_tile(a_x[s], a_y[s])))):
			a_think[s] = 0
		# ageing: Gompertz hazard, half the cohort gone by the species' lifespan
		var L = p_life[si]
		var b = 6.0 / L
		# longevity stretches the hazard's time scale: h(age / g) / g
		var gl = ph(s, NatureGenetics.LONGEV)
		var ae = a_age[s] / gl
		var h = b * 0.693 / (exp(6.0) - 1.0) * exp(b * ae) / gl
		# hazard per day -> probability over one day (dt = 1 day)
		if rng_life.randf() < 1.0 - exp(-h):
			# the same hazard takes the young too (rarely). It is background mortality,
			# recorded as "disease" for continuity; there is no pathogen model.
			_die(s, C.OLD_AGE if ae >= L * 0.5 else C.DISEASE, 0)
			continue
		var mass = _mass_s(s)
		if mass > r_peak[a_id[s]]:
			r_peak[a_id[s]] = mass
		if a_preg[s] >= 0.0:
			a_preg[s] -= 1.0
			if a_preg[s] <= 0.0:
				_give_birth(s)
		# territorial animals settle where they are when they mature
		if p_terr[si] > 0.0 and absf(a_age[s] - a_mat[s]) < 0.5:
			a_hx[s] = a_x[s]
			a_hy[s] = a_y[s]
	# carcasses rot (meat goes to decomposers)
	var keep: Array = []
	var remap := {}
	for ci in carc.size():
		var c = carc[ci]
		var m0 = float(c["meat"])
		c["meat"] = float(c["meat"]) - float(c["mass"]) * 0.06
		if c["meat"] > 0.0 and d - float(c["day"]) < 14.0:
			remap[ci] = keep.size()
			keep.append(c)
			tally.carc_decayed += m0 - float(c["meat"])
		else:
			tally.carc_decayed += maxf(0.0, m0)
	if keep.size() != carc.size():
		carc = keep
		for s in n:
			if a_alive[s] == 1 and a_carc[s] >= 0:
				a_carc[s] = remap.get(a_carc[s], -1)
	var day_i = int(d)
	match cfg.boundary_mode:
		"legacy_baseline":
			_immigration()
		"open":
			if boundary != null:
				if day_i % (cfg.days_per_year / 4) == 0 and day_i > 0:
					boundary.season_update()
				boundary.daily()
	if day_i % 5 == 0:
		_count_pop()
		_sample_pop()
	if day_i % (cfg.days_per_year / 4) == 0 and day_i > 0:
		_season_summary()


## The map is a window onto a larger land. When a species has become scarce here,
## a few animals occasionally wander in across the map edge where their habitat
## reaches it. They are recorded as immigrants with unknown parents (no invented
## lineage), and their arrival is a committed event.
func _immigration() -> void:
	for si in S:
		var base = float(sdata[si]["founders"]) * cfg.start_density
		if float(pop[si]) >= base * 0.2 or rng_life.randf() > 0.06:
			continue
		var r = rng_life
		var spot = Vector2(-1, -1)
		var best_w = 0.0
		for t in 32:
			var side = r.randi() % 4
			var u = r.randi_range(1, land.W - 2)
			var x = [1, land.W - 2, u, u][side]
			var y = [u, u, 1, land.H - 2][side]
			if not _valid_home(si, x, y):
				continue
			var bw = biome_w[si][land.biome[y * land.W + x]] * r.randf()
			if bw > best_w:
				best_w = bw
				spot = Vector2(x + 0.5, y + 0.5)
		if spot.x < 0:
			continue
		var gmin = int(sdata[si]["group"][0])
		var gmax = int(sdata[si]["group"][1])
		var gsize = clampi(r.randi_range(gmin, gmax), 2, 6)
		var gid = next_group if p_social[si] in [1, 2, 3] else 0
		if gid > 0:
			next_group += 1
		var ids = []
		for k in gsize:
			var age = r.randf_range(p_mature[si], p_life[si] * 0.5)
			var id = _spawn(si, spot.x + r.randf_range(-1.0, 1.0), spot.y + r.randf_range(-1.0, 1.0), k % 2, age, 0, 0, 0, gid, _founder_al(), _founder_cos())
			r_founder[id] = 2
			if gid > 0 and k == 0:
				g_leader[gid] = id
			ids.append(id)
			pop[si] += 1
			_track_extrema(si)
			tally.arrivals[si] += 1
		if extinct[si] == 1:
			extinct[si] = 0
			_commit("recolonize", "%s returned to the map: immigrants from beyond the edge (absent since %s)" % [sdata[si]["name"], _day_text(ext_day[si])], ids, true, {"sp": si})
		var nm = sdata[si]["name"].to_lower()
		_commit("arrival", "%d %s%s arrived from beyond the map edge into %s" % [gsize, nm, "" if nm.ends_with("s") or nm.ends_with("fish") else "s", land.region_name(_tile(spot.x, spot.y))], ids, true, {"sp": si})


func _give_birth(s: int) -> void:
	var si = a_sp[s]
	a_preg[s] = -1.0
	if a_energy[s] < 0.15:
		preg_store.erase(a_id[s])
		tally.miscarriages[si] += 1
		_commit("miscarry", "%s lost a pregnancy (starving)" % name_of(a_id[s]), [a_id[s]], false)
		return
	var alive_n = slot_of.size()
	if alive_n >= cfg.max_animals:
		# blocked by the technical cap: no child is created and the unborn genotypes are
		# discarded (not kept as a pending pregnancy)
		preg_store.erase(a_id[s])
		tally.cap_blocked[si] += 1
		if not cap_reached:
			tally.cap_hits += 1
			cap_reached = true
			_commit("cap", "Population limit (%d animals) reached: births are paused until numbers fall" % cfg.max_animals, [], true)
		return
	cap_reached = false
	var mid = a_id[s]
	var fid = a_mate[s]
	var pg: Dictionary = preg_store.get(mid, {})
	preg_store.erase(mid)
	if pg.is_empty():
		return
	var litter = maxi(1, int(round(int(pg["n"]) * clampf(a_energy[s] + 0.2, 0.4, 1.0))))
	var generation = maxi(r_gen[mid], r_gen[fid] if fid > 0 else 0) + 1
	var born = []
	var pal: PackedFloat32Array = pg["al"]
	var pcs: PackedByteArray = pg["cos"]
	for k in litter:
		var al = pal.slice(k * NatureGenetics.A, (k + 1) * NatureGenetics.A)
		var id = _spawn(si, a_x[s] + rng_life.randf_range(-0.4, 0.4), a_y[s] + rng_life.randf_range(-0.4, 0.4), rng_life.randi() % 2, 0.0, mid, fid, generation, a_group[s], al, pcs[k])
		_note_variant(id)
		var cs = slot_of[id]
		a_energy[cs] = 0.75
		a_hx[cs] = a_hx[s]
		a_hy[cs] = a_hy[s]
		born.append(id)
		births_total += 1
		tally.births[si] += 1
		season_births[si] += 1
		pop[si] += 1
		_track_extrema(si)
	a_lastb[s] = day_f()
	a_energy[s] -= 0.1
	tally.litters[si] += 1
	if not kids.has(mid):
		kids[mid] = []
	kids[mid].append_array(born)
	if fid > 0:
		if not kids.has(fid):
			kids[fid] = []
		kids[fid].append_array(born)
	var names = ", ".join(born.map(func(b): return "#%d" % b))
	var txt = "%s gave birth to %s (%s) in %s" % [name_of(mid), "%d young" % born.size() if born.size() > 1 else "one young", names, land.region_name(_tile(a_x[s], a_y[s]))]
	_commit("birth", txt, [mid, fid] + born if fid > 0 else [mid] + born, false, {"sp": si, "n": born.size()})
	if extinct[si] == 1:
		extinct[si] = 0


## Genotypes are fixed at conception: the litter's potential size is drawn now
## (demography stream) and each fetus gets one allele per locus from each parent
## (genetics stream). Birth later delivers the first k of them; no rerolls.
func _conceive(s: int, fid: int) -> void:
	var si = a_sp[s]
	var mid = a_id[s]
	var n = rng_life.randi_range(p_lmin[si], p_lmax[si])
	var al := PackedFloat32Array()
	var cs := PackedByteArray()
	var ma = r_al.slice(mid * NatureGenetics.A, (mid + 1) * NatureGenetics.A)
	var fa = r_al.slice(fid * NatureGenetics.A, (fid + 1) * NatureGenetics.A)
	for k in n:
		al.append_array(gen.inherit(ma, fa))
		cs.append(gen.inherit_cosmetic(r_cos[mid], r_cos[fid]))
	preg_store[mid] = {"father": fid, "n": n, "al": al, "cos": cs}


func _count_pop() -> void:
	pop.fill(0)
	for s in n:
		if a_alive[s] == 1:
			pop[a_sp[s]] += 1


## Population history at three resolutions: 5-day samples for the last FINE_YEARS
## years, seasonal samples and annual samples for all time. Older fine samples are
## dropped only because the seasonal series already covers them (a presentation /
## storage resolution change; no animal record is touched). All-time extrema are kept
## exactly, from every change, not from samples.
func _sample_pop() -> void:
	var d = int(round(day_f()))
	var smp = {"day": d, "counts": pop.duplicate()}
	pop_samples.append(smp)
	var keep_from = d - FINE_YEARS * cfg.days_per_year
	while pop_samples.size() > 0 and int(pop_samples[0]["day"]) < keep_from:
		pop_samples.remove_at(0)
	if d % (cfg.days_per_year / 4) == 0:
		pop_seasons.append(smp)
	if d % cfg.days_per_year == 0:
		pop_years.append(smp)


func _track_extrema(si: int) -> void:
	if pop[si] > pop_peak[si]:
		pop_peak[si] = pop[si]
		pop_peak_day[si] = day_f()
	if pop[si] < pop_low[si]:
		pop_low[si] = pop[si]
		pop_low_day[si] = day_f()


func _season_summary() -> void:
	var nb = 0
	var nd = 0
	for si in S:
		nb += season_births[si]
		nd += season_deaths[si]
	var causes = []
	for c in range(1, C.size()):
		if season_cause[c] > 0:
			causes.append("%d %s" % [season_cause[c], CAUSE_WORD[c] if c != C.STRANDED else "stranded"])
	var top = []
	var order = range(S)
	order.sort_custom(func(a, b): return season_births[a] > season_births[b])
	for k in mini(3, S):
		if season_births[order[k]] > 0:
			top.append("%d %s" % [season_births[order[k]], sdata[order[k]]["name"].to_lower()])
	var prev = (land.season_index() + 3) % 4
	var txt = "%s, year %d: %d born%s; %d died%s" % [NatureLand.SEASONS[prev], land.year() if land.season_index() != 0 else land.year() - 1, nb,
		(" (" + ", ".join(top) + ")") if top else "", nd, (" (" + ", ".join(causes) + ")") if causes else ""]
	_commit("season", txt, [], true)
	season_births.fill(0)
	season_deaths.fill(0)
	season_cause.fill(0)


# =====================================================================================
# events and names
# =====================================================================================
func name_of(id: int) -> String:
	if id <= 0 or id >= r_sp.size():
		return "unknown"
	return "%s #%d" % [sdata[r_sp[id]]["name"], id]


func age_text(days: float) -> String:
	var y = int(days) / cfg.days_per_year
	var d = int(days) % cfg.days_per_year
	if y == 0:
		return "%d days" % d
	return "%dy %dd" % [y, d]


func _stat(si: int, what: String) -> void:
	var k = keys[si] + ":" + what
	stat[k] = int(stat.get(k, 0)) + 1


func _commit(kind: String, text: String, ids: Array, significant: bool, extra: Dictionary = {}) -> void:
	var e = {"t": day_f(), "kind": kind, "text": text, "ids": ids, "significant": significant}
	for k in extra:
		e[k] = extra[k]
	events.append(e)
	for id in ids:
		if id <= 0:
			continue
		if not hist.has(id):
			hist[id] = []
		var h: Array = hist[id]
		h.append(e)
		if h.size() > HIST_CAP:
			# keep the birth record, drop the oldest routine entry
			h.remove_at(1 if h.size() > 1 else 0)


## Heritable trait names (research telemetry and the inspector).
func trait_names() -> Array:
	return NatureGenetics.LOCI


## Genotypic value (mean of the two alleles) of locus k for a living slot.
func trait_of_slot(s: int, k: int) -> float:
	return trait_of_record(a_id[s], k)


## Genotypic value of locus k for any id (fixed at conception).
func trait_of_record(id: int, k: int) -> float:
	return NatureGenetics.genotype(r_al, id * NatureGenetics.A, k)


## The two alleles of locus k for any id.
func alleles_of(id: int, k: int) -> Vector2:
	var o = id * NatureGenetics.A + 2 * k
	return Vector2(r_al[o], r_al[o + 1])


func color_of(id: int) -> int:
	return NatureGenetics.color_of(r_cos[id])


## Rare inherited coloration: every variant birth is recorded on the animal; the first
## of each variant per species enters the chronicle once per world.
func _note_variant(id: int) -> void:
	var c = NatureGenetics.color_of(r_cos[id])
	if c == NatureGenetics.COLOR_NORMAL:
		return
	var si = r_sp[id]
	var key = "%d:%d" % [si, c]
	var word = NatureGenetics.COLOR_WORD[c].to_lower()
	if not variant_seen.has(key):
		variant_seen[key] = id
		_commit("first_variant", "First %s %s recorded in this world: %s, born to %s and %s" % [word, sdata[si]["name"].to_lower(), name_of(id),
			name_of(r_mother[id]) if r_mother[id] > 0 else "unknown", name_of(r_father[id]) if r_father[id] > 0 else "unknown"], [id], true, {"sp": si})
	else:
		_commit("variant", "%s was born %s" % [name_of(id), word], [id], false, {"sp": si})


## Break the simulation <-> boundary reference cycle so both can be freed.
func dispose() -> void:
	if boundary != null:
		boundary.sim = null
		boundary = null


func drain_events() -> Array:
	var e = events
	events = []
	return e


func alive_count() -> int:
	return slot_of.size()


## Digest of the whole simulation state (determinism checks).
func digest() -> String:
	var ctx = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(land.digest().to_utf8_buffer())
	ctx.update(a_id.to_byte_array())
	ctx.update(a_alive)
	ctx.update(a_x.to_byte_array())
	ctx.update(a_y.to_byte_array())
	ctx.update(a_energy.to_byte_array())
	ctx.update(a_state.to_byte_array())
	ctx.update(a_hydr.to_byte_array())
	ctx.update(a_health.to_byte_array())
	ctx.update(a_age.to_byte_array())
	ctx.update(a_preg.to_byte_array())
	ctx.update(r_cause)
	ctx.update(r_death.to_byte_array())
	ctx.update(r_exit.to_byte_array())
	ctx.update(r_al.to_byte_array())
	ctx.update(r_cos)
	ctx.update(var_to_bytes([tick, next_id, births_total, deaths_total, carc.size(), SCHEMA_VERSION, cfg.boundary_mode, cfg.genetics_version,
		preg_store.size(), rng.state, rng_life.state, rng_gen.state, rng_fgen.state, rng_bnd.state]))
	if boundary != null:
		ctx.update(boundary.res_f.to_byte_array())
		ctx.update(boundary.res_m.to_byte_array())
	return ctx.finish().hex_encode().substr(0, 16)
