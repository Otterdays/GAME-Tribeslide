# CONTROLS — Tribeslide 0.10.0

## Input Map (project.godot)

```
W / Up    -> move_forward     (rebindable)
S         -> move_back        (rebindable)
A         -> move_left        (rebindable)
D         -> move_right       (rebindable)
Space     -> jump (tap) + jetpack (hold in air)
Shift     -> ski  (4194325, hold on ground)
Ctrl      -> crouch (4194326)
E         -> interact (heal at shrine)
Tab       -> redeem (perk menu, 4194309)
LMB (1)   -> shoot (active weapon: Repeater / Spinfusor / Volt Lance)
RMB (2)   -> aim (ADS: viewmodel rises to sight, spread ×0.4, less bob/sway)
1 / 2 / 3 -> select weapon (1 Aether Repeater, 2 Aether Spinfusor, 3 Volt Lance)
Q / Wheel -> cycle active weapon (smooth swap animation + adaptive crosshair)
V         -> toggle_camera (first-person ↔ collision-aware third-person shoulder camera; rebindable; FP hides the pilot body + seats the camera clear of it, 0.8.1)
Esc       -> ui_cancel — REDEEM close → PAUSE toggle → SETTINGS close / rebinder cancel
Mouse     -> look (yaw/pitch, via Settings sens 0.2-3.0×0.0022, invert_y, clamp -88..88, active camera)
```

> **0.5.3 fix:** `player.gd` movement now `inp.y = move_forward - move_back` (was inverted `back - forward` → W/S backwards). `wish_dir = (fwd * inp.y + right * inp.x).normalized()` so W=+1 forward, S=-1 back.

All rebindable except `ui_cancel` (reserved for Pause). Deadzone 0.5. Mouse captured in Game, visible in Menu/Pause/Redeem/Settings.

## Menu & Pause

- **MainMenu (Control):** `SINGLE PLAYER → game.tscn` (fallback `main.tscn` — now also has Pause), `MULTIPLAYER` toast, `SETTINGS` opens panel (dim bg), **`PATCH NOTES`** opens changelog overlay (`docs/CHANGELOG.md`), `QUIT`. `ESC` closes Patch Notes first, then Settings. Subtitle version = `GameVersion.current()`. Single click → `change_scene_to_file`.
- **Pause (CanvasLayer, ALWAYS):** In Game, `ESC` → `get_tree().paused=true` + PausePanel+Dim + mouse visible. Guards: won't pause if `ui.is_redeem_open()` or `player.is_dead` or settings rebinding. `RESUME` unpauses + captures, `SETTINGS` swaps panels (still paused), `QUIT TO MENU` unpauses → `main_menu.tscn`.
- **Redeem vs Pause:** `ui.gd toggle_redeem` bails if `get_tree().paused`; `Pause._unhandled_input` (with `PROCESS_MODE_ALWAYS` + `set_process_unhandled_input(true)`) checks `ui.is_redeem_open()`/`player.is_dead` before toggling; `player._input` `ui_cancel` only closes redeem and marks handled, so ESC when redeem open is consumed and never reaches Pause's `_unhandled_input`. `Pause._input` handles only Settings overlay ESC.

## Skiing — Core

Hold `Shift` on ground (`is_skiing = ski && is_on_floor()`). Friction `0.45*6` vs ground `6.5` (~14×), slope `slope_amount=1-normal.y` → `downhill=-normal.xz *38*amount*delta`, steering `accel 55*0.55 * clamp(1-speed/cap,0.15..1)`, soft caps `42*slide_mult *1.6 (ground) /1.75 (air)`, crouch `1.15` boost >8 m/s, FOV `75+clamp(speed-9,0..30)*0.9 + ski?4`, ski particles >6 m/s, head bob disabled while skiing.

Chain: slope → Shift downhill → Space jump at lip (coyote 0.15) → jet → land downhill → repeat.

## Jetpack

Hold `Space` in air `energy>0.5`. Thrust ` (28+4*thrusters)*(1+0.18*thrusters)/s`, drain `22/s`, regen `14+2.5*thrusters/s` (redeem `8/s`). Add `wish_dir*6*delta` if moving. `JetParticles` when jetting.

Settings `invert_y` flips pitch: `pitch += dy*sens` if invert else `pitch -= dy*sens`. `mouse_sens` multi via `Settings` signal.

## Combat, Redeem, UI (0.6.0 juice)

Shoot: `0.085s`, spread `0.008+heat*0.004+speed*0.00018` ×`lerp(1.0,0.4,aim_blend)` (RMB ADS), heat +0.18 decay 1.2 cap 6, dmg `18*damage_mult`, ray 400 mask `0b101`. Camera chooses the crosshair target and first-person `Muzzle` confirms an unobstructed route; the 60 ms tracer pulse follows that marker. Juice: heat-tinted muzzle flash, `EjectPort` energy-cell ejection, tracer, impact spray/scorch decal, floating damage numbers, capped rearward recoil + trauma camera shake. Landing (fall < -7 m/s) adds camera dip + snow-poof burst.

HUD: reactive crosshair (spread/heat gaps, ADS ticks, lock-on tint), hit marker (red X + ring on kill), directional damage blip + red vignette heartbeat, heat gauge with state text (VENTING—SLOW FIRE / HEAT RISING / INFINITE•READY), core punch, slide-up message, death slam.

Redeem `Tab` → grid 6 perks, heal `E` at shrine `2 cores→+35HP`, `ui_cancel` closes redeem.

Settings values affect Player `FOV` directly on both cameras (`Camera3D.fov`), camera mode startup, and WorldEnvironment `vol_fog/glow/tonemap_exposure/shadows`.

## Settings Panel Interaction

- Video/Audio sliders `value_changed`→`Settings.set_s` (instant apply+save). Controls: First/Third Person selector persists `controls.camera_mode`; rebind `toggle_camera` (default V) through `InputMap.action_erase/add_event` + `Settings.controls.bindings` dict + `save`, `Mouse` allowed for shoot/aim only. `RESET` uses `InputMap.load_from_project_settings` + `reset_section`.

## Tuning constants

See `player.gd` header + `ARCHITECTURE.md` table.


## ESC hierarchy (0.5.3)

```
ui_cancel pressed:
  1) Settings rebinder active → _cancel_rebind() stays in Settings (_unhandled_input)
  2) SettingsPanel visible → close_settings() (still paused if in Game) [Pause._input]
  3) Redeem open (Tab) → player._input ui_cancel → hud.toggle_redeem() + set_input_as_handled() [consumed]
  4) not redeem + not dead + not handled → Pause._unhandled_input → _handle_pause() → get_tree().paused=true (Dim+Panel, mouse visible)
  5) Paused → Pause._unhandled_input → _resume() or quit_to_menu
  6) MainMenu ChangelogPanel visible → _close_changelog() [MainMenu._input]
  7) MainMenu Settings → _close_settings() [MainMenu._input]
```
Priority prevents double-pause and lost mouse capture. Pause toggle is `_unhandled_input` so Player's handled redeem-close wins regardless of node order; `is_input_handled()` guard avoids double toggle.
