# API — GDScript Reference (0.12.2 — Independent Weapon Models & Refined Repeater)

All paths `res://scripts/*.gd`. Autoloads `Settings` + `GameState` globally.

---

## Settings (`res://scripts/settings_manager.gd`) — Node autoload (first)

### Signals
```gdscript
signal setting_changed(section:String, key:String, value)
signal video_applied
signal audio_applied
```

### Const
```gdscript
const PATH := "user://settings.cfg"
var defaults:Dictionary # {video:{resolution,window_mode,vsync,msaa,max_fps,fov,shadows,volumetric_fog,fog_enabled,fog_density,glow,brightness}, audio:{master,music,sfx,muted}, controls:{mouse_sens,invert_y,fov_slider,camera_mode}}
var settings:Dictionary # live (duplicate of defaults + loaded)
```

Defaults:
```gdscript
video = {resolution=Vector2i(1280,720), window_mode=0, vsync=1, msaa=1, max_fps=0, fov=90, shadows=2, vol_fog=true, fog_enabled=true, fog_density=0.003, glow=true, brightness=1.0}
audio = {master=80, music=75, sfx=85, muted=false}
controls = {mouse_sens=1.0, invert_y=false, fov_slider=90, camera_mode="first_person", bindings?:{}}
```

### Methods
```gdscript
func _ready() # _ensure_buses() + load_settings() + apply_all()
func _ensure_buses() # adds Music/SFX if count==1
func load_settings() # ConfigFile PATH, coerce Vector2i string, also loads controls.bindings if present
func save_settings() # ConfigFile set_value per key → save PATH
func get_s(section,key) -> Variant
func set_s(section,key,value, apply_now=true, save_now=true) # emits setting_changed, save, match apply_video/audio/controls
func apply_all() # video+audio+controls
func apply_video() # window_mode/res/vsync/msaa/max_fps immediately; deferred fog/glow/brightness/shadows/fov
func _apply_video_deferred() # every WorldEnvironment: volumetric_fog/fog_enabled/fog_density/glow/tonemap_exposure; DirectionalLight shadow_enabled+blend_splits; player Camera fov — guards `get_tree().current_scene==null` on headless
func _on_node_added(node:Node) # since 0.6.2 — WorldEnvironment/DirectionalLight3D entering the tree re-runs _apply_video_deferred (menu-set fog/glow/brightness reach game.tscn on load)
func apply_audio() # for Master/Music/SFX: idx=get_bus_index(name), pct→linear_to_db, set_bus_volume_db + set_bus_mute(muted||pct==0)
func apply_controls() # if bindings dict present: for each action InputMap.action_erase/add_event(InputEventKey)
func linear_to_db(linear:float) -> float # 20*log10, -80 if 0
func reset_section(section:String) # defaults duplicate + save + apply_all
```

### Video Functional Mapping
- `resolution` Vector2i only in Windowed; Fullscreen native; Borderless = windowed borderless + screen size
- `window_mode` 0 Windowed,1 Fullscreen,2 Borderless; `vsync` 0 Off 1 On → `DisplayServer.window_set_vsync_mode(ENABLED/DISABLED)`
- `msaa` 0 Off(FXAA),1 2×,2 4×,3 8× → `Viewport.msaa_3d` + `screen_space_aa`
- `max_fps` 0,30,60,120,144,240 → `Engine.max_fps`
- `fov` 70-100 → `Camera3D.fov`
- `shadows` 0 Off,1 Low,2 Med,3 High → `DirectionalLight.shadow_enabled` + `blend_splits`
- `volumetric_fog`/`fog_enabled`/`fog_density`/`glow` → `Environment.*` (distance fog density clamped 0-0.05)
- `brightness` 0.7-1.3 → `Environment.tonemap_exposure`

### Example
```gdscript
Settings.set_s("video","fov", 90)
Settings.set_s("audio","master", 50)
print(Settings.get_s("controls","mouse_sens"))
Settings.reset_section("video")
```

---

## GameState (`res://scripts/game_state.gd`) — Node autoload (second)

See previous entry; unchanged except now loads after Settings. Same `perk_defs` 6 perks, same `get_*`, `try_buy`, `add_cores`, `save/load` `tribeslide_save.json`.

