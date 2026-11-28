extends Panel

# SETTINGS PANEL — reusable, functional Audio / Visual / Controls
# Instanced by MainMenu and PauseMenu
# Talks to Settings autoload (Settings)

signal closed

const GV = preload("res://scripts/game_version.gd")

# shared styling palette
const ACCENT := Color(0.4, 1.0, 0.7)
const TEXT_MAIN := Color(0.88, 0.91, 0.97)
const TEXT_DIM := Color(0.6, 0.65, 0.75, 0.7)

var tab_container: TabContainer
var is_rebinding := false
var rebind_action := ""
var rebind_button: Button = null
var preset_buttons := {}

# Map for controls display
var bindable_actions := ["move_forward","move_back","move_left","move_right","jump","ski","crouch","interact","redeem","shoot","aim","toggle_camera"]

func _ready():
	# Style
	_style_panel()
	# make centered, size will be set by parent, but default
	if size == Vector2.ZERO:
		size = Vector2(780, 560)
	# Build
	_build()
	# Load current values into UI
	_refresh_from_settings()
	# ensure on top
	z_index = 100

func _style_panel():
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.095, 0.985)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.32, 0.42, 0.62, 0.55)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 18
	add_theme_stylebox_override("panel", sb)

func _build():
	var root = VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 12
	root.offset_top = 10
	root.offset_right = -12
	root.offset_bottom = -10
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)
	var title_box = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)
	var title = Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", ACCENT)
	title_box.add_child(title)
	var subtitle = Label.new()
	subtitle.text = "AETHER FRONTIER  ·  v%s  ·  changes apply instantly" % GV.current()
	subtitle.add_theme_font_size_override("font_size", 8)
	subtitle.add_theme_color_override("font_color", TEXT_DIM)
	title_box.add_child(subtitle)
	var close = Button.new()
	close.text = "✕  CLOSE  [ESC]"
	close.custom_minimum_size = Vector2(130, 30)
	close.add_theme_font_size_override("font_size", 10)
	_style_button(close)
	close.pressed.connect(func(): emit_signal("closed"))
	header.add_child(close)

	var sep = HSeparator.new()
	root.add_child(sep)

	tab_container = TabContainer.new()
	tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.add_theme_constant_override("side_margin", 6)
	_style_tabs(tab_container)
	root.add_child(tab_container)

	_build_visual_tab()
	_build_audio_tab()
	_build_controls_tab()

	var footer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)
	var hint = Label.new()
	hint.text = "Changes apply instantly  •  Saved to user://settings.cfg"
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", TEXT_DIM)
	footer.add_child(hint)
	var reset = Button.new()
	reset.text = "RESET TO DEFAULTS"
	reset.custom_minimum_size = Vector2(150, 26)
	reset.add_theme_font_size_override("font_size", 8)
	_style_button(reset)
	reset.pressed.connect(_reset_all)
	footer.add_child(reset)

func _style_tabs(tc: TabContainer):
	var panel_sb = StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.07, 0.08, 0.12, 0.55)
	panel_sb.set_corner_radius_all(8)
	panel_sb.set_border_width_all(1)
	panel_sb.border_color = Color(0.25, 0.32, 0.48, 0.3)
	panel_sb.content_margin_left = 8
	panel_sb.content_margin_right = 8
	panel_sb.content_margin_top = 8
	panel_sb.content_margin_bottom = 8
	tc.add_theme_stylebox_override("panel", panel_sb)
	var bar_sb = StyleBoxFlat.new()
	bar_sb.bg_color = Color(0, 0, 0, 0)
	tc.add_theme_stylebox_override("tabbar_background", bar_sb)
	var sel = StyleBoxFlat.new()
	sel.bg_color = Color(0.13, 0.17, 0.26, 0.95)
	sel.set_corner_radius_all(6)
	sel.corner_radius_bottom_left = 0
	sel.corner_radius_bottom_right = 0
	sel.border_width_bottom = 2
	sel.border_color = ACCENT
	sel.content_margin_left = 12
	sel.content_margin_right = 12
	sel.content_margin_top = 4
	sel.content_margin_bottom = 4
	tc.add_theme_stylebox_override("tab_selected", sel)
	var unsel = StyleBoxFlat.new()
	unsel.bg_color = Color(0.08, 0.1, 0.15, 0.7)
	unsel.set_corner_radius_all(6)
	unsel.content_margin_left = 12
	unsel.content_margin_right = 12
	unsel.content_margin_top = 4
	unsel.content_margin_bottom = 4
	tc.add_theme_stylebox_override("tab_unselected", unsel)
	var hov = unsel.duplicate()
	hov.bg_color = Color(0.12, 0.15, 0.22, 0.85)
	tc.add_theme_stylebox_override("tab_hovered", hov)
	tc.add_theme_font_size_override("font_size", 10)
	tc.add_theme_color_override("font_selected_color", ACCENT)
	tc.add_theme_color_override("font_unselected_color", Color(0.72, 0.78, 0.88))
	tc.add_theme_color_override("font_hovered_color", Color(0.9, 0.95, 1))

