# Apex Predator MVP: Test Report

**Branch:** `mvp-build` · **Engine:** Godot 4.5.1.stable.official (f62fdbde1), Linux x86_64 binary
**Environment:** cloud Linux container, 4 vCPU, no GPU. Headless runs use `--headless`. Rendered runs use Xvfb + Mesa llvmpipe (OpenGL 4.5 Compatibility renderer).
**Not available:** Windows hardware, a human at the keyboard, audio output (dummy audio driver).

## How to reproduce

```sh
godot --headless --editor --quit                       # import
godot --headless --script res://tests/run_tests.gd     # 135 checks
godot --headless --script res://tests/bot_run.gd -- <seed> 20 boss
xvfb-run godot --rendering-driver opengl3 --script res://tests/visual_capture.gd -- <outdir>
xvfb-run godot --rendering-driver opengl3 --script res://tests/fps_probe.gd
```

Latest `run_tests.gd` result: **135 checks, 0 failed**.

## Acceptance matrix

"Automated" means the check runs in `tests/run_tests.gd` against the real scenes and scripts with scripted inputs (the same `PlayerController` fields that keyboard and mouse fill). Nothing is checked only by reading code.

| ID | Status | Evidence |
|---|---|---|
| T01 Boot/restart | **PASS** (automated) | `main.tscn` started 3×: exactly 1 player, 1 boss and 1 world each time, XP reset to 0. Returning to the menu frees the world. No script errors in the log. |
| T02 Movement | **PASS** (automated) | Juvenile water top speed 83.00, land 49.00. Diagonal normalized. Acceleration 400 px/s² and deceleration 1.4× verified per tick. Turn 620°/s. World-bound clamp. Camera rect stays inside the world. |
| T03 Submerge | **PASS** (automated) | Toggle works only in deep water (refused in shallows and on land). Auto-surface on leaving deep. Submerged speed 66.40 = 0.8×83. Damage still applies and forces surfacing. Submerged look (dim body + ripple) seen in screenshot `03_submerged`. |
| T04 Detection | **PASS** (automated) | Gazelle vs slow surfaced croc: 84.0 px. Submerged: 18.5 px (×0.22). Lunging ×1.2. Rear ×0.75. Clamp 1.3×. No detection at 300 px. |
| T05 Fish | **PASS** (automated) | Bite aimed away: fish HP stays 8. Aimed bite kills it (9 dmg). XP stays 0 after the kill. Feeding gives exactly 5 XP. Kill and consumed counters correct. |
| T06 Gazelle | **PASS** (automated, scripted input) | Visible approach at 60 px → FLEE, and the gazelle escapes on land. Slow submerged approach to 36 px is not detected. Lunge, then a bite timed during the lunge: lands (HP 25→16) and grapples. |
| T07 Grapple formula | **PASS** (automated) | Post-bite values (stamina −6, HP −9): juvenile vs zebra ratio **0.362**, vs gazelle **1.474**. A failed grab keeps the damage (zebra 54→45). Boundaries: 1.200 → controlled, 0.546 → contested, below 0.50 holds for 0.2 s and breaks at 0.25 s. |
| T08 Zebra | **PASS** (automated) | Adult holding on land: kick deals exactly 9 HP plus a stamina drain. Deep-water resistance ×0.60. No kick in deep water. Drowning 7.07 HP over 2.5 s (4/s after 0.75 s). Holder exhaustion breaks the grapple. |
| T09 Roll/release | **PASS** (automated) | Roll costs 20. A second roll inside the cooldown is blocked. One hit of 14.85 (=1.65×9). Releasing mid-roll means no impact. Both return to FREE / no grapple. |
| T10 NPC duel | **PASS** (automated) | Rival enters LUNGE_TELEGRAPH with facing locked. Sidestep → miss with recovery ≥0.55 s and no damage. Flank vulnerability 1.25, frontal 0.75. A rival bite damages the player. |
| T11 NPC grabs player | **PASS** (automated) | Player becomes victim. LMB struggle takes 14 holder stamina. E inside the 0.8 s shared cooldown does nothing. Repeated struggles free the player, with no stuck state. |
| T12 Independent ecosystem | **PASS** (automated) | Seed 2024, player parked on land far away, 120 s: **8 NPC kills, 4 NPC meals**, player XP 0. |
| T13 Feeding claim | **PASS** (automated) | An interrupted feed resets progress and releases the claim. One claimant at a time. A claimed carcass doesn't expire. XP granted exactly once. Unclaimed carcass removed after 35 s. |
| T14 Growth | **PASS** (automated) | 45/120/210 thresholds. Subadult stats (80 HP, 60 grip, r=7, 17 bite). Deficit kept (HP 30→65, ST 50→70). Sprite texture swaps per stage. Radius never shrinks. No growth past apex. |
| T15 Adaptations | **PASS** (automated) | One meal crossing 25 and 65 queues 2 picks. Offers are 3 distinct, unselected options. 5 picks total, no repeats, none after 210. Exact effects checked: Iron Grip 60→81, River Born, River+Plated summed (not compounded), Plated ×0.80, Explosive Lunge cost 22, Second Wind regen/delay. |
| T16 Population | **PASS** (automated) | Killed fish replaced (6 new within 25 s). Count stays ≤ target. Killed rival never respawns. Replacements spawn off-camera, ≥150 px from the player, on valid terrain. |
| T17 Boss from start | **PASS** (automated) | Boss is at (656,776) at t=0 with fixed profile (245 HP, 165 grip, r=15). A juvenile bite damages it. |
| T18 Boss victory | **PASS** (automated + bot) | NPC damage can't take the boss below 1 HP. A player bite kills it → victory, and the world freezes (sim time stops). The normal-input bot won 6/6 seeds (below). |
| T19 Defeat | **PASS** (automated) | Defeat signal, world frozen, death cause "Rival crocodile". |
| T20 Pausing | **PASS** (automated, state level) | Pause sets the tree paused. The world is under a PAUSABLE node. The picker pauses and resumes. Input latches are cleared on resume, pick and run start. *Not tested by a human:* the "no input leak after clicking a UI button" behaviour. |
| T21 Map art/HUD | **PARTIAL** | Rendered at native 640×360 (Xvfb/llvmpipe): black land, palette colours, readable sprites, pixel font, HUD unclipped (screenshots: menu, start, submerged, bite, pause, picker, boss territory, results). **NOT RUN:** 2× window, live resize and F11 fullscreen on a real desktop. |
| T22 Stability | **PASS** (headless) | Two 5-minute full-population runs (seeds 31, 32): no orphan grapples, no stuck victims, ≤55 animals, ≤2 carcasses at the end, no script errors. Six bot runs of 3–7 min, plus T01 restarts. |
| T23 Performance | **PASS on available runtime / NOT RUN on Windows** | Rendered (llvmpipe CPU rasterizer, 4 vCPU, 55 animals): **avg 142 FPS** over 20 s. Physics kept 60 Hz (1203 ticks / 20 s). Headless sim cost: 92–127 ms per simulated second (~1.5–2.1 ms per tick). No Windows or GPU measurement. |
| T24 Edge cases | **PASS** (automated) | Victim killed mid-roll → one carcass, grapple cleared. Holder killed mid-roll → victim freed. Player and boss dead on the same tick → only "defeat". Two attackers on one target → one death signal, one carcass. |

