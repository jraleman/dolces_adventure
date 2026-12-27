# AGENTS.md - Dolce's Adventure

Guidance for AI coding agents working in this repository.

## What this repository is

A self-contained **Godot 4.7 game folder**, consumed at
`godot-base/games/dolces_adventure` by the DeskCanSaw base project. It is not
a standalone Godot project: the host owns `project.godot`, autoloads, menus,
settings, pause, results, sharing and achievements. Read the host repository's
root `AGENTS.md` (`..\..\..\AGENTS.md`) first; its framework/game boundary
overrides anything here.

Read `DESIGN.md` before changing mechanics, and `TODO.md` for what is built,
what is next and which owner decisions are still open. The game is a
side-scrolling endless run (plus Daily UTC, Hills and one fixed stage per biome)
for a small chihuahua-pug mix, solo or in two/three-human hot-seat turns: run,
variable-height jump, stomp pests, eat burgers, go as far as you can. It copies
Cube Trials' *structure*: a node-free model in a real 3D world inside an
isolated `SubViewport`, under the shared 2D `GameShell`.

## Layout

Only what exists so far. `DESIGN.md` §6 is the target layout.

| Path | Responsibility |
| --- | --- |
| `game.gd` | Manifest, copy, theme, credits and achievement declarations |
| `dolces_adventure_options.gd` | Constants-only tunables, bindings, levels, store and gallery |
| `gameplay.gd` / `.tscn` | Shared-shell integration; inherited scene of `game_shell.tscn` |
| `run_state.gd` | Node-free 120 Hz body and run rules: hearts, Full, food, stomps, score |
| `pests.gd` | Node-free pest behaviours: pigeon, gnome, squirrel, robo-vac, seagull, hot sauce |
| `tile_grid.gd` | Live rectangle, one-way and solid diagonal tiles; shared surface heights |
| `chunk_library.gd` | Ordinary/Hills chunks, gates, `build()` and the fairness validator |
| `level_stream.gd` | Seeded live window, difficulty ramp, breathers; isolated Hills/stage pools |
| `stages.gd` | The five fixed stages: chunk lists, lengths, food totals, `time_text()` |
| `daily_run.gd` | Captured UTC date, stable epoch-day seed and dated best-record section |
| `run_records.gd` | Best runs in `user://dolces_adventure.cfg`; merges, never regresses |
| `run_standings.gd` | Node-free headline ranking and shared places |
| `hotseat_handoff.gd` | Responsive pass-the-controls overlay; gameplay owns release gating |
| `run_controls.gd` | Keyboard, gamepad and touch buttons into model inputs; no autoloads |
| `run_hud.gd` | Hearts, burgers and the FULL badge over the sky |
| `world_view.gd` | Isolated `SubViewport`, Side/Chase camera and canonical bound, one mesh per chunk |
| `dolce_art.gd` | Palette, `WORLD_SCALE`, `world_point()`, materials |
| `world/dolce_model.gd` | Dolce's procedural rig: one pivot per part, `pose_for(state)`, reactions |
| `world/paw_particles.gd` | One 64-slot pool of dust, crumbs, feathers, sparkles and hearts; off under reduced motion |
| `dolce_audio.gd` | Cues/captions and an original PCM music loop on the shared Music bus |
| `world/pest_models.gd`, `world/food_models.gd` | Pests, each biome's food flavour, Lunchboxes |
| `world/outfit_models.gd` | Store cosmetics as meshes; colours read from each item's entry |
| `world/studio.gd` | The lit `SubViewport` set every portrait uses, framed on the subject's own outline |
| `ui/menu_skin.tres` | Her menus' paint over the shared theme: buttons, setup rows, tabs, popups; `gameplay.gd` hands it on to the shell's canvas layer |
| `store_preview.gd` / `.tscn` | Dolce wearing one store item; draws once per card |
| `character_preview.gd` / `.tscn` | Dolce on the setup plinth in her equipped outfit |
| `gallery_stage.gd` / `.tscn` | The Gallery turntable: `configure`, `set_view`, `set_auto_spin` |
| `share_art.gd` / `.tscn` | Share-card portrait: victory sit, payload outfit, Big Burger |
| `intro.tscn` | The four story cards, inheriting the framework intro |
| `world/dolce_parts.gd` | Her sculpted part meshes and three expressions; the rig in `dolce_model.gd` poses them |
| `world/dolce_ink.gdshader` | The host's character ink plus opacity, worn only during the i-frame pulse |
| `world/terrain_models.gd` | The ground per biome: faces, caps, slopes, platforms, pits and water |
| `world/biome_props.gd` | Per-biome palettes, props, gate signs and the finish; `{lit, glow, halo}` meshes |
| `world/greenery.gd` | Trees, bushes, flowers and the share card's lawn, shared as prefabs |
| `world/backdrops.gd` | Clouds, far and middle parallax layers per biome |
| `world/run_sky.gd` | The run's own sky quad: gradient, sun or moon, stars |
| `tools/capture_art.gd` | Dev-only: renders `assets/levels/` stills and `assets/game-icon.png` (needs a window) |
| `tools/tutorial_driver.gd` | Dev-only: Stage 1 autopilot and captions for the walkthrough clip |
| `assets/video` | `tutorial.ogv` and its poster, recorded from the driver |
| `assets/icons` | Original SVGs: full-colour HUD status icons, white-stroke touch buttons |
| `world/daylight.gd` | The sun rig (began as a Cube Trials copy) |
| `tests` | Standalone Godot `SceneTree` regression scripts |

