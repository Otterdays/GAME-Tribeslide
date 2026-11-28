extends RefCounted

# ─────────────────────────────────────────────────────────────────────────────
# FX — shared combat/world "juice" library (0.6.0 Visual Overhaul)
#
# Static + autoload-free so `-s` test scripts and headless boot can preload it.
# Every spawner adds short-lived nodes under the caller's scene root and frees
# them via tween/timer callbacks that ignore Engine.time_scale (so death
# slow-mo never leaks one-shot FX).
#
# Call sites: player.gd (muzzle flash / impacts / vent shards / damage numbers),
# enemy.gd (tracers / muzzle flashes / explosions / debris).
# ─────────────────────────────────────────────────────────────────────────────

# --- pure helpers (unit-tested in tests/test_visual_fx.gd) -------------------

## Heat ramp used by muzzle tint, gun vents and the HUD heat gauge.
static func heat_color(heat: float, heat_max: float) -> Color:
	var t: float = clamp(heat / max(heat_max, 0.001), 0.0, 1.0)
	var warm := Color(0.2, 0.9, 1.0).lerp(Color(1.0, 0.55, 0.1), clamp(t * 2.0, 0.0, 1.0))
	return warm.lerp(Color(1.0, 0.12, 0.05), clamp((t - 0.5) * 2.0, 0.0, 1.0))

## Deterministic trauma-based camera shake offset. |result| <= trauma^2 * 0.09.
static func trauma_offset(trauma: float, phase: float) -> Vector3:
	var amp: float = trauma * trauma * 0.09
	return Vector3(
		sin(phase * 23.0) * amp,
		sin(phase * 31.0 + 1.7) * amp,
		sin(phase * 17.0 + 3.9) * amp * 0.5)

## Reactive crosshair arm gap for a 0..1 spread ratio.
static func crosshair_gap(spread_ratio: float) -> float:
	return lerp(5.0, 20.0, clamp(spread_ratio, 0.0, 1.0))

static func _root(host: Node) -> Node3D:
	if host == null or not is_instance_valid(host):
		return null
	var tree := host.get_tree()
	if tree == null:
		return null
	var scene := tree.current_scene
	if scene is Node3D:
		return scene
	if host is Node3D and host.is_inside_tree():
		return host
	return null

static func _despawn(node: Node, delay: float) -> void:
	if node == null or not node.is_inside_tree():
		return
	var tw := node.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(delay)
	tw.tween_callback(node.queue_free)

