extends RefCounted

# Tests for the 0.7.0 Drone V2 + enemy name tags:
# - enemy_v2.tscn / enemy_v2.gd contracts (inheritance, stats, twin eyes, group)
# - world.gd weighted V2 spawning (source contract)
# - enemy name tags (NameTag element + set_name_tag on the shared health bar)

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func run(ctx):
	ctx.suite("EnemyV2: scene & inheritance")
	var scene = load("res://scenes/enemy_v2.tscn")
	ctx.assert_not_null(scene, "enemy_v2.tscn loads")
	var v2_src := _read("res://scripts/enemy_v2.gd")
	ctx.assert_true(v2_src.contains('extends "res://scripts/enemy.gd"'),
		"enemy_v2.gd extends enemy.gd")
	var inst = scene.instantiate() if scene else null
	if inst:
		ctx.assert_true(inst.is_in_group("enemy"), "V2 in group enemy (shared respawn pool)")
		ctx.assert_eq(inst.collision_layer, 4, "V2 layer 4")
		ctx.assert_eq(inst.collision_mask, 1, "V2 mask 1")
		ctx.assert_not_null(inst.get_node_or_null("Body"), "V2 Body exists")
		ctx.assert_not_null(inst.get_node_or_null("Body/Eye"), "V2 Eye exists")
		ctx.assert_not_null(inst.get_node_or_null("Body/EyeR"), "V2 twin EyeR exists")
		ctx.assert_not_null(inst.get_node_or_null("Body/Gyro"), "V2 Gyro exists")
		ctx.assert_not_null(inst.get_node_or_null("Body/FlightHardware"), "V2 FlightHardware exists")
		ctx.assert_not_null(inst.get_node_or_null("EnemyHealthBar"), "V2 health bar attached")
		inst.queue_free()
	else:
		ctx.assert_true(false, "enemy_v2 scene instantiate failed")

	ctx.suite("EnemyV2: stat contracts (heavier than V1)")
	var v1_scene = load("res://scenes/enemy.tscn")
	var v1 = v1_scene.instantiate() if v1_scene else null
	var v2 = scene.instantiate() if scene else null
	if v1 and v2:
		ctx.assert_approx(v2.max_health, 110.0, 0.01, "V2 max_health 110")
		ctx.assert_approx(v2.move_speed, 11.0, 0.01, "V2 move_speed 11")
		ctx.assert_approx(v2.hover_height, 7.0, 0.01, "V2 hover 7")
		ctx.assert_eq(v2.core_value, 9, "V2 core_value 9")
		ctx.assert_approx(v2.shot_damage, 16.0, 0.01, "V2 shot_damage 16")
		ctx.assert_approx(v2.charge_time, 0.7, 0.01, "V2 charge_time 0.7 (longer telegraph)")
		ctx.assert_eq(v2.display_name, "DRONE V2", "V2 display_name DRONE V2")
		ctx.assert_eq(v2.callsign_prefix, "VK", "V2 callsign prefix VK")
		ctx.assert_gt(v2.max_health, v1.max_health, "V2 tankier than V1")
		ctx.assert_gt(v2.shot_damage, v1.shot_damage, "V2 hits harder than V1")
		ctx.assert_gt(v2.charge_time, v1.charge_time, "V2 telegraph longer than V1")
		ctx.assert_gt(v2.core_value, v1.core_value, "V2 drops more cores than V1")
		ctx.assert_true(v2_src.contains("BURST_ROUNDS := 3"),
			"V2 fires a 3-round burst volley")
		v1.queue_free()
		v2.queue_free()
	else:
		ctx.assert_true(false, "v1/v2 instantiate failed for stat compare")

	ctx.suite("EnemyV2: world spawn weighting")
	var world_src := _read("res://scripts/world.gd")
	ctx.assert_true(world_src.contains("@export var enemy_v2_weight := 0.25"),
		"world.gd exposes enemy_v2_weight defaulting to 0.25")
	ctx.assert_true(world_src.contains("res://scenes/enemy_v2.tscn"),
		"world.gd spawns enemy_v2.tscn")
	ctx.assert_true(world_src.contains("randf() < enemy_v2_weight"),
		"V2 spawn is a weighted coin flip (1 in 4)")

	ctx.suite("Enemy: name tags")
	var bar_src := _read("res://scripts/enemy_health_bar.gd")
	var bar_scene = load("res://scenes/enemy_health_bar.tscn")
	ctx.assert_true(bar_src.contains("func set_name_tag"),
		"health bar exposes set_name_tag(text)")
	var bar_src_scene := _read("res://scenes/enemy_health_bar.tscn")
	ctx.assert_true(bar_src_scene.contains('name="NameTag"'),
		"health bar scene has NameTag element")
	var bar = bar_scene.instantiate() if bar_scene else null
	if bar:
		ctx.assert_not_null(bar.get_node_or_null("NameTag"), "NameTag node present")
		ctx.assert_true(bar.has_method("set_name_tag"), "set_name_tag callable")
		ctx.assert_true(bar.has_method("set_health"), "set_health still callable")
		bar.queue_free()
	else:
		ctx.assert_true(false, "health bar instantiate failed")
	var enemy_src := _read("res://scripts/enemy.gd")
	ctx.assert_true(enemy_src.contains("set_name_tag"),
		"enemy.gd pushes a name tag on spawn")
	ctx.assert_true(enemy_src.contains("callsign_prefix"),
		"enemy.gd generates per-enemy callsigns")
	ctx.assert_true(enemy_src.contains("VX-%02d") or enemy_src.contains('%s-%02d'),
		"callsign format includes prefix + 2 digits")