### Not run

- **Interactive play with keyboard and mouse.** No human input was possible here. The bot drives the same input fields, but feel, readability in motion and UI click handling still need a person.
- **Windows executable.** Export templates weren't installed. A Windows Desktop preset is included. Nothing was exported or launched on Windows.
- **Audio.** Sounds are generated and wired to the cues. Playback wasn't audible (dummy driver).

## Normal-input end-to-end runs

`tests/bot_run.gd` drives the player only through movement, aim, LMB, RMB, Space and E. It uses no debug XP, spawning or stat edits, and always picks the first adaptation offered. It hunts fish, and herbivores near the shore, stays away from the dominant croc's territory until apex, then attacks the boss. Max 20 simulated minutes.

| Seed | Result | Time | Subadult / Adult / Apex at | Meals (fish/gaz/zeb/croc) | Adaptations |
|---|---|---|---|---|---|
| 1 | Victory | 7:18 | 94 s / 304 s / 423 s | 43/0/0/0 | river_born, second_wind, silent_water, explosive_lunge, opportunist |
| 2 | Victory | 4:30 | 119 / 199 / 261 | 42/0/0/1 | death_spiral, plated_scales, silent_water, efficient_hold, explosive_lunge |
| 3 | Victory | 4:57 | 93 / 252 / 283 | 32/0/0/1 | river_born, opportunist, death_spiral, explosive_lunge, crushing_jaws |
| 4 | Victory | 4:53 | 54 / 187 / 277 | 45/0/0/0 | plated_scales, iron_grip, efficient_hold, death_spiral, explosive_lunge |
| 5 | Victory | 3:20 | 64 / 125 / 187 | 39/1/0/0 | iron_grip, efficient_hold, silent_water, second_wind, plated_scales |
| 6 | Victory | 3:13 | 54 / 114 / 187 | 36/0/1/0 | plated_scales, river_born, death_spiral, explosive_lunge, iron_grip |