static func _flash_mesh(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.disable_receive_shadows = true
	return mat

static func _radial_alpha_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128
	return tex

# --- particle bursts ---------------------------------------------------------

## One-shot particle pop. `quad=true` swaps the sphere draw pass for a
## billboarded quad (smoke/dust), otherwise small emissive spheres (sparks).
static func particle_burst(root: Node3D, pos: Vector3, dir: Vector3, count: int,
		col_a: Color, col_b: Color, vel_min: float, vel_max: float,
		size_min: float, size_max: float, life: float,
		gravity_y := -9.0, spread := 40.0, quad := false) -> GPUParticles3D:
	if root == null:
		return null
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = true
	p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir.normalized() if dir.length() > 0.001 else Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = vel_min
	pm.initial_velocity_max = vel_max
	pm.gravity = Vector3(0, gravity_y, 0)
	pm.damping_min = 0.6
	pm.damping_max = 1.8
	pm.scale_min = size_min
	pm.scale_max = size_max
	var grad := Gradient.new()
	grad.set_color(0, col_a)
	grad.set_color(1, col_b)
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var mat: StandardMaterial3D
	if quad:
		var q := QuadMesh.new()
		q.size = Vector2(0.35, 0.35)
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = _radial_alpha_texture()
		mat.disable_receive_shadows = true
		q.material = mat
		p.draw_pass_1 = q
	else:
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 6
		s.rings = 3
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.vertex_color_use_as_albedo = true
		mat.disable_receive_shadows = true
		s.material = mat
		p.draw_pass_1 = s
	root.add_child(p)
	p.global_position = pos
	_despawn(p, life + 0.5)
	return p

# --- projectiles & impacts ---------------------------------------------------

## Emissive tracer beam from a to b (laser bolt / enemy shot).
static func tracer(root: Node3D, from: Vector3, to: Vector3, color: Color, width := 0.03,
		follow_muzzle: Node3D = null) -> void:
	if root == null:
		return
	var dist := from.distance_to(to)
	if dist < 0.001:
		return
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.height = dist
	cyl.top_radius = width
	cyl.bottom_radius = width * 0.8
	cyl.radial_segments = 5
	cyl.rings = 1
	beam.mesh = cyl
	beam.material_override = _flash_mesh(color, 5.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	beam.global_position = (from + to) * 0.5
	var up := Vector3.UP
	if abs((to - from).normalized().dot(Vector3.UP)) > 0.99:
		up = Vector3.FORWARD
	beam.look_at(to, up)
	beam.rotate_object_local(Vector3.RIGHT, deg_to_rad(90))
	if is_instance_valid(follow_muzzle):
		# Rebuild the short pulse after player motion: its near end stays on the
		# barrel, while its far end stays on the actual hit (never sweeps damage).
		var pulse := beam.create_tween()
		pulse.tween_method(func(progress: float):
			if not is_instance_valid(follow_muzzle) or not follow_muzzle.is_inside_tree() or not follow_muzzle.is_visible_in_tree():
				beam.hide()
				return
			var start: Vector3 = follow_muzzle.global_position
			var direction: Vector3 = to - start
			if direction.length_squared() < 0.000001:
				beam.hide()
				return
			cyl.height = direction.length()
			beam.global_position = (start + to) * 0.5
			var beam_up := Vector3.UP
			if absf(direction.normalized().dot(beam_up)) > 0.99:
				beam_up = Vector3.FORWARD
			beam.look_at(to, beam_up)
			beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			var radius_scale: float = lerpf(1.0, 0.1, progress)
			beam.scale = Vector3(radius_scale, 1.0, radius_scale)
		, 0.0, 1.0, 0.06)
		pulse.tween_callback(beam.queue_free)
		return
	var tw := beam.create_tween()
	tw.tween_interval(0.045)
	tw.tween_property(beam, "scale", Vector3(0.1, 1.0, 0.1), 0.08)
	tw.tween_callback(beam.queue_free)

## Muzzle flash: additive star + glow core + omni light pop, attached to muzzle.
static func muzzle_flash(muzzle: Node3D, color := Color(0.35, 0.85, 1.0), energy := 6.0, scale := 1.0) -> void:
	if muzzle == null or not muzzle.is_inside_tree():
		return
	# glow core
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07 * scale
	sm.height = 0.14 * scale
	sm.radial_segments = 8
	sm.rings = 4
	core.mesh = sm
	var core_mat := _flash_mesh(color, energy)
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.add_child(core)
	var tw := core.create_tween()
	tw.tween_property(core, "scale", Vector3(2.6, 2.6, 2.6), 0.07)
	tw.parallel().tween_property(core_mat, "albedo_color:a", 0.0, 0.07)
	tw.tween_callback(core.queue_free)
	# star petals (4 flat quads crossed, additive)
	var star := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.05) * scale
	var star_mat := _flash_mesh(color.lerp(Color.WHITE, 0.5), energy * 0.8)
	qm.material = star_mat
	star.mesh = qm
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.add_child(star)
	var tw2 := star.create_tween()
	tw2.tween_property(star, "scale", Vector3(1.4, 1.4, 1.4), 0.075)
	tw2.parallel().tween_property(star_mat, "albedo_color:a", 0.0, 0.075)
	tw2.tween_callback(star.queue_free)
	# light pop (transient child so it frees with the flash)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = min(energy * 0.55, 4.0) * scale
	light.omni_range = 5.0 * scale
	light.shadow_enabled = false
	muzzle.add_child(light)
	var tw3 := light.create_tween()
	tw3.tween_property(light, "light_energy", 0.0, 0.09)
	tw3.tween_callback(light.queue_free)
	# smoke wisp at high heat (caller decides frequency via heat before calling)

## Impact FX. World hits get sparks + dust + a fading scorch decal;
## enemy hits get cyan discharge + a bright flash light instead.
static func impact(root: Node3D, pos: Vector3, normal: Vector3, hit_enemy := false) -> void:
	if root == null:
		return
	if hit_enemy:
		particle_burst(root, pos, normal, 18,
			Color(0.5, 1.0, 1.0), Color(0.0, 0.5, 1.0, 0.0),
			5.0, 13.0, 0.05, 0.11, 0.35, -6.0, 55.0)
		var l := OmniLight3D.new()
		l.light_color = Color(0.4, 0.95, 1.0)
		l.light_energy = 2.4
		l.omni_range = 3.5
		l.shadow_enabled = false
		root.add_child(l)
		l.global_position = pos + normal * 0.15
		var tw := l.create_tween()
		tw.tween_property(l, "light_energy", 0.0, 0.12)
		tw.tween_callback(l.queue_free)
	else:
		particle_burst(root, pos, normal, 14,
			Color(1.0, 0.85, 0.35), Color(1.0, 0.2, 0.05, 0.0),
			4.0, 11.0, 0.03, 0.08, 0.4, -8.0, 55.0)
		particle_burst(root, pos, normal, 6,
			Color(0.55, 0.6, 0.7, 0.55), Color(0.3, 0.35, 0.45, 0.0),
			1.0, 2.6, 0.14, 0.3, 0.7, 0.4, 65.0, true)
		if normal.y > 0.35:
			scorch(root, pos, normal)
		var l2 := OmniLight3D.new()
		l2.light_color = Color(1.0, 0.7, 0.35)
		l2.light_energy = 1.4
		l2.omni_range = 2.5
		l2.shadow_enabled = false
		root.add_child(l2)
		l2.global_position = pos + normal * 0.12
		var tw2 := l2.create_tween()
		tw2.tween_property(l2, "light_energy", 0.0, 0.1)
		tw2.tween_callback(l2.queue_free)

## Soft dark decal left on terrain after a world impact.
static func scorch(root: Node3D, pos: Vector3, normal: Vector3, radius := 0.55) -> void:
	if root == null:
		return
	var d := Decal.new()
	d.texture_albedo = _radial_alpha_texture()
	d.albedo_mix = 1.0
	d.modulate = Color(0.05, 0.05, 0.08, 0.85)
	d.size = Vector3(radius * 2.0, radius * 2.0, 1.6)
	d.upper_fade = 0.2
	d.lower_fade = 0.4
	d.distance_fade_enabled = true
	d.distance_fade_begin = 55.0
	d.distance_fade_length = 20.0
	root.add_child(d)
	d.global_position = pos + normal * 0.55
	var up := Vector3.UP
	if abs(normal.dot(Vector3.UP)) > 0.95:
		up = Vector3.FORWARD
	d.look_at(pos, up)
	var tw := d.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(d, "modulate:a", 0.0, 2.5)
	tw.tween_callback(d.queue_free)

# --- explosions & debris -----------------------------------------------------

## Full explosion: blast core, shock ring, sparks, rising smoke, debris, light.
static func explosion(root: Node3D, pos: Vector3, scale := 1.0) -> void:
	if root == null:
		return
	# blast core
	var blast := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.6 * scale
	sm.height = 1.2 * scale
	sm.radial_segments = 12
	sm.rings = 6
	blast.mesh = sm
	var bmat := _flash_mesh(Color(1.0, 0.62, 0.2), 7.0)
	blast.material_override = bmat
	blast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(blast)
	blast.global_position = pos
	var tw := blast.create_tween()
	tw.tween_property(blast, "scale", Vector3(5.5, 5.5, 5.5) * scale, 0.34)
	tw.parallel().tween_property(bmat, "albedo_color:a", 0.0, 0.34)
	tw.tween_callback(blast.queue_free)
	# white-hot inner flash core (0.9.0)
	var flash := MeshInstance3D.new()
	var fsm := SphereMesh.new()
	fsm.radius = 0.42 * scale
	fsm.height = 0.84 * scale
	fsm.radial_segments = 10
	fsm.rings = 5
	flash.mesh = fsm
	var fmat := _flash_mesh(Color(1.0, 0.96, 0.88), 11.0)
	flash.material_override = fmat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flash)
	flash.global_position = pos
	var twf := flash.create_tween()
	twf.tween_property(flash, "scale", Vector3(3.4, 3.4, 3.4) * scale, 0.14)
	twf.parallel().tween_property(fmat, "albedo_color:a", 0.0, 0.14)
	twf.tween_callback(flash.queue_free)
	# shock ring (tilted dynamically)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.55 * scale
	tor.outer_radius = 0.1 * scale
	ring.mesh = tor
	var rmat := _flash_mesh(Color(0.4, 0.95, 1.0), 4.5)
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	ring.global_position = pos
	ring.rotation = Vector3(PI * 0.5 + randf_range(-0.35, 0.35), randf_range(0.0, TAU), randf_range(-0.35, 0.35))
	var tw2 := ring.create_tween()
	tw2.tween_property(ring, "scale", Vector3(4.8, 4.8, 4.8) * scale, 0.3)
	tw2.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.3)
	tw2.tween_callback(ring.queue_free)
	# sparks + rising smoke
	particle_burst(root, pos, Vector3.UP, 26,
		Color(1.0, 0.9, 0.45), Color(1.0, 0.25, 0.05, 0.0),
		6.0, 16.0, 0.05, 0.13, 0.5, -9.0, 75.0)
	particle_burst(root, pos, Vector3.UP, 14,
		Color(0.2, 0.22, 0.28, 0.75), Color(0.1, 0.1, 0.14, 0.0),
		1.2, 3.2, 0.5, 1.05, 1.5, 0.8, 45.0, true)
	# debris chunks + flash light
	debris(root, pos, 7, 8.0 * scale)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 7.0 * scale
	l.omni_range = 14.0 * scale
	l.shadow_enabled = false
	root.add_child(l)
	l.global_position = pos
	var tw3 := l.create_tween()
	tw3.tween_property(l, "light_energy", 0.0, 0.4)
	tw3.tween_callback(l.queue_free)

