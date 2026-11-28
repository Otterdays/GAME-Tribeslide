extends Node3D

# PROJECTILE — ray-stepped energy discs (Spinfusor) & dodgeable enemy plasma bolts (0.10.0)
# Autoload-free, headless-safe, zero tunneling at high Tribes velocities.

const FX = preload("res://scripts/fx.gd")

var kind := "spinfusor" # "spinfusor" | "enemy_bolt"
var velocity := Vector3.ZERO
var damage := 48.0
var splash_damage := 28.0
var splash_radius := 5.5
var self_impulse := 16.5
var lifetime := 4.5
var color := Color(0.25, 0.95, 1.0)
var owner_node: Node3D = null
var shooter_rid: RID
var collision_mask := 0b101 # world + enemies (or world + player for enemy_bolt)
var origin_pos := Vector3.ZERO
var _age := 0.0
var _mesh: MeshInstance3D = null
var _spin_speed := 14.0

func setup(p_kind: String, p_pos: Vector3, p_vel: Vector3, p_damage: float,
		p_color: Color, p_owner: Node3D = null, p_splash_dmg := 0.0, p_splash_radius := 0.0) -> void:
	kind = p_kind
	velocity = p_vel
	damage = p_damage
	splash_damage = p_splash_dmg
	splash_radius = p_splash_radius
	color = p_color
	owner_node = p_owner
	origin_pos = p_pos
	if p_owner is CollisionObject3D:
		shooter_rid = (p_owner as CollisionObject3D).get_rid()
	collision_mask = 0b011 if kind == "enemy_bolt" else 0b101
	if is_inside_tree():
		global_position = p_pos
	else:
		position = p_pos
	_build_visual()

func _build_visual() -> void:
	if _mesh != null:
		return
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color.lerp(Color.WHITE, 0.35)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 6.5
	mat.disable_receive_shadows = true
	if kind == "spinfusor":
		var tor := TorusMesh.new()
		tor.inner_radius = 0.16
		tor.outer_radius = 0.34
		tor.rings = 16
		tor.ring_segments = 10
		_mesh.mesh = tor
		_mesh.material_override = mat
		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.18
		cm.bottom_radius = 0.18
		cm.height = 0.05
		cm.radial_segments = 12
		core.mesh = cm
		core.material_override = mat
		_mesh.add_child(core)
	else:
		var sph := SphereMesh.new()
		sph.radius = 0.14
		sph.height = 0.42
		sph.radial_segments = 10
		sph.rings = 5
		_mesh.mesh = sph
		_mesh.material_override = mat
	add_child(_mesh)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 3.2 if kind == "spinfusor" else 2.0
	light.omni_range = 6.5 if kind == "spinfusor" else 4.2
	light.shadow_enabled = false
	add_child(light)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	var step := velocity * delta
	var next_pos := global_position + step
	var world := get_world_3d()
	if world and step.length_squared() > 0.00001:
		var q := PhysicsRayQueryParameters3D.create(global_position, next_pos)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.collision_mask = collision_mask
		if shooter_rid.is_valid():
			q.exclude = [shooter_rid]
		var hit: Dictionary = world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			_on_impact(hit.position, hit.normal, hit.collider)
			return
	global_position = next_pos
	if _mesh:
		if kind == "spinfusor":
			_mesh.rotation.y += delta * _spin_speed
		elif velocity.length_squared() > 0.01:
			var up := Vector3.UP
			if absf(velocity.normalized().dot(up)) > 0.98:
				up = Vector3.FORWARD
			_mesh.look_at(global_position + velocity.normalized(), up)
			_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)

func _on_impact(hit_pos: Vector3, hit_norm: Vector3, collider: Object) -> void:
	var root := get_tree().current_scene as Node3D
	if kind == "spinfusor":
		_detonate_spinfusor(root, hit_pos, hit_norm, collider)
	else:
		_detonate_enemy_bolt(root, hit_pos, hit_norm, collider)
	queue_free()