## Commands

From `godot-base/` (two directories above this folder):

```bash
godot --headless --path . --import
godot --path . -- --game=dolces_adventure
godot --headless --path . --script res://games/dolces_adventure/tests/dolces_adventure_manifest_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_physics_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_rules_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_pests_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_records_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_chunks_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_stream_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_model_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_world_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_audio_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_stages_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_controls_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_hotseat_test.gd -- --game=all
godot --headless --path . --script res://games/dolces_adventure/tests/dolce_scene_test.gd -- --game=all
godot --path . --script res://games/dolces_adventure/tests/dolce_view_test.gd -- --game=all
godot --path . --script res://games/dolces_adventure/tests/dolce_scene_test.gd -- --game=all --dolce-test-chase
godot --path . -- --game=dolces_adventure --dolce-seed=42   # replay one seed
godot --path . --script res://games/dolces_adventure/tools/capture_art.gd -- --only=levels
godot --path . --script res://games/dolces_adventure/tools/capture_art.gd -- --only=hills
godot --path . --script res://games/dolces_adventure/tools/capture_art.gd -- --only=icon
```

Re-run `capture_art.gd` after changing a gate chunk, a biome's palette or its
props, so the level selector's stills match the game, and with `--only=icon`
after changing Dolce or the burger. The cover is staged in
`tools/cover_art.gd` and rendered by the host's `tools/render_covers.gd`. Re-record the walkthrough clip
after changing Stage 1, the HUD or the tutorial captions, using the host's
`tools\record_tutorials.ps1 -Godot <exe> -Games dolces_adventure -Variants solo -Quality 6`.

There are 15 game suites: 14 headless plus the rendered view suite. The extra
`--dolce-test-chase` command reruns the complete-scene suite under Chase.
The scene, hot-seat and view suites snapshot `store.cfg`, `achievements.cfg`,
`settings.cfg` and `dolces_adventure.cfg` and put them back, including Settings'
cached values and pending save timer. A new test that ends a run must do the same.

The scene suite uses test-only live-physics lookahead for all five complete
stages and a 2.25 km Backyard-to-Market run. Predictions deep-copy the model,
grid and pests; never mutate live food, Lunchboxes or body state. Its seeded
gameplay subclass is loaded at runtime after autoloads exist and only fixes
the normal constructor's ordinary seed and injects a clock for daily tests.
Daily UTC still uses the production seed mapping. The suite also plays daily
retries and a 2.25 km run, checking midnight results and preserved v1 records,
and a 2.46 km Hills run across every biome. The hot-seat suite reuses this
driver for real Daily/Hills/stage turns. After freeing gameplay, wait at least
0.1 real seconds before quitting so the audio thread can drain the music
playback. These helpers are excluded from exports; their clears are automated
evidence, not human/device/speaker QA.