## Small ballistic debris chunks (tumbling boxes that arc out and fade).
static func debris(root: Node3D, pos: Vector3, count := 6, energy := 7.0) -> void:
	if root == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var chunk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s := rng.randf_range(0.08, 0.22)
		bm.size = Vector3(s, s * rng.randf_range(0.5, 0.9), s * rng.randf_range(0.7, 1.4))
		chunk.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.14, 0.15, 0.19)
		mat.metallic = 0.7
		mat.roughness = 0.4
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.4, 0.1)
		mat.emission_energy_multiplier = 1.2
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		chunk.material_override = mat
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(chunk)
		var p0 := pos + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.1, 0.3), rng.randf_range(-0.2, 0.2))
		chunk.global_position = p0
		chunk.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		var vel := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.5, 1.2), rng.randf_range(-1.0, 1.0)).normalized() * energy
		vel += Vector3.UP * rng.randf_range(2.0, 6.0)
		var spin := Vector3(rng.randf_range(-9, 9), rng.randf_range(-9, 9), rng.randf_range(-9, 9))
		var dur := rng.randf_range(0.7, 1.15)
		# cheap ballistic: outward arc to a sagging rest point, tumbling the whole way
		var end_pos := p0 + vel + Vector3(0, -3.2 * dur, 0)
		var tw := chunk.create_tween()
		tw.set_parallel(true)
		tw.tween_property(chunk, "global_position", end_pos, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(chunk, "rotation", chunk.rotation + spin * dur, dur)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.25).set_delay(dur - 0.25)
		tw.chain().tween_callback(chunk.queue_free)