---

## FX (`res://scripts/fx.gd`) — static library (0.6.0, no autoload, headless-safe)

Shared combat/world "juice". Every spawner is null-host safe (returns early) and frees its nodes via tweens that ignore `Engine.time_scale` (death slow-mo never leaks one-shot FX).

```gdscript
static func heat_color(heat, heat_max) -> Color      # cyan→orange→red ramp (muzzle tint / vents / HUD)
static func trauma_offset(trauma, phase) -> Vector3  # camera shake offset, |amp| <= trauma²·0.09, deterministic
static func crosshair_gap(spread_ratio) -> float     # lerp 5..20 px
static func particle_burst(root, pos, dir, count, col_a, col_b, vel_min, vel_max, size_min, size_max, life, gravity_y:=-9.0, spread:=40.0, quad:=false)
static func tracer(root, from, to, color, width:=0.03)          # emissive beam, 0.045s
static func muzzle_flash(muzzle:Node3D, color:=cyan, energy:=6.0, scale:=1.0)  # star + core + omni pop
static func impact(root, pos, normal, hit_enemy:=false)         # enemy: cyan discharge + light; world: sparks + dust + scorch
static func scorch(root, pos, normal, radius:=0.55)             # fading dark decal (surface-aligned)
static func explosion(root, pos, scale:=1.0)                    # blast core + shock ring + sparks + smoke + debris + light
static func debris(root, pos, count:=6, energy:=7.0)            # tumbling tween chunks
static func vent_shard(root, origin:Transform3D, eject_vel, tint:=cyan)  # ejected energy cell
static func damage_number(root, pos, amount:int, color:=amber)  # billboard Label3D rise + fade
```

---

## SettingsPanel (`res://scripts/settings_panel.gd`) — Panel (reusable)

Instanced by `MainMenu` and `PauseMenu` (size 780×560, `closed` signal).

```gdscript
extends Panel
signal closed
var tab_container:TabContainer
var is_rebinding:bool
var rebind_action:String, rebind_button:Button
var bindable_actions:PackedStringArray = ["move_forward","move_back","move_left","move_right","jump","ski","crouch","interact","redeem","shoot","aim"]

func _ready() # _style_panel() + root VBox header+tabs+footer, _refresh_from_settings()
func _build() / _make_row(parent,label) -> HBox / _build_visual_tab() / _build_audio_tab() / _build_controls_tab()
func _style_panel()/_style_tabs(tc)/_style_button(btn,accent,active)/_style_slider(sl)/_card(parent)->VBoxContainer/_section_header(parent,text) # 0.6.2 styling helpers
func _make_toggle(parent,name,label,desc,tip) -> CheckButton # switch-style toggle + description line (ATMOSPHERE fog/glow)
func _refresh_from_settings() # block_signals, set OptionButton.select / CheckButton.button_pressed / HSlider.value + label, for all video + 4 audio + 3 controls + fog density + preset highlight
func _fog_density_enabled(on) # dims FogDensitySlider/Lab when distance fog off
func _refresh_preset_buttons() # highlights active preset (Settings video.preset), ultra keeps accent
func _event_text_for(action:String) -> String # InputMap.action_get_events()[0] → OS.get_keycode_string or Mouse N
func _start_rebind(action,btn,label) # is_rebinding=true, btn PRESS KEY, process_unhandled_input, 5s timeout
func _cancel_rebind()
func _unhandled_input(event:InputEvent) # Key → erase+add InputEventKey, save to Settings.controls.bindings dict; Mouse for shoot/aim
func _reset_controls() # InputMap.load_from_project_settings + erase bindings + Settings.reset_section("controls")
func _reset_all() # reset_section video+audio+controls + Settings.apply_all()
func _play_test(bus:String) # synthesizes 0.12s WAV 440/880Hz + rand, AudioStreamWAV, AudioStreamPlayer on bus
func _input(event) # ui_cancel cancel rebinder
```

