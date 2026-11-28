extends Node3D

# WORLD — procedural open terrain + shrines + enemy spawns (0.7.0 living ground)
# 0.7.0: the displaced terrain gets per-vertex biome tinting (snow / rock /
# aether lichen), two wind layers follow the player (snow motes + ground
# streaks), vegetation sways and pulses in a custom vertex shader, and the
# detail scatter is denser and biased toward the play space so the frontier
# no longer reads as desolate.
# Seamless pass: mound meshes share the terrain's biome tint / noise / normal
# material, an EdgeSkirt apron hides the map border, vertex AO + a procedural
# normal map + a second detail noise layer unify the shading, and rim rubble +
# snow drifts bridge the mound/terrain intersections.

# Sway shader shared by frost fronds + glow reeds. The MultiMesh per-instance
# color arrives as COLOR (captured into v_tint); the bend weight comes from
# the local Y of the cone so the base stays planted.
const SWAY_SHADER := """
shader_type spatial;

uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 glow_color : source_color = vec3(0.3, 1.0, 0.75);
uniform float glow_energy : hint_range(0.0, 4.0) = 0.0;
uniform float sway_amp : hint_range(0.0, 0.5) = 0.06;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.4;
uniform float base_half : hint_range(0.01, 10.0) = 0.75;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float rough : hint_range(0.0, 1.0) = 0.9;

varying vec3 v_tint;

void vertex() {
	v_tint = COLOR.rgb;
	float bend = clamp((VERTEX.y + base_half) / (2.0 * base_half), 0.0, 1.0);
	bend *= bend;
	float phase = TIME * sway_speed + MODEL_MATRIX[3].x * 0.21 + MODEL_MATRIX[3].z * 0.17;
	VERTEX.x += sin(phase) * sway_amp * bend;
	VERTEX.z += sin(phase * 0.73 + 1.7) * sway_amp * 0.7 * bend;
}

void fragment() {
	ALBEDO = tint * v_tint;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	if (glow_energy > 0.0) {
		float p = 1.0 + pulse * sin(TIME * 1.9 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29);
		EMISSION = glow_color * glow_energy * p;
	}
}
"""

# biome tints multiply the terrain albedo (vertex_color_use_as_albedo)
const TERRAIN_SNOW := Color(1.05, 1.08, 1.16)
const TERRAIN_ROCK := Color(0.50, 0.55, 0.70)
const TERRAIN_LICHEN := Color(0.62, 1.30, 1.10)

@export var terrain_size := 1800.0
@export var enemy_count := 14
@export var enemy_v2_weight := 0.25
@export var shrine_count := 5

var player: Node3D
var _patch_noise: FastNoiseLite = null   # biome patch noise (seed 4242)
var _sway_shader: Shader = null          # lazily built, shared by vegetation
var _wind: GPUParticles3D = null         # drifting snow motes (follows player)
var _gusts: GPUParticles3D = null        # ground-level wind streak layer
var _hill_spots: Array[Vector3] = []     # mound centers (rim scatter / seam dress)
var _hill_radii: Array[float] = []       # mound radii (rim scatter / seam dress)

func _ready():
	player = get_tree().get_first_node_in_group("player")
	if not player:
		player = get_parent().find_child("Player", true, false)
	_patch_noise = FastNoiseLite.new()
	_patch_noise.seed = 4242
	_patch_noise.frequency = 0.0016
	_patch_noise.fractal_octaves = 3
	generate_terrain()
	spawn_shrines()
	spawn_enemies()
	spawn_props()
	spawn_environment_details()
	spawn_ambient_wind()
	_lift_player_above_terrain()
	# fog + sky setup already via WorldEnvironment in main

func _process(_delta):
	# keep the wind layers centered on the player so ambience never runs out
	if _wind == null and _gusts == null:
		return
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if _wind:
		_wind.global_position = player.global_position + Vector3(0, 7.0, 0)
	if _gusts:
		_gusts.global_position = player.global_position

