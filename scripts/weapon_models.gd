extends RefCounted

# WEAPON MODELS — Independent procedural 3D viewmodels & third-person models
# for the Aether Spinfusor (slot 2) and Volt Lance (slot 3).
# Slot 1 (Aether Repeater) lives in scenes/player.tscn so all legacy viewmodel
# contracts remain intact. Zero autoloads, headless-safe.

static func _mat(albedo: Color, metallic: float, roughness: float,
		emission := Color(0, 0, 0, 0), energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

static func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3,
		mat: Material, rot := Vector3.ZERO, shadows := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _add_cyl(parent: Node3D, node_name: String, r_top: float, r_bot: float,
		height: float, pos: Vector3, mat: Material, rot := Vector3.ZERO,
		segs := 16, shadows := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _add_torus(parent: Node3D, node_name: String, inner_r: float, outer_r: float,
		pos: Vector3, mat: Material, rot := Vector3.ZERO, shadows := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 18
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Slot 2: Aether Spinfusor — wide Tribes-style magnetic disc launcher with a
## live spinning emerald/cyan energy disc visible inside the split front forks.
static func build_spinfusor(third_person: bool = false) -> Dictionary:
	var root := Node3D.new()
	root.name = "SpinfusorTP" if third_person else "SpinfusorModel"
	var sh := third_person

	var hull_mat := _mat(Color(0.15, 0.21, 0.24), 0.78, 0.30)
	var dark_mat := _mat(Color(0.045, 0.065, 0.08), 0.36, 0.55)
	var steel_mat := _mat(Color(0.28, 0.35, 0.38), 0.90, 0.22)
	var accent_mat := _mat(Color(0.12, 0.85, 0.62), 0.35, 0.22, Color(0.22, 1.0, 0.72), 2.4)
	var heat_mat := _mat(Color(0.10, 0.24, 0.20), 0.55, 0.35, Color(0.25, 1.0, 0.72), 1.0)
	var disc_mat := _mat(Color(0.35, 1.0, 0.82), 0.20, 0.15, Color(0.25, 1.0, 0.74), 3.4)

	# Heavy wide receiver housing & rear shoulder brace
	_add_box(root, "SpinfusorReceiver", Vector3(0.28, 0.145, 0.30), Vector3(0, -0.055, -0.09), hull_mat, Vector3.ZERO, sh)
	_add_box(root, "SpinfusorTopDeck", Vector3(0.24, 0.032, 0.26), Vector3(0, 0.025, -0.10), steel_mat, Vector3.ZERO, sh)
	_add_box(root, "SpinfusorStock", Vector3(0.14, 0.14, 0.22), Vector3(0, -0.075, 0.14), dark_mat, Vector3.ZERO, sh)
	_add_box(root, "SpinfusorButt", Vector3(0.17, 0.20, 0.055), Vector3(0, -0.10, 0.24), steel_mat, Vector3.ZERO, sh)
	_add_box(root, "SpinfusorGrip", Vector3(0.09, 0.20, 0.105), Vector3(0, -0.205, 0.02), dark_mat, Vector3(0.26, 0, 0), sh)

	# Twin wide forward magnetic launch forks (open center channel for the disc!)
	_add_box(root, "ForkLeft", Vector3(0.072, 0.115, 0.38), Vector3(-0.125, -0.042, -0.40), hull_mat, Vector3.ZERO, sh)
	_add_box(root, "ForkRight", Vector3(0.072, 0.115, 0.38), Vector3(0.125, -0.042, -0.40), hull_mat, Vector3.ZERO, sh)
	_add_box(root, "ForkTipLeft", Vector3(0.056, 0.085, 0.08), Vector3(-0.132, -0.042, -0.60), steel_mat, Vector3(0, 0.16, 0), sh)
	_add_box(root, "ForkTipRight", Vector3(0.056, 0.085, 0.08), Vector3(0.132, -0.042, -0.60), steel_mat, Vector3(0, -0.16, 0), sh)
	# Lower bridge uniting the launch forks underneath the spinning disc
	_add_box(root, "ForkBridge", Vector3(0.26, 0.036, 0.34), Vector3(0, -0.115, -0.38), dark_mat, Vector3.ZERO, sh)

	# Glowing inner magnetic acceleration rails
	_add_box(root, "RailGlowL", Vector3(0.014, 0.024, 0.36), Vector3(-0.086, -0.036, -0.40), accent_mat, Vector3.ZERO, false)
	_add_box(root, "RailGlowR", Vector3(0.014, 0.024, 0.36), Vector3(0.086, -0.036, -0.40), accent_mat, Vector3.ZERO, false)

	# Underslung gyroscopic capacitor drum + emerald core bands
	_add_cyl(root, "CapacitorDrum", 0.078, 0.078, 0.24, Vector3(0, -0.185, -0.24), dark_mat, Vector3(0, 0, PI * 0.5), 16, sh)
	_add_cyl(root, "CapacitorBandL", 0.084, 0.084, 0.024, Vector3(-0.07, -0.185, -0.24), steel_mat, Vector3(0, 0, PI * 0.5), 16, sh)
	_add_cyl(root, "CapacitorBandR", 0.084, 0.084, 0.024, Vector3(0.07, -0.185, -0.24), steel_mat, Vector3(0, 0, PI * 0.5), 16, sh)
	_add_cyl(root, "CapacitorCore", 0.082, 0.082, 0.032, Vector3(0, -0.185, -0.24), accent_mat, Vector3(0, 0, PI * 0.5), 16, false)

	# Heat-reactive side vent strips & rear stabilizer fins
	_add_box(root, "SpinfusorVentL", Vector3(0.018, 0.055, 0.20), Vector3(-0.148, -0.048, -0.12), heat_mat, Vector3.ZERO, false)
	_add_box(root, "SpinfusorVentR", Vector3(0.018, 0.055, 0.20), Vector3(0.148, -0.048, -0.12), heat_mat, Vector3.ZERO, false)
	_add_box(root, "StabilizerFinL", Vector3(0.09, 0.018, 0.18), Vector3(-0.175, -0.025, -0.04), steel_mat, Vector3(0, 0, 0.28), sh)
	_add_box(root, "StabilizerFinR", Vector3(0.09, 0.018, 0.18), Vector3(0.175, -0.025, -0.04), steel_mat, Vector3(0, 0, -0.28), sh)

	# Open circular launch ring sight on top
	_add_torus(root, "LaunchSightRing", 0.026, 0.036, Vector3(0, 0.072, -0.16), steel_mat, Vector3(PI * 0.5, 0, 0), sh)
	_add_box(root, "LaunchSightPip", Vector3(0.008, 0.008, 0.008), Vector3(0, 0.072, -0.16), accent_mat, Vector3.ZERO, false)

	# Live spinning energy disc seated in the launch channel
	var disc_pivot := Node3D.new()
	disc_pivot.name = "SpinfusorDisc"
	disc_pivot.position = Vector3(0, -0.036, -0.41)
	root.add_child(disc_pivot)
	_add_cyl(disc_pivot, "DiscCore", 0.068, 0.068, 0.014, Vector3.ZERO, disc_mat, Vector3.ZERO, 18, false)
	_add_torus(disc_pivot, "DiscRim", 0.052, 0.078, Vector3.ZERO, accent_mat, Vector3.ZERO, false)
	_add_box(disc_pivot, "DiscSpokeA", Vector3(0.135, 0.018, 0.014), Vector3.ZERO, steel_mat, Vector3.ZERO, false)
	_add_box(disc_pivot, "DiscSpokeB", Vector3(0.014, 0.018, 0.135), Vector3.ZERO, steel_mat, Vector3.ZERO, false)

	if third_person:
		root.position = Vector3(0, 0.02, -0.16)
		root.scale = Vector3(1.12, 1.12, 1.12)

	return {
		"root": root,
		"disc": disc_pivot,
		"heat_mat": heat_mat,
		"accent_mat": accent_mat,
	}

## Slot 3: Volt Lance — sleek, long-barrel piercing sniper railgun with twin
## electromagnetic accelerator rails, 5 gold induction coils, and rail scope.
static func build_railgun(third_person: bool = false) -> Dictionary:
	var root := Node3D.new()
	root.name = "RailgunTP" if third_person else "RailgunModel"
	var sh := third_person

	var body_mat := _mat(Color(0.11, 0.13, 0.18), 0.82, 0.26)
	var carbon_mat := _mat(Color(0.04, 0.045, 0.065), 0.38, 0.50)
	var titanium_mat := _mat(Color(0.32, 0.34, 0.40), 0.92, 0.20)
	var gold_mat := _mat(Color(0.95, 0.78, 0.22), 0.85, 0.22, Color(1.0, 0.84, 0.26), 2.3)
	var core_mat := _mat(Color(1.0, 0.92, 0.52), 0.25, 0.18, Color(1.0, 0.88, 0.32), 2.8)
	var heat_mat := _mat(Color(0.24, 0.18, 0.06), 0.60, 0.30, Color(1.0, 0.82, 0.24), 1.0)
	var lens_mat := _mat(Color(0.18, 0.75, 0.95), 0.15, 0.08, Color(0.25, 0.92, 1.0), 2.4)

	# Sleek narrow high-tech receiver & precision skeletonized stock
	_add_box(root, "LanceReceiver", Vector3(0.145, 0.125, 0.36), Vector3(0, -0.055, -0.10), body_mat, Vector3.ZERO, sh)
	_add_box(root, "LanceUpperSpine", Vector3(0.11, 0.032, 0.38), Vector3(0, 0.018, -0.14), titanium_mat, Vector3.ZERO, sh)
	_add_box(root, "LanceStockTop", Vector3(0.085, 0.048, 0.26), Vector3(0, -0.025, 0.16), body_mat, Vector3.ZERO, sh)
	_add_box(root, "LanceStockBot", Vector3(0.065, 0.032, 0.24), Vector3(0, -0.115, 0.16), carbon_mat, Vector3(0.14, 0, 0), sh)
	_add_box(root, "LanceButt", Vector3(0.10, 0.165, 0.048), Vector3(0, -0.075, 0.28), carbon_mat, Vector3.ZERO, sh)
	_add_box(root, "LanceGrip", Vector3(0.078, 0.19, 0.095), Vector3(0, -0.195, 0.02), carbon_mat, Vector3(0.24, 0, 0), sh)

	# High-voltage underslung battery cell
	_add_box(root, "VoltBattery", Vector3(0.11, 0.12, 0.18), Vector3(0, -0.165, -0.16), carbon_mat, Vector3.ZERO, sh)
	_add_box(root, "VoltBatteryGlow", Vector3(0.116, 0.035, 0.14), Vector3(0, -0.165, -0.16), gold_mat, Vector3.ZERO, false)

	# Long twin parallel electromagnetic accelerator rails (upper + lower prongs)
	_add_box(root, "AccelRailTop", Vector3(0.068, 0.034, 0.56), Vector3(0, 0.002, -0.54), titanium_mat, Vector3.ZERO, sh)
	_add_box(root, "AccelRailBot", Vector3(0.068, 0.034, 0.56), Vector3(0, -0.088, -0.54), titanium_mat, Vector3.ZERO, sh)
	_add_box(root, "RailShroudL", Vector3(0.018, 0.078, 0.28), Vector3(-0.076, -0.043, -0.34), body_mat, Vector3.ZERO, sh)
	_add_box(root, "RailShroudR", Vector3(0.018, 0.078, 0.28), Vector3(0.076, -0.043, -0.34), body_mat, Vector3.ZERO, sh)

	# Open glowing plasma acceleration core channel between rails
	_add_box(root, "CoreChannel", Vector3(0.024, 0.026, 0.54), Vector3(0, -0.043, -0.53), core_mat, Vector3.ZERO, false)

	# 5 gold-amber induction coils spaced along the accelerator rails
	var coils: Array = []
	for i in 5:
		var z_pos: float = -0.34 - float(i) * 0.105
		var coil := _add_box(root, "InductionCoil%d" % i, Vector3(0.092, 0.118, 0.022),
			Vector3(0, -0.043, z_pos), gold_mat, Vector3.ZERO, false)
		coils.append(coil)

	# Precision elevated sniper rail scope
	_add_box(root, "ScopeMountF", Vector3(0.034, 0.048, 0.032), Vector3(0, 0.052, -0.22), titanium_mat, Vector3.ZERO, sh)
	_add_box(root, "ScopeMountR", Vector3(0.034, 0.048, 0.032), Vector3(0, 0.052, -0.05), titanium_mat, Vector3.ZERO, sh)
	_add_cyl(root, "ScopeTube", 0.032, 0.028, 0.28, Vector3(0, 0.088, -0.14), carbon_mat, Vector3(PI * 0.5, 0, 0), 16, sh)
	_add_cyl(root, "ScopeBell", 0.042, 0.032, 0.065, Vector3(0, 0.088, -0.29), body_mat, Vector3(PI * 0.5, 0, 0), 16, sh)
	_add_cyl(root, "ScopeLensFront", 0.034, 0.034, 0.01, Vector3(0, 0.088, -0.324), lens_mat, Vector3(PI * 0.5, 0, 0), 16, false)
	_add_cyl(root, "ScopeLensRear", 0.022, 0.022, 0.01, Vector3(0, 0.088, 0.002), gold_mat, Vector3(PI * 0.5, 0, 0), 16, false)

	# Dual side heat-sink fins
	_add_box(root, "LanceHeatL", Vector3(0.016, 0.046, 0.22), Vector3(-0.084, -0.055, -0.12), heat_mat, Vector3.ZERO, false)
	_add_box(root, "LanceHeatR", Vector3(0.016, 0.046, 0.22), Vector3(0.084, -0.055, -0.12), heat_mat, Vector3.ZERO, false)

	if third_person:
		root.position = Vector3(0, 0.02, -0.16)
		root.scale = Vector3(1.12, 1.12, 1.12)

	return {
		"root": root,
		"coils": coils,
		"core_mat": core_mat,
		"heat_mat": heat_mat,
	}
