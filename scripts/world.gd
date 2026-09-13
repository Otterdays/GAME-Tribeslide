extends Node3D

# WORLD — procedural open terrain + shrines + enemy spawns

@export var terrain_size := 1800.0
@export var enemy_count := 14
@export var shrine_count := 5

var player: Node3D

func _ready():
	player = get_tree().get_first_node_in_group("player")
	if not player:
		player = get_parent().find_child("Player", true, false)
	generate_terrain()
	spawn_shrines()
	spawn_enemies()
	spawn_props()
	spawn_environment_details()
	_lift_player_above_terrain()
	# fog + sky setup already via WorldEnvironment in main

func generate_terrain():
	# 0.6.0: REAL displaced terrain. Vertices follow get_height(), normals are
	# analytic central differences, and collision is a trimesh built straight
	# from the visible mesh (no more flat box + floating hill colliders).
	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	var res := 96
	var plane := PlaneMesh.new()
	plane.size = Vector2(terrain_size, terrain_size)
	plane.subdivide_width = res
	plane.subdivide_depth = res
	var arrays := plane.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v: Vector3 = verts[i]
		v.y = get_height(v.x, v.z)
		verts[i] = v
	arrays[Mesh.ARRAY_VERTEX] = verts
	# analytic normals (central difference, eps 2 m) for smooth lighting
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in verts.size():
		var v: Vector3 = verts[i]
		var e := 2.0
		var dx := get_height(v.x + e, v.z) - get_height(v.x - e, v.z)
		var dz := get_height(v.x, v.z + e) - get_height(v.x, v.z - e)
		normals[i] = Vector3(-dx, 2.0 * e, -dz).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	terrain.mesh = am
	terrain.material_override = _make_noise_material(Color(0.30, 0.34, 0.42), 0.96, 0.05, 0.0075, 12.0)
	add_child(terrain)

	# trimesh collider from the same vertex data
	var idx_v = arrays[Mesh.ARRAY_INDEX]
	var idx := PackedInt32Array()
	if idx_v is PackedInt32Array:
		idx = idx_v
	else:
		idx.resize(verts.size())
		for i in verts.size():
			idx[i] = i
	var faces := PackedVector3Array()
	faces.resize(idx.size())
	for i in idx.size():
		faces[i] = verts[idx[i]]
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var ground_body := StaticBody3D.new()
	ground_body.name = "Terrain"
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = shape
	ground_body.add_child(col)
	add_child(ground_body)

	# 55 smooth mounds for extra ski relief — snapped onto the new surface
	var rng = RandomNumberGenerator.new()
	rng.seed = 1337
	var half = terrain_size * 0.5
	for i in range(55):
		var hx = rng.randf_range(-half*0.9, half*0.9)
		var hz = rng.randf_range(-half*0.9, half*0.9)
		# don't spawn too close to origin (keep spawn bowl clear)
		if Vector2(hx,hz).length() < 45: continue
		var hr = rng.randf_range(22, 58)
		var hh = rng.randf_range(6, 22)
		var base_y = get_height(hx, hz)
		var hill = MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = hr
		hm.height = hh*2
		hm.radial_segments = 24
		hm.rings = 12
		hill.mesh = hm
		hill.material_override = _make_noise_material(Color(0.28, 0.32, 0.40), 0.97, 0.03, 0.02, 6.0)
		hill.position = Vector3(hx, base_y + hh*0.25 - 1.2, hz)
		hill.scale.y = 0.55
		add_child(hill)
		var hill_body = StaticBody3D.new()
		hill_body.position = hill.position
		hill_body.collision_layer = 1
		var hs = CollisionShape3D.new()
		var sph = SphereShape3D.new()
		sph.radius = hr * 0.92
		hs.shape = sph
		hill_body.add_child(hs)
		add_child(hill_body)
		# ski-friendly: scale collision to be flatter
		hill_body.scale = Vector3(1, 0.55, 1)

func get_height(x,z) -> float:
	# pseudo hills using sin/cos + noise
	var a = sin(x*0.008) * 8 + cos(z*0.006) * 7
	var b = sin(x*0.02 + z*0.015)*3.5
	var c = cos((x+z)*0.003)*6
	return a + b + c

