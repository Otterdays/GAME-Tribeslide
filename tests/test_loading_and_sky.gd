extends RefCounted

# Tests for 0.11.0 Skybox Overhaul & Scalable Async Loading Screen:
# - Seam-free aurora curtains (no atan wrap seam), galactic nebula, dual-layer stars,
#   ringed gas giant with Cassini gap + companion moon, high-altitude cirrus wisps
# - LoadingScreen headless instantiation, collect_load_steps() discovery protocol,
#   ResourceLoader threaded request wiring, World phased get_load_steps() contract,
#   and MainMenu -> LoadingScreen.transition_to wiring

class MockLoadParticipant extends Node:
	var deferred_load := false
	var ran := false
	func get_load_steps() -> Array:
		return [
			{"label": "STEP A", "weight": 2.0, "fn": Callable(self, "_do_step")},
			{"label": "STEP B", "weight": 1.0, "fn": Callable(self, "_do_step")},
		]
	func _do_step() -> void:
		ran = true

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func run(ctx):
	ctx.suite("Skybox: 0.11.0 seam-free cosmic sky shader")
	var env_src := _read("res://default_env.tres")
	ctx.assert_false(env_src.contains("atan(dir.z, dir.x)"), "aurora no longer uses seam-prone atan(dir.z, dir.x)")
	ctx.assert_true(env_src.contains("fbm2("), "sky shader uses fbm2 for organic aurora & clouds")
	ctx.assert_true(env_src.contains("noise3("), "sky shader uses 3D seamless noise for galactic nebula")
	ctx.assert_true(env_src.contains("gal_band"), "galactic nebula band present")
	ctx.assert_true(env_src.contains("sp2 = dir * 420.0"), "dual-layer starfield present")
	ctx.assert_true(env_src.contains("cassini"), "ringed gas giant has Cassini gap")
	ctx.assert_true(env_src.contains("mdir"), "companion ice moon present")
	ctx.assert_true(env_src.contains("cloud_tint"), "high-altitude horizon cirrus wisps present")

	ctx.suite("LoadingScreen: scalable phased loader contracts")
	var LoaderScript = load("res://scripts/loading_screen.gd")
	ctx.assert_not_null(LoaderScript, "loading_screen.gd loads")
	var loader = LoaderScript.new()
	ctx.assert_not_null(loader, "loading_screen instantiates headless")
	ctx.assert_eq(LoaderScript.transition_to(null, "res://scenes/game.tscn"), null, "transition_to null tree safe")
	loader.set_stage(0.5, "TEST STAGE")
	ctx.assert_approx(loader._target_progress, 0.5, 0.001, "set_stage updates target progress")
	loader._process(0.1)
	ctx.assert_gt(loader._display_progress, 0.0, "display progress smoothly advances in _process")
	loader.free()

	# Verify collect_load_steps() discovers nested phased participants dynamically
	var mock_root := Node.new()
	var child_part := MockLoadParticipant.new()
	mock_root.add_child(child_part)
	var steps: Array = LoaderScript.collect_load_steps(mock_root)
	ctx.assert_eq(steps.size(), 2, "collect_load_steps discovers nested participant steps")
	ctx.assert_eq(str(steps[0]["label"]), "STEP A", "step 0 label preserved")
	(steps[0]["fn"] as Callable).call()
	ctx.assert_true(child_part.ran, "discovered step callable executes cleanly")
	ctx.assert_eq(LoaderScript.collect_load_steps(null).size(), 0, "collect_load_steps null root safe")
	mock_root.free()

	var world_src := _read("res://scripts/world.gd")
	var loader_src := _read("res://scripts/loading_screen.gd")
	var menu_src := _read("res://scripts/main_menu.gd")
	ctx.assert_true(world_src.contains("var deferred_load := false"), "world.gd supports deferred_load (direct boot safe)")
	ctx.assert_true(world_src.contains("func get_load_steps() -> Array:"), "world.gd exposes get_load_steps() phased protocol")
	ctx.assert_true(world_src.contains("func _finish_world_boot()"), "world.gd splits final atmosphere/audio step")
	ctx.assert_true(loader_src.contains("load_threaded_request"), "loading screen uses threaded ResourceLoader")
	ctx.assert_true(loader_src.contains("load_threaded_get_status"), "loading screen polls threaded load status")
	ctx.assert_true(loader_src.contains("collect_load_steps"), "loading screen auto-discovers phased participants")
	ctx.assert_true(loader_src.contains("_mark_deferred_participants"), "loading screen sets deferred_load before tree entry")
	ctx.assert_true(menu_src.contains("LoadingScreen.transition_to"), "main_menu routes Single Player via LoadingScreen")
