extends "res://scripts/enemy.gd"

# DRONE V3 (INTERCEPTOR) — fast emerald/gold flanker with turbo dash + twin plasma bolts (0.10.0)

const TWIN_BOLTS := 2

var dash_cd := 2.8
var dash_impulse := 22.0

func _ready():
	dodge_impulse = 15.0
	dodge_cooldown = 1.6
	bolt_speed = 74.0
	lead_factor = 0.8
	super()

func _physics_process(delta):
	super(delta)
	if not player or not is_instance_valid(player) or stun_timer > 0.0:
		return
	dash_cd -= delta
	var dist := global_position.distance_to(player.global_position)
	if dash_cd <= 0.0 and dist > 12.0 and dist < 68.0:
		dash_cd = randf_range(3.0, 4.6)
		var to_p := (player.global_position - global_position).normalized()
		var side := to_p.cross(Vector3.UP).normalized()
		var dash_dir := (side * strafe_dir * 0.82 + to_p * 0.58).normalized()
		velocity += dash_dir * dash_impulse
		var root := get_tree().current_scene as Node3D
		if root:
			FX.particle_burst(root, global_position, -dash_dir, 14,
				Color(0.25, 1.0, 0.72), Color(0.1, 0.65, 0.9, 0.0),
				3.5, 9.0, 0.06, 0.14, 0.36, -1.0, 35.0)
		FX.play_sfx(self, "jet", randf_range(1.25, 1.45), -11.0)

func shoot_at_player():
	if not is_inside_tree(): return
	if not player or not player.is_inside_tree(): return
	var root := get_tree().current_scene as Node3D
	if root == null: return
	var lead_target := _predict_aim_point(global_position, bolt_speed)
	var right_vec := global_transform.basis.x
	for i in TWIN_BOLTS:
		var side_sign := -1.0 if i == 0 else 1.0
		var from := global_position + -global_transform.basis.z * 0.85 + right_vec * (side_sign * 0.52) + Vector3.UP * 0.15
		var dir := (lead_target - from).normalized()
		var proj := Projectile.new()
		root.add_child(proj)
		proj.setup("enemy_bolt", from, dir * bolt_speed, shot_damage, Color(0.25, 1.0, 0.65), self)
		FX.tracer(root, from, from + dir * 7.0, Color(0.25, 1.0, 0.65), 0.036)
	if muzzle:
		FX.muzzle_flash(muzzle, Color(0.3, 1.0, 0.72), 8.0, 1.35)
	FX.play_sfx(self, "enemy_shot", randf_range(1.18, 1.35), -8.5)
	recoil_kick = 0.38
	velocity -= -global_transform.basis.z * 3.2 + Vector3.UP * 0.8
