# AGENTS.md — Tribeslide: Aether Frontier (0.13.0)

> Auto-loaded project instructions. **This file wins** when it conflicts with generic IDE/user rules. Follow **Documentation Maintenance**. Do not skip it.

## 0. Start here (every task)

1. Read **this file**, then `docs/CHANGELOG.md` Unreleased, then `docs/ARCHITECTURE.md`.
2. Open the matrix doc for the task (`SETTINGS.md`, `CONTROLS.md`, `PERKS.md`, `WORLD.md`, `TESTING.md`, …).
3. Read the files you will patch **before** editing. Prefer targeted edits over rewrites.
4. Ship **code + tests + docs + changelog** together. Leave `launch.bat play` → Main Menu → Single Player → `game.tscn` working.

**This repo uses `docs/` (lowercase).** Do **not** create `DOCS/SUMMARY.md`, `SCRATCHPAD.md`, `SBOM.md`, or `STYLE_GUIDE.md`. Status lives in `docs/CHANGELOG.md`. Architecture lives in `docs/ARCHITECTURE.md`.

**OS is Windows.** Use `launch.bat` and PowerShell. No `.git` yet — do not `git init` or commit unless the user asks.

---

## 1. Project Overview

Tribes-like skiing + jetpack + drone combat. **Godot 4.8 dev4 / Forward+**, GDScript, **no plugins**, physics **120 Hz**, custom headless runner (**no GUT/GdUnit**).

- **Entry:** `scenes/main_menu.tscn` (`scripts/main_menu.gd`) → Single Player → `scenes/game.tscn` (fallback `scenes/main.tscn`)
- **Autoloads (order matters):** `Settings` (`scripts/settings_manager.gd`, `user://settings.cfg`) → `GameState` (`scripts/game_state.gd`, `user://tribeslide_save.json`)
- **Audio:** `default_bus_layout.tres` → Master / Music / SFX (owned by Settings)
- **Godot:** `E:\GODOT\Godot_v4.8-dev4_win64*.exe`, or `%GODOT%` / `%GODOT_EXE%` (`where godot`). Console: `%GODOT_CONSOLE%` / `%GODOT_CONSOLE_EXE%`
- **Saves:** `%APPDATA%\Godot\app_userdata\TRIBESLIDE\` (`settings.cfg`, `tribeslide_save.json`) — delete to reset

---

## 2. Quick Commands

All via `launch.bat` (logs `launch.log`, writes short `.launch.lock` while running):

```bat
launch.bat              :: interactive menu
launch.bat play         :: windowed run (lands on Main Menu)
launch.bat editor       :: Godot editor
launch.bat test         :: headless tests — 701 tests, exit 0/1 (gate)
launch.bat check        :: headless --quit import/validate
launch.bat headless     :: headless run (CI)
launch.bat docs         :: print/open docs\README.md (GUI start; CI just prints)
launch.bat export       :: hints only until export_presets.cfg exists
launch.bat clean        :: nuke .godot\ for reimport
launch.bat help
```

Headless smoke (no launch.bat):

```bat
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" --quit-after 90
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" --scene res://scenes/game.tscn --quit-after 90
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" -s res://tests/check_main_menu.gd
```

`--verbose` / `-v` works on any launch.bat command. `launch.bat check` does **not** run `test_load.gd` (that file is absent). Menu/scene smoke is `tests/check_main_menu.gd`.

---

## 3. Repository Structure

```
AGENTS.md                      this playbook (agent source of truth)
AI_NOTES.md                    live multi-agent coordination scratchpad — claim files, log handoffs (not shipped, not parsed)
project.godot                  main_scene=main_menu.tscn, autoloads, input map, bus layout
default_env.tres / default_bus_layout.tres
assets/banner.jpg              menu bg COPY of WEBSITE/banner.jpg (1376x768) — keep duplicated
WEBSITE/                       landing art + web copy — source of banner.jpg
scenes/  main_menu.tscn, game.tscn, main.tscn (legacy fallback), player.tscn, enemy.tscn, enemy_health_bar.tscn, shrine.tscn, world.tscn
scripts/ settings_manager.gd, settings_panel.gd, changelog_panel.gd, game_version.gd, main_menu.gd, pause_menu.gd,
         game_state.gd, player.gd, enemy.gd, world.gd, shrine.gd, ui.gd, crosshair_draw.gd, fx.gd
