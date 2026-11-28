# TRIBESLIDE — Aether Frontier

> Tribes-like skiing + jetpack + drone combat. **Godot 4.8 / Forward+ v0.13.0**, GDScript, no plugins. **Main Menu → Loading Screen → Single Player, Settings, PATCH NOTES, Pause (ESC)**. 0.13.0 = rechargeable Borderlands-style armor cores + magnetic combat pickups; 0.12.1 = sculpted frontier world; 0.12.0 = Slipstream Gates, Compass & Overlord Boss.

## Quick Start

```bat
launch.bat              # interactive menu (play/editor/test/check/clean/docs)
launch.bat play         # run game windowed (now lands on Main Menu → Single Player → game)
launch.bat editor       # Godot editor
launch.bat test         # headless suite exit 0/1
launch.bat check        # validate scenes/scripts (headless --quit)
launch.bat docs         # open/print docs/README.md
launch.bat headless     # run headless instance (CI)
```

Godot at `E:\GODOT\Godot_v4.8-dev4_win64*.exe` or `GODOT` env. See `docs/DEVELOPMENT.md`.

### From Menu

`SINGLE PLAYER` → `scenes/game.tscn` (your built Tribeslide, 1800 terrain, drones, shrines). `MULTIPLAYER` = toast (not yet, no scene change). `SETTINGS` opens Video/Audio/Controls panel (applies instantly, saves to `user://settings.cfg`). `PATCH NOTES` opens the changelog modal (`docs/CHANGELOG.md`, version from `project.godot` `config/version`). `QUIT`. `ESC` closes Patch Notes then Settings.

In-game `ESC` = **Pause** (Resume/Settings/Quit to Menu). `Tab` = Redeem. Pause guards Redeem open and dead.

## Project Layout (0.12.2)

```
AGENTS.md           agent playbook (commands, never-rules, version protocol §7.5) — AI read this first
launch.bat / project.godot (main_scene=main_menu.tscn, config/version, autoloads Settings→GameState, bus layout)
default_env.tres / default_bus_layout.tres (Master/Music/SFX)
assets/banner.jpg   → menu background TextureRect (copied from WEBSITE/banner.jpg, 1376×768, KEEP_ASPECT_COVERED + dim overlay)
WEBSITE/banner.jpg  → source art (web landing + canvas) — duplicated, not moved
scenes/main_menu.tscn  main entry (Control, main_menu.gd, banner bg, PATCH NOTES overlay)
scenes/game.tscn       single-player session (Node3D Game: World+Player+UI+Pause) — Single Player target
scenes/main.tscn       legacy duplicate of game.tscn (fallback)
scenes/player.tscn       first-person Aether Repeater rifle viewmodel
scenes/enemy.tscn        floating drone V1 with flight hardware + separate EnemyHealthBar instance
scenes/enemy_v2.tscn     heavy drone V2 — twin eyes, energy shield, 3-round predictive burst
scenes/enemy_v3.tscn     fast Interceptor V3 — emerald/gold flanker, turbo dash, twin plasma bolts
scenes/enemy_health_bar.tscn  reusable billboard background/fill/label/name-tag health bar
scenes/shrine/world.tscn
scripts/game_version.gd      canonical version + changelog parser (Keep a Changelog)
scripts/changelog_panel.gd   Patch Notes overlay (780×560, BBCode from docs/CHANGELOG.md)
scripts/settings_manager.gd  Settings autoload (video/audio/controls, ConfigFile)
scripts/settings_panel.gd    reusable Panel Tab Video/Audio/Controls
scripts/main_menu.gd         menu logic (banner + dim, Settings + Patch Notes overlays, LoadingScreen handoff)
scripts/loading_screen.gd    scalable async scene loader (threaded ResourceLoader + phased get_load_steps() protocol)
scripts/pause_menu.gd        pause (ALWAYS, ESC, Dim, Settings overlay)
scripts/fx.gd                shared FX/juice library (muzzle/tracer/impact/explosion/debris/damage numbers, static, headless-safe)
scripts/game_state/player/weapon_models/projectile/enemy/enemy_v2/enemy_v3/world/shrine/ui/crosshair_draw/speed_lines_draw
docs/ (full suite, CHANGELOG.md is in-game notes source) tests/ (headless)
```

See `docs/ARCHITECTURE.md`.

## Settings — Functional

Video: Resolution (Windowed only), Window Mode (Windowed/Fullscreen/Borderless), VSync, MSAA (Off→8× + FXAA), Max FPS, FOV 70-100, Shadows Off→High, Volumetric Fog, Glow, Brightness (tonemap). → `DisplayServer`, `Viewport`, `Environment`, `DirectionalLight`, `Engine`, `Camera3D`.

Audio: Master/Music/SFX 0-100 → `AudioServer` buses + mute.

Controls: Sens 0.2-3.0×, Invert Y, First/Third Person mode, `V` third-person toggle rebind, per-action Rebind (InputMap + save to `controls.bindings`), Reset.

All `user://settings.cfg` ConfigFile, instant apply. See `docs/CONTROLS.md`.

## Perks (Tab)

♥ Vitality +25HP, ▲ Thrusters +18% jet, ◢ Slide +12% cap, ◆ Overcharge +15% dmg, ✦ Survivalist regen, ⬡ Scavenger drops. Auto-save `tribeslide_save.json`. See `docs/PERKS.md`.

## Tests

```bat
launch.bat test   # headless, 671 tests (run_tests.gd)
```

Runner `tests/run_tests.gd` (no plugins). Add `test_*.gd` with `run(ctx)`. Docs `docs/TESTING.md`.

## Docs

| Doc | Purpose |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | engine/scenes/scripts/buses/flow |
| [API.md](API.md) | GameState, Settings, Panels, Player, etc. |
| [CONTROLS.md](CONTROLS.md) | input + ski/jet + Menu/Pause |
| [PERKS.md](PERKS.md) | tree/costs/math |
| [ARSENAL_AND_ENEMIES.md](ARSENAL_AND_ENEMIES.md) | guns & enemy roster + version tracker |
| [WORLD.md](WORLD.md) | terrain/shrines/enemies/props |
| [DEVELOPMENT.md](DEVELOPMENT.md) | setup, multi-AI, export |
| [TESTING.md](TESTING.md) | suite + manual QA |
| [DESIGN.md](DESIGN.md) | expansion contract |
| [SETTINGS.md](SETTINGS.md) | functional Video/Audio/Controls table + file lifecycle |
| [CHANGELOG.md](CHANGELOG.md) | history |
| [AGENTS.md](../AGENTS.md) | agent playbook (commands, never-rules, doc matrix) |

- `DroneAsset` (enemy.gd, 50% spawn, 3s orbit, alien asset) — added 2026-09-02.

## Multi-AI

Concurrent agents may edit. `gpt-5.6-luna` owns integration; substantial independent work routes to `gpt-6-astra` at low reasoning when available. `launch.bat` writes `.launch.lock`; `docs/`+`tests/` safe to extend, read `scenes/*.tscn` before overwrite, `Settings`+`GameState` single-writer. Agent source of truth: root `AGENTS.md`. See `DEVELOPMENT.md`.

Sliding. ⬡  Art: banner.jpg duplicated to `assets/banner.jpg` for menu bg (1376×768 TextureRect + dim), physics lab, perk matrix in `WEBSITE/`.
