extends RefCounted

# ARMOR SPEC — Borderlands-ready rechargeable armor/shield core catalog (0.13.0)
# Autoload-free, headless-safe. Future manufacturers, elemental resists, and
# procedural stat rolls plug directly into these spec dictionaries.

const RARITY_COLORS := {
	"common": Color(0.32, 0.86, 1.0),
	"uncommon": Color(0.28, 1.0, 0.62),
	"rare": Color(0.36, 0.62, 1.0),
	"epic": Color(0.86, 0.42, 1.0),
}

const CATALOG := [
	{
		"id": "aegis_mk1",
		"name": "AEGIS MK-I",
		"rarity": "common",
		"capacity": 60.0,
		"recharge_rate": 14.0,
		"recharge_delay": 3.6,
		"nova_damage": 0.0,
		"desc": "Baseline Frontier Shield Core",
	},
	{
		"id": "quicksilver_mk2",
		"name": "QUICKSILVER MK-II",
		"rarity": "uncommon",
		"capacity": 75.0,
		"recharge_rate": 24.0,
		"recharge_delay": 2.1,
		"nova_damage": 0.0,
		"desc": "Rapid-Recharge Skirmisher Core",
	},
	{
		"id": "vanguard_mk2",
		"name": "VANGUARD MK-II",
		"rarity": "rare",
		"capacity": 105.0,
		"recharge_rate": 17.0,
		"recharge_delay": 3.2,
		"nova_damage": 24.0,
		"desc": "Heavy Plate + Break Nova",
	},
	{
		"id": "titan_mk3",
		"name": "TITAN MK-III",
		"rarity": "epic",
		"capacity": 140.0,
		"recharge_rate": 25.0,
		"recharge_delay": 2.5,
		"nova_damage": 42.0,
		"desc": "Apex Aether Barrier + EMP Nova",
	},
]

static func baseline() -> Dictionary:
	return CATALOG[0].duplicate(true)

static func get_by_id(id: String) -> Dictionary:
	for entry in CATALOG:
		if str(entry["id"]) == id:
			return entry.duplicate(true)
	return baseline()

static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["common"])

## Rolls a pickupable armor core upgrade (skips baseline MK-I; biases higher tiers).
static func roll_upgrade(current_capacity := 60.0, rng: RandomNumberGenerator = null) -> Dictionary:
	var candidates: Array = []
	for i in range(1, CATALOG.size()):
		var entry: Dictionary = CATALOG[i]
		if float(entry["capacity"]) > current_capacity:
			candidates.append(entry)
	if candidates.is_empty():
		candidates = [CATALOG[CATALOG.size() - 1]]
	var idx := rng.randi_range(0, candidates.size() - 1) if rng != null else (randi() % candidates.size())
	return (candidates[idx] as Dictionary).duplicate(true)
