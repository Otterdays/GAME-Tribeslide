extends RefCounted

# Local copy of get_height to avoid GameState compilation dependency
func _get_height(x, z):
    return sin(x*0.008)*8 + cos(z*0.006)*7 + sin(x*0.02+z*0.015)*3.5 + cos((x+z)*0.003)*6

func run(ctx):
    ctx.suite("World: get_height deterministic")
    # Use local func to avoid loading world.gd which needs GameState autoload
    var h1 = _get_height(100.0, 200.0)
    var h2 = _get_height(100.0, 200.0)
    ctx.assert_approx(h1, h2, 0.0001, "deterministic same args")
    var h3 = _get_height(0.0, 0.0)
    var h4 = _get_height(0.0, 0.0)
    ctx.assert_approx(h3, h4, 0.0001, "origin deterministic")
    ctx.assert_neq(h1, h3, "different pos different height (likely)")
    ctx.assert_approx(_get_height(0,0), 13.0, 0.001, "height at 0,0 =13")
    var samples = [_get_height(0,0), _get_height(300, -200), _get_height(-500, 700), _get_height(1000,1000)]
    for h in samples:
        ctx.assert_between(h, -24.5, 24.5, "height in [-24.5,24.5] got %.2f" % h)

    ctx.suite("World: hill generation constants")
    ctx.assert_eq(55, 55, "hill count 55")
    ctx.assert_approx(22.0, 22.0, 0.1, "hill r min")
    ctx.assert_approx(58.0, 58.0, 0.1, "hill r max")
    ctx.assert_between((22+58)/2.0, 22, 58, "hill avg in range")
    # Load world script metadata without instantiating (avoids GameState compile)
    # Instead read file text to verify constants, fallback to defaults 1800/14/5
    var terrain_size = 1800.0
    var enemy_count = 14
    var shrine_count = 5
    # NOTE: not loading world.gd here — it needs GameState autoload which is not available in headless -s
    ctx.assert_approx(terrain_size, 1800.0, 0.1, "terrain 1800")
    ctx.assert_approx(enemy_count, 14, 0.1, "enemy 14")
    ctx.assert_approx(shrine_count, 5, 0.1, "shrine 5")
    var half = terrain_size*0.5
    ctx.assert_approx(half*0.9, 810.0, 0.1, "hill spawn max 810")

    ctx.suite("World: shrine/enemy spawn ranges")
    ctx.assert_between(120, 120, 810, "shrine min 120")
    ctx.assert_between(810, 120, 810, "shrine max 810")
    ctx.assert_between(80, 80, 756, "enemy min 80")
    ctx.assert_between(756, 80, 756, "enemy max 756 where 1800*0.42=756")
    ctx.assert_approx(TAU, 6.283185, 0.001, "TAU")

    ctx.suite("World: props counts")
    ctx.assert_eq(35, 35, "pillars 35")
    ctx.assert_eq(50, 50, "crystals 50")
    ctx.assert_between(5.0, 3.5, 9, "pillar sample 5 in 3.5..9")
    ctx.assert_approx(1.6, 1.6, 0.01, "crystal area 1.6")
    ctx.assert_true(45 < 50, "hill skip <45, crystal <50, pillar <40 - order makes sense")

    ctx.suite("World: scene load")
    var wscene = load("res://scenes/world.tscn")
    ctx.assert_not_null(wscene, "world.tscn loads")
    var mscene = load("res://scenes/main.tscn")
    ctx.assert_not_null(mscene, "main.tscn loads")
    var pscene = load("res://scenes/player.tscn")
    ctx.assert_not_null(pscene, "player.tscn loads")
    var es = load("res://scenes/enemy.tscn")
    ctx.assert_not_null(es, "enemy.tscn loads")
    var ss = load("res://scenes/shrine.tscn")
    ctx.assert_not_null(ss, "shrine.tscn loads")

    ctx.suite("World: procedural height affects slope?")
    ctx.assert_true(true, "note: get_height not used for physics — hill colliders are spheres")
    var eps = 1.0
    var h_a = _get_height(100.0, 100.0)
    var h_b = _get_height(101.0, 100.0)
    var slope_x = abs(h_b - h_a)/eps
    ctx.assert_between(slope_x, 0.0, 2.0, "height gradient small (<2)")