func spawn_shrines():
	var rng = RandomNumberGenerator.new()
	rng.seed = 42
	for i in shrine_count:
		var ang = rng.randf_range(0, TAU)
		var dist = rng.randf_range(120, terrain_size*0.45)
		# also ring placement
		var pos = Vector3(cos(ang)*dist, 0, sin(ang)*dist)
		# snap analytically to the displaced terrain (exact + deterministic)
		pos.y = get_height(pos.x, pos.z) + 0.6
		var shrine = preload("res://scenes/shrine.tscn").instantiate()
		shrine.position = pos
		shrine.shrine_id = i
		add_child(shrine)
		# soft teal ground halo under the shrine (radial gradient decal)
		var decal = Decal.new()
		var halo := Gradient.new()
		halo.set_color(0, Color(1, 1, 1, 0.9))
		halo.set_color(1, Color(1, 1, 1, 0.0))
		var halo_tex := GradientTexture2D.new()
		halo_tex.gradient = halo
		halo_tex.fill = GradientTexture2D.FILL_RADIAL
		halo_tex.fill_from = Vector2(0.5, 0.5)
		halo_tex.fill_to = Vector2(0.5, 0.0)
		halo_tex.width = 128
		halo_tex.height = 128
		decal.texture_albedo = halo_tex
		decal.size = Vector3(14,6,14)
		decal.modulate = Color(0.1,0.9,0.6,0.6)
		decal.position = pos + Vector3.DOWN*0.4
		add_child(decal)

func spawn_enemies():
	for i in enemy_count:
		_spawn_one_enemy()

func _spawn_one_enemy(at_pos=null):
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var pos: Vector3
	if at_pos != null:
		pos = at_pos + Vector3(rng.randf_range(-30,30), 10, rng.randf_range(-30,30))
	else:
		var ang = rng.randf_range(0, TAU)
		var dist = rng.randf_range(80, terrain_size*0.42)
		pos = Vector3(cos(ang)*dist, 14, sin(ang)*dist)
		# snap analytically to the displaced terrain (raycasts can miss in _ready)
		pos.y = get_height(pos.x, pos.z) + 10.0 + rng.randf_range(2, 7)
	var ene = preload("res://scenes/enemy.tscn").instantiate()
	ene.position = pos
	add_child(ene)

func on_enemy_killed(pos):
	# respawn drone elsewhere after delay
	await get_tree().create_timer(randf_range(7,13)).timeout
	if not is_inside_tree(): return
	var alive = get_tree().get_nodes_in_group("enemy").size()
	if alive < enemy_count:
		_spawn_one_enemy(pos)

func spawn_props():
	var rng = RandomNumberGenerator.new()
	rng.seed = 999
	# ruins / pillars — weathered tilt, analytically snapped to the terrain
	for i in 35:
		var x = rng.randf_range(-terrain_size*0.48, terrain_size*0.48)
		var z = rng.randf_range(-terrain_size*0.48, terrain_size*0.48)
		if Vector2(x,z).length() < 40: continue
		var y = get_height(x, z)
		var h = rng.randf_range(3.5, 9)
		var pillar = MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(rng.randf_range(1.8,3.2), h, rng.randf_range(1.8,3.2))
		pillar.mesh = pm
		pillar.material_override = _make_noise_material(Color(0.30, 0.32, 0.37), 0.9, 0.04, 0.02, 2.0)
		pillar.rotation = Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(0, TAU), rng.randf_range(-0.05, 0.05))
		pillar.position = Vector3(x, y + h*0.5 - 0.35, z)
		add_child(pillar)
		var body = StaticBody3D.new()
		body.position = pillar.position
		body.rotation = pillar.rotation
		body.collision_layer = 1
		var cs = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = pm.size
		cs.shape = box
		body.add_child(cs)
		add_child(body)
	# fallen slabs (toppled pillar segments, half-buried)
	for i in 26:
		var x = rng.randf_range(-terrain_size*0.48, terrain_size*0.48)
		var z = rng.randf_range(-terrain_size*0.48, terrain_size*0.48)
		if Vector2(x,z).length() < 50: continue
		var slab = MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(rng.randf_range(1.6,2.6), rng.randf_range(2.5,5.5), rng.randf_range(1.6,2.6))
		slab.mesh = sm
		slab.material_override = _make_noise_material(Color(0.27, 0.29, 0.34), 0.92, 0.05, 0.02, 2.0)
		slab.rotation = Vector3(PI*0.5 + rng.randf_range(-0.25, 0.25), rng.randf_range(0, TAU), rng.randf_range(-0.2, 0.2))
		slab.position = Vector3(x, get_height(x, z) + sm.size.y*0.18, z)
		add_child(slab)
		var sbody = StaticBody3D.new()
		sbody.position = slab.position
		sbody.rotation = slab.rotation
		sbody.collision_layer = 1
		var scs = CollisionShape3D.new()
		var sbox = BoxShape3D.new()
		sbox.size = sm.size
		scs.shape = sbox
		sbody.add_child(scs)
		add_child(sbody)
	# crystal pickups for vibe
	for i in 50:
		var x = rng.randf_range(-terrain_size*0.48, terrain_size*0.48)
		var z = rng.randf_range(-terrain_size*0.48, terrain_size*0.48)
		if Vector2(x,z).length() < 50: continue
		var y = get_height(x, z) + 0.6
		var crystal = MeshInstance3D.new()
		crystal.mesh = PrismMesh.new()
		crystal.mesh.size = Vector3(0.6, 1.2, 0.6)
		var cmat = StandardMaterial3D.new()
		cmat.emission_enabled = true
		cmat.emission = Color(0.15,0.95,0.6)
		cmat.emission_energy_multiplier = 2.5
		cmat.albedo_color = Color(0.3,1,0.7,0.85)
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		crystal.material_override = cmat
		crystal.position = Vector3(x,y,z)
		crystal.rotation.y = rng.randf_range(0,TAU)
		add_child(crystal)
		var tw = create_tween().set_loops()
		tw.tween_property(crystal, "position:y", y+0.35, 1.2 + rng.randf())
		tw.tween_property(crystal, "position:y", y, 1.2 + rng.randf())
		# Make it a core pickup Area
		var area = Area3D.new()
		area.position = crystal.position
		area.monitoring = true
		area.collision_mask = 2 # player layer 2?
		area.collision_layer = 4
		var cs2 = CollisionShape3D.new()
		var sph2 = SphereShape3D.new()
		sph2.radius = 1.6
		cs2.shape = sph2
		area.add_child(cs2)
		add_child(area)
		area.body_entered.connect(func(body):
			if body.is_in_group("player") and is_instance_valid(crystal):
				if body.has_method("add_cores"):
					body.add_cores(2)
				GameState.emit_signal("message", "+2 CORES", Color(0.5,1,0.7))
				crystal.queue_free()
				area.queue_free()
		)

