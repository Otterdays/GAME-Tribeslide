extends Node3D

# WORLD — procedural open terrain + shrines + enemy spawns (0.11.1 PBR frontier ground)
# 0.7.0–0.8.0: displaced terrain with per-vertex biome tinting (snow / rock /
# aether lichen), player-following wind layers, swaying vegetation, and
# center-biased detail scatter + rim rubble/drifts + EdgeSkirt.
# 0.11.1: world-space procedural PBR TERRAIN_SHADER shared by TerrainMesh,
# all 55 Hills, and EdgeSkirt — multi-scale wind-carved sastrugi ripples,
# stratified slope rock, reflective glacial ice basins, view-dependent snow
# micro-sparkle, pulsing aether lichen veins, and world-space normal relief
# with zero UV seams; 160×160 terrain resolution + ground scree/ice scatter.

# World-space procedural PBR shader shared by TerrainMesh, Hills, and EdgeSkirt.
# Evaluates multi-scale noise in world coordinates so terrain, mounds, and edge
# skirt meet with zero UV seams or texture-scale mismatch.
const TERRAIN_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_tint : source_color = vec3(0.34, 0.39, 0.48);
uniform vec3 snow_color : source_color = vec3(0.76, 0.84, 0.94);
uniform vec3 ice_color : source_color = vec3(0.36, 0.66, 0.82);
uniform vec3 rock_color : source_color = vec3(0.18, 0.21, 0.28);
uniform vec3 vein_color : source_color = vec3(0.16, 0.92, 0.74);
uniform float normal_strength : hint_range(0.0, 2.0) = 0.62;
uniform float sparkle_strength : hint_range(0.0, 2.0) = 0.55;
uniform float vein_glow : hint_range(0.0, 2.0) = 0.42;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_color;

float hash2(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += amp * noise2(p);
		p = rot * p * 2.03 + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return v;
}

