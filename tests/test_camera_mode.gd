extends RefCounted

# Camera-mode contract: input, saved setting, collision-safe chase camera,
# crosshair ray selection, and third-person pilot geometry.

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func run(ctx):
	var project_src := _read("res://project.godot")
	var player_src := _read("res://scripts/player.gd")
	var settings_src := _read("res://scripts/settings_manager.gd")
	var panel_src := _read("res://scripts/settings_panel.gd")
	var ui_src := _read("res://scripts/ui.gd")
	var scene_src := _read("res://scenes/player.tscn")

	ctx.suite("CameraMode: input + persistence")
	ctx.assert_true(project_src.contains("toggle_camera"), "toggle_camera action exists")
	ctx.assert_true(project_src.contains("\"physical_keycode\":86") or project_src.contains("\"physical_keycode\": 86") or project_src.contains("physical_keycode=86"), "toggle_camera defaults to V")
	ctx.assert_true(settings_src.contains("camera_mode"), "camera_mode setting exists")
	ctx.assert_true(settings_src.contains("first_person"), "first_person fallback exists")
	ctx.assert_true(settings_src.contains("third_person"), "third_person value exists")
	ctx.assert_true(panel_src.contains("toggle_camera"), "third-person action is rebindable")
	ctx.assert_true(panel_src.contains("CameraModeOpt"), "camera mode selector exists")

	ctx.suite("CameraMode: runtime wiring")
	ctx.assert_true(player_src.contains("_set_camera_mode"), "player has camera mode setter")
	ctx.assert_true(player_src.contains("_update_third_person_camera"), "player has chase camera update")
	ctx.assert_true(player_src.contains("PhysicsRayQueryParameters3D.create"), "chase camera collision query exists")
	ctx.assert_true(player_src.contains("third_person_camera.current"), "camera current state switches")
	ctx.assert_true(player_src.contains("ThirdPersonMuzzle"), "third-person muzzle path used")
	ctx.assert_true(player_src.contains("body_rig.visible = third"), "first person hides the third-person body")
	ctx.assert_true(player_src.contains("body_rig and is_third_person()"), "body pose runs in third person only")
	ctx.assert_true(player_src.contains("Vector3(0.0, 0.0, -0.18)"), "first-person camera sits clear of the body")
	ctx.assert_true(ui_src.contains("ThirdPersonRig/ThirdPersonCamera/RayCast3D"), "crosshair uses active camera ray")

	ctx.suite("CameraMode: pilot model contract")
	for node_name in ["Helmet", "Visor", "ShoulderL", "ShoulderR", "Backpack", "JetPodL", "JetPodR", "Core", "FinL", "FinR", "ThirdPersonWeapon"]:
		ctx.assert_true(scene_src.contains("name=\"%s\"" % node_name), "%s detail present" % node_name)
	ctx.assert_true(scene_src.contains("MatVisor"), "visor emissive material present")
	ctx.assert_true(scene_src.contains("MatJet"), "jet pod emissive material present")
	ctx.assert_true(scene_src.contains("cast_shadow = 1"), "pilot geometry casts shadows")
