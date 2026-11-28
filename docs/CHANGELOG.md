## Unreleased — 2026-09-02 Alien Mini-Drone Assets (Option B)

### Added
- `enemy.gd`: 50% spawn weight (`randf() < 0.5`) for `DroneAsset` (mini alien drone companion). Orbit: rotation every 3s (`TAU/3`), radius 1.6, height offset 1.2, emission cyan glow. Class-level `drone_node` + `drone_timer`. Guarded `look_at` with `is_inside_tree()`.
- Alien aesthetic: enemies = alien beings; flying drone = their asset

### Changed
- `enemy.gd`: added `is_inside_tree()` guard before `shoot_at_player()` (fixes prior error trace).

# Changelog — Tribeslide

All notable changes to this project are documented in this file.

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Versioning: `MAJOR.MINOR.PATCH` stored in **one place** — `project.godot` `[application] config/version`.
In-game **PATCH NOTES** (Main Menu) parses this file via `scripts/game_version.gd`.

## [Unreleased]

## [0.9.0] - 2026-11-28 — Gameplay Feel, Speed Lines & Combat Audio

### Added
- `scripts/speed_lines_draw.gd` + `scripts/ui.gd`: radial cyan/emerald perimeter speed lines (`SpeedLines`) that fade in above 18 m/s (~104 KPH) and react to skiing/jetting; sleek `SpeedBar` + live `MoveStateLabel` (`◢ SKIING`, `◢ MACH CARVING`, `▲ JETPACK THRUST`, `◇ AIRBORNE`) under KPH; pop-in `StyleCallout` banner (`show_style_callout`) for momentum kills and streaks.
- `scripts/fx.gd`: cached procedural `AudioStreamWAV` synthesizer (`FX.play_sfx(host, kind, pitch_scale, volume_db)` routed to `SFX` bus — `laser`, `hit`, `kill`, `explosion`, `land`, `jet`, `hurt`, `pickup`; headless & null-host safe); `FX.ski_carve_spray()` snow/ice rooster-tail bursts; `FX.heat_wisp()` rising hot-barrel wisps.
- `scripts/player.gd`: 0.12 s jump buffering (`jump_buffer_timer`) alongside coyote time for crisp hill-lip launches; `on_enemy_killed_by_player()` momentum & kill-streak reward (`AIRSHOT`, `HIGH-SPEED KILL`, `APEX AIRSHOT`, `DOUBLE/TRIPLE/RAMPAGE` with +1/+2 bonus cores and camera punch); tactile mouse-look weapon sway (`look_sway`); ski-carve snow spray + organic jetpack light flicker.
- `default_env.tres`: procedural ringed alien gas giant with atmospheric limb glow + high-altitude aurora shimmer in the sky shader.
- `tests/test_visual_fx.gd`: +16 contracts covering 0.9.0 FX/SFX null-host safety, `speed_lines_draw.gd`, jump buffering, `base_fov`, weapon sway, momentum kill rewards, HUD speed lines/callout, and ringed sky planet. Runner now **514 / 514**.

### Changed
- `scripts/player.gd`: `_apply_camera_fov()` now persists `base_fov` so dynamic speed/ski/jet FOV builds cleanly on top of the user's Settings FOV instead of resetting to 75°.
- `scripts/fx.gd`: `explosion()` adds a white-hot inner flash core and dynamically tilted shockwave ring.
- `scripts/enemy.gd`: hits add a brief chassis squash-bounce on `body_mesh`; death notifies `player.on_enemy_killed_by_player()` and plays procedural `explosion` SFX.
- `scripts/ui.gd`: Jet Energy bar pulses amber/red when <20% while jetting; `AmmoPanel` border warms with weapon heat.
- `project.godot` `config/version` 0.8.1 → 0.9.0; version headers & test counts (498→514) synced across `README.md`, `AGENTS.md`, `docs/README.md`, `docs/ARCHITECTURE.md`, `docs/API.md`, `docs/CONTROLS.md`, `docs/TESTING.md`, `tests/README.md`.

