extends Control

# MAIN MENU — Entry. Single Player -> game.tscn, Multiplayer placeholder, Settings, Patch Notes, Quit

const FX = preload("res://scripts/fx.gd")
const Soundtrack = preload("res://scripts/soundtrack.gd")
const LoadingScreen = preload("res://scripts/loading_screen.gd")

var settings_panel: Panel = null
var changelog_panel: Panel = null
var bg_tween: Tween

func _ready():
	Settings.apply_all()
	_build()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	_start_bg_anim()
	Soundtrack.play(self, Soundtrack.MENU_TRACK, -6.0, 1.2)

func _build():
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg = TextureRect.new()
	bg.name = "BG"
	if ResourceLoader.exists("res://assets/banner.jpg"):
		bg.texture = load("res://assets/banner.jpg")
	else:
		bg.texture = null
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var dim = ColorRect.new()
	dim.name = "BGDim"
	dim.color = Color(0.02, 0.02, 0.035, 0.58)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var grad = ColorRect.new()
	grad.name = "BGGradient"
	grad.color = Color(0.08, 0.12, 0.25, 0.32)
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)

	var center = CenterContainer.new()
	center.name = "CenterContainer"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var vbox = VBoxContainer.new()
	vbox.name = "VBox"
	vbox.custom_minimum_size = Vector2(460, 0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	center.add_child(vbox)

	var logo = Label.new()
	logo.name = "Logo"
	logo.text = "TRIBESLIDE"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 52)
	logo.add_theme_color_override("font_color", Color(0.95,0.98,1))
	logo.add_theme_color_override("font_shadow_color", Color(0,1,0.7,0.45))
	logo.add_theme_constant_override("shadow_offset_x", 2)
	logo.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(logo)
	var GV = load("res://scripts/game_version.gd")
	var sub = Label.new()
	sub.name = "VersionLabel"
	sub.text = "AETHER FRONTIER  •  TRIBES-LIKE SKI + JET  •  v%s" % GV.current()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", Color(0.55,0.7,0.9,0.85))
	vbox.add_child(sub)
	var line = ColorRect.new()
	line.custom_minimum_size = Vector2(460, 1)
	line.color = Color(0.4,1,0.7,0.25)
	vbox.add_child(line)

	var btn_single = _make_btn("SINGLE PLAYER  →", Color(0.4,1,0.7))
	btn_single.name = "BtnSingle"
	btn_single.pressed.connect(_on_single)
	vbox.add_child(btn_single)

	var btn_multi = _make_btn("MULTIPLAYER", Color(0.55,0.65,0.85))
	btn_multi.name = "BtnMulti"
	btn_multi.add_theme_color_override("font_color", Color(0.7,0.75,0.85,0.9))
	btn_multi.pressed.connect(_on_multi)
	vbox.add_child(btn_multi)
	var multi_hint = Label.new()
	multi_hint.name = "MultiHint"
	multi_hint.text = "Online frontier — coming soon. Frontier is lonely for now."
	multi_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	multi_hint.add_theme_font_size_override("font_size", 7)
	multi_hint.add_theme_color_override("font_color", Color(0.6,0.65,0.75,0.5))
	vbox.add_child(multi_hint)

	var btn_settings = _make_btn("SETTINGS", Color(0.7,0.8,1))
	btn_settings.name = "BtnSettings"
	btn_settings.pressed.connect(_open_settings)
	vbox.add_child(btn_settings)

	var btn_notes = _make_btn("PATCH NOTES", Color(0.95,0.78,0.35))
	btn_notes.name = "BtnChangelog"
	btn_notes.pressed.connect(_open_changelog)
	vbox.add_child(btn_notes)

	var btn_quit = _make_btn("QUIT", Color(0.9,0.5,0.55))
	btn_quit.name = "BtnQuit"
	btn_quit.pressed.connect(func(): get_tree().quit())
	vbox.add_child(btn_quit)

	var footer = Label.new()
	footer.name = "Footer"
	footer.text = "E:\\GODOT\\Tribeslide  •  Godot 4.8 dev4  •  [WASD] ski with SHIFT, jet with SPACE"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 7)
	footer.add_theme_color_override("font_color", Color(0.5,0.55,0.65,0.5))
	vbox.add_child(footer)

	var hint = Label.new()
	hint.name = "Hint"
	hint.text = "[TAB] in-game redeem • [ESC] pause • Settings autosave to user://settings.cfg"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 7)
	hint.add_theme_color_override("font_color", Color(0.65,0.70,0.80,0.4))
	vbox.add_child(hint)

	settings_panel = preload("res://scripts/settings_panel.gd").new()
	settings_panel.name = "SettingsPanel"
	settings_panel.visible = false
	settings_panel.size = Vector2(780, 560)
	add_child(settings_panel)
	settings_panel.closed.connect(_close_settings)

	changelog_panel = preload("res://scripts/changelog_panel.gd").new()
	changelog_panel.name = "ChangelogPanel"
	changelog_panel.visible = false
	changelog_panel.size = Vector2(780, 560)
	add_child(changelog_panel)
	changelog_panel.closed.connect(_close_changelog)

	var toast = Label.new()
	toast.name = "Toast"
	toast.text = ""
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.position = Vector2(0, 0)
	toast.size = Vector2(1280, 24)
	toast.add_theme_font_size_override("font_size", 12)
	toast.add_theme_color_override("font_color", Color(1,0.9,0.3))
	toast.add_theme_color_override("font_shadow_color", Color(0,0,0,0.9))
	toast.visible = false
	add_child(toast)

