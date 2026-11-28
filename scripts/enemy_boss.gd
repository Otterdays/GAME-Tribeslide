extends "res://scripts/enemy.gd"

# AETHER OVERLORD (V4 BOSS) — massive shielded sector boss (0.12.0)
# Spawns every N drone kills with a vertical orbital warp beam.
# Alternates a 5-bolt radial plasma fan and a 3-round high-velocity sniper burst.

const FAN_BOLTS := 5
const SNIPER_BOLTS := 3

var _volley_index := 0
var _boss_recoil := 0.95

func _ready():
	add_to_group("boss")
	max_shield = 110.0
	shield_regen_delay = 5.5
	shield_regen_rate = 10.0
	dodge_impulse = 7.5
	dodge_cooldown = 4.0
	bolt_speed = 70.0
	lead_factor = 0.85
	super()
	scale *= 1.85

func shoot_at_player():
	if not is_inside_tree(): return
	if not player or not player.is_inside_tree(): return
	var root := get_tree().current_scene as Node3D
	if root == null: return
	var from := global_position + -global_transform.basis.z * 1.45 + Vector3.UP * 0.35
	var right_vec := global_transform.basis.x
	var use_fan := (_volley_index % 2) == 0
	_volley_index += 1
	if use_fan:
		# 5-bolt radial plasma fan aimed with predictive lead
		var center_target := _predict_aim_point(from, bolt_speed * 0.86)
		var base_dir := (center_target - from).normalized()
		for i in FAN_BOLTS:
			var spread_i := float(i - 2) * 0.085
			var dir := base_dir.rotated(Vector3.UP, spread_i).normalized()
			var proj := Projectile.new()
			root.add_child(proj)
			proj.setup("enemy_bolt", from + right_vec * (spread_i * 3.5), dir * (bolt_speed * 0.86), shot_damage, Color(1.0, 0.32, 0.18), self)
			FX.tracer(root, from, from + dir * 10.0, Color(1.0, 0.42, 0.18), 0.065)
		FX.play_sfx(root, "enemy_shot", 0.62, -4.0)
	else:
		# 3-round high-velocity crimson-gold precision burst
		var lead_target := _predict_aim_point(from, bolt_speed * 1.15)
		for i in SNIPER_BOLTS:
			var offset := Vector3(randf_range(-0.45, 0.45), randf_range(-0.3, 0.3), randf_range(-0.45, 0.45))
			var dir := (lead_target + offset - from).normalized()
			var proj := Projectile.new()
			root.add_child(proj)
			proj.setup("enemy_bolt", from, dir * (bolt_speed * 1.15), shot_damage * 1.1, Color(1.0, 0.78, 0.2), self)
			FX.tracer(root, from, from + dir * 12.0, Color(1.0, 0.82, 0.25), 0.055)
		FX.play_sfx(root, "enemy_shot", 0.84, -4.5)
	if muzzle:
		FX.muzzle_flash(muzzle, Color(1.0, 0.55, 0.15), 12.0, 2.4)
	recoil_kick = _boss_recoil
	velocity -= -global_transform.basis.z * 4.0 + Vector3.UP * 0.8

func die():
	var player_node = get_tree().get_first_node_in_group("player")
	if player_node:
		if player_node.has_method("add_cores"):
			player_node.add_cores(core_value)
		if player_node.has_method("heal"):
			player_node.heal(40.0)
		if "energy" in player_node:
			player_node.energy = 100.0
		if "hud" in player_node and player_node.hud:
			if player_node.hud.has_method("hitmarker"):
				player_node.hud.hitmarker(true)
			if player_node.hud.has_method("show_style_callout"):
				player_node.hud.show_style_callout("OVERLORD VANQUISHED", "+%d CORES  •  FULL ENERGY" % core_value, Color(1.0, 0.86, 0.28))
		if "trauma" in player_node:
			player_node.trauma = minf(1.0, player_node.trauma + 0.55)
	var root := get_tree().current_scene as Node3D
	if root:
		FX.explosion(root, global_position, 2.35)
		FX.debris(root, global_position, 14, 11.0)
		FX.play_sfx(root, "explosion", 0.65, -2.0)
		FX.play_sfx(root, "kill", 0.82, -3.0)
	queue_free()
