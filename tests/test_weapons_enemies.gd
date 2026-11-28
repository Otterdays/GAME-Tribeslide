extends RefCounted

# Tests for 0.10.0 Arsenal & Enemy Overhaul:
# - 3-weapon player arsenal (Aether Repeater, Aether Spinfusor, Volt Lance)
# - Overheat venting, weapon switching, adaptive crosshair, Blue Plate callout
# - Projectile script (spinfusor disc + dodgeable enemy plasma bolts)
# - FX 0.10.0 spawners & SFX null-host safety
# - Enemy weakspot crits, dodge juke, V2 energy shield, V3 Interceptor scene & world spawn weight

const FX = preload("res://scripts/fx.gd")
const Projectile = preload("res://scripts/projectile.gd")

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func run(ctx):
	ctx.suite("Weapons: 0.10.0 FX & SFX null-host safety")
	FX.rail_beam(null, Vector3.ZERO, Vector3.FORWARD * 20.0)
	FX.plasma_burst(null, Vector3.ZERO, 4.0)
	FX.shield_hit(null, Vector3.ZERO, Vector3.UP)
	FX.crit_number(null, Vector3.ZERO, 96)
	for kind in ["disc", "rail", "crit", "swap", "overheat", "shield_break", "enemy_charge", "enemy_shot"]:
		FX.play_sfx(null, kind)
	ctx.assert_true(true, "0.10.0 weapon/enemy FX and SFX kinds are null-host safe")

	ctx.suite("Weapons: Projectile contract")
	var proj = Projectile.new()
	ctx.assert_not_null(proj, "projectile.gd instantiates headless")
	proj.setup("spinfusor", Vector3(0, 5, 0), Vector3(0, 0, -68), 48.0, Color(0.25, 1.0, 0.72), null, 28.0, 5.5)
	ctx.assert_eq(proj.kind, "spinfusor", "spinfusor kind set")
	ctx.assert_eq(proj.collision_mask, 0b101, "spinfusor collides world + enemies")
	ctx.assert_approx(proj.splash_radius, 5.5, 0.01, "spinfusor splash_radius 5.5")
	proj.free()
	var bolt = Projectile.new()
	bolt.setup("enemy_bolt", Vector3(0, 8, 0), Vector3(0, 0, 62), 12.0, Color(1, 0.25, 0.2), null)
	ctx.assert_eq(bolt.kind, "enemy_bolt", "enemy_bolt kind set")
	ctx.assert_eq(bolt.collision_mask, 0b011, "enemy_bolt collides world + player")
	bolt.free()

	ctx.suite("Weapons: 3-weapon arsenal & HUD contracts")
	var player_src := _read("res://scripts/player.gd")
	var ui_src := _read("res://scripts/ui.gd")
	var ch_src := _read("res://scripts/crosshair_draw.gd")
	ctx.assert_true(player_src.contains("const WEAPONS :="), "player defines WEAPONS table")
	ctx.assert_true(player_src.contains('"repeater"'), "weapon 1: repeater defined")
	ctx.assert_true(player_src.contains('"spinfusor"'), "weapon 2: spinfusor defined")
	ctx.assert_true(player_src.contains('"railgun"'), "weapon 3: railgun (Volt Lance) defined")
	ctx.assert_true(player_src.contains("func switch_weapon"), "player exposes switch_weapon")
	ctx.assert_true(player_src.contains("var is_overheated"), "player tracks overheat venting state")
	ctx.assert_true(player_src.contains("func _fire_spinfusor"), "spinfusor fire path present")
	ctx.assert_true(player_src.contains("func _fire_railgun"), "railgun piercing fire path present")
	ctx.assert_true(player_src.contains("func on_blue_plate_hit"), "Blue Plate Special hook present")
	ctx.assert_true(ui_src.contains("func update_weapon"), "ui exposes update_weapon")
	ctx.assert_true(ui_src.contains("func crit_hitmarker"), "ui exposes crit_hitmarker")
	ctx.assert_true(ui_src.contains("WeaponSlots"), "ui displays weapon slot strip")
	ctx.assert_true(ch_src.contains("var weapon_type"), "crosshair adapts per weapon_type")
	ctx.assert_true(ch_src.contains("var crit_timer"), "crosshair renders gold crit marker")

	var ch = load("res://scripts/crosshair_draw.gd").new()
	ctx.assert_eq(ch.weapon_type, "repeater", "crosshair defaults to repeater")
	ch.weapon_type = "spinfusor"
	ch.crit_timer = 0.24
	ch._process(0.1)
	ctx.assert_approx(ch.crit_timer, 0.14, 0.001, "crit_timer decays in _process")
	ch.free()

	ctx.suite("Enemies: weakspots, shields, dodge & predictive bolts")
	var enemy_src := _read("res://scripts/enemy.gd")
	var v2_src := _read("res://scripts/enemy_v2.gd")
	ctx.assert_true(enemy_src.contains("func take_weapon_damage"), "enemy exposes take_weapon_damage")
	ctx.assert_true(enemy_src.contains("func is_weakspot_hit"), "enemy checks front optic weakspot crits")
	ctx.assert_true(enemy_src.contains("func _trigger_evade_juke"), "enemy performs reactive dodge juke")
	ctx.assert_true(enemy_src.contains("func _predict_aim_point"), "enemy leads moving targets")
	ctx.assert_true(enemy_src.contains("func _build_shield_bubble"), "enemy supports energy shield bubble")
	ctx.assert_true(v2_src.contains("max_shield = 45.0"), "Drone V2 equips 45-point energy shield")

	ctx.suite("Enemies: V3 Interceptor scene & world spawn")
	var v3_scene = load("res://scenes/enemy_v3.tscn")
	ctx.assert_not_null(v3_scene, "enemy_v3.tscn loads")
	var v3_src := _read("res://scripts/enemy_v3.gd")
	ctx.assert_true(v3_src.contains('extends "res://scripts/enemy.gd"'), "enemy_v3.gd extends enemy.gd")
	ctx.assert_true(v3_src.contains("TWIN_BOLTS := 2"), "Interceptor fires twin plasma bolts")
	var v3_tscn_src := _read("res://scenes/enemy_v3.tscn")
	var poisoned := false
	for line in v3_tscn_src.split("\n"):
		if line.begins_with("#"):
			poisoned = true
			break
	ctx.assert_false(poisoned, "enemy_v3.tscn free of '#' comment lines")
	var v3 = v3_scene.instantiate() if v3_scene else null
	if v3:
		ctx.assert_true(v3.is_in_group("enemy"), "V3 in group enemy")
		ctx.assert_eq(v3.collision_layer, 4, "V3 layer 4")
		ctx.assert_eq(v3.display_name, "INTERCEPTOR", "V3 display_name INTERCEPTOR")
		ctx.assert_eq(v3.callsign_prefix, "VS", "V3 callsign_prefix VS")
		ctx.assert_approx(v3.max_health, 75.0, 0.01, "V3 max_health 75")
		ctx.assert_approx(v3.move_speed, 15.5, 0.01, "V3 move_speed 15.5 (fastest drone)")
		ctx.assert_eq(v3.core_value, 7, "V3 core_value 7")
		ctx.assert_not_null(v3.get_node_or_null("EnemyHealthBar"), "V3 has health bar")
		v3.queue_free()
	else:
		ctx.assert_true(false, "enemy_v3 scene instantiate failed")
	var world_src := _read("res://scripts/world.gd")
	ctx.assert_true(world_src.contains("enemy_v3_weight"), "world.gd exposes enemy_v3_weight")
	ctx.assert_true(world_src.contains("res://scenes/enemy_v3.tscn"), "world.gd spawns enemy_v3.tscn")

	ctx.suite("Weapons: 0.11.2 independent weapon models & refined Repeater")
	var WM = load("res://scripts/weapon_models.gd")
	ctx.assert_not_null(WM, "weapon_models.gd loads")
	var spin_fp: Dictionary = WM.build_spinfusor(false)
	ctx.assert_not_null(spin_fp.get("root"), "build_spinfusor builds FP root")
	ctx.assert_not_null(spin_fp.get("disc"), "Spinfusor has live spinning disc pivot")
	ctx.assert_not_null(spin_fp.get("heat_mat"), "Spinfusor exposes heat_mat")
	ctx.assert_gte((spin_fp["root"] as Node3D).get_child_count(), 15, "Spinfusor has detailed multi-part silhouette")
	(spin_fp["root"] as Node3D).free()
	var rail_fp: Dictionary = WM.build_railgun(false)
	ctx.assert_not_null(rail_fp.get("root"), "build_railgun builds FP root")
	ctx.assert_eq((rail_fp["coils"] as Array).size(), 5, "Volt Lance has 5 induction coils")
	ctx.assert_not_null(rail_fp.get("core_mat"), "Volt Lance exposes core_mat")
	ctx.assert_gte((rail_fp["root"] as Node3D).get_child_count(), 18, "Volt Lance has detailed multi-part silhouette")
	(rail_fp["root"] as Node3D).free()
	var spin_tp: Dictionary = WM.build_spinfusor(true)
	ctx.assert_eq((spin_tp["root"] as Node3D).name, "SpinfusorTP", "third-person Spinfusor named SpinfusorTP")
	(spin_tp["root"] as Node3D).free()
	var rail_tp: Dictionary = WM.build_railgun(true)
	ctx.assert_eq((rail_tp["root"] as Node3D).name, "RailgunTP", "third-person Volt Lance named RailgunTP")
	(rail_tp["root"] as Node3D).free()
	var player_tscn := _read("res://scenes/player.tscn")
	ctx.assert_true(player_tscn.contains('name="HoloHoodTop"'), "refined Repeater includes holo-sight hood")
	ctx.assert_true(player_tscn.contains('name="HoloDot"'), "refined Repeater includes holo reticle dot")
	ctx.assert_true(player_tscn.contains('name="MuzzleComp"'), "refined Repeater includes muzzle compensator")
	ctx.assert_true(player_tscn.contains('name="UnderLaserBody"'), "refined Repeater includes underbarrel laser")
	ctx.assert_true(player_src.contains("WeaponModels"), "player.gd preloads weapon_models.gd")
	ctx.assert_true(player_src.contains("func _apply_active_weapon_model"), "player.gd swaps active weapon models")