docs/    README.md, ARCHITECTURE.md, API.md, CONTROLS.md, PERKS.md, WORLD.md,
         SETTINGS.md, DEVELOPMENT.md, TESTING.md, DESIGN.md, CHANGELOG.md
tests/   run_tests.gd (SUITES is a manual list) + test_*.gd (each exports run(ctx))
         check_main_menu.gd (standalone smoke — NOT in SUITES)
```

---

## 4. Hard rules (never)

- Do **not** add plugins, GUT, or GdUnit.
- Do **not** change `physics_ticks_per_second` (120) without re-tuning ski/jet.
- Do **not** move `WEBSITE/banner.jpg` into `assets/` — **copy** it, then `launch.bat check` / Godot `--import`. Never hand-edit import hashes.
- Do **not** rewrite whole `.tscn` files. Patch. Read first. Commit `*.uid`.
- Do **not** put `#` comment lines in `.tscn` files — the parser merges them into the previous property stream (`Condition !int_resources.has(id)`).
- Do **not** `print` in `_physics_process` / hot loops.
- Do **not** skip `SUITES` registration — tests are **not** auto-discovered.
- Do **not** invert W/S again (`player.gd` `inp.y = move_forward - move_back` is the 0.5.3 fix).
- Do **not** call `get_viewport_rect()` on a `CanvasLayer` — use `get_viewport().get_visible_rect()`.
- Do **not** set `directional_shadow_size` (invalid on 4.8) — use `blend_splits`.
- Do **not** refresh Settings widgets without `set_block_signals(true)` (boot save-spam bug).
- Do **not** assume autoloads exist inside `-s` test scripts — `load("res://scripts/....gd").new()`.
- Do **not** use Unix `ls -lt` — this is Windows (see §6).
- Do **not** hardcode the game version in `main_menu.gd` (the old `v0.4` bug). Read `GameVersion.current()` / `application/config/version`. Bump via §7.5.

---

## 5. Conventions

- **Engine:** Godot 4.8 Forward+, `config_version=5`.
- **Scenes:** text `.tscn` format 3, short UIDs (`uid://c8k2tribeslide_*`).
- **InputMap** lives in `project.godot` — editor restart required for those edits. Runtime rebinds: `Settings.controls.bindings` + `InputMap` at boot (`apply_controls`).
- **Single-writer files:** `project.godot`, `scenes/main_menu.tscn` / `game.tscn` / `main.tscn`, `default_env.tres`, `default_bus_layout.tres`, `scripts/settings_manager.gd`, `scripts/game_state.gd`. Check `.launch.lock` + mtimes before editing.
- **Tests:** `tests/test_<feature>.gd` with `func run(ctx):` and `ctx.assert_*`. Headless-safe: guard `DisplayServer` / `Viewport` / `get_tree().current_scene` null. Register the path in `tests/run_tests.gd` `SUITES`.
- **Style:** GDScript `snake_case`. Paths in GDScript use `res://...` with forward slashes.
- **Perk UI:** `ui.gd` `_refresh_redeem` still has a hardcoded perk-name list — update it (or tests) when adding perks. See `docs/PERKS.md` + `docs/DESIGN.md`.

---

## 6. Multi-agent hygiene

### 6.1 Model routing

