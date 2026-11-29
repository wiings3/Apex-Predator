extends Node2D
## Unrotated per-animal feedback layer (spec 2.2): telegraph brackets, recovery
## outline, grapple link, NPC HP bar, feeding progress, tail marker, ripples.

const AMBER := Color("#E0B76D")
const MUTED := Color("#777C76")
const CREAM := Color("#E6E4D6")
const RED := Color("#C65D4F")
const RIPPLE := Color("#3d6a7c")


func _process(_d: float) -> void:
	queue_redraw()


func _brackets(r: float, col: Color) -> void:
	var s = int(ceil(r)) + 2
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var cx: int = sx * s
			var cy: int = sy * s
			draw_rect(Rect2(cx - (2 if sx > 0 else 0), cy, 3, 1), col)
			draw_rect(Rect2(cx, cy - (2 if sy > 0 else 0), 1, 3), col)


func _draw() -> void:
	var a = get_parent() as Animal
	if a == null or not a.alive:
		return
	var croc = a as Crocodile
	var half_len = 0.0
	if a.sprite and a.sprite.texture:
		half_len = (a.sprite.texture.get_width() / float(a.sprite.hframes) - 4.0) * 0.5
	if croc:
		# submerged ripple
		if a.submerged:
			var t = int(a.anim_time * 6.0) % 2
			draw_rect(Rect2(-half_len * 0.3 - 2, -a.radius - 2 - t, 4, 1), RIPPLE)
			draw_rect(Rect2(half_len * 0.2, a.radius + 1 + t, 4, 1), RIPPLE)
		# lunge wake (2-3 px)
		if croc.wake_time > 0.0 and a.terrain != TerrainQuery.LAND:
			var back = -a.facing_vec() * (half_len + 1.0)
			var side = a.facing_vec().orthogonal() * 2.0
			draw_rect(Rect2((back + side).round(), Vector2(1, 1)), CREAM)
			draw_rect(Rect2((back - side).round(), Vector2(1, 1)), CREAM)
			draw_rect(Rect2((back * 1.2).round(), Vector2(1, 1)), RIPPLE)
		# NPC telegraph (start of windup) / vulnerable recovery outline
		if not a.is_player:
			if croc.act == Crocodile.Act.LUNGE_TELEGRAPH or croc.act == Crocodile.Act.BITE_WINDUP:
				_brackets(half_len, AMBER)
			elif croc.is_attack_recovery():
				_brackets(half_len, MUTED)
			if croc.act == Crocodile.Act.GRAPPLE_VICTIM and croc.struggle_flash > 0.0:
				_brackets(a.radius, AMBER)
		# player tail chevron when surfaced
		if a.is_player and not a.submerged:
			var tail = -a.facing_vec() * (half_len + 1.0)
			var o = a.facing_vec().orthogonal()
			draw_rect(Rect2((tail + o).round(), Vector2(1, 1)), CREAM)
			draw_rect(Rect2((tail - o).round(), Vector2(1, 1)), CREAM)
		# grapple link
		if croc.is_holding() and croc.grapple:
			var v: Animal = croc.grapple.victim
			var p0 = a.snout_pos() - a.global_position
			var p1 = v.global_position - a.global_position
			draw_line(p0.round(), p1.round(), CREAM if croc.grapple.controlled else AMBER, 1.0)
			if croc.rolling:
				_brackets(a.radius + 2, CREAM)
		# feeding progress
		if croc.act == Crocodile.Act.FEEDING and croc.act_duration > 0.0:
			var w = 12
			var f = clampf(croc.feed_progress / croc.act_duration, 0.0, 1.0)
			draw_rect(Rect2(-w / 2, -a.radius - 7, w, 2), Color(0, 0, 0, 1))
			draw_rect(Rect2(-w / 2, -a.radius - 7, int(w * f), 2), AMBER)
	# zebra kick windup
	if a.species == &"zebra":
		var kicking = false
		if a.controller and a.controller.has_method("is_kicking") and a.controller.is_kicking():
			kicking = true
		if a.grapple and a.grapple.victim == a and a.grapple.kick_windup >= 0.0:
			kicking = true
		if kicking:
			_brackets(a.radius, AMBER)
	# held animal struggle cue
	if a.is_held() and not a.is_croc():
		var j = 1 if int(a.anim_time * 12.0) % 2 == 0 else -1
		draw_rect(Rect2(j * (a.radius + 1), -1, 1, 2), CREAM)
	# NPC HP bar: 3 s after player hit, or while player holds it; never the boss (HUD bar)
	if not a.is_player and not a.is_boss:
		var show = a.hp_bar_time > 0.0
		if a.is_held() and a.grapple.holder.is_player:
			show = true
		if show:
			var w2 = int(maxf(10.0, a.radius * 2.0 + 4.0))
			var y = -int(a.radius) - 5
			draw_rect(Rect2(-w2 / 2, y, w2, 2), Color(0.1, 0.1, 0.1, 1))
			draw_rect(Rect2(-w2 / 2, y, int(w2 * a.hp_frac()), 2), RED)
