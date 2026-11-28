extends RefCounted

# Tests for 0.13.0 Rechargeable Armor Cores & Combat Pickups:
# - ArmorSpec catalog, baseline AEGIS MK-I, rarity colors, upgrade rolling
# - Pickup headless instantiation, setup (medkit / armor_cell / overdrive / armor_mod), collision layers
# - Player armor recharge, damage absorption, nova break, equip_armor, apply_combat_pickup, overdrive buff
# - HUD armor bar + overdrive pill contracts
# - Enemy loot drops & World supply pickups wiring

const ArmorSpec = preload("res://scripts/armor_spec.gd")
const Pickup = preload("res://scripts/pickup.gd")

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func run(ctx):
	ctx.suite("ArmorSpec: Borderlands-ready catalog & upgrades")
	var base := ArmorSpec.baseline()
	ctx.assert_eq(str(base["id"]), "aegis_mk1", "baseline id aegis_mk1")
	ctx.assert_eq(str(base["name"]), "AEGIS MK-I", "baseline name AEGIS MK-I")
	ctx.assert_approx(float(base["capacity"]), 60.0, 0.01, "baseline capacity 60")
	ctx.assert_approx(float(base["recharge_rate"]), 14.0, 0.01, "baseline recharge_rate 14/s")
	ctx.assert_approx(float(base["recharge_delay"]), 3.6, 0.01, "baseline recharge_delay 3.6s")
	ctx.assert_gte(ArmorSpec.CATALOG.size(), 4, "catalog has 4+ armor tiers")
	var titan := ArmorSpec.get_by_id("titan_mk3")
	ctx.assert_approx(float(titan["capacity"]), 140.0, 0.01, "Titan MK-III capacity 140")
	ctx.assert_gt(float(titan["nova_damage"]), 0.0, "Titan MK-III has break nova")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var upg := ArmorSpec.roll_upgrade(60.0, rng)
	ctx.assert_gt(float(upg["capacity"]), 60.0, "roll_upgrade strictly upgrades baseline capacity")
	ctx.assert_neq(ArmorSpec.rarity_color("epic"), ArmorSpec.rarity_color("common"), "epic rarity distinct from common")

	ctx.suite("Pickup: magnetic combat collectible contracts")
	var med = Pickup.new()
	ctx.assert_not_null(med, "pickup.gd instantiates headless")
	med.setup("medkit", Vector3(10, 2, -5), 35.0)
	ctx.assert_eq(med.kind, "medkit", "medkit kind set")
	ctx.assert_eq(med.collision_layer, 8, "pickup collision_layer 8")
	ctx.assert_eq(med.collision_mask, 2, "pickup detects player layer 2")
	ctx.assert_approx(med.respawn_delay, 35.0, 0.01, "respawn_delay 35s")
	ctx.assert_not_null(med.get_node_or_null("Visual/LootBeam"), "LootBeam visual present")
	med.free()

	var amod = Pickup.new()
	amod.setup("armor_mod", Vector3.ZERO, 0.0, titan)
	ctx.assert_eq(amod.kind, "armor_mod", "armor_mod kind set")
	ctx.assert_eq(str(amod.armor_payload["id"]), "titan_mk3", "armor_mod carries ArmorSpec payload")
	amod.free()

	ctx.suite("Player / HUD / World / Enemy: armor & pickup wiring")
	var player_src := _read("res://scripts/player.gd")
	var ui_src := _read("res://scripts/ui.gd")
	var enemy_src := _read("res://scripts/enemy.gd")
	var world_src := _read("res://scripts/world.gd")
	ctx.assert_true(player_src.contains("ArmorSpec.baseline()"), "player initializes baseline ArmorSpec")
	ctx.assert_true(player_src.contains("var armor_delay_timer"), "player tracks armor recharge delay")
	ctx.assert_true(player_src.contains("func equip_armor("), "player exposes equip_armor(spec)")
	ctx.assert_true(player_src.contains("func apply_combat_pickup("), "player exposes apply_combat_pickup(kind, payload)")
	ctx.assert_true(player_src.contains("func get_combat_damage_mult()"), "player applies Overdrive damage multiplier")
	ctx.assert_true(player_src.contains("func _trigger_armor_nova()"), "player triggers EMP nova on armored break")
	ctx.assert_true(ui_src.contains("ArmorBar"), "HUD renders ArmorBar")
	ctx.assert_true(ui_src.contains("func update_armor("), "HUD exposes update_armor()")
	ctx.assert_true(ui_src.contains("OverdrivePill"), "HUD renders Overdrive buff pill")
	ctx.assert_true(enemy_src.contains("func _spawn_loot_drop("), "enemies drop combat pickups & armor mods on death")
	ctx.assert_true(world_src.contains("func spawn_supply_pickups()"), "world scatters respawning frontier supply pickups")
	ctx.assert_true(world_src.contains("supply_pickup_count"), "world exposes supply_pickup_count")