## Ejected energy cell / casing with a tumbling ballistic arc.
static func vent_shard(root: Node3D, origin: Transform3D, eject_vel: Vector3, tint := Color(0.25, 0.9, 1.0)) -> void:
	if root == null:
		return
	var shard := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.06, 0.028)
	shard.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.78, 0.85)
	mat.metallic = 0.9
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 2.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard.material_override = mat
	shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shard)
	shard.global_position = origin.origin
	shard.global_transform.basis = origin.basis
	var dur := 0.55
	var p0 := origin.origin
	var end_pos := p0 + eject_vel + Vector3(0, -2.6, 0)
	var spin := Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))
	var tw := shard.create_tween()
	tw.set_parallel(true)
	tw.tween_property(shard, "global_position", end_pos, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(shard, "rotation", shard.rotation + spin * dur, dur)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.2).set_delay(dur - 0.2)
	tw.chain().tween_callback(shard.queue_free)

# --- floating combat text ----------------------------------------------------

## Floating damage number at a world hit position (billboard, rises & fades).
static func damage_number(root: Node3D, pos: Vector3, amount: int, color := Color(1.0, 0.8, 0.35)) -> void:
	if root == null:
		return
	var l := Label3D.new()
	l.text = str(amount)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 40
	l.pixel_size = 0.0045
	l.outline_size = 10
	l.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	l.modulate = color
	l.no_depth_test = true
	l.render_priority = 5
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.25, 0.25), 0.35, randf_range(-0.25, 0.25))
	var start := l.global_position
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", start + Vector3(0, 0.9, 0), 0.65).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)

