# Tests — Tribeslide Headless Suite

Zero dependencies. Runs via `launch.bat test` or directly:

```bat
"E:\GODOT\Godot_v4.8-dev4_win64_console.exe" --headless --path "E:\GODOT\Tribeslide" -s res://tests/run_tests.gd
```

## Files

| File | What |
|---|---|
| `run_tests.gd` | SceneTree runner + `TestCtx` asserts; **manual** `SUITES` list (no auto-discovery); prints summary, `quit(1)` on fail |
| `test_game_state.gd` | perk costs, derived stats, buy, cores/scavenge/level, save/load, defs integrity |
| `test_player_math.gd` | ski caps, jet thrust/drain/regen, slope/steer, FOV, spread, damage bounds |
| `test_enemy.gd` | exported defaults, health math, drops+scavenge, distances, groups |
| `test_enemy_v2.gd` | 0.8.0: V2 scene/inheritance/stat contracts, `enemy_v2_weight` spawn grep, name-tag element + API contracts |
| `test_world.gd` | `get_height` determinism, hill/shrine/enemy ranges, scene loads |
| `test_shrine.gd` | scene constants, heal guards (2⬡/35HP), `is_player_near`, beacon math |
| `test_game_version.gd` | `config/version` ↔ CHANGELOG latest semver, README/AGENTS grep, parser fixture, no `v0.4` in main_menu |
| `test_visual_fx.gd` | 0.6.0–0.11.1: FX/HUD/rifle muzzle-path/recoil/tracer/floating-enemy contracts, procedural PBR frontier ground + living-ground + seamless-terrain contracts, world/env wiring greps, `.tscn` comment-poison invariant |
| `test_settings_panel.gd` | 0.6.2: fog toggles/density wiring, `fog_density` default+apply, `node_added` auto-apply hook, preset highlight, panel node-name refresh contract |
| `test_camera_mode.gd` | 0.7.0–0.8.1: `toggle_camera`/settings persistence, chase-camera collision query, FP body-hide + 0.18 m camera-seat contracts, pilot geometry |
| `test_weapons_enemies.gd` | 0.10.0–0.11.2: 3-weapon arsenal, independent FP/TP weapon models (`weapon_models.gd`) + refined Repeater, projectiles, overheat venting, adaptive crosshair, enemy weakspots/dodge/shields, V3 Interceptor scene & spawn |
| `test_loading_and_sky.gd` | 0.11.0: seam-free cosmic skybox shader, threaded `LoadingScreen` + `get_load_steps()` phased discovery protocol |
| `test_armor_pickups.gd` | 0.13.0: `ArmorSpec` rechargeable armor catalog, magnetic combat `Pickup` drops/world pods, armor HUD & Overdrive buff |
| `check_main_menu.gd` | standalone smoke: InputMap + `main_menu`/`game` loads. **Not** in `SUITES` — run via `-s res://tests/check_main_menu.gd` |
| `mock_player_for_shrine.gd` | minimal Node3D mock for shrine heal test |

## TestCtx API

```gdscript
ctx.suite("name")
ctx.assert_eq(a,b,msg)
ctx.assert_neq(a,b,msg)
ctx.assert_true(v,msg)
ctx.assert_false(v,msg)
ctx.assert_approx(a,b,eps,msg)
ctx.assert_gt(a,b,msg)
ctx.assert_between(v, lo, hi, msg)
ctx.assert_not_null(v,msg)
```

All tests are synchronous — no `await`. Keep `run(ctx)` fast (<10ms per suite ideally).

## Adding a Suite

1. Create `tests/test_mything.gd`:

```gdscript
extends RefCounted
func run(ctx):
    ctx.suite("mything smoke")
    var GS = load("res://scripts/game_state.gd").new()
    GS.cores = 100
    ctx.assert_true(GS.can_afford("vitality"), "can afford")
```

2. Register in `run_tests.gd`:

```gdscript
var SUITES := [
  "res://tests/test_game_state.gd",
  ...,
  "res://tests/test_mything.gd",
]
```

3. Run `launch.bat test` — new suite appears in `[Suite mything smoke]`.

## Isolation

- `GameState` tests instantiate `load("res://scripts/game_state.gd").new()` — never rely on autoload `GameState` when run via `-s` (autoload names are not bound). For save tests, runner backs up `user://tribeslide_save.json` then restores.
- PackedScene loads in `test_world` / `test_shrine` may print `Identifier not found: GameState` / `Settings` to stderr. Expected. Suites still PASS.
- No physics: world/terrain generation not executed; only pure funcs like `get_height` are called.

## Expected Output

```
=== TRIBESLIDE TEST RUNNER ===
[Suite GameState: perk costs ...]
  PASS: ...
[Suite ...]
  -> test_game_state.gd: 48 passed / 48 total
=== SUMMARY ===
Passed: 525 / 525
[RESULT] PASS
```

Exit code 0 pass, 1 fail — CI-friendly. Count is the runner `=== SUMMARY ===` total (10 suites in `SUITES`). `check_main_menu.gd` is extra and not included. If this README’s number disagrees with `launch.bat test`, trust the runner and patch this file.

## Manual vs Automated

Automated covers math/economy. Manual QA still needed for feel (ski chain, jet drain visual, drone LOS). See `docs/TESTING.md#manual-qa-checklist`.
