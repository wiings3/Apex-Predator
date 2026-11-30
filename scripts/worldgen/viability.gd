class_name WorldViability
extends RefCounted
## Read-only post-warmup checks and player entry selection (Procedural World Spec 7.1, 8).
## Nothing here moves, heals, feeds or creates anything.


## Simulation invariants: a failure is a bug, not an unlucky seed.
static func invariants(w) -> Array:
	var bad: Array = EcoInvariants.check(w)
	for a in w.animals:
		if not a.alive:
			bad.append("dead entity %d still in active registry" % a.entity_id)
			continue
		if a.is_player:
			bad.append("player present before arrival")
		var t = TerrainQuery.at(a.global_position)
		if a.is_land_animal() and t == TerrainQuery.DEEP and a.grapple == null and a.deep_time > 8.0:
			bad.append("herbivore %d stuck in deep water" % a.entity_id)
		for v in [a.hp, a.stamina, a.hunger, a.thirst, a.fatigue, a.global_position.x, a.global_position.y]:
			if is_nan(v) or is_inf(v):
				bad.append("non-finite stat on %d" % a.entity_id)
	for id in w.territory.claims.keys():
		var c = w.territory.claims[id]["croc"]
		if c == null or not is_instance_valid(c) or not c.alive:
			bad.append("orphan territory claim %d" % id)
	for s in w.habitat.sites:
		if s.stock < -0.0001:
			bad.append("negative stock at site %d" % s.id)
	for c in w.carcasses:
		if c.portions_left < 0 or c.portions_left + c.portions_eaten + c.portions_decayed != c.portions_total:
			bad.append("carcass %d portions not conserved" % c.death_id)
	for id in w.groups.keys():
		for m in w.groups[id].members:
			if not is_instance_valid(m) or not m.alive or m.group != w.groups[id]:
				bad.append("invalid group membership in group %d" % id)
				break
	return bad


## Minimum playability floors (spec 8.1). Returns reason codes; empty = viable.
static func viability(w, cfg: WorldGenConfig) -> Array:
	var why: Array = []
	if w.living_count(&"fish") < cfg.min_fish:
		why.append("fish<%d" % cfg.min_fish)
	if w.living_count(&"gazelle") < cfg.min_gazelle:
		why.append("gazelle<%d" % cfg.min_gazelle)
	if w.living_count(&"zebra") < cfg.min_zebra:
		why.append("zebra<%d" % cfg.min_zebra)
	var rivals = 0
	for a in w.animals:
		if a.alive and a is Crocodile and not a.is_boss and not a.is_player:
			rivals += 1
	if rivals == 0 and w.migration.reserved("croc") == 0:
		why.append("no_rival")
	if w.boss == null or not is_instance_valid(w.boss) or not w.boss.alive:
		why.append("no_boss")
	elif TerrainQuery.at(w.boss.global_position) == TerrainQuery.LAND and w.boss.grapple == null:
		why.append("boss_on_land")
	var g = 0
	for s in w.habitat.grass:
		if s.stock >= cfg.min_patch_units:
			g += 1
	if g < cfg.min_grass_patches:
		why.append("grass_patches")
	var aq = 0
	for s in w.habitat.aquatic:
		if s.stock >= cfg.min_patch_units:
			aq += 1
	if aq < cfg.min_aquatic_patches:
		why.append("aquatic_patches")
	return why


# ================================================================ entry selection (7.1)
static func _threat(a, juvenile_r: float) -> bool:
	# an ordinary predator that can realistically threaten the juvenile: a larger crocodile
	return a is Crocodile and not a.is_boss and not a.is_player and a.radius > juvenile_r


static func escape_headings(p: Vector2, length: float) -> Array:
	var ok: Array = []
	for i in 16:
		var h = TAU * i / 16.0
		var good = true
		var d = 4.0
		while d <= length:
			var q = p + Vector2.from_angle(h) * d
			if not TerrainQuery.in_bounds(q, 4.0) or not TerrainQuery.is_water(q):
				good = false
				break
			d += 4.0
		if good:
			ok.append(h)
	return ok


