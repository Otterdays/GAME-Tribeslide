# WORLD — Procedural Frontier (Earth Terrain + Alien Atmosphere)

> **World tone (0.5.5):** Earth-like terrain (hills, ground, crystals, pillars, shrines) under an alien sky — cool teal-blue volumetric fog (`0.012` density), cyan glow (`0.6` intensity), dark deep-space background (`0.015/0.018/0.035`), reduced distance fog for depth, cool ambient (`0.42/0.48/0.68`), sun-like directional light (`0.95/0.92/0.85`, `1.35` energy). "Frontier frozen — alien earth hybrid." See `ARCHITECTURE.md` §World / `SETTINGS.md` for fog/glow controls.

## World Tone — Earth Terrain + Alien Sky

The frontier is an earth-like landscape under an alien atmosphere. Ground elements are familiar: flat terrain plane, 55 rolling hills (ski-friendly, scaled y `0.55`), 35 stone pillar ruins (`0.22/0.23/0.26` rough `0.9`), 50 glowing crystal pickups (prism emission `0.15/0.95/0.6`), 5 shrine beacons (teal emission `2.2/3.5`). The alien quality comes from atmosphere: cool teal-blue volumetric fog (`density 0.012`, albedo `0.7/0.75/0.95`), cyan bloom (`glow 0.6`, `bloom 0.08`), cool ambient light (`Color(0.42,0.48,0.68)` with `0.8` sky contribution), and a dark space-like background (`0.015/0.018/0.035`). Distance fog (`fog_enabled`) reduces visibility for depth — toggled via Settings. A sun-like directional light (`Color(0.95,0.92,0.85)`, energy `1.35`, shadow mode CSM2) casts long shadows across the hills. Combined: "frontier frozen — alien earth hybrid."

## Overview

`World` (`scripts/world.gd` + `scenes/world.tscn` bare Node3D) generates everything at `_ready()`. No baked terrain. Deterministic-ish via seeded RNG.

```
_ready():
  find player (group "player" else current_scene.find_child("Player"))
  generate_terrain()
  spawn_shrines()
  spawn_enemies()
  spawn_props()
```

## Terrain

- **Size:** `terrain_size 1800` (square). Ground Box `size 1800×8×1800` at `y=-4` (StaticBody layer 1).
- **Visual:** `PlaneMesh size 1800×1800, subdiv 80` (80×80 quads), StandardMaterial albedo 0.14/0.16/0.20, roughness 0.95. Vertex displacement code exists but is stubbed (loop `pass`); visual stays flat.
- **Hills:** 55 instances (seed 1337), `x/z` uniform `-810..810` (half*0.9), skipped if `|pos|<45` (keep spawn clear). Each: `SphereMesh r 22..58, h 6..22`, material slight random, placed `y = h*0.25 -1.2`, scaled y 0.55 (flatten). Body `SphereShape r*0.92` at same pos, scaled y 0.55. Ski-friendly (wide, low). No height reads for physics — hills are independent colliders.
- **Height fn:** `get_height(x,z) = sin(x*0.008)*8 + cos(z*0.006)*7 + sin(x*0.02+z*0.015)*3.5 + cos((x+z)*0.003)*6` — used only for would-be displacement, not for collision Y. World Y stays ~0 except hills.

### Performance
- Hills 55 spheres + bodies cheap. Plane 80×80 = 6400 quads fine for Forward+.
- Volumetric fog density 0.012 covers distance. Far 2200 (camera) matches terrain size.

## Shrines

- **Count:** 5, seed 42, angle uniform 0..TAU, dist `120..810` (`terrain_size*0.45`), Y ray-snapped to ground (Space ray 50 up→50 down mask 1) then `+0.6`.
- **Scene:** `shrine.tscn` Area3D (group shrine, layer 8 mask 2), Cylinder 3.0h r2.2, Mesh Cylinder 0.22→0.52 h2.2 + Torus r1.35 outer 0.14, emissive teal `2.2/3.5`, Beacon Omni 1.6 range 18, PointLight 0.9. Script `shrine.gd` handles pulse tween, rotate/bob, `player_in_range` flag.
- **Ground Decal:** Per shrine 14×6×14, modulate 0.1/0.9/0.6 (requires Decal support, Forward+).
- **Gameplay:** See `docs/PERKS.md` + `shrine.gd`: heal 35 for 2 cores, redeem perks.

## Enemies (Drones)

- **Count:** 14, `_spawn_one_enemy(at_pos=null)`. If no pos: angle 0..TAU, dist `80..756` (`*0.42`), Y ray to ground + `10+2..7` else 10. If at_pos (on kill): `pos + rand -30..30 x/z, +10 y`.
- **Respawn:** `on_enemy_killed(pos)`: `await timer 7..13`, if not inside tree return, if alive < enemy_count respawn near kill pos.
- **Scene:** `enemy.tscn` CharacterBody3D group enemy layer 4, Sphere 0.52, Body SphereMesh 0.52 + Eye 0.14 + Omni red 1.8/6.
- **AI:** See `docs/ARCHITECTURE.md` + `enemy.gd` — chase >28, strafe <14, orbit else, hover bob 2.2 rad/s 0.6 amp, ray to ground to hover 6 + bob.
- **Combat:** LOS ray from `eye 0.3 up`, shoot if dist<85 and LOS clear (or collider in player group), cooldown 1.1..2.0 else 0.35, damage 12, tracer cylinder 0.04.

## Props

Seed 999.

- **Pillars (Ruins):** 35, `x/z -864..864` (half*0.48), skip <40 from origin, Y ray snapped (30→-10) else 0.2, height 3.5..9, BoxMesh varying 1.8..3.2 xz, material 0.22/0.23/0.26 rough 0.9, StaticBody Box same size.
- **Crystals (Pickups):** 50, same bounds skip <50, Y ray 30→-10 +0.6 else 0, PrismMesh 0.6×1.2×0.6, emission 0.15/0.95/0.6 *2.5, alpha 0.85, rotation y random, tween bob 0.35 amplitude 1.2+rng. Area3D Sphere 1.6 (mask 2? code uses 2 and layer 4), on body_entered if player `add_cores(2)` + message, free crystal+area. Directly `GameState.message` also.

## Determinism

- Terrain hills seed 1337, shrines 42, props 999 — fixed placements across runs (good for testing). Enemy randomizes (`randomize()`), so varies.
- `get_height` is pure sin/cos — deterministic, no noise texture.

## Extending

- **Height collision:** Replace hill spheres with imported heightmap + HeightMapShape. Keep `get_height` for spawn Y.
- **Biomes:** Branch on `atan2(z,x)` or distance rings; vary `get_height` layers.
- **Shrine density:** Raise `shrine_count` or place by `terrain_size` scale; ensure ray snap still works (increase ray length if hills taller).
- **Enemy difficulty:** Scale `move_speed`/`hover`/`shoot_cd` by distance to origin; world already passes `dist` to spawn.

## Tests

`tests/test_world.gd` checks `get_height` determinism, hill counts, spawn ranges, ray snapping assumptions. Headless: terrain gen not executed (requires tree/physics) — tests call `get_height` pure and verify spawn math standalone.
