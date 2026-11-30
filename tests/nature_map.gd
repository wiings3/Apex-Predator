extends SceneTree
## Dev tool: generate a Natural History world and write PNG maps of its display classes.
## godot --headless --script res://tests/nature_map.gd -- <out_dir> <seed> [days]

const COL := {0: "000000", 1: "555E36", 2: "6f7a46", 3: "91A95E", 4: "927849", 5: "b89a5e", 6: "92948A", 7: "41623B", 8: "91A95E", 9: "466D3A", 10: "65A5BC", 11: "365C73", 12: "7a6440", 13: "BA6858"}

func _init() -> void:
	var a = OS.get_cmdline_user_args()
	var out = a[0] if a.size() > 0 else "/tmp/nmap"
	var sd = a[1] if a.size() > 1 else "42"
	var days = int(a[2]) if a.size() > 2 else 0
	DirAccess.make_dir_recursive_absolute(out)
	var cfg = load("res://resources/nature/nature.tres")
	var t0 = Time.get_ticks_msec()
	var land = NatureLand.new(cfg, sd)
	land.generate()
	print("gen ms ", Time.get_ticks_msec() - t0, " ", land.gen_ms)
	print("lakes ", land.lakes.size(), " channels ", land.chan_tile.size(), " rivers ", land.rivers.filter(func(r): return r["name"] != "").map(func(r): return "%s(%d)" % [r["name"], r["length"]]))
	print("regions ", land.regions.size(), ": ", land.regions.map(func(r): return "%s[%d]" % [r["name"], r["n"]]))
	_dump(land, out + "/map_%s_d0.png" % sd)
	var t1 = Time.get_ticks_msec()
	var step = 15
	for d in range(1, days + 1):
		for k in cfg.ticks_per_day:
			land.step()
		for e in land.events:
			print("day %d: %s" % [land.day, e["text"]])
		land.events.clear()
		if d % step == 0:
			print("day %d y%d %s rain %.2f anom %.2f wet %d mean60 %.2f fires %d" % [land.day, land.year(), land.season_name(), land.rain_today, land.year_anom, land.wet_count(), land.mean_rain_ratio(), land.fires.size()])
			_dump(land, out + "/map_%s_d%03d.png" % [sd, d])
	if days > 0:
		print("ms per tick ", float(Time.get_ticks_msec() - t1) / (days * cfg.ticks_per_day))
	quit()

func _dump(land, path) -> void:
	var img = Image.create(land.W, land.H, false, Image.FORMAT_RGB8)
	for y in land.H:
		for x in land.W:
			var c = land.cls[y * land.W + x]
			img.set_pixel(x, y, Color(COL.get(c, "ff00ff")))
	img.resize(land.W * 3, land.H * 3, Image.INTERPOLATE_NEAREST)
	img.save_png(path)
