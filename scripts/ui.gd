extends CanvasLayer

# HUD + Redeem Menu — totally code-built so no tscn dependency pain

var health_bar: ProgressBar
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

# for hit flash
var flash_rect: ColorRect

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

func _build_hud():
	# root container
	# Health + Energy top left
	var top_left = VBoxContainer.new()
	top_left.position = Vector2(18,18)
	top_left.size = Vector2(290, 90)
	top_left.add_theme_constant_override("separation", 6)
	add_child(top_left)

	var title = Label.new()
	title.text = "TRIBESLIDE // AETHER FRONTIER"
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.6,0.7,0.9,0.9))
	title.add_theme_color_override("font_shadow_color", Color(0,0,0,0.8))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 1)
	top_left.add_child(title)

	health_bar = ProgressBar.new()
	health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_bar.custom_minimum_size = Vector2(290, 16)
	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false
	var hs = StyleBoxFlat.new()
	hs.bg_color = Color(0.05,0.05,0.08,0.9)
	hs.corner_radius_top_left = 3
	hs.corner_radius_top_right = 3
	hs.corner_radius_bottom_left = 3
	hs.corner_radius_bottom_right = 3
	hs.border_width_left = 1
	hs.border_width_right = 1
	hs.border_width_top = 1
	hs.border_width_bottom = 1
	hs.border_color = Color(0.2,0.25,0.35,0.8)
	health_bar.add_theme_stylebox_override("background", hs)
	var hf = StyleBoxFlat.new()
	hf.bg_color = Color(1,0.25,0.35)
	hf.corner_radius_top_left = 3
	hf.corner_radius_top_right = 3
	hf.corner_radius_bottom_left = 3
	hf.corner_radius_bottom_right = 3
	health_bar.add_theme_stylebox_override("fill", hf)
	top_left.add_child(health_bar)

	var h_label = Label.new()
	h_label.name = "HLabel"
	h_label.text = "HP 100 / 100"
	h_label.add_theme_font_size_override("font_size", 9)
	h_label.add_theme_color_override("font_color", Color(1,1,1,0.9))
	top_left.add_child(h_label)

	energy_bar = ProgressBar.new()
	energy_bar.custom_minimum_size = Vector2(290, 10)
	energy_bar.max_value = 100
	energy_bar.value = 100
	energy_bar.show_percentage = false
	var es = StyleBoxFlat.new()
	es.bg_color = Color(0.05,0.05,0.08,0.9)
	es.corner_radius_top_left = 2
	es.corner_radius_top_right = 2
	es.corner_radius_bottom_left = 2
	es.corner_radius_bottom_right = 2
	energy_bar.add_theme_stylebox_override("background", es)
	var ef = StyleBoxFlat.new()
	ef.bg_color = Color(0.2,0.9,1)
	ef.corner_radius_top_left = 2
	ef.corner_radius_top_right = 2
	ef.corner_radius_bottom_left = 2
	ef.corner_radius_bottom_right = 2
	energy_bar.add_theme_stylebox_override("fill", ef)
	top_left.add_child(energy_bar)
	var e_label = Label.new()
	e_label.text = "JET ENERGY"
	e_label.add_theme_font_size_override("font_size", 8)
	e_label.add_theme_color_override("font_color", Color(0.5,0.9,1,0.8))
	top_left.add_child(e_label)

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
	var sl2 = Label.new()
	sl2.text = "SKI TO BUILD SPEED — CHAIN HILLS"
	sl2.position = Vector2(500, 708)
	sl2.size = Vector2(280, 12)
	sl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl2.add_theme_font_size_override("font_size", 8)
	sl2.add_theme_color_override("font_color", Color(0.6,0.7,0.9,0.6))
	add_child(sl2)

	# Crosshair
	crosshair = Control.new()
	crosshair.size = Vector2(24,24)
	crosshair.position = Vector2(628, 348) # center ~1280x720
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crosshair)
	# draw via custom
	crosshair.set_script(preload("res://scripts/crosshair_draw.gd"))
	# fallback if fails: manual labels
	if not crosshair.has_method("queue_redraw"):
		var cl = Label.new()
		cl.text = "+"
		cl.position = Vector2(8,4)
		crosshair.add_child(cl)

	# Ammo Panel — Borderlands-style bottom-right with neon cyan/accent orange
	ammo_panel = Panel.new()
	ammo_panel.name = "AmmoPanel"
	ammo_panel.custom_minimum_size = Vector2(160, 42)
	ammo_panel.position = Vector2(1080, 560)
	var aps = StyleBoxFlat.new()
	aps.bg_color = Color(0.06, 0.08, 0.14, 0.88)
	aps.corner_radius_top_left = 6
	aps.corner_radius_top_right = 6
	aps.corner_radius_bottom_left = 6
	aps.corner_radius_bottom_right = 6
	aps.border_width_left = 2
	aps.border_width_right = 2
	aps.border_width_top = 2
	aps.border_width_bottom = 2
	aps.border_color = Color(0.1, 0.7, 0.95, 0.95)
	ammo_panel.add_theme_stylebox_override("panel", aps)
	add_child(ammo_panel)

	var ammo_box = VBoxContainer.new()
	ammo_box.position = Vector2(8, 4)
	ammo_box.size = Vector2(144, 34)
	ammo_panel.add_child(ammo_box)

	var ammo_title = Label.new()
	ammo_title.text = "AETHER REPEATER"
	ammo_title.add_theme_font_size_override("font_size", 10)
	ammo_title.add_theme_color_override("font_color", Color(0.95, 0.55, 0.15, 0.95))
	ammo_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	ammo_title.add_theme_constant_override("shadow_offset_x", 1)
	ammo_title.add_theme_constant_override("shadow_offset_y", 1)
	ammo_box.add_child(ammo_title)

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
	ammo_label.add_theme_font_size_override("font_size", 12)
	ammo_label.add_theme_color_override("font_color", Color(0.2, 0.9, 0.95, 0.95))
	ammo_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	ammo_label.add_theme_constant_override("shadow_offset_x", 1)
	ammo_row.add_child(ammo_label)

	# Sub-label: "INFINITE LASER"
	var ammo_sub = Label.new()
	ammo_sub.text = "INFINITE LASER  •  NO RELOAD"
	ammo_sub.add_theme_font_size_override("font_size", 7)
	ammo_sub.add_theme_color_override("font_color", Color(0.5, 0.8, 0.7, 0.7))
	ammo_box.add_child(ammo_sub)

	# Hit flash
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1,0.2,0.2,0)
	flash_rect.size = Vector2(1280,720)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash_rect)
	move_child(flash_rect, 0)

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
	var vp_size = get_viewport().get_visible_rect().size
	# keep panels responsive? adjust positions if needed
	if cores_label:
		var br = cores_label.get_parent()
		if br:
			br.position = Vector2(vp_size.x - 198, vp_size.y - 58)
	if speed_label:
		speed_label.position = Vector2(vp_size.x*0.5 - 140, vp_size.y - 62)
		# Also find its subtitle
		var sub = speed_label.get_parent().find_child("Label", false, false)
	# update live data
	if player:
		var flat = Vector3(player.velocity.x,0,player.velocity.z).length()
		# Tribes KPH = speed * 3.6 (?) use m/s *3.6 = KPH, but make it juicy *3.2? Use 5.2 for hype
		var kph = int(flat * 5.8)
		speed_label.text = "%d KPH" % kph
		if flat > 32:
			speed_label.add_theme_color_override("font_color", Color(0.4,1,0.7))
		elif flat > 20:
			speed_label.add_theme_color_override("font_color", Color(1,0.95,0.4))
		else:
			speed_label.add_theme_color_override("font_color", Color(1,1,1,0.92))
		energy_bar.value = player.energy
		# health lerp
		health_bar.value = lerp(health_bar.value, player.health, 8*delta)
		# center crosshair
		if crosshair:
			crosshair.position = vp_size*0.5 - crosshair.size*0.5
		if flash_rect:
			flash_rect.size = vp_size
	# Ammo panel responsive position
	if ammo_panel:
		ammo_panel.position = Vector2(vp_size.x - 175, vp_size.y - 75)
	# recenter redeem
	if redeem_panel:
		redeem_panel.position = vp_size*0.5 - redeem_panel.size*0.5
	var death = get_node_or_null("DeathPanel")
	if death:
		death.position = vp_size*0.5 - death.size*0.5
	# input heal near shrine with E
	if not is_open and Input.is_action_just_pressed("interact"):
		_try_heal()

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
	_refresh_redeem()

func hit_flash():
	if not flash_rect: return
	flash_rect.color = Color(1,0.15,0.15,0.38)
	var tw = create_tween()
	tw.tween_property(flash_rect, "color", Color(1,0.15,0.15,0), 0.28)

func show_msg(txt, col=Color(1,1,1)):
	if not msg_label: return
	msg_label.text = txt
	msg_label.add_theme_color_override("font_color", col)
	msg_label.modulate.a = 1
	var tw = create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(msg_label, "modulate:a", 0, 0.6)

func toggle_redeem():
	# don't allow redeem when paused (pause menu takes input)
	if get_tree().paused:
		return
	is_open = !is_open
	redeem_panel.visible = is_open
	if is_open:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_refresh_redeem()
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func is_redeem_open():
	return is_open

func show_death():
	var d = get_node_or_null("DeathPanel")
	if d: d.visible = true

func hide_death():
	var d = get_node_or_null("DeathPanel")
	if d: d.visible = false

func update_ammo(current: int, max_ammo: int):
	ammo_current = current
	ammo_max = max_ammo
	if ammo_label:
		ammo_label.text = "%d / %d" % [current, max_ammo]
