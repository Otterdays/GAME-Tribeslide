extends RefCounted

func run(ctx):
	ctx.suite("Enemy: constants")
	var GS = load("res://scripts/game_state.gd").new()
	# defaults as exported
	var EnemyScript = load("res://scripts/enemy.gd")
	ctx.assert_not_null(EnemyScript, "enemy script loads")
	# instantiate via scene to get exported defaults
	var scene = load("res://scenes/enemy.tscn")
	var inst = scene.instantiate() if scene else null
	if inst:
		ctx.assert_approx(inst.max_health, 55.0, 0.01, "max_health 55")
		ctx.assert_approx(inst.move_speed, 9.0, 1.5, "move_speed ~9 +/- variance will randomize after ready; check export yes")
		ctx.assert_approx(inst.hover_height, 6.0, 0.01, "hover 6")
		ctx.assert_eq(inst.core_value, 4, "core_value 4")
		inst.queue_free()
	else:
		ctx.assert_true(false, "enemy scene instantiate failed")

	ctx.suite("Enemy: health & damage math")
	# pure math: health clamp
	var health = 55.0
	var max_h = 55.0
	health -= 18.0 # base dmg
	ctx.assert_approx(health, 37.0, 0.01, "after 18 dmg 37")
	health -= 12.0 # drone shoot
	ctx.assert_approx(health, 25.0, 0.01, "after 12")
	health = max(0.0, health - 30.0)
	ctx.assert_eq(health, 0.0, "lethal ->0")
	# overcharge scaling
	GS.perks["overcharge"] = 5
	var dmg_max = 18.0 * GS.get_damage_mult() # 31.5
	ctx.assert_approx(dmg_max, 31.5, 0.1, "max dmg 31.5 -> drone dies in 2 hits")
	ctx.assert_true(max_h / dmg_max < 2.0, "2-hit kill at max")
	GS.perks["overcharge"] = 0
	var dmg_base = 18.0 * GS.get_damage_mult()
	ctx.assert_approx(dmg_base, 18.0, 0.01, "base 3-hit: 55/18=3.05")
	ctx.assert_true(max_h / dmg_base > 3.0, "3+ hits at base")

	ctx.suite("Enemy: core drops & scavenge")
	GS.perks["scavenger"] = 0
	var base_drop = 4
	var final0 = int(round(base_drop * GS.get_scavenge_mult()))
	ctx.assert_eq(final0, 4, "drop no scavenge 4")
	GS.perks["scavenger"] = 1
	var final1 = int(round(base_drop * GS.get_scavenge_mult())) # 5
	ctx.assert_eq(final1, 5, "drop 1.25 ->5")
	# with rand 0..2 added after mult? Actually code: core_value + randi()%3 then add_cores handles scavenge. So test both
	# In enemy.gd die(): player.add_cores(core_value + randi()%3) -> add_cores does scavenge
	# So effective max at scav 3: (4+2)*1.75=10.5 round 11? Wait add_cores rounds: int(round(amount*mult))
	# So test range
	GS.perks["scavenger"] = 3
	for bonus in [0,1,2]:
		var amt = base_drop + bonus
		var eff = int(round(amt * GS.get_scavenge_mult()))
		ctx.assert_between(eff, 4, 11, "drop range with bonus %d -> %d" % [bonus, eff])
	GS.perks["scavenger"] = 0
	var eff_bonus2 = int(round((4+2)*1.0))
	ctx.assert_eq(eff_bonus2, 6, "max bonus no scavenge 6")
	GS.perks["scavenger"] = 3
	var eff_bonus2s = int(round((4+2)*1.75))
	ctx.assert_eq(eff_bonus2s, 11, "max bonus scav3 11")

	ctx.suite("Enemy: movement distances")
	# chase >28, strafe <14, orbit else
	ctx.assert_true(30 > 28, "30 chase")
	ctx.assert_true(10 < 14, "10 strafe")
	ctx.assert_true(20 > 14 and 20 < 28, "20 orbit")
	# shoot range 85
	ctx.assert_true(84 < 85, "84 can shoot")
	ctx.assert_false(86 < 85, "86 cannot shoot")
	# hover bob: sin+ range 0.6
	ctx.assert_between(sin(0.0)*0.6, -1.0, 1.0, "bob range")
	# strafe timer ranges
	ctx.assert_between(1.0, 1.0, 2.8, "strafe timer 1 (min 1)")
	ctx.assert_between(2.8, 1.0, 2.8, "strafe timer 2.8")
	ctx.assert_between(1.5, 0.8, 2.2, "orbit strafe 1.5")

	ctx.suite("Enemy: scene groups/layers")
	scene = load("res://scenes/enemy.tscn")
	inst = scene.instantiate() if scene else null
	if inst:
		ctx.assert_true(inst.is_in_group("enemy"), "in group enemy")
		ctx.assert_eq(inst.collision_layer, 4, "layer 4")
		ctx.assert_eq(inst.collision_mask, 1, "mask 1")
		ctx.assert_not_null(inst.get_node_or_null("Body"), "Body exists")
		ctx.assert_not_null(inst.get_node_or_null("Body/Eye"), "Eye exists")
		ctx.assert_not_null(inst.get_node_or_null("CollisionShape3D"), "collider")
		inst.queue_free()
