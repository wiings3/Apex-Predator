class_name NatureLineage
extends RefCounted
## Lineage queries over the simulation's permanent records (spec "Stability and
## Genetics" section 6). Read-only: nothing here touches the simulation's state or its
## random streams.
##
## A lineage is rooted at any recorded animal and means every unique recorded
## descendant of that animal through either parent. Lineages are not exclusive clans:
## two lineages can share descendants. Descendants are counted once each (a visited
## set), the root is excluded, and nothing is inferred beyond the records (immigrants
## have unknown parents, emigrants have an unknown fate outside).
##
## Large lineages are counted by a budgeted job (step() processes a bounded number of
## records per call) so the observer never blocks; results are cached against the
## simulation's history revision and refreshed lazily.

var sim: NatureSim
var cache: Dictionary = {}          # root -> result (with "rev")
var job: Dictionary = {}            # root -> running job state


func _init(p_sim: NatureSim) -> void:
	sim = p_sim


## Cached result for root if it is current enough (max_age_days of simulated time),
## else null. Use request() + step() to (re)compute.
func get_result(root: int, max_age_days: float = 1.0):
	var r = cache.get(root)
	if r == null:
		return null
	if sim.day_f() - float(r["day"]) > max_age_days:
		return r if not job.has(root) else r
	return r


## Start (or keep) a job for root. Returns true when a fresh result is already cached.
func request(root: int, max_age_days: float = 1.0) -> bool:
	var r = cache.get(root)
	if r != null and (r["rev"] == sim.history_rev or sim.day_f() - float(r["day"]) <= max_age_days):
		return true
	if not job.has(root):
		job[root] = {"queue": PackedInt32Array(sim.kids.get(root, [])), "seen": {}, "order": PackedInt32Array(), "phase": 0, "i": 0}
	return false


## Advance every running job by at most `budget` records in total. Returns the number
## of jobs still running.
func step(budget: int = 4000) -> int:
	var roots = job.keys()
	roots.sort()
	for root in roots:
		if budget <= 0:
			break
		budget = _advance(root, budget)
	return job.size()


## Compute synchronously (tests, small lineages).
func compute(root: int) -> Dictionary:
	request(root, -1.0)
	if job.has(root):
		while job.has(root):
			_advance(root, 1 << 30)
	return cache[root]


func progress(root: int) -> int:
	return job[root]["seen"].size() if job.has(root) else -1


func _advance(root: int, budget: int) -> int:
	var j: Dictionary = job[root]
	var seen: Dictionary = j["seen"]
	var q: PackedInt32Array = j["queue"]
	if j["phase"] == 0:
		# traversal: unique descendants through either parent
		while q.size() > 0 and budget > 0:
			var c = q[q.size() - 1]
			q.resize(q.size() - 1)
			budget -= 1
			if seen.has(c) or c == root:
				continue
			seen[c] = true
			for k in sim.kids.get(c, []):
				if not seen.has(k):
					q.append(k)
		j["queue"] = q
		if q.size() > 0:
			return budget
		var order = PackedInt32Array(seen.keys())
		order.sort()                          # ids are assigned at birth: parents precede children
		j["order"] = order
		j["phase"] = 1
		j["depth"] = {root: 0}
		j["acc"] = _new_acc()
	var order: PackedInt32Array = j["order"]
	var depth: Dictionary = j["depth"]
	var acc: Dictionary = j["acc"]
	while j["i"] < order.size() and budget > 0:
		var id = order[j["i"]]
		j["i"] += 1
		budget -= 1
		var dm = depth.get(sim.r_mother[id], -1)
		var df = depth.get(sim.r_father[id], -1)
		var dd = maxi(dm, df) + 1                 # longest known path from the root
		depth[id] = dd
		_accumulate(acc, id, dd)
	if j["i"] < order.size():
		return budget
	var res = _finish(root, acc, order.size(), seen)
	cache[root] = res
	job.erase(root)
	return budget


func _new_acc() -> Dictionary:
	var L = NatureGenetics.L
	var sums := PackedFloat32Array()
	sums.resize(L)
	return {"living": 0, "dead": 0, "emigrated": 0, "max_depth": 0, "oldest": 0, "oldest_age": -1.0, "largest": 0, "largest_mass": -1.0,
		"regions": {}, "sums": sums, "albino": 0, "melanistic": 0, "albino_living": 0, "melanistic_living": 0,
		"cohorts": {}, "living_ids": PackedInt32Array(), "by_gen": {}}


