extends "res://scripts/enemy.gd"

# DRONE V2 — heavy variant: tankier, burst volley, violet/orange signature (0.7.0)

const BURST_ROUNDS := 3
const BURST_SPREAD := 0.045

var burst_recoil_kick := 0.75

func _ready():
	super()
	# V2 reads heavier: uniform upscale on top of the V1 variety jitter
	scale *= 1.25

func shoot_at_player():
	if not is_inside_tree(): return
	if not player or not player.is_inside_tree(): return
	var from = global_position + -global_transform.basis.z * 0.9 + Vector3.UP*0.25
	var root = get_tree().current_scene
	if root == null: return
	var space = get_world_3d().direct_space_state
	for i in BURST_ROUNDS:
		var to = player.global_position + Vector3.UP*0.7 \
			+ Vector3(randf_range(-1.2, 1.2), randf_range(-0.7, 0.7), randf_range(-1.2, 1.2)) * BURST_SPREAD * 20.0
		var dir = (to - from).normalized()
		FX.tracer(root, from, from + dir * 120.0, Color(0.75, 0.35, 1.0), 0.05)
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
	if muzzle:
		FX.muzzle_flash(muzzle, Color(1.0, 0.45, 0.9), 9.0, 1.7)
	recoil_kick = burst_recoil_kick
	velocity -= -global_transform.basis.z * 6.0 + Vector3.UP * 1.4