func _style_button(btn: Button, accent := false, active := false):
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color(0.85, 0.38, 0.12, 0.95) if accent else Color(0.13, 0.16, 0.24, 0.92)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = Color(1.0, 0.55, 0.25) if accent else Color(0.3, 0.4, 0.6, 0.45)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	if active:
		normal.set_border_width_all(2)
		normal.border_color = ACCENT
		normal.bg_color = Color(0.16, 0.26, 0.24, 0.95)
	btn.add_theme_stylebox_override("normal", normal)
	var hover = normal.duplicate()
	hover.bg_color = hover.bg_color.lightened(0.12)
	hover.border_color = Color(1.0, 0.7, 0.4) if accent else Color(0.6, 0.75, 1.0, 0.8)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed_sb = normal.duplicate()
	pressed_sb.bg_color = Color(0.1, 0.3, 0.22, 0.95)
	pressed_sb.border_color = ACCENT
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	var disabled = normal.duplicate()
	disabled.bg_color = Color(0.1, 0.11, 0.15, 0.6)
	disabled.border_color = Color(0.3, 0.35, 0.45, 0.3)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color.WHITE if accent else TEXT_MAIN)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.55, 0.65))

func _style_slider(sl: HSlider):
	var track = StyleBoxFlat.new()
	track.bg_color = Color(0.16, 0.2, 0.3, 0.9)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	sl.add_theme_stylebox_override("slider", track)
	var fill = StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.62, 0.5, 0.85)
	fill.set_corner_radius_all(3)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)

func _card(parent: Container) -> VBoxContainer:
	var pc = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.105, 0.155, 0.85)
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.25, 0.32, 0.48, 0.35)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(pc)
	var inner = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_child(inner)
	return inner

func _section_header(parent: Container, text: String):
	var lab = Label.new()
	lab.text = text
	lab.add_theme_font_size_override("font_size", 10)
	lab.add_theme_color_override("font_color", ACCENT)
	parent.add_child(lab)

func _make_toggle(parent: Container, node_name: String, label_text: String, desc: String, tip := "") -> CheckButton:
	var wrap = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 0)
	parent.add_child(wrap)
	var cb = CheckButton.new()
	cb.name = node_name
	cb.text = label_text
	cb.add_theme_font_size_override("font_size", 10)
	cb.add_theme_color_override("font_color", TEXT_MAIN)
	cb.add_theme_color_override("font_hover_color", Color.WHITE)
	if tip != "":
		cb.tooltip_text = tip
	wrap.add_child(cb)
	if desc != "":
		var dl = Label.new()
		dl.text = "        " + desc
		dl.add_theme_font_size_override("font_size", 8)
		dl.add_theme_color_override("font_color", TEXT_DIM)
		wrap.add_child(dl)
	return cb

func _make_row(parent: Container, label_text: String) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 30)
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	parent.add_child(row)
	var lab = Label.new()
	lab.text = label_text
	lab.custom_minimum_size = Vector2(190, 0)
	lab.add_theme_font_size_override("font_size", 10)
	lab.add_theme_color_override("font_color", TEXT_MAIN)
	row.add_child(lab)
	return row

