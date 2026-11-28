extends CharacterBody3D

# DRONE — chases player, hovers, charges up then bursts (0.6.2 floating enemy pass)

const FX = preload("res://scripts/fx.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Pickup = preload("res://scripts/pickup.gd")
const ArmorSpec = preload("res://scripts/armor_spec.gd")

@export var display_name := "DRONE"
@export var max_health := 55.0
var health := 55.0
@export var max_shield := 0.0
var shield := 0.0
@export var shield_regen_delay := 4.5
@export var shield_regen_rate := 8.0
@export var move_speed := 9.0
@export var hover_height := 6.0
@export var core_value := 4
@export var shot_damage := 12.0
@export var charge_time := 0.55
@export var callsign_prefix := "VX"
@export var dodge_impulse := 11.5
@export var dodge_cooldown := 2.4
@export var bolt_speed := 62.0
@export var lead_factor := 0.65

var player: Node3D
var shoot_cd := 0.0
var strafe_dir := 1.0
var strafe_timer := 0.0
var bob_offset := 0.0
var drone_node: Node3D = null
var drone_timer := 0.0

# 0.6.0–0.10.0 juice & tactical AI state
var charge_timer := -1.0    # >0 while charging a shot
var charge_build := 0.0     # 0..1 charge progress (drives eye/gyro/lean)
var recoil_kick := 0.0      # body kick after firing
var smoke_timer := 0.0      # low-HP smoke puff pacing
var evade_cd := 0.0         # lateral dodge juke cooldown
var stun_timer := 0.0       # brief stagger on shield break
var shield_regen_timer := 0.0
var body_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var shield_mesh: MeshInstance3D = null
var shield_mat: StandardMaterial3D = null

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
	shield = max_shield
	if max_shield > 0.0:
		_build_shield_bubble()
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

func _build_shield_bubble() -> void:
	if shield_mesh != null:
		return
	shield_mesh = MeshInstance3D.new()
	shield_mesh.name = "ShieldBubble"
	var sm := SphereMesh.new()
	sm.radius = 0.98
	sm.height = 1.96
	sm.radial_segments = 16
	sm.rings = 10
	shield_mesh.mesh = sm
	shield_mat = StandardMaterial3D.new()
	shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shield_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shield_mat.albedo_color = Color(0.45, 0.72, 1.0, 0.22)
	shield_mat.emission_enabled = true
	shield_mat.emission = Color(0.55, 0.75, 1.0)
	shield_mat.emission_energy_multiplier = 2.2
	shield_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_mat.disable_receive_shadows = true
	shield_mesh.material_override = shield_mat
	shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shield_mesh)

## Returns true when `hit_pos` lands on the drone's glowing front optic weakspot.
func is_weakspot_hit(hit_pos: Vector3) -> bool:
	var thresh: float = 0.42 * maxf(scale.x, 1.0)
	if eye and eye.is_inside_tree() and hit_pos.distance_to(eye.global_position) <= thresh:
		return true
	if eye_extra and eye_extra.is_inside_tree() and hit_pos.distance_to(eye_extra.global_position) <= thresh:
		return true
	return false

## Rich weapon hit entry point: handles weakspot crits, energy shields, and dodge reflexes (0.10.0).
func take_weapon_damage(amount: float, from_pos = null, hit_pos = null, weapon_tag := "repeater") -> Dictionary:
	var is_crit := false
	var final_dmg := amount
	var hit_shield := false
	var broke_shield := false
	if hit_pos is Vector3 and shield <= 0.0 and is_weakspot_hit(hit_pos):
		is_crit = true
		final_dmg *= 2.0 if weapon_tag == "railgun" else 1.5
	if shield > 0.0:
		hit_shield = true
		var shield_mult := 1.6 if weapon_tag == "railgun" else (1.25 if weapon_tag == "spinfusor" else 1.0)
		var sdmg := final_dmg * shield_mult
		shield -= sdmg
		shield_regen_timer = shield_regen_delay
		var root := get_tree().current_scene as Node3D
		var spos: Vector3 = hit_pos if hit_pos is Vector3 else global_position
		if root:
			FX.shield_hit(root, spos, (spos - global_position).normalized())
		if shield_mat:
			var stw := create_tween()
			stw.tween_property(shield_mat, "albedo_color:a", 0.58, 0.04)
			stw.tween_property(shield_mat, "albedo_color:a", 0.22, 0.18)
		if shield <= 0.0:
			var overflow := -shield / shield_mult
			shield = 0.0
			broke_shield = true
			stun_timer = 0.85
			charge_timer = -1.0
			charge_build = 0.0
			if shield_mesh:
				shield_mesh.visible = false
			if root:
				FX.plasma_burst(root, global_position, 2.6, Color(0.55, 0.78, 1.0))
				FX.play_sfx(root, "shield_break", randf_range(0.95, 1.08), -5.0)
			if player and "hud" in player and player.hud and player.hud.has_method("show_style_callout"):
				player.hud.show_style_callout("SHIELD SHATTERED", "STUNNED", Color(0.55, 0.85, 1.0))
			if overflow > 0.5:
				take_damage(overflow, from_pos)
			return {"damage": sdmg, "crit": false, "shield_hit": true, "shield_broke": true}
		_trigger_evade_juke(from_pos)
		return {"damage": sdmg, "crit": false, "shield_hit": true, "shield_broke": false}
	take_damage(final_dmg, from_pos)
	return {"damage": final_dmg, "crit": is_crit, "shield_hit": hit_shield, "shield_broke": broke_shield}