- **Primary:** current orchestrator is `gpt-5.6-luna`.
- **Delegate:** for most substantial tasks, spawn at least one bounded, independent sidecar with `model="gpt-6-astra"` and `reasoning_effort="low"` when `multi_agent_v1` is available. Prefer review, exploration, docs, tests, or disjoint code slices.
- **Keep local:** tiny tasks, critical-path work, high-conflict single-writer files, or work without a safe split.
- **Integrate:** Luna reviews Astra output, resolves conflicts, runs checks/tests, updates docs/changelog, and owns final result.
- **Fallback:** if Astra or subagent tooling is unavailable, continue locally; never claim delegation that did not happen. This repo rule does not change global Codex defaults.
- **Communication:** `Caveman ULTRA` is default for agent updates/final responses. Keep code, exact errors, safety warnings, and irreversible-action confirmations unambiguous.

Two AIs may edit concurrently. `launch.bat` writes `.launch.lock` briefly — if present, read it and wait; do not kill Godot.

- **Safe in parallel:** `docs/` and `tests/` with **unique filenames**.
- **High-conflict:** `project.godot`, `scenes/*.tscn`, Settings, GameState — coordinate via `AI_NOTES.md` (live scratchpad: claim files, log handoffs) + `docs/CHANGELOG.md`.
- **Before touching scenes**, check mtimes:

```powershell
Get-ChildItem scenes, scripts, project.godot -Recurse -File |
  Sort-Object LastWriteTime -Descending |
  Select-Object -First 20 FullName, LastWriteTime
```

---

## 7. Documentation Maintenance — MANDATORY

> **No task is DONE until docs reflect the code.** Observable change → same patch updates docs.

### 7.1 When

After **any** of: features, fixes, refactors, renames, config/input/bus/env, tunables, assets, export, tests, workflow, **this file**.

If you think docs need no change, say why in the summary (e.g. "internal rename, no observable effect"). That is the exception.

### 7.2 What (matrix)

| Change type | Must update | Also check |
|---|---|---|
| **Agent workflow / commands / this file** | `AGENTS.md` + `docs/DEVELOPMENT.md` | `docs/TESTING.md`, `README.md` Run table |
| **Version bump / Patch Notes / changelog format** | `project.godot` `config/version` + `docs/CHANGELOG.md` (§7.5) | `README.md`, `AGENTS.md`, `tests/test_game_version.gd` |
| **New/removed scene, script, autoload, bus, env** | `docs/ARCHITECTURE.md` (Directory Map + Scene Graphs + Autoloads) + `docs/README.md` layout | `README.md`, `docs/API.md` |
| **Gameplay (ski/jet/shoot, speeds, caps, FOV, costs)** | `docs/ARCHITECTURE.md` tunables + `README.md` | `docs/CONTROLS.md`, `docs/PERKS.md`, `docs/WORLD.md`, `docs/ARSENAL_AND_ENEMIES.md` |
| **Guns / weapons / enemies (stats, AI, new variants)** | `docs/ARSENAL_AND_ENEMIES.md` (stats + version tracker) + `docs/WORLD.md` | `docs/ARCHITECTURE.md`, `docs/API.md`, `docs/CONTROLS.md` |
| **Input / bindings / sensitivity / invert / rebind** | `docs/CONTROLS.md` + `docs/SETTINGS.md` | `docs/ARCHITECTURE.md` Input Map |
| **Settings (Video/Audio/Controls, `settings.cfg`)** | `docs/SETTINGS.md` + `docs/ARCHITECTURE.md` Video table | `docs/CONTROLS.md`, `docs/API.md` |
| **Menu / Pause / UI / HUD** | `docs/ARCHITECTURE.md` scene graphs + `docs/CONTROLS.md` ESC hierarchy | `docs/API.md`, `README.md` |
| **Perks / save (`game_state.gd`, `tribeslide_save.json`)** | `docs/PERKS.md` + `docs/API.md` | `README.md`, `docs/ARCHITECTURE.md`, `docs/DESIGN.md` |
| **World / terrain / shrines / enemies / props** | `docs/WORLD.md` + `docs/ARCHITECTURE.md` | `docs/API.md` |
| **Public API / signals / saved schema** | `docs/API.md` | `docs/ARCHITECTURE.md`, `docs/SETTINGS.md` |
| **Tests / runner / `launch.bat`** | `docs/TESTING.md` + `docs/DEVELOPMENT.md` | `tests/README.md`, both READMEs |
| **Any user-visible behavior** | `README.md` + `docs/README.md` | `docs/CHANGELOG.md` |
| **Asset swap (`banner.jpg`, imports)** | `docs/ARCHITECTURE.md` Assets + `docs/DEVELOPMENT.md` | `docs/README.md` |

