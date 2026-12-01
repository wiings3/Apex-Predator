# Natural History: stability, genetics and lineage — handoff report

Spec: "Natural History Stability and Genetics" v1.0 (2026-12-01).
Branch `claude/project-thread-u86u32`, based on PR #6 (`claude/project-thread-kazld1`, tip `a72642d`).
Every number in this report comes from a run that was actually executed in the cloud
container (Linux, 4-core Intel Xeon 2.1 GHz, Godot 4.5.1 headless). Nothing was run on
Windows and nobody has playtested this build yet.

## 0. Summary

* **Built:** research runner and telemetry (A), closed/open edges with finite edge
  reservoirs (B), diploid genetics with nine working traits and inherited rare colours
  (C), and lineages in the existing inspector (D). Every milestone is committed and pushed.
* **Ecology fixes, each with evidence:** F1 mate search, F2 diet access, F3 meat carries
  water, plus the legacy drought-gene inversion. The acceptance suite also found and
  fixed four defects (§4).
* **Tests actually run:** acceptance suite 53 of 53 checks pass (first full run 51/53;
  both failures fixed and re-run). Existing suites: Natural History 35/35, observer
  71/71, original river game `run_tests` 138/138.
* **Research actually run:** 35 multi-year worlds (§5: 25 ten-year closed, 5 open, 2 held-out, 3 eight-year drought), a drought
  experiment with same-seed controls, and a selection fixture (18 runs).
* **Biggest open problem:** large predators still cannot persist. Leopards, wild dogs
  and herons are absent at year 10 in every closed world. Lions are absent or down to
  1–3 animals in most worlds. Meanwhile ostrich, ibex, warthog and fish grow until the
  technical 4,000-animal cap blocks births in most runs (§6). Rebalancing the food web
  was outside this milestone, and I did not want to tune it blind.

## 5. Results

All runs: 10 simulated years (24,000 ticks) unless stated; seeds 7, 42, 137, 31415,
82731; held-out seeds 271828 and 65537 were never used while changing anything.
"Absent at year 10" counts species × seeds with no living animal on the map.
Capacity-censored means the 4,000 live cap blocked at least one birth.

| configuration | runs | invariant failures | capacity-censored | absent at y10 (of 145) | absent in every seed |
|---|---:|---:|---:|---:|---|
| legacy rules, closed (`closed_pre`) | 5 | 0 | 3 | 38 | cheetah, frog, heron, monitor, wild dog |
| + F1/F2 (`closed_f12`) | 5 | 0 | 4 | 35 | cheetah, frog, heron, monitor, wild dog |
| + genetics v1 + F3 (`v1_closed`) | 5 | 0 | 3 | 32 | heron, leopard, wild dog |
| + F3, genetics neutral (`neutral_closed`) | 5 | 1* | 4 | 31 | cheetah, heron, leopard, wild dog |
| + genetics v1 + F3, open edges (`v1_open`) | 5 | 1* | 4 | 23 | cheetah, leopard, wild dog |
| held-out seeds, v1 closed | 2 | 0 | 1 | 12 of 58 | heron, leopard, monitor, wild dog |
| drought experiment (8 y) | 3 | 0 | – | – | – |

\* Both are the same check on day 535: one land animal or bird resting in deep water,
after a river rose under it. After these runs, animals in that situation now decide
again in the same tick instead of waiting for their next decision. With that change the
acceptance suite passes in `--quick` mode (53/53, 284 s); the 10-year runs predate it.

Per-species tables (end population by seed, births per female-year, deaths by cause,
diet shares, kills) are in `docs/research/*/aggregate.md` and
`docs/research/tierB/*/aggregate.md`; every run's own summary is next to them.

