# SETTINGS — Functional Reference (0.8.1)

Video/Audio/Controls via `Settings` autoload (`user://settings.cfg` ConfigFile). Built in `settings_manager.gd`, edited via `settings_panel.gd`, paused via `pause_menu.gd`. See `API.md` for method signatures and `CONTROLS.md` for rebind flow.

## File & Lifecycle

- `PATH = user://settings.cfg` → `%APPDATA%\Godot\app_userdata\TRIBESLIDE\settings.cfg` on Windows.
- `_ready`: `_ensure_buses()` → `load_settings()` → `apply_all()`. `load_settings` coerces `Vector2i` strings and lazy `controls.bindings`.
- `set_s(section,key,value,apply_now,save_now)` emits `setting_changed`, saves, dispatches `apply_video/audio/controls`.
- Deferred `video` (fog/glow/brightness/shadows/fov) needs `WorldEnvironment`/`DirectionalLight`/both player cameras — headless guards `current_scene==null`.
- Since 0.6.2 `Settings` connects `node_added` and re-applies video whenever a `WorldEnvironment`/`DirectionalLight3D` enters the tree — fog/glow/brightness/shadows toggled in the menu now reach `game.tscn` on load (before, they only applied after an in-game nudge).

## Video Table

| Key | Type | Values | Effect |
|---|---|---|---|
| `resolution` | Vector2i | 1280×720,1600×900,1920×1080,2560×1440 | Windowed only; Borderless uses screen size |
| `window_mode` | int | 0 Windowed,1 Fullscreen,2 Borderless | `DisplayServer.window_set_mode` + borderless flags |
| `vsync` | int | 0 Off,1 On | `window_set_vsync_mode` |
| `msaa` | int | 0 Off(FXAA),1 2×,2 4×,3 8× | `Viewport.msaa_3d` + `screen_space_aa` |
| `max_fps` | int | 0,30,60,120,144,240 | `Engine.max_fps` |
| `fov` | int | 70-100 | `Camera3D.fov` |
| `shadows` | int | 0 Off,1 Low,2 Med,3 High | `DirectionalLight.shadow_enabled+blend_splits` |
| `volumetric_fog` | bool | | `Environment.volumetric_fog_enabled` |
| `fog_enabled` | bool | | `Environment.fog_enabled` — distance fog; separate toggle from volumetric |
| `fog_density` | float | 0.001-0.012 | `Environment.fog_density` — distance fog thickness (clamped 0-0.05) |
| `glow` | bool | | `Environment.glow_enabled` |
| `brightness` | float | 0.7-1.3 | `Environment.tonemap_exposure` |

See `settings_manager.gd:apply_video/_apply_video_deferred`.

## Audio

`Master/Music/SFX` 0-100 → `linear_to_db(20*log10, -80 if 0)` → `AudioServer.set_bus_volume_db` + `set_bus_mute(muted||pct==0)`. `muted` bool mutes all. Test tones are synthesized `AudioStreamWAV` on target bus — no files.

## Controls

- `mouse_sens` 0.2-3.0 × `0.0022` base → `player.mouse_sens` via `setting_changed`.
- `invert_y` flips pitch math.
- `camera_mode` = `first_person` / `third_person`; startup mode, instant apply through `setting_changed`.
- `toggle_camera` InputMap action defaults to physical `V`; rebindable in Settings → Controls and persisted in `controls.bindings`.
- `bindings:Dictionary` `{action:PackedStringArray keycodes}` persisted only when rebound — `load` into `InputMap` via `action_erase/add_event`, `reset` via `load_from_project_settings`.
- Rebind flow: click REBIND → `PRESS KEY...` 5s → next `InputEventKey/MouseButton` → save; `ESC` cancels; mouse only for `shoot`/`aim`.

## Reset & Debug

```gdscript
Settings.reset_section("video") # restores defaults + save+apply
Settings.reset_section("audio")
Settings.reset_section("controls")
# file locations
# Windows: %APPDATA%\Godot\app_userdata\TRIBESLIDE\settings.cfg + tribeslide_save.json
```

Headless: `load_settings` works, `apply_video` deferred guards null scene — tests can use temp `PATH` or inject dict.

## Panel Notes

`settings_panel.gd` 780×560 `TabContainer` (VIDEO / AUDIO / CONTROLS), instantiated by `main_menu.gd` / `pause_menu.gd` via `preload(...).new()`, emits `closed`.

- Styling helpers: `_style_panel` / `_style_tabs` / `_style_button` / `_style_slider` / `_card` / `_section_header` / `_make_toggle`. Sections are cards, toggles are switch-style `CheckButton`s with description lines, the active quality preset is highlighted (`_refresh_preset_buttons`).
- VIDEO sections: DISPLAY (resolution / window / vsync / msaa / fps / fov / brightness), QUALITY (shadows), ATMOSPHERE (distance fog + density + volumetric fog + glow), QUALITY PRESETS (low/medium/high/laptop/ultra + MAX EVERYTHING).
- ATMOSPHERE: `DistFogCheck` + `FogDensitySlider`/`FogDensityLab` dim when distance fog is off (`_fog_density_enabled`); `FogCheck` = volumetric. Node names are a contract — `_refresh_from_settings` resolves them via `find_child` — keep them when editing.
- `set_block_signals(true)` in `_refresh_from_settings` prevents 6× spam saves on boot (fixed). Test via `check_main_menu.gd` for InputMap presence; `tests/test_settings_panel.gd` covers the fog toggles + auto-apply hook/`fog_density` wiring (source contract).