func _build_visual_tab():
	var vtab = VBoxContainer.new()
	vtab.name = "  VIDEO  "
	vtab.add_theme_constant_override("separation", 4)
	tab_container.add_child(vtab)

	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vtab.add_child(scroll)
	var inner = VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	scroll.add_child(inner)

	# ── DISPLAY ────────────────────────────────────────────────
	_section_header(inner, "DISPLAY")
	var display = _card(inner)

	# Resolution
	var r_row = _make_row(display, "RESOLUTION")
	var res_opt = OptionButton.new()
	res_opt.name = "ResOpt"
	res_opt.custom_minimum_size = Vector2(220, 0)
	for o in ["1280 x 720", "1600 x 900", "1920 x 1080", "2560 x 1440"]:
		res_opt.add_item(o)
	res_opt.item_selected.connect(func(idx):
		var map = [Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080), Vector2i(2560,1440)]
		Settings.set_s("video", "resolution", map[idx])
	)
	r_row.add_child(res_opt)

	# Window Mode
	var wm_row = _make_row(display, "WINDOW MODE")
	var wm_opt = OptionButton.new()
	wm_opt.name = "WmOpt"
	wm_opt.custom_minimum_size = Vector2(220, 0)
	for o in ["Windowed", "Fullscreen", "Borderless"]:
		wm_opt.add_item(o)
	wm_opt.item_selected.connect(func(idx): Settings.set_s("video","window_mode", idx))
	wm_row.add_child(wm_opt)

	# VSync
	var vs_row = _make_row(display, "V-SYNC")
	var vs_check = CheckButton.new()
	vs_check.name = "VsyncCheck"
	vs_check.text = "Enabled — reduces tearing, caps to monitor"
	vs_check.add_theme_font_size_override("font_size", 9)
	vs_check.toggled.connect(func(on): Settings.set_s("video","vsync", 1 if on else 0))
	vs_row.add_child(vs_check)

	# MSAA
	var ms_row = _make_row(display, "MSAA")
	var ms_opt = OptionButton.new()
	ms_opt.name = "MsaaOpt"
	ms_opt.custom_minimum_size = Vector2(220, 0)
	for o in ["Off (FXAA)", "2×", "4×", "8×"]:
		ms_opt.add_item(o)
	ms_opt.item_selected.connect(func(idx): Settings.set_s("video","msaa", idx))
	ms_row.add_child(ms_opt)

	# Max FPS
	var fps_row = _make_row(display, "FPS LIMIT")
	var fps_opt = OptionButton.new()
	fps_opt.name = "FpsOpt"
	fps_opt.custom_minimum_size = Vector2(220, 0)
	for o in ["Unlimited", "30", "60", "120", "144", "240"]:
		fps_opt.add_item(o)
	fps_opt.item_selected.connect(func(idx):
		var map = [0,30,60,120,144,240]
		Settings.set_s("video","max_fps", map[idx])
	)
	fps_row.add_child(fps_opt)

	# FOV
	var fov_row = _make_row(display, "FIELD OF VIEW")
	var fov_slider = HSlider.new()
	fov_slider.name = "FovSlider"
	fov_slider.min_value = 70
	fov_slider.max_value = 100
	fov_slider.step = 1
	fov_slider.custom_minimum_size = Vector2(180, 0)
	fov_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_slider(fov_slider)
	fov_row.add_child(fov_slider)
	var fov_lab = Label.new()
	fov_lab.name = "FovLab"
	fov_lab.text = "90°"
	fov_lab.custom_minimum_size = Vector2(45,0)
	fov_lab.add_theme_font_size_override("font_size", 10)
	fov_row.add_child(fov_lab)
	fov_slider.value_changed.connect(func(v):
		fov_lab.text = "%d°" % int(v)
		Settings.set_s("video","fov", int(v))
		Settings.set_s("controls","fov_slider", int(v), false, false) # mirror without double save
	)

	# Brightness
	var bright_row = _make_row(display, "BRIGHTNESS")
	var bright_slider = HSlider.new()
	bright_slider.name = "BrightSlider"
	bright_slider.min_value = 0.7
	bright_slider.max_value = 1.3
	bright_slider.step = 0.05
	bright_slider.custom_minimum_size = Vector2(180,0)
	bright_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_slider(bright_slider)
	bright_row.add_child(bright_slider)
	var bright_lab = Label.new()
	bright_lab.name = "BrightLab"
	bright_lab.text = "1.00"
	bright_lab.custom_minimum_size = Vector2(45,0)
	bright_lab.add_theme_font_size_override("font_size", 10)
	bright_row.add_child(bright_lab)
	bright_slider.value_changed.connect(func(v):
		bright_lab.text = "%.2f" % v
		Settings.set_s("video","brightness", v)
	)

	# ── QUALITY ────────────────────────────────────────────────
	_section_header(inner, "QUALITY")
	var quality = _card(inner)

	var sh_row = _make_row(quality, "SHADOWS")
	var sh_opt = OptionButton.new()
	sh_opt.name = "ShadowsOpt"
	sh_opt.custom_minimum_size = Vector2(220,0)
	for o in ["Off", "Low (1024)", "Medium (2048)", "High (4096)"]:
		sh_opt.add_item(o)
	sh_opt.item_selected.connect(func(idx): Settings.set_s("video","shadows", idx))
	sh_row.add_child(sh_opt)
	var sh_note = Label.new()
	sh_note.text = "        Off is fastest. Medium+ blends cascades for smoother distance shadows."
	sh_note.add_theme_font_size_override("font_size", 8)
	sh_note.add_theme_color_override("font_color", TEXT_DIM)
	quality.add_child(sh_note)

	# ── ATMOSPHERE ─────────────────────────────────────────────
	_section_header(inner, "ATMOSPHERE")
	var atmo = _card(inner)

	var dist_fog_check = _make_toggle(atmo, "DistFogCheck", "DISTANCE FOG",
		"Depth haze that fades the far horizon for scale. Off = clean, crisp sightlines.",
		"Environment.fog_enabled — the cheap fog")
	dist_fog_check.toggled.connect(func(on):
		Settings.set_s("video","fog_enabled", on)
		_fog_density_enabled(on)
	)

	var fden_row = _make_row(atmo, "        FOG DENSITY")
	var fden_slider = HSlider.new()
	fden_slider.name = "FogDensitySlider"
	fden_slider.min_value = 0.001
	fden_slider.max_value = 0.012
	fden_slider.step = 0.001
	fden_slider.custom_minimum_size = Vector2(180, 0)
	fden_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fden_slider.tooltip_text = "Thicker haze hides the far plane and adds depth; thinner keeps the horizon open."
	_style_slider(fden_slider)
	fden_row.add_child(fden_slider)
	var fden_lab = Label.new()
	fden_lab.name = "FogDensityLab"
	fden_lab.text = "0.003"
	fden_lab.custom_minimum_size = Vector2(45, 0)
	fden_lab.add_theme_font_size_override("font_size", 10)
	fden_row.add_child(fden_lab)
	fden_slider.value_changed.connect(func(v):
		fden_lab.text = "%.3f" % v
		Settings.set_s("video","fog_density", v)
	)

	var fog_check = _make_toggle(atmo, "FogCheck", "VOLUMETRIC FOG",
		"Light shafts and drifting mist around the sun and skis. The heaviest GPU option.",
		"Environment.volumetric_fog_enabled — god rays")
	fog_check.toggled.connect(func(on): Settings.set_s("video","volumetric_fog", on))

	var glow_check = _make_toggle(atmo, "GlowCheck", "BLOOM / GLOW",
		"Neon bloom on the sun, rings, reactor leaks and weapon fire.",
		"Environment.glow_enabled — HDR bloom")
	glow_check.toggled.connect(func(on): Settings.set_s("video","glow", on))

	# ── PRESETS ────────────────────────────────────────────────
	_section_header(inner, "QUALITY PRESETS")
	var presets = _card(inner)

	var preset_btns = HBoxContainer.new()
	preset_btns.add_theme_constant_override("separation", 6)
	preset_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	presets.add_child(preset_btns)
	for preset_name in ["low", "medium", "high", "laptop", "ultra"]:
		var btn = Button.new()
		btn.text = preset_name.to_upper()
		btn.custom_minimum_size = Vector2(95, 30)
		btn.add_theme_font_size_override("font_size", 9)
		_style_button(btn, preset_name == "ultra")
		btn.pressed.connect(func(pn=preset_name):
			Settings.apply_preset(pn)
			_refresh_from_settings()
		)
		preset_btns.add_child(btn)
		preset_buttons[preset_name] = btn

	# Laptop mode info
	var laptop_lab = Label.new()
	laptop_lab.text = "Laptop mode: 30 FPS cap • 720p • no fog/glow • shadows off • reduced brightness\nUltra: 1440p • 8× MSAA • 240 FPS • max fog density"
	laptop_lab.add_theme_font_size_override("font_size", 8)
	laptop_lab.add_theme_color_override("font_color", Color(0.5,0.7,0.9,0.7))
	presets.add_child(laptop_lab)

	# MAX button — push everything to max
	var max_row = HBoxContainer.new()
	max_row.alignment = BoxContainer.ALIGNMENT_CENTER
	max_row.add_theme_constant_override("separation", 6)
	presets.add_child(max_row)
	var max_btn = Button.new()
	max_btn.text = "MAX EVERYTHING"
	max_btn.custom_minimum_size = Vector2(170, 32)
	max_btn.add_theme_font_size_override("font_size", 10)
	_style_button(max_btn, true)
	max_btn.pressed.connect(func():
		Settings.set_s("video","resolution", Vector2i(2560,1440), false, false)
		Settings.set_s("video","window_mode", 2, false, false)
		Settings.set_s("video","vsync", 0, false, false)
		Settings.set_s("video","msaa", 3, false, false)
		Settings.set_s("video","max_fps", 240, false, false)
		Settings.set_s("video","fov", 100, false, false)
		Settings.set_s("video","shadows", 3, false, false)
		Settings.set_s("video","volumetric_fog", true, false, false)
		Settings.set_s("video","fog_enabled", true, false, false)
		Settings.set_s("video","fog_density", 0.012, false, false)
		Settings.set_s("video","glow", true, false, false)
		Settings.set_s("video","brightness", 1.3, false, false)
		Settings.set_s("video","preset", "custom", false, false)
		Settings.apply_video()
		_refresh_from_settings()
	)
	max_row.add_child(max_btn)

	var info = Label.new()
	info.text = "Note: Resolution only affects Windowed mode. Fullscreen uses native."
	info.add_theme_font_size_override("font_size", 8)
	info.add_theme_color_override("font_color", TEXT_DIM)
	inner.add_child(info)

