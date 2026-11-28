extends CanvasLayer

# HUD + Redeem Menu — totally code-built so no tscn dependency pain

const FX = preload("res://scripts/fx.gd")
const HEAT_MAX := 6.0

var health_bar: ProgressBar
var armor_bar: ProgressBar
var armor_label: Label
var armor_accent := Color(0.32, 0.86, 1.0)
var overdrive_pill: Label
var energy_bar: ProgressBar
var cores_label: Label
var speed_label: Label
var crosshair: Control
var ammo_label: Label
var ammo_panel: Panel
var redeem_panel: Panel
var msg_label: Label
var is_open := false
var player: Node3D

# Ammo tracking for HUD sync (infinite laser pistol)
var ammo_current := 9999
var ammo_max := 9999

# 0.6.0–0.9.0 visual overhaul — screen vignette, speed lines, momentum & style HUD
var vignette: TextureRect
var vignette_red := 0.0     # 0..1, decays; driven by hit_flash + low-HP pulse
var speed_lines: Control
var speed_bar: ProgressBar
var move_state_label: Label
var style_box: VBoxContainer
var style_label: Label
var style_sub_label: Label
var compass: Control
var boss_panel: Panel
var boss_name_label: Label
var boss_hp_bar: ProgressBar
var boss_shield_bar: ProgressBar
var ammo_style: StyleBoxFlat
var weapon_title_label: Label
var weapon_sub_label: Label
var weapon_slot_labels: Array[Label] = []
var active_weapon_accent := Color(0.2, 0.9, 1.0)
var heat_bar: ProgressBar
var heat_state_label: Label
var ui_time := 0.0
var last_cores := 0

func _ready():
	player = get_tree().get_first_node_in_group("player")
	if not player:
		await get_tree().process_frame
		player = get_parent().find_child("Player", true, false)
	if player:
		player.hud = self
	GameState.cores_changed.connect(func(v): update_cores())
	GameState.message.connect(show_msg)
	_build_hud()
	update_health(player.health if player else 100, GameState.get_max_health())
	update_cores()
	update_energy(100)
	update_ammo(9999, 9999)
	if player and player.has_method("get_weapon_info"):
		update_weapon(player.get_weapon_info(), player.weapon_index)

