# Species Instincts and Food Web: handoff report

Branch `species-web` (based on `procedural-worlds`). Implements the Species Instincts and Food Web spec in the order of section 11: shared rules first, then each species with its own scenario tests before the next.

**The new species do not appear in normal runs yet.** The default roster is still `baseline`. Every new stat, XP and need-rate value below is a proposal, as the Experience addendum requires. They run only when `WorldGenConfig.roster` is set to `expanded` or to a list such as `heron,bigfish`. Turning them on for standard runs needs your approval.

## What was built

The species share one brain framework (`scripts/species/wild_ai.gd`). Each species has its own AI file that defines its way of living.

| Species | Lifestyle as implemented |
|---|---|
| Heron | Picks a free shallow stand near fish it has actually seen, waits 2 to 6 s, then makes one committed strike that can miss. Flies between fishing sites and takes off to escape crocs. Never strikes from the air. |
| Predatory fish | Patrols deeper water near schools it has seen. Approaches from the deep side, then makes a short burst chase (4 s budget, 1.35x speed paid in stamina). Gives up when prey reaches the bank shallows. Avoids larger crocs. Schools scatter from it using the existing alarm logic. |
| Vulture | Soars on a search path that favours the river banks. Sees carcasses only within 96 px while flying. Circles 2 to 4 s at a 14 to 22 px radius as real movement, then lands at a validated safe point and eats portions. Abandons guarded or vanished carcasses. Other vultures and hyenas can follow a circling bird they actually see. |
| Hyena | Clan scavenger and hunter. Hunts gazelles alone and zebras only with real clan support. Re-assesses the hunt if support leaves. A grounded heron is at most a close opportunistic target. Won't challenge a lion alone, but a supported clan contests with a display and then bites. Bites back when held. |
| Lion | Rests a lot. Stalks slowly, favours weak or isolated prey, and makes one short committed chase. Breaks off when outrun. Defends its kill from scavengers. Never follows prey into deep water. |
| Hippo | Rests in a water refuge and grazes on land when hungry. Shows a 0.6 s display at 24 px. Charges and bites only if the intruder stays, comes within 10 px, or attacked first. Stops when the intruder leaves the 40 px zone or the 1 s charge budget runs out. Never hunts. Crocs see it and move away voluntarily. |
| Insects | 12 finite patches on the shore that regrow. Shown as a few drifting 1 px specks whose count follows the real stock. |
| Frog | Sits still and moves in short hops. Eats insects from the real stock. Dives away from shore hunters, but hops up the bank to escape fish. Hides, then resumes. |
| Turtle | Basks and forages. Retracts into its shell when threatened, which gives damage reduction only while shelled. Emerges 2 s after the threat is gone. Under prolonged danger it heads for nearby water. |
| Warthog | Family forager that grazes, eats insects and drinks. Flees predators. Uses a tusk strike only when cornered or caught. |
| Monitor lizard | Forages insects on the shore. Hunts frogs with a pause-and-watch approach and a short strike. Flees larger predators, toward water when it is close. |

Shared rules:
- Every species has a capability profile covering terrain, flight and escapes.
- A 196-pair relationship catalog (`resources/balance/relationships.tres`) defines who relates to whom. A missing pair is a validation error, never implied prey.
- Hard hunt gates run before any scoring, so hunger never overrides an impossible target.
- A failed hunt sets a cooldown and leaves a negative memory.
- Movement is terrain-legal, and land animals stay on the bank they can actually reach.

The existing animals were retrofitted to use the catalog:
- Crocs no longer chase prey more than 24 px inland.
- Crocs respect failure cooldowns.
- Crocs yield to hippos.

The art follows the 1-bit direction: white silhouettes tinted from the existing 10-colour palette (sprite sheet attached separately).

## Results

**Scenario tests.** `tests/species_tests.gd` has 123 checks covering S01 to S25, S27 and S31 plus species-specific cases. All pass.

**Existing suites.** All pass on the final build:
- run_tests: 138 checks.
- eco_tests: 88 checks.
- lunge_tests: 6 checks.
- presentation_tests: 56 checks.
- world static: 12 checks.

**S28, warmup equivalence with the expanded roster.** Real-time stepping and accelerated warmup produce identical digests on seeds 1001, 42 and 2026.

