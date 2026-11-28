extends Area3D

# SHRINE — redeem cores for perks + heal. Expandable via GameState.perk_defs
const FX = preload("res://scripts/fx.gd")
@export var shrine_id := 0
var player_in_range := false
var player_ref: Node3D
var _obelisk_ring: Node3D = null

func _ready():
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	_dress_shrine()
	# beacon light pulse
	var light = $Beacon
	if light:
		var tw = create_tween().set_loops()
		tw.tween_property(light, "light_energy", 2.8, 1.1)
		tw.tween_property(light, "light_energy", 0.9, 1.1)
	# rotation
func _process(delta):
	$Mesh.rotate_y(0.45 * delta)
	$Ring.rotate_y(-0.9 * delta)
	if _obelisk_ring:
		_obelisk_ring.rotate_y(0.28 * delta)
	# bob
	$Mesh.position.y = sin(Time.get_ticks_msec()*0.001 + shrine_id)*0.25
	$Ring.position.y = $Mesh.position.y

## 0.12.1 shrine architecture: stepped octagonal pedestal, 3 orbiting obelisk fins,
## 65 m translucent sky-beacon beam, and rising Aether motes.
func _dress_shrine() -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.11, 0.15, 0.19)
	stone_mat.metallic = 0.72
	stone_mat.roughness = 0.34
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(0.22, 1.0, 0.72)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.18, 1.0, 0.68)
	glow_mat.emission_energy_multiplier = 3.0

	# Stepped octagonal altar pedestal
	for tier in 2:
		var ped := MeshInstance3D.new()
		ped.name = "Pedestal_%d" % tier
		var cm := CylinderMesh.new()
		cm.top_radius = 2.6 - float(tier) * 0.65
		cm.bottom_radius = 2.95 - float(tier) * 0.65
		cm.height = 0.42
		cm.radial_segments = 8
		ped.mesh = cm
		ped.material_override = stone_mat
		ped.position = Vector3(0.0, -0.58 + float(tier) * 0.38, 0.0)
		add_child(ped)

	# 3 orbiting obelisk fins around the floating core
	_obelisk_ring = Node3D.new()
	_obelisk_ring.name = "ObeliskRing"
	add_child(_obelisk_ring)
	for k in 3:
		var ang := float(k) * (TAU / 3.0)
		var fin := MeshInstance3D.new()
		fin.name = "ObeliskFin_%d" % k
		var fm := BoxMesh.new()
		fm.size = Vector3(0.26, 2.2, 0.55)
		fin.mesh = fm
		fin.material_override = stone_mat
		fin.position = Vector3(cos(ang) * 2.15, 1.15, sin(ang) * 2.15)
		fin.rotation = Vector3(0.0, -ang + PI * 0.5, 0.16)
		_obelisk_ring.add_child(fin)
		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.08, 1.65, 0.12)
		strip.mesh = sm
		strip.material_override = glow_mat
		strip.position = Vector3(0.0, 0.0, -0.25)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fin.add_child(strip)

	# Tall translucent sky-beacon beam so shrines read across the 1800 m frontier
	var beam := MeshInstance3D.new()
	beam.name = "SkyBeam"
	var bm := CylinderMesh.new()
	bm.top_radius = 0.45
	bm.bottom_radius = 0.22
	bm.height = 65.0
	bm.radial_segments = 12
	beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_color = Color(0.18, 1.0, 0.72, 0.14)
	bmat.emission_enabled = true
	bmat.emission = Color(0.18, 1.0, 0.72)
	bmat.emission_energy_multiplier = 2.2
	beam.material_override = bmat
	beam.position = Vector3(0.0, 33.5, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)

func _on_enter(body):
	if body.is_in_group("player"):
		player_in_range = true
		player_ref = body
		if body.has_method("heal"):
			# shrine passive small heal aura
			pass

func _on_exit(body):
	if body.is_in_group("player"):
		player_in_range = false
		player_ref = null

func try_heal_player():
	if not player_ref: return false
	if player_ref.health >= GameState.get_max_health(): return false
	if GameState.cores < 2: return false
	GameState.cores -= 2
	player_ref.heal(35)
	FX.play_sfx(self, "heal", 1.0, -5.0)
	GameState.emit_signal("message", "HEALED +35 HP  -2 CORES", Color(0.4,1,0.5))
	return true

# called by interaction — but redeem menu handles perk buying globally, shrine just needs to be near
func is_player_near() -> bool:
	return player_in_range