**What changed with F1–F3** (closed worlds, year-10 population by seed):
turtles 1–4 → 47–82 (F2); frogs absent in all 5 → present in 2 of 5 (v1) or 4 of 5
(neutral); fish eagles and catfish no longer go extinct; flamingos roughly doubled.
Lions were absent in 3 of 5 worlds in every closed configuration with genetics on
(1, 0, 0, 3, 0 at year 10). Neutral genetics kept more lions (12, 1, 4, 11, 0), but that is
one 5-seed comparison and not a demonstrated effect. Cheetahs, leopards and wild dogs
are still essentially gone. F3 cut thirst deaths among predators, but starvation
still dominates (§6).

**Open edges:** 2–8 recolonisation events per world after species left the map
(13 in total: herons 6, wild dogs 4, leopards 2, hyenas 1), always through an actual
admission that was debited from a reservoir. The disappearance events stay in the chronicle.
Reservoir accounting reconciled at every check. Open worlds had the fewest
year-10 absences (23 of 145), but immigrants do not rescue predators in the long run:
cheetahs, leopards and wild dogs are still gone at year 10.

**Genetics, v1 versus neutral** (`docs/research/tierB/trait_shift_v1_vs_neutral.md`):
in v1 worlds, fish got smaller and more metabolically efficient in all five seeds
(size −0.057 to −0.079, metabolism +0.044 to +0.115 over 10 years; founder SD is
0.06). In neutral worlds, where the same alleles are inherited but not expressed, fish
moved −0.002 to +0.019 and −0.008 to +0.015 with no consistent sign. Fish breed fast
and starvation caused about 43% of their deaths, so this matches selection for lower
energy cost. It is still a 5-seed observation, not a proof of cause. Other species
show shifts of a few thousandths, within what the neutral runs also show.

**Drought experiment (8.1)** (`docs/research/tierB/drought_all/compare_*.md`). This is
a test fixture: rainfall × 0.25 everywhere from day 61 to day 180 (years 2–3), then
normal weather. The control is the same seed and build with no change. Year 1 is
identical in both. The cut reached the hydrology: 60-day rain ratio 0.41–0.49 vs
0.97–1.22 in year 3, wet tiles 3,934–6,126 vs 11,712–11,989, soil moisture about
0.25 vs 0.56–0.62. Consequences:

* Fish starvation rose in two seeds (1,247 vs 833; 1,178 vs 656 deaths in years 2–3)
  and fish births roughly halved. Stranding deaths 6–10 vs 0–2.
* Zebra and wildebeest starvation and thirst deaths rose sharply (wildebeest 47–72 vs
  0–9 starvation), and zebra births collapsed (1–8 vs 20–31).
* Crocodile diet shifted to fish carcasses in year 2 (35–41% of energy, up from 13–15%).
* **Recovery differed by seed.** Seed 137: fish recovered and ended above the
  control (1,797 vs 1,578). Seeds 7 and 42: fish never recovered once the rain returned
  (0 and 2 vs 934 and 1,475 at year 8), and wildebeest stayed at 2–20 vs 68–81. No
  herbivore boom followed in any seed.

**Selection fixture (8.2)** (`docs/research/selection/`): 120 gazelles with drought
genotype 0.85 or 1.15 (60 each, matched sex, age and place), no other animals, 4
years. Founders alive at the end (0.85 / 1.15):

| seed | control, no mutation | drought, no mutation | drought, mutation on |
|---|---|---|---|
| 42 | 37 / 33 | 27 / 39 | 25 / 39 |
| 7 | 40 / 41 | 28 / 35 | 36 / 36 |
| 137 | 32 / 34 | 27 / 32 | 22 / 28 |

Under drought the low-tolerance band lost more animals to starvation (15, 15, 15, 18, 2, 2 starvation deaths in the six drought runs vs
6, 4, 0, 0, 0, 0 for the high-tolerance band) because more of their time went to finding
water. Controls showed no consistent difference. Offspring counts per band did not
differ consistently (e.g. 191 vs 202, 202 vs 220, 180 vs 179). So the drought locus
changes survival under real stress; a reproductive advantage within 4 years was
not shown.

