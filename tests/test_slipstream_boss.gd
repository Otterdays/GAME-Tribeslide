extends RefCounted

# Tests for 0.12.0 — Slipstream Boost Gates, Tactical Frontier Compass & Aether Overlord Boss

const FX = preload("res://scripts/fx.gd")

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func run(ctx):
	ctx.suite("SlipstreamGates: BoostGate script & FX null-host safety")
	var GateScript = load("res://scripts/boost_gate.gd")
	ctx.assert_not_null(GateScript, "boost_gate.gd loads")
	var gate = GateScript.new()
	ctx.assert_not_null(gate, "BoostGate instantiates headless")
	ctx.assert_approx(gate.boost_speed, 26.0, 0.01, "default boost_speed 26")
	ctx.assert_approx(gate.energy_restore, 45.0, 0.01, "default energy_restore 45")
	ctx.assert_approx(gate.ring_radius, 4.4, 0.01, "default ring_radius 4.4")
	gate.free()
	FX.slipstream_pop(null, Vector3.ZERO, Vector3.FORWARD)
	FX.boss_arrival(null, Vector3.ZERO)
	FX.play_sfx(null, "boost")
	FX.play_sfx(null, "boss_spawn")
	ctx.assert_true(true, "0.12.0 FX & SFX helpers are null-host safe")

	ctx.suite("Compass: Tactical Frontier Compass headless contract")
	var CompScript = load("res://scripts/compass_draw.gd")
	ctx.assert_not_null(CompScript, "compass_draw.gd loads")
	var comp = CompScript.new()
	ctx.assert_not_null(comp, "CompassDraw instantiates headless")
	ctx.assert_eq(comp.heading_rad, 0.0, "default heading_rad 0")
	ctx.assert_eq(comp.blips.size(), 0, "default blips empty")
	comp.heading_rad = 0.75
	comp.blips = [{"rel": 0.2, "col": Color.RED, "kind": "boss", "dist": 90.0}]
	comp._process(0.1)
	ctx.assert_gt(comp.anim_t, 0.0, "compass anim_t advances in _process")
	ctx.assert_eq(comp.blips.size(), 1, "compass blips writable")
	comp.free()

	ctx.suite("OverlordBoss: scene, stats, shield & comment-poison invariant")
	var boss_scene = load("res://scenes/enemy_boss.tscn")
	ctx.assert_not_null(boss_scene, "enemy_boss.tscn loads")
	var boss_inst = boss_scene.instantiate()
	ctx.assert_not_null(boss_inst, "enemy_boss instantiates")
	ctx.assert_eq(boss_inst.display_name, "AETHER OVERLORD", "boss display_name")
	ctx.assert_approx(boss_inst.max_health, 340.0, 0.01, "boss max_health 340")
	ctx.assert_eq(boss_inst.core_value, 25, "boss core_value 25")
	ctx.assert_approx(boss_inst.shot_damage, 18.0, 0.01, "boss shot_damage 18")
	ctx.assert_true(boss_inst.is_in_group("enemy"), "boss in enemy group")
	ctx.assert_true(boss_inst.is_in_group("boss"), "boss in boss group")
	boss_inst.free()
	var boss_tscn := _read("res://scenes/enemy_boss.tscn")
	var poisoned := false
	for line in boss_tscn.split("\n"):
		if line.begins_with("#"):
			poisoned = true
			break
	ctx.assert_false(poisoned, "enemy_boss.tscn free of '#' comment lines")

	ctx.suite("Integration: Player, World, and UI 0.12.0 wiring")
	var player_src := _read("res://scripts/player.gd")
	var world_src := _read("res://scripts/world.gd")
	var ui_src := _read("res://scripts/ui.gd")
	var boss_src := _read("res://scripts/enemy_boss.gd")
	ctx.assert_true(player_src.contains("func apply_slipstream_boost("), "player.gd exposes apply_slipstream_boost")
	ctx.assert_true(player_src.contains("slipstream_chain"), "player.gd tracks slipstream_chain")
	ctx.assert_true(world_src.contains("func spawn_boost_gates("), "world.gd spawns Slipstream Gates")
	ctx.assert_true(world_src.contains("func spawn_overlord_boss("), "world.gd spawns Overlord Boss")
	ctx.assert_true(world_src.contains("boss_kill_interval"), "world.gd tracks boss_kill_interval")
	ctx.assert_true(ui_src.contains("compass_draw.gd"), "ui.gd mounts Tactical Compass")
	ctx.assert_true(ui_src.contains("func _update_boss_bar("), "ui.gd updates Boss Health & Shield Bar")
	ctx.assert_true(boss_src.contains("FAN_BOLTS"), "enemy_boss.gd has radial plasma fan attack")