func _build_audio_tab():
	var atab = VBoxContainer.new()
	atab.name = "  AUDIO  "
	atab.add_theme_constant_override("separation", 6)
	tab_container.add_child(atab)

	var inner = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	atab.add_child(inner)

	_section_header(inner, "MIX")
	var mix = _card(inner)

	# Master
	var m_row = _make_row(mix, "MASTER VOLUME")
	var m_slider = HSlider.new()
	m_slider.name = "MasterSlider"
	m_slider.min_value = 0
	m_slider.max_value = 100
	m_slider.step = 1
	m_slider.custom_minimum_size = Vector2(220,0)
	m_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_slider(m_slider)
	m_row.add_child(m_slider)
	var m_lab = Label.new()
	m_lab.name = "MasterLab"
	m_lab.text = "80%"
	m_lab.custom_minimum_size = Vector2(45,0)
	m_lab.add_theme_font_size_override("font_size", 10)
	m_row.add_child(m_lab)
	m_slider.value_changed.connect(func(v):
		m_lab.text = "%d%%" % int(v)
		Settings.set_s("audio","master", int(v))
	)
	var m_test = Button.new()
	m_test.text = "TEST"
	m_test.custom_minimum_size = Vector2(54,26)
	m_test.add_theme_font_size_override("font_size", 8)
	_style_button(m_test)
	m_test.pressed.connect(func(): _play_test("Master"))
	m_row.add_child(m_test)

	# Music
	var mu_row = _make_row(mix, "MUSIC")
	var mu_slider = HSlider.new()
	mu_slider.name = "MusicSlider"
	mu_slider.min_value = 0
	mu_slider.max_value = 100
	mu_slider.step = 1
	mu_slider.custom_minimum_size = Vector2(220,0)
	mu_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_slider(mu_slider)
	mu_row.add_child(mu_slider)
	var mu_lab = Label.new()
	mu_lab.name = "MusicLab"
	mu_lab.text = "75%"
	mu_lab.custom_minimum_size = Vector2(45,0)
	mu_lab.add_theme_font_size_override("font_size", 10)
	mu_row.add_child(mu_lab)
	mu_slider.value_changed.connect(func(v):
		mu_lab.text = "%d%%" % int(v)
		Settings.set_s("audio","music", int(v))
	)

	# SFX
	var s_row = _make_row(mix, "SFX")
	var s_slider = HSlider.new()
	s_slider.name = "SfxSlider"
	s_slider.min_value = 0
	s_slider.max_value = 100
	s_slider.step = 1
	s_slider.custom_minimum_size = Vector2(220,0)
	s_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_slider(s_slider)
	s_row.add_child(s_slider)
	var s_lab = Label.new()
	s_lab.name = "SfxLab"
	s_lab.text = "85%"
	s_lab.custom_minimum_size = Vector2(45,0)
	s_lab.add_theme_font_size_override("font_size", 10)
	s_row.add_child(s_lab)
	s_slider.value_changed.connect(func(v):
		s_lab.text = "%d%%" % int(v)
		Settings.set_s("audio","sfx", int(v))
	)
	var s_test = Button.new()
	s_test.text = "PEW"
	s_test.custom_minimum_size = Vector2(54,26)
	s_test.add_theme_font_size_override("font_size", 8)
	_style_button(s_test)
	s_test.pressed.connect(func(): _play_test("SFX"))
	s_row.add_child(s_test)

	var mute_row = _make_row(mix, "MUTE ALL")
	var mute_check = CheckButton.new()
	mute_check.name = "MuteCheck"
	mute_check.text = "Mute all audio"
	mute_check.add_theme_font_size_override("font_size", 9)
	mute_check.toggled.connect(func(on): Settings.set_s("audio","muted", on))
	mute_row.add_child(mute_check)

	var ainfo = Label.new()
	ainfo.text = "Master controls all. Music/SFX routed to dedicated buses. TEST plays a synthesized tone on the bus."
	ainfo.add_theme_font_size_override("font_size", 8)
	ainfo.add_theme_color_override("font_color", TEXT_DIM)
	inner.add_child(ainfo)

