extends RefCounted

# ─────────────────────────────────────────────────────────────────────────────
# WorldProps — sculpted frontier geology & architecture builders (0.12.1–0.12.2)
# Static + autoload-free so world.gd and headless tests can preload it cleanly.
# ─────────────────────────────────────────────────────────────────────────────

## Snow-dusted alpine basalt shader so boulders & crags sit organically in snow (0.12.2).
const CRAG_SHADER := """
shader_type spatial;

uniform vec3 rock_dark : source_color = vec3(0.16, 0.19, 0.25);
uniform vec3 rock_light : source_color = vec3(0.32, 0.36, 0.44);
uniform vec3 snow_cap : source_color = vec3(0.84, 0.90, 0.97);
uniform float snow_amount : hint_range(0.0, 1.0) = 0.72;

varying vec3 v_wpos;
varying vec3 v_wnorm;
varying vec3 v_col;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_col = COLOR.rgb;
}

void fragment() {
	vec3 wn = normalize(v_wnorm);
	float strata = sin(v_wpos.y * 3.1 + n2(v_wpos.xz * 0.45) * 3.5) * 0.5 + 0.5;
	float grain = n2(v_wpos.xz * 2.2 + v_wpos.y * 1.4);
	vec3 rock = mix(rock_dark, rock_light, strata * 0.65 + grain * 0.35);
	// Wind-drifted snow accumulates on upward-facing rock facets
	float snow_mask = smoothstep(0.42, 0.78, wn.y + (grain - 0.5) * 0.22) * snow_amount;
	vec3 col = mix(rock, snow_cap, snow_mask);
	ALBEDO = col * mix(vec3(1.0), v_col, 0.35);
	ROUGHNESS = mix(0.88, 0.62, snow_mask);
	METALLIC = mix(0.10, 0.0, snow_mask);
}
"""

static var _crag_shader: Shader = null

static func make_crag_material(snow_amount := 0.72) -> ShaderMaterial:
	if _crag_shader == null:
		_crag_shader = Shader.new()
		_crag_shader.code = CRAG_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _crag_shader
	mat.set_shader_parameter("snow_amount", snow_amount)
	return mat

## Irregular jagged glacial ice plate mesh (replaces round cookie-cutter cylinders, 0.12.2).
static func make_ice_patch_mesh(seed_val := 7100, radius := 3.2) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var segs := 11
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.append(Vector3(0.0, 0.04, 0.0))
	norms.append(Vector3.UP)
	uvs.append(Vector2(0.5, 0.5))
	for i in segs:
		var ang := (float(i) / float(segs)) * TAU
		var r := radius * rng.randf_range(0.55, 1.18)
		verts.append(Vector3(cos(ang) * r, -0.02, sin(ang) * r))
		norms.append(Vector3.UP)
		uvs.append(Vector2(0.5 + cos(ang) * 0.5, 0.5 + sin(ang) * 0.5))
	for i in segs:
		idx.append(0)
		idx.append(1 + i)
		idx.append(1 + ((i + 1) % segs))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

