# WORLD — Procedural Frontier (Displaced Terrain + Alien Atmosphere)

> **World tone (0.6.0):** earth-like displaced terrain (sin/cos heightfield, matching trimesh collider) under a procedural alien sky — gradient + twinkling stars + dual aurora bands + sun disk (sky shader in `default_env.tres`), sky-driven ambient + reflections, SSAO/SSR/glow + filmic grading, sun-aware fog + volumetric fog (`0.018`), cool cyan rim fill light. "Frontier frozen — alien earth hybrid." See `ARCHITECTURE.md` §Engine & Config / `SETTINGS.md` for fog/glow controls.

## World Tone — Earth Terrain + Alien Sky

The frontier is an earth-like landscape under an alien atmosphere. Ground elements are familiar: displaced terrain that actually rolls with `get_height()` (ski it — the collider matches the mesh 1:1), 55 flattened mounds, 35 stone pillar ruins (`0.22/0.23/0.26` rough `0.9`), 50 glowing crystal pickups (prism emission `0.15/0.95/0.6`), 5 shrine beacons (teal emission `2.2/3.5`) and the 0.6.0 dressing pass: boulders, rock fields, ice shards, frost fronds, glow reeds, wreck plates/beams and a half-buried crashed hull. The alien quality comes from the sky and post stack: a procedural sky shader (gradient zenith/horizon/dusk, twinkling star field, dual aurora bands, sun disk + halo), sky-driven ambient light and reflections, cyan bloom (glow levels 1-7), filmic tonemap + color grading (contrast 1.06 / saturation 1.18), sun-aware distance fog and volumetric fog (`density 0.018`, albedo `0.7/0.75/0.95`), and a cool cyan `FillLight` rim so shadow sides stay readable. A sun-like directional light (`Color(0.95,0.92,0.85)`, energy `1.35`, `light_angular_distance 0.6`, volumetric fog energy `1.6`) casts long CSM shadows. Combined: "frontier frozen — alien earth hybrid."

## Overview

`World` (`scripts/world.gd` + `scenes/world.tscn` bare Node3D) generates everything at `_ready()`. No baked terrain. Deterministic-ish via seeded RNG.

```
_ready():
  find player (group "player" else current_scene.find_child("Player"))
  generate_terrain()
  spawn_shrines()
  spawn_enemies()
  spawn_props()
  spawn_environment_details()
  _lift_player_above_terrain()
```

## Terrain

- **Size:** `terrain_size 1800` (square). No ground box — physics is the trimesh below.
- **Visual (0.6.0):** `PlaneMesh size 1800×1800, subdiv 96` (96×96 quads) → `ArrayMesh`. Every vertex Y comes from `get_height()`; normals are analytic central differences (eps 2 m) so lighting is smooth. Material: procedural noise (`_make_noise_material`, albedo 0.30/0.34/0.42, roughness 0.96).
- **Collision (0.6.0):** `ConcavePolygonShape3D` trimesh built from the same vertex/index arrays (`StaticBody3D` "Terrain", layer 1) — visuals and physics always match.
- **Hills:** 55 instances (seed 1337), `x/z` uniform `±810` (half*0.9), skipped if `|pos|<45` (keep spawn clear). Each: `SphereMesh r 22..58, h 6..22` placed at `base_y = get_height(hx,hz)` + `h*0.25 -1.2`, scaled y 0.55 (flatten), noise material. Body `SphereShape r*0.92` at same pos, scaled y 0.55. Ski-friendly (wide, low) mounds layered on the displaced terrain.
- **Height fn:** `get_height(x,z) = sin(x*0.008)*8 + cos(z*0.006)*7 + sin(x*0.02+z*0.015)*3.5 + cos((x+z)*0.003)*6` — the single source for mesh Y, trimesh collision, hill/prop/detail placement and `_lift_player_above_terrain()`.

### Performance
- Terrain 96×96 ≈ 18k triangles + trimesh shape fine for Forward+. Details are MultiMeshes (190/96/440/60/50/26 instances).
- Sun-aware fog + volumetric fog (0.018, length 96 m) covers the distance; far 2200 (camera) matches terrain size.

## Environment Details (0.6.0)

`spawn_environment_details()` — deterministic seed 2026, all Y from `get_height()`:

- **Boulders:** 24 collidable (r 2.2–5.5) — firefight cover, skip <45 from origin.
- **RockField:** 190 small rocks (MultiMesh, no collision).
- **IceShards:** 96 emissive cones punched through the surface.
- **FrostFronds:** 440 vegetation tufts across 40 clusters (11 each).
- **GlowReeds:** 60 emissive reeds + 5 green accent OmniLights.
- **WreckPlates / WreckBeams:** 50 half-buried hull plates + 26 crashed struts.
- **Hull landmark:** half-buried crashed ship at `(300, -360)` — main hull 34×6×11 + broken tail + glowing reactor leak; 2 static box colliders.
- All materials are `_make_noise_material()` (procedural noise albedo, optional emission); scatter uses MultiMesh to keep draw calls low.

