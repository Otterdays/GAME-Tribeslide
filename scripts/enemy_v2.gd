extends "res://scripts/enemy.gd"

# DRONE V2 — heavy variant: tankier, burst volley, violet/orange signature (0.7.0)

const BURST_ROUNDS := 3
const BURST_SPREAD := 0.045

var burst_recoil_kick := 0.75

func _ready():
	max_shield = 45.0
	super()
	# V2 reads heavier: uniform upscale on top of the V1 variety jitter
	scale *= 1.25

func shoot_at_player():
	if not is_inside_tree(): return
	if not player or not player.is_inside_tree(): return
	var from = global_position + -global_transform.basis.z * 0.9 + Vector3.UP*0.25
	var root = get_tree().current_scene
	if root == null: return
	var lead_target := _predict_aim_point(from, bolt_speed * 0.92)
	for i in BURST_ROUNDS:
		var to = lead_target \
			+ Vector3(randf_range(-1.2, 1.2), randf_range(-0.7, 0.7), randf_range(-1.2, 1.2)) * BURST_SPREAD * 20.0
		var dir = (to - from).normalized()
		var proj := Projectile.new()
		root.add_child(proj)
		proj.setup("enemy_bolt", from, dir * (bolt_speed * 0.92), shot_damage, Color(0.82, 0.38, 1.0), self)
		FX.tracer(root, from, from + dir * 8.5, Color(0.75, 0.35, 1.0), 0.05)
	if muzzle:
		FX.muzzle_flash(muzzle, Color(1.0, 0.45, 0.9), 9.0, 1.7)
	FX.play_sfx(root, "enemy_shot", 0.76, -7.0)
	recoil_kick = burst_recoil_kick
	velocity -= -global_transform.basis.z * 6.0 + Vector3.UP * 1.4
