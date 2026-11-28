# WORLD — Procedural Frontier (Living Displaced Terrain + Alien Atmosphere)

> **World tone (0.6.0):** earth-like displaced terrain (sin/cos heightfield, matching trimesh collider) under a procedural alien sky — gradient + twinkling stars + dual aurora bands + sun disk (sky shader in `default_env.tres`), sky-driven ambient + reflections, SSAO/SSR/glow + filmic grading, sun-aware fog + volumetric fog (`0.018`), cool cyan rim fill light. "Frontier frozen — alien earth hybrid." See `ARCHITECTURE.md` §Engine & Config / `SETTINGS.md` for fog/glow controls.
> **Procedural PBR ground (0.11.1):** `TerrainMesh` (`160×160`), all 55 `Hills` (`hill_mat`), and `EdgeSkirt` now share a world-space procedural PBR `ShaderMaterial` (`TERRAIN_SHADER` via `_make_terrain_material()`) — zero UV seams, wind-carved sastrugi snow ripples, stratified slope rock, reflective glacial ice basins, view-dependent snow micro-sparkle, pulsing aether lichen veins, and analytic world-space normal relief, plus close-range `PebbleField` (480) and `IceSheets` (140) micro-scatter — `scripts/world.gd`.

## World Tone — Earth Terrain + Alien Sky

The frontier is an earth-like landscape under an alien atmosphere. Ground elements are familiar: displaced terrain that actually rolls with `get_height()` (ski it — the collider matches the mesh 1:1), 55 flattened mounds, 35 stone pillar ruins (`0.22/0.23/0.26` rough `0.9`), 50 glowing crystal pickups (prism emission `0.15/0.95/0.6`), 5 shrine beacons (teal emission `2.2/3.5`) and the 0.6.0 dressing pass: boulders, rock fields, ice shards, frost fronds, glow reeds, wreck plates/beams and a half-buried crashed hull. The alien quality comes from the sky and post stack: a procedural sky shader (gradient zenith/horizon/dusk, twinkling star field, dual aurora bands, sun disk + halo), sky-driven ambient light and reflections, cyan bloom (glow levels 1-7), filmic tonemap + color grading (contrast 1.06 / saturation 1.18), sun-aware distance fog and volumetric fog (`density 0.018`, albedo `0.7/0.75/0.95`), and a cool cyan `FillLight` rim so shadow sides stay readable. A sun-like directional light (`Color(0.95,0.92,0.85)`, energy `1.35`, `light_angular_distance 0.6`, volumetric fog energy `1.6`) casts long CSM shadows. 0.7.0 keeps that palette and makes the ground itself alive: biome-tinted terrain (teal lichen in low basins, exposed rock on steep walls), drifting snow + wind streaks around the player, swaying vegetation, glowing moss beds and glacial arches. Combined: "frontier frozen — alien earth hybrid."

## Overview

`World` (`scripts/world.gd` + `scenes/world.tscn` bare Node3D) generates everything at `_ready()`. No baked terrain. Deterministic-ish via seeded RNG.

```
_ready():
  find player (group "player" else current_scene.find_child("Player"))
  _patch_noise init (seed 4242, freq 0.0016 — biome tint only)
  generate_terrain()
  spawn_shrines()
  spawn_enemies()
  spawn_props()
  spawn_environment_details()
  spawn_ambient_wind()
  _lift_player_above_terrain()
_process():
  wind layers follow the player (SnowDrift +7 y)
```

## Terrain