## [0.8.1] - 2026-09-12 — First-Person Body & Camera Fix

### Fixed
- `scripts/player.gd` `_set_camera_mode()`: first person now hides the whole third-person pilot body (`BodyRig` — chest, helmet/visor, shoulders, backpack, jet pods, core, fins, third-person rifle; 26 nodes) instead of leaving it wrapped around the camera; only the rifle + glove-arm viewmodel (`Head/Camera3D/Gun`) stays visible. The body rig is posed (lean / air stance / crouch squash) only while the chase camera is active.
- `scripts/player.gd` `_process()`: the first-person camera seats 0.18 m ahead of the body centre (`Vector3(0.0, 0.0, -0.18)` + juice offsets), so it never sits inside body geometry; trauma / land-dip / speed-bob still layer on top.

### Changed
- `tests/test_camera_mode.gd`: runtime-wiring suite +3 contracts (FP hides `body_rig`, body pose third-person-only, FP camera seat offset). Runner **498 / 498**.
- `project.godot` `config/version` 0.8.0 → 0.8.1; version headers in `README.md`, `AGENTS.md`, `docs/README.md`, `docs/ARCHITECTURE.md`, `docs/API.md`, `docs/CONTROLS.md`, `docs/SETTINGS.md`; counts 495→498 in `docs/TESTING.md` + `tests/README.md`.

## [0.8.0] - 2026-09-12 — Living Frontier Ground, Drone V2 & Enemy Name Tags

### Added
- `scripts/world.gd` — living-ground pass: `_terrain_tint(x, z, ny, ao)` bakes per-vertex `ARRAY_COLOR` biome tinting (snow / rock on steep walls / teal aether lichen in low noise-rich basins; patch noise seed 4242; laplacian vertex AO) onto the 96→128 subdivided mesh; `spawn_ambient_wind()` runs two world-space wind layers that follow the player (`SnowDrift` 720 motes + `WindGusts` 90 streaks, `fixed_fps 30`); `SWAY_SHADER` + `_make_sway_material()` make frost fronds (792) and glow reeds (120) sway and pulse; `_biased_point()` biases the denser scatter toward the play space (boulders 30, rocks 320, ice shards 150, aether moss 216, wreck plates 70 / beams 34, frost spires 26, 3 collidable glacial ice arches, 8 reed accent lights on moss beds).
- `scripts/world.gd` — seamless-surface pass: mounds rebuild through `_make_hill_mesh()` carrying the terrain's own biome tint + shared `hill_mat`; `_build_edge_skirt()` adds a 45 m apron ring around the 1800 m border (same material, tint fading to dark); terrain + mounds gain a procedural normal map (`NoiseTexture2D.as_normal_map`) and a remapped second noise detail layer; `HillRubble` (5/mound) + `SnowDrifts` (3/mound) bridge the mound/terrain intersections (rim rng seed 777 — the 2026 layout is untouched).
- `tests/test_visual_fx.gd` — `VisualFX: living ground contract` suite grows to 27 source contracts (tint / vertex AO / normals / detail layer / edge skirt / wind / sway / moss / spires / arches / rubble / drifts). Runner now **495 / 495** (10 suites).
- `scripts/enemy_v2.gd` + `scenes/enemy_v2.tscn`: heavy **Drone V2** variant (`extends enemy.gd`, group `enemy`, layer 4, bigger 0.7 sphere). 110 HP, speed 11, hover 7, 16 dmg, 9 cores, 0.7 s telegraph, 1.25× scale, twin-eye violet/orange silhouette, and a 3-round burst volley (`BURST_ROUNDS`) instead of the single shot.
- `scripts/world.gd`: `@export var enemy_v2_weight := 0.25` — `_spawn_one_enemy()` spawns `enemy_v2.tscn` on a 1-in-4 weighted flip (respawns included; both variants share the `enemy` group, so the 14-drone pool and `on_enemy_killed` logic are unchanged).
- Enemy **name tags**: `scenes/enemy_health_bar.tscn` gains a billboard `NameTag` Label3D above the bar and `scripts/enemy_health_bar.gd` exposes `set_name_tag(text)`; the percent `Label` is now percent-only. `enemy.gd` generates a per-enemy callsign on spawn (`DRONE VX-42`, V2: `DRONE V2 VK-07`) via new `display_name` / `callsign_prefix` exports.
- `tests/test_enemy_v2.gd` (registered in `SUITES`): V2 scene/inheritance/stat contracts, world spawn-weight greps, name-tag element + API contracts.