func generate_terrain():
	# 0.6.0: REAL displaced terrain. Vertices follow get_height(), normals are
	# analytic central differences, and collision is a trimesh built straight
	# from the visible mesh (no more flat box + floating hill colliders).
	# 0.7.0: 128×128 resolution + per-vertex biome tint (_terrain_tint) and a
	# seamless pass (vertex AO, procedural normals, edge skirt, tinted mounds).
	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	var res := 128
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
	# analytic normals (central difference, eps 2 m) for smooth lighting +
	# per-vertex biome tint (slope from normal.y, height and patch noise) +
	# vertex AO from the laplacian (concave basins sit in shadow, convex crests
	# catch light) so the surface reads as one continuous body
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	normals.resize(verts.size())
	colors.resize(verts.size())
	for i in verts.size():
		var v: Vector3 = verts[i]
		var e := 2.0
		var hx_p := get_height(v.x + e, v.z)
		var hx_m := get_height(v.x - e, v.z)
		var hz_p := get_height(v.x, v.z + e)
		var hz_m := get_height(v.x, v.z - e)
		var n := Vector3(-(hx_p - hx_m), 2.0 * e, -(hz_p - hz_m)).normalized()
		var lap: float = hx_p + hx_m + hz_p + hz_m - 4.0 * v.y
		var ao: float = clamp(1.0 - lap * 7.0, 0.82, 1.08)
		normals[i] = n
		colors[i] = _terrain_tint(v.x, v.z, n.y, ao)
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	terrain.mesh = am
	# noise albedo × per-vertex biome tint (helper sets vertex_color_use_as_albedo)
	# + subtle procedural normal map and a second noise detail layer (0.7.0)
	terrain.material_override = _make_noise_material(Color(0.30, 0.34, 0.42), 0.96, 0.05, 0.0075, 16.0,
		Color(0, 0, 0, 0), 0.0, 0.7, true)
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

	# 0.7.0 seamless horizon: apron ring along all four map edges (visual only)
	add_child(_build_edge_skirt(terrain.material_override))

	# 55 smooth mounds for extra ski relief — snapped onto the new surface.
	# 0.7.0 seamless pass: every mound is rebuilt as an ArrayMesh whose vertices
	# carry the SAME biome tint the terrain has at that spot, and shares the
	# terrain's noise/normal material style — the intersection ring reads as a
	# soft snow crest instead of a color seam. Rim data is stored for the
	# bridging scatter (hill rubble + snow drifts).
	_hill_spots.clear()
	_hill_radii.clear()
	var hill_mat := _make_noise_material(Color(0.30, 0.34, 0.42), 0.96, 0.05, 0.0075, 2.5,
		Color(0, 0, 0, 0), 0.0, 0.55)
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
		hill.position = Vector3(hx, base_y + hh*0.25 - 1.2, hz)
		hill.scale.y = 0.55
		hill.mesh = _make_hill_mesh(hm, hill.position, 0.55)
		hill.material_override = hill_mat
		add_child(hill)
		_hill_spots.append(hill.position)
		_hill_radii.append(hr)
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
	var ene
	if randf() < enemy_v2_weight:
		ene = preload("res://scenes/enemy_v2.tscn").instantiate()
	else:
		ene = preload("res://scenes/enemy.tscn").instantiate()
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
	for i in 30:
		var bp := _biased_point(rng, half, 45.0)
		var bx = bp.x
		var bz = bp.y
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
	var rock_mm := _make_multimesh("RockField", rock_mesh, 320)
	for i in 320:
		var rp := _biased_point(rng, half, 30.0)
		var rx = rp.x
		var rz = rp.y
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
	var shard_mm := _make_multimesh("IceShards", shard_mesh, 150)
	for i in 150:
		var sp := _biased_point(rng, half, 35.0)
		var sx = sp.x
		var sz = sp.y
		var ss = rng.randf_range(0.5, 1.7)
		var sb := Basis.from_euler(Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(0, TAU), rng.randf_range(-0.28, 0.28))).scaled(Vector3.ONE * ss)
		shard_mm.multimesh.set_instance_transform(i, Transform3D(sb, Vector3(sx, get_height(sx, sz) + ss * 0.8, sz)))
		shard_mm.multimesh.set_instance_color(i, Color(0.85, 0.97, 1.0) * rng.randf_range(0.8, 1.15))
	add_child(shard_mm)

	# --- frost fronds (vegetation, clustered, swaying) ---
	var frond_mesh := CylinderMesh.new()
	frond_mesh.top_radius = 0.0
	frond_mesh.bottom_radius = 0.14
	frond_mesh.height = 1.5
	frond_mesh.radial_segments = 5
	frond_mesh.material = _make_sway_material(Color(0.34, 0.62, 0.56), Color(0.45, 1.0, 0.8), 0.5, 0.05, 1.2, 0.75, 0.25)
	var clusters: Array[Vector2] = []
	for i in 72:
		clusters.append(_biased_point(rng, half, 40.0))
	var frond_mm := _make_multimesh("FrostFronds", frond_mesh, 792)
	for ci in 72:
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

	# --- aether moss (glowing lichen lenses hugging the surface) ---
	var moss_mesh := SphereMesh.new()
	moss_mesh.radius = 1.5
	moss_mesh.height = 0.4
	moss_mesh.radial_segments = 12
	moss_mesh.rings = 6
	moss_mesh.material = _make_noise_material(Color(0.35, 0.85, 0.75), 0.5, 0.0, 0.06, 3.0, Color(0.30, 1.0, 0.80), 1.1)
	var moss_mm := _make_multimesh("AetherMoss", moss_mesh, 216)
	moss_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var moss_i := 0
	for ci in 72:
		var cc: Vector2 = clusters[ci]
		for _k in 3:
			var mx = cc.x + rng.randf_range(-7.0, 7.0)
			var mz = cc.y + rng.randf_range(-7.0, 7.0)
			var ms = rng.randf_range(0.5, 1.3)
			var mb := Basis.from_euler(Vector3(0.0, rng.randf_range(0, TAU), 0.0)).scaled(Vector3(ms, ms * 0.6, ms))
			moss_mm.multimesh.set_instance_transform(moss_i, Transform3D(mb, Vector3(mx, get_height(mx, mz) - 0.05, mz)))
			moss_mm.multimesh.set_instance_color(moss_i, Color(0.55, 1.0, 0.85).lerp(Color(0.35, 0.9, 1.0), rng.randf()) * rng.randf_range(0.7, 1.05))
			moss_i += 1
	add_child(moss_mm)

	# --- glow reeds (swaying emissive stalks) + accent lights on moss beds ---
	var reed_mesh := CylinderMesh.new()
	reed_mesh.top_radius = 0.015
	reed_mesh.bottom_radius = 0.06
	reed_mesh.height = 2.4
	reed_mesh.radial_segments = 5
	reed_mesh.material = _make_sway_material(Color(0.25, 0.9, 0.72), Color(0.3, 1.0, 0.75), 1.6, 0.07, 1.0, 1.2, 0.35, 0.6)
	var reed_mm := _make_multimesh("GlowReeds", reed_mesh, 120)
	for i in 120:
		var rp2 := _biased_point(rng, half, 40.0)
		var gx = rp2.x
		var gz = rp2.y
		var gs = rng.randf_range(0.5, 1.6)
		var gb := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0, TAU), rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * gs)
		reed_mm.multimesh.set_instance_transform(i, Transform3D(gb, Vector3(gx, get_height(gx, gz) + gs * 1.0, gz)))
		reed_mm.multimesh.set_instance_color(i, Color(0.85, 1.0, 0.9) * rng.randf_range(0.8, 1.1))
	add_child(reed_mm)
	for i in 8:
		var cc: Vector2 = clusters[(i * 9) % 72]
		var reed_light := OmniLight3D.new()
		reed_light.light_color = Color(0.3, 1.0, 0.75)
		reed_light.light_energy = 1.1
		reed_light.omni_range = 9.0
		reed_light.shadow_enabled = false
		reed_light.position = Vector3(cc.x, get_height(cc.x, cc.y) + 1.6, cc.y)
		add_child(reed_light)

	# --- wreck plates (half-buried hull fragments) ---
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(3.2, 0.18, 2.2)
	plate_mesh.material = _make_noise_material(Color(0.2, 0.21, 0.25), 0.55, 0.6, 0.04, 2.0)
	var plate_mm := _make_multimesh("WreckPlates", plate_mesh, 70)
	for i in 70:
		var wp := _biased_point(rng, half, 60.0)
		var wx = wp.x
		var wz = wp.y
		var wb := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4)))
		plate_mm.multimesh.set_instance_transform(i, Transform3D(wb, Vector3(wx, get_height(wx, wz) + 0.14, wz)))
		plate_mm.multimesh.set_instance_color(i, Color(0.7, 0.75, 0.85) * rng.randf_range(0.6, 1.0))
	add_child(plate_mm)

	# --- long wreck beams (crashed struts sticking out of the ground) ---
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(0.5, 0.5, 8.0)
	beam_mesh.material = _make_noise_material(Color(0.18, 0.19, 0.23), 0.6, 0.65, 0.04, 2.0)
	var beam_mm := _make_multimesh("WreckBeams", beam_mesh, 34)
	for i in 34:
		var ep := _biased_point(rng, half, 60.0)
		var ex = ep.x
		var ez = ep.y
		var eb := Basis.from_euler(Vector3(rng.randf_range(0.3, 1.1), rng.randf_range(0, TAU), rng.randf_range(-0.6, 0.6)))
		beam_mm.multimesh.set_instance_transform(i, Transform3D(eb, Vector3(ex, get_height(ex, ez) + 0.9, ez)))
	add_child(beam_mm)

	# --- frost spires (tall ice-rock needles; vertical landmarks) ---
	var spire_mesh := CylinderMesh.new()
	spire_mesh.top_radius = 0.05
	spire_mesh.bottom_radius = 0.9
	spire_mesh.height = 10.0
	spire_mesh.radial_segments = 6
	spire_mesh.material = _make_noise_material(Color(0.33, 0.40, 0.52), 0.85, 0.05, 0.03, 3.0, Color(0.30, 0.75, 1.0), 0.35)
	var spire_mm := _make_multimesh("FrostSpires", spire_mesh, 26)
	for i in 26:
		var sp2 := _biased_point(rng, half, 90.0)
		var sp_y = get_height(sp2.x, sp2.y)
		var ss = rng.randf_range(0.55, 1.5)
		var sb := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0, TAU), rng.randf_range(-0.12, 0.12))).scaled(Vector3(ss, ss, ss))
		spire_mm.multimesh.set_instance_transform(i, Transform3D(sb, Vector3(sp2.x, sp_y + 10.0 * ss * 0.42, sp2.y)))
		spire_mm.multimesh.set_instance_color(i, Color(0.85, 0.95, 1.0) * rng.randf_range(0.75, 1.05))
	add_child(spire_mm)

	# --- glacial ice arches (3 collidable landmarks) ---
	for i in 3:
		var ap := _biased_point(rng, half, 240.0)
		var ay = get_height(ap.x, ap.y)
		var arch_basis := Basis(Vector3.UP, rng.randf_range(0, TAU)) * Basis(Vector3.RIGHT, PI * 0.5)
		var tor := TorusMesh.new()
		# Godot torus: tube-center radius = (inner + outer) / 2, thickness = (outer - inner) / 2
		tor.inner_radius = 5.5
		tor.outer_radius = 7.7
		tor.rings = 28
		tor.ring_segments = 8
		var arch := MeshInstance3D.new()
		arch.name = "IceArch%d" % i
		arch.mesh = tor
		arch.material_override = _make_noise_material(Color(0.50, 0.75, 0.95), 0.3, 0.0, 0.04, 2.0, Color(0.35, 0.85, 1.0), 1.0)
		arch.transform = Transform3D(arch_basis, Vector3(ap.x, ay + 0.8, ap.y))
		add_child(arch)
		# leg colliders so crashing into an arch leg actually stops you
		var arch_r: float = (tor.inner_radius + tor.outer_radius) * 0.5
		for s in [-1.0, 1.0]:
			var leg_body := StaticBody3D.new()
			leg_body.collision_layer = 1
			leg_body.collision_mask = 0
			leg_body.position = arch.position + arch_basis * Vector3(s * arch_r, -0.2, 0.0)
			var leg_cs := CollisionShape3D.new()
			var leg_box := BoxShape3D.new()
			leg_box.size = Vector3(1.8, 5.0, 1.8)
			leg_cs.shape = leg_box
			leg_body.add_child(leg_cs)
			add_child(leg_body)

	# 0.7.0 seam bridging: rubble + drift lenses hugging every mound rim so the
	# sphere/terrain intersection reads as a natural debris field, not a seam.
	# Separate rng stream (seed 777) keeps the 2026 layout above untouched.
	var rim_rng = RandomNumberGenerator.new()
	rim_rng.seed = 777
	var mound_count := _hill_spots.size()
	if mound_count > 0:
		var rubble_mm := _make_multimesh("HillRubble", rock_mesh, mound_count * 5)
		for i in mound_count:
			var centre: Vector3 = _hill_spots[i]
			var radius: float = _hill_radii[i]
			for k in 5:
				var ring := radius * rim_rng.randf_range(0.72, 1.18)
				var ang := rim_rng.randf_range(0.0, TAU)
				var rx := centre.x + cos(ang) * ring
				var rz := centre.z + sin(ang) * ring
				var rs := rim_rng.randf_range(0.5, 1.6)
				var rb := Basis.from_euler(Vector3(rim_rng.randf_range(-0.5, 0.5), rim_rng.randf_range(0, TAU), rim_rng.randf_range(-0.5, 0.5))).scaled(Vector3.ONE * rs)
				rubble_mm.multimesh.set_instance_transform(i * 5 + k, Transform3D(rb, Vector3(rx, get_height(rx, rz) + 0.05, rz)))
				rubble_mm.multimesh.set_instance_color(i * 5 + k, Color(0.8, 0.85, 1.0).lerp(Color.WHITE, rim_rng.randf()) * rim_rng.randf_range(0.7, 1.05))
		add_child(rubble_mm)

		var drift_mesh := SphereMesh.new()
		drift_mesh.radius = 1.0
		drift_mesh.height = 0.5
		drift_mesh.radial_segments = 10
		drift_mesh.rings = 5
		drift_mesh.material = _make_noise_material(Color(0.44, 0.48, 0.60), 0.9, 0.0, 0.06, 3.0,
			Color(0, 0, 0, 0), 0.0, 0.5)
		var drift_mm := _make_multimesh("SnowDrifts", drift_mesh, mound_count * 3)
		drift_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mound_count:
			var dcentre: Vector3 = _hill_spots[i]
			var dradius: float = _hill_radii[i]
			for k in 3:
				var ring := dradius * rim_rng.randf_range(0.55, 1.05)
				var ang := rim_rng.randf_range(0.0, TAU)
				var dx := dcentre.x + cos(ang) * ring
				var dz := dcentre.z + sin(ang) * ring
				var db := Basis.from_euler(Vector3(0.0, rim_rng.randf_range(0, TAU), 0.0)).scaled(Vector3(rim_rng.randf_range(1.4, 3.2), rim_rng.randf_range(0.18, 0.4), rim_rng.randf_range(1.0, 2.0)))
				drift_mm.multimesh.set_instance_transform(i * 3 + k, Transform3D(db, Vector3(dx, get_height(dx, dz) - 0.10, dz)))
				drift_mm.multimesh.set_instance_color(i * 3 + k, Color(0.85, 0.92, 1.0) * rim_rng.randf_range(0.85, 1.05))
		add_child(drift_mm)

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

