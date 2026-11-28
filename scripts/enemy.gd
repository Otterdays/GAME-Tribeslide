extends CharacterBody3D

# DRONE — chases player, hovers, charges up then bursts (0.6.2 floating enemy pass)

const FX = preload("res://scripts/fx.gd")

@export var display_name := "DRONE"
@export var max_health := 55.0
var health := 55.0
@export var move_speed := 9.0
@export var hover_height := 6.0
@export var core_value := 4
@export var shot_damage := 12.0
@export var charge_time := 0.55
@export var callsign_prefix := "VX"

var player: Node3D
var shoot_cd := 0.0
var strafe_dir := 1.0
var strafe_timer := 0.0
var bob_offset := 0.0
var drone_node: Node3D = null
var drone_timer := 0.0

# 0.6.0 juice state
var charge_timer := -1.0    # >0 while charging a shot
var charge_build := 0.0     # 0..1 charge progress (drives eye/gyro/lean)
var recoil_kick := 0.0      # body kick after firing
var smoke_timer := 0.0      # low-HP smoke puff pacing
var body_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D

@onready var body_mesh: MeshInstance3D = $Body
@onready var eye: MeshInstance3D = $Body/Eye
@onready var eye_extra: MeshInstance3D = get_node_or_null("Body/EyeR")
@onready var gyro: Node3D = $Body/Gyro
@onready var muzzle: Marker3D = $Body/Muzzle
@onready var flight_hardware: Node3D = $Body/FlightHardware
@onready var health_bar: Node3D = $EnemyHealthBar
@onready var shadow: Decal = null

func _ready():
	health = max_health
	if health_bar and health_bar.has_method("set_health"):
		health_bar.set_health(health, max_health)
	if health_bar and health_bar.has_method("set_name_tag"):
		health_bar.set_name_tag("%s %s-%02d" % [display_name, callsign_prefix, randi_range(1, 99)])
	bob_offset = randf() * TAU
	strafe_dir = [-1,1].pick_random()
	add_to_group("enemy")
	# randomize a bit
	move_speed += randf_range(-1.5, 2.5)
	# find player deferred
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	if not player:
		player = get_tree().current_scene.find_child("Player", true, false)
	# scale variety
	scale *= randf_range(0.9, 1.15)
	# per-instance material copies: damage flash / charge glow must not leak
	# into the shared scene resources (all enemies use the same .tscn)
	if body_mesh and body_mesh.material_override is StandardMaterial3D:
		body_mat = (body_mesh.material_override as StandardMaterial3D).duplicate()
		body_mesh.material_override = body_mat
	if eye and eye.material_override is StandardMaterial3D:
		eye_mat = (eye.material_override as StandardMaterial3D).duplicate()
		eye.material_override = eye_mat
	# twin-eye variants (V2) share the eye material duplicate so one
	# per-instance charge pulse drives both
	if eye_extra and eye_mat:
		eye_extra.material_override = eye_mat
	# mini-drone asset (alien companion) — 50% weight, orbits every 3s (TAU/3)
	var has_drone = randf() < 0.5
	drone_node = null
	# drone_timer is class-level (used in _physics_process)
	if has_drone:
		drone_node = MeshInstance3D.new()
		drone_node.name = "DroneAsset"
		var cyl = CylinderMesh.new()
		cyl.height = 0.35
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.12
		drone_node.mesh = cyl
		var mat = StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission = Color(0.2,0.9,1)
		mat.emission_energy_multiplier = 3.0
		mat.albedo_color = Color(0.6,0.95,1,0.9)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		drone_node.material_override = mat
		drone_node.position = Vector3(0, 0.6, 0)
		add_child(drone_node)