This test caught one real bug, which is fixed. Two vulture and feeding decisions depended on when the engine freed a carcass node. Carcass liveness now comes from the ledger instead (`SpeciesKit.cc_live`).

**S32, observer A/B trials.** Setup: 5 seeds (42, 2026, 31337, 5150, 777), the real 300 s warmup, then 10 observed minutes with no player.

| Roster | Events/min | Distinct outcome pairs | Food-web links without crocs | Active animals near any point | Kills / 10 min | Starvation deaths / run | Tick cost | Warmup |
|---|---|---|---|---|---|---|---|---|
| Original build | 301 | 6.4 | 0 | 10.7 | 36 | 0.2 | 1.9 ms | 33 s |
| Baseline roster, new code | 300 | 5.6 | 0 | 11.6 | 35 | 0.4 | 2.1 ms | 37 s |
| Expanded (all 10 species) | 514 | 21.6 | 25 | 13.3 | 75 | 1.2 | 3.0 ms | 55 s |

Single-species trials were run before moving on:
- Heron, 5 seeds: adds 5 new links per run, about 13 fish taken per 10 min.
- Predatory fish, 3 seeds: 8 to 15 fish kills per run.
- Vulture, 3 seeds: the first version never found food. Its search was then moved toward the banks and its hunger rate lowered.

Expanded runs, totals over 5 seeds:

| Interaction | Count |
|---|---|
| Fish caught by predatory fish | 84 |
| Fish caught by herons | 59 |
| Gazelles killed by hyenas | 13 |
| Gazelles killed by lions | 11 |
| Zebras killed by lions | 6 |
| Hippo displays | 110 |
| Hippo charges | 48 |
| Times a croc yielded to a hippo | 90 |
| Times a vulture circled a carcass | 23 |

Populations hold through the 15 minutes. There are no invariant violations, and the cap holds with a peak of 73 out of 80.

## Values that need your approval before standard runs

All of these live in `tools/gen_species.py` (which writes the profiles) and `scripts/data/ecology_config.gd`.

| Species | HP | Speed (land / water / air) | Attack | Chase | XP when eaten | Hunger/s |
|---|---|---|---|---|---|---|
| Heron | 14 | 28 / 0 / 88 | 9 strike | one strike | 8 | 0.18 |
| Predatory fish | 22 | 0 / 80 (1.35x burst) | 9 bite | 4 s | 9 | 0.24 |
| Vulture | 18 | 26 / 0 / 80 | none | none | 8 | 0.07 |
| Hyena | 45 | 100 / 24 | 8 bite, half-strength bite-back | 8 s | 24 | 0.30 |
| Lion | 90 | 112 / 22 | 16 bite | 6 s | 36 | 0.26 |
| Hippo | 260 | 40 / 45 | 18 bite, charge 1 s | none | 80 | 0.22 |
| Frog | 3 | 42 / 30 | none | none | 2 | 0.22 |
| Turtle | 30 | 12 / 22 | shell: x0.35 damage, x3 resistance | none | 10 | 0.16 |
| Warthog | 38 | 95 / 22 | 8 tusk | none | 16 | 0.28 |
| Monitor | 26 | 60 / 35 | 6 bite | 3 s | 9 | 0.16 |

Player-facing questions that come with turning these on:
- **Hyena and hippo can hurt the player.** Hyenas bite back when you grab them, and hippos charge crocs that crowd them. Should both apply to the player too, or only to NPC crocs?
- **Gazelle hunting competition.** Lions and hyenas now compete with you for gazelles. That roughly doubles total kills in the world.

## Known issues

- **Warmup is slower.** 55 s instead of 37 s with all species on. This adds to the open loading-time question from the procedural-worlds work.
- **Vultures still go hungry.** 3 starved across 5 runs. Land carcasses are still rare and get eaten quickly.
- **Predatory fish strand.** 3 across 5 runs got stranded in very narrow channels.
- **Monitor lizards rarely catch frogs in the open world.** They mostly eat insects.
- **Herons can't migrate.** Herons asked to migrate walk instead of flying, so they stall about 12 times per run. They then pick something else to do.
- **No turtle shell events in the open trials.** Turtles rarely met a threat close enough. The shell behaviour is covered by S24.
- **Long soaks (S34) not run**, per your earlier instruction.