func _accumulate(acc: Dictionary, id: int, dd: int) -> void:
	var s = sim.slot_of.get(id, -1)
	acc["max_depth"] = maxi(acc["max_depth"], dd)
	acc["by_gen"][dd] = int(acc["by_gen"].get(dd, 0)) + 1
	var age: float
	var col = sim.color_of(id)
	if s >= 0:
		acc["living"] += 1
		age = sim.a_age[s]
		var r = sim.a_region[s]
		acc["regions"][r] = int(acc["regions"].get(r, 0)) + 1
		for k in NatureGenetics.L:
			acc["sums"][k] += sim.trait_of_record(id, k)
		if acc["living_ids"].size() < 400:
			acc["living_ids"].append(id)
		if col == NatureGenetics.COLOR_ALBINO:
			acc["albino_living"] += 1
		elif col == NatureGenetics.COLOR_MELANIC:
			acc["melanistic_living"] += 1
	elif sim.r_exit[id] >= 0.0:
		acc["emigrated"] += 1
		age = sim.r_dage[id]
	else:
		acc["dead"] += 1
		age = sim.r_dage[id]
	if col == NatureGenetics.COLOR_ALBINO:
		acc["albino"] += 1
	elif col == NatureGenetics.COLOR_MELANIC:
		acc["melanistic"] += 1
	if age > acc["oldest_age"]:
		acc["oldest_age"] = age
		acc["oldest"] = id
	if sim.r_peak[id] > acc["largest_mass"]:
		acc["largest_mass"] = sim.r_peak[id]
		acc["largest"] = id
	# birth-cohort genotype means (by simulated year of birth)
	var y = int(floor(sim.r_birth[id] / sim.cfg.days_per_year)) + 1
	var c = acc["cohorts"].get(y)
	if c == null:
		var z := PackedFloat32Array()
		z.resize(NatureGenetics.L)
		c = {"n": 0, "sums": z}
		acc["cohorts"][y] = c
	c["n"] += 1
	for k in NatureGenetics.L:
		c["sums"][k] += sim.trait_of_record(id, k)


func _finish(root: int, acc: Dictionary, total: int, seen: Dictionary) -> Dictionary:
	var L = NatureGenetics.L
	var n = acc["living"]
	var means := PackedFloat32Array()
	means.resize(L)
	for k in L:
		means[k] = acc["sums"][k] / n if n > 0 else 0.0
	# species peers: every other living member of the root's species
	var si = sim.r_sp[root]
	var peer := PackedFloat32Array()
	peer.resize(L)
	var pn = 0
	for s in sim.n:
		if sim.a_alive[s] == 1 and sim.a_sp[s] == si:
			pn += 1
			for k in L:
				peer[k] += sim.trait_of_record(sim.a_id[s], k)
	for k in L:
		peer[k] = peer[k] / pn if pn > 0 else 0.0
	var cohorts = []
	var ys = acc["cohorts"].keys()
	ys.sort()
	for y in ys:
		var c = acc["cohorts"][y]
		var m := PackedFloat32Array()
		m.resize(L)
		for k in L:
			m[k] = c["sums"][k] / c["n"]
		cohorts.append({"year": y, "n": c["n"], "means": m})
	# living descendants ordered by depth (deepest first) then id
	var living = Array(acc["living_ids"])
	var root_alive = sim.slot_of.has(root)
	var status: String
	if acc["living"] > 0 or root_alive:
		status = "living"
	elif sim.cfg.boundary_mode == "closed" and acc["emigrated"] == 0 and not _pending_pregnancy(root, seen):
		status = "extinct"
	else:
		status = "no living members on the map"
	return {"root": root, "rev": sim.history_rev, "day": sim.day_f(), "total": total, "living": acc["living"], "dead": acc["dead"], "emigrated": acc["emigrated"],
		"max_depth": acc["max_depth"], "by_gen": acc["by_gen"], "oldest": acc["oldest"], "oldest_age": acc["oldest_age"], "largest": acc["largest"],
		"largest_mass": acc["largest_mass"], "regions": acc["regions"], "living_means": means, "living_n": n, "peer_means": peer, "peer_n": pn,
		"cohorts": cohorts, "albino": acc["albino"], "melanistic": acc["melanistic"], "albino_living": acc["albino_living"],
		"melanistic_living": acc["melanistic_living"], "living_ids": living, "status": status, "root_alive": root_alive}


## A living female outside the lineage may still carry a fetus fathered by a member.
func _pending_pregnancy(root: int, seen: Dictionary) -> bool:
	for mid in sim.preg_store:
		var f = int(sim.preg_store[mid]["father"])
		if f == root or seen.has(f):
			return true
	return false


## Children of id, both parents of each listed, paged (family view).
func family_page(id: int, page: int, per_page: int = 50) -> Dictionary:
	var ch: Array = sim.kids.get(id, [])
	var pages = maxi(1, int(ceil(ch.size() / float(per_page))))
	page = clampi(page, 0, pages - 1)
	var rows = []
	for c in ch.slice(page * per_page, (page + 1) * per_page):
		rows.append({"id": c, "mother": sim.r_mother[c], "father": sim.r_father[c], "kids": sim.kids.get(c, []).size()})
	return {"rows": rows, "page": page, "pages": pages, "total": ch.size()}
