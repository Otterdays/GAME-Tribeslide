# ARSENAL & ENEMIES — Tribeslide Version Tracker

> **Current Game Version:** `0.13.0` (`project.godot` `[application] config/version`)  
> Single source of truth for every player weapon, enemy archetype, their current stats/mechanics, and the exact version each was introduced and last upgraded. Update this file whenever any gun or enemy is added, tuned, or reworked.

---

## Guns / Player Arsenal

All weapons share the rifle thermal budget (`heat` `0.0..6.0`; hitting `6.0` triggers `is_overheated` lockout + `2×` rapid cooling vent until `<= 1.8`). Switch via **`1` / `2` / `3`**, **`Q`**, or **Mouse Wheel**. Damage scales with `GameState.get_damage_mult()` (`Overcharge` perk).

| Slot | Weapon | ID | Type | Cadence | Base Dmg | Heat / Shot | Key Mechanics | Added In | Current Ver | Source |
|---|---|---|---|---|---|---|---|---|---|---|
| **1** | **Aether Repeater** | `repeater` | Hitscan pulse rifle | `0.085 s` | `18` | `0.18` | Tight ADS (`×0.4` spread), refined holo-sight + muzzle comp + underbarrel laser, muzzle-confirmed beam + `EjectPort` energy cells, `1.5×` optic weakspot crit, overheat venting | `0.1.0` | **`0.11.2`** | `scripts/player.gd`, `scenes/player.tscn` |
| **2** | **Aether Spinfusor** | `spinfusor` | Energy disc launcher | `0.85 s` | `48` (`60` direct) | `1.65` | Independent wide fork-rail model with live spinning chambered disc (FP + TP), `68 m/s` spinning disc + `35%` player velocity inheritance, `28` splash in `5.5 m` radius, Tribes disc-jump self-impulse (`16.5`), `BLUE PLATE SPECIAL!` (+1 core at `>= 14 m`), `1.25×` vs shields | `0.10.0` | **`0.11.2`** | `scripts/player.gd`, `scripts/weapon_models.gd`, `scripts/projectile.gd` |
| **3** | **Volt Lance** | `railgun` | Piercing railgun | `1.05 s` | `52` | `2.20` | Independent long twin-rail accelerator model with 5 gold induction coils, pulsing core & rail scope (FP + TP), near-zero spread (`0.001`), pierces up to `2` drones, `2.0×` optic weakspot crit (`104` base), `1.6×` shield shred, lingering electric halo beam | `0.10.0` | **`0.11.2`** | `scripts/player.gd`, `scripts/weapon_models.gd`, `scripts/fx.gd` |

### Gun Revision History
- **`0.1.0`** — Initial infinite laser rifle (`Aether Repeater`, hitscan, heat-based spread).
- **`0.6.0`** — Combat juice: heat-tinted muzzle flash, `EjectPort` energy-cell shards, ADS aim blend (`aim_blend`), camera trauma shake, heat vents glow ramp, reactive crosshair.
- **`0.6.1`** — Rebuilt thick multi-part Aether Repeater viewmodel (`scenes/player.tscn`, 20+ layered meshes).
- **`0.8.0`** — Muzzle-connected fire path (`Muzzle` ray check), capped rearward recoil, 60 ms muzzle-follow beam pulse.
- **`0.9.0`** — Mouse-look weapon sway (`look_sway`), hot-barrel heat wisps (`FX.heat_wisp`), momentum & kill-streak rewards (`AIRSHOT`, `HIGH-SPEED KILL`, `APEX AIRSHOT`).
- **`0.9.1`** — Layered 32 kHz studio weapon & hit SFX (`assets/audio/sfx_laser.wav`, `sfx_hit.wav`, `sfx_kill.wav`).
- **`0.10.0`** — **3-Weapon Arsenal**: added **Aether Spinfusor** (`projectile.gd` discs + splash + disc-jump + `BLUE PLATE SPECIAL!`) and **Volt Lance** (piercing railgun + shield shred); added real overheat venting lockout, weakspot crits, weapon slot HUD (`[1] RPT / [2] DISC / [3] LANCE`), and per-weapon adaptive crosshair (`crosshair_draw.gd`).
- **`0.11.2`** — **Independent Weapon Models & Refined Repeater**: added `scripts/weapon_models.gd` with distinct first-person and third-person 3D models for the **Aether Spinfusor** (wide split-fork disc launcher with live spinning chambered disc + reload animation, underslung capacitor drum, launch ring sight) and **Volt Lance** (long twin-rail accelerator with 5 gold induction coils, pulsing plasma core channel, and elevated sniper rail scope); refined the original **Aether Repeater** in `scenes/player.tscn` with a holo-sight hood & reticle dot, muzzle compensator, underbarrel laser pod, grip pommel, and crisper metallic materials.

---

## Enemies / Drone Roster

All drones belong to group `"enemy"` (layer `4`, mask `1`), share the 14-drone pool in `scripts/world.gd`, display the billboard `EnemyHealthBar` + callsign name tag, fire **dodgeable glowing plasma bolts** (`scripts/projectile.gd`) with **predictive aim leading**, perform **reactive lateral dodge jukes** under fire, and expose their glowing front optic as a **weakspot crit zone**.

