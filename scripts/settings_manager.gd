extends Node

# SETTINGS MANAGER — persistent functional video/audio/controls
# File: user://settings.cfg  (ConfigFile)
# Applied at startup, on change, and when entering game

signal setting_changed(section, key, value)
signal video_applied
signal audio_applied

const PATH := "user://settings.cfg"

# Defaults — expand here to add new options without breaking old saves
var defaults := {
	"video": {
		"resolution": Vector2i(1280, 720), # options: 1280x720, 1600x900, 1920x1080, 2560x1440
		"window_mode": 0, # 0 Windowed, 1 Fullscreen, 2 Borderless
		"vsync": 1, # 0 Off, 1 On
		"msaa": 1, # 0 Off, 1 2x, 2 4x, 3 8x
		"max_fps": 0, # 0 Unlimited, 30,60,120,144,240
		"fov": 90, # 70-100, applied to player cam
		"shadows": 2, # 0 Off, 1 Low, 2 Medium, 3 High
		"volumetric_fog": true,
		"fog_enabled": true,  # regular distance fog — separate toggle for visibility
		"fog_density": 0.003, # distance fog thickness (matches default_env.tres)
		"glow": true,
		"brightness": 1.0, # 0.7-1.3 maps to tonemap exposure
		"preset": "custom", # low / medium / high / laptop / custom
	},
	"audio": {
		"master": 80, # 0-100 linear
		"music": 75,
		"sfx": 85,
		"muted": false,
	},
	"controls": {
		"mouse_sens": 1.0, # 0.2 .. 3.0 multiplier on 0.0022 base
		"invert_y": false,
		"fov_slider": 90,
		"camera_mode": "first_person", # first_person / third_person
	}
}

var settings := {}

func _ready():
	# ensure audio buses exist early
	_ensure_buses()
	load_settings()
	apply_all()
	# Re-apply video settings whenever a WorldEnvironment / DirectionalLight3D
	# enters the tree. The Main Menu has none, so without this hook toggles
	# changed there (fog / glow / brightness / shadows) never reached the game
	# scene — they only showed up after the user touched a slider in-game.
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node):
	if node is WorldEnvironment or node is DirectionalLight3D:
		call_deferred("_apply_video_deferred")

# --- Bus setup ---
func _ensure_buses():
	# Make sure we have Master, Music, SFX
	if AudioServer.get_bus_count() == 0:
		return
	# Check bus names
	var has_music = false
	var has_sfx = false
	for i in AudioServer.get_bus_count():
		var n = AudioServer.get_bus_name(i)
		if n == "Music": has_music = true
		if n == "SFX": has_sfx = true
	if not has_music:
		AudioServer.add_bus(1) # insert after Master
		AudioServer.set_bus_name(1, "Music")
		AudioServer.set_bus_send(1, "Master")
	if not has_sfx:
		# add after Music if exists, else after Master
		var idx = AudioServer.get_bus_count()
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	# debug
	# print("Buses: ", AudioServer.get_bus_count(), " names: ", [AudioServer.get_bus_name(i) for i in AudioServer.get_bus_count()])

# --- Load / Save ---
func load_settings():
	settings = defaults.duplicate(true)
	var cfg = ConfigFile.new()
	var err = cfg.load(PATH)
	if err != OK:
		print("[Settings] no existing file — using defaults")
		return
	for section in defaults.keys():
		if not cfg.has_section(section):
			continue
		for key in defaults[section].keys():
			if cfg.has_section_key(section, key):
				var val = cfg.get_value(section, key)
				# type coerce Vector2i from string if needed
				if typeof(defaults[section][key]) == TYPE_VECTOR2I and typeof(val) == TYPE_STRING:
					var parts = val.split("x")
					if parts.size()==2:
						val = Vector2i(int(parts[0]), int(parts[1]))
				settings[section][key] = val
	# load extra keys not in defaults (e.g. controls.bindings)
	if cfg.has_section("controls") and cfg.has_section_key("controls", "bindings"):
		settings["controls"]["bindings"] = cfg.get_value("controls", "bindings")
	var camera_mode := str(settings["controls"].get("camera_mode", "first_person"))
	if camera_mode not in ["first_person", "third_person"]:
		settings["controls"]["camera_mode"] = "first_person"
	print("[Settings] loaded from ", PATH, ": ", settings)

