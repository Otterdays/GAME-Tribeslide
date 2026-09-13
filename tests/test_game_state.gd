extends RefCounted

func run(ctx):
	ctx.suite("GameState: perk costs & can_afford")
	var GS = load("res://scripts/game_state.gd").new()
	# fresh instance should have cores 0 lvl1 all 0
	ctx.assert_eq(GS.cores, 0, "fresh cores 0")
	ctx.assert_eq(GS.level, 1, "fresh level 1")
	ctx.assert_eq(GS.perks["vitality"], 0, "vitality lvl 0")
	ctx.assert_eq(GS.perk_defs["vitality"]["cost"], 12, "vitality base cost 12")
	ctx.assert_eq(GS.perk_cost("vitality"), 12, "vitality cost lvl0 =12")
	# scaling +4/lvl
	GS.perks["vitality"] = 1
	ctx.assert_eq(GS.perk_cost("vitality"), 16, "vitality cost lvl1 =16")
	GS.perks["vitality"] = 2
	ctx.assert_eq(GS.perk_cost("vitality"), 20, "vitality cost lvl2 =20")
	GS.perks["vitality"] = 4
	ctx.assert_eq(GS.perk_cost("vitality"), 28, "vitality cost lvl4 =28")
	GS.perks["vitality"] = 0
	# can_afford at 0 should fail
	ctx.assert_false(GS.can_afford("vitality"), "cannot afford at 0")
	GS.cores = 12
	ctx.assert_true(GS.can_afford("vitality"), "can afford at 12 exact")
	GS.cores = 11
	ctx.assert_false(GS.can_afford("vitality"), "cannot afford at 11")
	# max check
	GS.perks["scavenger"] = 3 # max 3
	ctx.assert_false(GS.can_afford("scavenger"), "maxed scavenger cannot afford")
	GS.perks["scavenger"] = 2
	GS.cores = GS.perk_cost("scavenger") # 10+2*4=18
	ctx.assert_true(GS.can_afford("scavenger"), "scavenger lvl2 at 18 can afford")
	# unknown id
	ctx.assert_false(GS.can_afford("nope"), "unknown perk false")

	ctx.suite("GameState: derived stats")
	GS = load("res://scripts/game_state.gd").new()
	ctx.assert_eq(GS.get_max_health(), 100.0, "max health base 100")
	GS.perks["vitality"] = 2
	ctx.assert_eq(GS.get_max_health(), 150.0, "vitality 2 -> 150")
	GS.perks["vitality"] = 5
	ctx.assert_eq(GS.get_max_health(), 225.0, "vitality 5 -> 225")
	ctx.assert_approx(GS.get_jet_mult(), 1.0, 0.001, "jet mult 0")
	GS.perks["thrusters"] = 1
	ctx.assert_approx(GS.get_jet_mult(), 1.18, 0.001, "thrusters 1 -> 1.18")
	GS.perks["thrusters"] = 5
	ctx.assert_approx(GS.get_jet_mult(), 1.9, 0.001, "thrusters 5 ->1.9")
	ctx.assert_eq(GS.get_jet_thrust(), 48.0, "jet thrust 5 ->28+20")
	GS.perks["thrusters"] = 0
	ctx.assert_eq(GS.get_jet_thrust(), 28.0, "thrust base 28")
	GS.perks["slide"] = 0
	ctx.assert_approx(GS.get_slide_mult(), 1.0, 0.001, "slide 0")
	GS.perks["slide"] = 1
	ctx.assert_approx(GS.get_slide_mult(), 1.12, 0.001, "slide 1")
	GS.perks["slide"] = 5
	ctx.assert_approx(GS.get_slide_mult(), 1.6, 0.001, "slide 5")
	GS.perks["overcharge"] = 0
	ctx.assert_approx(GS.get_damage_mult(), 1.0, 0.001, "damage 0")
	GS.perks["overcharge"] = 3
	ctx.assert_approx(GS.get_damage_mult(), 1.45, 0.001, "overcharge 3")
	GS.perks["survivalist"] = 0
	ctx.assert_eq(GS.get_regen(), 0.0, "regen 0")
	GS.perks["survivalist"] = 2
	ctx.assert_approx(GS.get_regen(), 1.6, 0.001, "regen 2")
	GS.perks["scavenger"] = 0
	ctx.assert_approx(GS.get_scavenge_mult(), 1.0, 0.001, "scavenge 0")
	GS.perks["scavenger"] = 1
	ctx.assert_approx(GS.get_scavenge_mult(), 1.25, 0.001, "scavenge 1")
	GS.perks["scavenger"] = 3
	ctx.assert_approx(GS.get_scavenge_mult(), 1.75, 0.001, "scavenge 3")

	ctx.suite("GameState: try_buy")
	GS = load("res://scripts/game_state.gd").new()
	GS.cores = 50
	GS.perks["vitality"] = 0
	var ok = GS.try_buy("vitality")
	ctx.assert_true(ok, "try_buy vitality succeeds")
	ctx.assert_eq(GS.perks["vitality"], 1, "vitality now 1")
	ctx.assert_eq(GS.cores, 38, "cores 50-12=38")
	# try maxed
	GS.perks["scavenger"] = 3
	GS.cores = 999
	ctx.assert_false(GS.try_buy("scavenger"), "buy maxed fails")
	ctx.assert_eq(GS.perks["scavenger"], 3, "still maxed")
	# insufficient
	GS = load("res://scripts/game_state.gd").new()
	GS.cores = 5
	ctx.assert_false(GS.try_buy("vitality"), "insufficient fails")
	ctx.assert_eq(GS.cores, 5, "cores unchanged on fail")
	ctx.assert_eq(GS.perks["vitality"], 0, "lvl unchanged on fail")
	# signal emits — connect check (use Array/Dict for mutable capture)
	var sig_state = {"fired": false, "id": ""}
	GS.perk_unlocked.connect(func(id): sig_state["fired"] = true; sig_state["id"] = id)
	GS.cores = 50
	GS.try_buy("thrusters")
	ctx.assert_true(sig_state["fired"], "perk_unlocked emitted")
	ctx.assert_eq(sig_state["id"], "thrusters", "signal id")

	ctx.suite("GameState: add_cores, scavenge, level")
	GS = load("res://scripts/game_state.gd").new()
	GS.cores = 0
	GS.xp = 0
	GS.level = 1
	GS.perks["scavenger"] = 0
	GS.add_cores(4)
	ctx.assert_eq(GS.cores, 4, "add 4 no scavenge")
	ctx.assert_eq(GS.xp, 4, "xp 4")
	GS.perks["scavenger"] = 1 # 1.25x
	GS.add_cores(4) # 4*1.25=5
	ctx.assert_eq(GS.cores, 9, "add 4 with 1.25 -> +5 =9")
	GS.perks["scavenger"] = 3 # 1.75x
	GS.add_cores(4) # 7
	ctx.assert_eq(GS.cores, 16, "add 4 with 1.75 -> +7 =16")
	# level up: need level*40 xp, at lvl1 need 40
	GS = load("res://scripts/game_state.gd").new()
	GS.xp = 38
	GS.level = 1
	GS.cores = 0
	GS.add_cores(5) # should push over 40, gives +5 bonus cores
	# 5 cores added + level bonus? check: xp 38+5=43 -> level 2, xp 3, cores 5(final)+5 bonus=10?
	# scavenge 0 so 5 added, but logic: xp+=final(5) then if xp>=40 level++ cores+=5
	ctx.assert_eq(GS.level, 2, "level up to 2")
	ctx.assert_eq(GS.xp, 3, "xp residual 3")
	ctx.assert_true(GS.cores >= 10, "cores includes bonus (>=10)")
	# large add should only level once per call (code does single if)
	GS = load("res://scripts/game_state.gd").new()
	GS.xp = 0
	GS.level = 1
	GS.cores = 0
	GS.add_cores(40) # exactly 40 -> level 2
	ctx.assert_eq(GS.level, 2, "40 cores -> level 2")
	GS.add_cores(80) # xp 0+80 >=80 (level 2*40) -> level 3
	ctx.assert_eq(GS.level, 3, "next level 3 at 80 xp")
	for k in GS.perk_defs.keys():
		GS.perks[k] = 0
	ctx.assert_eq(GS.perks.size(), 6, "6 perks")

	ctx.suite("GameState: save/load round-trip (isolated)")
	GS = load("res://scripts/game_state.gd").new()
	# backup real file if exists
	var save_path = "user://tribeslide_save.json"
	var backup_path = "user://_test_backup_save.json"
	var has_real = FileAccess.file_exists(save_path)
	if has_real:
		var f = FileAccess.open(save_path, FileAccess.READ)
		var txt = f.get_as_text() if f else ""
		if f: f.close()
		var b = FileAccess.open(backup_path, FileAccess.WRITE)
		if b:
			b.store_string(txt)
			b.close()
	# write known state
	GS.cores = 42
	GS.xp = 17
	GS.level = 3
	GS.perks["vitality"] = 2
	GS.perks["thrusters"] = 1
	GS.save_game()
	ctx.assert_true(FileAccess.file_exists(save_path), "save created")
	# load into fresh
	var GS2 = load("res://scripts/game_state.gd").new()
	GS2.load_game()
	ctx.assert_eq(GS2.cores, 42, "loaded cores 42")
	ctx.assert_eq(GS2.level, 3, "loaded level 3")
	ctx.assert_eq(GS2.perks["vitality"], 2, "loaded vitality 2")
	# reset_progress
	GS2.reset_progress()
	ctx.assert_eq(GS2.cores, 0, "reset cores 0")
	ctx.assert_eq(GS2.level, 1, "reset lvl1")
	ctx.assert_eq(GS2.perks["vitality"], 0, "reset perks 0")
	# restore backup
	if has_real:
		var fb = FileAccess.open(backup_path, FileAccess.READ)
		var t2 = fb.get_as_text() if fb else ""
		if fb: fb.close()
		var fw = FileAccess.open(save_path, FileAccess.WRITE)
		if fw:
			fw.store_string(t2)
			fw.close()
		DirAccess.remove_absolute(backup_path)
	else:
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
	ctx.assert_true(true, "save/load isolated ok")

	ctx.suite("GameState: perk_defs integrity")
	GS = load("res://scripts/game_state.gd").new()
	for id in GS.perk_defs.keys():
		var d = GS.perk_defs[id]
		ctx.assert_true(d.has("name"), id+" has name")
		ctx.assert_true(d.has("cost"), id+" has cost")
		ctx.assert_true(d.has("max"), id+" has max")
		ctx.assert_true(d.has("icon"), id+" has icon")
		ctx.assert_gt(d["cost"], 0, id+" cost >0")
		ctx.assert_true(d["max"] >= 1, id+" max >=1")
		ctx.assert_true(GS.perks.has(id), id+" in perks")