`dolce_view_test.gd` requires a real window. Its optional
`--dolce-view-captures=<absolute directory>` writes rendered layout screenshots.
Load `gameplay.tscn` at runtime after autoloads exist: directly checking or
preloading `gameplay.gd` before then cannot resolve `Settings`.

A new or edited chunk must pass `dolce_chunks_test.gd`. If the validator
rejects it, widen or lower the chunk, never the validator: the validator is
the "always fair" pillar.

A test or a scripted run that can finish a run writes the player's real
`dolces_adventure.cfg` and `achievements.cfg`. Point `run_records.gd` at a
scratch path, or run Godot with `APPDATA` on Windows / `XDG_DATA_HOME` on Linux
set to a scratch directory, which gives it a throwaway `user://`. Set the
environment in every fresh shell; on Windows also set `LOCALAPPDATA` there.
Windows GUI-subsystem Godot executables need `Start-Process -Wait -PassThru`
and an exit-code check when used in a test runner; a bare invocation may not
wait. `README.md` has a PowerShell example.

The physics suite prints the measured jump limits. If a `run_state.gd`
constant changes, those numbers change, and so does what the chunk validator
accepts.

Run tests one at a time: framework tests share `user://`. Run the host's 16
framework suites with `--game=all` before calling a milestone done. They sweep
every game in the catalog, so this one is covered as soon as `game.gd` exists.

## Framework boundary

- Extend `GameShell`; do not build parallel menus, pause, results or scorecards.
- No game-to-game dependency: never preload a path under another game's folder.
  Copy and adapt a helper into this one, as `daylight.gd` was from Cube Trials.
- Batching, sculpting and trimming come from the host's
  `res://scripts/mesh_builder.gd`, which every game shares. A change there
  reaches them all, so keep what only Dolce needs in this folder, and run the
  host's `mesh_tools_test.gd` after touching it.
- Load game scripts by path with `preload` constants. Avoid `class_name`, so
  nothing here needs an `--import` to resolve and no global name collides.
- The manifest sets `uses_shell_round_rules = false`: the run ends when Dolce
  loses her last heart (or clears a stage). Only the final hot-seat turn calls
  the shell's normal `_end_round()` path; solo settles immediately.
- Use the framework's human turn setup and results cards, not a parallel
  multiplayer flow. No CPU, simultaneous play or split-screen.
- Every action and option key carries the `dolces_adventure_` prefix. Saved
  keys, achievement keys and `custom_user_dir_name` are permanent once shipped.
- Override `_set_reduced_motion_enabled` and `_set_intense_effects_enabled`
  with exact signatures and **call `super(value)`**; the framework sweeps check.

## Mechanics invariants (DESIGN §4–§6)

- `run_state.gd`, `pests.gd`, `chunk_library.gd` and `level_stream.gd` are
  `RefCounted` and touch **no autoload and no node**. Pass options in. They are
  what the headless tests exercise.
- The model steps at a fixed 120 Hz with an accumulator. Every tuning constant
  sits at the top of `run_state.gd`, so tests and the chunk validator quote
  the same numbers.
- The view may add decorative motion (ear flop, tail wag, squash) but never
  feeds back into the model.
- Terrain comes only from hand-authored chunks that pass
  `chunk_library.validate()`, never from free noise. The validator is pillar 2
  ("always fair") as code; widen a chunk, not the validator.
- Only the cast wears ink: Dolce, her outfit and the animal pests and gnome use
  the host's `scripts/miniature_detail.gd` ink. Scenery, food, the robo-vac and
  the hot sauce stay matte, so the cast stands out (`PestModels.finish_for()`).