func _build_controls_tab():
	var ctab = VBoxContainer.new()
	ctab.name = "  CONTROLS  "
	ctab.add_theme_constant_override("separation", 4)
	tab_container.add_child(ctab)

	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ctab.add_child(scroll)
	var inner = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)

	_section_header(inner, "AIM")
	var aim = _card(inner)

	# Mouse sens
	var sens_row = _make_row(aim, "MOUSE SENSITIVITY")
	var sens_slider = HSlider.new()
	sens_slider.name = "SensSlider"
	sens_slider.min_value = 0.2
	sens_slider.max_value = 3.0
	sens_slider.step = 0.1
	sens_slider.custom_minimum_size = Vector2(200,0)
	sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_slider(sens_slider)
	sens_row.add_child(sens_slider)
	var sens_lab = Label.new()
	sens_lab.name = "SensLab"
	sens_lab.text = "1.0×"
	sens_lab.custom_minimum_size = Vector2(45,0)
	sens_lab.add_theme_font_size_override("font_size", 10)
	sens_row.add_child(sens_lab)
	sens_slider.value_changed.connect(func(v):
		sens_lab.text = "%.1f×" % v
		Settings.set_s("controls","mouse_sens", v)
	)
	var invert_check = CheckButton.new()
	invert_check.name = "InvertCheck"
	invert_check.text = "Invert Y"
	invert_check.add_theme_font_size_override("font_size", 9)
	invert_check.toggled.connect(func(on): Settings.set_s("controls","invert_y", on))
	sens_row.add_child(invert_check)

	var camera_mode_row = _make_row(aim, "CAMERA MODE")
	var camera_mode_opt = OptionButton.new()
	camera_mode_opt.name = "CameraModeOpt"
	camera_mode_opt.custom_minimum_size = Vector2(220, 0)
	camera_mode_opt.add_item("First Person")
	camera_mode_opt.add_item("Third Person")
	camera_mode_opt.item_selected.connect(func(idx):
		Settings.set_s("controls", "camera_mode", "third_person" if idx == 1 else "first_person")
	)
	camera_mode_row.add_child(camera_mode_opt)

	_section_header(inner, "KEY BINDINGS")
	var binds = _card(inner)

	var binds_label = Label.new()
	binds_label.text = "Click Rebind, then press a key (ESC cancels). Mouse allowed for shoot/aim."
	binds_label.add_theme_font_size_override("font_size", 8)
	binds_label.add_theme_color_override("font_color", TEXT_DIM)
	binds.add_child(binds_label)

	var grid = GridContainer.new()
	grid.name = "BindGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	binds.add_child(grid)

	for action in bindable_actions:
		var a_lab = Label.new()
		a_lab.text = "THIRD PERSON" if action == "toggle_camera" else action.to_upper()
		a_lab.custom_minimum_size = Vector2(140, 26)
		a_lab.add_theme_font_size_override("font_size", 9)
		a_lab.add_theme_color_override("font_color", TEXT_MAIN)
		grid.add_child(a_lab)

		var key_lab = Label.new()
		key_lab.name = "Key_"+action
		key_lab.text = _event_text_for(action)
		key_lab.custom_minimum_size = Vector2(140, 26)
		key_lab.add_theme_font_size_override("font_size", 9)
		key_lab.add_theme_color_override("font_color", ACCENT)
		grid.add_child(key_lab)

		var btn = Button.new()
		btn.text = "REBIND"
		btn.custom_minimum_size = Vector2(84, 26)
		btn.add_theme_font_size_override("font_size", 8)
		_style_button(btn)
		var act = action
		var k_lab = key_lab
		btn.pressed.connect(func(): _start_rebind(act, btn, k_lab))
		grid.add_child(btn)

	var reset_binds = Button.new()
	reset_binds.text = "RESET CONTROLS TO DEFAULTS"
	reset_binds.custom_minimum_size = Vector2(210, 26)
	reset_binds.add_theme_font_size_override("font_size", 8)
	_style_button(reset_binds)
	reset_binds.pressed.connect(_reset_controls)
	binds.add_child(reset_binds)

	var cinfo = Label.new()
	cinfo.text = "Tab/Redeem overlap: TAB opens shrine, ESC pauses. Shooting uses LMB."
	cinfo.add_theme_font_size_override("font_size", 8)
	cinfo.add_theme_color_override("font_color", TEXT_DIM)
	inner.add_child(cinfo)

