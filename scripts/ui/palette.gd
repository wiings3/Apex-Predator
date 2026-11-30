class_name Palette
extends RefCounted
## The game's single fixed palette (retro visual pass). Every drawn pixel uses one
## of these. Keep in sync with tools/gen_art.py.

const BLACK := Color("#000000")   # background, land, negative space
const NAVY := Color("#1C3440")    # water texture marks
const BLUE := Color("#6FA0B4")    # water bank line, fish, stamina
const GREEN := Color("#8EA45B")   # player crocodile
const OLIVE := Color("#5E7A3E")   # rival/dominant crocodiles, reeds
const TAN := Color("#C09050")     # gazelle
const CREAM := Color("#E6E4D6")   # zebra, UI text
const MUTED := Color("#6E716B")   # secondary UI text, carcass tint
const RED := Color("#C65D4F")     # health / damage
const AMBER := Color("#E0B76D")   # warning, telegraph, XP


static func named(n: StringName) -> Color:
	match n:
		&"navy": return NAVY
		&"blue": return BLUE
		&"green": return GREEN
		&"olive": return OLIVE
		&"tan": return TAN
		&"cream": return CREAM
		&"muted": return MUTED
		&"red": return RED
		&"amber": return AMBER
	return CREAM