### Changed
- `scripts/world.gd` — terrain mesh 96×96 → 128×128 (trimesh rebuilt from the same arrays), noise uv scale 12 → 16; existing 2026 detail scatter raised and center-biased; `_make_noise_material()` gains optional `normal_scale` + `detail` layers (existing calls unchanged).
- `scripts/player.gd` + `scripts/fx.gd`: Aether Repeater fire tune — recoil is now a compact capped rearward impulse, first-person shots confirm the muzzle's path to the camera-selected target, the 60 ms beam pulse follows `Muzzle`, and energy-cell ejection uses `EjectPort`.
- `project.godot` `config/version` 0.7.0 → 0.8.0; version headers in `README.md`, `AGENTS.md`, `docs/README.md`, `docs/ARCHITECTURE.md`, `docs/API.md`.
- Docs aligned to 0.8.0: `docs/WORLD.md` (Terrain / Liveliness / Details / Determinism / Tests), `docs/DESIGN.md` biome contract, `docs/DEVELOPMENT.md` terrain notes, `docs/TESTING.md` + `tests/README.md` (counts 416→495, 10 suites).
- `scripts/enemy.gd`: `CHARGE_TIME` const and the hardcoded `12` shot damage became `@export var charge_time` / `@export var shot_damage` so variants tune via scene exports; twin-eye variants share the per-instance eye material duplicate (`eye_extra`) so the charge telegraph drives both eyes.
- `docs/WORLD.md` (Enemies), `docs/ARCHITECTURE.md`, `docs/API.md`, `README.md`, `docs/README.md` document V2 stats, spawn weighting, and name tags.

### Fixed
- `tests/test_camera_mode.gd`: `toggle_camera defaults to V` assertion only matched `"physical_keycode": 86` (spaced) — Godot serializes `"physical_keycode":86`, so the check failed on a correct `project.godot`; both spellings now accepted.

## [0.7.0] - 2026-09-12 — Third-Person Camera + Pilot

### Added
- `project.godot` `toggle_camera` action (default physical `V`) with Settings rebind support; `controls.camera_mode` persists First Person / Third Person startup choice.
- `player.gd` collision-aware over-shoulder `ThirdPersonCamera`, active-camera crosshair/shooting, mode-specific muzzle FX, and camera switching.
- `scenes/player.tscn` armored pilot presentation: helmet/visor, shoulders, arms, backpack, twin jet pods, glowing core, fins, shadows, and third-person rifle.
- `tests/test_camera_mode.gd` source contracts for input, settings, camera wiring, crosshair routing, and pilot geometry.

### Changed
- `docs/CONTROLS.md`, `docs/SETTINGS.md`, `docs/ARCHITECTURE.md`, `docs/API.md`, `README.md`, and `docs/README.md` document camera modes and pilot presentation.

## [0.6.2] - 2026-09-12 — Floating Enemy Readability + Settings Polish

### Added
- `scenes/enemy_health_bar.tscn` + `scripts/enemy_health_bar.gd`: reusable billboard health-bar element with independent background, fill, highlight, and label layers. `set_health(current, maximum)` keeps rendering separate from enemy AI and shifts the fill green → amber → red.
- `scripts/settings_panel.gd` — settings restyle: card sections (DISPLAY / QUALITY / ATMOSPHERE / QUALITY PRESETS), switch-style `CheckButton` toggles with description lines, styled `TabContainer`/buttons/sliders, header shows the live game version, active preset highlighted (`_refresh_preset_buttons`).
- `Settings` `video.fog_density` (0.001–0.012, default 0.003) → `Environment.fog_density`; panel exposes `FogDensitySlider`/`FogDensityLab` under DISTANCE FOG, MAX EVERYTHING pushes 0.012.
- `tests/test_settings_panel.gd` (registered in `SUITES`) — fog toggle/density wiring, node-name refresh contract, preset highlight, `Settings` auto-apply hook; runner gains 31 checks.