func _build_hud():
	# Vignette — bottom-most full-screen overlay: soft framing + red hurt pulse
	vignette = TextureRect.new()
	var vgrad := Gradient.new()
	vgrad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	vgrad.colors = PackedColorArray([Color(0,0,0,0), Color(0,0,0,0), Color(0,0,0,0.6)])
	var vtex := GradientTexture2D.new()
	vtex.gradient = vgrad
	vtex.fill = GradientTexture2D.FILL_RADIAL
	vtex.fill_from = Vector2(0.5, 0.5)
	vtex.fill_to = Vector2(1.0, 0.5)
	vtex.width = 256
	vtex.height = 256
	vignette.texture = vtex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.modulate = Color(0.05, 0.08, 0.16, 0.75)
	add_child(vignette)

	# Speed lines — radial perimeter streaks at high ski/jet velocity (0.9.0)
	speed_lines = Control.new()
	speed_lines.name = "SpeedLines"
	speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_lines.set_script(preload("res://scripts/speed_lines_draw.gd"))
	add_child(speed_lines)

	# Tactical Frontier Compass — top-center radar tape (0.12.0)
	compass = Control.new()
	compass.name = "Compass"
	compass.size = Vector2(460, 34)
	compass.position = Vector2(410, 14)
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.set_script(preload("res://scripts/compass_draw.gd"))
	add_child(compass)

	# Sector Boss Health & Shield Bar — appears below compass when an Overlord is active (0.12.0)
	boss_panel = Panel.new()
	boss_panel.name = "BossPanel"
	boss_panel.visible = false
	boss_panel.size = Vector2(440, 56)
	boss_panel.position = Vector2(420, 54)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bps := StyleBoxFlat.new()
	bps.bg_color = Color(0.08, 0.03, 0.05, 0.84)
	bps.corner_radius_top_left = 6
	bps.corner_radius_top_right = 6
	bps.corner_radius_bottom_left = 6
	bps.corner_radius_bottom_right = 6
	bps.border_width_left = 2
	bps.border_width_right = 2
	bps.border_width_top = 1
	bps.border_width_bottom = 2
	bps.border_color = Color(1.0, 0.35, 0.18, 0.9)
	boss_panel.add_theme_stylebox_override("panel", bps)
	add_child(boss_panel)
	var bv := VBoxContainer.new()
	bv.position = Vector2(10, 5)
	bv.size = Vector2(420, 46)
	bv.add_theme_constant_override("separation", 3)
	boss_panel.add_child(bv)
	boss_name_label = Label.new()
	boss_name_label.text = "★ AETHER OVERLORD"
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_font_size_override("font_size", 11)
	boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	bv.add_child(boss_name_label)
	boss_shield_bar = ProgressBar.new()
	boss_shield_bar.custom_minimum_size = Vector2(420, 6)
	boss_shield_bar.max_value = 110.0
	boss_shield_bar.value = 110.0
	boss_shield_bar.show_percentage = false
	var bsf := StyleBoxFlat.new()
	bsf.bg_color = Color(0.35, 0.85, 1.0)
	boss_shield_bar.add_theme_stylebox_override("fill", bsf)
	bv.add_child(boss_shield_bar)
	boss_hp_bar = ProgressBar.new()
	boss_hp_bar.custom_minimum_size = Vector2(420, 12)
	boss_hp_bar.max_value = 340.0
	boss_hp_bar.value = 340.0
	boss_hp_bar.show_percentage = false
	var bhf := StyleBoxFlat.new()
	bhf.bg_color = Color(1.0, 0.24, 0.18)
	boss_hp_bar.add_theme_stylebox_override("fill", bhf)
	bv.add_child(boss_hp_bar)

	# Armor + Health + Energy top left — dark card, cyan accent spine, big readouts
	var top_left = VBoxContainer.new()
	top_left.position = Vector2(18,18)
	top_left.size = Vector2(304, 184)
	top_left.add_theme_constant_override("separation", 6)
	add_child(top_left)

	var card = Panel.new()
	card.custom_minimum_size = Vector2(304, 152)
	var cds = StyleBoxFlat.new()
	cds.bg_color = Color(0.04, 0.06, 0.10, 0.72)
	cds.corner_radius_top_left = 8
	cds.corner_radius_top_right = 8
	cds.corner_radius_bottom_left = 8
	cds.corner_radius_bottom_right = 8
	cds.border_width_left = 3
	cds.border_width_top = 1
	cds.border_width_right = 1
	cds.border_width_bottom = 1
	cds.border_color = Color(0.1, 0.7, 0.95, 0.75)
	cds.content_margin_left = 10
	cds.content_margin_right = 10
	cds.content_margin_top = 8
	cds.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", cds)
	top_left.add_child(card)

	var pad = VBoxContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("separation", 3)
	card.add_child(pad)

	var title = Label.new()
	title.text = "◆ TRIBESLIDE // AETHER FRONTIER"
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.55, 0.75, 1, 0.9))
	title.add_theme_color_override("font_shadow_color", Color(0,0,0,0.8))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 1)
	pad.add_child(title)

	armor_label = Label.new()
	armor_label.name = "ArmorLabel"
	armor_label.text = "ARMOR 60 / 60  •  AEGIS MK-I"
	armor_label.add_theme_font_size_override("font_size", 11)
	armor_label.add_theme_color_override("font_color", Color(0.42, 0.92, 1.0, 0.95))
	armor_label.add_theme_color_override("font_shadow_color", Color(0,0,0,0.85))
	armor_label.add_theme_constant_override("shadow_offset_x", 1)
	armor_label.add_theme_constant_override("shadow_offset_y", 1)
	pad.add_child(armor_label)

	armor_bar = ProgressBar.new()
	armor_bar.name = "ArmorBar"
	armor_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	armor_bar.custom_minimum_size = Vector2(276, 12)
	armor_bar.max_value = 60
	armor_bar.value = 60
	armor_bar.show_percentage = false
	var abs_bg = StyleBoxFlat.new()
	abs_bg.bg_color = Color(0.02, 0.03, 0.06, 0.9)
	abs_bg.corner_radius_top_left = 4
	abs_bg.corner_radius_top_right = 4
	abs_bg.corner_radius_bottom_left = 4
	abs_bg.corner_radius_bottom_right = 4
	abs_bg.border_width_left = 1
	abs_bg.border_width_right = 1
	abs_bg.border_width_top = 1
	abs_bg.border_width_bottom = 1
	abs_bg.border_color = Color(0.2, 0.42, 0.58, 0.85)
	armor_bar.add_theme_stylebox_override("background", abs_bg)
	var abs_fill = StyleBoxFlat.new()
	abs_fill.bg_color = Color(0.32, 0.86, 1.0)
	abs_fill.corner_radius_top_left = 4
	abs_fill.corner_radius_top_right = 4
	abs_fill.corner_radius_bottom_left = 4
	abs_fill.corner_radius_bottom_right = 4
	armor_bar.add_theme_stylebox_override("fill", abs_fill)
	pad.add_child(armor_bar)

	var h_label = Label.new()
	h_label.name = "HLabel"
	h_label.text = "HP 100 / 100"
	h_label.add_theme_font_size_override("font_size", 17)
	h_label.add_theme_color_override("font_color", Color(1,1,1,0.95))
	h_label.add_theme_color_override("font_shadow_color", Color(0,0,0,0.8))
	h_label.add_theme_constant_override("shadow_offset_x", 1)
	h_label.add_theme_constant_override("shadow_offset_y", 1)
	pad.add_child(h_label)

	health_bar = ProgressBar.new()
	health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_bar.custom_minimum_size = Vector2(270, 16)
	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false
	var hs = StyleBoxFlat.new()
	hs.bg_color = Color(0.02,0.03,0.05,0.9)
	hs.corner_radius_top_left = 4
	hs.corner_radius_top_right = 4
	hs.corner_radius_bottom_left = 4
	hs.corner_radius_bottom_right = 4
	hs.border_width_left = 1
	hs.border_width_right = 1
	hs.border_width_top = 1
	hs.border_width_bottom = 1
	hs.border_color = Color(0.2,0.25,0.35,0.8)
	health_bar.add_theme_stylebox_override("background", hs)
	var hf = StyleBoxFlat.new()
	hf.bg_color = Color(1,0.25,0.35)
	hf.corner_radius_top_left = 4
	hf.corner_radius_top_right = 4
	hf.corner_radius_bottom_left = 4
	hf.corner_radius_bottom_right = 4
	health_bar.add_theme_stylebox_override("fill", hf)
	pad.add_child(health_bar)

	var e_label = Label.new()
	e_label.text = "JET ENERGY"
	e_label.add_theme_font_size_override("font_size", 8)
	e_label.add_theme_color_override("font_color", Color(0.5,0.9,1,0.8))
	pad.add_child(e_label)

	energy_bar = ProgressBar.new()
	energy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	energy_bar.custom_minimum_size = Vector2(270, 10)
	energy_bar.max_value = 100
	energy_bar.value = 100
	energy_bar.show_percentage = false
	var es = StyleBoxFlat.new()
	es.bg_color = Color(0.02,0.03,0.05,0.9)
	es.corner_radius_top_left = 4
	es.corner_radius_top_right = 4
	es.corner_radius_bottom_left = 4
	es.corner_radius_bottom_right = 4
	energy_bar.add_theme_stylebox_override("background", es)
	var ef = StyleBoxFlat.new()
	ef.bg_color = Color(0.2,0.9,1)
	ef.corner_radius_top_left = 4
	ef.corner_radius_top_right = 4
	ef.corner_radius_bottom_left = 4
	ef.corner_radius_bottom_right = 4
	energy_bar.add_theme_stylebox_override("fill", ef)
	pad.add_child(energy_bar)

	overdrive_pill = Label.new()
	overdrive_pill.name = "OverdrivePill"
	overdrive_pill.text = ""
	overdrive_pill.visible = false
	overdrive_pill.add_theme_font_size_override("font_size", 11)
	overdrive_pill.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25, 0.98))
	overdrive_pill.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	overdrive_pill.add_theme_constant_override("shadow_offset_x", 1)
	overdrive_pill.add_theme_constant_override("shadow_offset_y", 1)
	top_left.add_child(overdrive_pill)

	# Cores bottom right
	var bottom_right = VBoxContainer.new()
	bottom_right.position = Vector2(1080, 620) # will anchor via viewport size in process
	bottom_right.size = Vector2(180, 60)
	bottom_right.alignment = BoxContainer.ALIGNMENT_END
	add_child(bottom_right)
	cores_label = Label.new()
	cores_label.text = "⬡ 0 CORES"
	cores_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cores_label.add_theme_font_size_override("font_size", 20)
	cores_label.add_theme_color_override("font_color", Color(0.4,1,0.7))
	cores_label.add_theme_color_override("font_shadow_color", Color(0,0,0,0.9))
	cores_label.add_theme_constant_override("shadow_offset_x", 2)
	cores_label.add_theme_constant_override("shadow_offset_y", 2)
	bottom_right.add_child(cores_label)
	var hint = Label.new()
	hint.text = "[TAB] REDEEM  •  [SHIFT] SKI  •  [SPACE] JET"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color(0.7,0.75,0.85,0.7))
	bottom_right.add_child(hint)

	# Speed center bottom (Tribes style)
	speed_label = Label.new()
	speed_label.text = "0 KPH"
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label.position = Vector2(500, 680)
	speed_label.size = Vector2(280, 32)
	speed_label.add_theme_font_size_override("font_size", 26)
	speed_label.add_theme_color_override("font_color", Color(1,1,1,0.95))
	speed_label.add_theme_color_override("font_shadow_color", Color(0,0,0,0.9))
	speed_label.add_theme_constant_override("shadow_offset_x", 2)
	speed_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(speed_label)
	# Sleek speed bar + live movement state pill (0.9.0)
	speed_bar = ProgressBar.new()
	speed_bar.name = "SpeedBar"
	speed_bar.size = Vector2(220, 5)
	speed_bar.position = Vector2(530, 712)
	speed_bar.max_value = 100.0
	speed_bar.value = 0.0
	speed_bar.show_percentage = false
	var sbs := StyleBoxFlat.new()
	sbs.bg_color = Color(0.04, 0.06, 0.10, 0.78)
	sbs.corner_radius_top_left = 3
	sbs.corner_radius_top_right = 3
	sbs.corner_radius_bottom_left = 3
	sbs.corner_radius_bottom_right = 3
	speed_bar.add_theme_stylebox_override("background", sbs)
	var sbf := StyleBoxFlat.new()
	sbf.bg_color = Color(0.3, 0.9, 1.0)
	sbf.corner_radius_top_left = 3
	sbf.corner_radius_top_right = 3
	sbf.corner_radius_bottom_left = 3
	sbf.corner_radius_bottom_right = 3
	speed_bar.add_theme_stylebox_override("fill", sbf)
	add_child(speed_bar)
	move_state_label = Label.new()
	move_state_label.name = "MoveStateLabel"
	move_state_label.text = "SKI TO BUILD SPEED — CHAIN HILLS"
	move_state_label.position = Vector2(500, 720)
	move_state_label.size = Vector2(280, 14)
	move_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_state_label.add_theme_font_size_override("font_size", 9)
	move_state_label.add_theme_color_override("font_color", Color(0.6, 0.75, 0.92, 0.72))
	move_state_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	move_state_label.add_theme_constant_override("shadow_offset_x", 1)
	move_state_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(move_state_label)

	# Crosshair — reactive (spread bloom, heat ring, hit/kill marks, damage blips)
	crosshair = Control.new()
	crosshair.size = Vector2(56, 56)
	crosshair.position = Vector2(628, 348) # re-centered every frame in _process
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crosshair)
	crosshair.set_script(preload("res://scripts/crosshair_draw.gd"))

	# Ammo Panel — modern card lower-right, weapon selector strip + live heat meter
	ammo_panel = Panel.new()
	ammo_panel.name = "AmmoPanel"
	ammo_panel.custom_minimum_size = Vector2(216, 114)
	ammo_panel.position = Vector2(1048, 542)
	var aps = StyleBoxFlat.new()
	aps.bg_color = Color(0.06, 0.08, 0.14, 0.88)
	aps.corner_radius_top_left = 8
	aps.corner_radius_top_right = 8
	aps.corner_radius_bottom_left = 8
	aps.corner_radius_bottom_right = 8
	aps.border_width_left = 2
	aps.border_width_right = 2
	aps.border_width_top = 2
	aps.border_width_bottom = 2
	aps.border_color = Color(0.1, 0.7, 0.95, 0.95)
	ammo_style = aps
	ammo_panel.add_theme_stylebox_override("panel", aps)
	add_child(ammo_panel)

	var ammo_box = VBoxContainer.new()
	ammo_box.position = Vector2(9, 5)
	ammo_box.size = Vector2(198, 104)
	ammo_box.add_theme_constant_override("separation", 3)
	ammo_panel.add_child(ammo_box)

	var slot_row = HBoxContainer.new()
	slot_row.name = "WeaponSlots"
	slot_row.add_theme_constant_override("separation", 6)
	ammo_box.add_child(slot_row)
	weapon_slot_labels.clear()
	for s_txt in ["[1] RPT", "[2] DISC", "[3] LANCE"]:
		var slab = Label.new()
		slab.text = s_txt
		slab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slab.add_theme_font_size_override("font_size", 8)
		slab.add_theme_color_override("font_color", Color(0.55, 0.65, 0.78, 0.55))
		slot_row.add_child(slab)
		weapon_slot_labels.append(slab)

	weapon_title_label = Label.new()
	weapon_title_label.name = "WeaponTitle"
	weapon_title_label.text = "AETHER REPEATER"
	weapon_title_label.add_theme_font_size_override("font_size", 11)
	weapon_title_label.add_theme_color_override("font_color", Color(0.2, 0.9, 1.0, 0.98))
	weapon_title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	weapon_title_label.add_theme_constant_override("shadow_offset_x", 1)
	weapon_title_label.add_theme_constant_override("shadow_offset_y", 1)
	ammo_box.add_child(weapon_title_label)

	var ammo_row = HBoxContainer.new()
	ammo_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ammo_box.add_child(ammo_row)

	var ammo_icon = Label.new()
	ammo_icon.text = "◈"
	ammo_icon.add_theme_font_size_override("font_size", 11)
	ammo_icon.add_theme_color_override("font_color", Color(0.1, 0.85, 0.95, 0.95))
	ammo_row.add_child(ammo_icon)

	ammo_label = Label.new()
	ammo_label.text = "9999 / 9999"
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ammo_label.add_theme_font_size_override("font_size", 13)
	ammo_label.add_theme_color_override("font_color", Color(0.2, 0.9, 0.95, 0.95))
	ammo_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	ammo_label.add_theme_constant_override("shadow_offset_x", 1)
	ammo_row.add_child(ammo_label)

	weapon_sub_label = Label.new()
	weapon_sub_label.name = "WeaponSub"
	weapon_sub_label.text = "RAPID PULSE • CRIT EYE  [Q/1-3]"
	weapon_sub_label.add_theme_font_size_override("font_size", 7)
	weapon_sub_label.add_theme_color_override("font_color", Color(0.5, 0.8, 0.7, 0.78))
	ammo_box.add_child(weapon_sub_label)

	# Heat meter — the arsenal's shared thermal resource
	heat_state_label = Label.new()
	heat_state_label.text = "INFINITE • READY"
	heat_state_label.add_theme_font_size_override("font_size", 7)
	heat_state_label.add_theme_color_override("font_color", Color(0.5, 0.85, 0.75, 0.8))
	ammo_box.add_child(heat_state_label)

	heat_bar = ProgressBar.new()
	heat_bar.custom_minimum_size = Vector2(198, 7)
	heat_bar.max_value = 100
	heat_bar.value = 0
	heat_bar.show_percentage = false
	var hbs = StyleBoxFlat.new()
	hbs.bg_color = Color(0.02, 0.03, 0.05, 0.9)
	hbs.corner_radius_top_left = 3
	hbs.corner_radius_top_right = 3
	hbs.corner_radius_bottom_left = 3
	hbs.corner_radius_bottom_right = 3
	heat_bar.add_theme_stylebox_override("background", hbs)
	var hbf = StyleBoxFlat.new()
	hbf.bg_color = Color(0.2, 0.9, 1)
	hbf.corner_radius_top_left = 3
	hbf.corner_radius_top_right = 3
	hbf.corner_radius_bottom_left = 3
	hbf.corner_radius_bottom_right = 3
	heat_bar.add_theme_stylebox_override("fill", hbf)
	ammo_box.add_child(heat_bar)

	# keep vignette + speed lines as the bottom-most overlays
	if vignette: move_child(vignette, 0)
	if speed_lines: move_child(speed_lines, 1)

	# Msg label center top
	msg_label = Label.new()
	msg_label.text = ""
	msg_label.position = Vector2(400, 110)
	msg_label.size = Vector2(480, 24)
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.add_theme_font_size_override("font_size", 13)
	msg_label.add_theme_color_override("font_color", Color(1,1,1,0.95))
	msg_label.add_theme_color_override("font_shadow_color", Color(0,0,0,0.9))
	add_child(msg_label)

	# Style / kill-streak callout banner (0.9.0)
	style_box = VBoxContainer.new()
	style_box.name = "StyleCallout"
	style_box.size = Vector2(420, 56)
	style_box.position = Vector2(430, 148)
	style_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_box.modulate.a = 0.0
	add_child(style_box)
	style_label = Label.new()
	style_label.text = ""
	style_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_label.add_theme_font_size_override("font_size", 22)
	style_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
	style_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	style_label.add_theme_constant_override("shadow_offset_x", 2)
	style_label.add_theme_constant_override("shadow_offset_y", 2)
	style_box.add_child(style_label)
	style_sub_label = Label.new()
	style_sub_label.text = ""
	style_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_sub_label.add_theme_font_size_override("font_size", 11)
	style_sub_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0, 0.92))
	style_sub_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	style_box.add_child(style_sub_label)

	# Death panel
	var death = Panel.new()
	death.name = "DeathPanel"
	death.visible = false
	death.size = Vector2(420, 200)
	death.position = Vector2(430, 260)
	var ds = StyleBoxFlat.new()
	ds.bg_color = Color(0.05,0.05,0.08,0.92)
	ds.corner_radius_top_left = 8
	ds.corner_radius_top_right = 8
	ds.corner_radius_bottom_left = 8
	ds.corner_radius_bottom_right = 8
	ds.border_width_left = 1
	ds.border_width_right = 1
	ds.border_width_top = 1
	ds.border_width_bottom = 1
	ds.border_color = Color(1,0.25,0.35,0.9)
	death.add_theme_stylebox_override("panel", ds)
	add_child(death)
	var dv = VBoxContainer.new()
	dv.size = Vector2(400,180)
	dv.position = Vector2(10,10)
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	death.add_child(dv)
	var dl = Label.new()
	dl.text = "NEURAL LINK SEVERED"
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.add_theme_font_size_override("font_size", 18)
	dl.add_theme_color_override("font_color", Color(1,0.3,0.35))
	dv.add_child(dl)
	var dl2 = Label.new()
	dl2.text = "You were overwhelmed by the frontier."
	dl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl2.add_theme_font_size_override("font_size", 10)
	dl2.add_theme_color_override("font_color", Color(0.8,0.8,0.85))
	dv.add_child(dl2)
	var btn = Button.new()
	btn.text = "REBOOT [R]"
	btn.custom_minimum_size = Vector2(160,36)
	btn.add_theme_font_size_override("font_size", 11)
	dv.add_child(btn)
	btn.pressed.connect(func(): 
		if player and player.has_method("respawn"):
			player.respawn()
		death.visible = false
	)

	# Redeem panel
	redeem_panel = Panel.new()
	redeem_panel.name = "RedeemPanel"
	redeem_panel.visible = false
	redeem_panel.size = Vector2(760, 520)
	redeem_panel.position = Vector2(260, 100)
	var rs = StyleBoxFlat.new()
	rs.bg_color = Color(0.06,0.07,0.11,0.96)
	rs.corner_radius_top_left = 10
	rs.corner_radius_top_right = 10
	rs.corner_radius_bottom_left = 10
	rs.corner_radius_bottom_right = 10
	rs.border_width_left = 1
	rs.border_width_right = 1
	rs.border_width_top = 1
	rs.border_width_bottom = 1
	rs.border_color = Color(0.4,1,0.7,0.5)
	redeem_panel.add_theme_stylebox_override("panel", rs)
	add_child(redeem_panel)
	_build_redeem_contents()

