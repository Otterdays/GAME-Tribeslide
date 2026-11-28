extends Area3D

# SLIPSTREAM GATE — high-speed magnetic accelerator ring (0.12.0)
# Flying or skiing through launches the player forward, refills jet energy,
# and builds a Slipstream Gate Chain for bonus cores.

const FX = preload("res://scripts/fx.gd")

@export var boost_speed := 26.0
@export var energy_restore := 45.0
@export var cooldown_time := 2.2
@export var ring_radius := 4.4

var _cooldown := 0.0
var _outer_ring: MeshInstance3D = null
var _inner_ring: MeshInstance3D = null
var _field_disc: MeshInstance3D = null
var _gate_light: OmniLight3D = null
var _outer_mat: StandardMaterial3D = null
var _inner_mat: StandardMaterial3D = null
var _field_mat: StandardMaterial3D = null

func _ready() -> void:
	add_to_group("boost_gate")
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	monitorable = false
	_build_visuals()
	body_entered.connect(_on_body_entered)

func _build_visuals() -> void:
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = ring_radius * 1.05
	cs.shape = sph
	add_child(cs)

	# Outer titanium-cyan accelerator torus
	_outer_ring = MeshInstance3D.new()
	_outer_ring.name = "OuterRing"
	var ot := TorusMesh.new()
	ot.inner_radius = ring_radius - 0.34
	ot.outer_radius = ring_radius
	ot.rings = 32
	ot.ring_segments = 14
	_outer_ring.mesh = ot
	_outer_ring.rotation.x = PI * 0.5
	_outer_mat = StandardMaterial3D.new()
	_outer_mat.albedo_color = Color(0.10, 0.16, 0.24)
	_outer_mat.metallic = 0.85
	_outer_mat.roughness = 0.22
	_outer_mat.emission_enabled = true
	_outer_mat.emission = Color(0.18, 0.92, 1.0)
	_outer_mat.emission_energy_multiplier = 2.4
	_outer_ring.material_override = _outer_mat
	add_child(_outer_ring)

	# Inner spinning emerald plasma ring
	_inner_ring = MeshInstance3D.new()
	_inner_ring.name = "InnerRing"
	var it := TorusMesh.new()
	it.inner_radius = ring_radius - 0.72
	it.outer_radius = ring_radius - 0.54
	it.rings = 28
	it.ring_segments = 10
	_inner_ring.mesh = it
	_inner_ring.rotation.x = PI * 0.5
	_inner_mat = StandardMaterial3D.new()
	_inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_inner_mat.albedo_color = Color(0.35, 1.0, 0.82)
	_inner_mat.emission_enabled = true
	_inner_mat.emission = Color(0.30, 1.0, 0.78)
	_inner_mat.emission_energy_multiplier = 3.2
	_inner_ring.material_override = _inner_mat
	add_child(_inner_ring)

	# Translucent slipstream energy aperture
	_field_disc = MeshInstance3D.new()
	_field_disc.name = "FieldDisc"
	var dm := CylinderMesh.new()
	dm.top_radius = ring_radius - 0.75
	dm.bottom_radius = ring_radius - 0.75
	dm.height = 0.06
	dm.radial_segments = 24
	_field_disc.mesh = dm
	_field_disc.rotation.x = PI * 0.5
	_field_mat = StandardMaterial3D.new()
	_field_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_field_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_field_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_field_mat.albedo_color = Color(0.20, 0.92, 1.0, 0.14)
	_field_mat.emission_enabled = true
	_field_mat.emission = Color(0.20, 0.92, 1.0)
	_field_mat.emission_energy_multiplier = 1.6
	_field_disc.material_override = _field_mat
	_field_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_field_disc)

	# 4 structural magnetic pylons around the ring perimeter
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.14, 0.18, 0.25)
	pmat.metallic = 0.9
	pmat.roughness = 0.3
	for k in 4:
		var ang := float(k) * (PI * 0.5) + PI * 0.25
		var pylon := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.45, 0.95, 0.65)
		pylon.mesh = bm
		pylon.material_override = pmat
		pylon.position = Vector3(cos(ang) * ring_radius, sin(ang) * ring_radius, 0.0)
		pylon.rotation.z = ang - PI * 0.5
		add_child(pylon)

	_gate_light = OmniLight3D.new()
	_gate_light.name = "GateLight"
	_gate_light.light_color = Color(0.25, 0.95, 1.0)
	_gate_light.light_energy = 2.6
	_gate_light.omni_range = 16.0
	_gate_light.shadow_enabled = false
	add_child(_gate_light)

func _process(delta: float) -> void:
	if _outer_ring:
		_outer_ring.rotate_y(0.65 * delta)
	if _inner_ring:
		_inner_ring.rotate_y(-1.9 * delta)
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
		var ready_t: float = 1.0 - (_cooldown / maxf(cooldown_time, 0.01))
		if _outer_mat:
			_outer_mat.emission_energy_multiplier = lerpf(0.5, 2.4, ready_t)
		if _inner_mat:
			_inner_mat.emission_energy_multiplier = lerpf(0.6, 3.2, ready_t)
		if _field_mat:
			_field_mat.albedo_color.a = lerpf(0.02, 0.14, ready_t)
		if _gate_light:
			_gate_light.light_energy = lerpf(0.5, 2.6, ready_t)

func _on_body_entered(body: Node) -> void:
	if _cooldown > 0.0:
		return
	if not body.is_in_group("player"):
		return
	_cooldown = cooldown_time
	var gate_fwd := -global_transform.basis.z
	gate_fwd.y = 0.0
	if gate_fwd.length_squared() < 0.001:
		gate_fwd = Vector3.FORWARD
	else:
		gate_fwd = gate_fwd.normalized()
	if body.has_method("apply_slipstream_boost"):
		body.apply_slipstream_boost(gate_fwd, global_position, boost_speed, energy_restore)
