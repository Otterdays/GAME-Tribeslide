extends CanvasLayer

# LOADING SCREEN — Scalable async scene loader + phased subsystem initializer (0.11.0)
#
# Architecture (built to scale to any future biome, mode, or heavy subsystem):
#   Stage 1 (0% -> 45%): Background threaded PackedScene load via ResourceLoader.
#   Stage 2 (45% -> 100%): Auto-discovers any node in the new scene implementing
#     `get_load_steps() -> Array` (each item: `{ "label": String, "weight": float, "fn": Callable }`),
#     sets `deferred_load = true` before entering the tree, and runs one step per
#     rendered frame so the loading bar, spinner, and tips stay 100% responsive.
#
# Autoload-free & headless-safe: mount onto `tree.root` via `LoadingScreen.transition_to(...)`.

const TIPS := [
	"HOLD [SHIFT] ON DOWNHILL SLOPES TO SKI — CHAIN HILLS FOR MACH SPEED",
	"SWITCH ARSENAL WITH [1] REPEATER  •  [2] SPINFUSOR  •  [3] VOLT LANCE  •  [Q] / WHEEL",
	"FIRE THE SPINFUSOR AT YOUR FEET WHILE JUMPING FOR A CLASSIC TRIBES DISC-JUMP",
	"AIM FOR DRONE OPTICS FOR 1.5×–2.0× CRITICAL DAMAGE — VOLT LANCE SHREDS V2 SHIELDS",
	"HOLD [SPACE] IN MID-AIR FOR JETPACK THRUST — REDEEM CORES WITH [TAB]",
	"DODGE INCOMING PLASMA BOLTS BY CARVING OR JETTING PERPENDICULAR TO DRONE FIRE",
]

const SCENE_WEIGHT := 0.45

var _root_ctrl: Control
var _bar: ProgressBar
var _status_label: Label
var _pct_label: Label
var _tip_label: Label
var _spinner_label: Label
var _display_progress := 0.0
var _target_progress := 0.0
var _spin_t := 0.0
var _is_busy := false

## Entry point: mounts a LoadingScreen on `tree.root`, loads `scene_path` asynchronously,
## runs any `get_load_steps()` participants frame-by-frame, then fades out smoothly.
static func transition_to(tree: SceneTree, scene_path: String, title := "DEPLOYING TO AETHER FRONTIER") -> CanvasLayer:
	if tree == null or scene_path == "":
		return null
	var existing := tree.root.get_node_or_null("LoadingScreen")
	if existing != null:
		return existing as CanvasLayer
	var script_res := load("res://scripts/loading_screen.gd")
	var screen: CanvasLayer = script_res.new()
	screen.name = "LoadingScreen"
	screen.layer = 100
	screen.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(screen)
	screen.start_transition(scene_path, title)
	return screen

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	if _root_ctrl != null:
		return
	_root_ctrl = Control.new()
	_root_ctrl.name = "Root"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var bg := TextureRect.new()
	bg.name = "BG"
	if ResourceLoader.exists("res://assets/banner.jpg"):
		bg.texture = load("res://assets/banner.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.45, 0.52, 0.65, 1.0)
	_root_ctrl.add_child(bg)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.015, 0.022, 0.042, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.add_child(center)

	var card := Panel.new()
	card.name = "Card"
	card.custom_minimum_size = Vector2(600, 230)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.04, 0.06, 0.11, 0.92)
	cs.corner_radius_top_left = 10
	cs.corner_radius_top_right = 10
	cs.corner_radius_bottom_left = 10
	cs.corner_radius_bottom_right = 10
	cs.border_width_left = 2
	cs.border_width_right = 2
	cs.border_width_top = 2
	cs.border_width_bottom = 2
	cs.border_color = Color(0.18, 0.86, 0.95, 0.72)
	cs.content_margin_left = 28
	cs.content_margin_right = 28
	cs.content_margin_top = 22
	cs.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", cs)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 26
	vbox.offset_right = -26
	vbox.offset_top = 20
	vbox.offset_bottom = -20
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var head_row := HBoxContainer.new()
	vbox.add_child(head_row)

	var title_lab := Label.new()
	title_lab.name = "TitleLabel"
	title_lab.text = "TRIBESLIDE  //  DEPLOYING TO AETHER FRONTIER"
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lab.add_theme_font_size_override("font_size", 15)
	title_lab.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0, 0.98))
	head_row.add_child(title_lab)

	_spinner_label = Label.new()
	_spinner_label.name = "SpinnerLabel"
	_spinner_label.text = "◈"
	_spinner_label.add_theme_font_size_override("font_size", 16)
	_spinner_label.add_theme_color_override("font_color", Color(0.25, 0.95, 1.0, 0.95))
	head_row.add_child(_spinner_label)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(0.2, 0.85, 0.95, 0.28)
	vbox.add_child(sep)

	var stat_row := HBoxContainer.new()
	vbox.add_child(stat_row)

	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.text = "INITIALIZING DEPLOYMENT..."
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.45, 0.92, 0.88, 0.95))
	stat_row.add_child(_status_label)

	_pct_label = Label.new()
	_pct_label.name = "PctLabel"
	_pct_label.text = "0%"
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_label.add_theme_font_size_override("font_size", 13)
	_pct_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 0.95))
	stat_row.add_child(_pct_label)

	_bar = ProgressBar.new()
	_bar.name = "ProgressBar"
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.02, 0.03, 0.06, 0.95)
	bs.corner_radius_top_left = 4
	bs.corner_radius_top_right = 4
	bs.corner_radius_bottom_left = 4
	bs.corner_radius_bottom_right = 4
	bs.border_width_left = 1
	bs.border_width_right = 1
	bs.border_width_top = 1
	bs.border_width_bottom = 1
	bs.border_color = Color(0.2, 0.4, 0.55, 0.7)
	_bar.add_theme_stylebox_override("background", bs)
	var bf := StyleBoxFlat.new()
	bf.bg_color = Color(0.2, 0.92, 0.85, 1.0)
	bf.corner_radius_top_left = 4
	bf.corner_radius_top_right = 4
	bf.corner_radius_bottom_left = 4
	bf.corner_radius_bottom_right = 4
	_bar.add_theme_stylebox_override("fill", bf)
	vbox.add_child(_bar)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	_tip_label = Label.new()
	_tip_label.name = "TipLabel"
	_tip_label.text = "TIP: " + TIPS[randi() % TIPS.size()]
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.add_theme_font_size_override("font_size", 10)
	_tip_label.add_theme_color_override("font_color", Color(0.72, 0.82, 0.94, 0.82))
	vbox.add_child(_tip_label)