func take_damage(amount: float, from_pos = null):
	health -= amount
	if health_bar and health_bar.has_method("set_health"):
		health_bar.set_health(health, max_health)
	# knockback
	if from_pos != null:
		var dir = (global_position - from_pos).normalized()
		velocity += dir * 6.0 + Vector3.UP * 2.0
	# flash — body_mat is a per-instance duplicate made in _ready
	if body_mat:
		var tw = create_tween()
		tw.tween_property(body_mat, "emission_energy_multiplier", 8.0, 0.04)
		tw.tween_property(body_mat, "emission_energy_multiplier", 1.6, 0.18)
	# hit squash-bounce so shots feel tactile on the chassis
	if body_mesh:
		body_mesh.scale = Vector3(1.12, 0.88, 1.12)
		var btw = create_tween()
		btw.tween_property(body_mesh, "scale", Vector3.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# eye red
	if eye:
		eye.scale = Vector3(1.4,1.4,1.4)
		if eye_extra:
			eye_extra.scale = Vector3(1.4,1.4,1.4)
		get_tree().create_timer(0.12).timeout.connect(func(): if eye: eye.scale = Vector3.ONE)
	if health <= 0:
		die()

func die():
	# drop cores — with scavenge mult already handled in GameState
	var player_node = get_tree().get_first_node_in_group("player")
	if player_node and player_node.has_method("add_cores"):
		player_node.add_cores(core_value + randi() % 3)
	# kill marker on the HUD crosshair + momentum/streak reward
	if player_node and "hud" in player_node and player_node.hud and player_node.hud.has_method("hitmarker"):
		player_node.hud.hitmarker(true)
	if player_node and player_node.has_method("on_enemy_killed_by_player"):
		player_node.on_enemy_killed_by_player(global_position)
	# explosion
	_spawn_explosion()
	# notify world to respawn later
	var world = get_tree().current_scene.find_child("World", true, false)
	if world and world.has_method("on_enemy_killed"):
		world.on_enemy_killed(global_position)
	queue_free()

func _spawn_explosion():
	# 0.6.0: FX.explosion package (blast, shock ring, sparks, smoke, debris,
	# light) instead of the old hand-rolled pair of expanding meshes
	var root = get_tree().current_scene
	if root == null:
		return
	FX.explosion(root, global_position, 1.05)
	FX.debris(root, global_position, 5, 6.5)
	FX.play_sfx(root, "explosion", randf_range(0.88, 1.12), -4.0)

func _physics_process(delta):
	if not player or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if not player: return
	var to_player = player.global_position - global_position
	var dist = to_player.length()
	var dir = to_player.normalized()

	# hover bob
	bob_offset += delta * 2.2
	var bob = sin(bob_offset) * 0.6

	# desired height: ray down to ground to hover
	var space = get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN*40)
	q.collision_mask = 1
	var hit = space.intersect_ray(q)
	var target_y = global_position.y
	if hit:
		target_y = hit.position.y + hover_height + bob
	else:
		target_y = player.global_position.y + 4 + bob

	# movement logic
	var desired_vel := Vector3.ZERO
	if dist > 28:
		# chase
		desired_vel = dir * move_speed
		desired_vel.y = 0
		velocity.x = move_toward(velocity.x, desired_vel.x, 18*delta)
		velocity.z = move_toward(velocity.z, desired_vel.z, 18*delta)
	elif dist < 14:
		# strafe + back off
		strafe_timer -= delta
		if strafe_timer <= 0:
			strafe_dir = [-1,1].pick_random()
			strafe_timer = randf_range(1.0, 2.8)
		var right = dir.cross(Vector3.UP).normalized()
		desired_vel = (right * strafe_dir * 0.9 + -dir*0.6) * move_speed
		desired_vel.y = 0
		velocity.x = move_toward(velocity.x, desired_vel.x, 22*delta)
		velocity.z = move_toward(velocity.z, desired_vel.z, 22*delta)
	else:
		# orbit
		strafe_timer -= delta
		if strafe_timer <= 0:
			strafe_dir = [-1,1].pick_random()
			strafe_timer = randf_range(0.8, 2.2)
		var right = dir.cross(Vector3.UP).normalized()
		desired_vel = right * strafe_dir * move_speed * 0.75
		velocity.x = move_toward(velocity.x, desired_vel.x, 14*delta)
		velocity.z = move_toward(velocity.z, desired_vel.z, 14*delta)

	# vertical hover
	velocity.y = move_toward(velocity.y, (target_y - global_position.y)*4.0, 30*delta)
	velocity.y = clamp(velocity.y, -18, 18)

	# look at player
	if dist > 1:
		var look_target = player.global_position + Vector3.UP*0.6
		var cur_basis = global_transform.basis.orthonormalized()
		var target_basis = Basis.looking_at((look_target - global_position).normalized(), Vector3.UP).orthonormalized()
		global_transform.basis = cur_basis.slerp(target_basis, clamp(5*delta, 0, 1))
		# ensure scale preserved
		global_transform.basis = global_transform.basis.orthonormalized()

	# mini-drone orbit (3 sec rotation = TAU/3)
	if drone_node and drone_node.is_inside_tree():
		drone_timer += delta
		var ang = drone_timer * TAU / 3.0
		var offset = Vector3(sin(ang), 1.2, cos(ang)) * 1.6
		drone_node.global_position = global_position + offset + Vector3.UP*0.3
		drone_node.look_at(global_position + Vector3.UP*0.9, Vector3.UP)
		drone_node.rotate_object_local(Vector3(1,0,0), deg_to_rad(90))

	move_and_slide()

	# shooting — charge up (telegraph) then burst
	if charge_timer > 0.0:
		charge_timer -= delta
		charge_build = clamp(1.0 - charge_timer / charge_time, 0.0, 1.0)
		if charge_timer <= 0.0:
			charge_timer = -1.0
			shoot_at_player()
			shoot_cd = randf_range(1.1, 2.0)
	else:
		charge_build = move_toward(charge_build, 0.0, 4.0 * delta)
		shoot_cd -= delta
		if dist < 85 and shoot_cd <= 0:
			# line of sight?
			var eye_pos = global_position + Vector3.UP*0.3
			var q2 = PhysicsRayQueryParameters3D.create(eye_pos, player.global_position + Vector3.UP*0.8)
			q2.collision_mask = 1
			var los = space.intersect_ray(q2)
			var can_see = los.is_empty() or (los.collider and los.collider.is_in_group("player"))
			# if los hits world, no see, but enemies mask separate — simpler: if no hit, see
			if los.is_empty() or can_see:
				charge_timer = charge_time
			else:
				shoot_cd = 0.35
	_update_telegraph(delta)

