# ARCHITECTURE — Tribeslide 0.13.0 — Rechargeable Armor Cores & Combat Pickups

## Engine & Config

- **Engine:** Godot 4.8 dev4 (Forward+). `config_version=5`, `features=["4.8","Forward Plus"]`.
- **Rendering:** `forward_plus`, `msaa_3d=Viewport configurable`, FXAA fallback, GI disabled, `threaded_cull_enabled=true`.
- **Physics:** `120 Hz`, `max_steps 8`.
- **World tone (0.6.0):** earth-like displaced terrain (`get_height` heightfield + matching trimesh collider) dressed with boulders/rocks/ice shards/fronds/glow reeds/wreck debris under a procedural alien sky (gradient + twinkling stars + dual aurora + sun disk). "Frontier frozen — alien earth hybrid." 0.8.0 keeps that palette but makes the ground one living surface: biome vertex tint + vertex AO, procedural normal/detail layers, tinted mounds with rim rubble/drifts, an EdgeSkirt border apron, player-following wind, and swaying glow vegetation. See `docs/WORLD.md`.
- **Env:** `default_env.tres` — sky background (`background_mode=2`), sky ambient + sky reflections, SSAO (radius 1.4 / intensity 1.8), SSR (48 steps), glow levels 1-7 (level 4 = 1.0, bloom 0.12, HDR 0.9), sun-aware fog + volumetric fog (0.018), tonemap Filmic 1.05/6.0, adjustment grading (contrast 1.06 / saturation 1.18). Modified at runtime by Settings (vol fog, `fog_enabled`, `fog_density`, glow, brightness); since 0.6.2 Settings re-applies these whenever a `WorldEnvironment`/`DirectionalLight3D` enters the tree, so menu-changed toggles reach the game scene on load.
- **Autoloads (order matters):** `Settings` (`settings_manager.gd`) → `GameState` (`game_state.gd`). Settings loads `user://settings.cfg` before any scene applies video/audio.
- **Audio buses:** `default_bus_layout.tres` → Master / Music / SFX (all linear 0-100 → `linear_to_db`). Settings owns volumes.
- **Boot & icons:** `boot_splash/bg_color 0.02/0.02/0.035`, `icon.svg`.

## Directory Map

```
AGENTS.md              # agent playbook — commands, never-rules, model routing, version protocol §7.5 (0.8.1)
project.godot          # main_scene = main_menu.tscn, config/version, autoloads Settings+GameState, bus layout, input map
default_env.tres       # sky shader + ambient/reflections, SSAO/SSR/glow, fog + volumetric, tonemap + grading
default_bus_layout.tres# Master, Music, SFX
assets/
  banner.jpg           # menu background (copied from WEBSITE/banner.jpg, 1376×768, CompressedTexture2D uid://v8p3mx3x2ica)
  banner.jpg.import    # texture import (mipmaps off, reused hash f41181f6d16a854c239580ec1d24ab52)
WEBSITE/
  banner.jpg           # source art (also imported as uid://dpw32a2e4c7we, fada346eb026217dc0169b532706fd65) — landing + physicsCanvas + perk matrix
  index.html / main.js / style.css
scenes/
  main_menu.tscn       # Control MainMenu (script main_menu.gd) — entry point, BG now TextureRect banner
  game.tscn            # Node3D Game { WorldEnvironment, DirectionalLight3D, World, Player, UI, Pause } — single-player session
  main.tscn            # Node3D Main { WorldEnvironment, Light, World, Player, UI, Pause } — now also has Pause (fallback, mirrors game.tscn)
  player.tscn          # CharacterBody3D (group=player, layer2) + Head/Camera/Ray + Aether Repeater viewmodel + BodyRig body + ski/jet particles
  enemy.tscn           # floating drone V1 (layer4): body + eye halo + gyro rings + flight hardware + pods + antenna + health bar instance
  enemy_v2.tscn        # heavy drone V2 (layer4): twin eyes, energy shield, violet/orange palette, burst volley, health bar instance
  enemy_v3.tscn        # fast Interceptor V3 (layer4): emerald/gold flanker, turbo dash, twin plasma bolts, health bar instance
  enemy_health_bar.tscn  # reusable billboard background/fill/label/name-tag health bar
  shrine.tscn          # Area3D (layer8)
  world.tscn           # bare Node3D, world.gd generates at _ready()
scripts/
  settings_manager.gd  # Node autoload — ConfigFile user://settings.cfg, apply_video/audio/controls
  settings_panel.gd    # Panel — TabContainer Video/Audio/Controls, functional bindings
  game_version.gd      # RefCounted — application/config/version + Keep a Changelog parser
  changelog_panel.gd   # Panel — Patch Notes overlay, BBCode from docs/CHANGELOG.md
  main_menu.gd         # Control — Single (via LoadingScreen)/Multi/Settings/Patch Notes/Quit, toast, overlays, banner TextureRect bg
  loading_screen.gd    # CanvasLayer 100 — threaded ResourceLoader + auto-discovered phased get_load_steps() initializer
  pause_menu.gd        # CanvasLayer PROCESS_MODE_ALWAYS — ESC pause (split _input/_unhandled_input), Resume/Settings/Quit
  game_state.gd        # Node autoload — cores/perks/save
  player.gd            # CharacterBody3D + first/third camera modes, Settings sens/invert/fov, ADS + camera trauma juice; 0.8.1: FP hides BodyRig; 0.12.2: independent 3D weapon model switching (weapon_models.gd)
  weapon_models.gd     # RefCounted — procedural FP & TP 3D models for Aether Spinfusor (spinning disc) & Volt Lance (5-coil railgun)
  armor_spec.gd        # RefCounted — Borderlands-ready rechargeable armor/shield core catalog (AEGIS MK-I → TITAN MK-III)
  pickup.gd            # Area3D — magnetic high-speed combat pickups (medkit, armor_cell, overdrive, armor_mod) with vertical loot beams
  enemy_health_bar.gd  # billboard health-bar renderer; set_health(current, max), set_name_tag(text)
  fx.gd                # static FX library — muzzle/tracer/impact/explosion/debris/damage numbers (no autoload, headless-safe)
  enemy.gd             # drone AI + charge telegraph (exported charge_time 0.55 / shot_damage 12), name-tag callsigns, <40% HP smoke, death explosion
  enemy_v2.gd          # heavy drone V2 — extends enemy.gd: 110 HP, 16 dmg burst volley (BURST_ROUNDS 3), 0.7 s telegraph
  world.gd             # displaced 160×160 terrain + world-space PBR TERRAIN_SHADER (shared with hills/skirt), rim rubble/drifts, PebbleField/IceSheets, wind + sway, shrines, drones, props
  shrine.gd / ui.gd / crosshair_draw.gd / speed_lines_draw.gd # shrine interact / HUD (vignette, speed lines, speed/state bar, style callouts, heat gauge, reactive crosshair)
```

