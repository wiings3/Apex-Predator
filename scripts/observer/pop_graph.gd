class_name PopGraph
extends Control
## Population history drawn from the simulation's own samples (no smoothing, no
## projection). Every species is a thin line in its role colour on black, scaled to
## its own peak so small and large populations are both readable; the focused species
## is drawn last in the light colour.

var cat: GlyphCatalog
var samples: Array = []                 # [{day, counts: PackedInt32Array}]
var focus: int = -1
var kinds := PackedInt32Array()


static func kind_color(k: int) -> String:
	match k:
		NatureSim.K.CARNIVORE:
			return "predator"
		NatureSim.K.SCAVENGER:
			return "rock"
		NatureSim.K.FISH, NatureSim.K.FILTER:
			return "aquatic"
		NatureSim.K.INSECTIVORE:
			return "croc"
	return "herbivore"


func _draw() -> void:
	var r = Rect2(Vector2.ZERO, size)
	draw_rect(r, Color.BLACK)
	if samples.size() < 2 or cat == null:
		return
	var n = samples.size()
	var S = (samples[0]["counts"] as PackedInt32Array).size()
	var order = []
	for si in S:
		if si != focus:
			order.append(si)
	if focus >= 0 and focus < S:
		order.append(focus)
	for si in order:
		var peak = 1
		for smp in samples:
			peak = maxi(peak, smp["counts"][si])
		var col = cat.pal("light") if si == focus else Color(cat.pal(kind_color(kinds[si] if si < kinds.size() else 0)), 0.45)
		var pts := PackedVector2Array()
		var t0 = float(samples[0]["day"])
		var span = maxf(1.0, float(samples[n - 1]["day"]) - t0)
		for k in n:
			var v = float(samples[k]["counts"][si]) / float(peak)
			# x is simulated time, so mixed-resolution samples keep a true time axis
			pts.append(Vector2((float(samples[k]["day"]) - t0) / span * (size.x - 1.0), (1.0 - v) * (size.y - 2.0) + 1.0))
		draw_polyline(pts, col, 2.0 if si == focus else 1.0)
	# year ticks along the bottom edge
	var dpy = 60
	var d0 = int(samples[0]["day"])
	var d1 = int(samples[n - 1]["day"])
	var y = int(ceil(float(d0) / dpy)) * dpy
	while y <= d1 and d1 > d0:
		var x = float(y - d0) / float(d1 - d0) * (size.x - 1.0)
		draw_line(Vector2(x, size.y - 4), Vector2(x, size.y), cat.pal("rock"))
		y += dpy