- **Size:** `terrain_size 1800` (square). No ground box — physics is the trimesh below.
- **Visual (0.11.1):** `PlaneMesh size 1800×1800, subdiv 160` (`160×160` quads, `11.25 m` spacing) → `ArrayMesh`. Every vertex Y comes from `get_height()`; normals are analytic central differences (eps 2 m) so lighting is smooth. Material: world-space procedural PBR `TERRAIN_SHADER` (`_make_terrain_material()`, shared with `Hills` and `EdgeSkirt`) combining wind-carved sastrugi, stratified rock on slopes, reflective glacial ice in low basins, distance-faded snow micro-sparkle, pulsing aether veins in lichen zones, and analytic world-space normal perturbation × per-vertex biome tint + laplacian AO.
- **Biome tint (0.7.0):** `_terrain_tint(x, z, ny)` bakes `ARRAY_COLOR` per vertex — snow `1.05/1.08/1.16`, rock `0.50/0.55/0.70` on steep walls (slope from `normal.y`), aether lichen `0.62/1.30/1.10` where basin height + patch noise are high; brightness wobbles `0.9 + patch*0.2`. Patch noise: `FastNoiseLite` seed `4242`, frequency `0.0016`, 3 octaves — color only, never height or physics. Multiplied in via `vertex_color_use_as_albedo`.
- **Collision (0.6.0):** `ConcavePolygonShape3D` trimesh built from the same vertex/index arrays (`StaticBody3D` "Terrain", layer 1) — visuals and physics always match.
- **Hills:** 55 instances (seed 1337), `x/z` uniform `±810` (half*0.9), skipped if `|pos|<45` (keep spawn clear). Each: `SphereMesh r 22..58, h 6..22` placed at `base_y = get_height(hx,hz)` + `h*0.25 -1.2`, scaled y 0.55 (flatten), noise material. Body `SphereShape r*0.92` at same pos, scaled y 0.55. Ski-friendly (wide, low) mounds layered on the displaced terrain.
- **Height fn:** `get_height(x,z) = sin(x*0.008)*8 + cos(z*0.006)*7 + sin(x*0.02+z*0.015)*3.5 + cos((x+z)*0.003)*6` — the single source for mesh Y, trimesh collision, hill/prop/detail placement and `_lift_player_above_terrain()`.

### Performance
- Terrain 128×128 ≈ 33k triangles + a matching trimesh shape — fine for Forward+. Details are MultiMeshes (320 rocks / 150 shards / 792 fronds / 216 moss / 120 reeds / 70 plates / 34 beams / 26 spires) + 3 ice arches + 2 particle wind layers.
- Sun-aware fog + volumetric fog (0.018, length 96 m) covers the distance; far 2200 (camera) matches terrain size.

## Environment Details (0.7.0 — Living Scatter)

`spawn_environment_details()` — deterministic seed 2026, all Y from `get_height()`. Placement uses **`_biased_point(rng, half, min_r)`**: uniform angle, radius `min_r + (0.96·half − min_r) · randf^1.8` — same layout every run but denser where you actually ski.

- **Boulders:** 30 collidable (r 2.2–5.5, min_r 45) — firefight cover.
- **RockField:** 320 small rocks (MultiMesh, no collision, min_r 30).
- **IceShards:** 150 emissive cones punched through the surface (min_r 35).
- **FrostFronds:** 792 swaying tufts across 72 clusters (11 each, min_r 40) — see Liveliness.
- **AetherMoss (new):** 216 glowing lichen lenses (72 clusters × 3, squashed emissive spheres hugging the ground, shadows off).
- **GlowReeds:** 120 swaying emissive stalks (min_r 40) + 8 green accent OmniLights placed on moss-cluster centers.
- **FrostSpires (new):** 26 tall ice-rock needles (10 m base height, scale 0.55–1.5, decorative) — vertical landmarks on the horizon.
- **WreckPlates / WreckBeams:** 70 half-buried hull plates + 34 crashed struts (min_r 60).
- **IceArches (new):** 3 glacial torus arches (tube-center ring 6.6 m, tube 1.1 m, min_r 240) with 2 box leg colliders each — ski through the opening, crash into the legs.
- **Hull landmark:** half-buried crashed ship at `(300, -360)` — main hull 34×6×11 + broken tail + glowing reactor leak; 2 static box colliders.
- Materials: `_make_noise_material()` (procedural noise albedo, optional emission) for rock/ice/wreck; `_make_sway_material()` (`SWAY_SHADER`) for fronds/reeds; MultiMesh everywhere to keep draw calls low.

## Liveliness (0.7.0)