## Shrines

- **Count:** 5, seed 42, angle uniform 0..TAU, dist `120..810` (`terrain_size*0.45`), Y ray-snapped to ground (Space ray 50 up→50 down mask 1) then `+0.6`.
- **Scene:** `shrine.tscn` Area3D (group shrine, layer 8 mask 2), Cylinder 3.0h r2.2, Mesh Cylinder 0.22→0.52 h2.2 + Torus r1.35 outer 0.14, emissive teal `2.2/3.5`, Beacon Omni 1.6 range 18, PointLight 0.9. Script `shrine.gd` handles pulse tween, rotate/bob, `player_in_range` flag.
- **Ground Decal:** Per shrine 14×6×14, modulate 0.1/0.9/0.6 (requires Decal support, Forward+).
- **Gameplay:** See `docs/PERKS.md` + `shrine.gd`: heal 35 for 2 cores, redeem perks.

## Enemies (Drones, 0.6.2 floating presentation)

- **Count:** 14, `_spawn_one_enemy(at_pos=null)`. If no pos: angle 0..TAU, dist `80..756` (`*0.42`), Y ray to ground + `10+2..7` else 10. If at_pos (on kill): `pos + rand -30..30 x/z, +10 y`.
- **Respawn:** `on_enemy_killed(pos)`: `await timer 7..13`, if not inside tree return, if alive < enemy_count respawn near kill pos.
- **Scene:** `enemy.tscn` CharacterBody3D group enemy layer 4, Sphere 0.52, Body SphereMesh 0.52 + Eye 0.14 + Omni red 1.8/6. `FlightHardware` adds a rotating cyan outer ring, side stabilizers, and fins around the gyro/eye/pod body so the drone reads clearly through fog and at speed.
- **Health UI:** Each drone instances the separate `enemy_health_bar.tscn` billboard above its body. Its `Background`, `Fill`, `FillHighlight`, and `Label` are independent presentation elements. `enemy.gd` feeds `set_health(health, max_health)` on spawn and damage; the bar shifts green → amber → red as health falls and shows `DRONE` plus a percent.
- **AI:** See `docs/ARCHITECTURE.md` + `enemy.gd` — chase >28, strafe <14, orbit else, hover bob 2.2 rad/s 0.6 amp, ray to ground to hover 6 + bob.
- **Combat:** LOS ray from `eye 0.3 up`, shoot if dist<85 and LOS clear (or collider in player group), cooldown 1.1..2.0 else 0.35, damage 12, tracer cylinder 0.04.

## Props

Seed 999.

- **Pillars (Ruins):** 35, `x/z -864..864` (half*0.48), skip <40 from origin, Y ray snapped (30→-10) else 0.2, height 3.5..9, BoxMesh varying 1.8..3.2 xz, material 0.22/0.23/0.26 rough 0.9, StaticBody Box same size.
- **Crystals (Pickups):** 50, same bounds skip <50, Y ray 30→-10 +0.6 else 0, PrismMesh 0.6×1.2×0.6, emission 0.15/0.95/0.6 *2.5, alpha 0.85, rotation y random, tween bob 0.35 amplitude 1.2+rng. Area3D Sphere 1.6 (mask 2? code uses 2 and layer 4), on body_entered if player `add_cores(2)` + message, free crystal+area. Directly `GameState.message` also.

## Determinism

- Terrain hills seed 1337, shrines 42, props 999, environment details 2026 — fixed placements across runs (good for testing). Enemy randomizes (`randomize()`), so varies.
- `get_height` is pure sin/cos — deterministic, no noise texture; mesh + collider + props all sample it.

## Extending

- **Height collision:** Swap the trimesh for `HeightMapShape3D` if you outgrow `ConcavePolygonShape3D`; keep `get_height` the single source for mesh Y + spawn Y.
- **Details:** Extend `spawn_environment_details()` (same seed → stable layout); prefer MultiMesh for scatter, add StaticBody only for things you want to collide with.
- **Biomes:** Branch on `atan2(z,x)` or distance rings; vary `get_height` layers.
- **Shrine density:** Raise `shrine_count` or place by `terrain_size` scale; ensure ray snap still works (increase ray length if hills taller).
- **Enemy difficulty:** Scale `move_speed`/`hover`/`shoot_cd` by distance to origin; world already passes `dist` to spawn.

## Tests

`tests/test_world.gd` checks `get_height` determinism, hill counts, spawn ranges, ray snapping assumptions. Headless: terrain generation not executed (requires tree/physics) — tests call `get_height` pure and verify spawn math standalone. `tests/test_visual_fx.gd` additionally greps the detail scatter / trimesh / noise-material wiring (`spawn_environment_details`, `ConcavePolygonShape3D`, `_make_noise_material`, `MultiMesh`, `_lift_player_above_terrain`) plus floating hardware and health-bar scene contracts.
