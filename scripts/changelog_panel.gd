extends Panel

# CHANGELOG / PATCH NOTES overlay — Main Menu. Loads docs/CHANGELOG.md via game_version.gd.

signal closed

var _title: Label
var _body: RichTextLabel

func _ready():
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.11, 0.98)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.35, 0.85, 0.65, 0.55)
	add_theme_stylebox_override("panel", sb)
	if size == Vector2.ZERO:
		size = Vector2(780, 560)
	_build()
	z_index = 100
	refresh()


func _build():
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 14
	root.offset_top = 12
	root.offset_right = -14
	root.offset_bottom = -12
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	_title = Label.new()
	_title.name = "Title"
	_title.text = "PATCH NOTES"
	_title.add_theme_font_size_override("font_size", 16)
	_title.add_theme_color_override("font_color", Color(0.4, 1, 0.7))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close := Button.new()
	close.name = "BtnClose"
	close.text = "✕ CLOSE  [ESC]"
	close.custom_minimum_size = Vector2(120, 28)
	close.add_theme_font_size_override("font_size", 10)
	close.pressed.connect(func(): emit_signal("closed"))
	header.add_child(close)

	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	_body = RichTextLabel.new()
	_body.name = "Body"
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.selection_enabled = true
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.custom_minimum_size = Vector2(720, 0)
	_body.add_theme_font_size_override("normal_font_size", 12)
	_body.add_theme_color_override("default_color", Color(0.85, 0.90, 0.95, 0.95))
	scroll.add_child(_body)

	var foot := Label.new()
	foot.name = "Footer"
	foot.text = "Source: docs/CHANGELOG.md  •  Keep a Changelog  •  version = project.godot config/version"
	foot.add_theme_font_size_override("font_size", 8)
	foot.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72, 0.7))
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(foot)


func refresh():
	var GV = load("res://scripts/game_version.gd")
	var ver := str(GV.current())
	_title.text = "PATCH NOTES  •  v%s" % ver
	_body.text = GV.player_bbcode()