- The vivid pink (`Art.PINK`) is hers: Dolce, her kennel and ball, her hearts and
  her menus. Scenery that wants pink wears `Art.PETAL`, so she stands out in every
  biome. Hearts are her lives, so heart particles mean one gained or a clear.
- She is drawn at 1.6 times her hit box's scale and turned towards the player.
  `dolce_model.gd` folds her ears and squashes her under a low block instead;
  never answer a clipping ear by touching `BODY_SIZE` or a chunk.
- A collar or harness is always worn. `HARNESS_PINK` must stay the first default
  in `STORE_ITEMS`: that is what an empty slot and an unknown id fall back to.
- Terrain and props are visual, but honest: a tile's drawn top is its physical
  surface, nothing stands in her lane, and a gap never looks like ground.
- Scenery is stamped from prefabs and trimmed to `Art.SIGHTLINES`. If a camera
  or the sun's path moves, move those with it, or holes will show. Portraits
  and the gallery turn, so they use untrimmed prefabs. A new prefab that a
  later biome needs belongs in that module's `warm_up()`.
- The camera only scrolls forward. Only a pit respawn lets go of its edge, and
  `_fall_in_pit()` does that itself: more steps can follow in the same frame, and
  the old edge would shove her off safe ground.
- One jump per ground contact; no double jump.
- Side is default; optional Chase is view-only. Both share Side's canonical
  physical left boundary. Read the camera enum with `Settings.tunable_choice()`.
- Solid diagonal tiles belong only to the Hills pool. Ordinary/Daily streams
  and fixed stage lists must stay unchanged. `Grid.surface_y()` is shared by
  collision, mesh/shadow rendering and essential rig contact alignment;
  that alignment stays enabled under reduced motion.
- Distance counts from the run's start point everywhere: score, best distance
  and reach achievements (owner decision, recorded in `TODO.md`).
- Assists (Auto-run, Kind pits, Game speed) never block achievements.
- A stage's clock is model time, so the game-speed assist never changes a
  clear time. A stage's chunk list is part of its records: editing one
  changes what every saved best time means.
- Daily UTC captures date/seed/record section in `_reset_round_state()`.
  Never read today's date again to label an active run, save results or
  build its share payload. Retries are unlimited; ordinary/stage and older
  daily sections must survive every save. Keep the v1 release artifacts frozen.
- Hot-seat states/streams are independent and share one captured course/date.
  Gate held inputs at handoff and again at activation. Rank visible whole
  metres or stage clear tenths, with shared ties and no score tie-break.
  Merge each turn's records/achievements and pay the shared wallet only once.
- Kind pits/Game speed are captured for the match; live Auto-run updates all
  seats. Capture each turn's outfit while active and freeze it after finishing.

## Accessibility

A new run event that makes a sound decides its caption in
`DolceAudio.cue_for()`, and `dolce_audio_test.gd` lists the events that must
have one. Dolce's look lives in `dolce_art.gd` (coat colours), `world/dolce_parts.gd`
(shapes and faces) and `world/dolce_model.gd` (proportions and poses). The owner
chose it (DESIGN §13.1); photos of the real dog may still change it.

Reduced motion removes ear flop, tail wag, blinking, squash, the somersault, HUD
hops, camera easing and cloud drift, but jump, fall and run must stay distinguishable. Intense effects off
means no screen shake and no white flashes; the i-frame blink is an opacity
pulse in either mode. Pests differ by silhouette, never by colour alone, and
the Full state changes both the model's shape and a HUD icon. Every meaningful
sound-only event gets an audio caption (DESIGN §9.5).
The music bed carries no gameplay information and needs no repeating caption;
use the shared Music/Master controls, never a parallel player/volume setting.

## Conventions

Tabs, static typing, `snake_case` and `_private_members`, `##` doc comments
that explain why, matching the host. Keep changes inside this folder unless a
generic framework capability is genuinely necessary, and then add data to
`GameManifest` rather than a game-name branch. Update `README.md`, `DESIGN.md`
and `TODO.md` in the same change as the behaviour they describe. When you
cannot run Godot 4.7 to verify a change, say so.
