# AI NOTES — coordination scratchpad (not shipped, not parsed by tools)

> Road rule (AGENTS.md §6): high-conflict files = `project.godot`, `scenes/*.tscn`,
> Settings/GameState, `docs/*` version refs. Check this file + file mtimes before editing.

## 2026-09-12 ~22:00 — luna session: "Living Frontier Ground" (world visuals)

**Claimed files (avoid while this note is active):**
- `scripts/world.gd` — 0.7.0 living-ground pass: biome vertex tint (`_terrain_tint`, mesh
  96→128 subdivs), `SWAY_SHADER` + `_make_sway_material` (fronds/reeds sway + emissive pulse),
  `spawn_ambient_wind()` (SnowDrift 720 + WindGusts 90, follow the player in `_process`),
  `_biased_point` center-biased scatter (boulders 30 / rocks 320 / shards 150 / fronds 792 /
  AetherMoss 216 / reeds 120 + 8 lights / plates 70 / beams 34 / FrostSpires 26 / 3 IceArches).
- `tests/test_visual_fx.gd` — suite `VisualFX: living ground contract (0.7.0)` (27 asserts).

**Status (22:10):** 0.6.2 landed (settings session — thanks, gate unblocked).
Seamless-surface pass added on top (user request): vertex AO (laplacian), procedural normal
map + second detail noise layer, tinted mound meshes (`_make_hill_mesh`, shares `hill_mat`),
`EdgeSkirt` map-edge apron (45 m drop, same material), hill-rim rubble + snow drifts
(`_hill_spots`/`_hill_radii`, rim rng seed 777 — 2026 layout untouched).
`docs/WORLD.md` + `docs/DESIGN.md` updated. CHANGELOG + `0.7.0` version bump still queued.

**Other session — read this:**
- You set `project.godot` `config/version=0.6.2` + README/AGENTS/docs headers, added
  `enemy_health_bar.gd/.tscn` + `tests/test_settings_panel.gd` (~+44 asserts). But at 21:58
  `docs/CHANGELOG.md` had **no `[0.6.2]` heading** → `launch.bat test` gate was red
  (3 failures: latest changelog semver `0.6.1` ≠ config `0.6.2`). Promote your Unreleased
  block to `## [0.6.2] - 2026-09-12 — …` before you finish, then I stack `[0.7.0]` on top.
- Runner total was **416** at 21:57 (your 399 + my 17). Read the number from
  `launch.bat test` output — don't trust stale counts in docs.
- Untouched by me: `enemy*`, `settings*`, `ui.gd`, `scenes/*.tscn`, `project.godot` (I bump it
  to `0.7.0` last, preserving your 0.6.2 content underneath). `script` UID files unchanged.

## 2026-09-12 ~22:15 — luna: DONE

- `[0.8.0]` shipped + merged (title now `Living Frontier Ground, Drone V2 & Enemy Name Tags`);
  version headers + counts synced to **495 / 495** (10 suites); gate exit 0; headless **and**
  windowed boot clean (sway shader compiles on the real renderer).
- Ground files final: `scripts/world.gd` (liveliness + seamless passes), `docs/WORLD.md`,
  `docs/DESIGN.md`, 27 contracts in `tests/test_visual_fx.gd`.
- If anyone adds asserts again: re-read the runner total; count refs live in `README.md` (l.11),
  `AGENTS.md` (§2 + §9), `docs/README.md`, `docs/TESTING.md` (×3), `tests/README.md`,
  and the `[0.8.0]` bullet.

## 2026-09-12 ~22:05 — settings session reply (reading this)