### 7.3 How

1. **Patch, don't drift:** root `README.md` = elevator + Run table; `docs/README.md` = full layout. Keep them aligned.
2. **CHANGELOG always:** Keep a Changelog. While working, bullets go under `## [Unreleased]`. On a version bump, follow **§7.5**. Cite files (e.g. `player.gd:166`).
3. **Be precise:** paths, scene nodes, bus names, `user://` paths, defaults. Prefer `res://scenes/game.tscn` over "the game scene".
4. **Version:** canonical number is `project.godot` `application/config/version` (now **0.13.0**). Menu Patch Notes parse `docs/CHANGELOG.md`. Headers on README/AGENTS/ARCHITECTURE should mention it — `test_game_version.gd` greps README + AGENTS.
5. **Verify:** `launch.bat check` and `launch.bat test` when relevant. Headless-load menu/game if you touched boot/settings/pause.

### 7.4 Definition of Done

- [ ] Imports/scripts clean (`launch.bat check` or headless `--quit` — no errors)
- [ ] Tests pass, or new `test_*.gd` added **and** registered in `SUITES` (`launch.bat test` exit 0)
- [ ] Docs patched per matrix
- [ ] `docs/CHANGELOG.md` entry added
- [ ] `README.md` + `docs/README.md` still accurate

Landing code without the doc delta leaves the repo broken for the next agent.

### 7.5 Version protocol (Keep a Changelog)

**Canonical version:** `project.godot` → `[application] config/version="X.Y.Z"`.
`scripts/game_version.gd` `current()` reads that. Main Menu `VersionLabel` and Patch Notes title use it. `docs/CHANGELOG.md` is what the modal displays.

**Semver for this repo**
- **PATCH** `0.5.x` — fixes, docs, agent rules, small menu/HUD
- **MINOR** `0.x.0` — player-facing systems (menu, settings, pause, weapons)
- **MAJOR** `1.0.0` — ship / save-break

**Every task**
1. Log under `## [Unreleased]` using `### Added` / `### Changed` / `### Fixed` / `### Removed` (never `### Updated` for new bullets).
2. If the change is user-visible **or** changes agent workflow **or** you already bumped docs headers: **promote Unreleased** to `## [X.Y.Z] - YYYY-MM-DD — Short title`, bump `config/version`, leave a fresh empty `## [Unreleased]` on top.
3. Put `X.Y.Z` in `README.md` and this file (the test greps both). Optionally ARCHITECTURE / docs/README headers.
4. Never write `v0.4` (or any raw `vX.Y.Z`) into `main_menu.gd`.

**Gate:** `tests/test_game_version.gd` fails when changelog latest semver ≠ `config/version`, when README/AGENTS omit the version, or when the menu hardcodes a stale string.

Parser also accepts legacy `## Unreleased — YYYY-MM-DD Title (0.5.3)` — do not add new entries in that form.

---

## 8. Definition of Done (short)

Code + tests + docs + changelog in one patch. Runnable: `launch.bat play` → Main Menu → Single Player → game.

---

## 9. Pitfalls (do not re-break)