func save_settings():
	var cfg = ConfigFile.new()
	for section in settings.keys():
		for key in settings[section].keys():
			var v = settings[section][key]
			# Store Vector2i as string for robustness across Godot versions
			# ConfigFile supports Vector2i but string is safer for cross-check
			cfg.set_value(section, key, v)
	var err = cfg.save(PATH)
	if err != OK:
		push_error("[Settings] save failed: %d" % err)
	else:
		print("[Settings] saved to ", PATH)

func get_s(section: String, key: String):
	if settings.has(section) and settings[section].has(key):
		return settings[section][key]
	if defaults.has(section) and defaults[section].has(key):
		return defaults[section][key]
	return null

func set_s(section: String, key: String, value, apply_now:=true, save_now:=true):
	if not settings.has(section):
		settings[section] = {}
	settings[section][key] = value
	emit_signal("setting_changed", section, key, value)
	if save_now:
		save_settings()
	if apply_now:
		match section:
			"video": apply_video()
			"audio": apply_audio()
			"controls": apply_controls()
	# no return

# --- Apply ---
func apply_all():
	apply_video()
	apply_audio()
	apply_controls()

func apply_video():
	var v = settings["video"]
	# Brightness / fog / glow applied to WorldEnvironment if present — do via deferred to allow scene to be ready
	call_deferred("_apply_video_deferred")

	# Window mode / resolution / vsync
	var wm = int(v["window_mode"])
	var res = v["resolution"]
	if typeof(res) == TYPE_STRING:
		var p = res.split("x")
		if p.size()==2: res = Vector2i(int(p[0]), int(p[1]))
	# VSync
	var vsync_on = int(v["vsync"]) == 1
	var vsync_mode = DisplayServer.VSYNC_ENABLED if vsync_on else DisplayServer.VSYNC_DISABLED
	# Try to apply; headless will ignore
	if DisplayServer.get_name() != "headless":
		match wm:
			0: # Windowed
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				DisplayServer.window_set_size(res)
				# center
				var screen = DisplayServer.screen_get_size()
				var pos = (screen - res) / 2
				DisplayServer.window_set_position(pos)
				DisplayServer.window_set_vsync_mode(vsync_mode)
			1: # Fullscreen
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
				DisplayServer.window_set_vsync_mode(vsync_mode)
			2: # Borderless windowed (MAXIMIZED borderless)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
				DisplayServer.window_set_size(DisplayServer.screen_get_size())
				DisplayServer.window_set_position(Vector2i(0,0))
				DisplayServer.window_set_vsync_mode(vsync_mode)
	# MSAA
	var msaa_val = int(v["msaa"])
	var viewport = get_viewport()
	if viewport:
		match msaa_val:
			0: viewport.msaa_3d = Viewport.MSAA_DISABLED
			1: viewport.msaa_3d = Viewport.MSAA_2X
			2: viewport.msaa_3d = Viewport.MSAA_4X
			3: viewport.msaa_3d = Viewport.MSAA_8X
		# FXAA for low
		if msaa_val == 0:
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		else:
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	# FPS limit
	var cap = int(v["max_fps"])
	Engine.max_fps = cap
	# Shadows — handled deferred (needs DirectionalLight)
	print("[Settings] video applied: ", v, " msaa:", msaa_val, " vsync:", vsync_on, " wm:", wm)
	emit_signal("video_applied")

