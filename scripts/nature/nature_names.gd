class_name NatureNames
extends RefCounted
## Seeded place names for regions, rivers and lakes. Pure function of the RNG it is
## given, so a seed always produces the same names.

const A := ["ka", "ma", "nu", "lo", "se", "ta", "ri", "mbo", "zu", "wa", "ke", "ndi", "o", "a", "ru", "sha", "go", "ya", "be", "tu", "mi", "la", "ko", "nga", "si", "da", "fu", "e", "ba", "chi"]
const B := ["ra", "li", "na", "si", "mba", "ku", "lo", "ve", "tsi", "ro", "ne", "ka", "wi", "do", "ma", "ri", "ta", "zi", "go", "le"]
const END := ["", "", "", "n", "i", "a", "o", "ni", "ra", "ve"]


static func word(r: RandomNumberGenerator) -> String:
	var n = r.randi_range(2, 3)
	var s = A[r.randi() % A.size()]
	for i in n - 1:
		s += B[r.randi() % B.size()]
	s += END[r.randi() % END.size()]
	return s.capitalize()


static func unique(r: RandomNumberGenerator, used: Dictionary) -> String:
	for k in 40:
		var w = word(r)
		if not used.has(w):
			used[w] = true
			return w
	var w2 = word(r) + str(used.size())
	used[w2] = true
	return w2