# --- 0.9.0 movement & heat FX ------------------------------------------------

## Snow/ice rooster-tail burst for high-speed ski carving and slope touchdowns.
static func ski_carve_spray(root: Node3D, pos: Vector3, spray_dir: Vector3) -> void:
	if root == null:
		return
	var dir := (spray_dir + Vector3(0, 0.75, 0)).normalized()
	particle_burst(root, pos + Vector3(0, 0.08, 0), dir, 12,
		Color(0.82, 0.95, 1.0, 0.8), Color(0.45, 0.85, 0.95, 0.0),
		2.0, 5.8, 0.10, 0.24, 0.42, -5.5, 48.0, true)

## Rising heat-vent smoke wisp from a hot weapon barrel / eject port.
static func heat_wisp(root: Node3D, pos: Vector3, tint := Color(1.0, 0.65, 0.3)) -> void:
	if root == null:
		return
	particle_burst(root, pos, Vector3.UP, 4,
		Color(tint.r, tint.g, tint.b, 0.42), Color(0.55, 0.6, 0.68, 0.0),
		0.45, 1.15, 0.07, 0.16, 0.45, 1.2, 24.0, true)

# --- 0.10.0 multi-weapon & enemy combat FX -----------------------------------

## High-energy piercing railgun beam: bright inner core + wide lingering halo.
static func rail_beam(root: Node3D, from: Vector3, to: Vector3, color := Color(1.0, 0.88, 0.35),
		follow_muzzle: Node3D = null) -> void:
	if root == null:
		return
	var dist := from.distance_to(to)
	if dist < 0.001:
		return
	# White-hot inner core
	tracer(root, from, to, Color(1.0, 0.98, 0.88), 0.032, follow_muzzle)
	# Outer plasma sleeve that lingers and dissipates
	var halo := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.height = dist
	cyl.top_radius = 0.085
	cyl.bottom_radius = 0.065
	cyl.radial_segments = 8
	cyl.rings = 1
	halo.mesh = cyl
	var mat := _flash_mesh(color, 6.5)
	halo.material_override = mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	halo.global_position = (from + to) * 0.5
	var up := Vector3.UP
	if absf((to - from).normalized().dot(Vector3.UP)) > 0.99:
		up = Vector3.FORWARD
	halo.look_at(to, up)
	halo.rotate_object_local(Vector3.RIGHT, deg_to_rad(90))
	var tw := halo.create_tween()
	tw.set_parallel(true)
	tw.tween_property(halo, "scale", Vector3(0.08, 1.0, 0.08), 0.24).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.chain().tween_callback(halo.queue_free)

