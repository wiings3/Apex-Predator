# Natural History genetics (v1)

Implementation of section 5 of the "Stability and Genetics" spec v1.0. Values are
provisional defaults from the spec; they live in `NatureConfig` (group *Genetics*).

## Representation

* Nine quantitative loci, two float alleles each: `size, speed, drought, fertility,
  longevity, aggression, awareness, camouflage, metabolism` (`NatureGenetics.LOCI`).
* Stored permanently per recorded animal in `NatureSim.r_al` (18 floats per id,
  packed) and copied into slot phenotype multipliers `a_ph` (9 per slot) once at
  spawn. Nothing recomputes them per query.
* Expression: `g = (a + b) / 2`, `d = g - 1`. 1.00 is the species baseline.
* Two recessive cosmetic loci (albinism, melanism), 4 bits in `r_cos`.
* Disease resistance is **not** implemented (spec: reserved). The background juvenile
  hazard labelled "disease" in death records is the same Gompertz background
  mortality as before; there is no pathogen model.
* `SCHEMA_VERSION = 2`. `NatureGenetics.from_legacy(scalars)` imports an old
  single-scalar record by setting both alleles to that scalar (no invented variation).

## Founders, immigrants, inheritance

* Founders and immigrants: each allele `N(1.0, 0.06)` clamped to `[0.6, 1.5]`, drawn
  from the `founder_genetics` stream. Cosmetic alleles recessive with frequency 0.02.
  Parents are unknown (never generated); known generation 0.
* Inheritance happens **at conception** (`_conceive`): the litter size is drawn then,
  and each fetus gets one allele per locus from each parent (equal probability), each
  allele mutating with p 0.05 by `N(0, 0.04)`, clamped. Cosmetic alleles toggle with
  p 0.0001. Draws use the dedicated `genetics` stream. Fetuses are held in
  `preg_store` (mother id -> father, n, alleles, cosmetic) until birth, so a birth that
  is blocked, a miscarriage or a UI inspection never re-rolls genotypes.
* Blocked births (live cap) create no record; the unborn genotype is discarded.

## Expressed effects (applied once, where the existing computation was)

| Locus | Effect | Cost / constraint |
|---|---|---|
| Size | adult mass x g (existing growth curve) | baseline energy x g^0.75 |
| Speed | locomotion and sprint x g | flee / active pursuit energy x g^1.3 |
| Drought | hydration loss x 1/g (drinkers only; fish, frogs etc. unaffected) | baseline energy x (1 + 0.12 d), drinkers only |
| Fertility | the existing 0.3 chance at each eligible mating evaluation x g (cap 1) | pregnancy demand 1 + 0.3 g (= old 1.3 at g 1); nursing drain x g; litter size unchanged |
| Longevity | ageing hazard `h(age/g)/g` | maturity age x (1 + 0.5 d) |
| Aggression | hunt-start energy threshold and accepted prey-size ratio x (1 + 0.5 d) | riskier hunts; no damage bonus, no habitat override |
| Awareness | hunt / threat / scavenge detection radius x (1 + 0.5 d) | baseline energy x (1 + 0.08 d) |
| Camouflage | visual detectability in cover (trees >= 0.35, reeds, jungle, woodland, deep water) x (1 - 0.5 d) | in the open x (1 + 0.25 d) |
| Metabolism | baseline energy expenditure x 1/g | sprint x (1 - 0.25 d) (combined once with speed) |

The legacy drought formula (pre-change) increased water loss with the gene; it is
replaced by the spec form above.

`genetics_version = "neutral"` keeps inheritance, mutation and records identical but
expresses every locus as 1.0 (control configuration for comparisons).

## Rare colours

Albino or melanistic only when both copies at that locus are recessive; albinism
wins display priority. Rendered from the fixed palette (albino: `light`; melanistic:
the darker neighbour of the role colour). No survival effect. First occurrence per
species and colour enters the chronicle once (`first_variant`); later ones are
ordinary `variant` events.

## Telemetry

`annual.jsonl` per species: genotype mean / variance / p10 / p50 / p90 / n for every
locus, allele variance, adult means, breeder vs offspring means, colour counts.
These describe change; they do not by themselves show selection (drift, immigration
and demography also move means).