Signals from controls: `value_changed`→`Settings.set_s`, `item_selected`→`set_s`, `toggled`→`set_s`. No save spam due to `set_block_signals` in refresh. Node names (`ResOpt`, `FogCheck`, `DistFogCheck`, `FogDensitySlider`, `BrightSlider`, `SensSlider`, `Key_<action>`…) are the refresh contract — `_refresh_from_settings` finds them via `find_child`; `tests/test_settings_panel.gd` guards them.

---

## MainMenu (`res://scripts/main_menu.gd`) — Control (entry)

```gdscript
extends Control
var settings_panel:Panel
var changelog_panel:Panel
var bg_tween:Tween
func _ready() # Settings.apply_all(), _build(), mouse visible, paused=false, pulse tween
func _build() # BG TextureRect + BGDim + BGGradient + CenterContainer VBox: TRIBESLIDE, VersionLabel (v{GameVersion.current()}), BtnSingle/Multi/Settings/Changelog/Quit, SettingsPanel + ChangelogPanel (780×560 hidden), Toast
func _make_btn(txt,col:Color) -> Button # 460×46, StyleBoxFlat normal/hover
func _start_bg_anim() # if TextureRect tween modulate 1.0↔0.88 loop else tween color 0.02→0.04
func _on_single() # target game.tscn fallback main.tscn → change_scene_to_file
func _on_multi() # _show_toast "MULTIPLAYER — ..."
func _open_settings() / _close_settings() # exclusive overlay, dim, Settings.apply_all()
func _open_changelog() / _close_changelog() # exclusive overlay, changelog_panel.refresh()
func _set_overlay_dim(active) # BGDim 0.58↔0.75 + BG modulate
func _show_toast(txt,col) # fade 1.6+0.5
func _center_overlays() # vp centering both panels
func _input(event) # ui_cancel: ChangelogPanel first, then Settings
```

---

## GameVersion (`res://scripts/game_version.gd`) — RefCounted (static)

Canonical version + Keep a Changelog parser. Not an autoload.

```gdscript
const CHANGELOG_PATH := "res://docs/CHANGELOG.md"
static func current() -> String # ProjectSettings application/config/version
static func load_raw() -> String
static func parse_entries(md:String) -> Array # [{version,date,title,added,changed,fixed,removed,updated,all}]
static func latest_released(entries=[]) -> String # first MAJOR.MINOR.PATCH heading
static func player_bbcode(entries=[], max_entries=8) -> String # RichTextLabel source
```

Headings understood: `## [Unreleased]`, `## [X.Y.Z] - YYYY-MM-DD — title`, legacy `## Unreleased — date Title (X.Y.Z)`. Stops at `## How to log`.

---

## ChangelogPanel (`res://scripts/changelog_panel.gd`) — Panel

Instanced by `MainMenu` (size 780×560, `closed` signal). Title `PATCH NOTES • v{current()}`. Body is `GameVersion.player_bbcode()`. Close button + `ESC` via parent.

```gdscript
extends Panel
signal closed
func refresh() # reload changelog into RichTextLabel
```

---

## PauseMenu (`res://scripts/pause_menu.gd`) — CanvasLayer (PROCESS_MODE_ALWAYS, layer 20) — 0.5.3

Split-input design fixes single-player ESC:

```gdscript
extends CanvasLayer
var pause_panel:Panel, settings_panel:Panel
var is_paused:bool
func _ready() # PROCESS_MODE_ALWAYS, _build(), visible false, set_process_input(true) + set_process_unhandled_input(true)
func _build() # Dim ColorRect(0,0,0,0.55) + PausePanel 460×380 VBox PAUSED/RESUME/SETTINGS/QUIT + SettingsPanel(closed→_close_settings), _center()
func _make_btn(txt,col) -> Button # 420×44
func _center() # vp centering for both panels
func _process(_d) # _center()
func _input(event) # ONLY Settings overlay: if settings_panel.visible + ui_cancel → close_settings + handled; else return (let Player handle redeem)
func _unhandled_input(event) # if is_input_handled() skip; else _handle_pause()
func _handle_pause(event) # guards settings visible, ui.is_redeem_open(), player.is_dead; ui_cancel → _pause()/_resume() + handled
func _pause() # is_paused=true, get_tree().paused=true, PausePanel+Dim visible, mouse visible
func _resume() # if settings visible closes it, else unpause, hide, mouse captured
func _open_settings() # PausePanel hide, SettingsPanel show, keep paused
func _close_settings() # hide settings, show pause if still paused, Settings.apply_all()
func _quit_to_menu() # unpause → change_scene_to_file(main_menu.tscn)
```