func _trigger_evade_juke(from_pos) -> void:
	if evade_cd > 0.0 or stun_timer > 0.0:
		return
	evade_cd = dodge_cooldown
	strafe_dir = -strafe_dir
	var away := Vector3.RIGHT
	if from_pos is Vector3:
		away = (global_position - from_pos).normalized()
	elif player and is_instance_valid(player):
		away = (global_position - player.global_position).normalized()
	var lateral := away.cross(Vector3.UP).normalized()
	if lateral.length_squared() < 0.01:
		lateral = Vector3.RIGHT
	velocity += lateral * strafe_dir * dodge_impulse + Vector3.UP * 2.4

func take_damage(amount: float, from_pos = null):
	health -= amount
	shield_regen_timer = shield_regen_delay
	if health_bar and health_bar.has_method("set_health"):
		health_bar.set_health(health, max_health)
	# knockback + reactive dodge juke
	if from_pos != null:
		var dir = (global_position - from_pos).normalized()
		velocity += dir * 6.0 + Vector3.UP * 2.0
	_trigger_evade_juke(from_pos)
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
		var etw := create_tween()
		etw.tween_interval(0.12)
		etw.tween_property(eye, "scale", Vector3.ONE, 0.0)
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
	# explosion + combat pickup drop
	_spawn_explosion()
	_spawn_loot_drop(player_node)
	# notify world to respawn later
	var world = get_tree().current_scene.find_child("World", true, false)
	if world and world.has_method("on_enemy_killed"):
		world.on_enemy_killed(global_position)
	queue_free()

func _spawn_loot_drop(player_node: Node) -> void:
	var root := get_tree().current_scene as Node3D
	if root == null:
		return
	var is_boss := is_in_group("boss")
	var is_heavy := max_health >= 100.0
	var drop_chance := 1.0 if is_boss else (0.85 if is_heavy else 0.58)
	if randf() > drop_chance:
		return
	var drop_pos := global_position
	var world := root.find_child("World", true, false)
	if world and world.has_method("get_height"):
		drop_pos.y = maxf(world.get_height(drop_pos.x, drop_pos.z) + 1.15, minf(global_position.y, world.get_height(drop_pos.x, drop_pos.z) + 2.4))
	var p_cap := float(player_node.armor_max) if (player_node != null and "armor_max" in player_node) else 60.0
	if is_boss:
		var mod_p := Pickup.new()
		root.add_child(mod_p)
		mod_p.setup("armor_mod", drop_pos + Vector3(1.6, 0.0, 0.0), 0.0, ArmorSpec.roll_upgrade(p_cap))
		var od_p := Pickup.new()
		root.add_child(od_p)
		od_p.setup("overdrive", drop_pos + Vector3(-1.6, 0.0, 0.0), 0.0)
		return
	var roll := randf()
	var kind := "medkit"
	var payload: Dictionary = {}
	if is_heavy and roll < 0.24:
		kind = "armor_mod"
		payload = ArmorSpec.roll_upgrade(p_cap)
	elif roll < 0.48:
		kind = "medkit"
	elif roll < 0.80:
		kind = "armor_cell"
	else:
		kind = "overdrive"
	var drop := Pickup.new()
	root.add_child(drop)
	drop.setup(kind, drop_pos, 0.0, payload)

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
	evade_cd = maxf(0.0, evade_cd - delta)
	stun_timer = maxf(0.0, stun_timer - delta)
	if max_shield > 0.0:
		if shield_regen_timer > 0.0:
			shield_regen_timer = maxf(0.0, shield_regen_timer - delta)
		elif shield < max_shield:
			shield = minf(max_shield, shield + shield_regen_rate * delta)
			if shield_mesh and not shield_mesh.visible and shield >= max_shield * 0.25:
				shield_mesh.visible = true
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

	# shooting — charge up (telegraph) then burst (paused while stunned)
	if stun_timer > 0.0:
		charge_timer = -1.0
		charge_build = move_toward(charge_build, 0.0, 6.0 * delta)
	elif charge_timer > 0.0:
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
			if los.is_empty() or can_see:
				charge_timer = charge_time
				if dist < 48.0:
					FX.play_sfx(self, "enemy_charge", randf_range(0.92, 1.08), -11.0)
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

func _predict_aim_point(from: Vector3, proj_speed: float) -> Vector3:
	var target_pos := player.global_position + Vector3.UP * 0.75
	if player is CharacterBody3D and proj_speed > 1.0:
		var dist := from.distance_to(target_pos)
		var t_flight: float = clampf(dist / proj_speed, 0.0, 1.1)
		target_pos += (player as CharacterBody3D).velocity * t_flight * lead_factor
	return target_pos

func shoot_at_player():
	if not is_inside_tree(): return
	if not player or not player.is_inside_tree(): return
	var from = global_position + -global_transform.basis.z * 0.9 + Vector3.UP*0.25
	var to = _predict_aim_point(from, bolt_speed) + Vector3(randf_range(-0.45, 0.45), randf_range(-0.3, 0.3), randf_range(-0.45, 0.45))
	var dir = (to - from).normalized()
	var root = get_tree().current_scene
	if root == null: return
	# Dodgeable glowing plasma bolt + muzzle streak + alien shot SFX
	var proj := Projectile.new()
	root.add_child(proj)
	proj.setup("enemy_bolt", from, dir * bolt_speed, shot_damage, Color(1.0, 0.25, 0.2), self)
	FX.tracer(root, from, from + dir * 7.5, Color(1.0, 0.25, 0.2), 0.04)
	FX.play_sfx(root, "enemy_shot", randf_range(0.92, 1.08), -9.0)
	if muzzle:
		FX.muzzle_flash(muzzle, Color(1.0, 0.35, 0.15), 7.0, 1.4)
	# recoil kick — drone shoves itself backward
	recoil_kick = 0.45
	velocity -= dir * 4.5 + Vector3.UP * 1.2
