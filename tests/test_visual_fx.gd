extends RefCounted

# Tests for the 0.6.0–0.6.2 visual overhaul:
# - fx.gd pure helpers (heat ramp, trauma shake, crosshair gap) + null-host safety
# - crosshair_draw.gd property contract used by ui.gd
# - HUD / player / enemy / world wiring (source-level contracts, same idea as
#   test_game_version.gd's grep checks — most of these need autoloads to run)
# - .tscn comment-poison invariant (a '#' line in a .tscn corrupts the parser)

const FX = preload("res://scripts/fx.gd")

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func run(ctx):
	ctx.suite("VisualFX: fx.gd loads + null-host no-ops")
	ctx.assert_not_null(FX, "fx.gd loads")
	ctx.assert_eq(FX.particle_burst(null, Vector3.ZERO, Vector3.UP, 4,
		Color.WHITE, Color.WHITE, 1.0, 2.0, 0.1, 0.2, 0.5), null, "particle_burst null host -> null")
	FX.tracer(null, Vector3.ZERO, Vector3.ONE * 5.0, Color.WHITE, 0.03)
	FX.muzzle_flash(null)
	FX.impact(null, Vector3.ZERO, Vector3.UP)
	FX.scorch(null, Vector3.ZERO, Vector3.UP)
	FX.explosion(null, Vector3.ZERO)
	FX.debris(null, Vector3.ZERO)
	FX.vent_shard(null, Transform3D(), Vector3.UP)
	FX.damage_number(null, Vector3.ZERO, 12)
	ctx.assert_true(true, "all spawners null-host safe (no crash)")

	ctx.suite("VisualFX: heat_color ramp")
	var c0: Color = FX.heat_color(0.0, 6.0)
	ctx.assert_approx(c0.r, 0.2, 0.001, "heat 0 = cyan r")
	ctx.assert_approx(c0.g, 0.9, 0.001, "heat 0 = cyan g")
	ctx.assert_approx(c0.b, 1.0, 0.001, "heat 0 = cyan b")
	var c3: Color = FX.heat_color(3.0, 6.0)
	ctx.assert_approx(c3.r, 1.0, 0.001, "heat half r")
	ctx.assert_approx(c3.g, 0.55, 0.001, "heat half g (orange)")
	var c6: Color = FX.heat_color(6.0, 6.0)
	ctx.assert_approx(c6.g, 0.12, 0.001, "heat full -> red g")
	ctx.assert_approx(c6.b, 0.05, 0.001, "heat full -> red b")
	var prev_r := -1.0
	var monotonic := true
	for i in 5:
		var r: float = FX.heat_color(float(i) * 1.5, 6.0).r
		if r < prev_r - 0.0001:
			monotonic = false
		prev_r = r
	ctx.assert_true(monotonic, "red channel monotonic over full ramp")
	var over: Color = FX.heat_color(999.0, 6.0)
	ctx.assert_approx(over.g, 0.12, 0.001, "overheat clamps to red")
	var zero_max: Color = FX.heat_color(0.5, 0.0)
	ctx.assert_approx(zero_max.g, 0.12, 0.001, "heat_max 0 guard clamps to full")

	ctx.suite("VisualFX: trauma_offset bounds + determinism")
	var z := FX.trauma_offset(0.0, 123.4)
	ctx.assert_approx(z.length(), 0.0, 0.0001, "trauma 0 -> zero offset")
	var s1 := FX.trauma_offset(1.0, 7.7)
	var s2 := FX.trauma_offset(1.0, 7.7)
	ctx.assert_approx(s1.x, s2.x, 0.000001, "deterministic at same phase (x)")
	ctx.assert_approx(s1.z, s2.z, 0.000001, "deterministic at same phase (z)")
	var bound := 0.09 + 0.0001
	ctx.assert_true(abs(s1.x) <= bound and abs(s1.y) <= bound and abs(s1.z) <= bound,
		"trauma 1 within amp bound")
	var half := FX.trauma_offset(0.5, 3.3)
	var hb := 0.25 * 0.09 + 0.0001
	ctx.assert_true(abs(half.x) <= hb and abs(half.y) <= hb and abs(half.z) <= hb,
		"trauma 0.5 scales quadratically")
	var worst := 0.0
	for i in 60:
		var v := FX.trauma_offset(1.0, float(i) * 1.37)
		worst = max(worst, max(abs(v.x), max(abs(v.y), abs(v.z))))
	ctx.assert_true(worst <= bound, "amp bound holds across phases (worst %.4f)" % worst)

	ctx.suite("VisualFX: crosshair_gap range")
	ctx.assert_approx(FX.crosshair_gap(0.0), 5.0, 0.001, "gap min 5")
	ctx.assert_approx(FX.crosshair_gap(1.0), 20.0, 0.001, "gap max 20")
	ctx.assert_approx(FX.crosshair_gap(0.5), 12.5, 0.001, "gap midpoint 12.5")
	ctx.assert_approx(FX.crosshair_gap(-2.0), 5.0, 0.001, "gap clamps low")
	ctx.assert_approx(FX.crosshair_gap(3.0), 20.0, 0.001, "gap clamps high")

	ctx.suite("VisualFX: crosshair_draw contract")
	var ch = load("res://scripts/crosshair_draw.gd").new()
	ctx.assert_not_null(ch, "crosshair_draw instantiates headless")
	ctx.assert_eq(ch.spread_ratio, 0.0, "default spread_ratio 0")
	ctx.assert_eq(ch.heat_ratio, 0.0, "default heat_ratio 0")
	ctx.assert_eq(ch.aim_blend, 0.0, "default aim_blend 0")
	ctx.assert_false(ch.locked, "default not locked")
	ctx.assert_eq(ch.hit_timer, 0.0, "default hit_timer 0")
	ctx.assert_eq(ch.kill_timer, 0.0, "default kill_timer 0")
	ctx.assert_eq(ch.dmg_angle, -999.0, "default dmg_angle sentinel")
	ctx.assert_true(ch.has_method("_draw"), "crosshair has _draw")
	# ui.gd feeds these every frame — prove the property write path works
	ch.spread_ratio = 0.7
	ch.heat_ratio = 0.4
	ch.locked = true
	ch.hit_timer = 0.18
	ch.dmg_angle = 0.5
	ctx.assert_approx(ch.spread_ratio, 0.7, 0.0001, "spread_ratio writable (ui feed)")
	ctx.assert_approx(ch.heat_ratio, 0.4, 0.0001, "heat_ratio writable")
	ctx.assert_true(ch.locked, "locked writable")
	# marker timers decay in _process
	ch._process(0.1)
	ctx.assert_approx(ch.hit_timer, 0.08, 0.0001, "hit_timer decays in _process")
	ch.kill_timer = 0.3
	ch._process(0.5)
	ctx.assert_approx(ch.kill_timer, 0.0, 0.0001, "kill_timer floors at 0")
	ch.free()

	ctx.suite("VisualFX: HUD / player / enemy contracts")
	var ui_src := _read("res://scripts/ui.gd")
	var player_src := _read("res://scripts/player.gd")
	var enemy_src := _read("res://scripts/enemy.gd")
	var ch_src := _read("res://scripts/crosshair_draw.gd")
	ctx.assert_true(ui_src.contains("func hitmarker(kill: bool)"), "ui.gd exposes hitmarker(kill)")
	ctx.assert_true(ui_src.contains("func hit_flash(dir_angle"), "ui.gd hit_flash takes direction")
	ctx.assert_true(ui_src.contains("func _feed_crosshair"), "ui.gd feeds crosshair")
	ctx.assert_true(ui_src.contains("func _update_heat"), "ui.gd updates heat gauge")
	ctx.assert_true(ui_src.contains("HEAT_MAX"), "ui.gd defines HEAT_MAX")
	ctx.assert_true(player_src.contains("hud.hitmarker("), "player.gd calls hud.hitmarker")
	ctx.assert_true(player_src.contains("hud.hit_flash(dir_angle)"), "player.gd passes hit angle")
	ctx.assert_true(player_src.contains("_update_landing"), "player landing juice present")
	ctx.assert_true(player_src.contains("FX.trauma_offset"), "player uses trauma shake")
	ctx.assert_true(enemy_src.contains("hitmarker(true)"), "enemy.gd fires kill marker")
	ctx.assert_true(enemy_src.contains("charge_time"), "enemy charge telegraph duration (exported tunable)")
	ctx.assert_true(enemy_src.contains("_update_telegraph"), "enemy telegraph tick")
	ctx.assert_true(ch_src.contains("crosshair_gap"), "crosshair uses shared gap fn")

	ctx.suite("VisualFX: rifle viewmodel contract")
	var weapon_src := _read("res://scenes/player.tscn")
	ctx.assert_true(weapon_src.contains("size = Vector3(0.20, 0.15, 0.30)"),
		"rifle receiver is substantially thick")
	for node_name in ["StockButt", "StockCheekRest", "EnergyMagazine", "TriggerGuardBottom",
			"TopRail", "HandguardFrontBand", "CoolingRib4"]:
		var node_contract := "[node name=\"%s\" type=\"MeshInstance3D\" parent=\"Head/Camera3D/Gun\"]" % node_name
		ctx.assert_true(weapon_src.contains(node_contract), "%s detail present" % node_name)
	ctx.assert_true(weapon_src.contains("[node name=\"Muzzle\" type=\"Marker3D\" parent=\"Head/Camera3D/Gun\"]"),
		"rifle muzzle marker path preserved")
	ctx.assert_true(weapon_src.contains("[node name=\"EjectPort\" type=\"Marker3D\" parent=\"Head/Camera3D/Gun\"]"),
		"rifle eject marker path preserved")
	var gun_mesh_count := 0
	for line in weapon_src.split("\n"):
		if line.contains("type=\"MeshInstance3D\" parent=\"Head/Camera3D/Gun\""):
			gun_mesh_count += 1
	ctx.assert_gte(gun_mesh_count, 20, "rifle viewmodel has layered geometry")

	ctx.suite("VisualFX: muzzle-connected rifle fire contract")
	var fx_src := _read("res://scripts/fx.gd")
	ctx.assert_true(player_src.contains("q.from = fire_marker.global_position"),
		"first-person fire validates the muzzle path to the camera target")
	ctx.assert_true(player_src.contains("recoil = minf(recoil + 0.6, 0.9)"),
		"recoil accumulation is capped")
	ctx.assert_true(player_src.contains("recoil_pitch = minf("),
		"camera pitch kick is capped")
	ctx.assert_true(player_src.contains("fire_marker if not is_third_person() else null"),
		"first-person beam requests muzzle follow while third-person stays static")
	ctx.assert_true(fx_src.contains("follow_muzzle: Node3D = null"),
		"tracer accepts an optional muzzle follower")
	ctx.assert_true(fx_src.contains("follow_muzzle.global_position"),
		"muzzle-follow tracer refreshes its visible origin")
	ctx.assert_true(fx_src.contains("pulse.tween_method"),
		"muzzle-follow tracer is a short-lived animated pulse")

	ctx.suite("VisualFX: floating enemy health bar contract")
	var enemy_scene_src := _read("res://scenes/enemy.tscn")
	var health_bar_scene_src := _read("res://scenes/enemy_health_bar.tscn")
	var health_bar_script_src := _read("res://scripts/enemy_health_bar.gd")
	ctx.assert_not_null(load("res://scenes/enemy_health_bar.tscn"), "enemy health bar scene loads")
	for node_name in ["FlightHardware", "FlightRing", "StabilizerL", "StabilizerR", "FinL", "FinR"]:
		ctx.assert_true(enemy_scene_src.contains("name=\"%s\"" % node_name),
			"floating enemy detail %s present" % node_name)
	ctx.assert_true(enemy_scene_src.contains("res://scenes/enemy_health_bar.tscn"),
		"enemy scene uses separate health bar scene")
	ctx.assert_true(health_bar_scene_src.contains("name=\"Background\""),
		"health bar background element present")
	ctx.assert_true(health_bar_scene_src.contains("name=\"Fill\""),
		"health bar fill element present")
	ctx.assert_true(health_bar_scene_src.contains("name=\"Label\""),
		"health bar label element present")
	ctx.assert_true(health_bar_script_src.contains("func set_health"),
		"health bar exposes set_health(current, max)")
	ctx.assert_true(enemy_src.contains("health_bar.set_health"),
		"enemy updates health bar on damage")

	ctx.suite("VisualFX: world detail wiring")
	var world_src := _read("res://scripts/world.gd")
	ctx.assert_true(world_src.contains("spawn_environment_details"), "world detail scatter fn")
	ctx.assert_true(world_src.contains("ConcavePolygonShape3D"), "world trimesh terrain collider")
	ctx.assert_true(world_src.contains("_make_noise_material"), "procedural noise materials")
	ctx.assert_true(world_src.contains("MultiMesh"), "multimesh scatter present")
	ctx.assert_true(world_src.contains("_lift_player_above_terrain"), "terrain-safe spawn helper")

	ctx.suite("VisualFX: living ground contract (0.7.0)")
	ctx.assert_true(world_src.contains("func _terrain_tint("), "biome tint fn present")
	ctx.assert_true(world_src.contains("ARRAY_COLOR"), "terrain bakes vertex colors")
	ctx.assert_true(world_src.contains("colors[i] = _terrain_tint("), "terrain loops tint into vertex colors")
	ctx.assert_true(world_src.contains("TERRAIN_LICHEN"), "lichen tint constant present")
	ctx.assert_true(world_src.contains("_patch_noise"), "patch noise drives biomes")
	ctx.assert_true(world_src.contains("func _biased_point("), "center-biased scatter helper")
	ctx.assert_true(world_src.contains("func spawn_ambient_wind("), "ambient wind spawner")
	ctx.assert_true(world_src.contains("GPUParticles3D"), "wind uses GPU particles")
	ctx.assert_true(world_src.contains("_wind.global_position = player.global_position"), "wind follows the player")
	ctx.assert_true(world_src.contains("SnowDrift"), "snow drift layer named")
	ctx.assert_true(world_src.contains("WindGusts"), "wind gust layer named")
	ctx.assert_true(world_src.contains("func _make_sway_material("), "sway material fn present")
	ctx.assert_true(world_src.contains("const SWAY_SHADER"), "custom sway shader present")
	ctx.assert_true(world_src.contains("TIME * sway_speed"), "sway shader is time-animated")
	ctx.assert_true(world_src.contains("IceArch"), "ice arch landmark present")
	ctx.assert_true(world_src.contains("AetherMoss"), "glow moss scatter present")
	ctx.assert_true(world_src.contains("FrostSpires"), "spire scatter present")
	ctx.assert_true(world_src.contains("func _make_hill_mesh("), "mounds rebuild as tinted meshes")
	ctx.assert_true(world_src.contains("hill_mat"), "mounds share the terrain-style material")
	ctx.assert_true(world_src.contains("_build_edge_skirt"), "map edge skirt builder")
	ctx.assert_true(world_src.contains("EdgeSkirt"), "edge skirt node named")
	ctx.assert_true(world_src.contains("as_normal_map"), "procedural normal-map variation")
	ctx.assert_true(world_src.contains("detail_enabled"), "noise detail layer present")
	ctx.assert_true(world_src.contains("_terrain_tint(v.x, v.z, n.y, ao)"), "terrain bakes vertex AO")
	ctx.assert_true(world_src.contains("_hill_spots"), "mound rim data for bridging scatter")
	ctx.assert_true(world_src.contains("HillRubble"), "mound rim rubble layer")
	ctx.assert_true(world_src.contains("SnowDrifts"), "mound rim drift layer")

	ctx.suite("VisualFX: environment + scene wiring")
	var env_src := _read("res://default_env.tres")
	ctx.assert_true(env_src.contains("background_mode = 2"), "env uses sky background")
	ctx.assert_true(env_src.contains("ssao_enabled = true"), "SSAO enabled")
	ctx.assert_true(env_src.contains("ssr_enabled = true"), "SSR enabled")
	ctx.assert_true(env_src.contains("adjustment_enabled = true"), "color grading enabled")
	ctx.assert_true(env_src.contains("volumetric_fog_enabled = true"), "volumetric fog enabled")
	ctx.assert_true(env_src.contains("aurora"), "sky shader has aurora band")
	ctx.assert_true(env_src.contains("glow_levels/4 = 1.0"), "glow level 4 boosted")
	var game_src := _read("res://scenes/game.tscn")
	ctx.assert_true(game_src.contains("FillLight"), "game.tscn fill light added")
	ctx.assert_true(game_src.contains("directional_shadow_max_distance"), "shadow distance tuned")
	ctx.assert_true(game_src.contains("2.5, 20, 2.5"), "game.tscn player spawn above terrain")
	var main_src := _read("res://scenes/main.tscn")
	ctx.assert_true(main_src.contains("FillLight"), "main.tscn fill light added")
	ctx.assert_true(main_src.contains("2.5, 20, 2.5"), "main.tscn player spawn above terrain")

	ctx.suite("VisualFX: .tscn comment-poison invariant")
	for sc in ["res://scenes/player.tscn", "res://scenes/enemy.tscn", "res://scenes/game.tscn",
			"res://scenes/main.tscn", "res://scenes/world.tscn", "res://scenes/shrine.tscn"]:
		var src := _read(sc)
		var poisoned := false
		for line in src.split("\n"):
			if line.begins_with("#"):
				poisoned = true
				break
		ctx.assert_false(poisoned, "%s free of '#' comment lines" % sc.get_file())

	ctx.suite("VisualFX: 0.9.0 gameplay feel, speed lines & audio")
	FX.ski_carve_spray(null, Vector3.ZERO, Vector3.FORWARD)
	FX.heat_wisp(null, Vector3.ZERO)
	FX.play_sfx(null, "laser")
	FX.play_sfx(null, "unknown_kind")
	ctx.assert_true(true, "0.9.0 FX spawners and play_sfx are null-host safe")
	var sl = load("res://scripts/speed_lines_draw.gd").new()
	ctx.assert_not_null(sl, "speed_lines_draw instantiates headless")
	ctx.assert_eq(sl.intensity, 0.0, "speed lines default intensity 0")
	sl.intensity = 0.65
	sl.is_skiing = true
	sl._process(0.1)
	ctx.assert_gt(sl.phase, 0.0, "speed lines phase advances in _process")
	sl.free()
	ctx.assert_true(player_src.contains("jump_buffer_timer"), "player.gd has jump buffering")
	ctx.assert_true(player_src.contains("var base_fov"), "player.gd preserves Settings base_fov")
	ctx.assert_true(player_src.contains("look_sway"), "player.gd has mouse-look weapon sway")
	ctx.assert_true(player_src.contains("func on_enemy_killed_by_player"), "player.gd exposes momentum kill reward hook")
	ctx.assert_true(player_src.contains("FX.ski_carve_spray"), "player.gd triggers ski carve spray")
	ctx.assert_true(player_src.contains("FX.heat_wisp"), "player.gd triggers hot-barrel heat wisp")
	ctx.assert_true(player_src.contains("FX.play_sfx("), "player.gd plays procedural SFX")
	ctx.assert_true(ui_src.contains("speed_lines_draw.gd"), "ui.gd mounts radial speed lines")
	ctx.assert_true(ui_src.contains("func show_style_callout"), "ui.gd exposes style callout banner")
	ctx.assert_true(ui_src.contains("MoveStateLabel"), "ui.gd displays movement state pill")
	ctx.assert_true(enemy_src.contains("on_enemy_killed_by_player"), "enemy.gd notifies player on kill")
	ctx.assert_true(env_src.contains("pdir"), "sky shader includes ringed alien planet")

	ctx.suite("VisualFX: 0.9.1 soundtracks & studio SFX")
	var ST = load("res://scripts/soundtrack.gd")
	ctx.assert_not_null(ST, "soundtrack.gd loads")
	ctx.assert_eq(ST.play(null, ST.MENU_TRACK), null, "Soundtrack.play null-host safe")
	ST.set_ducked(null, true)
	ctx.assert_true(FileAccess.file_exists(ST.MENU_TRACK), "music_menu.wav exists")
	ctx.assert_true(FileAccess.file_exists(ST.GAME_TRACK), "music_game.wav exists")
	for sfx_name in ["sfx_laser.wav", "sfx_explosion.wav", "sfx_pickup.wav", "sfx_ui_click.wav"]:
		ctx.assert_true(FileAccess.file_exists("res://assets/audio/" + sfx_name), "%s exists" % sfx_name)
	var menu_src := _read("res://scripts/main_menu.gd")
	var pause_src := _read("res://scripts/pause_menu.gd")
	ctx.assert_true(menu_src.contains("Soundtrack.MENU_TRACK"), "main_menu.gd plays menu soundtrack")
	ctx.assert_true(world_src.contains("Soundtrack.GAME_TRACK"), "world.gd plays in-game soundtrack")
	ctx.assert_true(pause_src.contains("Soundtrack.set_ducked"), "pause_menu.gd ducks music on pause")

	ctx.suite("VisualFX: 0.11.1 procedural PBR frontier ground")
	ctx.assert_true(world_src.contains("const TERRAIN_SHADER"), "world-space PBR terrain shader present")
	ctx.assert_true(world_src.contains("func _make_terrain_material()"), "terrain material factory present")
	ctx.assert_true(world_src.contains("var hill_mat := terrain_mat"), "hills share world-space terrain material")
	ctx.assert_true(world_src.contains("var res := 160"), "terrain mesh upgraded to 160x160")
	ctx.assert_true(world_src.contains("sastrugi"), "wind-carved sastrugi ripples in terrain shader")
	ctx.assert_true(world_src.contains("strata_band"), "stratified slope rock in terrain shader")
	ctx.assert_true(world_src.contains("ice_mask"), "reflective glacial ice basins in terrain shader")
	ctx.assert_true(world_src.contains("sparkle"), "view-dependent snow micro-sparkle in terrain shader")
	ctx.assert_true(world_src.contains("vein_color"), "pulsing aether lichen veins in terrain shader")
	ctx.assert_true(world_src.contains("surface_height("), "analytic world-space normal perturbation present")
	ctx.assert_true(world_src.contains("PebbleField"), "close-range scree pebble scatter present")
	ctx.assert_true(world_src.contains("IceSheets"), "low-profile basin ice sheet scatter present")

	ctx.suite("VisualFX: 0.12.1 sculpted frontier world elements")
	var WP = load("res://scripts/world_props.gd")
	ctx.assert_not_null(WP, "world_props.gd loads")
	var crag: ArrayMesh = WP.make_crag_mesh(42, 2.0, 0.7, 8, 4)
	ctx.assert_not_null(crag, "make_crag_mesh builds ArrayMesh")
	ctx.assert_gt(crag.get_surface_count(), 0, "crag mesh has surface geometry")
	var clust: Node3D = WP.build_crystal_cluster(null)
	ctx.assert_not_null(clust, "build_crystal_cluster returns Node3D")
	ctx.assert_gte(clust.get_child_count(), 4, "crystal cluster has main spire, shards, and halo")
	clust.free()
	var shrine_src := _read("res://scripts/shrine.gd")
	ctx.assert_true(world_src.contains("WorldProps.make_crag_mesh"), "world.gd uses sculpted crag meshes")
	ctx.assert_true(world_src.contains("WorldProps.dress_ruin_pillar"), "world.gd dresses ruin pillars")
	ctx.assert_true(world_src.contains("WorldProps.build_crystal_cluster"), "world.gd uses multi-shard crystal clusters")
	ctx.assert_true(world_src.contains("WorldProps.dress_ice_arch"), "world.gd dresses ice arches")
	ctx.assert_true(world_src.contains("WorldProps.dress_crashed_frigate"), "world.gd dresses crashed frigate landmark")
	ctx.assert_true(shrine_src.contains("SkyBeam"), "shrine.gd adds 65 m sky-beacon beam")
	ctx.assert_true(shrine_src.contains("ObeliskRing"), "shrine.gd adds orbiting obelisk fins")

	ctx.suite("VisualFX: 0.12.2 seamless hills, snow-dusted crags & hero Frigate")
	var wp_src := _read("res://scripts/world_props.gd")
	var crag_mat: ShaderMaterial = WP.make_crag_material(0.75)
	ctx.assert_not_null(crag_mat, "make_crag_material builds snow-dusted crag ShaderMaterial")
	var ice_p: ArrayMesh = WP.make_ice_patch_mesh(7100, 2.9)
	ctx.assert_not_null(ice_p, "make_ice_patch_mesh builds irregular ice ArrayMesh")
	ctx.assert_gt(ice_p.get_surface_count(), 0, "ice patch mesh has geometry")
	ctx.assert_true(wp_src.contains("const CRAG_SHADER"), "world_props.gd defines snow-dusted CRAG_SHADER")
	ctx.assert_true(wp_src.contains("WingPort"), "crashed frigate has swept-back wings")
	ctx.assert_true(wp_src.contains("EngineNacelle_C"), "crashed frigate has triple engine nacelles")
	ctx.assert_true(world_src.contains("rim_tuck"), "hills use C1 cosine-bell rim-tucked conforming domes")
	ctx.assert_true(world_src.contains("WorldProps.make_crag_material"), "boulders & rocks use snow-dusted crag shader")