## Radial plasma shockwave for Spinfusor disc impacts and enemy shield breaks.
static func plasma_burst(root: Node3D, pos: Vector3, radius := 2.4, color := Color(0.25, 0.95, 1.0)) -> void:
	if root == null:
		return
	var sc: float = clampf(radius * 0.42, 0.45, 2.5)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.48 * sc
	sm.height = 0.96 * sc
	sm.radial_segments = 12
	sm.rings = 6
	orb.mesh = sm
	var omat := _flash_mesh(color, 7.5)
	orb.material_override = omat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(orb)
	orb.global_position = pos
	var tw := orb.create_tween()
	tw.set_parallel(true)
	tw.tween_property(orb, "scale", Vector3(3.8, 3.8, 3.8) * sc, 0.26).set_ease(Tween.EASE_OUT)
	tw.tween_property(omat, "albedo_color:a", 0.0, 0.26)
	tw.chain().tween_callback(orb.queue_free)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.45 * sc
	tor.outer_radius = 0.09 * sc
	ring.mesh = tor
	var rmat := _flash_mesh(color.lerp(Color.WHITE, 0.35), 6.0)
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	ring.global_position = pos
	ring.rotation = Vector3(PI * 0.5 + randf_range(-0.25, 0.25), randf_range(0.0, TAU), randf_range(-0.25, 0.25))
	var tw2 := ring.create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(ring, "scale", Vector3(4.6, 4.6, 4.6) * sc, 0.28).set_ease(Tween.EASE_OUT)
	tw2.tween_property(rmat, "albedo_color:a", 0.0, 0.28)
	tw2.chain().tween_callback(ring.queue_free)
	particle_burst(root, pos, Vector3.UP, 22,
		color.lerp(Color.WHITE, 0.4), Color(color.r, color.g, color.b, 0.0),
		5.0, 14.0, 0.05, 0.12, 0.42, -7.0, 80.0)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 5.5 * sc
	l.omni_range = 10.0 * sc
	l.shadow_enabled = false
	root.add_child(l)
	l.global_position = pos
	var tw3 := l.create_tween()
	tw3.tween_property(l, "light_energy", 0.0, 0.28)
	tw3.tween_callback(l.queue_free)

## Electric shield ripple sparks when hitting a shielded enemy.
static func shield_hit(root: Node3D, pos: Vector3, normal: Vector3, color := Color(0.55, 0.78, 1.0)) -> void:
	if root == null:
		return
	particle_burst(root, pos, normal, 16,
		color.lerp(Color.WHITE, 0.35), Color(color.r, color.g, color.b, 0.0),
		4.5, 11.5, 0.04, 0.09, 0.28, -3.0, 65.0)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 2.8
	l.omni_range = 4.0
	l.shadow_enabled = false
	root.add_child(l)
	l.global_position = pos + normal * 0.15
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.12)
	tw.tween_callback(l.queue_free)

## Highlighted critical hit floating number (larger gold callout).
static func crit_number(root: Node3D, pos: Vector3, amount: int) -> void:
	if root == null:
		return
	var l := Label3D.new()
	l.text = "CRIT %d!" % amount
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 50
	l.pixel_size = 0.0052
	l.outline_size = 12
	l.outline_modulate = Color(0.12, 0.04, 0.0, 0.92)
	l.modulate = Color(1.0, 0.88, 0.22)
	l.no_depth_test = true
	l.render_priority = 6
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.2, 0.2), 0.45, randf_range(-0.2, 0.2))
	var start := l.global_position
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", start + Vector3(0, 1.15, 0), 0.78).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.32).set_delay(0.46)
	tw.chain().tween_callback(l.queue_free)

# --- 0.12.0 slipstream & boss arrival FX -------------------------------------

