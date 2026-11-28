# TESTING — Suite & QA

## Headless Suite

Zero dependencies (no GUT). Pure GDScript, runs with `--headless`.

### Run

```bat
launch.bat test
# equivalent:
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" -s res://tests/run_tests.gd
```

Expected:

```
=== TRIBESLIDE TEST RUNNER ===
[Suite GameState]  ...
[Suite PlayerMath] ...
[Suite Enemy] ...
[Suite World] ...
[Suite Shrine] ...
=== SUMMARY === Passed: 701 / 701
Exit code 0 on pass, 1 on fail.
```

`launch.bat test` respects `GODOT_CONSOLE` detection and logs to `launch.log`.

### Structure

```
tests/
  run_tests.gd        # SceneTree runner + TestCtx asserts
  test_game_state.gd  # GameState economics, derived stats, save (102 assertions)
  test_player_math.gd # slope, caps, FOV, jet math pure (45)
  test_enemy.gd       # damage, death, shoot params (34)
  test_enemy_v2.gd    # 0.8.0: V2 scene/inheritance/stats, spawn weight grep, name tags (35)
  test_world.gd       # get_height, spawn ranges (33)
  test_shrine.gd      # heal, afford, near check (22)
  test_game_version.gd # config/version ↔ CHANGELOG ↔ README/AGENTS, parser fixture, no stale v0.4
  test_visual_fx.gd   # 0.6.0–0.8.0: FX/HUD/viewmodel/muzzle-fire/floating-enemy contracts, living-ground + seamless-terrain contracts, and .tscn comment-poison invariant
  test_settings_panel.gd # 0.6.2 fog toggles/density + auto-apply hook + panel node-name contract (31)
  test_camera_mode.gd # 0.7.0–0.8.1 input/settings/chase camera/pilot model + FP body-hide/camera-seat contracts
  test_weapons_enemies.gd # 0.10.0: 3-weapon arsenal, projectiles, overheat, adaptive crosshair, weakspots, V2 shields, V3 Interceptor (43)
  test_loading_and_sky.gd # 0.11.0: seam-free cosmic sky shader, threaded LoadingScreen + phased get_load_steps() discovery (25)
  test_slipstream_boss.gd # 0.12.0: Slipstream Gates, Tactical Compass, Overlord Boss (29)
  test_armor_pickups.gd # 0.13.0: Borderlands-ready ArmorSpec catalog, magnetic Pickups, armor HUD & loot drops (30)
  check_main_menu.gd  # standalone smoke: InputMap + scene loads (NOT in runner — run separately, see below)
  mock_player_for_shrine.gd # helper mock for shrine tests
  README.md           # how to add tests
```

Runner: `extends SceneTree`, `_init()` instantiates `TestCtx` and calls each `test_*.gd`'s `run(ctx)`. `ctx` methods:

```gdscript
ctx.assert_eq(a,b,msg)
ctx.assert_neq(a,b,msg)
ctx.assert_true(v,msg)
ctx.assert_false(v,msg)
ctx.assert_approx(a,b,eps,msg)
ctx.assert_gt(a,b,msg)
ctx.assert_between(v, lo, hi, msg)
```

Counts `passed/failed/total`, prints per-suite summary, `quit(0|1)`.

No PhysicsServer needed; world generation not executed (tests call pure funcs like `get_height` via `load(".../world.gd").new()` detached).

### Adding a Test

1. Create `tests/test_myfeature.gd`:
```gdscript
extends RefCounted
func run(ctx):
    ctx.suite("myfeature_basic")
    var gs = load("res://scripts/game_state.gd").new()
    gs.cores = 100
    ctx.assert_true(gs.can_afford("vitality"), "can afford at 100")
    ctx.assert_eq(gs.perk_cost("vitality"), 12, "base cost")
```
2. Register in `tests/run_tests.gd` `SUITES` array (manual list — add `"res://tests/test_myfeature.gd"`); no auto-discovery. See `AGENTS.md` §5.
3. Note: `check_main_menu.gd` is a **standalone smoke** (`-s res://tests/check_main_menu.gd`) not in `SUITES` — it checks project.godot bindings + scene loads headlessly. Run it separately if you touch InputMap/scenes.
4. Run `launch.bat test` — new suite appears in output. Keep `run()` synchronous (no `await` unless runner is patched).