func _update_telegraph(delta: float):
	# gyro always spins; winds up while charging
	if gyro:
		gyro.rotation.y += delta * (3.2 + charge_build * 7.0)
		gyro.rotation.x = sin(bob_offset * 0.7) * 0.12
	# the outer flight hardware gives the floating drone a readable silhouette
	# even when the central eye is occluded by terrain props or fog.
	if flight_hardware:
		flight_hardware.rotation.y += delta * (1.4 + charge_build * 3.5)
		flight_hardware.rotation.z = lerp(flight_hardware.rotation.z,
			sin(bob_offset * 1.4) * 0.08 - charge_build * 0.06, 8.0 * delta)
		flight_hardware.position.y = lerp(flight_hardware.position.y,
			sin(bob_offset * 1.8) * 0.035, 8.0 * delta)
	# eye flare telegraph (eye_mat is per-instance)
	if eye_mat:
		eye_mat.emission_energy_multiplier = 4.0 + charge_build * 9.0
	if eye:
		var es = 1.0 + charge_build * 0.9
		eye.scale = eye.scale.lerp(Vector3(es, es, es), 12.0 * delta)
		if eye_extra:
			eye_extra.scale = eye_extra.scale.lerp(Vector3(es, es, es), 12.0 * delta)
	# recoil kick decay + forward lean while charging
	recoil_kick = move_toward(recoil_kick, 0.0, 4.5 * delta)
	if body_mesh:
		body_mesh.position.z = lerp(body_mesh.position.z, recoil_kick * 0.3, 10.0 * delta)
		body_mesh.rotation.x = lerp(body_mesh.rotation.x, -charge_build * 0.14 + recoil_kick * 0.5, 10.0 * delta)
	# damaged drones trail smoke
	if health < max_health * 0.4:
		smoke_timer -= delta
		if smoke_timer <= 0:
			smoke_timer = randf_range(0.22, 0.4)
			var root = get_tree().current_scene
			if root:
				FX.particle_burst(root, global_position + Vector3(randf_range(-0.2, 0.2), 0.15, randf_range(-0.2, 0.2)),
					Vector3.UP, 4, Color(0.3, 0.32, 0.38, 0.5), Color(0.15, 0.15, 0.2, 0.0),
					0.6, 1.6, 0.22, 0.45, 0.9, 0.9, 25.0, true)

func shoot_at_player():
	if not is_inside_tree(): return
	if not player or not player.is_inside_tree(): return
	var from = global_position + -global_transform.basis.z * 0.9 + Vector3.UP*0.25
	var to = player.global_position + Vector3.UP*0.7 + Vector3(randf_range(-0.6,0.6), randf_range(-0.4,0.4), randf_range(-0.6,0.6))
	var dir = (to - from).normalized()
	var root = get_tree().current_scene
	if root == null: return
	# tracer beam + muzzle flash (0.6.0 juice)
	FX.tracer(root, from, to, Color(1.0, 0.25, 0.2), 0.04)
	if muzzle:
		FX.muzzle_flash(muzzle, Color(1.0, 0.35, 0.15), 7.0, 1.4)
	# recoil kick — drone shoves itself backward
	recoil_kick = 0.45
	velocity -= dir * 4.5 + Vector3.UP * 1.2
	# damage ray
	var space = get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(from, from + dir*120)
	q.collision_mask = 0b101
	var hit = space.intersect_ray(q)
	if hit:
		var hit_player = hit.collider != null and hit.collider.is_in_group("player")
		FX.impact(root, hit.position, hit.normal, hit_player)
		if hit_player:
			var p = hit.collider
			if p.has_method("take_damage"):
				p.take_damage(shot_damage, global_position)
			else:
				var par = p.get_parent()
				if par and par.has_method("take_damage"):
					par.take_damage(shot_damage, global_position)
