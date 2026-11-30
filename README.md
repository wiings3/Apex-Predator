# Apex Predator (MVP vertical slice)

Top-down, real-time predator roguelike. You start as a juvenile Nile crocodile in a self-running river ecosystem, ambush prey, eat carcasses, grow, pick adaptations, and take on the dominant crocodile that is in the river from the first second. Death ends the run. Killing the dominant crocodile wins it.

*Working title only.* Built from `Apex Predator MVP Implementation Spec v2.0`.

## Requirements

- **Godot 4.5.1 stable** (standard build, not .NET). Compatibility renderer, GDScript only.
- No addons, paid assets, network access or external services.

## Launch

1. Open Godot 4.5.1 → **Import** → select `project.godot`.
2. Press **Play** (F5). The game boots to the main menu (`scenes/main.tscn`).

Command line:

```sh
godot --path . # play
godot --path . -- --seed=12345 # debug builds: force the run seed
```

### Windows executable

`export_presets.cfg` contains a **Windows Desktop** preset (embedded PCK, excludes `tests/` and `tools/`). Install the 4.5.1 export templates in the editor (Editor → Manage Export Templates) and use **Project → Export → Windows Desktop**. No executable was built or tested in the development environment (see TEST_REPORT).

## Controls

| Input | Action |
|---|---|
| W/A/S/D | Move (8-direction, world-relative) |
| Mouse | Aim / facing |
| LMB press | Bite. Keep holding it at impact to grapple; release to let go |
| RMB | Lunge toward aim (no damage on its own) |
| Space | Submerge / surface (deep water only) |
| E | Holding prey: death roll. Otherwise: hold E next to a carcass to feed |
| Esc | Pause |
| F11 | Fullscreen |

When grabbed: **LMB or E** to struggle (0.8 s shared cooldown), WASD sets your escape direction.

### Debug (debug builds only)

