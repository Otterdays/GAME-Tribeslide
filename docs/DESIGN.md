# Design: Redeemable Survival RPG

This doc is the expansion contract.

## Philosophy
Cores are both XP and currency. You never lose perks on death (only position). This makes early failure forgivable and encourages chaining speed to farm faster.

## Adding a Perk (1 line)
In `scripts/game_state.gd`:
```gdscript
"my_new_perk": {"name":"MY PERK", "desc":"+X thing", "cost":16, "max":4, "icon":"◎"},
```
Add default lvl in `perks` dict:
```gdscript
"my_new_perk": 0,
```
Add derived stat getter, e.g. `get_grapple_range()` and use it in `player.gd`. UI in `ui.gd` auto-builds the card; cost scaling is `base + lvl*4`.

No scene changes needed.

## Adding a Weapon
1. Define in `game_state.perk_defs` as unlock (e.g. `shotgun_unlock` max 1).
2. In `player.gd` `_try_shoot()` branch on `GameState.perks["shotgun_unlock"] > 0` → pellet spread + higher damage.
3. Add ammo type to `GameState` if needed (e.g. `shells` int) and saving logic.

## Adding a Survival Stat
Example hunger:
- `var hunger := 100.0` in `player.gd`, drain `hunger -= 0.6*delta`.
- `if hunger <=0: take_damage(0.5*delta)`
- Crystals/food pickups call `player.hunger = min(100, hunger+30)`
- `survivalist` perk reduces drain: `drain *= 1 - 0.15*GameState.perks["survivalist"]`
- Save/load via `GameState` (add to save dict).

## Shrine Expansion
Duplicate `scenes/shrine.tscn` → `trader.tscn`, attach script extending `shrine.gd`:
```gdscript
extends "res://scripts/shrine.gd"
func try_trade(): # custom
```
Place via `world.gd spawn_shrines()` variant.

## Biome
Ships since 0.7.0: `world.gd _terrain_tint(x, z, ny)` blends snow / rock / aether lichen per terrain vertex from slope + height + patch noise (seed 4242), and scatter density uses `_biased_point(rng, half, min_r)`. Extend those instead of adding parallel systems. Hills stay flat-scaled (`scale.y 0.55`) for ski-ability; keep new geometry ski-friendly (max slope ~35°).

## Save Compatibility
`load_game()` uses `.get()` with defaults, so old saves missing new perks start at 0. Always add new keys to `perks` dict before reading save.

## Testing expansion
- `launch.bat check` validates imports.
- `launch.bat test` runs headless 60 frames.
- In-game: `TAB` → buy max stacks, die → verify persists.

Keep perk count ≤8 for 2-column UI; beyond that increase `grid.columns`.

## Gun / Weapon — Aether Repeater (Infinite Laser Rifle)
- `scenes/player.tscn`: Thick layered rifle viewmodel with a widened receiver, stock/cheek rest, energy magazine, trigger guard, top rail and sights, handguard bands, cooling ribs, side armor plates, charging handle, ejection detail, and the original cyan/orange Aether accents. `Muzzle` and `EjectPort` marker paths stay stable for fire FX.
- `scripts/player.gd` + `scripts/fx.gd`: crosshair aim is confirmed from the first-person `Muzzle`, and the brief beam pulse follows it. Recoil favors a short rearward kick over muzzle climb so the rifle and beam stay visually connected.
- `scripts/player.gd`: `ammo_current` / `ammo_max` = 9999 (`is_laser`). No ammo drain; heat builds. Muzzle flash purple-cyan, laser trail bright cyan emission.
- `scripts/ui.gd`: Bottom-right `AmmoPanel` — dark panel with cyan border, "AETHER REPEATER" orange title, diamond icon, count label, and "INFINITE LASER • NO RELOAD" sub-text.
