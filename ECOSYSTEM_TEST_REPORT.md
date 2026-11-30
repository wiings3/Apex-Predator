# Living Ecosystem: Test Report

Implements *Apex Predator Living Ecosystem Specification v1.0* on top of the MVP build (branch `ecosystem`, based on `mvp-build`). The art style and audio are unchanged. The game adds no player hunger meter, the boss stays protected and the win condition is the same as before.

## Status at a glance

| Suite | Result |
|---|---|
| `tests/eco_tests.gd` (E01–E24) | **88 / 88 checks pass** |
| `tests/run_tests.gd` (core, updated for the ecosystem) | **138 / 138 checks pass** |
| Short sanity soaks on the final build (5 sim-min, seeds 101 and 202, observer) | 0 invariant failures |
| Idle-player soak (5 sim-min, seed 303) | 0 invariant failures |
| Cap stress (3 sim-min, seed 404, caps lifted) | 0 invariant failures, global cap respected |
| 30-min soaks for seeds 101–505, 60-min soak for seed 606, 10-min idle run, and 5-min ×3-restart cap stress | **Not run.** Tyler skipped them to ship now (about 90 min of wall time). |
| E25 (visual review) and E26 (manual play feel) | Not run. They need a human at the screen. |

Earlier 30-min soaks for seeds 101 and 202 ran on a build from before the final fixes (herd cohesion, fish bank steering, drink-site knowledge and claim release). Populations held at about fish 26.6, gazelle 13.9, zebra 7–7.7 and crocs 2.7–2.9, with 105–129 kills, 11–17 territory changes and starvation at 0.8%/4.5% of deaths. All ledgers balanced. These runs do not cover the final build, so treat them as indicative only.

Soak outputs (CSV population series, JSONL events and a JSON summary per seed) are in `/mnt/project-files/apex-ecosystem/{short,idle,cap}/`.

### Final-build short soak headlines

| Run | fish | gazelle | zebra | croc | kills | contests | territory changes | immigrants | starv % |
|---|---|---|---|---|---|---|---|---|---|
| 101 observer, 5 min | 26.9 | 13.3 | 8.0 | 3.0 | 14 | 1 | 4 | 12 fish | 0 |
| 202 observer, 5 min | 26.4 | 13.5 | 7.3 | 3.0 | 21 | 2 | 3 | 16 fish, 2 zebra | 0 |
| 303 idle, 5 min | 26.5 | 14.0 | 7.5 | 3.0 | 17 | 1 | 3 | 14 fish | 0 |
| 404 cap stress, 3 min | 32.7 | 20.0 | 12.0 | 3.6 | 16 | 8 | 5 | – | 0 |

Five minutes is too short to see NPC croc growth or emigration. Those paths are covered by E14 and E16–E19 instead.

## Running the tests

```sh
godot --headless --script res://tests/eco_tests.gd
godot --headless --script res://tests/run_tests.gd
godot --headless --script res://tests/soak.gd -- <outdir> 30 101 202 303 404 505   # full soak suite
godot --headless --script res://tests/soak.gd -- <outdir> 60 606
godot --headless --script res://tests/soak.gd -- <outdir> 10 707 idle
godot --headless --script res://tests/soak.gd -- <outdir> 5 808 cap
```

A soak runs about 6× faster than real time headless, so 30 sim-min takes roughly 3 min of wall time per seed.

## Architecture

All tunables live in `scripts/data/ecology_config.gd` (`EcologyConfig`, instanced as `resources/balance/ecology.tres`).