---

## Player (`res://scripts/player.gd`) — CharacterBody3D (0.5.3 W/S fix + 0.7.0 camera/pilot)

Settings integration + visual overhaul state:
```gdscript
var mouse_sens_base := 0.0022
var mouse_sens := 0.0022
var invert_y:bool
var camera_mode:String # first_person / third_person; toggle_camera defaults to V
# 0.6.0 juice state
var is_aiming:bool, aim_blend:float         # RMB ADS: viewmodel hip→sight, spread ×0.4
var trauma:float, shake_phase:float         # camera shake energy → FX.trauma_offset()
var recoil_pitch:float, land_dip:float      # fire kick / landing camera dip
var yaw_vel:float, crouch_blend:float, jet_blend:float
func _ready() # + reads Settings mouse_sens/invert_y/fov/camera_mode, connects setting_changed
func _on_setting_changed(section,key,value) # sens→mouse_sens, invert_y, fov→both cameras, camera_mode→setter
func _set_camera_mode(mode, persist=false) # switches current camera + viewmodel; 0.8.1: FP hides the BodyRig pilot body (body_rig.visible = third)
func _active_camera() -> Camera3D # current firing/crosshair camera
func is_third_person() -> bool
func _update_third_person_camera(delta,bob_t,spd_ratio) # shoulder offset + world collision query
func _input(event) # pitch uses invert_y, ui_cancel only closes redeem (marks handled, lets Pause own ESC), click recapture checks Pause.is_paused
func _process(delta) # camera juice (FP seat z -0.18 + trauma/dip/speed bob/turn roll), viewmodel pose (hip↔ADS + sway + recoil), heat-vent glow ramp, BodyRig lean/crouch squash (third-person only), JetLight blend
func _try_shoot() # camera aim + first-person muzzle-path confirmation; heat-tinted FX.muzzle_flash + EjectPort FX.vent_shard + muzzle-follow FX.tracer + FX.impact + FX.damage_number; capped recoil + trauma kick
func _update_landing(fall_speed) # landing dip + trauma + snow-poof burst when fall < -7 m/s
func take_damage(amount, from) # HUD hit_flash(dir_angle): front 0, right + (atan2 in cam space)
# _physics_process fix (0.5.3): inp.y = move_forward - move_back (was inverted)
# wish_dir = (fwd * inp.y + right * inp.x).normalized()  # fwd=-basis.z, right=basis.x
```

`scenes/player.tscn`: `Head/Camera3D/Gun` thick Aether Repeater rifle viewmodel + `ThirdPersonRig/ThirdPersonCamera` and active ray; `BodyRig` armored pilot (Helmet/Visor/ShoulderL/R/ArmL/R/Backpack/JetPodL/R/Core/FinL/R/skis) with `ThirdPersonWeapon/ThirdPersonMuzzle`; `SkiParticles`/`JetParticles`/`JetSmoke`/`JetLight`.

---

## World / Projectile / Enemy / EnemyV2 / EnemyV3 / Shrine / UI / crosshair_draw (0.10.0)