### Changed
- `scenes/enemy.tscn` + `scripts/enemy.gd`: enhanced floating drone silhouette with rotating flight hardware, outer ring, side stabilizers, and fins; every drone now displays a separate `DRONE %` health bar updated on spawn and damage.
- `tests/test_visual_fx.gd`: added contracts for floating hardware, health-bar scene elements, and the enemy-to-bar update path. Runner now **416 / 416** (8 suites).
- `README.md`, `docs/README.md`, `docs/ARCHITECTURE.md`, `docs/WORLD.md`, `docs/API.md`, `docs/DEVELOPMENT.md`, `docs/TESTING.md`, and `tests/README.md` document the reusable enemy health-bar workflow and 0.6.2 behavior.
- `settings_panel.gd` — ATMOSPHERE toggles relabeled with subtitles: DISTANCE FOG (depth haze + density slider), VOLUMETRIC FOG (light shafts), BLOOM / GLOW; AUDIO / CONTROLS tabs use the same card styling (`CheckButton` mute/invert, styled rebind buttons).

### Fixed
- Fog/glow/brightness/shadow toggles set in the Main Menu never reached `game.tscn` (no `WorldEnvironment` there — they only applied after an in-game nudge): `Settings` now re-applies video via a `node_added` hook whenever a `WorldEnvironment`/`DirectionalLight3D` enters the tree, and `_apply_video_deferred` applies to every `WorldEnvironment` instead of the first `find_child`.
- `docs/SETTINGS.md` video table was missing the `fog_enabled` row (0.6.0 drift) — both fog keys documented; `docs/API.md` gains the `fog_density`/auto-apply signatures and the panel refresh contract.

## [0.6.1] - 2026-09-12 — Aether Repeater Rifle Viewmodel

### Changed
- `scenes/player.tscn`: rebuilt the first-person Aether Repeater into a substantially thicker rifle silhouette with a widened receiver, stock/cheek rest, energy magazine, trigger guard, top rail, front/rear sights, handguard bands, cooling ribs, side plates, charging handle, and ejection detail. Existing `Muzzle` and `EjectPort` marker paths remain compatible with `scripts/player.gd` fire FX.
- `tests/test_visual_fx.gd`: added a source-level contract for the layered rifle geometry and preserved firing markers.
- Docs aligned to 0.6.1: `README.md`, `docs/README.md`, `docs/ARCHITECTURE.md`, `docs/CONTROLS.md`, `docs/API.md` version references (fixes `tests/test_game_version.gd` README gate).

## [0.6.0] - 2026-09-12 — Visual Overhaul