func spawn_environment_details():
	# 0.6.0 dressing pass: boulders (solid cover), rock fields, ice shards,
	# frost fronds, glow reeds, wreck plates/beams and a half-buried hull.
	# Deterministic via seed 2026; MultiMeshes keep draw calls cheap.
	var rng = RandomNumberGenerator.new()
	rng.seed = 2026
	var half = terrain_size * 0.5

	# --- solid boulders (firefight cover) ---
	for i in 24:
		var bx = rng.randf_range(-half*0.95, half*0.95)
		var bz = rng.randf_range(-half*0.95, half*0.95)
		if Vector2(bx, bz).length() < 45: continue
		var br = rng.randf_range(2.2, 5.5)
		var boulder = MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = br
		bm.height = br * rng.randf_range(0.9, 1.4)
		bm.radial_segments = 10
		bm.rings = 5
		boulder.mesh = bm
		boulder.material_override = _make_noise_material(Color(0.26, 0.29, 0.36), 0.92, 0.08, 0.03, 3.0)
		var by = get_height(bx, bz) + br * 0.25
		boulder.position = Vector3(bx, by, bz)
		boulder.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, TAU), rng.randf_range(-0.3, 0.3))
		add_child(boulder)
		var bb = StaticBody3D.new()
		bb.collision_layer = 1
		bb.position = Vector3(bx, by, bz)
		var bc = CollisionShape3D.new()
		var bs = SphereShape3D.new()
		bs.radius = br * 0.9
		bc.shape = bs
		bb.add_child(bc)
		add_child(bb)

	# --- small rock scatter ---
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.6
	rock_mesh.height = 0.9
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 4
	rock_mesh.material = _make_noise_material(Color(0.24, 0.27, 0.34), 0.93, 0.08, 0.05, 2.0)
	var rock_mm := _make_multimesh("RockField", rock_mesh, 190)
	for i in 190:
		var rx = rng.randf_range(-half*0.98, half*0.98)
		var rz = rng.randf_range(-half*0.98, half*0.98)
		var rb := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4))).scaled(Vector3.ONE * rng.randf_range(0.4, 2.0))
		rock_mm.multimesh.set_instance_transform(i, Transform3D(rb, Vector3(rx, get_height(rx, rz) + 0.15, rz)))
		rock_mm.multimesh.set_instance_color(i, Color(0.8, 0.85, 1.0).lerp(Color.WHITE, rng.randf()) * rng.randf_range(0.7, 1.1))
	add_child(rock_mm)

	# --- ice shards (emissive cones punched through the surface) ---
	var shard_mesh := CylinderMesh.new()
	shard_mesh.top_radius = 0.02
	shard_mesh.bottom_radius = 0.32
	shard_mesh.height = 2.6
	shard_mesh.radial_segments = 7
	shard_mesh.material = _make_noise_material(Color(0.45, 0.8, 1.0), 0.25, 0.0, 0.05, 2.0, Color(0.35, 0.9, 1.0), 1.4)
	var shard_mm := _make_multimesh("IceShards", shard_mesh, 96)
	for i in 96:
		var sx = rng.randf_range(-half*0.97, half*0.97)
		var sz = rng.randf_range(-half*0.97, half*0.97)
		var ss = rng.randf_range(0.5, 1.7)
		var sb := Basis.from_euler(Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(0, TAU), rng.randf_range(-0.28, 0.28))).scaled(Vector3.ONE * ss)
		shard_mm.multimesh.set_instance_transform(i, Transform3D(sb, Vector3(sx, get_height(sx, sz) + ss * 0.8, sz)))
		shard_mm.multimesh.set_instance_color(i, Color(0.85, 0.97, 1.0) * rng.randf_range(0.8, 1.15))
	add_child(shard_mm)

	# --- frost fronds (vegetation, clustered) ---
	var frond_mesh := CylinderMesh.new()
	frond_mesh.top_radius = 0.0
	frond_mesh.bottom_radius = 0.14
	frond_mesh.height = 1.5
	frond_mesh.radial_segments = 5
	frond_mesh.material = _make_noise_material(Color(0.32, 0.6, 0.55), 0.85, 0.0, 0.09, 2.6, Color(0.45, 1.0, 0.8), 0.5)
	var clusters: Array[Vector2] = []
	for i in 40:
		clusters.append(Vector2(rng.randf_range(-half*0.95, half*0.95), rng.randf_range(-half*0.95, half*0.95)))
	var frond_mm := _make_multimesh("FrostFronds", frond_mesh, 440)
	for ci in 40:
		var cc: Vector2 = clusters[ci]
		for fi in 11:
			var fx = cc.x + rng.randf_range(-6.0, 6.0)
			var fz = cc.y + rng.randf_range(-6.0, 6.0)
			var fs = rng.randf_range(0.5, 1.7)
			var fb := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, TAU), rng.randf_range(-0.3, 0.3))).scaled(Vector3.ONE * fs)
			var ii: int = ci * 11 + fi
			frond_mm.multimesh.set_instance_transform(ii, Transform3D(fb, Vector3(fx, get_height(fx, fz) + fs * 0.55, fz)))
			frond_mm.multimesh.set_instance_color(ii, Color(0.75, 1.0, 0.9) * rng.randf_range(0.7, 1.1))
	add_child(frond_mm)

	# --- glow reeds + a few accent lights ---
	var reed_mesh := CylinderMesh.new()
	reed_mesh.top_radius = 0.015
	reed_mesh.bottom_radius = 0.06
	reed_mesh.height = 2.4
	reed_mesh.radial_segments = 5
	reed_mesh.material = _make_noise_material(Color(0.25, 0.9, 0.7), 0.6, 0.0, 0.07, 2.0, Color(0.3, 1.0, 0.75), 1.6)
	var reed_mm := _make_multimesh("GlowReeds", reed_mesh, 60)
	for i in 60:
		var gx = rng.randf_range(-half*0.9, half*0.9)
		var gz = rng.randf_range(-half*0.9, half*0.9)
		var gs = rng.randf_range(0.5, 1.6)
		var gb := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0, TAU), rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * gs)
		reed_mm.multimesh.set_instance_transform(i, Transform3D(gb, Vector3(gx, get_height(gx, gz) + gs * 1.0, gz)))
	add_child(reed_mm)
	for i in 5:
		var lx = rng.randf_range(-half*0.75, half*0.75)
		var lz = rng.randf_range(-half*0.75, half*0.75)
		var reed_light := OmniLight3D.new()
		reed_light.light_color = Color(0.3, 1.0, 0.75)
		reed_light.light_energy = 1.1
		reed_light.omni_range = 9.0
		reed_light.shadow_enabled = false
		reed_light.position = Vector3(lx, get_height(lx, lz) + 1.6, lz)
		add_child(reed_light)

	# --- wreck plates (half-buried hull fragments) ---
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(3.2, 0.18, 2.2)
	plate_mesh.material = _make_noise_material(Color(0.2, 0.21, 0.25), 0.55, 0.6, 0.04, 2.0)
	var plate_mm := _make_multimesh("WreckPlates", plate_mesh, 50)
	for i in 50:
		var wx = rng.randf_range(-half*0.96, half*0.96)
		var wz = rng.randf_range(-half*0.96, half*0.96)
		var wb := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4)))
		plate_mm.multimesh.set_instance_transform(i, Transform3D(wb, Vector3(wx, get_height(wx, wz) + 0.14, wz)))
		plate_mm.multimesh.set_instance_color(i, Color(0.7, 0.75, 0.85) * rng.randf_range(0.6, 1.0))
	add_child(plate_mm)

	# --- long wreck beams (crashed struts sticking out of the ground) ---
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(0.5, 0.5, 8.0)
	beam_mesh.material = _make_noise_material(Color(0.18, 0.19, 0.23), 0.6, 0.65, 0.04, 2.0)
	var beam_mm := _make_multimesh("WreckBeams", beam_mesh, 26)
	for i in 26:
		var ex = rng.randf_range(-half*0.96, half*0.96)
		var ez = rng.randf_range(-half*0.96, half*0.96)
		var eb := Basis.from_euler(Vector3(rng.randf_range(0.3, 1.1), rng.randf_range(0, TAU), rng.randf_range(-0.6, 0.6)))
		beam_mm.multimesh.set_instance_transform(i, Transform3D(eb, Vector3(ex, get_height(ex, ez) + 0.9, ez)))
	add_child(beam_mm)

	# --- half-buried crashed hull landmark ---
	var hull_x := 300.0
	var hull_z := -360.0
	var hull_y := get_height(hull_x, hull_z)
	var hull_mat := _make_noise_material(Color(0.21, 0.23, 0.28), 0.7, 0.55, 0.03, 2.0)
	var hull_main := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(34, 6, 11)
	hull_main.mesh = hm
	hull_main.material_override = hull_mat
	hull_main.position = Vector3(hull_x, hull_y + 1.4, hull_z)
	hull_main.rotation = Vector3(0.06, 0.7, 0.14)
	add_child(hull_main)
	var hbody = StaticBody3D.new()
	hbody.collision_layer = 1
	hbody.position = hull_main.position
	hbody.rotation = hull_main.rotation
	var hcs = CollisionShape3D.new()
	var hbox = BoxShape3D.new()
	hbox.size = hm.size
	hcs.shape = hbox
	hbody.add_child(hcs)
	add_child(hbody)
	# broken tail section snapped upward
	var tail_dir := Vector3(cos(0.7), 0.0, -sin(0.7))
	var hull_tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(11, 5, 8)
	hull_tail.mesh = tm
	hull_tail.material_override = hull_mat
	hull_tail.position = Vector3(hull_x, hull_y + 4.2, hull_z) + tail_dir * 20.0
	hull_tail.rotation = Vector3(0.2, 1.05, -0.5)
	add_child(hull_tail)
	var tbody = StaticBody3D.new()
	tbody.collision_layer = 1
	tbody.position = hull_tail.position
	tbody.rotation = hull_tail.rotation
	var tcs = CollisionShape3D.new()
	var tbox = BoxShape3D.new()
	tbox.size = tm.size
	tcs.shape = tbox
	tbody.add_child(tcs)
	add_child(tbody)
	# glowing reactor leak on the hull side
	var leak := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.6, 1.6, 4.0)
	leak.mesh = lm
	var lmat := StandardMaterial3D.new()
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.5, 0.15)
	lmat.emission_energy_multiplier = 3.0
	lmat.albedo_color = Color(1.0, 0.6, 0.25, 0.9)
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	leak.material_override = lmat
	leak.position = hull_main.position + Vector3(4.0, 1.8, 5.6)
	leak.rotation = hull_main.rotation
	add_child(leak)

func _make_multimesh(mm_name: String, mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mm := MultiMeshInstance3D.new()
	mm.name = mm_name
	mm.multimesh = MultiMesh.new()
	mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	mm.multimesh.use_colors = true
	mm.multimesh.mesh = mesh
	mm.multimesh.instance_count = count
	return mm

func _make_noise_material(tint: Color, rough: float, metal: float, noise_freq: float, uv_scale: float,
		emission := Color(0, 0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = metal
	mat.vertex_color_use_as_albedo = true
	var noise := FastNoiseLite.new()
	noise.seed = 73
	noise.frequency = noise_freq
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 256
	tex.height = 256
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat

func _lift_player_above_terrain():
	# terrain at origin is ~13 m high — make sure the spawn point isn't buried
	if player and player is Node3D and is_instance_valid(player):
		var min_y = get_height(player.global_position.x, player.global_position.z) + 2.5
		if player.global_position.y < min_y:
			player.global_position.y = min_y