| Key | Action |
|---|---|
| F3 | Debug overlay (seed, sim time, action state, terrain, stats, living counts, carcasses, NPC kills/meals, nearest NPC state, grapple ratio, detection range, ecology stats, needs/intent/memory of the animal nearest the mouse) |
| F4 | World debug draw (awareness circles, bite query circle, terrain centre, grapple links, habitat patches, drink slots, gates, territory claims, selected animal's memory and route) |
| F5 | Add XP up to the next stage threshold (runs the real milestone code) |
| F6 / F7 / F8 | Spawn gazelle / zebra / fish ahead of the player |
| F9 | Refill player HP and stamina |
| F10 | Restart with a fixed random seed (toggle) |

None of these are bound in release exports (`OS.is_debug_build()` gate).

## Tests

All headless, from the project root:

```sh
godot --headless --editor --quit                 # first time only: import assets
godot --headless --script res://tests/run_tests.gd          # 138 automated checks (U01-U02, T01-T24 subset)
godot --headless --script res://tests/eco_tests.gd          # 88 living-ecosystem checks (E01-E24)
godot --headless --script res://tests/presentation_tests.gd # 56 experience/readability checks (P01-P22)
godot --headless --script res://tests/lunge_tests.gd        # player lunge feel checks
godot --headless --script res://tests/soak.gd -- out 30 101 202   # ecosystem soak: CSV/JSONL/summary per seed
godot --headless --script res://tests/bot_run.gd -- 1 20 boss   # normal-input bot playthrough, seed 1, max 20 min
godot --headless --script res://tests/sim_smoke.gd -- park      # 2-minute ecosystem run with the player parked
xvfb-run godot --rendering-driver opengl3 --script res://tests/visual_capture.gd -- /tmp/shots   # screenshots
xvfb-run godot --rendering-driver opengl3 --script res://tests/fps_probe.gd                       # rendered FPS
```

`run_tests.gd` exits with code 1 if any check fails. The bot drives the player only through the same input fields the keyboard/mouse fill (`PlayerController` in scripted mode).

## Project layout

```text
scenes/main.tscn                 boot/menu + run lifecycle (scripts/run_controller.gd)
scenes/world/run_world.tscn      one run: river, ecosystem, camera (all data resources wired here)
scenes/world/river.tscn          terrain renderer (draws TerrainQuery's 8 px tile grid)
scenes/animals/*.tscn            crocodile (player/rival/dominant), fish, gazelle, zebra
scenes/ui/*.tscn                 hud, adaptation_picker, pause_menu, results, main_menu, debug_overlay
scripts/run_controller.gd        BOOT -> MAIN_MENU -> RUNNING <-> PAUSED/ADAPTATION_PICK -> VICTORY/DEFEAT
scripts/world/ecosystem.gd       entities, tick order, RNG, deaths, carcasses, replacement, counters
scripts/world/terrain_query.gd   river geometry, tile classification, reeds, shore points
scripts/animals/animal.gd        shared stats, stamina, drowning, locomotion
scripts/animals/crocodile.gd     exclusive action state machine shared by player + AI
scripts/animals/player_controller.gd, fish_ai.gd, herbivore_ai.gd, crocodile_ai.gd, perception.gd
scripts/combat/combat_resolver.gd   bite query, damage, grapple ratio (pure functions)
scripts/combat/grapple_controller.gd grapple pairs, drain, drag, roll, kicks, counter-struggle
scripts/progression/growth_controller.gd, adaptation_controller.gd
resources/species/*.tres         one profile per NPC species (spec 6.1)
resources/growth/*.tres          player stages (spec 4.3)
resources/adaptations/*.tres     the ten adaptations (spec 8.2)
resources/balance/balance.tres   every other numeric constant
art/                             original 1-bit sprite pack (white silhouettes, tinted from scripts/ui/palette.gd) + 5x7 pixel font
tools/gen_*.py                   regenerate baseline data / art / font (Python 3 + Pillow)
```

All spec numbers live in the `.tres` resources. `tools/gen_resources.py` resets them to the spec baseline. After that, edit them in the Godot inspector.

## Fixed seeds

Each run uses a fresh random seed by default (shown on the results panel and in the F3 overlay). In debug builds, pass `-- --seed=N` on the command line or press F10 to replay a seed. Headless tests always use fixed seeds. The same seed and the same inputs reproduce the same AI decisions. Bitwise cross-platform determinism is not promised.

## Scope

Everything in spec sections 1–12 for the MVP milestone. Nothing from the 12.2 scope lock (no saves, meta-progression, extra species, controller support, etc.).

## Living ecosystem

NPCs have needs (hunger, thirst, fatigue, fear), memory and utility AI. Grass, aquatic food and drinking slots regrow, carcasses are split into portions and decay, rival crocs grow and hold territories, and animals arrive and leave through map-edge gates. See `ECOSYSTEM_TEST_REPORT.md` for the architecture, the deviations and the test results.

## Reading the river

Animals show what they are actually doing through movement and pose (grazing, drinking, resting, fleeing, struggling, limping). Small one-colour symbols mark real moments (`!` alarm, `+` injury, chevrons for a contest or growth). **Tab** opens a short log of what you have seen, and **Q** inspects the animal under the cursor (only what you have observed). Tracks, wakes, wound marks and remains linger for a while. Quiet wildlife sounds and a soft river bed play on their own buses. Cue level, activity log and volumes are in the pause menu. See `EXPERIENCE_REPORT.md`.

## Observer mode (glyph renderer)

A read-only, omniscient view of the same ecosystem drawn as coloured symbolic glyphs on black (Natural History Sandbox visual spec v1.0). Open it from the main menu with **Observe World**, or run `godot --path . -- --observer [--seed=N]`. `-- --fixture` opens the clearly labelled SYNTHETIC 256×256 drought/stress fixture instead. Pan with WASD or a middle-drag, zoom with the wheel, click to inspect, press F to follow, Space or 1/2/3 to set speed, V to cycle overlays, and Esc to back out. The observer never writes to the simulation; `tests/observer_tests.gd` checks that the state is identical with it on or off. See `docs/observer/OBSERVER_REPORT.md`. The pre-observer game is preserved on branch `original-1bit`.

```sh
godot --headless --script res://tests/observer_tests.gd                      # observer acceptance checks
xvfb-run godot --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/observer_bench.gd   # stress fixture
xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 --script res://tests/observer_capture.gd -- /tmp/obs
```

## Known limitations / deviations

- **Movement integration.** Bodies are `CharacterBody2D`, but motion is integrated directly (position += velocity·dt, clamped to world bounds) instead of `move_and_collide`. The MVP map has no static obstacles inside the world, so the observable behaviour is the same, and it keeps the simulation deterministic and testable headless.
- **UI built in code.** Each UI scene is a root node plus a script that builds its children. Layout numbers are in those scripts, not in the editor tree.
- **Smaller crocodiles as rival prey.** Spec 7.4 says rivals *may* attack a smaller croc outside home if it is viable prey. With the literal rule, an idle juvenile at the spawn point was killed by rival #1 within 8–10 s in 3 of 4 seeds. The implementation treats a smaller croc as **last-resort prey**: it is hunted only when no viable fish or herbivore is remembered, and it is subject to the hunt cooldown and chase limits. Two flags in `balance.tres` control this (`rivals_hunt_smaller_crocs`, `croc_prey_last_resort`). Territorial defence within 80 px of home is unchanged.
- **Visual style.** Retro 1-bit look: pure black background, a 10-colour palette (`scripts/ui/palette.gd`), line-art river, hairline HUD bars. The sprite pack is original, drawn by `tools/gen_art.py`; it takes style cues from public CC0 1-bit packs but contains none of their files. Controls are not shown on screen by default; turn them on from the pause menu.
- **Audio.** Tiny procedurally generated blips (snap, hit, splash, consume, level-up, roll). No music.
- **Visual acceptance.** Screenshots were taken with Mesa llvmpipe under Xvfb. Nobody has played it interactively with a mouse and keyboard yet (see TEST_REPORT).