### Added
- `scripts/fx.gd` — shared combat "juice" library (static, autoload-free, headless-safe). Pure helpers `heat_color()` / `trauma_offset()` / `crosshair_gap()` plus spawners: `muzzle_flash` (additive star + glow core + omni pop), `tracer` beams, `impact` (enemy discharge vs world sparks + dust + scorch decal), `explosion` (blast core + shock ring + smoke + debris + light), `debris`, `vent_shard` (ejected energy cell), `damage_number` (floating Label3D), `particle_burst`.
- `scenes/player.tscn` — detailed first-person kit: Aether Repeater viewmodel (receiver/barrel/magazine/rails/sights parts), `ViewArms` gloved arms, `BodyRig` third-person body (chest/legs/boots/skis + trim), `Muzzle`/`EjectPort` markers, `HeatVents` emissive plate.
- `player.gd` — ADS aim (`aim_blend` blends hip→sight pose, spread ×0.4), camera juice (trauma shake, landing dip, speed bob, turn roll), recoil pitch kick, heat-vent glow ramp, body-rig lean/crouch squash. Fire juice: heat-tinted muzzle flash, energy-cell ejection, tracer, impact FX, damage numbers. Landing snow-poof burst (`_update_landing`).
- `enemy.gd` + `scenes/enemy.tscn` — upgraded drone (gyro rings, under-wing pods, antenna + tip light, eye halo, glow disc) with `CHARGE_TIME = 0.55` windup telegraph (`_update_telegraph`: gyro spin-up, eye flare, forward lean), recoil kick, <40% HP smoke trail, tracer + muzzle flash on shoot, explosion + debris on death, HUD kill marker.
- `world.gd` — real displaced terrain: 96×96 mesh follows `get_height()`, analytic normals, `ConcavePolygonShape3D` trimesh collider from the same vertex data; hills snapped onto the surface. New `spawn_environment_details()` (seed 2026): 24 collidable boulders, 190-rock field + 96 ice shards + 440 frost fronds (40 clusters) + 60 glow reeds + 50 wreck plates + 26 wreck beams via `MultiMesh`, 5 reed accent lights, half-buried crashed hull landmark at (300, -360) with colliders + glowing reactor leak. Procedural noise/emission materials (`_make_noise_material`), terrain-safe spawn (`_lift_player_above_terrain`).
- `default_env.tres` — post-processing overhaul: procedural sky shader (gradient zenith/horizon/dusk + twinkling stars + dual aurora bands + sun disk/halo), sky ambient + sky reflections, SSAO (1.4/1.8), SSR (48 steps), glow levels 1–7 + HDR bloom, filmic tonemap 1.05, color grading (contrast 1.06 / saturation 1.18), sun-aware fog + volumetric fog.
- `scenes/game.tscn` + `scenes/main.tscn` — `FillLight` rim DirectionalLight3D, sun `light_angular_distance 0.6` + `light_volumetric_fog_energy 1.6`, shadow blend splits + 420 m max distance, player spawn raised y 8→20.
- `tests/test_visual_fx.gd` (registered in `SUITES`) — fx.gd null-host no-ops, heat ramp, trauma bounds, crosshair contract, HUD/player/enemy/world/env/scene wiring greps, `.tscn` comment-poison invariant. Runner now **355 / 355**.

### Changed
- `scripts/ui.gd` — modern HUD: card-styled health/energy with title, radial vignette with red damage heartbeat (`hit_flash(dir_angle)` direction blip), ammo card with heat gauge + state text, reactive crosshair feed (`_feed_crosshair`: mirrored spread + ray lock-on), `hitmarker(kill)` markers, core-count punch tween, slide-up messages, pop-in Redeem panel, slam-in death panel.
- `scripts/crosshair_draw.gd` — reactive crosshair: spread-reactive gap, heat ring + tint, ADS corner ticks, lock-on tint, hit/kill X markers, damage-direction arc.
- `docs/*`, `README.md`, `AGENTS.md` — 0.6.0 documentation pass (world/sky/combat/HUD), test count 270→355.

### Fixed
- Flat terrain: `world.gd` displacement stub replaced with a real heightfield mesh + matching trimesh collider (visuals now match physics; see `docs/WORLD.md`).
- `ui.gd` was missing `hitmarker()` while `player.gd` already called `hud.hitmarker(false)` (silent error per enemy hit) — implemented with hit/kill variants.
- Player spawn could start inside displaced hills — scene spawns raised (`y=20`) + `World._lift_player_above_terrain()`.

## [0.5.6] - 2026-09-12 — Agent Routing Policy

### Changed
- `AGENTS.md` now routes substantial independent work to `gpt-6-astra` at low reasoning when available, with `gpt-5.6-luna` owning integration, validation, docs, changelog, and final result.
- `AGENTS.md`, `docs/DEVELOPMENT.md`, `README.md`, and `docs/README.md` document concurrent-agent hygiene and default `Caveman ULTRA` communication.