- **Wind layers:** `spawn_ambient_wind()` builds two world-space `GPUParticles3D` layers — `SnowDrift` (720 soft-dot quads, 9 s life, box emitter ±60/±18, turbulence 0.6, `fixed_fps 30`) and `WindGusts` (90 speed-streak quads, 14–24 m/s, 1.6 s life). Both use `local_coords = false` and follow the player every frame (`World._process`: motes at `player + 7 y`, gusts at the player). Pure ambience — no collision, no gameplay effect.
- **Sway shader:** `SWAY_SHADER` (inline `Shader`, built by `_make_sway_material()`): bend weight `clamp((VERTEX.y + base_half) / 2·base_half, 0, 1)²` keeps bases planted while tips whip; phase = `TIME · sway_speed + world XZ`; MultiMesh per-instance color arrives as `COLOR` (captured to a varying); emission pulses `1 + pulse·sin(TIME·1.9 + world XZ)` so the reed glow breathes.
- **Moss beds:** frond clusters double as glowing lichen patches (moss lenses + accent lights), so the low ground reads as alive rather than empty snow.

## Shrines

- **Count:** 5, seed 42, angle uniform 0..TAU, dist `120..810` (`terrain_size*0.45`), Y ray-snapped to ground (Space ray 50 up→50 down mask 1) then `+0.6`.
- **Scene:** `shrine.tscn` Area3D (group shrine, layer 8 mask 2), Cylinder 3.0h r2.2, Mesh Cylinder 0.22→0.52 h2.2 + Torus r1.35 outer 0.14, emissive teal `2.2/3.5`, Beacon Omni 1.6 range 18, PointLight 0.9. Script `shrine.gd` handles pulse tween, rotate/bob, `player_in_range` flag.
- **Ground Decal:** Per shrine 14×6×14, modulate 0.1/0.9/0.6 (requires Decal support, Forward+).
- **Gameplay:** See `docs/PERKS.md` + `shrine.gd`: heal 35 for 2 cores, redeem perks.

## Enemies (Drones — V1 + V2 + V3 Interceptor, 0.10.0)

- **Count:** 14 total, `_spawn_one_enemy(at_pos=null)`. Variant pick: `randf() < enemy_v2_weight` (`0.25`) spawns `enemy_v2.tscn`, else `randf() < enemy_v3_weight` (`0.22`) spawns `enemy_v3.tscn`, else `enemy.tscn`.
- **Combat & AI (0.10.0):** All drones fire **dodgeable glowing plasma bolts** (`scripts/projectile.gd`) with **predictive aim leading** (`_predict_aim_point`), perform **reactive lateral dodge jukes** under fire (`_trigger_evade_juke`), and expose their glowing front optic as a **weakspot crit zone** (`1.5×` / `2.0×` with Volt Lance).
- **V2 (`enemy_v2.tscn` + `enemy_v2.gd`):** heavy variant with a **45-point regenerating energy shield** (`ShieldBubble`; shattering triggers a `0.85 s` stun + `SHIELD SHATTERED` callout; Volt Lance deals `1.6×` shield damage).
- **V3 Interceptor (`enemy_v3.tscn` + `enemy_v3.gd`):** fast emerald/gold flanker (`75 HP`, `speed 15.5`, `hover 4.8`, `7 cores`, `VS-XX` callsign) that performs periodic **turbo flank dashes** and fires **twin plasma bolts** (`TWIN_BOLTS 2`).
- **Respawn:** `on_enemy_killed(pos)`: `await timer 7..13`, if not inside tree return, if alive < enemy_count respawn near kill pos. Both variants share the `enemy` group, so the pool counts identically.
- **V1 (`enemy.tscn`):** CharacterBody3D group enemy layer 4, Sphere 0.52, Body SphereMesh 0.52 + Eye 0.14 + Omni red 1.8/6. `FlightHardware` adds a rotating cyan outer ring, side stabilizers, and fins around the gyro/eye/pod body so the drone reads clearly through fog and at speed. 55 HP, speed 9, hover 6, 4 cores, `shot_damage 12`, `charge_time 0.55`, single shot.
- **V2 (`enemy_v2.tscn` + `enemy_v2.gd`, 0.8.0):** heavy variant, `extends enemy.gd` — 0.7 sphere, 1.25× scale, twin eyes (`Eye` + `EyeR`) sharing one charge-pulse material duplicate, violet/orange emission palette (violet body, orange eyes, magenta flight ring). 110 HP, speed 11, hover 7, 9 cores, `shot_damage 16`, `charge_time 0.7` (longer, readable windup), and a 3-round burst volley (`BURST_ROUNDS`, spread cones, heavier recoil) instead of the single shot.
- **Health UI + name tags:** Each drone instances the separate `enemy_health_bar.tscn` billboard above its body. `Background`, `Fill`, `FillHighlight`, percent-only `Label`, and `NameTag` are independent presentation elements. `enemy.gd` feeds `set_health(health, max_health)` on spawn and damage plus `set_name_tag(...)` with a per-enemy callsign — V1 `DRONE VX-42`, V2 `DRONE V2 VK-07` (`display_name` + `callsign_prefix` exports). The bar shifts green → amber → red as health falls.
- **AI:** See `docs/ARCHITECTURE.md` + `enemy.gd` — chase >28, strafe <14, orbit else, hover bob 2.2 rad/s 0.6 amp, ray to ground to hover 6 + bob (V2 hover 7). V2 inherits all of it.
- **Combat:** LOS ray from `eye 0.3 up`, shoot if dist<85 and LOS clear (or collider in player group), cooldown 1.1..2.0 else 0.35, damage `shot_damage` (V1 12 / V2 16 per burst round), tracer cylinder 0.04.