- **Projectile** (`projectile.gd`, 0.10.0): ray-stepped `Node3D` projectile (`setup(kind, pos, vel, dmg, color, owner, splash_dmg, splash_radius)`). Supports `"spinfusor"` (spinning disc, direct hit + `BLUE PLATE SPECIAL!`, radial splash, Tribes self-impulse disc-jumping) and `"enemy_bolt"` (dodgeable enemy plasma bolt).
- **Enemy** (`enemy.gd`, 0.10.0): exported `charge_time`, `shot_damage`, `max_shield`, `dodge_impulse`, `bolt_speed`, `lead_factor`, `callsign_prefix`; `take_weapon_damage(amount, from_pos, hit_pos, weapon_tag)` handles front optic weakspot crits (`is_weakspot_hit`), energy shield absorption/shatter stun (`_build_shield_bubble`), and reactive lateral dodge jukes (`_trigger_evade_juke`); `_predict_aim_point()` leads moving targets for `shoot_at_player()` plasma bolts.
- **EnemyV2** (`enemy_v2.gd` + `enemy_v2.tscn`, 0.8.0 → 0.10.0): heavy variant (`extends enemy.gd`) — 110 HP, **45-pt regenerating energy shield**, 3-round predictive plasma burst (`BURST_ROUNDS 3`), `DRONE V2 VK-XX`.
- **EnemyV3** (`enemy_v3.gd` + `enemy_v3.tscn`, 0.10.0): fast **Interceptor** flanker (`extends enemy.gd`) — 75 HP, `move_speed 15.5`, periodic turbo flank dash (`dash_impulse 22`), twin plasma bolts (`TWIN_BOLTS 2`), `INTERCEPTOR VS-XX`. See `docs/ARSENAL_AND_ENEMIES.md`.
- **EnemyHealthBar** (`enemy_health_bar.gd` + `enemy_health_bar.tscn`): reusable Node3D renderer with `set_health(current, maximum)` and `set_name_tag(text)`. Billboard `Background`, `Fill`, `FillHighlight`, `Label`, and `NameTag` elements are independent of enemy AI and can be instanced by future flying enemy types.
- **UI** (`ui.gd`): `_build_hud()` builds the vignette TextureRect (radial red damage heartbeat), health/energy card ("◆ TRIBESLIDE // AETHER FRONTIER"), 56×56 crosshair, ammo card with `heat_bar` + `heat_state_label`. API: `hit_flash(dir_angle := -999.0)` (vignette + crosshair damage blip), `hitmarker(kill:bool)` (X hit-marker; red X + ring on kill), `_update_heat(player)` (`HEAT_MAX = 6.0` — VENTING—SLOW FIRE / HEAT RISING / INFINITE•READY), `_feed_crosshair(player)` (mirrors `player._try_shoot` spread formula; ray lock-on via `Head/Camera3D/RayCast3D`). `show_msg` slides up, `toggle_redeem` pops in, `show_death` slams in, `update_cores` punches; `toggle_redeem()` still guards `if get_tree().paused: return`.
- **crosshair_draw.gd**: property contract fed by `ui.gd` — `spread_ratio`, `heat_ratio`, `aim_blend`, `locked`, `hit_timer`, `kill_timer`, `dmg_angle` (sentinel -999.0), `dmg_timer`. `_process` decays timers; `_draw` renders outline ticks (gap = `FX.crosshair_gap`), heat ring arc (`FX.heat_color`), ADS corner ticks, lock-on tint, hit/kill markers and the damage-direction arc.
- **World** (`world.gd`): see `docs/WORLD.md` — displaced 160×160 terrain + trimesh collider, world-space PBR `TERRAIN_SHADER` (`_make_terrain_material()` shared by `TerrainMesh`, `Hills`, `EdgeSkirt`), biome vertex tint (`_terrain_tint`, laplacian AO via the `ao` param), seamless pass (`_make_hill_mesh` slope-blended mounds, `_build_edge_skirt` apron, `HillRubble`/`SnowDrifts` rims, `PebbleField`/`IceSheets` micro-scatter), player-following wind (`spawn_ambient_wind`), sway material (`_make_sway_material` + `SWAY_SHADER`), center-biased detail scatter (`_biased_point`, seed 2026), `_make_noise_material(..., normal_scale, detail)` layers, `_lift_player_above_terrain()`, weighted drone spawns (`enemy_v2_weight`, `enemy_v3_weight`).

---

## WEBSITE (`WEBSITE/` — not GDScript)

`index.html` + `style.css` + `main.js` + `banner.jpg` + 3 promo JPGs — interactive landing with gallery strip (KEY ART/DOGFIGHT/SHRINE/MACH SKI), Momentum Lab, Perk Matrix. Source art for `assets/banner.jpg` (duplicated into game). Not an API; editing requires no Godot. If you update promo art, overwrite **both** `WEBSITE/*.jpg` and `assets/banner.jpg` then `Godot --import` / `launch.bat check`.
