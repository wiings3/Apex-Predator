# Observer mode and glyph renderer: handoff report

Spec: *Natural History Sandbox: Visual and Rendering Specification* v1.0 (Godot 4.5.1 / GDScript).
Scope delivered: milestones M1–M5 of the visual pass only. The multi-biome, genetics and god-powers rewrite has **not** been started (the spec requires approval first).

- **Branch:** `claude/project-thread-b29upm`, built on `species-web` (PR #4 head `39a283a`).
- **Original game preserved:** branch `original-1bit`, an exact copy of `species-web` at `39a283a`. It was pushed before any change was made.
- **Reference image:** `docs/observer/reference_fig01.png` (FIG 01, unchanged).

## Running it

| How | What it opens |
|---|---|
| Main menu → **Observe World** | a fresh generated river world (random seed), observed from its founding (t = 0) |
| `godot --path . -- --observer --seed=42` | the same world for seed 42 |
| `godot --path . -- --fixture` | the **SYNTHETIC FIXTURE** (256×256 multi-biome field, 2,000 entities, drought control) |

### Controls

| Input | Action |
|---|---|
| WASD / arrows, middle-drag | pan (exits follow) |
| Wheel, `=` / `-` | zoom toward the cursor: fit-to-world, 1×, 2×, 3×, 4× (zooming keeps follow) |
| Left click | select an animal, open a chooser for a crowded cell, or inspect a tile |
| F | follow / stop following the selected animal |
| Home | return to the map centre |
| Esc | close chooser, then stop follow, then clear selection, then open the menu |
| Space, 1 / 2 / 3 | pause, 1× / 5× / 20× |
| V | cycle views (Natural, overlays) |
| `[` `]` | population species |
| L | wildlife layer on/off |
| Tab | expand the event feed |
| T | footprint traces on/off (live world) |

Nothing is shown as an on-screen control hint, per the project's standing art direction.

## M1: audit

**What the current simulation has (authoritative data the renderer reads):**

- An 8 px tile grid (`TerrainQuery`) with LAND, SHALLOW and DEEP, on a 160×112-tile generated world.
- Reed beds and sandbanks from the world layout.
- Grass, aquatic and insect patches (`HabitatMap`) whose stock really falls under grazing and regrows.
- Animals with stable `entity_id`s, needs (hunger, thirst, fatigue, fear), hp, activity, group, croc stage, and territory claims.
- Carcasses, plus physical traces (remains and tracks) from `TraceManager`.
- The committed telemetry stream, including a bounded whole-run chronicle.

**What it does not have:** elevation, rainfall or climate, hydrology (water never changes), soil moisture, forests, mountains, deserts, seasons, years, births, parents or lineage.

**Crocodile-centric presentation rules not used in observer mode:**

- the player camera and the 640×360 integer upscale (the observer draws at native resolution)
- the 1-bit sprite nodes (hidden; never drawn)
- the perception-limited Q inspector and "what you have seen" activity log (the observer is omniscient, as the spec asks)
- HUD bars, floating cue symbols and damage numbers
- the `EcoPresentation` layer, which stays off; the observer only reads simulation data

The original mode is unchanged apart from one new main-menu button.

## M2: atlas and renderer

- **Glyph catalog** (`resources/observer/glyph_catalog.tres`, `GlyphCatalog`): this editable Resource holds the palette and one 8×8 mask plus one palette colour per key. The spec's own atlas masks (FIG 02 and FIG 03) were sampled 1:1 from the PDF by `tools/gen_glyph_catalog.py`, with the spec palette. Mirrored copies (facing left) are generated at runtime. A missing key draws a visible fallback glyph and is logged once.
  - **New masks**, because the spec atlas has no entry for them: turtle, warthog, monitor lizard, juvenile crocodile (simpler mask), exposed bank, remains trace, track trace and sparse grass.
- **Atlas:** 10×10 cells (a centred 8×8 mask with 1 px of transparent padding), nearest filtering only, at integer scales 1×–4× (10/20/30/40 px cells). Screen placement is snapped to whole pixels.
- **Terrain layer** (`GlyphMap`): 32×32-cell chunks with cached draw lists. A chunk is redrawn only when its revision counter changes, and off-screen chunks are culled by the canvas. There are no per-tile nodes and no per-entity labels.
- **Data binding (live world):**
  - Water glyphs equal TerrainQuery's wet tiles (deep and shallow are discrete colour tiers).
  - Reeds and sand come from the layout.
  - Grass density per tile follows the real stock fraction of its patch. Each tile has a fixed, seeded threshold that rises toward the patch edge, so a grazed patch visibly thins and then regrows. Hysteresis is ±0.05, so tiles never flicker.
  - Every other land tile is open ground (a dot).
- **Wildlife layer:** one batched layer drawn from the entity snapshot.
  - A cell holding several animals shows one deterministic representative: the selected animal, else the most salient species, else the lowest ID. A one-pixel crowd marker shows that more animals are there.
  - Animals in water get the optional `#19313E` cell backing, but only on occupied cells; the river itself is never filled.
- **Evidence layer:** carcasses (and depleted remains) appear only when the simulation has them.

## M3: observer interaction

- **Camera and selection:**
  - The camera pans, zooms toward the cursor, follows the selected animal (F) and returns home.
  - The edge clamp allows at most 2 cells of margin.
  - The fit-to-world view groups tiles into aligned blocks (k×k tiles per cell) and shows the dominant habitat. Wildlife is off by default in that view; L shows representatives.
  - Selection uses world-to-grid conversion. The selected ID is kept through zoom, pan and overlay changes.
- **Inspector** (right side, collapsible, hidden until something is selected). It shows only fields that exist:
  - species, stage or dominant role
  - activity, location and the terrain under the animal
  - health, hunger, thirst, fatigue and fear
  - group and territory
  - origin: founder present at time 0, or "arrived via gate X at t" from the spawn event
  - time in the world
  - lineage, stated as "unavailable: no births are simulated"
- **Life events:** committed telemetry events for that ID with their real timestamps. Significant events are listed; routine actions (hunts, bites, drinks and so on) are shown as counts.
- **Death or departure:** follow stops, the archived record stays selected (with a DECEASED or LEFT THE AREA time), and descendants show as "none recorded".
- **Tile inspection** shows the real values under a tile:
  - sim tile class and distance to water
  - grass, aquatic or insect stock against capacity
  - free drink slots
  - river band
  - territory holders
  - occupant count
- **Time:** Pause, 1×, 5× and 20× run whole fixed 60 Hz ticks (the step size never changes).
  - If the machine can't fit the requested ticks into a 12 ms per-frame budget, the backlog is dropped and the actually achieved speed is shown.
  - A speed the machine cannot sustain is disabled, with the reason shown, based on the measured tick cost with hysteresis.
  - On the cloud test machine 5× and 20× were disabled; see the performance section.
- **Top bar:** world time (simulated time since founding), seed and data source (LIVE SIMULATION, or SYNTHETIC FIXTURE in red). No season, year or age is shown because none exists.
- **Bottom bar:** view selector, legend, and a compact feed of significant events (2 lines, or 9 with Tab).

## M4: overlays and dynamic state

| View | Live world | Synthetic fixture |
|---|---|---|
| Natural | the glyph map | the glyph map |
| Moisture | **omitted**, because no soil moisture is simulated. **Water access** is offered instead, with 5 fixed tiers: deep, shallow, 1–2, 3–8 and 9+ tiles from water. | fixture moisture, 5 fixed tiers of 0.2 |
| Population | living animals of the chosen species per 8×8-tile block, with fixed tiers 1 / 2–3 / 4–7 / 8+ | same |
| Territory | real crocodile claims, 110 px radius; contested cells get a black bar as well as the alert colour | omitted (no claims) |

Overlays are read-only. They refresh when their data revision changes or at a 0.5 s cadence. Selection stays drawn above them.

**Synthetic fixture** (`SyntheticWorld`). It is clearly marked and never presented as live data.

- It has seeded elevation, rivers that follow drainage, lakes in depressions, moisture, and biomass.
- Its only control is rainfall. Rain drives the water level; depth crossing the wet threshold swaps waves for exposed-bank glyphs; moisture drives biomass; biomass tiers (with hysteresis) choose sparse grass, grass, woodland or jungle; low moisture gives desert.
- Its 2,000 entities random-walk inside a habitat mask. They are never removed, and none of their outcomes are scripted.
- The drought control lowers rainfall to 45%, and pressing it again restores 100%.

No drought is ever shown in the live world.

## Tests actually run

| Suite | Result |
|---|---|
| `tests/observer_tests.gd` (O01–O10 + fixture transitions) | 71 / 71 pass, run 3 times after the fix below (determinism with 3,600 ticks) |
| `tests/run_tests.gd` (original MVP) | 138 / 138 pass |
| `tests/eco_tests.gd` | 88 / 88 pass |
| `tests/species_tests.gd` | 127 / 127 pass |
| `tests/presentation_tests.gd` | 56 / 56 pass |
| `tests/observer_bench.gd` (stress, 1920×1080 under Xvfb) | run; numbers below |
| `tests/observer_capture.gd`, `tests/observer_record.gd` | screenshots and recording produced |

**Not run:** `world_tests` life/equiv/bench groups and any long soak (Tyler skips long soaks). Nobody has played observer mode interactively with a real mouse and keyboard yet. The input paths are exercised by code, and the wheel-over-panel case by an injected event.

### Acceptance tests 01–12

1. **Reference fidelity: PASS (automated + screenshots).** Black canvas, regular 10 px cells, the river drawn as sparse waves (7 of 64 px), no sprites.
2. **Native atlas: PASS.** 8×8 masks with 1 px transparent padding (no bleeding at any scale), integer 1×–4×, nearest filtering.
3. **Terrain: PASS.**
   - Every class has its own symbol.
   - Water glyphs match the simulation exactly (0 mismatches).
   - Grass follows patch stock, both depleted and regrown.
   - Only changed chunks are dirtied, and hysteresis prevents flicker.
4. **Wildlife: PASS.** All 14 species have distinct silhouettes regardless of colour, no fallback glyph appears, and the selected ID stays stable while the animal moves.
5. **Crowding: PASS.** Every living animal is in the snapshot, crowded cells list all occupants, and no animals are dropped at any zoom.
6. **Camera: PASS.** Zoom anchor, edge clamp, whole-pixel placement, grid rounding, follow, manual-pan exit, zoom keeping follow, and death behaviour.
7. **UI: PASS** at 1280×720 and 1920×1080.
   - No panel overlap; the map uses 55% of the screen with the inspector open and more without it.
   - Body text has 14 px caps at 720p (21 px at 1080p).
   - Panels stop input, and the wheel over the inspector does not zoom.
8. **Data: PASS.** Legends, fixed thresholds, population counts equal to real counts, territory only from real claims, unsupported moisture omitted.
9. **History: PASS.** All 534 checked records match committed events with identical timestamps; no ancestry is invented; death archives are kept.
10. **Determinism: PASS.** Same seed and 3,600 ticks with the renderer, adapter, selection, overlays and zoom all active versus disabled gives an identical state digest and an identical event digest.
11. **Stress: run, but the target is NOT MET on the test machine.** See below.
12. **Regression: PASS.** All four original suites pass unchanged (409 checks). The original mode starts through the unchanged `run_controller` path. The only deviation is the extra "Observe World" menu button; the seed message moved 20 px down to make room.

**Determinism finding.** One early full run failed O10. The cause was the test harness, not the renderer. `WorldInit.advance(budget)` keeps working until its wall-clock budget runs out, so after populating it also ran a machine-speed-dependent number of warmup ticks before the comparison began, and the two worlds started at different ticks. The observer and its tests now stop exactly at tick 0 through `ObserverBoot`, which drives only the GENERATE and POPULATE stages. After that fix, the observed and unobserved digests match on every run.

## Performance (acceptance 11)

The fixture used was 256×256 tiles with 2,000 entities, every one of which got a chance to move every frame, at 1920×1080 through the real observer scene.

The environment was a cloud container (Intel Xeon @ 2.10 GHz, 4 cores) with **Mesa llvmpipe software rendering** under Xvfb, using Godot 4.5.1 with the Compatibility renderer.

| Case | Cell size | Glyphs drawn | Median frame | p95 frame | Script CPU per frame (median) |
|---|---|---|---|---|---|
| fit-to-world, wildlife on (3×3 tiles per cell) | 10 px | 1,458 | 80.0 ms | 87.8 ms | 6.5 ms |
| 1× | 10 px | 535 | 80.4 ms | 95.1 ms | 5.3 ms |
| 2× | 20 px | 101 | 58.7 ms | 69.7 ms | 6.1 ms |
| 4× | 40 px | 24 | 47.1 ms | 54.5 ms | 6.2 ms |
| baseline: map hidden, UI only | n/a | 0 | 27.7 ms | 33.2 ms | 6.7 ms |

Other measurements: static memory 45 MB, video memory 28 MB, 190 nodes. One fixture tick (all 2,000 entities plus an 8-row terrain slice) costs about 9–11 ms.

**Reading:**

- The observer's own script work is about 6.5 ms per frame, inside a 16.7 ms frame.
- The remaining time is the software rasteriser: even the UI alone with the map hidden takes 28 ms here.
- 60 FPS therefore **cannot be confirmed in this environment**. It needs a run on real GPU hardware:
  `xvfb-run` is not needed there; run `godot --path . --resolution 1920x1080 --script res://tests/observer_bench.gd`.
- **Fixture limitation:** the fixture's entities random-walk. They are not the ecosystem simulation, and the live simulation does not support 2,000 animals.

## Changed files

- **New:**
  - `scripts/observer/`: `observer_boot.gd`, `glyph_catalog.gd`, `obs_world.gd`, `live_world.gd`, `synthetic_world.gd`, `glyph_map.gd`, `observer.gd`, `observer_theme.gd`
  - `scenes/observer/observer.tscn`
  - `resources/observer/glyph_catalog.tres`
  - `tools/gen_glyph_catalog.py`
  - `tests/observer_tests.gd`, `observer_bench.gd`, `observer_capture.gd`, `observer_record.gd`
  - `docs/observer/` (this report and the reference image)
- **Changed:**
  - `scripts/ui/main_menu.gd`: "Observe World" button
  - `scripts/run_controller.gd`: `go_observer()` and the `--observer` / `--fixture` launch flags
  - `README.md`: observer section

## Known limitations and unresolved items

- The live world shows only what the simulation has: a river, reeds, sandbanks, grass patches (perfect circles, because that is the habitat data) and open ground. Forests, mountains, deserts, rainfall and drought exist only in the synthetic fixture until real hydrology and multi-biome generation are built (a separate simulation task that needs approval).
- The dominant crocodile cannot die unless the player kills it. That is an existing simulation rule, and the observer has no player.
- The observer starts at world founding (t = 0) rather than after the original mode's 300 s warmup. This keeps loading near-instant; use 5× or 20× to fast-forward where the machine allows.
- Region names are not shown, because the simulation has no named regions; tile inspection shows the river band number.
- Chronicle backfill is bounded by the simulation's 2,048-event chronicle. Very old events are evicted there, not by the observer.
- Palette, mask sizes, scale steps and the benchmark fixture are provisional defaults from the brief and have not been playtested.
