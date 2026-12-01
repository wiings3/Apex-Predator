class_name NatureGenetics
extends RefCounted
## Compact diploid quantitative genetics for the Natural History simulation (spec
## "Stability and Genetics" section 5). Not a DNA simulator.
##
## Every animal carries two floating-point alleles at each of nine quantitative loci,
## one inherited from each parent. A locus expresses the mean of its two alleles,
## g = (a + b) / 2, as a multiplier around the species baseline (1.0 = species
## baseline; a 1.2 frog is not comparable with a 1.2 cheetah). Natural selection is not
## coded anywhere: it can only arise from differences in survival and actual offspring.
##
## Two recessive cosmetic loci (albinism, melanism) carry two binary alleles each; the
## variant shows only when both copies are recessive. They have no survival effect.
##
## Disease resistance is a planned tenth locus and is deliberately not stored: there is
## no pathogen model, and background juvenile mortality is not transmissible disease.

const LOCI := ["size", "speed", "drought", "fertility", "longevity", "aggression", "awareness", "camouflage", "metabolism"]
const LABEL := ["Size", "Speed", "Drought", "Fertility", "Longevity", "Aggression", "Awareness", "Camouflage", "Metabolism"]
const L := 9
const A := 18                      # alleles per animal
const SIZE := 0
const SPEED := 1
const DROUGHT := 2
const FERT := 3
const LONGEV := 4
const AGGR := 5
const AWARE := 6
const CAMO := 7
const METAB := 8

## cosmetic genotype bits: bit set = recessive allele
const ALB_1 := 1
const ALB_2 := 2
const MEL_1 := 4
const MEL_2 := 8
const COLOR_NORMAL := 0
const COLOR_ALBINO := 1
const COLOR_MELANIC := 2
const COLOR_WORD := ["Normal", "Albino", "Melanistic"]

var version: String = "v1"         # "v1" = all nine loci functional; "neutral" = inherited but not expressed
var mutation_on: bool = true       # tests may disable mutation (spec N21, 8.2)
var founder_mean: float = 1.0
var founder_sd: float = 0.06
var lo: float = 0.6
var hi: float = 1.5
var mut_p: float = 0.05
var mut_sd: float = 0.04
var cos_freq: float = 0.02
var cos_mut_p: float = 0.0001
var rng: RandomNumberGenerator     # dedicated genetics stream


func _init(p_rng: RandomNumberGenerator, cfg = null) -> void:
	rng = p_rng
	if cfg != null:
		if "genetics_version" in cfg:
			version = cfg.genetics_version
		if "gene_founder_sd" in cfg:
			founder_sd = cfg.gene_founder_sd
			mut_p = cfg.gene_mutation_p
			mut_sd = cfg.gene_mutation_sd
			lo = cfg.gene_min
			hi = cfg.gene_max
			cos_freq = cfg.color_allele_freq
			cos_mut_p = cfg.color_mutation_p


func expressed_on() -> bool:
	return version != "neutral"


## Founder / immigrant alleles: independent draws from N(1.0, 0.06) clamped to bounds.
func founder_alleles() -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(A)
	for i in A:
		a[i] = clampf(rng.randfn(founder_mean, founder_sd), lo, hi)
	return a


func founder_cosmetic() -> int:
	var c = 0
	for bit in [ALB_1, ALB_2, MEL_1, MEL_2]:
		if rng.randf() < cos_freq:
			c |= bit
	return c


## A legacy record with one scalar value per locus imports as two identical alleles
## (no invented variation). Loci the legacy record did not have are set to 1.0.
static func from_legacy(scalars: Array) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(A)
	for k in L:
		var v = float(scalars[k]) if k < scalars.size() else 1.0
		a[2 * k] = v
		a[2 * k + 1] = v
	return a


## One child: one allele per locus from each parent, chosen with equal probability,
## each inherited allele independently mutating with p = mut_p by N(0, mut_sd).
func inherit(ma: PackedFloat32Array, fa: PackedFloat32Array) -> PackedFloat32Array:
	var c := PackedFloat32Array()
	c.resize(A)
	for k in L:
		var from_m = ma[2 * k + (rng.randi() & 1)]
		var from_f = fa[2 * k + (rng.randi() & 1)]
		if mutation_on and rng.randf() < mut_p:
			from_m = clampf(from_m + rng.randfn(0.0, mut_sd), lo, hi)
		if mutation_on and rng.randf() < mut_p:
			from_f = clampf(from_f + rng.randfn(0.0, mut_sd), lo, hi)
		c[2 * k] = from_m
		c[2 * k + 1] = from_f
	return c


func inherit_cosmetic(mc: int, fc: int) -> int:
	var c = 0
	# albinism: allele 1 from the mother, allele 2 from the father
	var am = (mc & (ALB_1 if (rng.randi() & 1) == 0 else ALB_2)) != 0
	var af = (fc & (ALB_1 if (rng.randi() & 1) == 0 else ALB_2)) != 0
	var mm = (mc & (MEL_1 if (rng.randi() & 1) == 0 else MEL_2)) != 0
	var mf = (fc & (MEL_1 if (rng.randi() & 1) == 0 else MEL_2)) != 0
	if mutation_on:
		if rng.randf() < cos_mut_p:
			am = not am
		if rng.randf() < cos_mut_p:
			af = not af
		if rng.randf() < cos_mut_p:
			mm = not mm
		if rng.randf() < cos_mut_p:
			mf = not mf
	if am:
		c |= ALB_1
	if af:
		c |= ALB_2
	if mm:
		c |= MEL_1
	if mf:
		c |= MEL_2
	return c


static func color_of(c: int) -> int:
	if (c & ALB_1) != 0 and (c & ALB_2) != 0:
		return COLOR_ALBINO                  # albinism takes display priority
	if (c & MEL_1) != 0 and (c & MEL_2) != 0:
		return COLOR_MELANIC
	return COLOR_NORMAL


static func carrier_text(c: int) -> String:
	var parts = []
	var alb = int((c & ALB_1) != 0) + int((c & ALB_2) != 0)
	var mel = int((c & MEL_1) != 0) + int((c & MEL_2) != 0)
	parts.append("albinism %s" % ["--", "carrier", "expressed"][alb])
	parts.append("melanism %s" % ["--", "carrier", "expressed"][mel])
	return ", ".join(parts)


## Genotypic value of locus k (mean of the two alleles), whether or not it is expressed.
static func genotype(a: PackedFloat32Array, off: int, k: int) -> float:
	return (a[off + 2 * k] + a[off + 2 * k + 1]) * 0.5


## Expressed multipliers for the nine loci (all 1.0 in the neutral configuration).
func phenotype(a: PackedFloat32Array, off: int = 0) -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(L)
	for k in L:
		p[k] = genotype(a, off, k) if expressed_on() else 1.0
	return p