static func _distinct_pair(hs: Array, sep: float) -> bool:
	for i in hs.size():
		for j in range(i + 1, hs.size()):
			if absf(angle_difference(hs[i], hs[j])) >= sep:
				return true
	return false


## Water components that avoid the boss home disk (one flood fill): per tile the
## component id, per component its bounding box and whether it touches a bank
## (an outer shallow tile next to land).
static func water_components(boss_home: Vector2, boss_r: float) -> Dictionary:
	var ts = float(TerrainQuery.cfg.tile_size)
	var cols = TerrainQuery.cols()
	var rows = TerrainQuery.rows()
	var comp = PackedInt32Array()
	comp.resize(cols * rows)
	comp.fill(-1)
	var info: Array = []
	for sy in rows:
		for sx in cols:
			var si = sy * cols + sx
			if comp[si] >= 0 or TerrainQuery.tile_at(sx, sy) == TerrainQuery.LAND:
				continue
			if Vector2(sx * ts + ts * 0.5, sy * ts + ts * 0.5).distance_to(boss_home) <= boss_r:
				continue
			var id = info.size()
			var bb = Rect2(sx * ts, sy * ts, ts, ts)
			var bank = false
			var q = PackedInt32Array([si])
			comp[si] = id
			var head = 0
			while head < q.size():
				var c = q[head]
				head += 1
				var cx = c % cols
				var cy = c / cols
				bb = bb.expand(Vector2(cx * ts, cy * ts)).expand(Vector2(cx * ts + ts, cy * ts + ts))
				if not bank and TerrainQuery.tile_at(cx, cy) == TerrainQuery.SHALLOW and \
						(TerrainQuery.tile_at(cx + 1, cy) == TerrainQuery.LAND or TerrainQuery.tile_at(cx - 1, cy) == TerrainQuery.LAND):
					bank = true
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx = cx + d.x
					var ny = cy + d.y
					if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
						continue
					var ni = ny * cols + nx
					if comp[ni] >= 0 or TerrainQuery.tile_at(nx, ny) == TerrainQuery.LAND:
						continue
					if Vector2(nx * ts + ts * 0.5, ny * ts + ts * 0.5).distance_to(boss_home) <= boss_r:
						continue
					comp[ni] = id
					q.append(ni)
			info.append({"rect": bb, "bank": bank, "tiles": q.size()})
	return {"comp": comp, "info": info, "cols": cols}


## Farthest reachable water distance (bounded by the component box) and bank access.
static func water_reach(p: Vector2, comps: Dictionary) -> Vector2:
	var ts = float(TerrainQuery.cfg.tile_size)
	var i = int(p.y / ts) * int(comps["cols"]) + int(p.x / ts)
	var id = comps["comp"][i]
	if id < 0:
		return Vector2.ZERO
	var inf: Dictionary = comps["info"][id]
	var r: Rect2 = inf["rect"]
	var far = 0.0
	for c in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		far = maxf(far, absf(c.y - p.y))   # along-river extent (rivers run north-south)
	return Vector2(far, 1.0 if inf["bank"] else 0.0)