**Lineages from real runs:** seed 42 after 3 years. Fish #1154 (a founder) has
594 recorded descendants: 413 on the map and 181 deceased, deepest descent 4, in 2 regions
(`docs/research/screens/lineage_05_lineage.png`). The family page lists its 43 offspring
with both parents (`lineage_04_family.png`). A melanistic ibex #571 is drawn in the
palette's darker brown, and its genotype shows "melanism expressed"
(`lineage_09_rare_colour.png`).

**Performance** (`tests/nature_bench.gd`, idle machine, 120 days, same seed, PR #6 vs
this branch):

| seed | build | median tick | p95 tick | ticks/s | median live | memory per 10k new records* |
|---|---|---:|---:|---:|---:|---:|
| 42 | PR #6 | 11.08 ms | 18.94 ms | 81.9 | 1,934 | 61.8 MB |
| 42 | this branch | 12.65 ms | 21.47 ms | 73.3 | 2,023 | 56.8 MB |
| 7 | PR #6 | 11.09 ms | 19.22 ms | 83.2 | 1,788 | 76.0 MB |
| 7 | this branch | 12.38 ms | 20.53 ms | 76.0 | 1,808 | 73.6 MB |

Median tick +11.6% to +14% and p95 +7% to +13%, inside the 20% investigation threshold.
\* "Memory per 10k records" is total static memory growth divided by new records. It
includes event history, carcasses and other growth, so it is an upper bound on what the
records themselves cost. Genotypes add 76 bytes per record (18 floats + 1 byte).
Observer frame time with the 2,000-entity render fixture (llvmpipe software renderer,
1920×1080): 1x 60.3 ms vs 68.3 ms on PR #6, 4x 37.8 vs 34.0 ms. Those differences are
within run-to-run noise for a software renderer.

## 6. Ecological findings and open issues

1. **Predators cannot persist.** Big cats and wild dogs starve even with prey in
   range. In the probe, hungry lions had eligible prey within detection range 96% of
   the time, yet lions started only 317 hunts in 10 years (seed 82731, 18 founders, about
   1.6 per lion per year while they lived). Hunt start rules, pack-follower behaviour and carcass
   fixation (39 of 91 hungry lions were heading to a carcass) are the next things to
   investigate. I have not changed them without measurements.
2. **The live cap shapes most runs.** 12 of the 17 ten-year Tier B worlds hit the 4,000 cap.
   Ostriches (2.4–2.6 births per female-year, the highest of any land animal), ibex,
   warthogs and fish fill it, and then the cap blocks births. Results after the cap is
   reached are censored (marked in every run summary).
3. **Herons and monitor lizards** starve (84% and 71% of deaths) in every
   configuration.
4. **Aquatic recovery after drought depends on the world.** In 2 of 3 seeds, fish did
   not recover within 5 wet years.
5. **Not done / not claimed:** Tier C (50/100-year) and Tier D (500-year) runs were not
   executed because a 10-year world takes 25–120 minutes here, depending on load.
   Commands: `--years=50` / `--years=100` / `--years=500` with the same runner. The
   "depleted food and habitat recovery" fixture from 8.3 was not built; the other 8.3
   cases are covered by N12 and N14–N18. No Windows export, no human playtest.
6. The background juvenile mortality recorded as "disease" is unchanged and has no
   pathogen model. Disease resistance is not implemented (spec: reserved).

## 7. Acceptance tests (actually executed)

`tests/nature_stability_tests.gd`, full run 711 s, 53 checks, first run 51 passed. The
two failures were N34 (an immigrant placed just outside the map, fixed in 4ed85b7)
and N32 (a fixture bug). Both were fixed and those checks re-run: 7 of 7 pass. Evidence
printed by each check (excerpts):

* N01: digests equal at days 1/15/60 (`99cd838a8c26939d` both at 2,400 ticks); the
  same intervention schedule gives identical results, and the control differs.
* N02: 1,200 ticks with panning, overlays, inspector, lineage queries and bookmarks:
  digest identical to headless. N03: speeds 1 and 3 equal headless after 300 ticks.
