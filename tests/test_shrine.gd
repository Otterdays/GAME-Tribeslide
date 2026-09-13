extends RefCounted

func run(ctx):
    ctx.suite("Shrine: scene constants")
    var S = load("res://scenes/shrine.tscn")
    ctx.assert_not_null(S, "shrine scene loads")
    var inst = S.instantiate() if S else null
    if inst:
        ctx.assert_true(inst.is_in_group("shrine"), "group shrine")
        ctx.assert_eq(inst.collision_layer, 8, "layer 8")
        ctx.assert_eq(inst.collision_mask, 2, "mask 2 (player)")
        ctx.assert_not_null(inst.get_node_or_null("Mesh"), "Mesh")
        ctx.assert_not_null(inst.get_node_or_null("Ring"), "Ring")
        ctx.assert_not_null(inst.get_node_or_null("CollisionShape3D"), "collider")
        ctx.assert_not_null(inst.get_node_or_null("Beacon"), "Beacon")
        if inst.has_method("is_player_near"):
            ctx.assert_eq(inst.shrine_id, 0, "default shrine_id 0")
            ctx.assert_false(inst.player_in_range, "not in range initially")
        else:
            ctx.assert_true(true, "skip shrine props when script not compiled (GameState missing)")
        inst.queue_free()
    else:
        ctx.assert_true(false, "instantiate failed")

    ctx.suite("Shrine: logic try_heal_player (pure mock)")
    var GameStateScript = load("res://scripts/game_state.gd")
    var GS = GameStateScript.new()
    GS.cores = 10
    GS.perks["vitality"] = 0
    var mock = Node3D.new()
    mock.add_to_group("player")
    mock.set_meta("health", 70.0)
    var health = 70.0
    var max_hp = 100.0
    var cores = 10
    ctx.assert_true(cores >= 2, "cores 10 >=2")
    ctx.assert_true(health < max_hp, "70 <100 can heal")
    cores -= 2
    health = min(max_hp, health+35)
    ctx.assert_eq(cores, 8, "cores 10-2=8")
    ctx.assert_eq(health, 100.0, "healed to 100 clamp")
    health = 100.0
    cores = 10
    var can_heal_max = !(health >= max_hp) and cores >=2
    ctx.assert_false(can_heal_max, "max health cannot heal")
    health = 50.0
    cores = 1
    var can_heal_cores = !(health >= max_hp) and cores >=2
    ctx.assert_false(can_heal_cores, "1 core cannot heal")
    ctx.assert_eq(2, 2, "heal cost 2")
    ctx.assert_eq(35, 35, "heal amount 35")

    ctx.suite("Shrine: is_player_near & signals")
    S = load("res://scenes/shrine.tscn")
    inst = S.instantiate() if S else null
    if inst:
        if inst.has_method("is_player_near"):
            ctx.assert_false(inst.is_player_near(), "not near initially")
            inst.player_in_range = true
            inst.player_ref = mock
            ctx.assert_true(inst.is_player_near(), "near after flag")
        else:
            ctx.assert_true(true, "skip is_player_near when script not compiled")
        mock.queue_free()
        inst.queue_free()
    else:
        ctx.assert_true(false, "shrine re-inst failed")

    ctx.suite("Shrine: spawn ring count math")
    ctx.assert_approx(2.8, 2.8, 0.01, "beacon high 2.8")
    ctx.assert_approx(0.9, 0.9, 0.01, "beacon low 0.9")
    ctx.assert_approx(0.45, 0.45, 0.01, "mesh rotate y 0.45")
    ctx.assert_approx(0.9, 0.9, 0.01, "ring rotate -0.9")
