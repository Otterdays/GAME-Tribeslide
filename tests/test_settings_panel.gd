extends RefCounted

# Tests for the 0.6.2 settings polish:
# - fog toggle wiring (distance fog + density slider + volumetric) in settings_panel.gd
# - settings_manager auto-apply hook so menu toggles reach the game scene
# - panel node-name contract kept for find_child() refresh + no version hardcode

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func run(ctx):
	var panel_src := _read("res://scripts/settings_panel.gd")
	var mgr_src := _read("res://scripts/settings_manager.gd")

	ctx.suite("SettingsPanel: atmosphere toggles")
	ctx.assert_true(panel_src.contains("DistFogCheck"), "distance fog toggle present")
	ctx.assert_true(panel_src.contains("FogCheck"), "volumetric fog toggle present")
	ctx.assert_true(panel_src.contains("GlowCheck"), "glow toggle present")
	ctx.assert_true(panel_src.contains("FogDensitySlider"), "fog density slider present")
	ctx.assert_true(panel_src.contains("FogDensityLab"), "fog density value label present")
	ctx.assert_true(panel_src.contains("_make_toggle"), "CheckButton toggle helper used")
	ctx.assert_true(panel_src.contains("CheckButton.new()"), "switch-style toggles")
	ctx.assert_true(panel_src.contains("Settings.set_s(\"video\",\"fog_density\", v)"),
		"density slider persists fog_density")
	ctx.assert_true(panel_src.contains("_fog_density_enabled(on)"),
		"density slider dims when fog toggled off")

	ctx.suite("SettingsPanel: presets + styling")
	ctx.assert_true(panel_src.contains("preset_buttons"), "preset buttons tracked for highlight")
	ctx.assert_true(panel_src.contains("_refresh_preset_buttons"), "preset highlight refresh")
	ctx.assert_true(panel_src.contains("_section_header"), "section headers present")
	ctx.assert_true(panel_src.contains("_style_slider"), "slider styling helper")
	ctx.assert_true(panel_src.contains("_style_tabs"), "tab styling helper")
	for node in ["ResOpt", "WmOpt", "VsyncCheck", "MsaaOpt", "FpsOpt", "FovSlider",
			"ShadowsOpt", "BrightSlider", "MuteCheck", "InvertCheck"]:
		ctx.assert_true(panel_src.contains("\"%s\"" % node), "node name %s kept for refresh" % node)
	ctx.assert_true(panel_src.contains("GV.current()"), "panel shows game version (no hardcode)")

	ctx.suite("SettingsManager: fog keys + auto-apply")
	ctx.assert_true(mgr_src.contains("\"fog_density\": 0.003"), "fog_density default present")
	ctx.assert_true(mgr_src.contains("env.fog_density = clampf"), "fog_density applied to env")
	ctx.assert_true(mgr_src.contains("node_added.connect(_on_node_added)"), "node_added hook connected")
	ctx.assert_true(mgr_src.contains("func _on_node_added"), "hook handler present")
	ctx.assert_true(mgr_src.contains("WorldEnvironment or node is DirectionalLight3D"),
		"hook filters WorldEnvironment / light enters")
	ctx.assert_true(mgr_src.contains("find_children(\"*\", \"WorldEnvironment\", true, false)"),
		"applies env settings to all WorldEnvironments")
