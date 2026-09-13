# API — GDScript Reference (0.5.5 — Menu + Settings + Patch Notes + Pause)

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
var defaults:Dictionary # {video:{resolution,window_mode,vsync,msaa,max_fps,fov,shadows,volumetric_fog,glow,brightness}, audio:{master,music,sfx,muted}, controls:{mouse_sens,invert_y,fov_slider}}
var settings:Dictionary # live (duplicate of defaults + loaded)
```

Defaults:
```gdscript
video = {resolution=Vector2i(1280,720), window_mode=0, vsync=1, msaa=1, max_fps=0, fov=90, shadows=2, vol_fog=true, glow=true, brightness=1.0}
audio = {master=80, music=75, sfx=85, muted=false}
controls = {mouse_sens=1.0, invert_y=false, fov_slider=90, bindings?:{}}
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
func _apply_video_deferred() # WorldEnvironment env volumetric/glow/tonemap_exposure; DirectionalLight shadow_enabled+blend_splits; player Camera fov — guards `get_tree().current_scene==null` on headless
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
- `volumetric_fog`/`glow` → `Environment.*`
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

## SettingsPanel (`res://scripts/settings_panel.gd`) — Panel (reusable)

Instanced by `MainMenu` and `PauseMenu` (size 780×560, `closed` signal).

```gdscript
extends Panel
signal closed
var tab_container:TabContainer
var is_rebinding:bool
var rebind_action:String, rebind_button:Button
var bindable_actions:PackedStringArray = ["move_forward","move_back","move_left","move_right","jump","ski","crouch","interact","redeem","shoot","aim"]

func _ready() # builds stylebox + root VBox header+tabs+footer, _refresh_from_settings()
func _build() / _make_row(parent,label) -> HBox / _build_visual_tab() / _build_audio_tab() / _build_controls_tab()
func _refresh_from_settings() # block_signals, set OptionButton.select / CheckBox.button_pressed / HSlider.value + label, for all 10 video + 4 audio + 3 controls
func _event_text_for(action:String) -> String # InputMap.action_get_events()[0] → OS.get_keycode_string or Mouse N
func _start_rebind(action,btn,label) # is_rebinding=true, btn PRESS KEY, process_unhandled_input, 5s timeout
func _cancel_rebind()
func _unhandled_input(event:InputEvent) # Key → erase+add InputEventKey, save to Settings.controls.bindings dict; Mouse for shoot/aim
func _reset_controls() # InputMap.load_from_project_settings + erase bindings + Settings.reset_section("controls")
func _reset_all() # reset_section video+audio+controls + Settings.apply_all()
func _play_test(bus:String) # synthesizes 0.12s WAV 440/880Hz + rand, AudioStreamWAV, AudioStreamPlayer on bus
func _input(event) # ui_cancel cancel rebinder
```

Signals from controls: `value_changed`→`Settings.set_s`, `item_selected`→`set_s`, `toggled`→`set_s`. No save spam due to `set_block_signals` in refresh.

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

## Player (`res://scripts/player.gd`) — CharacterBody3D (0.5.3 fix)

W/S fix + Settings integration:
```gdscript
var mouse_sens_base := 0.0022
var mouse_sens := 0.0022
var invert_y:bool
func _ready() # + reads Settings mouse_sens/invert_y/fov, connects setting_changed
func _on_setting_changed(section,key,value) # sens→mouse_sens, invert_y, fov→cam.fov
func _input(event) # pitch uses invert_y, ui_cancel only closes redeem (marks handled, lets Pause own ESC), click recapture checks Pause.is_paused
# _physics_process fix (0.5.3): inp.y = move_forward - move_back (was inverted)
# wish_dir = (fwd * inp.y + right * inp.x).normalized()  # fwd=-basis.z, right=basis.x
```

Rest identical: tuning vars, ski/jet physics, shooting, damage, die/respawn.

---

## World / Enemy / Shrine / UI / crosshair_draw

Unchanged except `ui.gd` `toggle_redeem()` now guards `if get_tree().paused: return` to not open redeem while paused.

See ARCHITECTURE for values.

---

## WEBSITE (`WEBSITE/` — not GDScript)

`index.html` + `style.css` + `main.js` + `banner.jpg` + 3 promo JPGs — interactive landing with gallery strip (KEY ART/DOGFIGHT/SHRINE/MACH SKI), Momentum Lab, Perk Matrix. Source art for `assets/banner.jpg` (duplicated into game). Not an API; editing requires no Godot. If you update promo art, overwrite **both** `WEBSITE/*.jpg` and `assets/banner.jpg` then `Godot --import` / `launch.bat check`.