* N04/N19/N34: 240 days open and closed, seed 31415: 0 census failures, reservoirs
  reconcile (144 arrivals, 17 departures), no NaN/off-map/negative vegetation.
* N05–N11: one death from three lethal hits; two consumers cannot take more than 0.0100
  of 0.0100 grass; a stranded fish moves ≤ 0.60 tiles per tick; prey in water and
  birds in flight are unreachable; rich vs depleted grass gives 0.724 vs 0.545 energy; 40
  ticks = 1 day; no conception for low energy, poor health, an immature or kin male,
  or an immature or pregnant female (78 conceptions in 300 trials for a valid pair).
* N12–N18: closed extinction is final over 90 days; the map edge never lets animals
  exit in closed worlds; admission debits the source exactly; empty or unsuitable edges admit
  nobody in 400 days; the cap refuses admission and birth without phantom records;
  emigrants keep their records and are not dead; recolonisation keeps the disappearance.
* N20–N27: 216,000 alleles in bounds; inheritance exact with mutation off; neutral
  drift ≤ 0.0141 against a tolerance of 0.016 (N = 2,000, 20 generations); every locus
  effect matches its formula exactly (e.g. flight energy 1.2675 = 1.2^1.3); albino
  0.247 and melanistic 0.189 from carrier crosses (expected 0.250 and 0.188); birth
  records are reciprocal.
* N28–N31: a shared descendant counted once; budgeted counting matches; slot reuse
  harmless; archive inspector correct; UI bookmark / rename / remove / family /
  lineage / follow descendant leave the digest unchanged; a 120-child family pages 50
  at a time.
* N32: a 6-year history keeps 5-day samples for 5 years, plus seasonal, annual,
  extrema and extinction day. N33: regional rain × 0.25 lowers moisture (0.690 vs 0.835).
  N35: §5 performance. N36: pages fit all five window sizes; 0 missing glyphs.

## 8. Please review (spec 10.2)