## Procedural faceted alpine crag / boulder ArrayMesh (replaces smooth spheres).
static func make_crag_mesh(seed_val: int, radius: float, height_scale := 1.0,
		radial_segs := 9, rings := 5) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0 * height_scale
	sphere.radial_segments = radial_segs
	sphere.rings = rings
	var src := sphere.get_mesh_arrays()
	var s_verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var s_uvs: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var s_idx = src[Mesh.ARRAY_INDEX]
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 0.85 / maxf(radius, 0.25)
	noise.fractal_octaves = 3

	var displaced := PackedVector3Array()
	displaced.resize(s_verts.size())
	for i in s_verts.size():
		var v: Vector3 = s_verts[i]
		var n_val: float = noise.get_noise_3d(v.x, v.y, v.z)
		# Angular faceting + flatter bottom so crags sit naturally in snow
		var disp: float = 1.0 + n_val * 0.42
		var p := Vector3(v.x * disp, v.y * disp, v.z * disp)
		if p.y < -radius * height_scale * 0.45:
			p.y = lerpf(p.y, -radius * height_scale * 0.45, 0.55)
		displaced[i] = p

	# Un-index into flat-shaded triangles for crisp wind-scoured basalt facets
	var tri_verts := PackedVector3Array()
	var tri_norms := PackedVector3Array()
	var tri_uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	if s_idx is PackedInt32Array:
		idx = s_idx
	else:
		idx.resize(displaced.size())
		for i in displaced.size():
			idx[i] = i
	var tri_count := idx.size() / 3
	tri_verts.resize(tri_count * 3)
	tri_norms.resize(tri_count * 3)
	tri_uvs.resize(tri_count * 3)
	for t in tri_count:
		var i0: int = idx[t * 3]
		var i1: int = idx[t * 3 + 1]
		var i2: int = idx[t * 3 + 2]
		var a: Vector3 = displaced[i0]
		var b: Vector3 = displaced[i1]
		var c: Vector3 = displaced[i2]
		var fn: Vector3 = (c - a).cross(b - a)
		if fn.length_squared() > 0.000001:
			fn = fn.normalized()
		else:
			fn = Vector3.UP
		var o := t * 3
		tri_verts[o] = a
		tri_verts[o + 1] = b
		tri_verts[o + 2] = c
		tri_norms[o] = fn
		tri_norms[o + 1] = fn
		tri_norms[o + 2] = fn
		if i0 < s_uvs.size() and i1 < s_uvs.size() and i2 < s_uvs.size():
			tri_uvs[o] = s_uvs[i0]
			tri_uvs[o + 1] = s_uvs[i1]
			tri_uvs[o + 2] = s_uvs[i2]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = tri_verts
	arrays[Mesh.ARRAY_NORMAL] = tri_norms
	arrays[Mesh.ARRAY_TEX_UV] = tri_uvs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

## Dress an ancient ruin pillar with stepped plinth, cap cornice, and optional glowing Aether runes.
static func dress_ruin_pillar(pillar: MeshInstance3D, pillar_size: Vector3,
		stone_mat: Material, rune_mat: Material, has_runes: bool) -> void:
	if pillar == null:
		return
	var w := pillar_size.x
	var h := pillar_size.y
	var d := pillar_size.z
	# Stepped stone plinth at base
	var plinth := MeshInstance3D.new()
	plinth.name = "Plinth"
	var plm := BoxMesh.new()
	plm.size = Vector3(w * 1.32, minf(h * 0.22, 1.15), d * 1.32)
	plinth.mesh = plm
	plinth.material_override = stone_mat
	plinth.position = Vector3(0.0, -h * 0.5 + plm.size.y * 0.5, 0.0)
	pillar.add_child(plinth)

	# Weathered cap cornice at crown
	var cap := MeshInstance3D.new()
	cap.name = "Cornice"
	var cm := BoxMesh.new()
	cm.size = Vector3(w * 1.18, minf(h * 0.14, 0.65), d * 1.18)
	cap.mesh = cm
	cap.material_override = stone_mat
	cap.position = Vector3(0.0, h * 0.5 - cm.size.y * 0.35, 0.0)
	pillar.add_child(cap)

	# Glowing vertical Aether conduit strips recessed along two opposite faces
	if has_runes and rune_mat:
		for s in [-1.0, 1.0]:
			var strip := MeshInstance3D.new()
			strip.name = "RuneStrip"
			var sm := BoxMesh.new()
			sm.size = Vector3(0.14, h * 0.66, 0.06)
			strip.mesh = sm
			strip.material_override = rune_mat
			strip.position = Vector3(0.0, 0.05, s * (d * 0.5 + 0.015))
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pillar.add_child(strip)