func _process(delta: float) -> void:
	_spin_t += delta
	_display_progress = move_toward(_display_progress, _target_progress, maxf(delta * 1.4, absf(_target_progress - _display_progress) * delta * 8.0))
	if _bar:
		_bar.value = _display_progress * 100.0
	if _pct_label:
		_pct_label.text = "%d%%" % int(round(_display_progress * 100.0))
	if _spinner_label:
		var glyphs := ["◈", "◇", "◆", "⬡"]
		_spinner_label.text = glyphs[int(_spin_t * 6.0) % glyphs.size()]

func set_stage(progress: float, status: String) -> void:
	_target_progress = clampf(progress, 0.0, 1.0)
	if _status_label:
		_status_label.text = status

## Collects all nodes in `root` that expose `get_load_steps() -> Array`.
static func collect_load_steps(root: Node) -> Array:
	var steps: Array = []
	if root == null:
		return steps
	_collect_recursive(root, steps)
	return steps

static func _collect_recursive(node: Node, out: Array) -> void:
	if node.has_method("get_load_steps"):
		var node_steps = node.get_load_steps()
		if node_steps is Array:
			for st in node_steps:
				if st is Dictionary and st.has("fn"):
					out.append(st)
	for child in node.get_children():
		_collect_recursive(child, out)

func _mark_deferred_participants(node: Node) -> void:
	if "deferred_load" in node:
		node.deferred_load = true
	for child in node.get_children():
		_mark_deferred_participants(child)

func start_transition(scene_path: String, title: String) -> void:
	if _is_busy:
		return
	_is_busy = true
	var title_lab := find_child("TitleLabel", true, false) as Label
	if title_lab:
		title_lab.text = "TRIBESLIDE  //  %s" % title
	_run_pipeline(scene_path)

func _run_pipeline(scene_path: String) -> void:
	var tree := get_tree()
	set_stage(0.05, "REQUESTING FRONTIER SCENE...")
	# Let the loading overlay render immediately before any heavy work starts
	await tree.process_frame
	await tree.process_frame

	# Stage 1: Background threaded scene load (0.05 -> 0.45)
	var err := ResourceLoader.load_threaded_request(scene_path)
	var packed: PackedScene = null
	if err == OK:
		var prog_arr: Array = []
		while true:
			var status := ResourceLoader.load_threaded_get_status(scene_path, prog_arr)
			var p: float = float(prog_arr[0]) if prog_arr.size() > 0 else 0.0
			set_stage(0.05 + p * (SCENE_WEIGHT - 0.05), "STREAMING SCENE ASSETS...")
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				packed = ResourceLoader.load_threaded_get(scene_path) as PackedScene
				break
			elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				break
			await tree.process_frame
	if packed == null:
		packed = load(scene_path) as PackedScene
	if packed == null:
		set_stage(1.0, "LOAD FAILED — RETURNING TO MENU")
		await tree.create_timer(0.8, true, false, true).timeout
		queue_free()
		return

	set_stage(SCENE_WEIGHT, "INSTANTIATING FRONTIER...")
	await tree.process_frame

	# Pause simulation while phased world/subsystem init runs so player stays safe
	tree.paused = true
	var new_scene := packed.instantiate()
	_mark_deferred_participants(new_scene)
	var old_scene := tree.current_scene
	tree.root.add_child(new_scene)
	tree.current_scene = new_scene
	if old_scene and is_instance_valid(old_scene):
		old_scene.queue_free()
	await tree.process_frame

	# Stage 2: Execute every subsystem's phased load steps (0.45 -> 0.98)
	var steps := collect_load_steps(new_scene)
	var total_weight := 0.0
	for st in steps:
		total_weight += maxf(0.1, float(st.get("weight", 1.0)))
	if total_weight <= 0.0:
		total_weight = 1.0
	var accum := 0.0
	for st in steps:
		var lbl := str(st.get("label", "INITIALIZING..."))
		var w := maxf(0.1, float(st.get("weight", 1.0)))
		set_stage(SCENE_WEIGHT + (accum / total_weight) * (0.98 - SCENE_WEIGHT), lbl)
		await tree.process_frame
		var fn = st.get("fn")
		if fn is Callable and fn.is_valid():
			fn.call()
		accum += w
		set_stage(SCENE_WEIGHT + (accum / total_weight) * (0.98 - SCENE_WEIGHT), lbl)
		await tree.process_frame

	set_stage(1.0, "NEURAL LINK ESTABLISHED")
	_display_progress = 1.0
	if _bar:
		_bar.value = 100.0
	if _pct_label:
		_pct_label.text = "100%"
	await tree.process_frame
	tree.paused = false

	# Smooth fade-out into gameplay
	if _root_ctrl:
		var tw := create_tween()
		tw.tween_property(_root_ctrl, "modulate:a", 0.0, 0.28).set_ease(Tween.EASE_OUT)
		await tw.finished
	queue_free()