# --- Helpers ---
func _refresh_from_settings():
	# block signals to avoid spam saves when setting values programmatically
	var v = Settings.settings.get("video", Settings.defaults["video"])
	# Resolution
	var res = v["resolution"]
	if typeof(res) == TYPE_VECTOR2I:
		res = "%d x %d" % [res.x, res.y]
	var res_map = {"1280 x 720":0,"1600 x 900":1,"1920 x 1080":2,"2560 x 1440":3}
	var ro = find_child("ResOpt", true, false)
	if ro:
		ro.set_block_signals(true)
		if res_map.has(res): ro.select(res_map[res])
		ro.set_block_signals(false)
	var wm = find_child("WmOpt", true, false)
	if wm:
		wm.set_block_signals(true)
		wm.select(int(v["window_mode"]))
		wm.set_block_signals(false)
	var vs = find_child("VsyncCheck", true, false)
	if vs:
		vs.set_block_signals(true)
		vs.button_pressed = int(v["vsync"])==1
		vs.set_block_signals(false)
	var ms = find_child("MsaaOpt", true, false)
	if ms:
		ms.set_block_signals(true)
		ms.select(int(v["msaa"]))
		ms.set_block_signals(false)
	var fps = find_child("FpsOpt", true, false)
	if fps:
		var map = {0:0,30:1,60:2,120:3,144:4,240:5}
		fps.set_block_signals(true)
		fps.select(map.get(int(v["max_fps"]),0))
		fps.set_block_signals(false)
	var fov_s = find_child("FovSlider", true, false)
	var fov_l = find_child("FovLab", true, false)
	if fov_s:
		fov_s.set_block_signals(true)
		fov_s.value = int(v["fov"])
		fov_s.set_block_signals(false)
		if fov_l: fov_l.text = "%d°" % int(v["fov"])
	var sh = find_child("ShadowsOpt", true, false)
	if sh:
		sh.set_block_signals(true)
		sh.select(int(v["shadows"]))
		sh.set_block_signals(false)
	var fog = find_child("FogCheck", true, false)
	if fog:
		fog.set_block_signals(true)
		fog.button_pressed = bool(v["volumetric_fog"])
		fog.set_block_signals(false)
	var glow = find_child("GlowCheck", true, false)
	if glow:
		glow.set_block_signals(true)
		glow.button_pressed = bool(v["glow"])
		glow.set_block_signals(false)
	# Distance fog visibility + density
	var dfog = find_child("DistFogCheck", true, false)
	if dfog:
		dfog.set_block_signals(true)
		dfog.button_pressed = bool(v.get("fog_enabled", true))
		dfog.set_block_signals(false)
	var fden = find_child("FogDensitySlider", true, false)
	var fden_lab = find_child("FogDensityLab", true, false)
	if fden:
		fden.set_block_signals(true)
		fden.value = float(v.get("fog_density", 0.003))
		fden.set_block_signals(false)
		if fden_lab: fden_lab.text = "%.3f" % float(v.get("fog_density", 0.003))
	_fog_density_enabled(bool(v.get("fog_enabled", true)))
	var bright = find_child("BrightSlider", true, false)
	var bright_l = find_child("BrightLab", true, false)
	if bright:
		bright.set_block_signals(true)
		bright.value = float(v["brightness"])
		bright.set_block_signals(false)
		if bright_l: bright_l.text = "%.2f" % float(v["brightness"])
	# Audio
	var a = Settings.settings.get("audio", Settings.defaults["audio"])
	var ms_l = find_child("MasterSlider", true, false)
	var ms_lab = find_child("MasterLab", true, false)
	if ms_l:
		ms_l.set_block_signals(true)
		ms_l.value = int(a["master"])
		ms_l.set_block_signals(false)
		if ms_lab: ms_lab.text = "%d%%"%int(a["master"])
	var mu_l = find_child("MusicSlider", true, false)
	var mu_lab = find_child("MusicLab", true, false)
	if mu_l:
		mu_l.set_block_signals(true)
		mu_l.value = int(a["music"])
		mu_l.set_block_signals(false)
		if mu_lab: mu_lab.text = "%d%%"%int(a["music"])
	var sx_l = find_child("SfxSlider", true, false)
	var sx_lab = find_child("SfxLab", true, false)
	if sx_l:
		sx_l.set_block_signals(true)
		sx_l.value = int(a["sfx"])
		sx_l.set_block_signals(false)
		if sx_lab: sx_lab.text = "%d%%"%int(a["sfx"])
	var mute = find_child("MuteCheck", true, false)
	if mute:
		mute.set_block_signals(true)
		mute.button_pressed = bool(a["muted"])
		mute.set_block_signals(false)
	# Controls
	var c = Settings.settings.get("controls", Settings.defaults["controls"])
	var sens = find_child("SensSlider", true, false)
	var sens_lab = find_child("SensLab", true, false)
	if sens:
		sens.set_block_signals(true)
		sens.value = float(c["mouse_sens"])
		sens.set_block_signals(false)
		if sens_lab: sens_lab.text = "%.1f×" % float(c["mouse_sens"])
	var inv = find_child("InvertCheck", true, false)
	if inv:
		inv.set_block_signals(true)
		inv.button_pressed = bool(c["invert_y"])
		inv.set_block_signals(false)
	var camera_mode_opt = find_child("CameraModeOpt", true, false)
	if camera_mode_opt:
		camera_mode_opt.set_block_signals(true)
		camera_mode_opt.select(1 if str(c.get("camera_mode", "first_person")) == "third_person" else 0)
		camera_mode_opt.set_block_signals(false)
	# rebind labels
	for act in bindable_actions:
		var kl = find_child("Key_"+act, true, false)
		if kl: kl.text = _event_text_for(act)
	# preset highlight
	_refresh_preset_buttons()