## Build a multi-shard glowing Aether crystal cluster node for Core pickups.
static func build_crystal_cluster(cmat: Material) -> Node3D:
	var root := Node3D.new()
	root.name = "CrystalCluster"
	# Tall faceted central spire
	var core := MeshInstance3D.new()
	core.name = "MainCrystal"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.26
	cm.height = 1.35
	cm.radial_segments = 6
	core.mesh = cm
	core.material_override = cmat
	root.add_child(core)

	# Two angled satellite crystal shards
	var offsets := [
		{"pos": Vector3(0.24, -0.22, 0.12), "rot": Vector3(0.22, 0.5, -0.36), "h": 0.78, "r": 0.15},
		{"pos": Vector3(-0.22, -0.26, -0.14), "rot": Vector3(-0.26, 2.1, 0.34), "h": 0.68, "r": 0.14},
	]
	for k in offsets.size():
		var info: Dictionary = offsets[k]
		var sh := MeshInstance3D.new()
		sh.name = "Shard_%d" % k
		var sm := CylinderMesh.new()
		sm.top_radius = 0.02
		sm.bottom_radius = float(info["r"])
		sm.height = float(info["h"])
		sm.radial_segments = 5
		sh.mesh = sm
		sh.material_override = cmat
		sh.position = info["pos"] as Vector3
		sh.rotation = info["rot"] as Vector3
		root.add_child(sh)

	# Subtle hovering halo ring at base
	var halo := MeshInstance3D.new()
	halo.name = "BaseHalo"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.48
	tm.rings = 16
	tm.ring_segments = 6
	halo.mesh = tm
	halo.material_override = cmat
	halo.position = Vector3(0.0, -0.42, 0.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	return root

## Dress a glacial IceArch landmark with crystalline leg buttress spires, icicles, and glacial light.
static func dress_ice_arch(arch: MeshInstance3D, arch_r: float, ice_mat: Material) -> void:
	if arch == null:
		return
	# Buttress crystals anchoring both legs into the snow
	for s in [-1.0, 1.0]:
		for k in 2:
			var spire := MeshInstance3D.new()
			spire.name = "ArchButtress"
			var cm := CylinderMesh.new()
			cm.top_radius = 0.06
			cm.bottom_radius = 0.95 if k == 0 else 0.65
			cm.height = 5.4 if k == 0 else 3.8
			cm.radial_segments = 6
			spire.mesh = cm
			spire.material_override = ice_mat
			# arch is rotated +90 deg around X, so local Z points downward in world
			var x_off: float = s * (arch_r + (0.65 if k == 0 else -0.55))
			spire.position = Vector3(x_off, 0.0, 1.4 if k == 0 else 1.8)
			spire.rotation = Vector3(-PI * 0.5, 0.0, s * (0.28 if k == 0 else -0.22))
			arch.add_child(spire)

	# Hanging crystalline icicles along the underside of the arch crown
	for i in 5:
		var ang: float = lerpf(-0.65, 0.65, float(i) / 4.0)
		var icicle := MeshInstance3D.new()
		icicle.name = "ArchIcicle_%d" % i
		var im := CylinderMesh.new()
		im.top_radius = 0.24
		im.bottom_radius = 0.02
		im.height = 1.9 + (1.0 - absf(ang)) * 1.1
		im.radial_segments = 5
		icicle.mesh = im
		icicle.material_override = ice_mat
		icicle.position = Vector3(sin(ang) * (arch_r - 1.1), 0.0, -cos(ang) * (arch_r - 1.1) + im.height * 0.45)
		icicle.rotation.x = -PI * 0.5
		icicle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arch.add_child(icicle)

	var light := OmniLight3D.new()
	light.name = "ArchGlow"
	light.light_color = Color(0.35, 0.88, 1.0)
	light.light_energy = 2.4
	light.omni_range = 24.0
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.0, -arch_r + 1.5)
	arch.add_child(light)