## [0.5.5] - 2026-09-02 — Patch Notes Modal

### Added
- Main Menu `PATCH NOTES` button (`BtnChangelog`) opens a 780×560 overlay (`scripts/changelog_panel.gd`) that renders `docs/CHANGELOG.md` as BBCode. `ESC` closes notes before Settings. Named buttons: `BtnSingle` / `BtnMulti` / `BtnSettings` / `BtnChangelog` / `BtnQuit`.
- `scripts/game_version.gd` — `current()` reads `application/config/version`; parser accepts Keep a Changelog `## [X.Y.Z] - YYYY-MM-DD` plus legacy `## Unreleased — date Title (X.Y.Z)` headings.
- `tests/test_game_version.gd` (registered in `SUITES`) — fails if ProjectSettings version ≠ latest changelog semver, if README/AGENTS omit the version, or if `main_menu.gd` hardcodes `v0.4`. Suite brings runner to **270 / 270**.

### Changed
- `project.godot` now has `config/version="0.5.5"` (canonical). Menu subtitle `VersionLabel` reads it — no more stale `v0.4`.
- `docs/CHANGELOG.md` switched to Keep a Changelog headings going forward (`## [Unreleased]` then `## [X.Y.Z] - date — title`). Older 0.5.3-and-below headings kept as-is (parser still reads them).
- `AGENTS.md` §7.5 Version protocol: bump `config/version`, promote Unreleased → `[X.Y.Z]`, never hardcode the menu version.

## [0.5.4] - 2026-09-02 — Agent Playbook + Docs Accuracy

### Changed
- `AGENTS.md` rewritten as a Windows-first agent playbook (0.5.4): start-here order, hard never-rules, pitfalls table, `docs/` vs generic `DOCS/` override, full `launch.bat` command list (`docs`/`export`/`help`), PowerShell mtime instead of `ls -lt`, `SUITES` registration, no-git note.
- `docs/DEVELOPMENT.md` Multi-AI mtime + save-file peek are PowerShell (no `ls`/`cat`); points agents at `AGENTS.md` first; `launch.bat check` documented as `--quit` only.
- `docs/TESTING.md` + `AGENTS.md` §9: `launch.bat test` stderr `Identifier not found: GameState`/`Settings` during PackedScene loads is expected under `-s` (autoloads unbound); 236/236 still PASS.
- `tests/README.md` expected count 142 → 236; notes `check_main_menu.gd` is standalone / not in `SUITES`.
- `README.md` + `docs/README.md` index `AGENTS.md` + `SETTINGS.md`; version 0.5.4.
- `docs/ARCHITECTURE.md` Directory Map includes root `AGENTS.md`.
- `docs/WORLD.md` world tone: "Frontier frozen — alien earth hybrid" (earth terrain + alien atmosphere: teal-blue volumetric fog, cyan glow, dark space bg, sun directional light). `ARCHITECTURE.md` references.

## Unreleased — 2026-09-02 Single-Player Fixes (0.5.3)

### Fixed
- `player.gd:166` `inp.y = move_back - move_forward` → `move_forward - move_back` (W/S were reversed; `wish_dir = fwd*inp.y + right*inp.x` now correct; W=+f, S=-f).
- `pause_menu.gd` single-player ESC now reliable: split `_input` (Settings overlay only) + `_unhandled_input` (pause toggle via `_handle_pause`) with `PROCESS_MODE_ALWAYS` + `set_process_unhandled_input(true)` + `is_input_handled()` guard, so `player._input` redeem-close (handled) wins and Pause only toggles when not handled/not redeem/not dead.
- `scenes/main.tscn` now also has `Pause` CanvasLayer 20 (was only in `game.tscn` fallback gap; both scenes now pause).