func _detonate_spinfusor(root: Node3D, hit_pos: Vector3, hit_norm: Vector3, collider: Object) -> void:
	if root:
		FX.plasma_burst(root, hit_pos, splash_radius, color)
		if hit_norm.y > 0.35:
			FX.scorch(root, hit_pos, hit_norm, 0.95)
	var direct_target: Node = null
	if collider is Node:
		var cnode := collider as Node
		if cnode.has_method("take_damage"):
			direct_target = cnode
		elif cnode.is_in_group("enemy") and cnode.get_parent() and cnode.get_parent().has_method("take_damage"):
			direct_target = cnode.get_parent()
	var hit_any_enemy := false
	if direct_target and direct_target.is_in_group("enemy"):
		hit_any_enemy = true
		var direct_dmg := damage * 1.25
		_apply_enemy_hit(direct_target, direct_dmg, hit_pos, true)
		var dist_travel := origin_pos.distance_to(hit_pos)
		if owner_node and owner_node.has_method("on_blue_plate_hit") and dist_travel >= 14.0:
			owner_node.on_blue_plate_hit(hit_pos)
		if root:
			FX.crit_number(root, hit_pos, int(round(direct_dmg)))
	# Radial splash against nearby enemies
	if splash_radius > 0.0 and splash_damage > 0.0:
		for enemy in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(enemy) or enemy == direct_target or not (enemy is Node3D):
				continue
			var d: float = (enemy as Node3D).global_position.distance_to(hit_pos)
			if d <= splash_radius:
				var falloff: float = clampf(1.0 - (d / splash_radius) * 0.72, 0.28, 1.0)
				var sdmg := splash_damage * falloff
				_apply_enemy_hit(enemy, sdmg, hit_pos, false)
				hit_any_enemy = true
				if root:
					FX.damage_number(root, (enemy as Node3D).global_position, int(round(sdmg)), color)
	# Classic Tribes disc-jumping: radial self-impulse when detonating near player
	if owner_node and is_instance_valid(owner_node) and owner_node is CharacterBody3D:
		var player_body := owner_node as CharacterBody3D
		var to_p := (player_body.global_position + Vector3(0, 0.9, 0)) - hit_pos
		var p_dist := to_p.length()
		if p_dist < splash_radius * 0.95:
			var imp_falloff: float = clampf(1.0 - p_dist / (splash_radius * 0.95), 0.15, 1.0)
			var push_dir := (to_p.normalized() + Vector3(0, 0.42, 0)).normalized()
			player_body.velocity += push_dir * self_impulse * imp_falloff
			if "trauma" in player_body:
				player_body.trauma = minf(1.0, player_body.trauma + 0.22 * imp_falloff)
	if owner_node and is_instance_valid(owner_node):
		if hit_any_enemy:
			if "hud" in owner_node and owner_node.hud and owner_node.hud.has_method("hitmarker"):
				owner_node.hud.hitmarker(false)
			FX.play_sfx(owner_node, "crit" if direct_target else "hit", randf_range(0.95, 1.1), -7.0)
		FX.play_sfx(owner_node, "explosion", randf_range(1.12, 1.28), -8.0)

func _apply_enemy_hit(enemy: Node, amount: float, hit_pos: Vector3, is_direct: bool) -> void:
	if not enemy.has_method("take_damage"):
		return
	var from_p := origin_pos if is_direct else hit_pos
	enemy.take_damage(amount, from_p, hit_pos, "spinfusor")

func _detonate_enemy_bolt(root: Node3D, hit_pos: Vector3, hit_norm: Vector3, collider: Object) -> void:
	var hit_player := false
	if collider is Node:
		var cnode := collider as Node
		if cnode.is_in_group("player"):
			hit_player = true
			if cnode.has_method("take_damage"):
				cnode.take_damage(damage, origin_pos)
			elif cnode.get_parent() and cnode.get_parent().has_method("take_damage"):
				cnode.get_parent().take_damage(damage, origin_pos)
	if root:
		FX.impact(root, hit_pos, hit_norm, hit_player)