func _apply_video_deferred():
	if not settings.has("video"): return
	var v = settings["video"]
	# Apply environment settings to every WorldEnvironment in the scene
	var scene = get_tree().current_scene
	if scene:
		for env_node in scene.find_children("*", "WorldEnvironment", true, false):
			if env_node.environment:
				var env = env_node.environment
				# volumetric fog
				env.volumetric_fog_enabled = bool(v.get("volumetric_fog", true))
				# regular distance fog (visibility toggle — separate from volumetric)
				env.fog_enabled = bool(v.get("fog_enabled", true))
				# distance fog thickness
				env.fog_density = clampf(float(v.get("fog_density", 0.003)), 0.0, 0.05)
				# glow
				env.glow_enabled = bool(v["glow"])
				# brightness via tonemap exposure
				var bright = float(v["brightness"])
				env.tonemap_exposure = bright
	# Shadows
	var light = get_tree().current_scene
	if light:
		light = light.find_child("DirectionalLight3D", true, false)
		if light:
			var s = int(v["shadows"])
			match s:
				0:
					light.shadow_enabled = false
				1:
					light.shadow_enabled = true
					# size handled via atlas; keep filter low
					light.directional_shadow_blend_splits = false
				2:
					light.shadow_enabled = true
					light.directional_shadow_blend_splits = true
				3:
					light.shadow_enabled = true
					light.directional_shadow_blend_splits = true
	# Apply FOV to both player cameras if in game
	var player = get_tree().get_first_node_in_group("player")
	if player:
		for cam in player.find_children("*", "Camera3D", true, false):
			cam.fov = float(v["fov"])

func apply_audio():
	var a = settings["audio"]
	# Master / Music / SFX buses
	for bus_name in ["Master", "Music", "SFX"]:
		var idx = AudioServer.get_bus_index(bus_name)
		if idx == -1: continue
		var vol_key = bus_name.to_lower() if bus_name != "Master" else "master"
		if not a.has(vol_key):
			continue
		var pct = int(a[vol_key])
		var db = linear_to_db(pct / 100.0) if pct > 0 else -80.0
		AudioServer.set_bus_volume_db(idx, db)
		AudioServer.set_bus_mute(idx, bool(a["muted"]) or pct == 0)
	print("[Settings] audio applied: ", a)
	emit_signal("audio_applied")

func apply_controls():
	# apply custom bindings if saved
	if settings["controls"].has("bindings"):
		var binds = settings["controls"]["bindings"]
		for action in binds.keys():
			var data = binds[action]
			# data is dict {keycode, phys}
			if typeof(data) != TYPE_DICTIONARY:
				continue
			# erase and add
			if InputMap.has_action(action):
				InputMap.action_erase_events(action)
				var ev = InputEventKey.new()
				ev.keycode = int(data.get("keycode", 0))
				ev.physical_keycode = int(data.get("phys", 0))
				InputMap.action_add_event(action, ev)
	# also handle mouse sens etc via player signal

# Helper: linear to db mock if not available? Godot has linear_to_db global
func linear_to_db(linear: float) -> float:
	if linear <= 0.0:
		return -80.0
	return 20.0 * log(linear) / log(10.0)

# Preset definitions: low (weak GPU) / medium / high / laptop (battery/heat cap)
var preset_defs := {
	"low": {"resolution": Vector2i(1280,720), "msaa": 0, "max_fps": 60, "shadows": 0, "volumetric_fog": false, "fog_enabled": false, "glow": false, "brightness": 0.85, "fov": 85},
	"medium": {"resolution": Vector2i(1600,900), "msaa": 1, "max_fps": 60, "shadows": 1, "volumetric_fog": true, "fog_enabled": true, "glow": true, "brightness": 1.0, "fov": 90},
	"high": {"resolution": Vector2i(1920,1080), "msaa": 2, "max_fps": 120, "shadows": 3, "volumetric_fog": true, "fog_enabled": true, "glow": true, "brightness": 1.05, "fov": 95},
	"laptop": {"resolution": Vector2i(1280,720), "msaa": 0, "max_fps": 30, "shadows": 0, "volumetric_fog": false, "fog_enabled": false, "glow": false, "brightness": 0.9, "fov": 85},
	"ultra": {"resolution": Vector2i(2560,1440), "msaa": 3, "max_fps": 240, "shadows": 3, "volumetric_fog": true, "fog_enabled": true, "glow": true, "brightness": 1.3, "fov": 100},
}

func apply_preset(name: String):
	var def = preset_defs.get(name, {})
	if def.is_empty():
		settings["video"]["preset"] = "custom"
		return
	var v = settings.get("video", defaults["video"].duplicate(true))
	for k in def.keys():
		v[k] = def[k]
	v["preset"] = name
	settings["video"] = v
	apply_video()
	save_settings()
	print("[Settings] preset applied: ", name, " -> ", v)

# Reset section to defaults
func reset_section(section: String):
	if defaults.has(section):
		settings[section] = defaults[section].duplicate(true)
		save_settings()
		apply_all()