| Tier | Archetype | Callsign | HP | Shield | Speed | Hover | Shot Dmg | Telegraph | Cores | Spawn Weight | Signature Behavior | Added In | Current Ver | Source |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **V1** | **Drone (Skirmisher)** | `DRONE VX-XX` | `55` | `0` | `9.0` | `6.0 m` | `12` | `0.55 s` | `4` (+0..2) | ~58.5% (remainder) | Predictive single plasma bolt (`62 m/s`), lateral dodge juke (`2.4 s` CD), 50% mini-drone companion (`DroneAsset`), <40% HP smoke trail | `0.1.0` | **`0.10.0`** | `scripts/enemy.gd`, `scenes/enemy.tscn` |
| **V2** | **Drone V2 (Heavy)** | `DRONE V2 VK-XX` | `110` | `45` | `11.0` | `7.0 m` | `16` ×3 | `0.70 s` | `9` (+0..2) | `25%` (`enemy_v2_weight 0.25`) | Twin eyes, violet/orange 1.25× chassis, **regenerating `45`-pt energy shield** (`ShieldBubble`; `0.85 s` stun on `SHIELD SHATTERED`), 3-round predictive spread burst (`BURST_ROUNDS 3`) | `0.8.0` | **`0.10.0`** | `scripts/enemy_v2.gd`, `scenes/enemy_v2.tscn` |
| **V3** | **Interceptor** | `INTERCEPTOR VS-XX` | `75` | `0` | `15.5` | `4.8 m` | `10` ×2 | `0.38 s` | `7` (+0..2) | ~16.5% (`enemy_v3_weight 0.22` of non-V2) | Sleek emerald/gold flanker, periodic **turbo flank dashes** (`22` impulse + emerald thruster burst), fast `1.6 s` dodge reflex, rapid **twin plasma bolts** (`TWIN_BOLTS 2`, `74 m/s`) | `0.10.0` | **`0.10.0`** | `scripts/enemy_v3.gd`, `scenes/enemy_v3.tscn` |
| **V4** | **Aether Overlord (Boss)** | `AETHER OVERLORD OMEGA-XX` | `340` | `110` | `10.5` | `10.5 m` | `18` ×5 / ×3 | `0.85 s` | `25` (+40 HP & 100% Energy) | Every `6` kills (`boss_kill_interval`) | Massive `1.85×` crimson-gold sector boss, vertical orbital warp beam arrival (`FX.boss_arrival`), top-screen HUD Boss Health/Shield bar, alternates **5-bolt radial plasma fan** & **3-round sniper burst** | `0.12.0` | **`0.12.0`** | `scripts/enemy_boss.gd`, `scenes/enemy_boss.tscn` |

### Enemy Revision History
- **`0.1.0`** — Initial floating red-eye Drone V1 (chase/orbit/strafe AI, hitscan shot, 55 HP).
- **`0.6.0`** — Visual/combat overhaul: gyro rings, under-wing pods, antenna, eye halo, `0.55 s` charge telegraph, recoil kick, `<40%` HP smoke trail, `FX.explosion` + debris.
- **`0.6.2`** — Floating silhouette readability (`FlightHardware` cyan ring + stabilizers + fins) and reusable billboard `EnemyHealthBar` (`scenes/enemy_health_bar.tscn`).
- **`0.8.0`** — Added **Drone V2** (`enemy_v2.gd` / `enemy_v2.tscn`, 110 HP, twin eyes, 3-round burst, `enemy_v2_weight 0.25`) and per-enemy callsign `NameTag` (`VX-XX` / `VK-XX`).
- **`0.9.0`** — Hit chassis squash-bounce + kill hook into player momentum/streak system (`on_enemy_killed_by_player`).
- **`0.9.1`** — Studio alien charge & shot SFX (`sfx_enemy_charge.wav`, `sfx_enemy_shot.wav`).
- **`0.10.0`** — **Tactical Enemy Overhaul**: replaced hitscan enemy fire with **dodgeable predictive plasma bolts** (`projectile.gd`), added **optic weakspot crits** (`is_weakspot_hit`), **reactive dodge jukes** (`_trigger_evade_juke`), **V2 regenerating energy shield** (`ShieldBubble` + shatter stun), and new **V3 Interceptor** (`enemy_v3.gd` / `enemy_v3.tscn`, turbo flank dash + twin bolts).

---

## Tests Covering Guns & Enemies

- `tests/test_player_math.gd` — player speed/spread/damage bounds
- `tests/test_enemy.gd` — V1 stats, health/core math, groups/layers
- `tests/test_enemy_v2.gd` — V2 inheritance, stats, spawn weight, name tags
- `tests/test_visual_fx.gd` — FX helpers, rifle viewmodel/muzzle contracts, floating enemy & audio contracts
- `tests/test_weapons_enemies.gd` — 0.10.0 3-weapon arsenal, projectiles, overheat, adaptive crosshair, weakspots, V2 shields, V3 Interceptor