* **Habitat** (`scripts/world/habitat.gd`): invisible data over the existing river. Each of the 6 river segments has 2 grass patches and 1 rest anchor per bank, 1 shore drink access per bank with 3 reservable slots, and 2 aquatic patches and 2 deep anchors in the river. There are also territory candidate sites and 6 boundary gates. The layer is validated at build time.
* **Needs and traits** (`ecosystem.gd`, `_tick_needs` at 1 Hz): hunger, thirst, fatigue and fear, each 0–100. Starvation and dehydration damage starts only at a sustained 100. Traits (boldness, sociability, vigilance, endurance) are drawn from a dedicated RNG stream.
* **Perception and memory** (`scripts/ecology/eco_sense.gd`, `eco_memory.gd`): the spatial hash drives sight. Memory holds decaying threat locations, known sites with last-seen stock, carcass sightings and contacts. Alarms and struggle/splash cues spread information.
* **Utility AI** (`scripts/ecology/eco_brain.gd` plus the herbivore, fish and croc controllers): scored intents with travel and risk costs. A 1.2 s commitment and a +10 switch margin stop dithering. Emergency flee overrides everything. Stuck detection blacklists a target.
* **Carcasses** (`carcass.gd`): a fixed portion ledger per body, a protected active portion, and decay at 60 s, then 15 s per portion, up to 120 s.
* **NPC croc growth**: 4 stages at XP thresholds 0/45/120/210, gained by eating portions. Deficits are preserved across a stage change.
* **Territories** (`territory_manager.gd`): claim, release on death or departure, contests, and relocation to unclaimed sites.
* **Migration** (`migration_manager.gd`): per-species immigration budgets, intervals and group sizes, gate selection with a crocodile clearance rule, and need- or crowding-driven departures.
* **Telemetry and debug**: `EcologyTelemetry` keeps a ring buffer, counters and 5 s snapshots. F3 adds world ecology stats and inspection of the animal nearest the mouse. F4 draws the habitat, gates, claims and the selected animal's memory and route.
* **Invariants** (`eco_invariants.gd`): checked by the tests and every soak tick, covering ranges, slot and claim ownership, group membership, ledgers, budgets and caps.
* **Determinism**: separate RNG streams for traits, wander, resources and migration, each seeded from the run seed. E22 shows the event sequence is identical whatever the camera position.

Tick order: spatial hash, then controllers (thinking at 5 Hz, staggered), actions, grapples, locomotion, common tick, separation, carcasses, ecology (cues, growth, needs, groups, territory, migration, snapshots), purge, and finally the end checks.

## Deviations and decisions to confirm

1. **Rivals may now hunt the player (spec 7.1).** An NPC croc that is hungry and sees the player treats them as normal prey. This replaces the old "last resort" rule. E03 checks it.
2. **The boss still never targets zebras.** This keeps the existing MVP behaviour. The boss is also excluded from territory contests and migration.
3. **The old `carcass_lifetime` and population-replacement settings in `BalanceConfig` are no longer used.** Carcass decay and immigration replace them. The settings were left in place so older resources still load.
4. **Needs and consumption are sampled at 1 Hz**, not every frame. Behaviour reads them at 5 Hz.
5. **Croc gate clearance is simplified.** Any living croc near a gate blocks a croc arrival there, instead of the spec's per-claim distance check.
6. **Followers explore around the herd centre**, and only a leader picks free explore points. This change fixed the E09 cohesion test.
7. **Player meals still use the MVP feeding**, now drawn from the same portion ledger, so a body that NPCs eat into has less left for the player.

## Changed values

All values are new except the three marked. See `ecology_config.gd` for the full set.

* The core test T22 cap moved from 60 to 81 to match the spec's global cap (`global_cap`).
* Relocate scores: 70 with a claim, 45 roaming (raised from 35 so roamers find empty territories).
* Carcass decay: 60 s base, 15 s per portion, 120 s maximum (replaces `carcass_lifetime`).

## Known limitations

* Grass and aquatic mean stock only falls to about 0.82–0.85 at current populations. Local depletion shows per patch (`min_frac`), but the herds don't graze the map down. If you want visible scarcity, raise consumption or cut regrowth.
* Drink interruptions are high (about a third of drinks started), mostly from alarms. This matches the spec's fear rules but may feel twitchy to watch.
* No visual or play-feel review has been done for this branch.