func _terrain_tint(x: float, z: float, ny: float, ao := 1.0) -> Color:
	# 0.7.0 biome tint per terrain vertex: snow fields, exposed rock on steep
	# walls, teal aether lichen in low noise-rich basins. Multiplies the terrain
	# albedo because the noise material sets vertex_color_use_as_albedo.
	# `ao` (optional) carries the vertex curvature term so mounds and terrain
	# can share the exact same shading.
	var slope: float = clamp((1.0 - ny) * 3.2, 0.0, 1.0)
	var patch: float = 0.5
	if _patch_noise != null:
		patch = _patch_noise.get_noise_2d(x, z) * 0.5 + 0.5
	var basin: float = clamp(0.55 - get_height(x, z) * 0.018, 0.0, 1.0)
	var rock_f: float = clamp(slope * 0.95 + patch * 0.35 - 0.22, 0.0, 1.0)
	var moss_f: float = clamp(patch * 1.2 + basin * 0.5 - slope * 1.4 - 0.40, 0.0, 1.0)
	var col: Color = TERRAIN_SNOW.lerp(TERRAIN_ROCK, rock_f)
	col = col.lerp(TERRAIN_LICHEN, moss_f)
	return col * (0.9 + patch * 0.2) * ao

func _make_hill_mesh(hm: SphereMesh, pos: Vector3, y_scale: float) -> ArrayMesh:
	# 0.7.0 seamless mounds: bake the terrain's own biome tint (sampled at each
	# vertex's world XZ, with the terrain's laplacian AO) so a mound blends into
	# the surface beneath it instead of showing a color seam at the crossing.
	var arrays := hm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	var e := 2.0
	for i in verts.size():
		var v: Vector3 = verts[i]
		var wx: float = pos.x + v.x
		var wz: float = pos.z + v.z
		var hx_p := get_height(wx + e, wz)
		var hx_m := get_height(wx - e, wz)
		var hz_p := get_height(wx, wz + e)
		var hz_m := get_height(wx, wz - e)
		var denom := sqrt((hx_p - hx_m) * (hx_p - hx_m) + 4.0 * e * e + (hz_p - hz_m) * (hz_p - hz_m))
		var ny: float = 1.0
		if denom > 0.0001:
			ny = (2.0 * e) / denom
		var lap: float = hx_p + hx_m + hz_p + hz_m - 4.0 * get_height(wx, wz)
		var ao: float = clamp(1.0 - lap * 7.0, 0.82, 1.08)
		colors[i] = _terrain_tint(wx, wz, ny, ao)
	arrays[Mesh.ARRAY_COLOR] = colors
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

