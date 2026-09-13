extends Area3D

# SHRINE — redeem cores for perks + heal. Expandable via GameState.perk_defs
@export var shrine_id := 0
var player_in_range := false
var player_ref: Node3D

func _ready():
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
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
	# bob
	$Mesh.position.y = sin(Time.get_ticks_msec()*0.001 + shrine_id)*0.25
	$Ring.position.y = $Mesh.position.y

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
	GameState.emit_signal("message", "HEALED +35 HP  -2 CORES", Color(0.4,1,0.5))
	return true

# called by interaction — but redeem menu handles perk buying globally, shrine just needs to be near
func is_player_near() -> bool:
	return player_in_range