## All hard-valid candidates with their score: [{pos, score, heads}]. Read-only.
static func entry_candidates(w, cfg: WorldGenConfig, juvenile_r: float) -> Array:
	var out: Array = []
	var ts = TerrainQuery.cfg.tile_size
	var L = w.layout
	var y_max = L.band_y1[mini(cfg.entry_bands, L.band_y1.size()) - 1] if L else w.cfg.world_size.y * 0.66
	var boss_home: Vector2 = w.boss.home if w.boss else Vector2(-9999, -9999)
	var bh_r = cfg.boss_home_radius + cfg.entry_boss_home_pad
	var sep = deg_to_rad(cfg.entry_escape_sep_deg)
	for ty in TerrainQuery.rows():
		var cy = ty * ts + ts * 0.5
		if cy >= y_max:
			break
		for tx in TerrainQuery.cols():
			if TerrainQuery.tile_at(tx, ty) != TerrainQuery.DEEP:
				continue
			var p = Vector2(tx * ts + ts * 0.5, cy)
			if not TerrainQuery.in_bounds(p, juvenile_r + 2.0):
				continue
			if p.distance_to(boss_home) <= bh_r:
				continue
			if w.boss and p.distance_to(w.boss.global_position) <= cfg.entry_boss_dist:
				continue
			var bad = false
			var nearest_threat = 400.0
			for a in w.animals:
				if not a.alive:
					continue
				var d = p.distance_to(a.global_position)
				if d < juvenile_r + a.radius + 2.0:
					bad = true
					break
				if _threat(a, juvenile_r):
					nearest_threat = minf(nearest_threat, d)
					if d <= cfg.entry_predator_dist:
						bad = true
						break
					# committed attacks: telegraph/lunge/bite swept range
					if a.act in [Crocodile.Act.LUNGE_TELEGRAPH, Crocodile.Act.LUNGE, Crocodile.Act.BITE_WINDUP]:
						if d <= a.bite_reach + a.snout_offset + 90.0 + cfg.entry_attack_pad:
							bad = true
							break
			if bad:
				continue
			for l in w.grapples.links:
				if is_instance_valid(l.victim) and p.distance_to(l.victim.global_position) <= l.victim.radius + l.holder.radius + 40.0 + cfg.entry_attack_pad:
					bad = true
					break
			if bad:
				continue
			for c in w.carcasses:
				if p.distance_to(c.global_position) <= juvenile_r + 14.0:
					bad = true
					break
			if bad:
				continue
			for g in w.habitat.gates:
				if p.distance_to(g.pos) <= cfg.entry_gate_dist:
					bad = true
					break
			if bad:
				continue
			var hs = escape_headings(p, cfg.entry_escape_len)
			if hs.size() < 2 or not _distinct_pair(hs, sep):
				continue
			out.append({"pos": p, "heads": hs, "threat": nearest_threat})
	return out


## Final reachability filter + ranking; picks from the top quarter with the entry stream.
static func choose_entry(w, cfg: WorldGenConfig, juvenile_r: float, r: RandomNumberGenerator) -> Dictionary:
	var cands = entry_candidates(w, cfg, juvenile_r)
	var boss_home: Vector2 = w.boss.home if w.boss else Vector2(-9999, -9999)
	var scored: Array = []
	var comps = water_components(boss_home, cfg.boss_home_radius)
	for c in cands:
		var reach = water_reach(c["pos"], comps)
		if reach.x < cfg.entry_min_water_reach or reach.y == 0.0:
			continue
		var refuge = 0.0
		for rr in TerrainQuery.reeds:
			refuge = maxf(refuge, 1.0 - minf(1.0, c["pos"].distance_to(rr.get_center()) / 200.0))
		c["score"] = c["heads"].size() * 1.0 + minf(c["threat"], 300.0) / 50.0 + refuge * 2.0
		scored.append(c)
	if scored.is_empty():
		return {}
	# stable order: score desc, then y, then x (seeded pick below breaks ties)
	scored.sort_custom(func(a, b):
		if a["score"] != b["score"]:
			return a["score"] > b["score"]
		if a["pos"].y != b["pos"].y:
			return a["pos"].y < b["pos"].y
		return a["pos"].x < b["pos"].x)
	var top = maxi(1, scored.size() / 4)
	var pick = scored[r.randi_range(0, top - 1)]
	# face along the most open escape heading closest to downstream travel
	var heads: Array = pick["heads"]
	var best_h = heads[0]
	var best_d = INF
	for h in heads:
		var d = absf(angle_difference(h, PI * 0.5))
		if d < best_d:
			best_d = d
			best_h = h
	pick["facing"] = best_h
	pick["count"] = scored.size()
	return pick
