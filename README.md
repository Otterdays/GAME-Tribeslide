# TRIBESLIDE — Aether Frontier

Tribes-like skiing + jetpack + drones. **Godot 4.8 / Forward+ v0.13.0** — rechargeable Borderlands-style armor cores & magnetic combat pickups (med-cells, armor boosters, overdrive, lootable armor mods), independent 3D weapon models, Slipstream Gates + Tactical Compass + Overlord Boss, sculpted frontier world, seam-free cosmic skybox, and scalable async loading screen.

## Run

```bat
launch.bat          # interactive menu → Single Player wires to game.tscn, Multiplayer = toast (not yet)
launch.bat play     # windowed (landing on Main Menu)
launch.bat editor   # Godot editor
launch.bat test     # headless tests 701 (exit 0/1)
launch.bat check    # validate scenes (headless --quit)
launch.bat headless # headless run (CI)
launch.bat docs     # open/print docs\README.md
```

Godot at `E:\GODOT\Godot_v4.8-dev4_win64*.exe` → `GODOT` env → `where godot`.

## Docs

- `AGENTS.md` — agent playbook (commands, never-rules, doc matrix) — read first if you are an AI
- `docs/README.md` — quick start + layout
- `docs/ARCHITECTURE.md` — engine + Settings/Pause/Menu
- `docs/API.md` — GDScript API (Settings, Panels, Pause, GameState, Player)
- `docs/CONTROLS.md` — input + Menu/Pause + ski/jet + rebind + sens
- `docs/SETTINGS.md` — Video/Audio/Controls + `user://settings.cfg`
- `docs/PERKS.md` — perks
- `docs/ARSENAL_AND_ENEMIES.md` — guns & enemy roster + version tracker (which version each gun/enemy is at)
- `docs/WORLD.md` — terrain/spawns
- `docs/DEVELOPMENT.md` — workflows
- `docs/TESTING.md` — suite
- `docs/DESIGN.md` — expansion contract
- `docs/CHANGELOG.md` — history

## Visual Overhaul (0.6.0)

- **World:** displaced 96×96 terrain with a matching trimesh collider (visuals = physics), boulders / rock fields / ice shards / frost fronds / glow reeds / wreck debris + a half-buried crashed hull (`world.gd`, seed 2026), procedural noise materials.
- **Sky & post:** procedural sky shader (gradient + stars + aurora + sun), sky ambient/reflections, SSAO, SSR, glow levels 1-7 + HDR bloom, filmic tonemap, color grading, sun-aware fog + volumetric fog (`default_env.tres`); fill light + bigger sun angular size + longer shadows (`game.tscn` / `main.tscn`).
- **Combat juice (`scripts/fx.gd`):** muzzle flashes, tracers, impact sparks/dust/scorches, explosions + debris, ejected energy cells, floating damage numbers. Camera shake + ADS viewmodel + landing poof (`player.gd`), drone charge telegraph + smoke trails (`enemy.gd`), HUD heat gauge + vignette + reactive crosshair (`ui.gd` / `crosshair_draw.gd`).

## Living Frontier Ground (0.8.0)

- **Terrain:** 96→128 subdivided displaced mesh with per-vertex biome tinting (snow / rock / aether lichen + laplacian vertex AO), matching trimesh collider, procedural normal map + noise detail layer, mound meshes carrying the same tint, and a 45 m `EdgeSkirt` apron hiding the map border (`world.gd`).
- **Liveliness:** drifting snow motes + ground wind streaks follow the player, frost fronds / glow reeds sway and pulse in a custom vertex shader, aether-moss beds glow, frost spires + 3 glacial ice arches landmark the horizon, and hill-rim rubble/drifts bridge the mound seams (scatter biased toward the play space).

## Camera + Player Presentation (0.7.0)

- **Camera:** `V` toggles first/third person. Third person uses a collision-aware over-shoulder chase camera, active-camera shooting, and active-camera crosshair lock. Settings → Controls exposes `THIRD PERSON` rebind plus First/Third startup mode; both persist to `user://settings.cfg`.
- **Pilot:** third-person silhouette now includes helmet/visor, shoulders, arms, backpack, twin jet pods, glowing chest core, fins, skis, shadows, and a visible Aether Repeater.
- **First person (0.8.1):** the pilot body is hidden in FP (rifle + glove arms remain) and the camera seats 0.18 m ahead of the body centre — nothing wraps the view when you move.

## Aether Repeater Fire Feel (0.8.0)

- First-person shots keep camera crosshair aim, confirm a clear route from `Muzzle`, and let the short beam pulse follow the recoiling rifle.
- Recoil is capped and favors a compact rearward push over muzzle rise; energy cells eject through `EjectPort`.

## Menu / Settings / Pause (0.8.0)

- **Menu:** `Single Player` → `res://scenes/game.tscn` (1800 terrain, 55 hills, 14 drones — V1 + heavy V2 mix), `Multiplayer` toast placeholder, `Settings` panel (Video/Audio/Controls), **`PATCH NOTES`** overlay (`docs/CHANGELOG.md` via `game_version.gd`), `Quit`. Background `assets/banner.jpg` (copied from `WEBSITE/banner.jpg`, 1376×768 `TextureRect` + `BGDim` 0.58 overlay, pulse `modulate`). Subtitle version comes from `project.godot` `config/version` (not hardcoded).
- **Settings:** `user://settings.cfg` ConfigFile. Video: Res, Window Mode, V-Sync, MSAA, Max FPS, FOV, Shadows, Fog, Glow, Brightness (all functional via DisplayServer/Viewport/Environment/Light/Engine/Camera). Audio: Master/Music/SFX buses. Controls: sens 0.2-3×, Invert Y, per-action Rebind → `InputMap` + saved `bindings`. W/S fixed 0.5.3 (`forward-back`).
- **Pause:** `ESC` in Game = `get_tree().paused` + Resume/Settings/Quit to Menu. Guards Redeem open/dead, `PROCESS_MODE_ALWAYS` + `_input` (Settings) / `_unhandled_input` (toggle), Dim overlay, mouse visible. Settings there reuses same panel. Fixed single-player ESC 0.5.3. On the menu, `ESC` closes Patch Notes first, then Settings.

## Tests

```bat
launch.bat test
```

Headless, no plugins. Add suite: `tests/test_*.gd` with `run(ctx)`, then register the path in `tests/run_tests.gd` `SUITES` (no auto-discovery). See `AGENTS.md`.

## Perks (Tab) & Save

VITALITY ♥, THRUSTERS ▲, SLIDE ◢, OVERCHARGE ◆, SURVIVALIST ✦, SCAVENGER ⬡. Saves `user://tribeslide_save.json`, Settings saves `user://settings.cfg`.

## Note for AI Teammate

Concurrent agents possible. `launch.bat` writes `.launch.lock`; read `scenes/*.tscn` before overwrite. `Settings`+`GameState` single-writer; `docs/`+`tests/` safe to extend. Primary `gpt-5.6-luna`; delegate substantial independent work to `gpt-6-astra` low when available. Follow `AGENTS.md`.

Happy sliding. ⬡