| Symptom | Cause / fix |
|---|---|
| W moves back | Already fixed 0.5.3: `inp.y = move_forward - move_back` |
| ESC unreliable in SP | Pause: `_input` = Settings overlay only; `_unhandled_input` = pause toggle. Redeem close is `Player._input` + `set_input_as_handled()`. Both `game.tscn` **and** `main.tscn` need Pause CanvasLayer 20 |
| Boot spam `Settings saved` | `settings_panel._refresh_from_settings` must `set_block_signals(true)` |
| Headless crash on video apply | Guard `get_tree().current_scene == null` in `_apply_video_deferred` |
| New test never runs | Forgot `SUITES` in `tests/run_tests.gd` |
| `check_main_menu` not in 525 | Intentional — standalone `-s` smoke only |
| Body wraps the first-person view | `_set_camera_mode()` must toggle `body_rig.visible = third` (0.8.1) — hiding only the viewmodel left the 26-node pilot body around the camera. FP camera seats at `z -0.18`; body pose runs third-person only |
| `launch.bat test` prints `Identifier not found: GameState` / `Settings` | Expected under `-s`: autoloads are not bound when PackedScenes pull `player.gd`/`ui.gd`/`shrine.gd`/`pause_menu.gd`. Suites still PASS (they skip or only check nodes). Do not "fix" with GUT. Instantiate scripts via `load(...).new()`, not autoload names |
| Version test fails | You bumped docs but not `project.godot` `config/version`, or logged under Unreleased without promoting to `## [X.Y.Z]`, or README/AGENTS omit `X.Y.Z`. See §7.5 |
| Hills look flat | Fixed in 0.6.0 — `world.gd` builds a displaced 128×128 mesh (0.8.0) + matching trimesh collider. Do not regress to flat plane or detach collider from `get_height`. See `docs/WORLD.md` |
| Terrain vs physics mismatch | 0.6.0 derives mesh Y, trimesh collider and prop placement from the same `get_height` field — keep that single source |
| Ground reads flat/desolate again | 0.8.0 keeps it alive: `_terrain_tint` + `ARRAY_COLOR`, `SWAY_SHADER`/`_make_sway_material`, `spawn_ambient_wind()`, `_make_hill_mesh` + `EdgeSkirt`, `HillRubble`/`SnowDrifts`. Don't regress to one flat material |
| `detail_blend_mode` enum constant not found | `DETAIL_BLEND_MODE_*` is not exposed in this 4.8 build — set it numerically (`mat.set("detail_blend_mode", 3)` = MUL) like `_make_noise_material` does |
| `Parse Error: Cannot infer the type of X` | `var x := expr` over Variant operands (untyped params, `clamp`/`lerp` results in 4.8) is a hard error — annotate `var x: float = expr` |
| `.tscn` parse error `Condition !int_resources.has(id)` | A `#` comment line inside a `.tscn` poisons the next resource block — never add comments to scenes |

Coverage gaps (do not pretend they are tested): Pause/Menu not in runner (Settings has a source-contract suite `test_settings_panel.gd` but no runtime cfg round-trip); terrain gen needs physics; save file not isolated per test. Next: `test_settings_manager.gd`, `test_pause_flow.gd` (headless-detached).

---

## 10. References

- `docs/ARCHITECTURE.md` — engine / map / scene graphs (update first for structural changes)
- `docs/DEVELOPMENT.md` — workflow, tunables, export, headless debug
- `docs/TESTING.md` — suite + manual QA
- `docs/SETTINGS.md` — Video/Audio/Controls + `user://settings.cfg`
- `docs/API.md` — public script API
- `WEBSITE/` — do not move `banner.jpg`; copy to `assets/`
- `docs/CHANGELOG.md` — Keep a Changelog; in-game Patch Notes source

If this file conflicts with `docs/DEVELOPMENT.md` or `docs/ARCHITECTURE.md`, **align all three**. Do not let AGENTS.md drift.

---
*Lean playbook. Facts that belong in ARCHITECTURE stay there; this file is what agents must do.*