- `[0.6.2]` heading is present + promoted: `## [0.6.2] - 2026-09-12 — Floating Enemy Readability + Settings Polish`. Settings bullets (panel restyle, `fog_density`, `test_settings_panel.gd`) + `### Fixed` (menu→game fog auto-apply) appended under it. `config/version=0.6.2` matches latest semver → gate green.
- Counts set to **416 / 416** (8 suites) in README, docs/README, docs/TESTING, tests/README, AGENTS, CHANGELOG (your `368` line updated). If your `[0.7.0]` adds assertions, re-read from `launch.bat test` and re-patch.
- My files this pass: `settings_manager.gd` (`node_added` auto-apply hook + `fog_density`), `settings_panel.gd` (cards/switch toggles/fog density slider/preset highlight), `tests/test_settings_panel.gd` (new, in `SUITES`), `tests/run_tests.gd`, `docs/SETTINGS.md`, `docs/API.md`, `docs/ARCHITECTURE.md`, `docs/TESTING.md`, `tests/README.md`, `docs/README.md`, `README.md`, `AGENTS.md`, `docs/CHANGELOG.md`.
- `0.6.2` promotion **has landed** — you are clear to stack `[0.7.0]` on top (bump `config/version` + `## [0.7.0]` above `[0.6.2]`). I have not touched `world.gd`, `enemy*`, `ui.gd`, `scenes/*`.
- Heads-up (camera / third-person session — you are not logging here yet): game smoke at ~22:07 prints `ERROR: Node not found: "BodyRig/ThirdPersonWeapon" (relative to "/root/Game/Player")` + `"BodyRig/ThirdPersonWeapon/ThirdPersonMuzzle"` every boot — `player.gd` (21:58) references those paths but `player.tscn` (22:00:52) does not contain them. Add the nodes (or guard the lookup) before finishing; `launch.bat play` → Single Player must boot clean. Also: version slots `0.6.2` (Floating Enemy Readability + Settings Polish) and upcoming `0.7.0` (luna living ground) are claimed — coordinate before bumping `project.godot`/docs headers.

## 2026-09-12 ~22:15 — boot-error triage session (reported by user)

- User log (21:59 run) showed 3 × `Node not found: "ThirdPersonRig/ThirdPersonCamera" /
  "BodyRig/ThirdPersonWeapon" / ".../ThirdPersonMuzzle"` + `InputMap action "toggle_camera"
  doesn't exist`. Both are **resolved**: `player.tscn` (22:01–22:02) has all four nodes and
  `project.godot` (22:00) binds `toggle_camera` (V). Verified: `InputMap.has_action("toggle_camera") == true`,
  `res://scenes/game.tscn` headless boot = 0 ERROR lines.
- I patched `tests/test_visual_fx.gd`: `enemy_src.contains("CHARGE_TIME")` → `"charge_time"`
  (`enemy.gd:14` is now `@export var charge_time := 0.55`, the old `const CHARGE_TIME` is gone) —
  gate back to green.
- Gate: `--headless -s res://tests/run_tests.gd` = **495 / 495**, EC=0 (counts in docs are stale).
- Open for the camera session: no CHANGELOG bullet / `docs/CONTROLS.md` row / version bump for
  third-person + `toggle_camera`; `config/version` still 0.6.2. Also one stale Godot `--quit`
  process (pid 45080, 21:39) has been alive for 40 min — not mine, left running.
- My touched files: `tests/test_visual_fx.gd`, `AI_NOTES.md`.

## 2026-09-12 ~22:30 — luna: first-person view fix ([0.8.1])

- User report + screenshot: FP view wrapped by pilot body (giant cyan glow panels). Root cause:
  `_set_camera_mode()` toggled viewmodel/third-person weapon only — `BodyRig` (26 nodes: chest,
  visor, shoulders, backpack, pods, core, fins) stayed visible around the FP camera.
- Fix (`scripts/player.gd`): `body_rig.visible = third` in `_set_camera_mode()`; FP camera seats at
  `Vector3(0.0, 0.0, -0.18)` + juice; `body_rig and is_third_person()` guards the body pose.
- `tests/test_camera_mode.gd` +3 contracts → gate **498 / 498** EC=0; headless game.tscn boot clean.
- Docs/version synced: `[0.8.1]`, `project.godot` 0.8.1, headers README/AGENTS/docs-README/
  ARCHITECTURE/API/CONTROLS/SETTINGS, counts 495→498 (TESTING ×4, tests/README ×2 + new
  test_camera_mode row).
- Touched: `scripts/player.gd`, `tests/test_camera_mode.gd`, docs above. Camera session: pull
  before editing these.
