# TRIBESLIDE — Aether Frontier

Tribes-like skiing + jetpack + drones. **Godot 4.8 / Forward+ v0.5.6** now with **Main Menu (Single Player → game), Settings, PATCH NOTES (changelog modal), ESC Pause**.

## Run

```bat
launch.bat          # interactive menu → Single Player wires to game.tscn, Multiplayer = toast (not yet)
launch.bat play     # windowed (landing on Main Menu)
launch.bat editor   # Godot editor
launch.bat test     # headless tests 270 (exit 0/1)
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
- `docs/WORLD.md` — terrain/spawns
- `docs/DEVELOPMENT.md` — workflows
- `docs/TESTING.md` — suite
- `docs/DESIGN.md` — expansion contract
- `docs/CHANGELOG.md` — history

## Menu / Settings / Pause (0.5.6)

- **Menu:** `Single Player` → `res://scenes/game.tscn` (1800 terrain, 55 hills, 14 drones), `Multiplayer` toast placeholder, `Settings` panel (Video/Audio/Controls), **`PATCH NOTES`** overlay (`docs/CHANGELOG.md` via `game_version.gd`), `Quit`. Background `assets/banner.jpg` (copied from `WEBSITE/banner.jpg`, 1376×768 `TextureRect` + `BGDim` 0.58 overlay, pulse `modulate`). Subtitle version comes from `project.godot` `config/version` (not hardcoded).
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