### Coverage Goals (current 671 — 12 suites, next: Pause/Menu)

- GameState cost formula, max checks, scavenge rounding, level intervals, save JSON keys, signals emission.
- Player math: caps, jet thrust mult, slope_amount -> downhill, FOV at speed thresholds.
- Enemy: health clamp, take_damage knockback, die core_value range, hover bob still deterministic.
- World: get_height deterministic, hill count 55, shrine dist ring, crystal count, pillar bounds.
- Shrine: try_heal costs, max health guard, cores guard.
- GameVersion: `config/version` == latest `## [X.Y.Z]` heading, README/AGENTS mention it, parser fixture, menu not hardcoded `v0.4`.
- VisualFX (0.6.0–0.8.0): `fx.gd` loads + every spawner null-host safe, heat_color ramp values, trauma_offset bounds/determinism (60-phase sweep), crosshair_gap range, crosshair_draw defaults + property writes + timer decay, source contracts (HUD, capped recoil, camera-to-muzzle path confirmation, muzzle-follow tracer, thick rifle viewmodel, floating enemy hardware, reusable health-bar scene, living-ground/world/env wiring), `.tscn` comment-poison invariant.
- SettingsPanel (0.6.2): ATMOSPHERE toggle names, `FogDensitySlider`/`FogDensityLab` + persist wiring, density dims when fog off, preset highlight helpers, tab/slider/button styling helpers, panel node-name refresh contract (10 names), no version hardcode; `Settings` `fog_density` default + env apply + `node_added` auto-apply hook.

Manual QA is not replaced — see below.

---

## Manual QA Checklist

Load **Main Menu** (`launch.bat play` lands on menu) then:

- [ ] **Menu:** `Single Player` → loads `game.tscn` (Game) with Tribeslide intact (ski/jet/drones), `Multiplayer` shows toast and stays, `Settings` opens 3-tab panel, **`PATCH NOTES`** opens scrollable changelog (`v0.8.0` in title, current release visible), `ESC` closes notes then Settings, `Quit` exits. Banner `assets/banner.jpg` (1376×768) covers bg (`KEEP_ASPECT_COVERED` + `BGDim` 0.58, pulse), Settings/Notes dim to 0.75, `res://assets/banner.jpg` `ResourceLoader.exists` true, `.godot/imported/banner.jpg-f411...ctex` present. Subtitle shows `v0.8.0` (not `v0.4`).
- [ ] **Settings — Video:** Change Res (Windowed) → window resizes and centers; Fullscreen/Borderless toggles borderless; VSync toggles vsync mode; MSAA Off→8× changes `Viewport.msaa_3d`; Max FPS Unlimited→30 caps; FOV 70→100 moves `Camera3D.fov`; Shadows Off→High toggles `shadow_enabled`; Fog/Glow toggle visibly changes fog glow; Brightness 0.7→1.3 changes `tonemap_exposure`. All survive restart (`user://settings.cfg`).
- [ ] **Settings — Audio:** Master/Music/SFX sliders 0→100 changes `AudioServer` bus volumes (test PEW/TEST plays tone on correct bus), Mute silences all.
- [ ] **Settings — Controls:** Sens slider 0.2→3× changes `player.mouse_sens` live; Invert Y flips pitch; Rebind `W`→`B` then `W` no longer moves, `B` does; Reset restores `WASD`, `InputMap`.
- [ ] **Pause:** In Game `ESC` → PausePanel+Dim+mouse visible, `get_tree().paused` true → player/enemies freeze, World still visible; `ESC` resumes, `Settings` in pause swaps panels without unpausing, `Quit to Menu` → `main_menu.tscn` with unpaused + mouse visible; `ESC` won't pause if Redeem (Tab) open or dead, `Tab` won't open Redeem while paused.
- [ ] **Ski feel** (after Single Player): hold Shift downhill — accelerates, flat friction stops, chaining 80-120 KPH.
- [ ] **Jet**: hold Space in air — drain ~4.5s full, regen 7s, particles. No jet on ground (jump takes prio).
- [ ] **Shoot**: hold LMB at hill — beam begins at `Muzzle`, stays connected through its short pulse as the rifle recoils backward without excessive rise, respects near cover, then produces tracer/impact/sparks. Damage is 18 base; heat increases spread; drones react (flash, eye scale, knockback).
- [ ] **Rifle viewmodel**: first-person weapon reads as a thick rifle (receiver, stock/cheek rest, magazine, trigger guard, rail/sights, handguard, cooling ribs); ADS/recoil/muzzle/tracer/ejected-cell FX still align with it.
- [ ] **Drone**: 14 at spawn, hover ~6, chase >28, strafe/orbit, visible cyan flight hardware, separate floating `DRONE %` health bar drops green → amber → red with damage, shoot at <85 with LOS, respawn 7..13s after kill.
- [ ] **Shrine**: find beacon (cyan ring + light), approach Area triggers `player_in_range`, `E` heals 35 for 2 cores only if not max, redeem Tab anywhere spends cores, UI updates costs.
- [ ] **Perks**: buy vitality → max HP bar grows, health heal +25; thrusters → jet lasts longer; slide → cap rises.
- [ ] **Save**: earn cores, restart game — cores/level/perks persist (check `%APPDATA%\Godot\app_userdata\TRIBESLIDE\`).
- [ ] **UI**: health lerp, energy bar, KPH color, crosshair centered, message fades, death panel slowmo 0.25 then respawn at 0/12/0.
- [ ] **Perf**: 55 hills + 35 pillars + 50 crystals + 14 drones holds 120Hz physics; volumetric fog visible not banding.
- [ ] **Visuals (0.6.0):** sky shows gradient + stars + aurora + sun disk; bloom on crystals/shrines; terrain visibly rolls and mesh matches the trimesh collider (ski a slope); boulders/hull are solid; muzzle flash + tracer + floating damage numbers on hit; recoil shake + landing poof; drone charge telegraph (eye flare → shot, smoke trail when damaged); HUD heat gauge rises + reddens, vignette pulses at low HP; crosshair opens with speed/heat and tightens on RMB ADS; hit marker on hits, red kill marker on kill.

### Smoke Check (Headless Load)

`test_load.gd` does **not** exist (neither at repo root nor under `tests/`). `launch.bat check` is headless `--quit` import only; it will run `res://test_load.gd` **only if** that root file is added later.

Menu/scene smoke that does exist:

```bat
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" -s res://tests/check_main_menu.gd
```

Checks InputMap bindings + `main_menu.tscn` / `game.tscn` instantiate. Not part of the 525-count runner (`SUITES`). See `AGENTS.md` §2.

---

## Known Blind Spots

- Settings now has a source-contract suite (`test_settings_panel.gd`) but no runtime cfg round-trip — add `test_settings_manager.gd`; Pause/Menu still not in runner (`check_main_menu` covers bindings only).
- VisualFX uses source-level greps for HUD/player/enemy/world wiring (needs autoloads to run for real) — runtime visuals are manual QA only.
- `-s res://tests/run_tests.gd` prints `Identifier not found: GameState` / `Settings` when PackedScenes load scripts that reference autoloads (`player.gd`, `ui.gd`, `shrine.gd`, `world.gd`, `pause_menu.gd`). Suites still report PASS (skip or node-only checks). Expected; do not treat as a fail. See `AGENTS.md` §9.
- Terrain generation not headless-tested (needs physics space for raycasts) — manual QA only.
- `ui.gd` `_refresh_redeem` hardcoded perk name list — tests should catch when adding new perk (button disabled logic stale).
- Save file in `user://` not isolated per test — runner should use temp file or mock `FileAccess` (current tests use injected path where possible).
- No perf tests; add if hills -> chunks.

---

## CI

No CI yet. Gate:

```bat
launch.bat test
if %ERRORLEVEL% neq 0 exit /b 1
launch.bat check
```

Add export preset check when `export_presets.cfg` exists.