## Scene Graphs

**MainMenu (Control, full rect, banner background):**
```
MainMenu (Control, script main_menu.gd)
├── BG TextureRect (res://assets/banner.jpg, 1376×768, EXPAND_IGNORE_SIZE + STRETCH_KEEP_ASPECT_COVERED, modulate pulse 1.0↔0.88)
├── BGDim ColorRect (0.02/0.02/0.035 alpha 0.58 → 0.75 when Settings open, darkens banner for readability)
├── BGGradient ColorRect (0.08/0.12/0.25 alpha 0.32)
├── CenterContainer → VBox (460w)
│   ├── TRIBESLIDE Label 52pt + VersionLabel (v{application/config/version}) + line
│   ├── BtnSingle → game.tscn (fallback main.tscn)
│   ├── BtnMulti + hint
│   ├── BtnSettings
│   ├── BtnChangelog → Patch Notes overlay
│   ├── BtnQuit
│   └── footers (hint + save path)
├── SettingsPanel (Panel, script settings_panel.gd, 780×560 hidden, closed signal)
├── ChangelogPanel (Panel, script changelog_panel.gd, 780×560 hidden, closed signal, BBCode from docs/CHANGELOG.md)
└── Toast Label (center, fade tween)
```

**Game (Node3D):**
```
Game (Node3D)
├── WorldEnvironment (env=default_env.tres)
├── DirectionalLight3D (CSM2 + blend splits, 420 m shadows, light_volumetric_fog_energy 1.6; shadow toggle via Settings)
├── FillLight (DirectionalLight3D rim, cyan 0.28, no shadows)
├── World (Node3D world.gd)
│   ├── TerrainMesh 1800 (128×128 displaced via get_height, biome tint + vertex AO, normal/detail layers) + Terrain trimesh collider + EdgeSkirt apron, ≤55 tinted Hills (ArrayMesh + sphere colliders) + HillRubble/SnowDrifts rims, 5 Shrines (Area), 14 Enemies, 35 Pillars, 50 Crystals + Areas, env details (30 boulders, 320 rocks, 150 shards, 792 fronds, 216 moss, 120 reeds + 8 lights, 70 plates, 34 beams, 26 spires, 3 IceArches, crashed hull (300,-360)), SnowDrift/WindGusts layers, Decals
├── Player (CharacterBody3D) [group player, layer2; first/third cameras; collision-aware shoulder chase; armored BodyRig + third-person rifle — hidden in FP (0.8.1); FP camera seats 0.18 m ahead; ADS viewmodel + capped recoil + muzzle-follow tracer]
└── UI (CanvasLayer 10, script ui.gd) → vignette + health/energy card + cores/KPH + heat/ammo card + reactive crosshair + msg/DeathPanel/RedeemPanel
└── Pause (CanvasLayer 20, script pause_menu.gd, PROCESS_MODE_ALWAYS, set_process_input+unhandled) → Dim + PausePanel + SettingsPanel overlay
```

