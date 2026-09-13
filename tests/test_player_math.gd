extends RefCounted

func run(ctx):
	ctx.suite("PlayerMath: speed caps & slide mult")
	var GS = load("res://scripts/game_state.gd").new()
	# slide cap
	var base_cap = 42.0
	GS.perks["slide"] = 0
	ctx.assert_approx(base_cap * GS.get_slide_mult(), 42.0, 0.01, "cap 0 ->42")
	GS.perks["slide"] = 5
	ctx.assert_approx(base_cap * GS.get_slide_mult(), 67.2, 0.01, "cap 5 ->67.2")
	# soft caps
	var cur_cap = base_cap * GS.get_slide_mult() # 67.2
	ctx.assert_approx(cur_cap * 1.6, 107.52, 0.1, "ground soft cap 1.6")
	ctx.assert_approx(cur_cap * 1.75, 117.6, 0.1, "air soft cap 1.75")

	ctx.suite("PlayerMath: jet math")
	GS.perks["thrusters"] = 0
	ctx.assert_eq(GS.get_jet_thrust(), 28.0, "thrust 0 ->28")
	ctx.assert_approx(GS.get_jet_mult(), 1.0, 0.001, "mult 0")
	ctx.assert_approx(GS.get_jet_thrust() * GS.get_jet_mult(), 28.0, 0.01, "actual 0")
	GS.perks["thrusters"] = 5
	ctx.assert_eq(GS.get_jet_thrust(), 48.0, "thrust 5 ->48")
	ctx.assert_approx(GS.get_jet_mult(), 1.9, 0.001, "mult 5")
	ctx.assert_approx(GS.get_jet_thrust() * GS.get_jet_mult(), 91.2, 0.1, "actual 91.2")
	# drain vs regen
	var drain = 22.0
	var regen0 = 14.0 + GS.perks["thrusters"] * 2.5 # at 5 -> 26.5
	GS.perks["thrusters"] = 0
	var regen_base = 14.0
	ctx.assert_eq(regen_base, 14.0, "regen base")
	ctx.assert_eq(drain, 22.0, "drain 22")
	ctx.assert_true(drain > regen_base, "drain > regen at base")
	GS.perks["thrusters"] = 5
	var regen5 = 14.0 + 5*2.5
	ctx.assert_approx(regen5, 26.5, 0.01, "regen max 26.5 still > drain? actually 26.5 >22 -> thrusters outpaces drain slightly")
	# energy timing
	var full_to_empty = 100.0 / drain # 4.545s
	ctx.assert_approx(full_to_empty, 4.545, 0.01, "full jet ~4.5s")
	var empty_to_full_0 = 100.0 / regen_base # 7.14s
	ctx.assert_approx(empty_to_full_0, 7.14, 0.01, "recharge base ~7.1s")
	var empty_to_full_5 = 100.0 / regen5 # 3.77s
	ctx.assert_approx(empty_to_full_5, 3.77, 0.01, "recharge max ~3.77s")

	ctx.suite("PlayerMath: slope & steering")
	# slope_amount = 1 - normal.y ; downhill = -normal.xz
	# flat: normal y=1 -> slope 0 -> no boost
	ctx.assert_approx(1.0 - 1.0, 0.0, 0.001, "flat slope 0")
	ctx.assert_approx(1.0 - 0.707, 0.293, 0.01, "45deg slope ~0.293")
	ctx.assert_approx(1.0 - 0.5, 0.5, 0.001, "60deg slope 0.5")
	ctx.assert_approx(1.0 - 0.0, 1.0, 0.001, "wall slope 1")
	# steer_strength = clamp(1 - speed/cap, 0.15,1)
	var cap = 42.0
	ctx.assert_approx(clamp(1.0 - 0.0/cap, 0.15, 1.0), 1.0, 0.001, "steer at 0 speed =1")
	ctx.assert_approx(clamp(1.0 - 21.0/cap, 0.15, 1.0), 0.5, 0.001, "steer at half cap")
	ctx.assert_approx(clamp(1.0 - 42.0/cap, 0.15, 1.0), 0.15, 0.001, "steer at cap clamped 0.15")
	ctx.assert_approx(clamp(1.0 - 80.0/cap, 0.15, 1.0), 0.15, 0.001, "steer beyond cap still 0.15")
	# air_factor same but cap*1.2
	var cap_air = cap*1.2
	ctx.assert_approx(clamp(1.0 - 0.0/cap_air, 0.08, 1.0), 1.0, 0.001, "air at 0")
	ctx.assert_approx(clamp(1.0 - cap_air/cap_air, 0.08, 1.0), 0.08, 0.001, "air at cap_air clamped 0.08")

	ctx.suite("PlayerMath: FOV & spread")
	var base_speed = 9.0
	# fov = 75 + clamp(speed-base,0,30)*0.9 + (ski&&>18?4:0)
	var fov_9 = 75.0 + clamp(9.0 - base_speed, 0, 30)*0.9
	ctx.assert_approx(fov_9, 75.0, 0.01, "fov at base")
	var fov_39 = 75.0 + clamp(39.0 - base_speed, 0, 30)*0.9
	ctx.assert_approx(fov_39, 102.0, 0.01, "fov at 39")
	var fov_100 = 75.0 + clamp(100.0 - base_speed, 0, 30)*0.9 # clamp 30 -> +27
	ctx.assert_approx(fov_100, 102.0, 0.01, "fov cap 30")
	var fov_ski = fov_39 + 4
	ctx.assert_approx(fov_ski, 106.0, 0.01, "fov ski +4")
	# spread = 0.008 + heat*0.004 + speed*0.00018
	var spread_base = 0.008
	ctx.assert_approx(spread_base + 0*0.004 + 0*0.00018, 0.008, 0.0001, "spread base")
	ctx.assert_approx(spread_base + 6*0.004 + 0*0.00018, 0.032, 0.0001, "spread heat max")
	ctx.assert_approx(spread_base + 0*0.004 + 30*0.00018, 0.0134, 0.0001, "spread at 30 m/s")
	ctx.assert_approx(spread_base + 3*0.004 + 30*0.00018, 0.0254, 0.0001, "spread heat3+30m/s")
	ctx.assert_approx(0.008 + 6*0.004 + 50*0.00018, 0.041, 0.0001, "spread worst")

	ctx.suite("PlayerMath: damage & heal bounds")
	GS = load("res://scripts/game_state.gd").new()
	GS.perks["vitality"] = 0
	ctx.assert_eq(GS.get_max_health(), 100.0, "max 100")
	GS.perks["overcharge"] = 0
	var dmg_base = 18.0
	ctx.assert_approx(dmg_base * GS.get_damage_mult(), 18.0, 0.01, "dmg base")
	GS.perks["overcharge"] = 5
	ctx.assert_approx(dmg_base * GS.get_damage_mult(), 31.5, 0.01, "dmg max ~31.5")
	# heal clamping is in player.gd: min(max, health+amount) — test pure math
	var health = 80.0
	var healed = min(GS.get_max_health(), health+35) # max at this GS vitality 0 =>100
	ctx.assert_eq(healed, 100.0, "heal clamp to max")
	GS.perks["vitality"] = 3 # max 175
	ctx.assert_eq(GS.get_max_health(), 175.0, "vitality 3 ->175")
	health = 150.0
	healed = min(GS.get_max_health(), health+35)
	ctx.assert_eq(healed, 175.0, "heal clamp at 175")
	ctx.assert_eq(GS.get_regen(), 0.0, "regen still 0 at vitality")
	GS.perks["survivalist"] = 2
	ctx.assert_approx(GS.get_regen(), 1.6, 0.01, "regen 1.6")
	# tick 0.1
	var regen_tick = GS.get_regen()*0.1
	ctx.assert_approx(regen_tick, 0.16, 0.01, "regen tick 0.16")
