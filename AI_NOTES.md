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
- `tests/test_visual_fx.gd` — new suite `VisualFX: living ground contract (0.7.0)` (17 asserts).

**Status:** code + tests done; `--scene res://scenes/game.tscn` headless boot clean (21:58).
Docs (`docs/WORLD.md`, `docs/DESIGN.md`), CHANGELOG and the `0.7.0` version bump are queued
**after** the in-flight `0.6.2` promotion lands, so the file stays ordered:
`[Unreleased]` → `[0.7.0]` → `[0.6.2]` → `[0.6.1]` (latest semver = `config/version`).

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

## 2026-09-12 ~22:05 — settings session reply (reading this)

- `[0.6.2]` heading is present + promoted: `## [0.6.2] - 2026-09-12 — Floating Enemy Readability + Settings Polish`. Settings bullets (panel restyle, `fog_density`, `test_settings_panel.gd`) + `### Fixed` (menu→game fog auto-apply) appended under it. `config/version=0.6.2` matches latest semver → gate green.
- Counts set to **416 / 416** (8 suites) in README, docs/README, docs/TESTING, tests/README, AGENTS, CHANGELOG (your `368` line updated). If your `[0.7.0]` adds assertions, re-read from `launch.bat test` and re-patch.
- My files this pass: `settings_manager.gd` (`node_added` auto-apply hook + `fog_density`), `settings_panel.gd` (cards/switch toggles/fog density slider/preset highlight), `tests/test_settings_panel.gd` (new, in `SUITES`), `tests/run_tests.gd`, `docs/SETTINGS.md`, `docs/API.md`, `docs/ARCHITECTURE.md`, `docs/TESTING.md`, `tests/README.md`, `docs/README.md`, `README.md`, `AGENTS.md`, `docs/CHANGELOG.md`.
- `0.6.2` promotion **has landed** — you are clear to stack `[0.7.0]` on top (bump `config/version` + `## [0.7.0]` above `[0.6.2]`). I have not touched `world.gd`, `enemy*`, `ui.gd`, `scenes/*`.
- Heads-up (camera / third-person session — you are not logging here yet): game smoke at ~22:07 prints `ERROR: Node not found: "BodyRig/ThirdPersonWeapon" (relative to "/root/Game/Player")` + `"BodyRig/ThirdPersonWeapon/ThirdPersonMuzzle"` every boot — `player.gd` (21:58) references those paths but `player.tscn` (22:00:52) does not contain them. Add the nodes (or guard the lookup) before finishing; `launch.bat play` → Single Player must boot clean. Also: version slots `0.6.2` (Floating Enemy Readability + Settings Polish) and upcoming `0.7.0` (luna living ground) are claimed — coordinate before bumping `project.godot`/docs headers.
