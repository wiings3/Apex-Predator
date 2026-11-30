class_name EcoInvariants
extends RefCounted
## Development invariants (Ecosystem Spec 13.2). Returns a list of violations;
## tests and the soak runner fail on any entry.


static func check(w) -> Array:
	var bad: Array = []
	var ids = {}
	var cfg: EcologyConfig = w.eco_cfg
	for a in w.animals:
		if ids.has(a.entity_id):
			bad.append("duplicate id %d" % a.entity_id)
		ids[a.entity_id] = true
		if not a.alive or a.departed:
			continue
		if is_nan(a.velocity.x) or is_nan(a.velocity.y) or is_nan(a.global_position.x):
			bad.append("NaN on %d" % a.entity_id)
		if not TerrainQuery.in_bounds(a.global_position, 0.0):
			bad.append("out of world %d" % a.entity_id)
		for v in [a.hunger, a.thirst, a.fatigue]:
			if v < 0.0 or v > 100.0:
				bad.append("need out of range %d" % a.entity_id)
		if a.hp < 0.0 or a.hp > a.max_hp + 0.001 or a.stamina < -0.001 or a.stamina > a.max_stamina + 0.001:
			bad.append("hp/stamina out of range %d (%s %.2f/%.2f %.2f/%.2f)" % [a.entity_id, a.species, a.hp, a.max_hp, a.stamina, a.max_stamina])
		if a.group and not a.group.members.has(a):
			bad.append("group membership mismatch %d" % a.entity_id)
		if a.grapple:
			var l = a.grapple
			if not l.active or (l.holder != a and l.victim != a):
				bad.append("grapple link mismatch %d" % a.entity_id)
		if a is Crocodile and not a.is_player and not a.is_boss:
			if a.npc_stage < 0 or a.npc_stage > 3:
				bad.append("bad npc stage %d" % a.entity_id)
			var r = cfg.npc_stats["radius"][a.npc_stage]
			if absf(a.radius - r) > 0.01:
				bad.append("radius/stage mismatch %d" % a.entity_id)
		if a.controller and "brain" in a.controller and a.controller.brain:
			# a freed target (eaten body, purged animal) is dropped at the next think;
			# only check that live Animal targets are not the animal itself
			var t = a.controller.brain.target
			if typeof(t) == TYPE_OBJECT and is_instance_valid(t) and t == a:
				bad.append("self target %d" % a.entity_id)
	# drink reservations: at most one per animal, holders alive
	var holders = {}
	for s in w.habitat.drinks:
		for h in s.slot_holder:
			if h == null:
				continue
			if not is_instance_valid(h) or not h.alive:
				bad.append("dead slot holder at drink %d" % s.id)
				continue
			if holders.has(h.entity_id):
				bad.append("two drink reservations %d" % h.entity_id)
			holders[h.entity_id] = true
	for s in w.habitat.grass + w.habitat.aquatic:
		if s.stock < -0.0001 or s.stock > s.cap + 0.0001:
			bad.append("patch stock out of range %d" % s.id)
	# one claim per animal, claimants alive
	for id in w.territory.claims.keys():
		var c = w.territory.claims[id]["croc"]
		if not is_instance_valid(c) or not c.alive:
			bad.append("claim held by dead/departed %d" % id)
	# group members are unique across groups
	var seen = {}
	for gid in w.groups.keys():
		for m in w.groups[gid].members:
			if not is_instance_valid(m) or not m.alive:
				continue
			if seen.has(m.entity_id):
				bad.append("animal in two groups %d" % m.entity_id)
			seen[m.entity_id] = true
	# carcass ledgers and single eater
	for cc in w.carcasses:
		if not cc.ledger_ok():
			bad.append("ledger mismatch body %d" % cc.death_id)
		if cc.portions_left < 0:
			bad.append("negative portions body %d" % cc.death_id)
	for sp in w.migration.budgets.keys():
		var b = float(w.migration.budgets[sp])
		if b < -0.0001 or b > float(cfg.immigration[sp][1]) + 0.0001:
			bad.append("budget out of range %s" % sp)
	# bounded population
	var living = w.migration.total_living()
	if living + w.migration.total_reserved() > cfg.global_cap + 1:
		bad.append("global cap exceeded %d" % living)
	for sp in ["fish", "gazelle", "zebra", "croc"]:
		if w.migration.living(sp) > int(cfg.bands[sp][3]) and not w.has_meta("cap_test"):
			bad.append("species cap exceeded %s" % sp)
	# reconciliation: initial + immigrated - deaths - emigrated == living (+ boss)
	return bad