Automated tests are not the acceptance criterion. Tyler: please pick a seed, follow an
animal, bookmark its lineage, run several generations at speed, and look into one
real decline (the chronicle's *major* and *climate* filters help). Can you tell why a
species declined, tell extinction from migration (open edges), follow real
parent/offspring links, and notice inherited variation? Is the world worth coming back
to? I'd like your answers before the predator and food-web rebalance.


## 1. Commits

| commit | milestone | content |
|---|---|---|
| 3ee7cfb, e5a0929 | A | research telemetry (write-only counters) and headless runner |
| fae6f9d | B part 1 | closed / open / legacy_baseline boundary modes, edge reservoirs |
| 138ab16 | B part 2 | F1 mate search, F2 diet access, baseline research record |
| d0671df | C | diploid genetics, nine loci, rare colours, multi-resolution history |
| bc7bff5 | D | lineage counting, bookmarks, family / trait / lineage pages, chronicle filters |
| be37c9c | E | acceptance suite N01–N36, F3 meat carries water, three defects found by the suite |
| b13a894 | E | edge choice in the menu, benchmark and lineage capture scripts |
| 4ed85b7 | E | immigrant placement fix (found by N34), follow living descendant offer, selection fixture |
| (this) | E | water-rise re-decision, research results, this report |

## 2. How to use it

* **Launch:** main menu → *Edges: Closed* (click to toggle *Open*) → *Observe World*.
  Command line: `godot --path . -- --observer --seed=42 --boundary=open`.
  The edge mode is fixed when the world is generated and shown in the population panel.
* **Lineages:** select an animal → page links `RECORD TRAITS FAMILY LINEAGE` and
  `[BOOKMARK]` / `[RENAME]` / `[UNMARK]` at the top of the inspector. `[POPULATIONS]`
  opens the side panel with `POPULATIONS / LINEAGES / CHRONICLE`; the chronicle has
  filters (all, major, the focused species, lineage, variant, climate).
  Traits: `show genotype` reveals alleles and colour carrier status.
  Family: 50 children per page, `[NEXT GENERATION]` expands grandchildren.
  Lineage: counts, regions, oldest / largest, trait vs species with sample sizes,
  birth cohorts, and links to follow a living descendant (never automatic).
* **Research runs:** `godot --headless --script res://tests/nature_research.gd -- --seed=42 --years=10 --boundary=closed --genetics=v1 --out=DIR [--interventions=file.json]`;
  `python3 tools/research/aggregate.py DIR/7 DIR/42 ... --md out.md`.
* **Acceptance suite:** `godot --headless --script res://tests/nature_stability_tests.gd [-- --only=N05,N06] [-- --quick]`.
* **Benchmark:** `godot --headless --script res://tests/nature_bench.gd -- <seed> <days>`.
* **Selection fixture (8.2):** `godot --headless --script res://tests/nature_selection_fixture.gd -- <seed> <drought 0|1> <mutation 0|1> <years> <out.json>`.
* **Screenshots:** `xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 --script res://tests/lineage_capture.gd -- <out_dir> [seed] [days]`.

## 3. Configuration and schema

New `NatureConfig` groups (defaults from the spec):

* *Genetics*: `genetics_version` v1 / neutral, founder SD 0.06, mutation p 0.05 SD 0.04,
  bounds 0.6–1.5, colour allele frequency 0.02, colour mutation 0.0001.
* *Boundary*: `boundary_mode` closed (default) / open / legacy_baseline (dev only),
  open entry p 0.02, recruitment 0.10 per season, mortality 0.03 per season,
  reservoir K = 2 × initial, reservoir seed = 0.5 × founders split over eligible edges.
* Constant `MEAT_WATER_DAYS = 2.0` (F3).

Schema version 2. Per recorded animal (packed arrays, no objects): species, sex,
mother, father, generation, birth, death, cause, killer, founder flag (1 founder,
2 immigrant), birth region, exit day, death/exit position, age at death/exit, observed
peak mass, 18 alleles, colour bits. Parent → children adjacency in `kids`.

RNG streams (all seeded from the world seed): behaviour, life (demography), boundary,
genetics (inheritance at conception), founder_genetics (founders and immigrants).
The digest covers land, animals, records, genotypes, pregnancies, reservoirs and the
state of every stream.

Genetics details: [docs/NATURE_GENETICS.md](../NATURE_GENETICS.md).

## 4. Ecology changes and their reasons

Process followed: measure the unmodified build (5 seeds × 10 years), find the largest
structural defect with telemetry, change one family of mechanics, re-measure.

* **F1 mate search** (138ab16). Baseline: females searched only ~4–5 tiles, never
  approached a male; e.g. crocodiles logged 16,827 "no partner" evaluations against 67
  conceptions. Now a receptive female detects males within clamp(sense × 2.5, 10, 30)
  tiles and travels to the nearest one. Effect (closed worlds, 5 seeds, 10 years):
  turtles 1–4 → 53–175 at year 10, catfish and gazelle no longer go extinct.
* **F2 diet access** (138ab16). Turtles starved on banks (74% starvation) because land
  grazing logic held them out of water; herons could not strike fish at the edge of
  deep water. Turtles now feed in water; herons strike from shallows into deep edges.
* **Drought gene formula** (d0671df). The legacy formula *increased* water loss with
  higher drought tolerance. Replaced by the spec form (loss × 1/g).
* **F3 meat carries water** (be37c9c). After F1/F2, lions, leopards, cheetahs and wild
  dogs still died out. A probe (`tests/nature_predator_probe.gd`, seed 82731, 120 days)
  showed hungry lions had eligible prey within detection range in 91 of 95 samples, so
  prey was available; 43 of those 95 were also below the drinking threshold, and over
  10 years thirst caused 37% of lion deaths. Grazers already gained water from green
  forage; carnivores gained none from meat. Now a full meal covers about two days of the
  eater's water need.
* **Fixes found by the acceptance suite** (be37c9c, 4ed85b7): immigrants could be
  placed just outside the map (int() truncation at the edge); stranded fish moved up to 2.8
  tiles in a single tick (now ≤ 0.6 tiles per decision); hyenas and jackals could catch
  a heron or flamingo in flight over dry ground (birds in flight are now unreachable for
  non-flyers); a birth blocked by the live cap left its unborn genotypes behind as a
  "pending pregnancy".
* **Land animals in lakes** (found in play review, 2026-12-01). Shallow water was
  passable everywhere for land animals, so lions and others waded across the middle of
  wide shallow lakes. Now a land animal wades only within 2 tiles of dry ground, or makes
  a short crossing that ends on dry ground within 4 tiles ahead; one that finds itself
  further out heads for the nearest dry ground. Measured with `tests/nature_water_probe.gd`
  (60 days, land animal-days 3+ tiles from dry ground): seed 6, 51 → 24; seed 16,
  308 → 20. The remainder are short river crossings. Wading birds, fish, crocodiles,
  hippos and turtles are unchanged. The 10-year research runs above predate this change.
* **Predator die-off: shallow-water refuge and mate finding** (2026-12-01, Tyler's
  request "why do predators die off with prey all over the map?").
  - Ruled out by measurement: hunt success (25–45% of hunts kill), prey in sight (hungry
    lions had eligible prey within sight in ~85% of samples), carcass preference, hunt
    threshold and a wider prey-cue search (3-year and 10-year paired runs, no consistent gain).
  - Controlled arena (`tests/nature_hunt_arena.gd`: one predator group on savanna with
    prey, no other animals, 40 days, seed 42). Under the old rule (land hunters may not
    enter any water) 3 of 4 groups starved: cheetah + 8 gazelle (1 kill / 11 rushes,
    dead by day 30), 4 lions + 20 ostrich (3 starved), 6 wild dogs + 30 gazelle (5
    starved); leopard + 10 gazelle fell to 20% energy. "Unreachable" (prey stepped into
    shallows) was the main abandonment reason. With hunters allowed into shallows by
    the shore all four groups stayed healthy (4, 4, 11 and 26 kills).
  - Change 1 (approved by Tyler, 2026-12-01; changes spec rule 110 / N08): land hunters
    may follow prey into shallow water within 2 tiles of dry ground; deep water and the
    middle of lakes remain a refuge. N08 now checks deep water is unreachable and
    shallows by the shore are reachable.
  - Change 2: founders of solitary species alternate sex (a coin flip per founder had
    produced, e.g., 6 female cheetahs and no male at half density).
  - Change 3: adult males in condition approach an unrelated receptive female they can
    sense (up to 2x her detection range, max 60 tiles) when none is in her range; male
    land carnivores with no female in reach range on a steady heading. Only females decide
    to mate. Evidence: with shallows fixed, lions, cheetahs and hyenas recorded hundreds of
    "no partner" evaluations per year with almost no conceptions; in seed 82731 females
    often had no adult male within 30 tiles but an unrelated one within 90.
  - Result, 10 years, closed, 4 seeds (42 / 82731 / 137 / 7), lions at year 10: before
    4 / 3 / 3 / 5, after 16 / 0 / 18 / 2. Hyenas before 15 / 0 / 3 / 13, after
    0 / 2 / 0 / 5. Leopards, cheetahs and wild dogs still die out in all four.
  - Open: predators now hunt effectively and, at the current founder numbers, overshoot:
    gazelle fell to 14 (82731) and 18 (seed 7) by year 2–3 and predators then starved.
    A test with predator founders halved (not adopted; it is a starting-number change
    for Tyler to decide) kept zebra and gazelle stable and lions at 16 / 2 / 2 / 0 and
    hyenas 62 / 36 / 2 / 2 at year 10. Raw runs were outside the repository.

No population floors, rescue rules or targeted spawns were added. Closed worlds never
receive animals; open worlds receive only debited reservoir animals.