### Updated
- `docs/CONTROLS.md` ESC hierarchy to `Settings(_input) → Redeem(Player._input handled) → Pause(_unhandled_input)` + W/S fix note.
- `docs/ARCHITECTURE.md` Script Flow / Input Map / Known Gaps + `main.tscn` now has Pause + Player wish_dir note.
- `docs/API.md` PauseMenu split-input + Player W/S fix.

## Unreleased — 2026-09-02 Ultra Docs Audit (0.5.2)

### Updated
- Docs: `TESTING.md` corrected 87→236, documented 5 `run_tests.gd` suites + orphan `check_main_menu.gd` standalone smoke; clarified `SUITES` manual list and Settings/Pause/Menu blind spot TODO.
- Docs: `README.md`+`docs/README.md` added `launch.bat docs/headless` commands and SETTINGS/WEBSITE rows.
- Docs: `DEVELOPMENT.md` added `.gitignore` template, `check_main_menu` smoke, and multi-AI lock note for `main_menu.tscn`/`game.tscn`.
- Docs: `ARCHITECTURE.md` Coverage TODO (Settings/Pause/Menu, ui.gd hardcode list, terrain stub).
- Docs: `API.md` added `WEBSITE` section + headless guard note.
- Docs: `CONTROLS.md` added ESC hierarchy diagram.
- Docs: new `SETTINGS.md` focused Video/Audio/Controls table + lifecycle (user:// path, deferred video, rebind flow).
- Docs: `WORLD.md` clarified "flat + hill colliders only".

## Unreleased — 2026-09-02 Banner Menu Background (0.5.1)

### Added
- `WEBSITE/` promo art suite: `promo_dogfight.jpg` (aerial combat dogfight), `promo_shrine.jpg` (ancient Aether beacon), and `promo_mach_ski.jpg` (Mach 5 slope skiing) with interactive gallery thumbnail selector.
- `assets/banner.jpg` (1376×768 JPEG, 795KB, `uid://v8p3mx3x2ica`) — main-menu background **copied from** `WEBSITE/banner.jpg` (`uid://dpw32a2e4c7we`) for use as `TextureRect` in `main_menu.gd`. Duplicate keeps web source intact. Import via `Godot --import` creates separate `.godot/imported/banner.jpg-f411...` (assets) vs `fada...` (WEBSITE).

### Changed
- `scripts/main_menu.gd`: `BG` `ColorRect` → `TextureRect` `res://assets/banner.jpg` (`EXPAND_IGNORE_SIZE` + `STRETCH_KEEP_ASPECT_COVERED`, `modulate` pulse 1.0↔0.88), added `BGDim` (alpha 0.58→0.75 on Settings) + `BGGradient` (0.32) for readability; `_start_bg_anim()` / `_open_settings()` / `_close_settings()` now handle `TextureRect` vs fallback `ColorRect`.
- Docs: `ARCHITECTURE.md` (directory map + scene graph + Assets section), `docs/README.md` (layout + art line), `README.md` (menu bullet), `docs/API.md` (MainMenu background), `docs/DEVELOPMENT.md` (asset duplicaton + re-import).

## Unreleased — 2026-09-02 Menu + Settings + Pause (0.5)

### Added
- `scenes/main_menu.tscn` + `scripts/main_menu.gd` — entry now `main_menu.tscn`: Single Player → `game.tscn` (built Tribeslide), Multiplayer toast placeholder (`MULTIPLAYER — Frontier sync not yet linked`), Settings overlay, Quit, pulse bg, toast.
- `scenes/game.tscn` — new single-player session (Game: WorldEnvironment+Light+World+Player+UI+Pause, layers 10/20) — Single Player target, `main.tscn` kept as fallback.
- `scripts/settings_manager.gd` (autoload `Settings` first) + `default_bus_layout.tres` (Master/Music/SFX) + `user://settings.cfg` — functional Video/Audio/Controls: Resolution/WindowMode/VSync/MSAA/MaxFPS/FOV/Shadows/Fog/Glow/Brightness (DisplayServer/Viewport/Environment/Light/Engine/Camera), Master/Music/SFX volumes (`AudioServer`), sens/invert/bindings (`InputMap` + `bindings` dict). Deferred fog/glow/brightness/shadows/fov, headless guard, `reset_section`.
- `scripts/settings_panel.gd` — reusable Panel 780×560 TabContainer Video/Audio/Controls: OptionButton/CheckBox/HSlider with `set_block_signals` (no spam), live `Settings.set_s`, rebind flow (REBIND→PRESS KEY, 5s timeout, ESC cancel, mouse for shoot/aim, save to `bindings`), reset, WAV test tones.
- `scripts/pause_menu.gd` — CanvasLayer `PROCESS_MODE_ALWAYS` layer 20: `ESC` pause (`get_tree().paused`+Dim+PausePanel), guards redeem open/dead/rebinding, Resume/Settings/Quit to Menu (→ `main_menu.tscn`), reuses SettingsPanel.
- Patches: `player.gd` Settings sens/invert/fov + `setting_changed` signal + `ui_cancel` → Pause ownership + click recapture guard; `ui.gd` `toggle_redeem` guards `get_tree().paused`; `settings_manager` shadow fix (no `directional_shadow_size`), viewport centering.
- Docs: `ARCHITECTURE.md` (Settings/Pause/Menu, bus, flow, video table), `API.md` (Settings/Panel/Pause/MainMenu), `CONTROLS.md` (Menu/Pause/rebind/sens), `README.md`+`docs/README.md` (0.5 menu entry).
- Tests: `tests/check_main_menu.gd` (menu bindings + scene load, headless).

### Changed
- `project.godot` `main_scene` `main.tscn`→`main_menu.tscn`, added `Settings` before `GameState`, `buses/default_bus_layout`.
- `README.md` (root 45→~50 lines) now mentions Main Menu / Settings functional / Pause.

### Fixed
- Import spam: `settings_panel._refresh_from_settings` now blocks signals (was 6 extra `Settings saved` on menu boot).
- `pause_menu.gd` `get_viewport_rect()` not on CanvasLayer → `get_viewport().get_visible_rect()`.
- `settings_manager` `directional_shadow_size` invalid on 4.8 → `blend_splits`.
- Headless `Settings._apply_video_deferred` guards `get_tree().current_scene` null.

## 2026-09-02 — Docs + WEBSITE batch (other AI)

- `WEBSITE/` landing + physicsCanvas + perk matrix.
- `launch.bat` unified launcher (+`.launch.lock` co-op).
- `docs/` suite + `tests/` 5 suites.

## 2026-09-02 — Initial prototype

- Scenes: `main`, `player`, `enemy`, `shrine`, `world` (1800 terrain, 55 hills, 5 shrines, 14 drones, 35 pillars, 50 crystals).
- Scripts: `game_state` (6 perks), `player` (ski/jet/shoot), `enemy`, `world`, `shrine`, `ui`, `crosshair_draw`.
- Config: 4.8 Forward+, 120Hz, `default_env.tres`.

---

## How to log

Keep a Changelog. **Do not rewrite older entries.**

While working, prepend bullets under `## [Unreleased]`:

```md
## [Unreleased]
### Added
- `file.gd:line` what and why
### Changed
- …
### Fixed
- …
### Removed
- …
```

When you **bump the version** (required for anything the menu Patch Notes or a player could notice, plus agent-workflow changes):

1. Set `project.godot` `[application] config/version="X.Y.Z"` — this is the only canonical number.
2. Rename the Unreleased block to `## [X.Y.Z] - YYYY-MM-DD — Short title` (ISO date, em dash before title).
3. Leave a fresh empty `## [Unreleased]` on top.
4. Mention `X.Y.Z` in `README.md` and `AGENTS.md` (the version test greps both).
5. Do **not** hardcode `vX.Y.Z` in `main_menu.gd` — use `GameVersion.current()`.

`tests/test_game_version.gd` is the gate. See `AGENTS.md` §7.5.

Older headings like `## Unreleased — YYYY-MM-DD Title (0.5.3)` are still parsed; do not use that form for new entries.
