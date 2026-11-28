# DEVELOPMENT — Workflow & Setup

## Setup (New Machine)

Agents: read root `AGENTS.md` first (commands, never-rules, doc matrix). This file is the human/dev workflow expansion.

1. Install Godot 4.8 dev4 (Forward+): drop `Godot_v4.8-dev4_win64*.exe` into `E:\GODOT\` (expected by launch.bat). Or set `GODOT` env:
```bat
set GODOT=E:\my\Godot.exe
launch.bat play
```
2. No packages to install. Open:
```bat
launch.bat editor
# or
"E:\GODOT\Godot_v4.8-dev4_win64.exe" -e --path "E:\GODOT\Tribeslide"
```
3. First open auto-imports `.godot\`. If `scenes/*.tscn` fails to load, check UIDs in `project.godot` vs `scenes/*.uid`.
4. Run game: `launch.bat play` (F5 in editor).

## Daily Commands

| Task | Command |
|---|---|
| Play | `launch.bat play` or `launch.bat` → 1 |
| Editor | `launch.bat editor` |
| Tests | `launch.bat test` |
| Lint-ish check | `launch.bat check` |
| Docs | `launch.bat docs` (opens `docs\README.md`; on CI/headless it prints the path) |
| Clean reimport | `launch.bat clean` then `launch.bat editor` |
| Verbose | append `--verbose` to any |

All commands log to `launch.log` + print.

## Project Conventions

- **Godot 4.8, Forward+, physics 120Hz.** Don't change `physics_ticks_per_second` without re-tuning ski.
- **Autoloads: Settings → GameState.** Settings reads `user://settings.cfg` (ConfigFile) before GameState’s `tribeslide_save.json`. Both `save_game()`/`save_settings()` are racy single-writer — batch where possible.
- **Buses:** `default_bus_layout.tres` → Master/Music/SFX. Never edit buses in Editor without re-exporting that file (otherwise headless misses them). Created/fixed via `_ensure_buses()` too.
- **Main scenes:** `main_menu.tscn` is entry, `game.tscn` is session, `main.tscn` legacy fallback — keep all three, Single Player tries `game.tscn` then `main.tscn`.
- **Assets vs WEBSITE:** `WEBSITE/banner.jpg` is source art (web landing). `assets/banner.jpg` is **copied** (not moved) for game menu `TextureRect` (1376×768, `uid://v8p3mx3x2ica`, `KEEP_ASPECT_COVERED` + dim). Duplicate keeps both imports (`f411...` assets vs `fada...` WEBSITE). After copying, run `Godot --import` or `launch.bat check` to regen `assets/banner.jpg.import` + `.godot/imported/`; don't hand-edit hash. If you update the banner, overwrite both and re-import.
- **Input map** in `project.godot` — edits need editor restart. Rebinds saved to `Settings.controls.bindings` + `InputMap` at boot (`apply_controls`).
- **Scenes** are hand-edited text `.tscn` (format 3). UIDs are short `uid://c8k2tribeslide_*`; commit `*.uid`.
- **No GUT/GdUnit** — custom runner `tests/run_tests.gd`.
- **Version:** `project.godot` `config/version` is canonical. Changelog is Keep a Changelog (`docs/CHANGELOG.md`). In-game Patch Notes parse it. See `AGENTS.md` §7.5. `tests/test_game_version.gd` fails on drift.

## Model Routing

`gpt-5.6-luna` owns current task and final integration. For most substantial tasks, use `multi_agent_v1` to delegate a bounded, independent sidecar to `gpt-6-astra` with `reasoning_effort="low"`. Prefer review, exploration, docs, tests, or disjoint code slices. Keep tiny, critical-path, and high-conflict work local. Luna reviews output, resolves conflicts, runs gates, and owns docs/changelog. If tool/model unavailable, continue locally and state fallback. `Caveman ULTRA` is default communication mode; preserve clarity in code, exact errors, safety warnings, and irreversible-action confirmations.

## Multi-AI Hygiene (You + Another AI)

This repo may have **two AIs editing concurrently** (you + teammate). Rules:

- **`.launch.lock`**: `launch.bat` writes it briefly. If you see it, wait or check contents before killing Godot.
- **Single-writer danger:** `project.godot`, `scenes/*.tscn` (`main_menu.tscn`/`game.tscn`/`main.tscn`), `default_env.tres`/`default_bus_layout.tres` — read before write, patch not overwrite. Prefer `append` or targeted edits. Check `.launch.lock` + scene mtimes before touching scenes:
```powershell
Get-ChildItem scenes, scripts, project.godot -Recurse -File |
  Sort-Object LastWriteTime -Descending |
  Select-Object -First 20 FullName, LastWriteTime
```
- **Scripts:** `game_state.gd` is perk-singleton — coordinate perk additions (see `docs/PERKS.md` adding-perk checklist, including `ui.gd` hardcoded name list).
- **Tests:** `tests/` is safe to expand in parallel — use unique filenames (`test_myfeature.gd`) and register in `run_tests.gd` `SUITES`.
- **Commit-ish:** No git repo yet (`git status` fails). If you add git, `.gitignore` should include `.godot/`, `launch.log`, `*.tmp`, `user://` saves. Do not `git init` unless asked.
- **Docs live in `docs/` (lowercase).** Do not create a parallel `DOCS/SUMMARY.md` / `SCRATCHPAD.md` tree — status is `docs/CHANGELOG.md`. Agent rules: `AGENTS.md`.
- **Communication:** Leave notes in `docs/CHANGELOG.md` (or `AI_NOTES.md` if created) if you change tunables (speeds, costs). Use compact handoffs; keep single-writer edits with Luna.

## Editing Guide

### Tunables to Try (`scripts/player.gd` header)
- Ski cap: `ski_speed_cap 42` → 50 feels arcade, 32 feels tactical.
- Slope boost: `slope_boost 38` → raise to 50 for steeper hills required.
- Jet: `jet_thrust 28`, drain `22`, regen `14+2.5*thrusters`.
- FOV: in `_physics_process` `target_fov = 75 + clamp(speed-9,0..30)*0.9 + (ski?4:0)` — clamp range controls speed illusion.
- Crosshair: `crosshair_draw.gd` line length 10/3, dot 1.3.

### Adding a Weapon
1. Extend `GameState.perk_defs` if tied to overcharge or new perk.
2. In `player.gd` `_try_shoot`, branch on `weapon_id` for damage/spread/fire_rate.
3. Visuals: swap `Gun.mesh` or add `MeshInstance3D` child under `Gun`. Preserve `Muzzle`/`EjectPort`; first-person tracers should use the optional `FX.tracer(..., follow_muzzle)` path so recoil does not disconnect the beam.

### Adding an Enemy Type
1. Duplicate `enemy.tscn` → `heavy.tscn`, change `max_health`, `move_speed`, `core_value`.
2. New script extends `enemy.gd` or duplicate with different `hover_height`/`shoot_cd`.
3. In `world.gd` `spawn_enemies`, weight random type.
4. Reuse `scenes/enemy_health_bar.tscn` for floating health UI; feed it with `set_health(current, max)` from the enemy script instead of coupling health math to HUD.

### Terrain
- 0.8.0: `world.gd` builds a 128×128 displaced mesh + matching `ConcavePolygonShape3D` trimesh collider (see `docs/WORLD.md`), biome-tinted with vertex AO (`_terrain_tint`), mounds tinted via `_make_hill_mesh` with rim rubble/drifts, `EdgeSkirt` apron on the border. Swap to `HeightMapShape3D` only if you outgrow the trimesh.
- Don't enable Gi yet (`gi_mode disabled`) — performance budget covers terrain + detail MultiMeshes + volumetric fog.

## Export

1. In editor: Project → Export → Add Windows Desktop preset → save.
2. `export_presets.cfg` appears in project root.
3. `launch.bat export` will then hint real commands, e.g.:
```bat
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" --export-release "Windows Desktop" builds/Tribeslide.exe
```
Add `builds/` to `.gitignore`. See Godot docs for `--export-pack` etc.

In-game Patch Notes reads `res://docs/CHANGELOG.md` via FileAccess. When you add an export preset, include `docs/CHANGELOG.md` (non-resource). If notes are blank in a shipped build, the filter dropped the markdown.

## Debugging Headlessly

Standalone menu/scene smoke (not in `run_tests.gd`):
```bat
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" -s res://tests/check_main_menu.gd
# checks InputMap bindings + main_menu/game loads headlessly
```

- Smoke load menus/game:
```bat
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" --quit-after 90  (or --quit on older brief runs)
# now lands on Main Menu; check [Settings] loaded/applied, no spam saves after 0.5 fix
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" --scene res://scenes/game.tscn --quit-after 90  (or --quit on older brief runs)
# Game + Pause: no get_viewport_rect / directional_shadow_size errors
```
- Check Settings file (PowerShell):
```powershell
Get-Content "$env:APPDATA\Godot\app_userdata\TRIBESLIDE\settings.cfg"
Get-Content "$env:APPDATA\Godot\app_userdata\TRIBESLIDE\tribeslide_save.json"
```
- `launch.bat check` = headless `--quit` import. It does **not** run a smoke script unless you add root `test_load.gd` (absent). Use `tests/check_main_menu.gd` for menu/scene smoke.

## When Stuck

- `.godot/` corrupted → `launch.bat clean`.
- Scene/UID load fail → check `main_menu.tscn` / `game.tscn` refs vs `*.uid`; `main.tscn` fallback still valid. Run `tests/check_main_menu.gd`.
- `tribeslide_save.json` / `settings.cfg` bugged → delete `user://*.json/cfg` (`%APPDATA%/Godot/app_userdata/TRIBESLIDE/`) or in-game `GameState.reset_progress()` / `Settings.reset_section("video")`.
- Settings spam saves on boot → ensure `settings_panel._refresh_from_settings` uses `set_block_signals(true)` (fixed).
- Another AI overwrote? Check file mtime (Windows):
```powershell
Get-ChildItem scenes, scripts -Recurse -File | Sort-Object LastWriteTime -Descending | Select-Object -First 15 FullName, LastWriteTime
```

## CI Idea (No CI Yet)

```bat
launch.bat test && echo PASS || echo FAIL
# gate on exit code 0
```

Extend with `launch.bat check` for import validation.