func _build_redeem_contents():
	var v = VBoxContainer.new()
	v.size = Vector2(740,500)
	v.position = Vector2(10,10)
	v.add_theme_constant_override("separation", 8)
	redeem_panel.add_child(v)
	var header = Label.new()
	header.text = "AETHER SHRINE  —  REDEEM CORES FOR EVOLUTION"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 14)
	header.add_theme_color_override("font_color", Color(0.4,1,0.7))
	v.add_child(header)
	var sub = Label.new()
	sub.text = "Cores persist after death. Expand your build. Survive deeper."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 9)
	sub.add_theme_color_override("font_color", Color(0.7,0.75,0.85,0.7))
	v.add_child(sub)
	var sep = HSeparator.new()
	v.add_child(sep)
	# cores display inside redeem
	var core_in = Label.new()
	core_in.name = "CoreIn"
	core_in.text = "⬡ 0 CORES AVAILABLE"
	core_in.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	core_in.add_theme_font_size_override("font_size", 16)
	core_in.add_theme_color_override("font_color", Color(1,0.95,0.5))
	v.add_child(core_in)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	# create 6 perk cards
	for id in GameState.perk_defs.keys():
		var card = Panel.new()
		card.custom_minimum_size = Vector2(360, 84)
		var cs = StyleBoxFlat.new()
		cs.bg_color = Color(0.09,0.10,0.15,1)
		cs.corner_radius_top_left = 6
		cs.corner_radius_top_right = 6
		cs.corner_radius_bottom_left = 6
		cs.corner_radius_bottom_right = 6
		cs.border_width_left = 1
		cs.border_width_right = 1
		cs.border_width_top = 1
		cs.border_width_bottom = 1
		cs.border_color = Color(0.25,0.28,0.38,0.6)
		card.add_theme_stylebox_override("panel", cs)
		grid.add_child(card)
		var cv = VBoxContainer.new()
		cv.position = Vector2(8,6)
		cv.size = Vector2(344,72)
		card.add_child(cv)
		var top = HBoxContainer.new()
		cv.add_child(top)
		var icon = Label.new()
		icon.text = GameState.perk_defs[id]["icon"]
		icon.add_theme_font_size_override("font_size", 14)
		icon.add_theme_color_override("font_color", Color(0.4,1,0.7))
		top.add_child(icon)
		var name = Label.new()
		name.text = GameState.perk_defs[id]["name"]
		name.add_theme_font_size_override("font_size", 11)
		name.add_theme_color_override("font_color", Color(1,1,1,0.95))
		top.add_child(name)
		var level_lab = Label.new()
		level_lab.name = "LevelLab"
		level_lab.text = "LVL %d / %d" % [GameState.perks[id], GameState.perk_defs[id]["max"]]
		level_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		level_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		level_lab.add_theme_font_size_override("font_size", 9)
		level_lab.add_theme_color_override("font_color", Color(0.7,0.75,0.85,0.7))
		top.add_child(level_lab)
		var desc = Label.new()
		desc.text = GameState.perk_defs[id]["desc"]
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", Color(0.75,0.78,0.85,0.8))
		cv.add_child(desc)
		var bot = HBoxContainer.new()
		cv.add_child(bot)
		var cost_lab = Label.new()
		cost_lab.name = "CostLab"
		var cost = GameState.perk_cost(id) if GameState.perks[id] < GameState.perk_defs[id]["max"] else 0
		cost_lab.text = "COST: %d ⬡" % cost if cost>0 else "MAXED"
		cost_lab.add_theme_font_size_override("font_size", 9)
		cost_lab.add_theme_color_override("font_color", Color(1,0.9,0.4))
		bot.add_child(cost_lab)
		var btn = Button.new()
		btn.name = "BuyBtn"
		btn.text = "EVOLVE"
		btn.custom_minimum_size = Vector2(90, 22)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		btn.add_theme_font_size_override("font_size", 9)
		# capture id
		var pid = id
		btn.pressed.connect(func(): _try_buy(pid))
		bot.add_child(btn)
		# disable if maxed handled in update loop
	var hint2 = Label.new()
	hint2.text = "Near a SHRINE you also heal (2⬡ = +35 HP) • Progress saves automatically • [TAB] to close"
	hint2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint2.add_theme_font_size_override("font_size", 8)
	hint2.add_theme_color_override("font_color", Color(0.6,0.65,0.75,0.6))
	v.add_child(hint2)
	var heal_btn = Button.new()
	heal_btn.text = "HEAL +35 HP (-2 ⬡)  [E near Shrine]"
	heal_btn.custom_minimum_size = Vector2(300, 28)
	heal_btn.add_theme_font_size_override("font_size", 10)
	heal_btn.pressed.connect(func(): _try_heal())
	v.add_child(heal_btn)