func _build_edge_skirt(mat: Material) -> MeshInstance3D:
	# 0.7.0 seamless horizon: an apron ring dropping 45 m along all four map
	# edges, sharing the terrain material + biome tint so the border reads as a
	# plateau falling into the fog instead of a paper-thin edge (visual only).
	var half := terrain_size * 0.5
	var segs := 64
	var corners := [Vector2(-half, half), Vector2(half, half), Vector2(half, -half), Vector2(-half, -half)]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for s in 4:
		var a: Vector2 = corners[s]
		var b: Vector2 = corners[(s + 1) % 4]
		var mid_x: float = (a.x + b.x) * 0.5
		var mid_z: float = (a.y + b.y) * 0.5
		var inward := Vector3(-mid_x, 0.0, -mid_z).normalized()
		var base := verts.size()
		for j in segs + 1:
			var t := float(j) / float(segs)
			var p: Vector2 = a.lerp(b, t)
			var ty := get_height(p.x, p.y)
			var tint: Color = _terrain_tint(p.x, p.y, 1.0)
			verts.append(Vector3(p.x, ty - 0.05, p.y))
			normals.append(inward)
			colors.append(tint)
			uvs.append(Vector2(t * 12.0, 0.0))
			verts.append(Vector3(p.x, ty - 45.0, p.y))
			normals.append(inward)
			colors.append(tint * 0.55)
			uvs.append(Vector2(t * 12.0, 4.0))
		for j in segs:
			var i0 := base + j * 2
			idx.append(i0)
			idx.append(i0 + 2)
			idx.append(i0 + 1)
			idx.append(i0 + 1)
			idx.append(i0 + 2)
			idx.append(i0 + 3)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var skirt := MeshInstance3D.new()
	skirt.name = "EdgeSkirt"
	skirt.mesh = am
	skirt.material_override = mat
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return skirt