// World-space surface heightfield for analytic normal perturbation
float surface_height(vec2 xz, float y_pos, float slope, float ice_mask, float micro_fade) {
	// Wind-carved sastrugi aligned with frontier wind (0.92, 0.38)
	vec2 wind_uv = vec2(xz.x * 0.92 + xz.y * 0.38, -xz.x * 0.38 + xz.y * 0.92);
	float drift_warp = noise2(wind_uv * 0.07) * 2.4;
	float sastrugi = sin(wind_uv.y * 0.62 + drift_warp) * 0.5 + 0.5;
	sastrugi = pow(sastrugi, 1.6) * noise2(wind_uv * vec2(0.09, 0.28));

	// Geological strata on exposed rock slopes
	float strata = sin(y_pos * 2.3 + noise2(xz * 0.12) * 3.8) * 0.5 + 0.5;
	float crag = noise2(xz * 0.55) * 0.6 + strata * 0.4;

	// Crisp micro-grain (faded at distance to prevent aliasing)
	float micro = (noise2(xz * 3.1) * 0.6 + noise2(xz * 8.4) * 0.4) * micro_fade;

	// Hairline pressure cracks on glacial ice
	float crack_n = abs(noise2(xz * 0.35 + vec2(3.1, -1.7)) - 0.5) * 2.0;
	float ice_crack = (1.0 - smoothstep(0.0, 0.06, crack_n)) * 0.45 * micro_fade;

	float snow_h = sastrugi * 0.55 + micro * 0.22;
	float rock_h = crag * 0.95 + micro * 0.35;
	float h = mix(snow_h, rock_h, slope);
	return mix(h, -ice_crack + micro * 0.04, ice_mask);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_NORMAL_MATRIX * NORMAL));
	v_color = COLOR.rgb;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float y_pos = v_world_pos.y;
	vec3 wn = normalize(v_world_normal);
	float cam_dist = length(VERTEX);
	float micro_fade = 1.0 - smoothstep(18.0, 95.0, cam_dist);
	float sparkle_fade = 1.0 - smoothstep(10.0, 52.0, cam_dist);

	// Macro & meso noise in world space
	float macro = fbm2(xz * 0.016);
	float meso = fbm2(xz * 0.085 + vec2(4.2, -7.1));
	float grain = noise2(xz * 2.8) * micro_fade;

	// Biome masks from world normal, altitude, and baked vertex biome tint
	float slope = smoothstep(0.08, 0.42, 1.0 - clamp(wn.y, 0.0, 1.0));
	float rock_mask = clamp(slope * 1.15 + (meso - 0.52) * 0.45 * smoothstep(0.03, 0.22, 1.0 - wn.y), 0.0, 1.0);
	float basin_h = smoothstep(4.0, -10.0, y_pos);
	float ice_mask = smoothstep(0.56, 0.78, macro * 0.75 + basin_h * 0.42) * (1.0 - smoothstep(0.04, 0.20, 1.0 - wn.y));
	// Lichen mask from baked vertex color green dominance
	float lichen_mask = smoothstep(0.06, 0.26, v_color.g - v_color.r * 0.92) * (1.0 - rock_mask * 0.8);

	// Wind-swept sastrugi tonal modulation
	vec2 wind_uv = vec2(xz.x * 0.92 + xz.y * 0.38, -xz.x * 0.38 + xz.y * 0.92);
	float sastrugi_tone = sin(wind_uv.y * 0.62 + noise2(wind_uv * 0.07) * 2.4) * 0.5 + 0.5;
	vec3 snow_alb = mix(snow_color * vec3(0.84, 0.90, 1.02), snow_color * 1.08, sastrugi_tone * 0.65 + meso * 0.35);
	snow_alb *= (0.94 + grain * 0.12);

	// Stratified dark slate rock
	float strata_band = sin(y_pos * 2.3 + meso * 4.2) * 0.5 + 0.5;
	vec3 rock_alb = mix(rock_color * 0.72, rock_color * vec3(1.22, 1.26, 1.38), strata_band * 0.65 + grain * 0.35);

	// Glacial ice with subtle pressure lines
	float crack_line = 1.0 - smoothstep(0.0, 0.055, abs(noise2(xz * 0.35 + vec2(3.1, -1.7)) - 0.5) * 2.0);
	vec3 ice_alb = mix(ice_color * (0.86 + macro * 0.28), vec3(0.82, 0.96, 1.0), crack_line * 0.55 * micro_fade);

	// Compose albedo and multiply with baked vertex biome tint & laplacian AO
	vec3 surf = mix(snow_alb, ice_alb, ice_mask);
	surf = mix(surf, rock_alb, rock_mask);
	vec3 final_albedo = surf * mix(base_tint * 1.35, v_color * 0.68, 0.78);
	// Soft snow-crust highlight on high wind-exposed crests
	float crest = smoothstep(8.0, 20.0, y_pos) * (1.0 - rock_mask) * (1.0 - ice_mask);
	final_albedo = mix(final_albedo, final_albedo * vec3(1.08, 1.10, 1.14), crest * 0.45);

	// Analytic world-space normal perturbation
	float eps = mix(0.32, 0.08, micro_fade);
	float h0 = surface_height(xz, y_pos, rock_mask, ice_mask, micro_fade);
	float hx = surface_height(xz + vec2(eps, 0.0), y_pos, rock_mask, ice_mask, micro_fade);
	float hz = surface_height(xz + vec2(0.0, eps), y_pos, rock_mask, ice_mask, micro_fade);
	vec2 grad = vec2(hx - h0, hz - h0) / eps;
	float n_amp = normal_strength * mix(0.45, 1.0, micro_fade);
	vec3 perturb_ws = vec3(-grad.x * n_amp, 0.0, -grad.y * n_amp);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(perturb_ws, 0.0)).xyz);

	// Per-biome PBR roughness & specular
	float rough = mix(0.76, 0.22, ice_mask);
	rough = mix(rough, 0.92, rock_mask);
	rough = clamp(rough + (meso - 0.5) * 0.12 - grain * 0.06, 0.14, 0.96);

	// View-dependent snow crystal micro-sparkle (sunlit glints near player)
	float sparkle = 0.0;
	if (sparkle_fade > 0.01 && sparkle_strength > 0.01) {
		vec2 cell = floor(xz * 9.5);
		float h_sp = hash2(cell);
		if (h_sp > 0.945) {
			vec3 view_ws = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
			float glint_phase = sin(dot(view_ws, vec3(17.3, 11.7, 23.1)) + h_sp * 95.0);
			sparkle = pow(max(glint_phase, 0.0), 10.0) * sparkle_fade * (1.0 - rock_mask) * sparkle_strength;
		}
	}

	// Subtle bioluminescent aether veins in deep lichen basins
	float vein_n = abs(fbm2(xz * 0.19 + vec2(-2.4, 5.1)) - 0.5) * 2.0;
	float veins = (1.0 - smoothstep(0.0, 0.075, vein_n)) * lichen_mask;
	float pulse = 0.72 + 0.28 * sin(TIME * 1.15 + xz.x * 0.05 + xz.y * 0.04);

	ALBEDO = final_albedo + vec3(0.85, 0.95, 1.0) * sparkle * 0.65;
	ROUGHNESS = max(0.08, rough - sparkle * 0.5);
	METALLIC = mix(0.03, 0.12, ice_mask);
	SPECULAR = mix(0.42, 0.78, ice_mask);
	EMISSION = vein_color * veins * vein_glow * pulse + vec3(0.75, 0.92, 1.0) * sparkle * 0.45;
}
"""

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

const FX = preload("res://scripts/fx.gd")
const Soundtrack = preload("res://scripts/soundtrack.gd")
const WorldProps = preload("res://scripts/world_props.gd")
const Pickup = preload("res://scripts/pickup.gd")
const ArmorSpec = preload("res://scripts/armor_spec.gd")

# biome tints multiply the terrain albedo (vertex_color_use_as_albedo)
const TERRAIN_SNOW := Color(1.05, 1.08, 1.16)
const TERRAIN_ROCK := Color(0.50, 0.55, 0.70)
const TERRAIN_LICHEN := Color(0.62, 1.30, 1.10)

@export var terrain_size := 1800.0
@export var enemy_count := 14
@export var enemy_v2_weight := 0.25
@export var enemy_v3_weight := 0.22
@export var shrine_count := 5
@export var boost_gate_count := 10
@export var supply_pickup_count := 18
@export var boss_kill_interval := 6

var player: Node3D
var kills_since_boss := 0
var deferred_load := false               # set true by LoadingScreen for phased frame-by-frame init
var _patch_noise: FastNoiseLite = null   # biome patch noise (seed 4242)
var _terrain_shader: Shader = null       # lazily built world-space PBR terrain shader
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
	if not deferred_load:
		for step in get_load_steps():
			(step["fn"] as Callable).call()
	# fog + sky setup already via WorldEnvironment in main

## Phased initialization protocol discovered automatically by LoadingScreen (0.11.0).
func get_load_steps() -> Array:
	return [
		{"label": "SHAPING 160×160 TERRAIN & COLLIDERS...", "weight": 3.0, "fn": Callable(self, "generate_terrain")},
		{"label": "RAISING AETHER SHRINES...", "weight": 0.8, "fn": Callable(self, "spawn_shrines")},
		{"label": "IGNITING SLIPSTREAM GATES...", "weight": 0.8, "fn": Callable(self, "spawn_boost_gates")},
		{"label": "DROPPING FRONTIER SUPPLY PODS...", "weight": 0.7, "fn": Callable(self, "spawn_supply_pickups")},
		{"label": "DEPLOYING DRONE SQUADRONS...", "weight": 1.2, "fn": Callable(self, "spawn_enemies")},
		{"label": "PLACING RUINS & CRYSTAL CORES...", "weight": 1.0, "fn": Callable(self, "spawn_props")},
		{"label": "SCATTERING FRONTIER ENVIRONMENT...", "weight": 2.4, "fn": Callable(self, "spawn_environment_details")},
		{"label": "INITIALIZING ATMOSPHERE & AUDIO...", "weight": 0.8, "fn": Callable(self, "_finish_world_boot")},
	]

func _finish_world_boot() -> void:
	spawn_ambient_wind()
	_lift_player_above_terrain()
	Soundtrack.play(self, Soundtrack.GAME_TRACK, -7.5, 1.4)

## Scatters respawning combat pickups (med-cells, armor cells, overdrive, and 2 armor core caches).
func spawn_supply_pickups() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var kinds := ["medkit", "armor_cell", "overdrive"]
	for i in supply_pickup_count:
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(55.0, terrain_size * 0.42)
		var px := cos(ang) * dist
		var pz := sin(ang) * dist
		var py := get_height(px, pz) + 1.25
		var p := Pickup.new()
		p.name = "SupplyPickup_%d" % i
		add_child(p)
		if i == 0 or i == 9:
			var spec := ArmorSpec.get_by_id("quicksilver_mk2" if i == 0 else "vanguard_mk2")
			p.setup("armor_mod", Vector3(px, py, pz), 60.0, spec)
		else:
			p.setup(kinds[i % kinds.size()], Vector3(px, py, pz), 35.0)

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
	var res := 160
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
	# 0.11.1: world-space procedural PBR terrain shader (sastrugi snow ripples,
	# stratified slope rock, reflective glacial ice basins, snow micro-sparkle,
	# and pulsing aether lichen veins — zero UV seams across terrain/hills/skirt).
	var terrain_mat := _make_terrain_material()
	terrain.material_override = terrain_mat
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

	# 55 smooth conforming cosine-bell hills for silky Tribes ski relief (0.12.2).
	# Replaces the old SphereMesh pancakes: every vertex conforms to get_height(wx, wz)
	# and tapers to C1 zero-slope at r = hr, so there is ZERO dark rim or cliff seam.
	_hill_spots.clear()
	_hill_radii.clear()
	var hill_mat := terrain_mat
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
		hill.position = Vector3(hx, 0.0, hz)
		var hill_data := _make_hill_mesh(hx, hz, hr, hh * 0.65)
		hill.mesh = hill_data["mesh"] as ArrayMesh
		hill.material_override = hill_mat
		add_child(hill)
		_hill_spots.append(Vector3(hx, base_y, hz))
		_hill_radii.append(hr)
		var hill_body = StaticBody3D.new()
		hill_body.position = hill.position
		hill_body.collision_layer = 1
		hill_body.collision_mask = 0
		var hs = CollisionShape3D.new()
		var hshape = ConcavePolygonShape3D.new()
		hshape.set_faces(hill_data["faces"] as PackedVector3Array)
		hs.shape = hshape
		hill_body.add_child(hs)
		add_child(hill_body)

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
	elif randf() < enemy_v3_weight:
		ene = preload("res://scenes/enemy_v3.tscn").instantiate()
	else:
		ene = preload("res://scenes/enemy.tscn").instantiate()
	ene.position = pos
	add_child(ene)

func spawn_boost_gates():
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040
	var GateScript := preload("res://scripts/boost_gate.gd")
	for i in boost_gate_count:
		var ang: float = (float(i) / float(max(boost_gate_count, 1))) * TAU + rng.randf_range(-0.22, 0.22)
		var dist: float = rng.randf_range(95.0, 520.0)
		var gx: float = cos(ang) * dist
		var gz: float = sin(ang) * dist
		var gy: float = get_height(gx, gz) + 5.2
		var gate: Area3D = GateScript.new()
		gate.name = "SlipstreamGate_%d" % i
		gate.position = Vector3(gx, gy, gz)
		# Orient tangent to the frontier ring so players can chain gates around the map
		gate.rotation.y = ang + PI * 0.5 + rng.randf_range(-0.35, 0.35)
		add_child(gate)

func spawn_overlord_boss():
	if not is_inside_tree():
		return
	if get_tree().get_nodes_in_group("boss").size() > 0:
		return
	var p: Node3D = player if (player and is_instance_valid(player)) else (get_tree().get_first_node_in_group("player") as Node3D)
	var base_pos := Vector3(0.0, 0.0, -90.0)
	if p:
		var fwd: Vector3 = -p.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
		base_pos = p.global_position + fwd * 88.0
	base_pos.y = get_height(base_pos.x, base_pos.z) + 14.0
	var boss := preload("res://scenes/enemy_boss.tscn").instantiate()
	boss.position = base_pos
	add_child(boss)
	var root := get_tree().current_scene as Node3D
	if root:
		FX.boss_arrival(root, base_pos)
		FX.play_sfx(root, "boss_spawn", 1.0, -3.5)
	GameState.emit_signal("message", "⚠ AETHER OVERLORD DETECTED — CHECK COMPASS", Color(1.0, 0.45, 0.18))
	if p and "hud" in p and p.hud and p.hud.has_method("show_style_callout"):
		p.hud.show_style_callout("AETHER OVERLORD", "SECTOR BOSS DEPLOYED  •  +25 CORES BOUNTY", Color(1.0, 0.35, 0.18))

func on_enemy_killed(pos):
	kills_since_boss += 1
	if kills_since_boss >= boss_kill_interval and get_tree().get_nodes_in_group("boss").size() == 0:
		kills_since_boss = 0
		spawn_overlord_boss()
	# respawn drone elsewhere after delay
	await get_tree().create_timer(randf_range(7,13)).timeout
	if not is_inside_tree(): return
	var alive = get_tree().get_nodes_in_group("enemy").size()
	if alive < enemy_count:
		_spawn_one_enemy(pos)

func spawn_props():
	var rng = RandomNumberGenerator.new()
	rng.seed = 999
	# ruins / pillars — weathered tilt, sculpted plinth/cornice + glowing Aether runes (0.12.1)
	var pillar_mat := _make_noise_material(Color(0.30, 0.32, 0.37), 0.9, 0.04, 0.02, 2.0,
		Color(0, 0, 0, 0), 0.0, 0.55)
	var rune_mat := StandardMaterial3D.new()
	rune_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rune_mat.albedo_color = Color(0.25, 0.95, 0.85)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(0.22, 0.95, 0.82)
	rune_mat.emission_energy_multiplier = 2.4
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
		pillar.material_override = pillar_mat
		pillar.rotation = Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(0, TAU), rng.randf_range(-0.05, 0.05))
		pillar.position = Vector3(x, y + h*0.5 - 0.35, z)
		WorldProps.dress_ruin_pillar(pillar, pm.size, pillar_mat, rune_mat, i % 3 == 0)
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
	# crystal pickups — multi-shard faceted Aether crystal clusters (0.12.1)
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.15, 0.95, 0.6)
	crystal_mat.emission_energy_multiplier = 2.6
	crystal_mat.albedo_color = Color(0.3, 1.0, 0.7, 0.88)
	crystal_mat.roughness = 0.18
	crystal_mat.metallic = 0.15
	crystal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 50:
		var x = rng.randf_range(-terrain_size*0.48, terrain_size*0.48)
		var z = rng.randf_range(-terrain_size*0.48, terrain_size*0.48)
		if Vector2(x,z).length() < 50: continue
		var y = get_height(x, z) + 0.72
		var crystal := WorldProps.build_crystal_cluster(crystal_mat)
		crystal.position = Vector3(x, y, z)
		crystal.rotation.y = rng.randf_range(0, TAU)
		add_child(crystal)
		var tw = crystal.create_tween().set_loops()
		tw.tween_property(crystal, "position:y", y + 0.35, 1.2 + rng.randf())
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
				var root_n := get_tree().current_scene as Node3D
				if root_n:
					FX.particle_burst(root_n, crystal.global_position, Vector3.UP, 14,
						Color(0.3, 1.0, 0.75), Color(0.1, 0.7, 0.9, 0.0),
						3.0, 8.0, 0.05, 0.12, 0.45, -4.0, 55.0)
				FX.play_sfx(self, "pickup", randf_range(0.95, 1.08), -6.0)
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

	# --- solid boulders (snow-dusted sculpted alpine crags for firefight cover, 0.12.2) ---
	var boulder_mat := WorldProps.make_crag_material(0.75)
	for i in 30:
		var bp := _biased_point(rng, half, 45.0)
		var bx = bp.x
		var bz = bp.y
		var br = rng.randf_range(2.2, 5.5)
		var bh_scale: float = rng.randf_range(0.52, 0.78)
		var boulder = MeshInstance3D.new()
		boulder.mesh = WorldProps.make_crag_mesh(5000 + i, br, bh_scale, 9, 5)
		boulder.material_override = boulder_mat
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

	# --- small rock scatter (snow-dusted faceted crag mesh shared with HillRubble, 0.12.2) ---
	var rock_mesh := WorldProps.make_crag_mesh(6100, 0.62, 0.76, 8, 4)
	rock_mesh.surface_set_material(0, WorldProps.make_crag_material(0.58))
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
		var arch_r: float = (tor.inner_radius + tor.outer_radius) * 0.5
		WorldProps.dress_ice_arch(arch, arch_r, arch.material_override)
		add_child(arch)
		# leg colliders so crashing into an arch leg actually stops you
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

	# 0.11.1 ground micro-detail: close-range scree pebbles + glossy basin ice
	# plates (separate rng seed 3030 keeps 2026 & 777 layouts deterministic).
	var ground_rng := RandomNumberGenerator.new()
	ground_rng.seed = 3030
	var pebble_mesh := WorldProps.make_crag_mesh(6200, 0.28, 0.65, 6, 3)
	pebble_mesh.surface_set_material(0, _make_noise_material(Color(0.26, 0.30, 0.38), 0.9, 0.05, 0.06, 2.0,
		Color(0, 0, 0, 0), 0.0, 0.45))
	var pebble_mm := _make_multimesh("PebbleField", pebble_mesh, 480)
	pebble_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 480:
		var pp := _biased_point(ground_rng, half, 16.0)
		var ps := ground_rng.randf_range(0.45, 1.45)
		var pb := Basis.from_euler(Vector3(
			ground_rng.randf_range(-0.5, 0.5),
			ground_rng.randf_range(0.0, TAU),
			ground_rng.randf_range(-0.5, 0.5)
		)).scaled(Vector3(ps, ps * ground_rng.randf_range(0.45, 0.85), ps * ground_rng.randf_range(0.7, 1.3)))
		pebble_mm.multimesh.set_instance_transform(i, Transform3D(pb, Vector3(pp.x, get_height(pp.x, pp.y) + 0.02, pp.y)))
		pebble_mm.multimesh.set_instance_color(i, Color(0.78, 0.84, 0.96).lerp(Color.WHITE, ground_rng.randf()) * ground_rng.randf_range(0.7, 1.08))
	add_child(pebble_mm)

	var ice_sheet_mesh := WorldProps.make_ice_patch_mesh(7100, 2.9)
	ice_sheet_mesh.surface_set_material(0, _make_noise_material(Color(0.48, 0.78, 0.95), 0.18, 0.12, 0.04, 2.5,
		Color(0.22, 0.65, 0.85), 0.18, 0.35))
	var ice_mm := _make_multimesh("IceSheets", ice_sheet_mesh, 140)
	ice_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 140:
		var ip := _biased_point(ground_rng, half, 24.0)
		var iy := get_height(ip.x, ip.y)
		var e_ice := 2.0
		var n_ice := Vector3(
			-(get_height(ip.x + e_ice, ip.y) - get_height(ip.x - e_ice, ip.y)),
			2.0 * e_ice,
			-(get_height(ip.x, ip.y + e_ice) - get_height(ip.x, ip.y - e_ice))
		).normalized()
		var up_rot := Quaternion(Vector3.UP, n_ice)
		var yaw_rot := Quaternion(Vector3.UP, ground_rng.randf_range(0.0, TAU))
		var iscale := Vector3(ground_rng.randf_range(0.7, 2.1), 1.0, ground_rng.randf_range(0.7, 2.1))
		var ib := Basis(up_rot * yaw_rot).scaled(iscale)
		ice_mm.multimesh.set_instance_transform(i, Transform3D(ib, Vector3(ip.x, iy - 0.03, ip.y)))
		ice_mm.multimesh.set_instance_color(i, Color(0.76, 0.94, 1.0) * ground_rng.randf_range(0.82, 1.08))
	add_child(ice_mm)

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
	WorldProps.dress_crashed_frigate(hull_main, hull_tail, hull_mat)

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

func _make_hill_mesh(hx: float, hz: float, hr: float, peak_h: float) -> Dictionary:
	# 0.12.2 conforming cosine-bell dome: every vertex sits at get_height(wx, wz) + peak_h * bell(r/hr),
	# with C1 zero-slope taper at the rim (tucked 0.18 m under the terrain) — ZERO pancake edge or dark shadow ring.
	var rings := 10
	var sectors := 24
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()

	var sample_y := func(lx: float, lz: float) -> float:
		var r := sqrt(lx * lx + lz * lz)
		var t: float = clampf(r / maxf(hr, 0.01), 0.0, 1.0)
		var bell: float = pow(0.5 * (1.0 + cos(PI * t)), 1.6)
		var rim_tuck: float = -0.18 * smoothstep(0.88, 1.0, t)
		return get_height(hx + lx, hz + lz) + peak_h * bell + rim_tuck

	var push_vert := func(lx: float, lz: float) -> void:
		var wy: float = sample_y.call(lx, lz)
		var e := 1.6
		var hxp: float = sample_y.call(lx + e, lz)
		var hxm: float = sample_y.call(lx - e, lz)
		var hzp: float = sample_y.call(lx, lz + e)
		var hzm: float = sample_y.call(lx, lz - e)
		var n := Vector3(-(hxp - hxm), 2.0 * e, -(hzp - hzm)).normalized()
		var lap: float = hxp + hxm + hzp + hzm - 4.0 * wy
		var ao: float = clampf(1.0 - lap * 5.0, 0.85, 1.08)
		verts.append(Vector3(lx, wy, lz))
		normals.append(n)
		colors.append(_terrain_tint(hx + lx, hz + lz, n.y, ao))
		uvs.append(Vector2((lx / hr) * 0.5 + 0.5, (lz / hr) * 0.5 + 0.5))

	# Center apex (index 0)
	push_vert.call(0.0, 0.0)
	for r_i in range(1, rings + 1):
		var frac := float(r_i) / float(rings)
		var rad := hr * frac
		for s_i in sectors:
			var ang := (float(s_i) / float(sectors)) * TAU
			push_vert.call(cos(ang) * rad, sin(ang) * rad)

	# Inner fan around apex (CW from +Y = front-facing UP in Godot)
	for s_i in sectors:
		var nxt := (s_i + 1) % sectors
		idx.append(0)
		idx.append(1 + s_i)
		idx.append(1 + nxt)

	# Concentric ring quads (CW from +Y = front-facing UP in Godot)
	for r_i in range(1, rings):
		var inner_base := 1 + (r_i - 1) * sectors
		var outer_base := 1 + r_i * sectors
		for s_i in sectors:
			var nxt := (s_i + 1) % sectors
			var i0 := inner_base + s_i
			var i1 := inner_base + nxt
			var o0 := outer_base + s_i
			var o1 := outer_base + nxt
			idx.append(i0)
			idx.append(o0)
			idx.append(o1)
			idx.append(i0)
			idx.append(o1)
			idx.append(i1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var faces := PackedVector3Array()
	faces.resize(idx.size())
	for k in idx.size():
		faces[k] = verts[idx[k]]
	return {"mesh": am, "faces": faces}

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

func _make_terrain_material() -> ShaderMaterial:
	# 0.11.1: world-space procedural PBR terrain shader shared by TerrainMesh,
	# all 55 Hills, and EdgeSkirt — zero UV seams, crisp micro-detail & sparkle.
	if _terrain_shader == null:
		_terrain_shader = Shader.new()
		_terrain_shader.code = TERRAIN_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _terrain_shader
	return mat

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