func _try_buy(id):
	var ok = GameState.try_buy(id)
	if ok:
		_refresh_redeem()
		update_cores()
		FX.play_sfx(self, "upgrade", 1.0, -5.0)
		if player:
			update_health(player.health, GameState.get_max_health())
	show_msg(GameState.perk_defs[id]["name"] + (" UPGRADED" if ok else " FAILED"), Color(0.4,1,0.7) if ok else Color(1,0.3,0.3))

func _try_heal():
	# find shrine near player
	var shrines = get_tree().get_nodes_in_group("shrine")
	var found = false
	for s in shrines:
		if s.has_method("is_player_near") and s.is_player_near():
			var ok = s.try_heal_player()
			if ok:
				found = true
				update_cores()
				if player: update_health(player.health, GameState.get_max_health())
			else:
				show_msg("CANNOT HEAL — MAX HP OR NO CORES", Color(1,0.5,0.3))
			return
	show_msg("NO SHRINE IN RANGE — FIND THE BEACON", Color(1,0.6,0.2))

func _refresh_redeem():
	if not redeem_panel: return
	var grid = redeem_panel.find_child("GridContainer", true, false)
	# Actually our structure: we need to traverse
	var core_lab = redeem_panel.find_child("CoreIn", true, false)
	if core_lab:
		core_lab.text = "⬡ %d CORES AVAILABLE  •  LEVEL %d" % [GameState.cores, GameState.level]
	# iterate cards
	for id in GameState.perk_defs.keys():
		# find card by searching labels — brute: find all LevelLab
		pass
	# Instead rebuild? Simpler: update all LevelLab/CostLab
	for lab in redeem_panel.find_children("LevelLab", "Label", true, false):
		# need to map lab to id — parent hierarchy: lab parent is top HBox, parent parent is VBox, parent parent parent is Panel, but we didn't store id.
		# We'll just update all by reading sibling name label
		var top = lab.get_parent()
		if top is HBoxContainer:
			var name_lab = null
			for c in top.get_children():
				if c is Label and c != lab and c.text in ["VITALITY","THRUSTERS","SLIDE MASTERY","OVERCHARGE","SURVIVALIST","SCAVENGER"]:
					name_lab = c
					break
			if name_lab:
				var pid = ""
				for k in GameState.perk_defs:
					if GameState.perk_defs[k]["name"] == name_lab.text:
						pid = k
						break
				if pid != "":
					lab.text = "LVL %d / %d" % [GameState.perks[pid], GameState.perk_defs[pid]["max"]]
	for lab in redeem_panel.find_children("CostLab", "Label", true, false):
		var bot = lab.get_parent()
		if bot is HBoxContainer:
			var vbox = bot.get_parent()
			if vbox:
				var top = vbox.get_child(0)
				var name_lab = null
				for c in top.get_children():
					if c is Label and c.text in ["VITALITY","THRUSTERS","SLIDE MASTERY","OVERCHARGE","SURVIVALIST","SCAVENGER"]:
						name_lab = c
						break
				if name_lab:
					var pid = ""
					for k in GameState.perk_defs:
						if GameState.perk_defs[k]["name"] == name_lab.text:
							pid = k
							break
					if pid != "":
						if GameState.perks[pid] >= GameState.perk_defs[pid]["max"]:
							lab.text = "MAXED"
						else:
							lab.text = "COST: %d ⬡" % GameState.perk_cost(pid)
	for btn in redeem_panel.find_children("BuyBtn", "Button", true, false):
		var bot = btn.get_parent()
		if bot is HBoxContainer:
			var vbox = bot.get_parent()
			var top = vbox.get_child(0)
			var name_lab = null
			for c in top.get_children():
				if c is Label and c.text in ["VITALITY","THRUSTERS","SLIDE MASTERY","OVERCHARGE","SURVIVALIST","SCAVENGER"]:
					name_lab = c
					break
			if name_lab:
				var pid = ""
				for k in GameState.perk_defs:
					if GameState.perk_defs[k]["name"] == name_lab.text:
						pid = k
						break
				if pid != "":
					var maxed = GameState.perks[pid] >= GameState.perk_defs[pid]["max"]
					var afford = GameState.cores >= GameState.perk_cost(pid) if not maxed else false
					btn.disabled = maxed or not afford
					btn.text = "MAXED" if maxed else ("EVOLVE" if afford else "NEED %d" % GameState.perk_cost(pid))