## Dress the (300, -360) crashed hull landmark into a hero 72 m swept-wing Aether Frigate wreck (0.12.2).
static func dress_crashed_frigate(hull_main: MeshInstance3D, hull_tail: MeshInstance3D,
		hull_mat: Material) -> void:
	if hull_main == null:
		return
	var dark_trim := StandardMaterial3D.new()
	dark_trim.albedo_color = Color(0.10, 0.12, 0.16)
	dark_trim.metallic = 0.88
	dark_trim.roughness = 0.30

	var armor_plate := StandardMaterial3D.new()
	armor_plate.albedo_color = Color(0.24, 0.28, 0.35)
	armor_plate.metallic = 0.65
	armor_plate.roughness = 0.42

	var glow_cyan := StandardMaterial3D.new()
	glow_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_cyan.albedo_color = Color(0.32, 0.94, 1.0)
	glow_cyan.emission_enabled = true
	glow_cyan.emission = Color(0.25, 0.90, 1.0)
	glow_cyan.emission_energy_multiplier = 3.8

	var glow_amber := StandardMaterial3D.new()
	glow_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_amber.albedo_color = Color(1.0, 0.52, 0.16)
	glow_amber.emission_enabled = true
	glow_amber.emission = Color(1.0, 0.46, 0.12)
	glow_amber.emission_energy_multiplier = 4.2

	# Layered sloped dorsal hull spine
	var spine := MeshInstance3D.new()
	spine.name = "DorsalSpine"
	var spm := BoxMesh.new()
	spm.size = Vector3(36.0, 2.4, 7.2)
	spine.mesh = spm
	spine.material_override = armor_plate
	spine.position = Vector3(-2.0, 4.1, 0.0)
	hull_main.add_child(spine)

	# Multi-tier command bridge tower + glowing panoramic visor + comm mast
	var bridge := MeshInstance3D.new()
	bridge.name = "FrigateBridge"
	var bm := BoxMesh.new()
	bm.size = Vector3(13.5, 4.4, 6.6)
	bridge.mesh = bm
	bridge.material_override = dark_trim
	bridge.position = Vector3(-5.0, 6.8, 0.0)
	hull_main.add_child(bridge)

	var bridge_deck := MeshInstance3D.new()
	bridge_deck.name = "BridgeDeck"
	var bdm := BoxMesh.new()
	bdm.size = Vector3(7.5, 2.6, 5.2)
	bridge_deck.mesh = bdm
	bridge_deck.material_override = armor_plate
	bridge_deck.position = Vector3(-3.0, 9.8, 0.0)
	hull_main.add_child(bridge_deck)

	var visor := MeshInstance3D.new()
	visor.name = "BridgeVisor"
	var vm := BoxMesh.new()
	vm.size = Vector3(1.2, 1.25, 5.4)
	visor.mesh = vm
	visor.material_override = glow_cyan
	visor.position = Vector3(-11.8, 7.2, 0.0)
	hull_main.add_child(visor)

	var mast := MeshInstance3D.new()
	mast.name = "CommMast"
	var mm := CylinderMesh.new()
	mm.top_radius = 0.08
	mm.bottom_radius = 0.24
	mm.height = 9.5
	mm.radial_segments = 8
	mast.mesh = mm
	mast.material_override = dark_trim
	mast.position = Vector3(-1.5, 15.2, 0.0)
	mast.rotation.z = -0.18
	hull_main.add_child(mast)

	var beacon := MeshInstance3D.new()
	beacon.name = "MastBeacon"
	var bcm := SphereMesh.new()
	bcm.radius = 0.45
	bcm.height = 0.9
	beacon.mesh = bcm
	beacon.material_override = glow_amber
	beacon.position = Vector3(-2.4, 19.8, 0.0)
	hull_main.add_child(beacon)

	# Sleek tapered forward delta prow + twin forward mandible fins
	var prow := MeshInstance3D.new()
	prow.name = "FrigateProw"
	var pm := PrismMesh.new()
	pm.size = Vector3(12.5, 19.0, 6.2)
	prow.mesh = pm
	prow.material_override = armor_plate
	prow.position = Vector3(-26.5, 0.3, 0.0)
	prow.rotation = Vector3(PI * 0.5, 0.0, PI * 0.5)
	hull_main.add_child(prow)

	for s in [-1.0, 1.0]:
		var mand := MeshInstance3D.new()
		mand.name = "ProwFin_%s" % ("L" if s < 0 else "R")
		var mfm := BoxMesh.new()
		mfm.size = Vector3(16.0, 1.4, 2.6)
		mand.mesh = mfm
		mand.material_override = dark_trim
		mand.position = Vector3(-22.0, -0.6, s * 5.6)
		mand.rotation.y = s * 0.16
		hull_main.add_child(mand)

	# Swept-back main delta wings (port wing intact ramp, starboard wing sheared shorter)
	for s: float in [-1.0, 1.0]:
		var intact: bool = s < 0.0
		var wlen: float = 24.0 if intact else 11.5
		var wing := MeshInstance3D.new()
		wing.name = "WingPort" if intact else "WingStarboard"
		var wm := BoxMesh.new()
		wm.size = Vector3(14.5, 1.4, wlen)
		wing.mesh = wm
		wing.material_override = armor_plate
		wing.position = Vector3(4.5, 0.2, s * (6.2 + wlen * 0.45))
		wing.rotation = Vector3(s * 0.14, s * 0.32, 0.06)
		hull_main.add_child(wing)

		var trim := MeshInstance3D.new()
		trim.name = "WingGlow_%s" % ("L" if intact else "R")
		var tm := BoxMesh.new()
		tm.size = Vector3(0.7, 0.45, wlen * 0.85)
		trim.mesh = tm
		trim.material_override = glow_cyan if intact else glow_amber
		trim.position = Vector3(-6.8, 0.55, 0.0)
		wing.add_child(trim)

	# Triple massive cylindrical thruster nacelles (port, starboard, dorsal center)
	var nac_specs := [
		{"name": "EngineNacelle_L", "pos": Vector3(13.0, 0.8, -9.2), "r": 2.8, "len": 17.5, "mat": glow_cyan},
		{"name": "EngineNacelle_R", "pos": Vector3(13.0, 0.8, 9.2), "r": 2.8, "len": 17.5, "mat": glow_amber},
		{"name": "EngineNacelle_C", "pos": Vector3(14.5, 5.2, 0.0), "r": 2.4, "len": 15.0, "mat": glow_cyan},
	]
	for spec in nac_specs:
		var nac := MeshInstance3D.new()
		nac.name = str(spec["name"])
		var nm := CylinderMesh.new()
		var rad: float = float(spec["r"])
		var nlen: float = float(spec["len"])
		nm.top_radius = rad * 0.86
		nm.bottom_radius = rad
		nm.height = nlen
		nm.radial_segments = 14
		nac.mesh = nm
		nac.material_override = dark_trim
		nac.position = spec["pos"] as Vector3
		nac.rotation.z = PI * 0.5
		hull_main.add_child(nac)

		var ring := MeshInstance3D.new()
		ring.name = "NacelleGlow"
		var rm := TorusMesh.new()
		rm.inner_radius = rad * 0.62
		rm.outer_radius = rad * 0.86
		rm.rings = 20
		rm.ring_segments = 8
		ring.mesh = rm
		ring.material_override = spec["mat"] as Material
		ring.position = (spec["pos"] as Vector3) + Vector3(nlen * 0.5, 0.0, 0.0)
		ring.rotation.z = PI * 0.5
		hull_main.add_child(ring)

	# Exposed fractured hull ribs on the snapped tail section
	if hull_tail:
		for k in 5:
			var rib := MeshInstance3D.new()
			rib.name = "HullRib_%d" % k
			var rbm := BoxMesh.new()
			rbm.size = Vector3(0.55, 6.8, 0.65)
			rib.mesh = rbm
			rib.material_override = dark_trim
			rib.position = Vector3(-6.2, 0.3, lerpf(-3.6, 3.6, float(k) / 4.0))
			rib.rotation.z = 0.25 * (1.0 if k % 2 == 0 else -1.0)
			hull_tail.add_child(rib)

	# Reactor breach beacon light + towering dark-and-ember smoke plume
	var rlight := OmniLight3D.new()
	rlight.name = "ReactorLight"
	rlight.light_color = Color(1.0, 0.48, 0.16)
	rlight.light_energy = 7.5
	rlight.omni_range = 42.0
	rlight.shadow_enabled = false
	rlight.position = Vector3(5.0, 3.8, 6.4)
	hull_main.add_child(rlight)

	var smoke := GPUParticles3D.new()
	smoke.name = "ReactorPlume"
	smoke.amount = 52
	smoke.lifetime = 6.0
	smoke.preprocess = 4.0
	smoke.fixed_fps = 24
	smoke.local_coords = false
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = Vector3(5.0, 3.2, 5.8)
	var smoke_pm := ParticleProcessMaterial.new()
	smoke_pm.direction = Vector3(0.32, 1.0, 0.14).normalized()
	smoke_pm.spread = 20.0
	smoke_pm.initial_velocity_min = 3.2
	smoke_pm.initial_velocity_max = 6.8
	smoke_pm.gravity = Vector3(1.0, 0.6, 0.4)
	smoke_pm.scale_min = 2.0
	smoke_pm.scale_max = 5.5
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.52, 0.16, 0.65), Color(0.16, 0.18, 0.24, 0.58), Color(0.08, 0.10, 0.14, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	smoke_pm.color_ramp = gt
	smoke.process_material = smoke_pm
	var qm := QuadMesh.new()
	qm.size = Vector2(1.9, 1.9)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.vertex_color_use_as_albedo = true
	qmat.disable_receive_shadows = true
	qm.material = qmat
	smoke.draw_pass_1 = qm
	hull_main.add_child(smoke)