func _make_btn(txt: String, col: Color) -> Button:
	var b = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(460, 46)
	b.add_theme_font_size_override("font_size", 13)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.08,0.09,0.14,0.95)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = col * Color(1,1,1,0.55)
	b.add_theme_stylebox_override("normal", sb)
	var sbh = sb.duplicate()
	sbh.bg_color = col * Color(1,1,1,0.12) + Color(0.08,0.09,0.14,0.85)
	sbh.border_color = col
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_color_override("font_color", Color(1,1,1,0.95))
	b.add_theme_color_override("font_hover_color", col)
	b.mouse_entered.connect(func(): FX.play_sfx(self, "ui_hover", randf_range(0.96, 1.06), -12.0))
	b.pressed.connect(func(): FX.play_sfx(self, "ui_click", 1.0, -7.0))
	return b

func _start_bg_anim():
	var bg = get_node_or_null("BG")
	if not bg: return
	if bg is TextureRect:
		bg_tween = create_tween().set_loops()
		bg_tween.tween_property(bg, "modulate", Color(1, 1, 1, 1), 3.0)
		bg_tween.tween_property(bg, "modulate", Color(0.88, 0.90, 0.95, 1), 3.0)
	else:
		bg_tween = create_tween().set_loops()
		bg_tween.tween_property(bg, "color", Color(0.04,0.05,0.08), 3.0)
		bg_tween.tween_property(bg, "color", Color(0.02,0.02,0.035), 3.0)

func _on_single():
	var target = "res://scenes/game.tscn"
	if not ResourceLoader.exists(target):
		target = "res://scenes/main.tscn"
	var btn_single := find_child("BtnSingle", true, false) as Button
	if btn_single:
		btn_single.disabled = true
	print("[MainMenu] Single Player -> ", target)
	LoadingScreen.transition_to(get_tree(), target, "DEPLOYING TO AETHER FRONTIER")

func _on_multi():
	_show_toast("MULTIPLAYER — Frontier sync not yet linked. Coming soon.", Color(1,0.85,0.35))
	var toast = get_node_or_null("Toast")
	if toast:
		var tw = create_tween()
		tw.tween_property(toast, "modulate:a", 1, 0.05)
		tw.tween_property(toast, "modulate:a", 1, 1.2)
		tw.tween_property(toast, "modulate:a", 0, 0.4)

func _set_overlay_dim(active: bool):
	var dim = get_node_or_null("BGDim")
	var bg = get_node_or_null("BG")
	if active:
		if dim: dim.color = Color(0.01, 0.01, 0.02, 0.75)
		if bg:
			if bg is TextureRect:
				bg.modulate = Color(0.6, 0.6, 0.65, 1)
			else:
				bg.color = Color(0.01,0.01,0.02)
	else:
		if dim: dim.color = Color(0.02, 0.02, 0.035, 0.58)
		if bg:
			if bg is TextureRect:
				bg.modulate = Color(1,1,1,1)
			else:
				bg.color = Color(0.02,0.02,0.035)

func _any_overlay_open() -> bool:
	return (settings_panel and settings_panel.visible) or (changelog_panel and changelog_panel.visible)

func _open_settings():
	if changelog_panel:
		changelog_panel.visible = false
	if settings_panel:
		settings_panel.visible = true
		_center_overlays()
		_set_overlay_dim(true)

func _close_settings():
	if settings_panel:
		settings_panel.visible = false
	if not _any_overlay_open():
		_set_overlay_dim(false)
	Settings.apply_all()

func _open_changelog():
	if settings_panel:
		settings_panel.visible = false
	if changelog_panel:
		if changelog_panel.has_method("refresh"):
			changelog_panel.refresh()
		changelog_panel.visible = true
		_center_overlays()
		_set_overlay_dim(true)

func _close_changelog():
	if changelog_panel:
		changelog_panel.visible = false
	if not _any_overlay_open():
		_set_overlay_dim(false)

func _show_toast(txt: String, col: Color):
	var toast = get_node_or_null("Toast")
	if not toast: return
	toast.text = txt
	toast.add_theme_color_override("font_color", col)
	toast.visible = true
	toast.modulate.a = 1
	var tw = create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(toast, "modulate:a", 0, 0.5)
	tw.tween_callback(func(): toast.visible = false)

func _center_overlays():
	var vp = get_viewport_rect().size
	if settings_panel:
		settings_panel.position = (vp - settings_panel.size) * 0.5
	if changelog_panel:
		changelog_panel.position = (vp - changelog_panel.size) * 0.5
	var toast = get_node_or_null("Toast")
	if toast:
		toast.position = Vector2(0, vp.y*0.5 + 260)
		toast.size = Vector2(vp.x, 24)

func _process(_delta):
	_center_overlays()

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		if changelog_panel and changelog_panel.visible:
			_close_changelog()
			get_viewport().set_input_as_handled()
		elif settings_panel and settings_panel.visible:
			_close_settings()
			get_viewport().set_input_as_handled()
