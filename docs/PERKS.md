# PERKS — Aether Evolution

Data-driven via `GameState.perk_defs` (add a perk by adding one entry + `perks` slot).

## Tree

| id | Name | Icon | Desc (per lvl) | Base cost | Max | Scaling |
|---|---|---|---|---|---|---|
| `vitality` | VITALITY | ♥ | +25 Max HP | 12 | 5 | +4/lvl |
| `thrusters` | THRUSTERS | ▲ | +18% jet eff. +4 thrust | 15 | 5 | +4/lvl |
| `slide` | SLIDE MASTERY | ◢ | +12% ski top speed & control | 14 | 5 | +4/lvl |
| `overcharge` | OVERCHARGE | ◆ | +15% weapon damage | 20 | 5 | +4/lvl |
| `survivalist` | SURVIVALIST | ✦ | +0.8 HP/s regen + hunger resist | 18 | 3 | +4/lvl |
| `scavenger` | SCAVENGER | ⬡ | +25% core drops | 10 | 3 | +4/lvl |

## Cost Curve

```gdscript
func perk_cost(id): return perk_defs[id].cost + perks[id]*4
```

So costs per level (example vitality base 12): 12, 16, 20, 24, 28. Total to max 5 = 100. Overcharge (base 20) to 5 = 140.

`can_afford(id)` checks `cores >= perk_cost(id)` and `perks[id] < max`.

## Derived Stats

```gdscript
max_health  = 100 + vitality*25        # 100..225
jet_mult    = 1 + thrusters*0.18       # 1.0..1.9
jet_thrust  = 28 + thrusters*4         # 28..48 (then * jet_mult for actual thrust)
slide_mult  = 1 + slide*0.12           # 1.0..1.6  -> ski cap 42..67.2
damage_mult = 1 + overcharge*0.15      # 1.0..1.75 -> 18..31.5 dmg
regen       = survivalist*0.8          # 0..2.4 HP/s (applied 0.1s ticks -> 0.24/tick at max)
scavenge    = 1 + scavenger*0.25       # 1.0..1.75
```

Actual ski logic:
- `cur_ski_cap = 42 * slide_mult`
- jet `velocity.y += jet_thrust * jet_mult * delta`
- energy regen `14 + thrusters*2.5 /s`
- energy drain `22/s` flat

## Economy

- **Cores:** pickup `crystal +2` (×scavenge), enemy `core_value 4 + rand 0..2` (×scavenge), level bonus +5 on level-up.
- **XP/Level:** `xp += final_cores`; level up when `xp >= level*40` → `xp-=needed, level++, cores+=5` (+message). Capped? No.
- **Spent:** `try_buy` deducts exact `perk_cost`, emits `perk_unlocked(id)` + `message`, calls `save_game()`.

## Save

`user://tribeslide_save.json`:
```json
{"cores": 42, "xp": 17, "level": 3, "perks": {"vitality":2,"thrusters":1,...}}
```

`save_game()` on every `add_cores`, `try_buy`, `reset_progress`. `load_game()` on `_ready` if file exists (parse lenient, missing keys keep defaults).

## Strategy

- Early scavenger 1-2 pays for itself if farming crystals/drones.
- Thrusters 2 before slide 2 if you jet to chain hills; slide first if pure ski.
- Vitality first if dying to drones (55HP drone, 12 dmg/shot, you 100 base).
- Overcharge scales all damage (18→31.5) — take late unless combat heavy.
- Survivalist only matters if you can avoid damage for ticks (0.8/s small but stacks).

## Adding a Perk

1. Add to `perk_defs` and `perks` in `game_state.gd`:
```gdscript
"myperk": {"name":"MY PERK", "desc":"+X things", "cost":16, "max":3, "icon":"★"}
```
2. Add derived getter if needed (`get_myperk_mult()`).
3. Use it in `player.gd` / `enemy.gd` / `world.gd`.
4. UI auto-creates card (`ui.gd` loops `perk_defs.keys()` — 2-col grid adapts to 7+).
5. Fix `ui.gd` `_refresh_redeem` name list (it currently hardcodes 6 names — add yours there or refactor to use perk_defs, see TODO).

## UI Behavior

- `_refresh_redeem()` finds `LevelLab/CostLab/BuyBtn` via `find_children` + sibling name label match, so new perks show but button disable text depends on hardcoded name check. Update the list `["VITALITY",...]` to include your new name, or patch to generic `perk_defs` lookup (recommended).
- Button states: `MAXED` if at max, `EVOLVE` if afford, `NEED N` otherwise. Label color updates via `GameState` signals.

## Test Hooks (see tests/)

`tests/test_game_state.gd` covers: cost scaling, can_afford, try_buy failure/success, derived multis, scavenge rounding, level intervals, save round-trip, signals. Run `launch.bat test`.