func _biased_point(rng: RandomNumberGenerator, half: float, min_r: float) -> Vector2:
	# 0.7.0 scatter: uniform angle, radius biased toward the play space so the
	# 1800 m map reads dense around the spawn instead of empty everywhere.
	var ang := rng.randf_range(0.0, TAU)
	var rmax := half * 0.96
	var rad := min_r + (rmax - min_r) * pow(rng.randf(), 1.8)
	return Vector2(cos(ang) * rad, sin(ang) * rad)

func spawn_ambient_wind():
	# 0.7.0: two world-space wind layers that follow the player in _process —
	# fine drifting snow motes + fast ground-level streaks. Pure ambience:
	# no collision, no gameplay effect (fixed_fps 30, one draw pass each).
	var dot_quad := QuadMesh.new()
	dot_quad.size = Vector2(0.075, 0.075)
	dot_quad.material = _make_mote_material(0.6)
	_wind = GPUParticles3D.new()
	_wind.name = "SnowDrift"
	_wind.amount = 720
	_wind.lifetime = 9.0
	_wind.preprocess = 9.0
	_wind.fixed_fps = 30
	_wind.local_coords = false
	_wind.visibility_aabb = AABB(Vector3(-95, -30, -95), Vector3(190, 60, 190))
	_wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mote_pm := ParticleProcessMaterial.new()
	mote_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mote_pm.emission_box_extents = Vector3(60, 18, 60)
	mote_pm.direction = Vector3(0.9, -0.35, 0.35).normalized()
	mote_pm.spread = 22.0
	mote_pm.initial_velocity_min = 1.2
	mote_pm.initial_velocity_max = 3.4
	mote_pm.gravity = Vector3(0.4, -0.8, 0.15)
	mote_pm.turbulence_enabled = true
	mote_pm.turbulence_noise_strength = 0.6
	mote_pm.turbulence_noise_scale = 2.2
	mote_pm.scale_min = 0.5
	mote_pm.scale_max = 1.6
	mote_pm.color_ramp = _fade_ramp(0.55)
	_wind.process_material = mote_pm
	_wind.draw_pass_1 = dot_quad
	add_child(_wind)

	var streak_quad := QuadMesh.new()
	streak_quad.size = Vector2(0.7, 0.14)
	streak_quad.material = _make_mote_material(0.8)
	_gusts = GPUParticles3D.new()
	_gusts.name = "WindGusts"
	_gusts.amount = 90
	_gusts.lifetime = 1.6
	_gusts.preprocess = 1.6
	_gusts.fixed_fps = 30
	_gusts.local_coords = false
	_gusts.visibility_aabb = AABB(Vector3(-100, -8, -100), Vector3(200, 18, 200))
	_gusts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gust_pm := ParticleProcessMaterial.new()
	gust_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	gust_pm.emission_box_extents = Vector3(55, 2.5, 55)
	gust_pm.direction = Vector3(0.92, 0.04, 0.38).normalized()
	gust_pm.spread = 8.0
	gust_pm.initial_velocity_min = 14.0
	gust_pm.initial_velocity_max = 24.0
	gust_pm.gravity = Vector3(0.0, -0.4, 0.0)
	gust_pm.scale_min = 0.6
	gust_pm.scale_max = 1.6
	gust_pm.color_ramp = _fade_ramp(0.35)
	_gusts.process_material = gust_pm
	_gusts.draw_pass_1 = streak_quad
	add_child(_gusts)