func _fog_density_enabled(on: bool):
	var sl = find_child("FogDensitySlider", true, false)
	var lab = find_child("FogDensityLab", true, false)
	var a := 1.0 if on else 0.35
	if sl:
		sl.editable = on
		sl.modulate = Color(1, 1, 1, a)
	if lab:
		lab.modulate = Color(1, 1, 1, a)

func _refresh_preset_buttons():
	var active = str(Settings.get_s("video", "preset"))
	for pn in preset_buttons.keys():
		_style_button(preset_buttons[pn], pn == "ultra", pn == active)

func _event_text_for(action: String) -> String:
	var evs = InputMap.action_get_events(action)
	if evs.is_empty(): return "—"
	var e = evs[0]
	if e is InputEventKey:
		var k = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		return OS.get_keycode_string(k)
	elif e is InputEventMouseButton:
		return "Mouse %d" % e.button_index
	return e.as_text().split("(")[0].strip_edges()

func _start_rebind(action: String, btn: Button, label: Label):
	if is_rebinding: return
	is_rebinding = true
	rebind_action = action
	rebind_button = btn
	btn.text = "PRESS KEY..."
	btn.disabled = true
	label.text = "…"
	set_process_unhandled_input(true)
	# timeout after 5s
	get_tree().create_timer(5.0).timeout.connect(func():
		if is_rebinding and rebind_action==action:
			_cancel_rebind()
	)