## Props

Seed 999.

- **Pillars (Ruins):** 35, `x/z -864..864` (half*0.48), skip <40 from origin, Y ray snapped (30→-10) else 0.2, height 3.5..9, BoxMesh varying 1.8..3.2 xz, material 0.22/0.23/0.26 rough 0.9, StaticBody Box same size.
- **Crystals (Pickups):** 50, same bounds skip <50, Y ray 30→-10 +0.6 else 0, PrismMesh 0.6×1.2×0.6, emission 0.15/0.95/0.6 *2.5, alpha 0.85, rotation y random, tween bob 0.35 amplitude 1.2+rng. Area3D Sphere 1.6 (mask 2? code uses 2 and layer 4), on body_entered if player `add_cores(2)` + message, free crystal+area. Directly `GameState.message` also.

## Determinism

- Terrain hills seed 1337, shrines 42, props 999, environment details 2026 — fixed placements across runs (good for testing). Biome patch noise seed 4242 (color only; albedo noise textures seed 73 inside `_make_noise_material`). Scatter layout is seed-stable but center-biased (`_biased_point`, exponent 1.8). Enemy randomizes (`randomize()`), so varies; the two wind layers follow the player and are cosmetic only.
- `get_height` is pure sin/cos — deterministic, no noise texture; mesh + collider + props all sample it.

## Extending

- **Height collision:** Swap the trimesh for `HeightMapShape3D` if you outgrow `ConcavePolygonShape3D`; keep `get_height` the single source for mesh Y + spawn Y.
- **Details:** Extend `spawn_environment_details()` (same seed → stable layout); prefer MultiMesh for scatter, add StaticBody only for things you want to collide with.
- **Biomes:** extend `_terrain_tint` (slope + height + patch-noise blend already ships in 0.7.0) or branch on `atan2(z,x)` distance rings; keep `get_height` untouched — it is the physics source.
- **Shrine density:** Raise `shrine_count` or place by `terrain_size` scale; ensure ray snap still works (increase ray length if hills taller).
- **Enemy difficulty:** Scale `move_speed`/`hover`/`shoot_cd` by distance to origin; world already passes `dist` to spawn.

## Tests

`tests/test_world.gd` checks `get_height` determinism, hill counts, spawn ranges, ray snapping assumptions. Headless: terrain generation not executed (requires tree/physics) — tests call `get_height` pure and verify spawn math standalone. `tests/test_visual_fx.gd` additionally greps the detail scatter / trimesh / noise-material wiring (`spawn_environment_details`, `ConcavePolygonShape3D`, `_make_noise_material`, `MultiMesh`, `_lift_player_above_terrain`) plus floating hardware / health-bar contracts and the 0.7.0 living-ground suite (`_terrain_tint`, `ARRAY_COLOR`, `_biased_point`, `spawn_ambient_wind`, `SWAY_SHADER`, `AetherMoss`, `FrostSpires`, `IceArch`). `tests/test_enemy_v2.gd` covers the V2 scene/inheritance/stat contracts, the `enemy_v2_weight` spawn grep, and the name-tag element + API contracts.