**Main (fallback, now also paused):** Same as Game but root name `Main`; also has `FillLight` + `Pause` CanvasLayer 20.

**Floating enemy presentation (0.6.2, V2 + name tags in 0.8.0):** `enemy.tscn` (V1) adds a rotating `FlightHardware` layer with an outer `FlightRing`, side stabilizers, and fins around the existing gyro/eye/pod drone body. `enemy_v2.tscn` (V2) reuses that skeleton at 0.7 sphere / 1.25× scale with twin eyes (`Eye` + `EyeR`) and a violet/orange palette. Each enemy instances `enemy_health_bar.tscn` as a separate billboard element above itself. `scripts/enemy.gd` owns health and calls `EnemyHealthBar.set_health(current, max)` on spawn and damage plus `set_name_tag(...)` with a per-enemy callsign (`DRONE VX-42` / `DRONE V2 VK-07`); the bar owns its background, fill, highlight, percent label, and name-tag presentation. `world.gd` `_spawn_one_enemy()` picks V2 with `enemy_v2_weight` (default 0.25).

## Autoloads

**Settings** (`settings_manager.gd`):
- `defaults {video:{resolution,window_mode,vsync,msaa,max_fps,fov,shadows,volumetric_fog,glow,brightness}, audio:{master,music,sfx,muted}, controls:{mouse_sens,invert_y,fov_slider,camera_mode,bindings?}}`
- `settings:Dictionary` (live), `PATH=user://settings.cfg`
- Signals `setting_changed(s,k,v)`, `video_applied`, `audio_applied`
- `_ensure_buses()` adds Music/SFX if missing, `_apply_video()` (resolution/window_mode/vsync/msaa/max_fps) + `_apply_video_deferred()` (fog/glow/brightness→env, shadows→light, fov→player cam), `apply_audio()` (bus volumes `linear_to_db` + mute), `apply_controls()` (rebinds from `bindings` dict)
- `get_s() / set_s(apply,save) / load_settings() / save_settings() / reset_section()`

**GameState**: cores/xp/level/perks/perk_defs, getters, buy, save `tribeslide_save.json`.

## Script Flow

```
Boot → Settings._ready() loads cfg, apply_all() (headless guard for DisplayServer)
    → GameState._ready() loads save
    → MainMenu._ready() Settings.apply_all() + mouse visible, tween, SettingsPanel + ChangelogPanel hidden
       Single → change_scene_to_file(game.tscn)  // game._ready finds player, world generates, UI binds
       Settings → SettingsPanel.visible, bg dim (closes Patch Notes if open)
       Patch Notes → ChangelogPanel.visible, refresh() from docs/CHANGELOG.md, bg dim (closes Settings if open)
       Multi → toast (no scene change)
       ESC → close ChangelogPanel first, else SettingsPanel

Game: Input ESC → Player._input (if redeem open → toggle_redeem + set_input_as_handled, consume)
      → if not handled → Pause._unhandled_input → _handle_pause() (if not redeem/not dead) → get_tree().paused=true + PausePanel+Dim visible + mouse visible
       Settings in pause → Pause._input closes SettingsPanel (still paused)
       Resume → _resume() paused=false + mouse captured
       Quit → paused=false → change_scene_to_file(main_menu.tscn)

Player: _ready() reads Settings sens/invert/fov, connects setting_changed; _input yaw/pitch uses sens/invert; FOV follows setting. _physics_process inp.y = forward - back (0.5.3).
SettingsPanel: built in _ready/_build, sliders/options blocked signals in _refresh_from_settings, writes Settings.set_s on user change, rebind uses InputMap + Settings.bindings.
```

## Input Map

```
move_forward W/Up, move_back S, move_left A, move_right D  → inp.y = forward - back (0.5.3 fix; W=+f, S=-f)
jump Space (jet hold in air), ski Shift (4194325), crouch Ctrl (4194326), sprint Shift (shares ski)
interact E, redeem Tab (4194309), shoot LMB (1), aim RMB (2)
ui_cancel Esc (built-in, also pause key) — Player._input redeem-close (handled) → Pause._unhandled_input _handle_pause() → Pause._input settings-close
Mouse look: captured in Game, visible in Menu/Pause/Redeem/Settings
```

