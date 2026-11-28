extends CanvasLayer

# PAUSE MENU — ESC to pause, handles Resume / Settings / Quit to Menu
# Pauses tree but keeps this layer processing (process_mode = ALWAYS)

const FX = preload("res://scripts/fx.gd")
const Soundtrack = preload("res://scripts/soundtrack.gd")

var pause_panel: Panel = null
var settings_panel: Panel = null
var is_paused := false
var is_redeem_open_cache := false

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Build hidden pause panel
	_build()
	visible = false # CanvasLayer itself visibility controlled via pause_panel
	# Ensure we can receive input even when paused (both phases)
	set_process_input(true)
	set_process_unhandled_input(true)

func _build():
	#Dim bg
	var dim = ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0,0,0,0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.visible = false
	add_child(dim)

	pause_panel = Panel.new()
	pause_panel.name = "PausePanel"
	pause_panel.size = Vector2(460, 380)
	pause_panel.visible = false
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06,0.07,0.11,0.96)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.4,1,0.7,0.5)
	pause_panel.add_theme_stylebox_override("panel", sb)
	add_child(pause_panel)

	var v = VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_top = 16
	v.offset_right = -16
	v.offset_bottom = -16
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_panel.add_child(v)

	var title = Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1,1,1,0.95))
	v.add_child(title)
	var sub = Label.new()
	sub.text = "Frontier frozen — take a breath"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 9)
	sub.add_theme_color_override("font_color", Color(0.6,0.7,0.9,0.7))
	v.add_child(sub)
	var sep = HSeparator.new()
	v.add_child(sep)

	var btn_resume = _make_btn("RESUME  [ESC]", Color(0.4,1,0.7))
	btn_resume.pressed.connect(_resume)
	v.add_child(btn_resume)

	var btn_settings = _make_btn("SETTINGS", Color(0.7,0.8,1))
	btn_settings.pressed.connect(_open_settings)
	v.add_child(btn_settings)

	var btn_menu = _make_btn("QUIT TO MENU", Color(0.9,0.6,0.5))
	btn_menu.pressed.connect(_quit_to_menu)
	v.add_child(btn_menu)

	var hint = Label.new()
	hint.text = "Progress autosaves. Cores persist."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 7)
	hint.add_theme_color_override("font_color", Color(0.6,0.65,0.75,0.5))
	v.add_child(hint)

	# Settings panel overlay (hidden)
	settings_panel = preload("res://scripts/settings_panel.gd").new()
	settings_panel.name = "SettingsPanel"
	settings_panel.visible = false
	settings_panel.size = Vector2(780, 560)
	add_child(settings_panel)
	settings_panel.closed.connect(_close_settings)

	_center()

func _make_btn(txt: String, col: Color) -> Button:
	var b = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(420, 44)
	b.add_theme_font_size_override("font_size", 12)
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
	b.mouse_entered.connect(func(): FX.play_sfx(self, "ui_hover", randf_range(0.96, 1.06), -12.0))
	b.pressed.connect(func(): FX.play_sfx(self, "ui_click", 1.0, -7.0))
	return b

func _center():
	var vp = get_viewport().get_visible_rect().size
	if pause_panel:
		pause_panel.position = (vp - pause_panel.size) * 0.5 + Vector2(0, -20)
	if settings_panel:
		settings_panel.position = (vp - settings_panel.size) * 0.5

func _process(_d):
	_center()
	# Keep dim sized
	var dim = get_node_or_null("Dim")
	if dim:
		dim.size = get_viewport().get_visible_rect().size

func _input(event):
	# Priority 1: Settings overlay open — ESC closes it before anything else
	if settings_panel and settings_panel.visible:
		if event.is_action_pressed("ui_cancel"):
			if settings_panel.is_rebinding:
				return
			_close_settings()
			get_viewport().set_input_as_handled()
		return
	# Let _unhandled_input handle pause toggle (so Player._input redeem-close wins)

func _unhandled_input(event):
	# Pause toggle must be _unhandled_ so Player's redeem-close (which marks handled)
	# wins when redeem is open. Prevents double close+pause on same ESC.
	if get_viewport().is_input_handled():
		return
	_handle_pause(event)

func _handle_pause(event):
	# Don't toggle pause if still in settings (handled above)
	if settings_panel and settings_panel.visible:
		return
	# Check for redeem menu open via UI — if redeem open, let player/ui handle ESC, don't pause
	var ui = get_tree().current_scene.find_child("UI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("is_redeem_open") and ui.is_redeem_open():
		return
	# Dead? don't pause
	var player = get_tree().get_first_node_in_group("player")
	if player and player.is_dead:
		return
	if event.is_action_pressed("ui_cancel"):
		# ui_cancel is ESC
		if is_paused:
			_resume()
		else:
			_pause()
		get_viewport().set_input_as_handled()

func _pause():
	if is_paused: return
	# don't pause if settings visible (should be closed)
	if settings_panel and settings_panel.visible:
		return
	is_paused = true
	get_tree().paused = true
	visible = true  # show CanvasLayer so children render
	pause_panel.visible = true
	get_node("Dim").visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Soundtrack.set_ducked(get_tree(), true)
	print("[Pause] paused")

func _resume():
	if not is_paused: return
	# if settings open, close it first
	if settings_panel and settings_panel.visible:
		_close_settings()
		return
	is_paused = false
	get_tree().paused = false
	visible = false  # hide CanvasLayer when not paused
	pause_panel.visible = false
	get_node("Dim").visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	Soundtrack.set_ducked(get_tree(), false)
	print("[Pause] resumed")

func _open_settings():
	# hide pause panel, show settings
	pause_panel.visible = false
	settings_panel.visible = true
	# keep paused
	get_tree().paused = true
	visible = true  # ensure layer stays visible
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _close_settings():
	settings_panel.visible = false
	if is_paused:
		pause_panel.visible = true
		visible = true
	else:
		# if we opened settings from pause, stay paused
		pass
	Settings.apply_all()
	# keep mouse visible if still paused
	if is_paused:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _quit_to_menu():
	# Unpause, clean up, go to menu
	get_tree().paused = false
	is_paused = false
	visible = false
	pause_panel.visible = false
	get_node("Dim").visible = false
	if settings_panel:
		settings_panel.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	# Change scene to main menu
	var target = "res://scenes/main_menu.tscn"
	if not ResourceLoader.exists(target):
		target = "res://scenes/main.tscn"
	get_tree().change_scene_to_file(target)