func _process(delta):
	ui_time += delta
	var vp_size = get_viewport().get_visible_rect().size
	# keep panels responsive? adjust positions if needed
	if cores_label:
		var br = cores_label.get_parent()
		if br:
			br.position = Vector2(vp_size.x - 198, vp_size.y - 58)
	if speed_label:
		speed_label.position = Vector2(vp_size.x * 0.5 - 140, vp_size.y - 72)
	if speed_bar:
		speed_bar.position = Vector2(vp_size.x * 0.5 - 110, vp_size.y - 38)
	if move_state_label:
		move_state_label.position = Vector2(vp_size.x * 0.5 - 140, vp_size.y - 29)
	if msg_label:
		msg_label.position = Vector2(vp_size.x * 0.5 - 240, msg_label.position.y)
	if style_box:
		style_box.position = Vector2(vp_size.x * 0.5 - 210, 148)
	if compass:
		compass.position = Vector2(vp_size.x * 0.5 - compass.size.x * 0.5, 14)
	if boss_panel:
		boss_panel.position = Vector2(vp_size.x * 0.5 - boss_panel.size.x * 0.5, 54)
	if vignette:
		vignette.size = vp_size
	if speed_lines:
		speed_lines.size = vp_size
	# update live data
	if player:
		var flat := Vector3(player.velocity.x, 0, player.velocity.z).length()
		# Tribes KPH = speed * 3.6 (?) use m/s *3.6 = KPH, but make it juicy *3.2? Use 5.8 for hype
		var kph := int(flat * 5.8)
		speed_label.text = "%d KPH" % kph
		var spd_col := Color(1, 1, 1, 0.92)
		if flat > 32.0:
			spd_col = Color(0.4, 1, 0.7)
		elif flat > 20.0:
			spd_col = Color(1, 0.95, 0.4)
		speed_label.add_theme_color_override("font_color", spd_col)
		if speed_bar:
			var cap: float = 42.0 * GameState.get_slide_mult()
			speed_bar.value = clampf((flat / maxf(cap, 1.0)) * 100.0, 0.0, 100.0)
			var sbf := speed_bar.get_theme_stylebox("fill")
			if sbf is StyleBoxFlat:
				sbf.bg_color = Color(0.35, 1.0, 0.72) if flat > 32.0 else (Color(1.0, 0.9, 0.35) if flat > 20.0 else Color(0.25, 0.85, 1.0))
		if move_state_label:
			var st_txt := "SKI TO BUILD SPEED — CHAIN HILLS"
			var st_col := Color(0.6, 0.75, 0.92, 0.72)
			if player.is_jetting:
				st_txt = "▲ JETPACK THRUST"
				st_col = Color(0.35, 0.9, 1.0, 0.95)
			elif player.is_skiing and flat > 28.0:
				st_txt = "◢ MACH CARVING"
				st_col = Color(0.4, 1.0, 0.72, 0.95)
			elif player.is_skiing:
				st_txt = "◢ SKIING"
				st_col = Color(0.45, 0.95, 0.88, 0.9)
			elif not player.is_on_floor():
				st_txt = "◇ AIRBORNE"
				st_col = Color(0.85, 0.92, 1.0, 0.85)
			move_state_label.text = st_txt
			move_state_label.add_theme_color_override("font_color", st_col)
		if speed_lines:
			var sl_target: float = clampf((flat - 18.0) / 28.0, 0.0, 1.0)
			if player.is_jetting and flat > 12.0:
				sl_target = maxf(sl_target, 0.25)
			speed_lines.intensity = lerpf(speed_lines.intensity, sl_target, clampf(delta * 8.0, 0.0, 1.0))
			speed_lines.is_skiing = player.is_skiing
			speed_lines.is_jetting = player.is_jetting
		energy_bar.value = player.energy
		var ef := energy_bar.get_theme_stylebox("fill")
		if ef is StyleBoxFlat:
			if player.energy < 20.0 and player.is_jetting:
				var ep: float = 0.5 + 0.5 * sin(ui_time * 16.0)
				ef.bg_color = Color(1.0, 0.35, 0.2).lerp(Color(1.0, 0.75, 0.25), ep)
			else:
				ef.bg_color = Color(0.2, 0.9, 1.0)
		# armor + health lerp & overdrive buff readout
		if armor_bar and "armor" in player and "armor_max" in player:
			armor_bar.max_value = maxf(1.0, float(player.armor_max))
			armor_bar.value = lerpf(armor_bar.value, float(player.armor), clampf(10.0 * delta, 0.0, 1.0))
			if armor_label:
				var sname: String = str(player.armor_spec.get("name", "AEGIS MK-I")) if "armor_spec" in player else "AEGIS MK-I"
				var tag := " ↻" if ("armor_recharging" in player and player.armor_recharging) else ""
				armor_label.text = "ARMOR %d / %d  •  %s%s" % [int(ceil(float(player.armor))), int(float(player.armor_max)), sname, tag]
			var af := armor_bar.get_theme_stylebox("fill")
			if af is StyleBoxFlat:
				if "armor_recharging" in player and player.armor_recharging:
					var ap: float = 0.5 + 0.5 * sin(ui_time * 10.0)
					af.bg_color = armor_accent.lerp(Color.WHITE, 0.35 * ap)
				else:
					af.bg_color = armor_accent
		if overdrive_pill and "overdrive_timer" in player:
			var od: float = float(player.overdrive_timer)
			overdrive_pill.visible = od > 0.05
			if overdrive_pill.visible:
				overdrive_pill.text = "⚡ OVERDRIVE  %.1fs  (+40%% DMG)" % od
		health_bar.value = lerp(health_bar.value, player.health, 8*delta)
		_update_heat(player)
		_feed_crosshair(player)
		_update_compass(player)
		_update_boss_bar()
		# low HP heartbeat on the vignette
		var max_hp: float = max(1.0, float(GameState.get_max_health()))
		var low: float = clampf(1.0 - player.health / (max_hp * 0.35), 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(ui_time * 5.5)
		vignette_red = maxf(vignette_red - delta * 2.4, low * 0.45 * pulse)
	else:
		vignette_red = maxf(vignette_red - delta * 2.4, 0.0)
	if vignette:
		var vcol: Color = Color(0.05, 0.08, 0.16, 0.75).lerp(Color(1, 0.22, 0.28, 1.0), clampf(vignette_red, 0.0, 1.0))
		vignette.modulate = vcol
	# center crosshair
	if crosshair:
		crosshair.position = vp_size*0.5 - crosshair.size*0.5
	# Ammo panel responsive position
	if ammo_panel:
		ammo_panel.position = Vector2(vp_size.x - 236, vp_size.y - 134)
	# recenter redeem
	if redeem_panel:
		redeem_panel.position = vp_size*0.5 - redeem_panel.size*0.5
	var death = get_node_or_null("DeathPanel")
	if death:
		death.position = vp_size*0.5 - death.size*0.5
	# input heal near shrine with E
	if not is_open and Input.is_action_just_pressed("interact"):
		_try_heal()

func update_armor(v: float, maxv: float, spec_name := "AEGIS MK-I", rarity_col := Color(0.32, 0.86, 1.0)):
	armor_accent = rarity_col
	if armor_bar:
		armor_bar.max_value = maxf(1.0, maxv)
		armor_bar.value = v
		var af := armor_bar.get_theme_stylebox("fill")
		if af is StyleBoxFlat:
			af.bg_color = rarity_col
	if armor_label:
		armor_label.text = "ARMOR %d / %d  •  %s" % [int(ceil(v)), int(maxv), spec_name]
		armor_label.add_theme_color_override("font_color", rarity_col.lerp(Color.WHITE, 0.25))

func update_health(v, maxv):
	if not health_bar: return
	health_bar.max_value = maxv
	health_bar.value = v
	var lab = find_child("HLabel", true, false)
	if lab:
		lab.text = "HP %d / %d" % [int(v), int(maxv)]
	# color flash if low
	if v < maxv*0.3:
		var hf = health_bar.get_theme_stylebox("fill")
		if hf is StyleBoxFlat:
			hf.bg_color = Color(1,0.15,0.15)
	else:
		var hf = health_bar.get_theme_stylebox("fill")
		if hf is StyleBoxFlat:
			hf.bg_color = Color(1,0.25,0.35)

func update_energy(v):
	if energy_bar:
		energy_bar.value = v

func update_cores():
	if cores_label:
		cores_label.text = "⬡ %d CORES  •  LVL %d" % [GameState.cores, GameState.level]
		# punch animation whenever the count actually changes
		if GameState.cores != last_cores:
			last_cores = GameState.cores
			cores_label.pivot_offset = cores_label.size * 0.5
			cores_label.scale = Vector2(1.22, 1.22)
			var tw = create_tween()
			tw.tween_property(cores_label, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_redeem()

func hit_flash(dir_angle := -999.0):
	# red vignette spike + optional directional blip on the crosshair rim
	vignette_red = maxf(vignette_red, 1.0)
	if dir_angle > -900.0 and crosshair:
		crosshair.dmg_angle = dir_angle
		crosshair.dmg_timer = 1.0

func hitmarker(kill: bool):
	# called by player.gd on hit / enemy.gd on kill
	if not crosshair: return
	crosshair.hit_timer = maxf(crosshair.hit_timer, 0.18)
	if kill:
		crosshair.kill_timer = 0.35

func crit_hitmarker():
	if not crosshair: return
	crosshair.hit_timer = maxf(crosshair.hit_timer, 0.22)
	crosshair.crit_timer = 0.24

func update_weapon(info: Dictionary, slot_idx: int) -> void:
	var accent: Color = info.get("accent", Color(0.2, 0.9, 1.0))
	active_weapon_accent = accent
	if weapon_title_label:
		weapon_title_label.text = str(info.get("name", "AETHER REPEATER"))
		weapon_title_label.add_theme_color_override("font_color", accent)
	if weapon_sub_label:
		weapon_sub_label.text = "%s  [Q/1-3]" % str(info.get("sub", ""))
	for i in weapon_slot_labels.size():
		var col := accent if i == slot_idx else Color(0.55, 0.65, 0.78, 0.45)
		weapon_slot_labels[i].add_theme_color_override("font_color", col)
	if ammo_panel:
		ammo_panel.pivot_offset = ammo_panel.size * 0.5
		ammo_panel.scale = Vector2(1.06, 1.06)
		var tw := create_tween()
		tw.tween_property(ammo_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Punchy style / momentum kill callout banner (0.9.0).
func show_style_callout(title: String, sub := "", col := Color(0.4, 1.0, 0.85)) -> void:
	if not style_box or not style_label:
		return
	style_label.text = title
	style_label.add_theme_color_override("font_color", col)
	if style_sub_label:
		style_sub_label.text = sub
	style_box.pivot_offset = style_box.size * 0.5
	style_box.modulate.a = 1.0
	style_box.scale = Vector2(1.28, 1.28)
	var tw := create_tween()
	tw.tween_property(style_box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.15)
	tw.tween_property(style_box, "modulate:a", 0.0, 0.45)

func show_msg(txt, col=Color(1,1,1)):
	if not msg_label: return
	msg_label.text = txt
	msg_label.add_theme_color_override("font_color", col)
	msg_label.modulate.a = 1
	# slide up quickly, hold, then fade
	var base_y := msg_label.position.y
	msg_label.position.y = base_y + 7
	var tw = create_tween()
	tw.tween_property(msg_label, "position:y", base_y, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.2)
	tw.tween_property(msg_label, "modulate:a", 0, 0.6)

func toggle_redeem():
	# don't allow redeem when paused (pause menu takes input)
	if get_tree().paused:
		return
	is_open = !is_open
	redeem_panel.visible = is_open
	FX.play_sfx(self, "ui_click", 1.08 if is_open else 0.92, -8.0)
	if is_open:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_refresh_redeem()
		# pop-in animation
		redeem_panel.pivot_offset = redeem_panel.size * 0.5
		redeem_panel.modulate = Color(1, 1, 1, 0)
		redeem_panel.scale = Vector2(0.96, 0.96)
		var tw = create_tween().set_parallel(true)
		tw.tween_property(redeem_panel, "modulate:a", 1.0, 0.16)
		tw.tween_property(redeem_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func is_redeem_open():
	return is_open

func show_death():
	var d = get_node_or_null("DeathPanel")
	if not d: return
	d.visible = true
	# slam-in animation
	d.pivot_offset = d.size * 0.5
	d.modulate = Color(1, 1, 1, 0)
	d.scale = Vector2(0.94, 0.94)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(d, "modulate:a", 1.0, 0.25)
	tw.tween_property(d, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_death():
	var d = get_node_or_null("DeathPanel")
	if d: d.visible = false

func update_ammo(current: int, max_ammo: int):
	ammo_current = current
	ammo_max = max_ammo
	if ammo_label:
		ammo_label.text = "%d / %d" % [current, max_ammo]

## Heat meter + weapon state text (called every frame from _process).
func _update_heat(p) -> void:
	if not heat_bar: return
	var heat_ratio: float = clampf(p.heat / HEAT_MAX, 0.0, 1.0)
	heat_bar.value = heat_ratio * 100.0
	var f := heat_bar.get_theme_stylebox("fill")
	if f is StyleBoxFlat:
		f.bg_color = FX.heat_color(p.heat, HEAT_MAX).lerp(Color(0.2, 0.9, 1.0), 1.0 - heat_ratio)
	if ammo_style:
		var hot_border: Color = FX.heat_color(p.heat, HEAT_MAX)
		ammo_style.border_color = active_weapon_accent.lerp(hot_border, clampf((heat_ratio - 0.35) * 1.5, 0.0, 1.0))
	if heat_state_label:
		var overheated: bool = ("is_overheated" in p) and bool(p.is_overheated)
		if overheated:
			heat_state_label.text = "OVERHEATED — VENTING!"
			heat_state_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.18, 1.0))
		elif heat_ratio > 0.85:
			heat_state_label.text = "VENTING — SLOW FIRE"
			heat_state_label.add_theme_color_override("font_color", Color(1, 0.3, 0.25, 0.95))
		elif heat_ratio > 0.45:
			heat_state_label.text = "HEAT RISING"
			heat_state_label.add_theme_color_override("font_color", Color(1, 0.7, 0.3, 0.9))
		else:
			heat_state_label.text = "INFINITE • READY"
			heat_state_label.add_theme_color_override("font_color", Color(0.5, 0.85, 0.75, 0.8))

## Feed the reactive crosshair (spread bloom / heat ring / lock-on / aim).
func _feed_crosshair(p) -> void:
	if not crosshair: return
	var flat := Vector3(p.velocity.x, 0, p.velocity.z).length()
	var cur_spread: float = (p.spread + p.heat * 0.004 + flat * 0.00018) * lerp(1.0, 0.4, p.aim_blend)
	crosshair.spread_ratio = clampf(cur_spread / 0.03, 0.0, 1.0)
	crosshair.heat_ratio = clampf(p.heat / HEAT_MAX, 0.0, 1.0)
	crosshair.aim_blend = p.aim_blend
	if p.has_method("get_weapon_id"):
		crosshair.weapon_type = p.get_weapon_id()
	var locked := false
	var ray_path := "ThirdPersonRig/ThirdPersonCamera/RayCast3D" if p.has_method("is_third_person") and p.is_third_person() else "Head/Camera3D/RayCast3D"
	var ray = p.get_node_or_null(ray_path)
	if ray and ray.is_colliding():
		var c = ray.get_collider()
		if c and (c.is_in_group("enemy") or c.has_method("take_damage")):
			locked = true
	crosshair.locked = locked

## Feed the top-center Tactical Frontier Compass (0.12.0).
func _update_compass(p: Node3D) -> void:
	if not compass or p == null:
		return
	var fwd := -p.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		return
	fwd = fwd.normalized()
	var rightv := p.global_transform.basis.x
	rightv.y = 0.0
	rightv = rightv.normalized()
	# North = -Z (0 rad), East = +X (+PI/2)
	compass.heading_rad = atan2(fwd.x, -fwd.z)
	var out: Array = []
	for s in get_tree().get_nodes_in_group("shrine"):
		if s is Node3D and is_instance_valid(s):
			var d: Vector3 = (s as Node3D).global_position - p.global_position
			d.y = 0.0
			var dist := d.length()
			if dist > 4.0 and dist < 650.0:
				out.append({"rel": atan2(d.dot(rightv), d.dot(fwd)), "col": Color(0.25, 1.0, 0.72), "kind": "shrine", "dist": dist})
	for g in get_tree().get_nodes_in_group("boost_gate"):
		if g is Node3D and is_instance_valid(g):
			var d: Vector3 = (g as Node3D).global_position - p.global_position
			d.y = 0.0
			var dist := d.length()
			if dist > 5.0 and dist < 380.0:
				out.append({"rel": atan2(d.dot(rightv), d.dot(fwd)), "col": Color(0.22, 0.92, 1.0), "kind": "gate", "dist": dist})
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and is_instance_valid(e):
			var is_boss := e.is_in_group("boss")
			var d: Vector3 = (e as Node3D).global_position - p.global_position
			d.y = 0.0
			var dist := d.length()
			if is_boss or dist < 150.0:
				var col := Color(1.0, 0.35, 0.18) if is_boss else Color(1.0, 0.32, 0.35)
				out.append({"rel": atan2(d.dot(rightv), d.dot(fwd)), "col": col, "kind": "boss" if is_boss else "enemy", "dist": dist})
	compass.blips = out

## Update the top-screen Aether Overlord Boss health & shield bar (0.12.0).
func _update_boss_bar() -> void:
	if not boss_panel:
		return
	var bosses := get_tree().get_nodes_in_group("boss")
	var active: Node = null
	for b in bosses:
		if is_instance_valid(b) and "health" in b and b.health > 0.0:
			active = b
			break
	if active == null:
		boss_panel.visible = false
		return
	boss_panel.visible = true
	if boss_name_label:
		var nm: String = str(active.display_name) if "display_name" in active else "AETHER OVERLORD"
		boss_name_label.text = "★ %s  —  HP %d / %d" % [nm, int(ceil(active.health)), int(active.max_health)]
	if boss_hp_bar:
		boss_hp_bar.max_value = maxf(float(active.max_health), 1.0)
		boss_hp_bar.value = active.health
	if boss_shield_bar:
		var smax: float = float(active.max_shield) if "max_shield" in active else 0.0
		var scur: float = float(active.shield) if "shield" in active else 0.0
		boss_shield_bar.visible = smax > 0.0
		boss_shield_bar.max_value = maxf(smax, 1.0)
		boss_shield_bar.value = scur