func _fade_ramp(alpha: float) -> GradientTexture1D:
	# soft in/out alpha over the particle lifetime
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.15, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 0), Color(1, 1, 1, alpha), Color(1, 1, 1, alpha), Color(1, 1, 1, 0)])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex

func _make_mote_material(alpha: float) -> StandardMaterial3D:
	# unshaded soft dot used by both wind layers (snow drift quad)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_dot_texture()
	mat.albedo_color = Color(1, 1, 1, alpha)
	mat.disable_receive_shadows = true
	return mat

func _soft_dot_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	return tex

func _make_sway_material(tint: Color, glow: Color, glow_energy: float, sway_amp: float,
		sway_speed: float, base_half: float, pulse: float, rough := 0.9) -> ShaderMaterial:
	# 0.7.0: vegetation material — wind sway + glow pulse, per-instance color.
	if _sway_shader == null:
		_sway_shader = Shader.new()
		_sway_shader.code = SWAY_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _sway_shader
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("glow_color", glow)
	mat.set_shader_parameter("glow_energy", glow_energy)
	mat.set_shader_parameter("sway_amp", sway_amp)
	mat.set_shader_parameter("sway_speed", sway_speed)
	mat.set_shader_parameter("base_half", base_half)
	mat.set_shader_parameter("pulse", pulse)
	mat.set_shader_parameter("rough", rough)
	return mat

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
		emission := Color(0, 0, 0, 0), emission_energy := 0.0, normal_scale := 0.0,
		detail := false) -> StandardMaterial3D:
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
	if normal_scale > 0.0:
		# 0.7.0: subtle procedural normal variation kills the "fresh mesh" look
		var n_noise := FastNoiseLite.new()
		n_noise.seed = 97
		n_noise.frequency = noise_freq * 2.4
		n_noise.fractal_octaves = 3
		var n_tex := NoiseTexture2D.new()
		n_tex.noise = n_noise
		n_tex.width = 256
		n_tex.height = 256
		n_tex.as_normal_map = true
		n_tex.bump_strength = 3.0
		mat.normal_enabled = true
		mat.normal_texture = n_tex
		mat.normal_scale = normal_scale
	if detail:
		# second overlapping noise layer at a different frequency (detail pass).
		# MUL = 3 (the DETAIL_BLEND_MODE_* enum is not exposed as a constant in
		# this 4.8 build) and the ramp is remapped 0.8..1.0 so the layer gently
		# varies the surface instead of darkening it.
		var d_noise := FastNoiseLite.new()
		d_noise.seed = 151
		d_noise.frequency = 0.05
		d_noise.fractal_octaves = 2
		var d_ramp := Gradient.new()
		d_ramp.set_color(0, Color(0.80, 0.80, 0.80, 1.0))
		d_ramp.set_color(1, Color(1.0, 1.0, 1.0, 1.0))
		var d_tex := NoiseTexture2D.new()
		d_tex.noise = d_noise
		d_tex.color_ramp = d_ramp
		d_tex.width = 256
		d_tex.height = 256
		mat.detail_enabled = true
		mat.detail_albedo = d_tex
		mat.set("detail_blend_mode", 3)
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