func _cancel_rebind():
	is_rebinding = false
	rebind_action = ""
	if rebind_button:
		rebind_button.text = "REBIND"
		rebind_button.disabled = false
		rebind_button = null
	set_process_unhandled_input(false)
	_refresh_from_settings()

func _unhandled_input(event):
	if not is_rebinding: return
	if event is InputEventKey and event.pressed and not event.echo:
		# ignore modifier-only?
		if event.keycode == KEY_ESCAPE:
			_cancel_rebind()
			get_viewport().set_input_as_handled()
			return
		# apply
		InputMap.action_erase_events(rebind_action)
		var new_ev = InputEventKey.new()
		new_ev.keycode = event.keycode
		new_ev.physical_keycode = event.physical_keycode
		new_ev.ctrl_pressed = event.ctrl_pressed
		new_ev.shift_pressed = event.shift_pressed
		new_ev.alt_pressed = event.alt_pressed
		InputMap.action_add_event(rebind_action, new_ev)
		# persist to settings
		if not Settings.settings["controls"].has("bindings"):
			Settings.settings["controls"]["bindings"] = {}
		Settings.settings["controls"]["bindings"][rebind_action] = {"keycode": event.keycode, "phys": event.physical_keycode}
		Settings.save_settings()
		is_rebinding = false
		if rebind_button:
			rebind_button.text = "REBIND"
			rebind_button.disabled = false
			rebind_button = null
		set_process_unhandled_input(false)
		_refresh_from_settings()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		# allow mouse rebind for shoot/aim only? Simplify allow for any but show
		if rebind_action in ["shoot","aim"]:
			InputMap.action_erase_events(rebind_action)
			var ne = InputEventMouseButton.new()
			ne.button_index = event.button_index
			InputMap.action_add_event(rebind_action, ne)
			Settings.save_settings()
			is_rebinding = false
			if rebind_button:
				rebind_button.text = "REBIND"
				rebind_button.disabled = false
				rebind_button = null
			set_process_unhandled_input(false)
			_refresh_from_settings()
			get_viewport().set_input_as_handled()

func _reset_controls():
	InputMap.load_from_project_settings()
	if Settings.settings["controls"].has("bindings"):
		Settings.settings["controls"].erase("bindings")
	Settings.reset_section("controls")
	_refresh_from_settings()

func _reset_all():
	Settings.reset_section("video")
	Settings.reset_section("audio")
	Settings.reset_section("controls")
	Settings.apply_all()
	_refresh_from_settings()
	# also reset InputMap
	InputMap.load_from_project_settings()

func _play_test(bus: String):
	# simple click via AudioStreamPlayer
	var p = AudioStreamPlayer.new()
	p.bus = bus if bus != "Master" else "Master"
	var gen = AudioStreamWAV.new()
	# Can't synthesize easily; use click via beep with SceneTree
	# Instead just flash volume to show working: we already applied.
	# Play a dummy tone using System beep? Just create a short pop via AudioServer?
	# We'll just create a tone with AudioStreamGenerator if available, else no-op
	# For now, play a placeholder: use OS alert?
	# Quick: generate 0.1s 440hz in WAV
	var hz = 880 if bus=="SFX" else 440
	var sr = 22050
	var len = int(sr*0.12)
	var data = PackedByteArray()
	data.resize(len*2)
	for i in len:
		var t = float(i)/sr
		var s = int(sin(TAU*hz*t)*3000) + int(randf_range(-200,200))
		data[i*2] = s & 0xFF
		data[i*2+1] = (s>>8) & 0xFF
	gen.data = data
	gen.format = AudioStreamWAV.FORMAT_16_BITS
	gen.mix_rate = sr
	gen.stereo = false
	p.stream = gen
	add_child(p)
	p.play()
	var tw := p.create_tween()
	tw.tween_interval(0.3)
	tw.tween_callback(p.queue_free)

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		if is_rebinding:
			_cancel_rebind()
			get_viewport().set_input_as_handled()
