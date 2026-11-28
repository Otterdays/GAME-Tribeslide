extends Area3D

# COMBAT PICKUP — magnetic high-speed collectible with Borderlands loot beam (0.13.0)
# Types: "medkit" (+35 HP), "armor_cell" (+40 Armor + instant recharge),
#        "overdrive" (8s +40% dmg & -50% heat), "armor_mod" (upgradeable ArmorSpec).
# Autoload-free, headless-safe.

const FX = preload("res://scripts/fx.gd")
const ArmorSpec = preload("res://scripts/armor_spec.gd")

const PICKUP_DEFS := {
	"medkit": {"label": "MED-CELL", "color": Color(0.22, 1.0, 0.55), "beam_h": 4.2},
	"armor_cell": {"label": "ARMOR CELL", "color": Color(0.25, 0.85, 1.0), "beam_h": 4.2},
	"overdrive": {"label": "OVERDRIVE", "color": Color(1.0, 0.78, 0.22), "beam_h": 5.2},
	"armor_mod": {"label": "ARMOR CORE", "color": Color(0.75, 0.45, 1.0), "beam_h": 7.5},
}

var kind := "medkit"
var armor_payload: Dictionary = {}
var respawn_delay := 0.0   # >0 for world supply pods, 0 for one-shot enemy drops
var lifetime := 45.0       # despawn timer for enemy drops (ignored if respawn_delay > 0)
var magnet_radius := 8.0
var magnet_speed := 28.0

var _base_pos := Vector3.ZERO
var _age := 0.0
var _collected := false
var _visual_root: Node3D = null
var _player: Node3D = null

func setup(p_kind: String, p_pos: Vector3, p_respawn := 0.0, p_armor_spec: Dictionary = {}) -> void:
	kind = p_kind if PICKUP_DEFS.has(p_kind) else "medkit"
	respawn_delay = p_respawn
	armor_payload = p_armor_spec.duplicate(true) if not p_armor_spec.is_empty() else {}
	_base_pos = p_pos
	if is_inside_tree():
		global_position = p_pos
	else:
		position = p_pos
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	monitorable = false
	_build_visual()

func _ready() -> void:
	if _visual_root == null:
		_build_visual()
	body_entered.connect(_on_body_entered)

func _accent_color() -> Color:
	if kind == "armor_mod" and not armor_payload.is_empty():
		return ArmorSpec.rarity_color(str(armor_payload.get("rarity", "rare")))
	return PICKUP_DEFS[kind]["color"]

func _build_visual() -> void:
	if _visual_root != null:
		return
	var col := _accent_color()
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.85
	cs.shape = sph
	add_child(cs)

	_visual_root = Node3D.new()
	_visual_root.name = "Visual"
	add_child(_visual_root)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.lerp(Color.WHITE, 0.25)
	mat.metallic = 0.65
	mat.roughness = 0.22
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.6

	var core := MeshInstance3D.new()
	core.name = "CoreMesh"
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "medkit":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.68, 0.24, 0.24)
		core.mesh = bm
		core.material_override = mat
		var cross := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.24, 0.68, 0.24)
		cross.mesh = bm2
		cross.material_override = mat
		core.add_child(cross)
	elif kind == "armor_cell" or kind == "armor_mod":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42 if kind == "armor_mod" else 0.34
		cyl.bottom_radius = cyl.top_radius
		cyl.height = 0.16
		cyl.radial_segments = 6
		core.mesh = cyl
		core.rotation.x = PI * 0.5
		core.material_override = mat
	else:
		var pm := PrismMesh.new()
		pm.size = Vector3(0.55, 0.85, 0.55)
		core.mesh = pm
		core.material_override = mat
	_visual_root.add_child(core)

	# Outer orbiting ring
	var ring := MeshInstance3D.new()
	ring.name = "HaloRing"
	var tor := TorusMesh.new()
	tor.inner_radius = 0.48
	tor.outer_radius = 0.54
	tor.rings = 16
	tor.ring_segments = 8
	ring.mesh = tor
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(ring)

	# Vertical Borderlands-style loot beam for readability at skiing speeds
	var beam := MeshInstance3D.new()
	beam.name = "LootBeam"
	var beam_h: float = float(PICKUP_DEFS[kind]["beam_h"])
	var bc := CylinderMesh.new()
	bc.top_radius = 0.04
	bc.bottom_radius = 0.14
	bc.height = beam_h
	bc.radial_segments = 8
	beam.mesh = bc
	beam.position = Vector3(0.0, beam_h * 0.5 - 0.3, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.28)
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 2.6
	bmat.disable_receive_shadows = true
	beam.material_override = bmat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(beam)

	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 2.2
	light.omni_range = 6.5
	light.shadow_enabled = false
	_visual_root.add_child(light)

func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	if respawn_delay <= 0.0 and _age >= lifetime:
		queue_free()
		return
	if _visual_root:
		_visual_root.rotation.y += delta * 2.4
		_visual_root.position.y = sin(_age * 3.2) * 0.22
	# Gentle magnetic pull toward nearby player so pickups feel effortless at Mach speed
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player and is_instance_valid(_player) and not ("is_dead" in _player and _player.is_dead):
		var target := _player.global_position + Vector3(0.0, 0.9, 0.0)
		var dist := global_position.distance_to(target)
		if dist < magnet_radius:
			var pull := (target - global_position).normalized()
			global_position += pull * magnet_speed * delta
			if dist < 1.9:
				_collect(_player)

func _on_body_entered(body: Node) -> void:
	if _collected or body == null or not body.is_in_group("player"):
		return
	_collect(body)

func _collect(player_node: Node) -> void:
	if _collected:
		return
	var applied := false
	if player_node.has_method("apply_combat_pickup"):
		applied = bool(player_node.apply_combat_pickup(kind, armor_payload))
	if not applied:
		return
	_collected = true
	var root := get_tree().current_scene as Node3D
	var col := _accent_color()
	if root:
		FX.particle_burst(root, global_position, Vector3.UP, 16,
			col.lerp(Color.WHITE, 0.35), Color(col.r, col.g, col.b, 0.0),
			2.5, 7.5, 0.05, 0.12, 0.45, -3.5, 75.0)
	if respawn_delay > 0.0:
		visible = false
		set_deferred("monitoring", false)
		var tw := create_tween()
		tw.tween_interval(respawn_delay)
		tw.tween_callback(_respawn)
	else:
		queue_free()

func _respawn() -> void:
	_collected = false
	_age = 0.0
	if is_inside_tree():
		global_position = _base_pos
	visible = true
	monitoring = true