## Rendering / Video Functional Mapping

| Setting | Key | Values | Apply |
|---|---|---|---|
| Resolution | `video.resolution` Vector2i | 1280×720,1600×900,1920×1080,2560×1440 | `DisplayServer.window_set_size` (windowed only) + center |
| Window Mode | `window_mode` int 0-2 | Windowed, Fullscreen, Borderless | `window_set_mode`/`WINDOW_FLAG_BORDERLESS` + vsync |
| VSync | `vsync` 0/1 | Off/On | `window_set_vsync_mode(ENABLED/DISABLED)` |
| MSAA | `msaa` 0-3 | Off(FXAA),2×,4×,8× | `Viewport.msaa_3d` + `screen_space_aa` |
| Max FPS | `max_fps` int | 0,30,60,120,144,240 | `Engine.max_fps` |
| FOV | `fov` 70-100 | slider | `Camera3D.fov` (player) via deferred |
| Shadows | `shadows` 0-3 | Off/Low/Med/High | `DirectionalLight.shadow_enabled` + `blend_splits` |
| Vol Fog | `volumetric_fog` bool | toggle | `Environment.volumetric_fog_enabled` |
| Glow | `glow` bool | toggle | `Environment.glow_enabled` |
| Brightness | `brightness` 0.7-1.3 | slider | `Environment.tonemap_exposure` |

Audio: Master/Music/SFX 0-100 → `AudioServer.set_bus_volume_db( idx, linear_to_db(pct/100) )`.

Controls: sens 0.2-3.0 → `player.mouse_sens = 0.0022*mult`, invert_y bool flips pitch, bindings dict `action->{keycode,phys}` → `InputMap.action_erase/add_event`.

## Collision / Buses

Layers: 1 World, 2 Player, 4 Enemy, 8 Shrine. Masks: player 1, ray 5, shrine 2. Buses: Master→Music,SFX.

## Assets

- `res://assets/banner.jpg` — main-menu background, **copied from** `WEBSITE/banner.jpg` (1376×768 JPEG, 795KB). `main_menu.gd:_build()` loads via `load("res://assets/banner.jpg")` with `EXPAND_IGNORE_SIZE` + `STRETCH_KEEP_ASPECT_COVERED`; `BGDim`/`BGGradient` overlays keep text readable; `_start_bg_anim()` pulses `modulate`, `_open_settings()` dims to 0.6 + overlay 0.75. Keep source in `WEBSITE/` for web, copy to `assets/` for game — do not move, duplicate. Re-import via `Godot --import` (generates `assets/banner.jpg.import` uid `v8p3mx3x2ica`, `.godot/imported/banner.jpg-f411...ctex`; WEBSITE keeps separate `fada...`).

## Known Gaps

- Hills remain sphere meshes + sphere colliders layered on the trimesh terrain (visual mounds y×0.55); the terrain itself is the displaced mesh.
- No baked lightmaps/GI — lighting is realtime (`global_illumination/gi_mode="disabled"`).
- Sky/aurora/stars are a procedural shader in `default_env.tres` (no cubemap asset).
- `main.tscn` is a legacy fallback mirror of `game.tscn` (also has FillLight + Pause).
- `ui.gd` `toggle_redeem` now guards `get_tree().paused`.
- Settings `bindings` only for keys, mouse rebind only for shoot/aim.

See `docs/API.md`, `CONTROLS.md`, `PERKS.md`.

---

## Coverage TODO (ultra audit 2026-09-02)

- `Settings` + `PauseMenu` + `MainMenu` still thin in the runner — `test_game_version.gd` now gates version/changelog/menu naming. Still add `tests/test_settings_manager.gd` and `tests/test_pause_flow.gd` (headless-detached).
- `ui.gd` `_refresh_redeem` still has hardcoded `VITALITY`/`THRUSTERS`/… list — refactor to `GameState.perk_defs` generic or add test that fails when `perk_defs.size()!=6` so CONTRACT violation surfaces.
- `world.gd` terrain is displaced (128×128 + trimesh, biome tint/AO, 0.8.0); `tests/test_visual_fx.gd` greps the wiring but not runtime geometry — use `--scene res://scenes/game.tscn` headless boot as the smoke.
- `launch.bat` `docs` command currently opens file via associated app — on headless/CI it just prints path; document as such.
- Agent instructions live in root `AGENTS.md` (not a `DOCS/` tree). Keep AGENTS / DEVELOPMENT / ARCHITECTURE aligned.