## Radial cyan-emerald plasma shockwave burst when passing through a Slipstream Gate.
static func slipstream_pop(root: Node3D, pos: Vector3, dir := Vector3.FORWARD) -> void:
	if root == null:
		return
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.6
	tor.outer_radius = 2.0
	tor.rings = 24
	tor.ring_segments = 10
	ring.mesh = tor
	var rmat := _flash_mesh(Color(0.28, 1.0, 0.85), 7.5)
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	ring.global_position = pos
	var aim := dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var up := Vector3.UP if absf(aim.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	ring.look_at(pos + aim, up)
	ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(3.8, 1.0, 3.8), 0.36).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.36)
	tw.tween_callback(ring.queue_free)
	particle_burst(root, pos, aim, 20,
		Color(0.35, 1.0, 0.9), Color(0.1, 0.65, 1.0, 0.0),
		6.0, 16.0, 0.08, 0.18, 0.45, -1.5, 42.0)

## Dramatic crimson-gold vertical warp pillar + shock ring when an Overlord Boss arrives.
static func boss_arrival(root: Node3D, pos: Vector3) -> void:
	if root == null:
		return
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.9
	cyl.bottom_radius = 2.6
	cyl.height = 140.0
	cyl.radial_segments = 16
	beam.mesh = cyl
	var bmat := _flash_mesh(Color(1.0, 0.32, 0.14), 8.5)
	beam.material_override = bmat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	beam.global_position = pos + Vector3(0.0, 55.0, 0.0)
	var tw := beam.create_tween()
	tw.tween_property(beam, "scale", Vector3(0.08, 1.0, 0.08), 0.85).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(bmat, "albedo_color:a", 0.0, 0.85)
	tw.tween_callback(beam.queue_free)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.4
	tor.outer_radius = 1.9
	ring.mesh = tor
	var rmat := _flash_mesh(Color(1.0, 0.72, 0.18), 7.0)
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	ring.global_position = pos
	ring.rotation.x = PI * 0.5
	var tw2 := ring.create_tween()
	tw2.tween_property(ring, "scale", Vector3(8.5, 8.5, 8.5), 0.7).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.7)
	tw2.tween_callback(ring.queue_free)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.45, 0.18)
	l.light_energy = 10.0
	l.omni_range = 32.0
	l.shadow_enabled = false
	root.add_child(l)
	l.global_position = pos
	var tw3 := l.create_tween()
	tw3.tween_property(l, "light_energy", 0.0, 0.75)
	tw3.tween_callback(l.queue_free)

# --- 0.9.0 procedural combat & movement SFX ----------------------------------

static var _sfx_cache: Dictionary = {}

## Lightweight procedural AudioStreamWAV synthesizer routed to the SFX bus.
## Null-host and headless safe; caches PCM buffers per sound kind.
static func play_sfx(host: Node, kind: String, pitch_scale := 1.0, volume_db := -6.0) -> void:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		return
	var stream: AudioStream = _get_sfx_stream(kind)
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	p.pitch_scale = clampf(pitch_scale, 0.4, 2.5)
	p.volume_db = volume_db
	host.add_child(p)
	p.play()
	_despawn(p, 0.65)