An earlier bot version that hunted fish anywhere died to the dominant croc in seeds 1–3 (at 69 s, 167 s and 42 s) and to a rival in seed 4 (86 s). It was hunting inside the boss's territory.

## Observed balance issues (reported, not changed)

These come from the runs above. The spec's numbers are left as they are. These are suggestions to confirm with human playtests first.

1. **A run is faster than the 10–15 min target, and fish alone are enough.** The bot reached apex in 3–7 min eating almost only fish (32–45 fish). Fish refill every 4 s, so the river never runs out. Subadult came after ~9–12 fish, which matches the spec's estimate. *If humans confirm it:* raise the fish replacement interval (e.g. 4 s → 8 s, fish only) or lower fish XP from 5 to 4.
2. **An apex crocodile kills the boss quickly.** The bot killed the boss 9–15 s after reaching apex, using bite, hold and repeated death rolls (apex grip 175 vs boss resistance 180 gives a contested hold, and each roll does 64). The spec says the boss should stay dangerous even for an apex. *Candidates:* boss resistance 180 → 220, or boss counter-struggle holder drain 18 → 24.
3. **Rivals hunt the juvenile right at the spawn point.** With the literal 7.4 rule, an idle juvenile was killed by rival #1 at 8.2 s, 71 s and 7.7 s (seeds 1–3). Spawn (600,144) is 140 px from rival home (567,280), inside its 160 px pursuit range. See the deviation below.

## Deviations from the spec

| Area | Spec | Implemented | Why |
|---|---|---|---|
| Rival hunting smaller crocs (7.4) | "Rival may attack a smaller croc outside home if viable prey" | A smaller croc is **last-resort prey**: only when no viable fish or herbivore is remembered, and gated by the hunt cooldown and 8 s chase / 2 s lost limits. Territorial response within 80 px is unchanged. Flags: `rivals_hunt_smaller_crocs`, `croc_prey_last_resort` in `balance.tres`. | Balance issue 3. Interprets "may". After the change, seeds 1–2 survived 120 s idle; seeds 3–4 still died at 9.8 s and 42 s. Set `croc_prey_last_resort = false` for the literal rule. **Needs owner approval.** |
| Body motion | CharacterBody2D | CharacterBody2D bodies, but motion is integrated directly with a world-bound clamp instead of `move_and_collide`. | There are no static obstacles in the MVP map. Keeps the simulation deterministic and headless-testable. No observable difference. |
| Spawn markers | Editor markers or explicit terrain projection | Explicit terrain projection from `balance.tres` coordinates. | Allowed by the spec. One source of truth. |
| UI scenes | Scene-first | Each UI `.tscn` is a root node plus a script that builds its children. | Faster to build and test. Layout values are in the scripts. |

## Suspected issues / follow-ups

- The in-house 5×7 pixel font covers printable ASCII plus `· — × →`. Any other character renders blank.
- The AI ignores carcasses beyond 80 px (spec value), so some kills on land rot while the killer patrols. That's expected behaviour, noted for tuning.
- The bot never needed zebras or gazelles. Zebra and gazelle hunts are covered by the automated T06/T08 checks, not by a full playthrough.

## Changes by milestone

- **M1:** project settings (640×360 viewport, integer stretch, nearest filtering, 60 Hz, input map), river terrain grid + renderer, crocodile scene, movement/aim/acceleration/turn, submerge, lunge, bite, stamina, failure text.
- **M2:** shared perception, fish and gazelle state machines, grapple contest/drag, carcasses and feeding claims, growth stages.
- **M3:** zebra kicks/drowning/cornered kick, death roll, rival AI (patrol, hunt, duel, flee, feed), victim counter-struggle (NPC and player), prey replacement.
- **M4:** dominant croc profile and AI limits, adaptation pool/picker, pause, results, main menu, run lifecycle, boss bar and territory message.
- **M5:** original sprites and pixel font, overlay feedback (telegraph brackets, recovery outline, grapple line, HP bars, feed progress, ripples, wake), debug overlay/draw/commands, sound cues, test suite, bot, FPS probe, README, this report.