static func _get_sfx_stream(kind: String) -> AudioStream:
	if _sfx_cache.has(kind):
		return _sfx_cache[kind] as AudioStream
	var asset_path := "res://assets/audio/sfx_%s.wav" % kind
	if ResourceLoader.exists(asset_path):
		var loaded := ResourceLoader.load(asset_path)
		if loaded is AudioStream:
			_sfx_cache[kind] = loaded
			return loaded as AudioStream
	var sr := 22050
	var dur := 0.14
	match kind:
		"laser": dur = 0.10
		"disc": dur = 0.24
		"rail": dur = 0.26
		"hit": dur = 0.065
		"crit": dur = 0.14
		"kill": dur = 0.22
		"explosion": dur = 0.36
		"land": dur = 0.14
		"jet": dur = 0.16
		"hurt": dur = 0.16
		"pickup": dur = 0.18
		"swap": dur = 0.09
		"overheat": dur = 0.28
		"shield_break": dur = 0.30
		"enemy_charge": dur = 0.22
		"enemy_shot": dur = 0.14
		"boost": dur = 0.34
		"boss_spawn": dur = 0.55
		_: return null
	var count := int(sr * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for i in count:
		var u: float = float(i) / float(max(count - 1, 1))
		var env: float = pow(1.0 - u, 1.8)
		var sample := 0.0
		match kind:
			"laser":
				var freq: float = lerpf(1180.0, 290.0, pow(u, 0.6))
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.65 + sin(phase * 2.0) * 0.25 + rng.randf_range(-0.15, 0.15)) * env
			"disc":
				var freq: float = lerpf(320.0, 95.0, pow(u, 0.55))
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.6 + sin(phase * 2.5) * 0.3 + rng.randf_range(-0.2, 0.2)) * pow(1.0 - u, 1.35)
			"rail":
				var freq: float = lerpf(2400.0, 140.0, pow(u, 0.42))
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.55 + sin(phase * 3.0) * 0.25 + rng.randf_range(-0.45, 0.45)) * pow(1.0 - u, 1.45)
			"hit":
				var freq: float = lerpf(1650.0, 980.0, u)
				phase += TAU * freq / float(sr)
				sample = sin(phase) * pow(1.0 - u, 2.4) * 0.85
			"crit":
				var freq: float = 1380.0 if u < 0.42 else 2070.0
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.72 + sin(phase * 1.5) * 0.28) * pow(1.0 - u, 1.5)
			"kill":
				var freq: float = 660.0 if u < 0.35 else (990.0 if u < 0.68 else 1320.0)
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.7 + sin(phase * 1.5) * 0.3) * pow(1.0 - u, 1.2)
			"explosion":
				var freq: float = lerpf(150.0, 34.0, pow(u, 0.5))
				phase += TAU * freq / float(sr)
				var boom: float = sin(phase) * 0.55
				var crackle: float = rng.randf_range(-1.0, 1.0) * 0.55
				sample = (boom + crackle) * pow(1.0 - u, 1.5)
			"land":
				var freq: float = lerpf(135.0, 48.0, u)
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.6 + rng.randf_range(-0.4, 0.4)) * pow(1.0 - u, 2.1)
			"jet":
				var freq: float = lerpf(180.0, 340.0, u)
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.35 + rng.randf_range(-0.6, 0.6)) * sin(u * PI) * 0.75
			"hurt":
				var freq: float = lerpf(240.0, 85.0, u)
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.75 + rng.randf_range(-0.35, 0.35)) * env
			"pickup":
				var freq: float = lerpf(580.0, 1240.0, u)
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.75 + sin(phase * 2.0) * 0.2) * pow(1.0 - u, 1.3)
			"swap":
				var freq: float = lerpf(420.0, 860.0, u)
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.5 + rng.randf_range(-0.25, 0.25)) * pow(1.0 - u, 2.0)
			"overheat":
				var freq: float = lerpf(920.0, 260.0, u)
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.22 + rng.randf_range(-0.78, 0.78)) * sin(u * PI) * 0.85
			"shield_break":
				var freq: float = lerpf(1800.0, 190.0, pow(u, 0.65))
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.45 + sin(phase * 2.7) * 0.3 + rng.randf_range(-0.4, 0.4)) * pow(1.0 - u, 1.3)
			"enemy_charge":
				var freq: float = lerpf(260.0, 1120.0, u * u)
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.7 + sin(phase * 1.5) * 0.2) * sin(u * PI) * 0.65
			"boost":
				var freq: float = lerpf(280.0, 1480.0, pow(u, 0.55))
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.55 + sin(phase * 2.0) * 0.25 + rng.randf_range(-0.35, 0.35)) * sin(u * PI) * 0.9
			"boss_spawn":
				var freq: float = lerpf(118.0, 46.0, pow(u, 0.65))
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.65 + sin(phase * 1.5) * 0.35 + sin(phase * 2.0) * 0.2) * pow(1.0 - u, 0.85) * 0.95
			"enemy_shot":
				var freq: float = lerpf(780.0, 180.0, pow(u, 0.55))
				phase += TAU * freq / float(sr)
				sample = (sin(phase) * 0.6 + sin(phase * 2.2) * 0.25 + rng.randf_range(-0.2, 0.2)) * env
		var val := clampi(int(sample * 11000.0), -32767, 32767)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	_sfx_cache[kind] = wav
	return wav
