extends CharacterBody3D

# TRIBESLIDE PLAYER — Tribes-like skiing + jetpack + survival RPG

const FX = preload("res://scripts/fx.gd")
const Projectile = preload("res://scripts/projectile.gd")
const WeaponModels = preload("res://scripts/weapon_models.gd")
const ArmorSpec = preload("res://scripts/armor_spec.gd")

const WEAPONS := [
	{
		"id": "repeater",
		"name": "AETHER REPEATER",
		"short": "REPEATER",
		"sub": "RAPID PULSE • CRIT EYE",
		"fire_rate": 0.085,
		"damage": 18.0,
		"spread": 0.008,
		"heat_cost": 0.18,
		"accent": Color(0.2, 0.9, 1.0),
	},
	{
		"id": "spinfusor",
		"name": "AETHER SPINFUSOR",
		"short": "SPINFUSOR",
		"sub": "ENERGY DISC • SPLASH + IMPULSE",
		"fire_rate": 0.85,
		"damage": 48.0,
		"splash_damage": 28.0,
		"splash_radius": 5.5,
		"proj_speed": 68.0,
		"inheritance": 0.35,
		"spread": 0.002,
		"heat_cost": 1.65,
		"accent": Color(0.25, 1.0, 0.72),
	},
	{
		"id": "railgun",
		"name": "VOLT LANCE",
		"short": "LANCE",
		"sub": "PIERCING RAIL • SHREDS SHIELDS",
		"fire_rate": 1.05,
		"damage": 52.0,
		"spread": 0.001,
		"heat_cost": 2.2,
		"accent": Color(1.0, 0.86, 0.28),
	},
]

@onready var head: Node3D = $Head
@onready var cam: Camera3D = $Head/Camera3D
@onready var third_person_camera: Camera3D = $ThirdPersonRig/ThirdPersonCamera
@onready var ray: RayCast3D = $Head/Camera3D/RayCast3D
@onready var gun_model: MeshInstance3D = $Head/Camera3D/Gun
@onready var view_arms: Node3D = $Head/Camera3D/Gun/ViewArms
@onready var muzzle: Marker3D = $Head/Camera3D/Gun/Muzzle
@onready var eject_port: Marker3D = $Head/Camera3D/Gun/EjectPort
@onready var heat_vents: MeshInstance3D = $Head/Camera3D/Gun/HeatVents
@onready var body_rig: Node3D = $BodyRig
@onready var third_person_weapon: Node3D = $BodyRig/ThirdPersonWeapon
@onready var third_person_muzzle: Marker3D = $BodyRig/ThirdPersonWeapon/ThirdPersonMuzzle
@onready var ski_particles: GPUParticles3D = $SkiParticles
@onready var jet_particles: GPUParticles3D = $JetParticles
@onready var jet_smoke: GPUParticles3D = $JetSmoke
@onready var jet_light: OmniLight3D = $JetLight

# Stats
var health: float = 100.0
var armor_spec: Dictionary = ArmorSpec.baseline()
var armor: float = 60.0
var armor_max: float = 60.0
var armor_delay_timer: float = 0.0
var armor_recharging: bool = false
var overdrive_timer: float = 0.0
var energy: float = 100.0
var cores_local: int = 0
var is_dead := false

# Movement tuning — tweak these to go harder
var base_speed := 9.0
var sprint_speed := 13.5
var ski_speed_cap := 42.0 # base, scaled by perk
var jet_thrust := 28.0
var gravity := 22.0
var jump_impulse := 8.5
var friction_ground := 6.5
var friction_ski := 0.45
var friction_air := 0.12
var accel_ground := 55.0
var accel_air := 12.0
var slope_boost := 38.0

# State
var mouse_sens_base := 0.0022
var mouse_sens := 0.0022
var invert_y := false
var pitch := 0.0
var yaw := 0.0
var wish_dir := Vector3.ZERO
var is_skiing := false
var is_jetting := false
var is_crouching := false
var coyote_time := 0.15
var coyote_timer := 0.0
var jump_buffer_time := 0.12
var jump_buffer_timer := 0.0
var has_jumped := false

# 0.6.0–0.9.0 viewmodel / camera / feel juice
const CAMERA_FIRST_PERSON := "first_person"
const CAMERA_THIRD_PERSON := "third_person"
var camera_mode := CAMERA_FIRST_PERSON
var base_fov := 75.0
var is_aiming := false
var aim_blend := 0.0
var trauma := 0.0        # camera shake energy (decays, squared for falloff)
var shake_phase := 0.0
var recoil_pitch := 0.0  # additive camera pitch punch on fire
var land_dip := 0.0      # landing camera dip
var was_on_floor := true
var prev_yaw := 0.0
var yaw_vel := 0.0       # turn rate, drives ski lean
var crouch_blend := 0.0
var jet_blend := 0.0
var look_sway := Vector2.ZERO
var carve_fx_timer := 0.0
var was_jetting := false
var slipstream_chain := 0
var slipstream_timer := 0.0
var kill_streak := 0
var kill_streak_timer := 0.0

# Shooting — 3-weapon Aether Arsenal (Repeater / Spinfusor / Volt Lance)
var weapon_index := 0
var weapon_swap_blend := 0.0
var is_overheated := false
var fire_rate := 0.085
var damage_base := 18.0
var spread := 0.008
var recoil := 0.0
var can_shoot := true
var heat := 0.0

# Independent 3D models per weapon (FP + TP)
var _repeater_fp_nodes: Array[Node3D] = []
var _repeater_tp_nodes: Array[Node3D] = []
var _spinfusor_fp: Dictionary = {}
var _spinfusor_tp: Dictionary = {}
var _railgun_fp: Dictionary = {}
var _railgun_tp: Dictionary = {}
var _disc_reload_blend := 1.0

func get_weapon_info() -> Dictionary:
	return WEAPONS[clampi(weapon_index, 0, WEAPONS.size() - 1)]

func get_weapon_id() -> String:
	return str(get_weapon_info()["id"])

func _init_weapon_models() -> void:
	_repeater_fp_nodes.clear()
	if gun_model:
		for child in gun_model.get_children():
			if child is MeshInstance3D:
				_repeater_fp_nodes.append(child)
		_spinfusor_fp = WeaponModels.build_spinfusor(false)
		gun_model.add_child(_spinfusor_fp["root"])
		_railgun_fp = WeaponModels.build_railgun(false)
		gun_model.add_child(_railgun_fp["root"])
	_repeater_tp_nodes.clear()
	if third_person_weapon:
		for child in third_person_weapon.get_children():
			if child is MeshInstance3D:
				_repeater_tp_nodes.append(child)
		_spinfusor_tp = WeaponModels.build_spinfusor(true)
		third_person_weapon.add_child(_spinfusor_tp["root"])
		_railgun_tp = WeaponModels.build_railgun(true)
		third_person_weapon.add_child(_railgun_tp["root"])
	_apply_active_weapon_model()

func _apply_active_weapon_model() -> void:
	var wid := get_weapon_id()
	var is_rep := wid == "repeater"
	var is_spin := wid == "spinfusor"
	var is_rail := wid == "railgun"
	for n in _repeater_fp_nodes:
		if is_instance_valid(n):
			n.visible = is_rep
	for n in _repeater_tp_nodes:
		if is_instance_valid(n):
			n.visible = is_rep
	if _spinfusor_fp.has("root") and is_instance_valid(_spinfusor_fp["root"]):
		(_spinfusor_fp["root"] as Node3D).visible = is_spin
	if _spinfusor_tp.has("root") and is_instance_valid(_spinfusor_tp["root"]):
		(_spinfusor_tp["root"] as Node3D).visible = is_spin
	if _railgun_fp.has("root") and is_instance_valid(_railgun_fp["root"]):
		(_railgun_fp["root"] as Node3D).visible = is_rail
	if _railgun_tp.has("root") and is_instance_valid(_railgun_tp["root"]):
		(_railgun_tp["root"] as Node3D).visible = is_rail
	if muzzle:
		if is_spin:
			muzzle.position = Vector3(0.0, -0.036, -0.62)
		elif is_rail:
			muzzle.position = Vector3(0.0, -0.043, -0.84)
		else:
			muzzle.position = Vector3(0.0, -0.045, -0.57)
	if third_person_muzzle:
		if is_spin:
			third_person_muzzle.position = Vector3(0.0, -0.02, -0.84)
		elif is_rail:
			third_person_muzzle.position = Vector3(0.0, -0.02, -1.08)
		else:
			third_person_muzzle.position = Vector3(0.0, -0.02, -0.72)

func switch_weapon(idx: int) -> void:
	var target_idx := posmod(idx, WEAPONS.size())
	if target_idx == weapon_index:
		return
	weapon_index = target_idx
	var info := get_weapon_info()
	fire_rate = float(info["fire_rate"])
	damage_base = float(info["damage"])
	spread = float(info["spread"])
	weapon_swap_blend = 1.0
	_apply_active_weapon_model()
	FX.play_sfx(self, "swap", 0.95 + float(weapon_index) * 0.12, -8.0)
	if hud and hud.has_method("update_weapon"):
		hud.update_weapon(info, weapon_index)

# Ammo tracking (infinite — shows count for UI effect)
var ammo_current := 9999
var ammo_max := 9999

# Laser pistol stats
var is_laser := true  # no reload, heat-based cooling only

# Survival
var regen_timer := 0.0

# Referenced
var hud: CanvasLayer

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	health = GameState.get_max_health()
	energy = 100.0
	GameState.perk_unlocked.connect(_on_perk)
	# Settings — mouse sens / invert / fov
	if Engine.has_singleton("Settings") or get_node_or_null("/root/Settings"):
		var s = get_node_or_null("/root/Settings")
		if s:
			# init sens
			var sens_mult = float(s.get_s("controls","mouse_sens")) if s.has_method("get_s") else 1.0
			mouse_sens = mouse_sens_base * sens_mult
			invert_y = bool(s.get_s("controls","invert_y"))
			if s.has_signal("setting_changed"):
				s.setting_changed.connect(_on_setting_changed)
			# apply fov to cam
			var fov = int(s.get_s("video","fov"))
			_apply_camera_fov(float(fov))
			var saved_mode = str(s.get_s("controls", "camera_mode"))
			_set_camera_mode(saved_mode, false)
			# also watch for video fov changes
	else:
		_set_camera_mode(CAMERA_FIRST_PERSON, false)
	# ski particles off by default
	ski_particles.emitting = false
	jet_particles.emitting = false
	jet_smoke.emitting = false
	# ensure ray enabled
	ray.enabled = true
	ray.target_position = Vector3(0,0,-200)
	_init_weapon_models()

func _on_perk(id):
	if id == "vitality":
		var mh = GameState.get_max_health()
		health = min(health + 25.0, mh) # heal on upgrade
	if id == "thrusters":
		energy = min(100.0, energy + 20)

func _on_setting_changed(section, key, value):
	if section == "controls" and key == "mouse_sens":
		mouse_sens = mouse_sens_base * float(value)
	if section == "controls" and key == "invert_y":
		invert_y = bool(value)
	if section == "video" and key == "fov":
		_apply_camera_fov(float(value))
		# also mirror to controls fov slider
	if section == "controls" and key == "fov_slider":
		_apply_camera_fov(float(value))
	if section == "controls" and key == "camera_mode":
		_set_camera_mode(str(value), false)

func _apply_camera_fov(value: float) -> void:
	base_fov = clampf(value, 65.0, 110.0)
	if cam:
		cam.fov = base_fov
	if third_person_camera:
		third_person_camera.fov = base_fov

func _active_camera() -> Camera3D:
	return third_person_camera if camera_mode == CAMERA_THIRD_PERSON else cam

func is_third_person() -> bool:
	return camera_mode == CAMERA_THIRD_PERSON

func _set_camera_mode(mode: String, persist: bool = false) -> void:
	if mode != CAMERA_THIRD_PERSON:
		mode = CAMERA_FIRST_PERSON
	camera_mode = mode
	var third := camera_mode == CAMERA_THIRD_PERSON
	if cam:
		cam.current = not third
	if third_person_camera:
		third_person_camera.current = third
	if gun_model:
		gun_model.visible = not third
	if view_arms:
		view_arms.visible = not third
	if third_person_weapon:
		third_person_weapon.visible = third
	# 0.8.1: first person hides the whole third-person pilot body (chest, pods,
	# visor, fins — 26 BodyRig nodes) so the view is never blocked; only the
	# rifle + glove arms (Head/Camera3D/Gun) stay visible.
	if body_rig:
		body_rig.visible = third
	if persist:
		var settings_node = get_node_or_null("/root/Settings")
		if settings_node and settings_node.has_method("set_s"):
			settings_node.set_s("controls", "camera_mode", camera_mode)

func _input(event):
	if is_dead:
		return
	if event.is_action_pressed("toggle_camera"):
		if get_tree().paused or (hud and hud.is_redeem_open()):
			return
		_set_camera_mode(CAMERA_FIRST_PERSON if is_third_person() else CAMERA_THIRD_PERSON, true)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * mouse_sens
		var y_mult = mouse_sens * (-1 if invert_y else 1)
		# invert_y flips pitch direction
		if invert_y:
			pitch += event.relative.y * mouse_sens
		else:
			pitch -= event.relative.y * mouse_sens
		pitch = clamp(pitch, deg_to_rad(-88), deg_to_rad(88))
		rotation.y = yaw
		head.rotation.x = pitch
		# tactile mouse-look weapon sway (damped in _process)
		look_sway.x = clampf(look_sway.x - event.relative.x * 0.00045, -0.045, 0.045)
		look_sway.y = clampf(look_sway.y + event.relative.y * 0.00045, -0.035, 0.035)
	if event.is_action_pressed("shoot"):
		_try_shoot()
	if event is InputEventKey and event.pressed and not event.echo:
		if not get_tree().paused and not (hud and hud.is_redeem_open()):
			match event.physical_keycode:
				KEY_1: switch_weapon(0)
				KEY_2: switch_weapon(1)
				KEY_3: switch_weapon(2)
				KEY_Q: switch_weapon(weapon_index + 1)
	if event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if not get_tree().paused and not (hud and hud.is_redeem_open()):
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				switch_weapon(weapon_index - 1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				switch_weapon(weapon_index + 1)
	if event.is_action_pressed("redeem"):
		if hud:
			hud.toggle_redeem()
	# ui_cancel handled by PauseMenu (ESC to pause). Keep redeem-close only here.
	if event.is_action_pressed("ui_cancel"):
		if hud and hud.is_redeem_open():
			hud.toggle_redeem()
			get_viewport().set_input_as_handled()
			return
		# else let PauseMenu handle (don't steal mouse here)
		return
	# click to recapture
	if event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		# don't recapture if pause is visible
		var pause_node = get_tree().current_scene.find_child("Pause", true, false)
		if pause_node and pause_node.has_method("_pause") and pause_node.is_paused:
			return
		if hud == null or not hud.is_redeem_open():
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _physics_process(delta):
	if is_dead:
		return
	# ADS (aim down sights) — RMB
	is_aiming = Input.is_action_pressed("aim") and not (hud and hud.is_redeem_open())
	# handle redeem pause
	if hud and hud.is_redeem_open():
		# freeze but regen energy slowly
		energy = min(100.0, energy + 8.0 * delta)
		velocity.x = move_toward(velocity.x, 0, 8 * delta)
		velocity.z = move_toward(velocity.z, 0, 8 * delta)
		velocity.y -= gravity * 0.25 * delta
		move_and_slide()
		return

	var on_floor_prev = is_on_floor()
	var floor_norm = get_floor_normal() if on_floor_prev else Vector3.UP
	var flat_vel = Vector3(velocity.x, 0, velocity.z)
	var speed = flat_vel.length()

	# inputs
	var inp = Vector2.ZERO
	inp.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	inp.y = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	inp = inp.normalized()
	wish_dir = Vector3.ZERO
	if inp != Vector2.ZERO:
		# wish direction relative to yaw (not pitch, to avoid flying)
		var fwd = -transform.basis.z
		var right = transform.basis.x
		fwd.y = 0; fwd = fwd.normalized()
		right.y = 0; right = right.normalized()
		wish_dir = (fwd * inp.y + right * inp.x).normalized()

	is_skiing = Input.is_action_pressed("ski") and on_floor_prev
	is_crouching = Input.is_action_pressed("crouch")
	is_jetting = not on_floor_prev and Input.is_action_pressed("jump") and energy > 0.5

	# cap ski speed by perk
	var cur_ski_cap = ski_speed_cap * GameState.get_slide_mult()

	# gravity & jet
	if not on_floor_prev:
		velocity.y -= gravity * delta
		coyote_timer -= delta
	else:
		coyote_timer = coyote_time
		if velocity.y < 0:
			velocity.y = -0.5 # stick

	if is_jetting and not on_floor_prev:
		if not was_jetting:
			FX.play_sfx(self, "jet", randf_range(0.92, 1.08), -9.0)
		var thrust = GameState.get_jet_thrust() * GameState.get_jet_mult()
		# stronger thrust when looking up? slight
		velocity.y += thrust * delta
		energy -= 22.0 * delta
		energy = max(0, energy)
		jet_particles.emitting = true
		jet_smoke.emitting = true
		# add forward boost if aiming forward
		if wish_dir != Vector3.ZERO:
			velocity += wish_dir * 6.0 * delta
	else:
		jet_particles.emitting = false
		jet_smoke.emitting = false
		# regen energy when not jetting
		if not is_jetting:
			energy = min(100.0, energy + (14.0 + GameState.perks["thrusters"]*2.5) * delta)
	was_jetting = is_jetting and not on_floor_prev

	# jump buffering + coyote time (butter-smooth hill-lip launches)
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	if jump_buffer_timer > 0.0 and (on_floor_prev or coyote_timer > 0.0) and not is_jetting:
		velocity.y = jump_impulse
		has_jumped = true
		coyote_timer = 0.0
		jump_buffer_timer = 0.0
		# bunny hop keeps momentum
	else:
		if on_floor_prev and Input.is_action_just_released("jump"):
			has_jumped = false

	# crouch slide boost — if fast and crouch, get friction reduction + FOV
	var crouch_boost = 1.0
	if is_crouching and speed > 8.0:
		crouch_boost = 1.15

	# --- GROUND PHYSICS ---
	if on_floor_prev:
		if is_skiing:
			# TRIBES CORE: near zero friction + gravity projection onto slope accelerates you
			# compute downhill vector
			var slope_vec = Vector3(floor_norm.x, 0, floor_norm.z) # not quite, better:
			# slope downhill = project gravity onto plane
			var plane_vel = velocity.slide(floor_norm) # velocity along ground
			# gravity component along slope
			var slope_dir = Vector3(floor_norm.x, 0, floor_norm.z).normalized()
			# if floor is sloped, downhill is opposite of normal's horizontal
			# amount of slope: 1 - normal.y
			var slope_amount = clamp(1.0 - floor_norm.y, 0, 1) # 0 flat, 1 wall
			# downhill acceleration: gravity * slope_amount directed downhill
			# downhill direction is -normal.xz
			if slope_amount > 0.02:
				var downhill = -Vector3(floor_norm.x, 0, floor_norm.z).normalized()
				# only boost if moving roughly downhill or standing still, but allow infinite
				velocity += downhill * slope_boost * slope_amount * delta
				# also add vertical component subtly
				velocity.y -= slope_amount * 3.0 * delta
			# low friction, but allow steering
			var accel = accel_ground * 0.55
			if wish_dir != Vector3.ZERO:
				# steering while skiing is weaker at high speed, classic Tribes
				var steer_strength = clamp(1.0 - speed / cur_ski_cap, 0.15, 1.0)
				velocity.x += wish_dir.x * accel * steer_strength * delta
				velocity.z += wish_dir.z * accel * steer_strength * delta
			# cap speed but allow exceed via slope (soft cap)
			if speed > cur_ski_cap * 1.6:
				var limited = flat_vel.normalized() * cur_ski_cap * 1.6
				velocity.x = limited.x
				velocity.z = limited.z
			# light damping, not full friction
			velocity.x = move_toward(velocity.x, velocity.x * 0.998, friction_ski * delta * 6.0)
			velocity.z = move_toward(velocity.z, velocity.z * 0.998, friction_ski * delta * 6.0)
			ski_particles.emitting = speed > 6.0
		else:
			# NORMAL ground movement with friction
			if wish_dir != Vector3.ZERO:
				var target_speed = base_speed
				# sprint when holding ski? Actually ski is friction off, sprint is faster base
				# Let's make holding forward+ski not ski = sprint? For clarity: ski OFF = normal friction, sprint faster
				# We'll treat holding crouch+sprint style: if not skiing and wish_dir forward, allow sprint
				var is_sprinting = Input.is_action_pressed("ski") == false and speed < sprint_speed + 2
				# Actually sprint key is same as ski key, conflict. So use auto-sprint when not skiing and moving forward
				# Better: W+Shift = ski, W alone = sprint. So we already branched: ski true = low friction, false = high friction sprint
				# So here not skiing => we are walking/sprinting with high friction
				var cur_speed = base_speed * crouch_boost
				# if player holds forward and not skiing, give sprint boost
				if wish_dir.dot(-transform.basis.z) > 0.5:
					cur_speed = sprint_speed * crouch_boost
				velocity.x = move_toward(velocity.x, wish_dir.x * cur_speed, accel_ground * delta)
				velocity.z = move_toward(velocity.z, wish_dir.z * cur_speed, accel_ground * delta)
			else:
				# friction stop
				velocity.x = move_toward(velocity.x, 0, friction_ground * 9.0 * delta)
				velocity.z = move_toward(velocity.z, 0, friction_ground * 9.0 * delta)
			ski_particles.emitting = false
			# small slope slide even when not skiing? no
	else:
		# AIR PHYSICS — preserve momentum, limited air control
		if wish_dir != Vector3.ZERO:
			# air control amount scales inverse with speed (fast = less control)
			var air_factor = clamp(1.0 - speed / (cur_ski_cap * 1.2), 0.08, 1.0)
			velocity.x += wish_dir.x * accel_air * air_factor * delta
			velocity.z += wish_dir.z * accel_air * air_factor * delta
		# light air drag
		velocity.x = move_toward(velocity.x, velocity.x, friction_air * delta) # actually slight drag
		velocity.z = move_toward(velocity.z, velocity.z, friction_air * delta)
		# cap insane air speed lightly
		if speed > cur_ski_cap * 1.75:
			var limited = flat_vel.normalized() * cur_ski_cap * 1.75
			velocity.x = limited.x
			velocity.z = limited.z

	var fall_speed := velocity.y
	move_and_slide()
	_update_landing(fall_speed)

	# SURVIVAL regen + rechargeable armor core + overdrive buff decay
	if overdrive_timer > 0.0:
		overdrive_timer = maxf(0.0, overdrive_timer - delta)
	if armor < armor_max:
		if armor_delay_timer > 0.0:
			armor_delay_timer = maxf(0.0, armor_delay_timer - delta)
			armor_recharging = false
		else:
			if not armor_recharging:
				armor_recharging = true
				FX.play_sfx(self, "pickup", 1.18, -11.0)
			armor = minf(armor_max, armor + float(armor_spec.get("recharge_rate", 14.0)) * delta)
			if armor >= armor_max:
				armor_recharging = false
	else:
		armor_recharging = false
	regen_timer += delta
	if regen_timer > 0.1:
		regen_timer = 0
		var regen = GameState.get_regen()
		if regen > 0 and health < GameState.get_max_health() and health > 0:
			health = min(GameState.get_max_health(), health + regen * 0.1)
			if hud: hud.update_health(health, GameState.get_max_health())
	# void fall
	if global_position.y < -80:
		take_damage(999, "VOID")

	# FOV based on speed — builds on user's base_fov + ski/jet boost + ADS zoom
	var target_fov: float = base_fov + clampf(speed - base_speed, 0.0, 30.0) * 0.9
	if is_skiing and speed > 18.0:
		target_fov += 4.0
	if is_jetting:
		target_fov += 2.0
	aim_blend = move_toward(aim_blend, 1.0 if is_aiming else 0.0, 7.0 * delta)
	target_fov *= lerpf(1.0, 0.72, aim_blend)
	var active_cam: Camera3D = _active_camera()
	if active_cam:
		active_cam.fov = lerp(active_cam.fov, target_fov, 6.0 * delta)

	# high-speed ski carve rooster-tail spray
	carve_fx_timer = maxf(0.0, carve_fx_timer - delta)
	if is_skiing and speed > 16.0 and absf(yaw_vel) > 1.6 and carve_fx_timer <= 0.0:
		carve_fx_timer = 0.14
		var carve_root = get_tree().current_scene
		if carve_root:
			var side_dir: Vector3 = transform.basis.x * signf(yaw_vel) - flat_vel.normalized() * 0.5
			FX.ski_carve_spray(carve_root, global_position, side_dir)

	# kill-streak & slipstream chain decay windows
	if kill_streak_timer > 0.0:
		kill_streak_timer = maxf(0.0, kill_streak_timer - delta)
		if kill_streak_timer <= 0.0:
			kill_streak = 0
	if slipstream_timer > 0.0:
		slipstream_timer = maxf(0.0, slipstream_timer - delta)
		if slipstream_timer <= 0.0:
			slipstream_chain = 0

	# turn-rate tracking for camera roll / ski lean (applied in _process)
	yaw_vel = wrapf(yaw - prev_yaw, -PI, PI) / max(delta, 0.0001)
	prev_yaw = yaw

	# continuous shoot
	if Input.is_action_pressed("shoot") and not is_dead:
		_try_shoot()

func _process(delta):
	# heat & recoil recovery (overheated rifles vent twice as fast until cool)
	recoil = move_toward(recoil, 0, 8 * delta)
	var cool_rate := 2.4 if is_overheated else 1.2
	heat = move_toward(heat, 0, cool_rate * delta)
	if is_overheated and heat <= 1.8:
		is_overheated = false
	weapon_swap_blend = move_toward(weapon_swap_blend, 0.0, 5.5 * delta)
	var heat_ratio := heat / 6.0
	var flat_spd := Vector3(velocity.x, 0, velocity.z).length()
	var bob_t := Time.get_ticks_msec() * 0.001
	var spd_ratio: float = clamp((flat_spd - 8.0) / 26.0, 0.0, 1.0)

	# camera juice: trauma shake + landing dip + speed bob + roll
	shake_phase += delta * 14.0
	trauma = move_toward(trauma, 0.0, 1.6 * delta)
	recoil_pitch = move_toward(recoil_pitch, 0.0, 5.5 * delta)
	land_dip = move_toward(land_dip, 0.0, 4.5 * delta)
	crouch_blend = move_toward(crouch_blend, 1.0 if is_crouching else 0.0, 6.0 * delta)
	if is_third_person():
		_update_third_person_camera(delta, bob_t, spd_ratio)
	else:
		# 0.8.1: seat the first-person camera slightly ahead of the body centre
		# so it never sits inside body geometry, then layer the juice offsets.
		cam.position = Vector3(0.0, 0.0, -0.18) + FX.trauma_offset(trauma, shake_phase)
		cam.position.y += -land_dip + sin(bob_t * 9.0) * 0.02 * spd_ratio * (1.0 - aim_blend)
		cam.rotation.z = lerp(cam.rotation.z, clamp(-yaw_vel * 0.035, -0.07, 0.07) * (1.0 - aim_blend * 0.6), 7.0 * delta)
	head.rotation.x = pitch + recoil_pitch
	head.position.y = lerp(head.position.y, lerp(1.55, 1.30, crouch_blend), 8.0 * delta)

	# weapon viewmodel: hip -> ADS blend + bob + mouse look sway + recoil kick
	look_sway = look_sway.lerp(Vector2.ZERO, clampf(10.0 * delta, 0.0, 1.0))
	var wid := get_weapon_id()
	if gun_model:
		var hip_pos := Vector3(0.42, -0.18, -0.48)
		var ads_pos := Vector3(0.0, -0.06, -0.34)
		if wid == "spinfusor":
			hip_pos = Vector3(0.45, -0.20, -0.44)
			ads_pos = Vector3(0.0, -0.072, -0.32)
		elif wid == "railgun":
			hip_pos = Vector3(0.40, -0.17, -0.42)
			ads_pos = Vector3(0.0, -0.088, -0.28)
		var target := hip_pos.lerp(ads_pos, aim_blend)
		var sway_scale := 1.0 - aim_blend * 0.85
		target.x += sin(bob_t * 3.1) * 0.002 * sway_scale + sin(bob_t * 9.0) * 0.014 * spd_ratio * sway_scale + look_sway.x * sway_scale
		target.y += cos(bob_t * 4.2) * 0.002 * sway_scale + abs(cos(bob_t * 9.0)) * 0.016 * spd_ratio * sway_scale - recoil * 0.002 + look_sway.y * sway_scale - weapon_swap_blend * 0.16
		# Most of the impulse travels back along the barrel, with minimal muzzle rise.
		target.z += recoil * 0.025 + weapon_swap_blend * 0.08
		gun_model.position = gun_model.position.lerp(target, clamp(16.0 * delta, 0.0, 1.0))
		gun_model.rotation.x = lerp(gun_model.rotation.x, recoil * 0.004 * (1.0 - aim_blend * 0.5) + look_sway.y * 0.65 * sway_scale - weapon_swap_blend * 0.42, clampf(18.0 * delta, 0.0, 1.0))
		gun_model.rotation.z = lerp(gun_model.rotation.z, (-yaw_vel * 0.018 + look_sway.x * 1.4) * (1.0 - aim_blend), 9.0 * delta)

	# Active weapon live animations & heat-vent glow
	var accent: Color = get_weapon_info()["accent"]
	var heat_col: Color = accent.lerp(FX.heat_color(heat, 6.0), clampf(heat_ratio * 1.1, 0.0, 1.0))
	var heat_energy: float = 0.8 + heat_ratio * 4.2 + (1.2 if is_overheated else 0.0)
	if heat_vents and heat_vents.material_override:
		var hmat := heat_vents.material_override as StandardMaterial3D
		if hmat:
			hmat.emission_energy_multiplier = heat_energy
			hmat.emission = heat_col
	_disc_reload_blend = move_toward(_disc_reload_blend, 1.0, 1.6 * delta)
	for spin_bundle in [_spinfusor_fp, _spinfusor_tp]:
		if spin_bundle.has("disc") and is_instance_valid(spin_bundle["disc"]):
			var disc_node := spin_bundle["disc"] as Node3D
			disc_node.rotation.y += delta * (9.5 + (1.0 - _disc_reload_blend) * 8.0)
			disc_node.scale = Vector3.ONE * lerpf(0.05, 1.0, clampf(_disc_reload_blend, 0.0, 1.0))
			disc_node.position.z = lerpf(-0.22, -0.41, clampf(_disc_reload_blend, 0.0, 1.0))
		if spin_bundle.has("heat_mat"):
			var smat := spin_bundle["heat_mat"] as StandardMaterial3D
			if smat:
				smat.emission_energy_multiplier = heat_energy
				smat.emission = heat_col
	for rail_bundle in [_railgun_fp, _railgun_tp]:
		if rail_bundle.has("core_mat"):
			var cmat := rail_bundle["core_mat"] as StandardMaterial3D
			if cmat:
				cmat.emission_energy_multiplier = 2.4 + sin(bob_t * 6.5) * 0.55 + heat_ratio * 1.8
		if rail_bundle.has("heat_mat"):
			var rmat := rail_bundle["heat_mat"] as StandardMaterial3D
			if rmat:
				rmat.emission_energy_multiplier = heat_energy
				rmat.emission = heat_col

	# jet light + body rig pose (lean / air stance / crouch squash — the body is
	# hidden in first person, so only pose it while the chase camera is active)
	jet_blend = move_toward(jet_blend, 1.0 if is_jetting else 0.0, 5.0 * delta)
	if jet_light:
		var jet_flicker: float = 2.4 + sin(bob_t * 38.0) * 0.45
		jet_light.light_energy = lerp(jet_light.light_energy, jet_flicker * jet_blend, 10.0 * delta)
	if body_rig and is_third_person():
		body_rig.rotation.z = lerp(body_rig.rotation.z, clamp(-yaw_vel * 0.05, -0.5, 0.5), 8.0 * delta)
		body_rig.rotation.x = lerp(body_rig.rotation.x, clamp(-velocity.y * 0.014, -0.35, 0.35), 6.0 * delta)
		var squash: float = lerp(1.0, 0.86, crouch_blend)
		body_rig.scale = body_rig.scale.lerp(Vector3(1, squash, 1), 8.0 * delta)

func _update_third_person_camera(delta: float, bob_t: float, spd_ratio: float) -> void:
	if not third_person_camera:
		return
	var target := global_position + Vector3(0, 1.12, 0)
	var yaw_basis := Basis(Vector3.UP, yaw)
	var desired := target + yaw_basis * Vector3(2.65, 1.7, 6.2)
	desired.y += clampf(sin(pitch) * 2.0, -2.0, 2.0)
	var world := get_world_3d()
	if world:
		var query := PhysicsRayQueryParameters3D.create(target, desired)
		query.collision_mask = 1
		query.exclude = [get_rid()]
		var hit: Dictionary = world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			desired = hit.position + hit.normal * 0.35
	var blend := clampf(delta * 14.0, 0.0, 1.0)
	third_person_camera.global_position = third_person_camera.global_position.lerp(desired, blend)
	var aim_target := target + Vector3(0, clampf(tan(pitch) * 3.2, -8.0, 8.0), 0)
	third_person_camera.look_at(aim_target, Vector3.UP)
	third_person_camera.rotation.z = lerp(third_person_camera.rotation.z, clamp(-yaw_vel * 0.02, -0.045, 0.045), 7.0 * delta)
	third_person_camera.global_position += FX.trauma_offset(trauma * 0.55, shake_phase)
	third_person_camera.global_position.y += sin(bob_t * 7.0) * 0.018 * spd_ratio

func _try_shoot():
	if not can_shoot or is_dead or is_overheated: return
	if hud and hud.is_redeem_open(): return
	var info := get_weapon_info()
	var weapon_id: String = str(info["id"])
	var accent: Color = info["accent"]
	var root = get_tree().current_scene
	var heat_ratio := heat / 6.0
	var flat_vel = Vector3(velocity.x, 0, velocity.z).length()
	var cur_spread = (spread + heat * 0.004 + flat_vel * 0.00018) * lerp(1.0, 0.4, aim_blend)
	var active_cam: Camera3D = _active_camera()
	if not active_cam:
		return
	can_shoot = false
	var fire_marker: Marker3D = third_person_muzzle if is_third_person() else muzzle
	var dir = -active_cam.global_transform.basis.z
	dir += Vector3(randf_range(-cur_spread, cur_spread), randf_range(-cur_spread, cur_spread), randf_range(-cur_spread, cur_spread))
	dir = dir.normalized()
	var beam_col: Color = accent.lerp(FX.heat_color(heat, 6.0), clampf(heat_ratio * 0.65, 0.0, 0.65))
	if fire_marker:
		var flash_scale := 1.45 if weapon_id != "repeater" else (0.9 + heat_ratio * 0.5)
		FX.muzzle_flash(fire_marker, beam_col, 6.5 - heat_ratio * 2.0, flash_scale)
		if root and heat > 3.2:
			FX.heat_wisp(root, fire_marker.global_position, FX.heat_color(heat, 6.0))

	if weapon_id == "spinfusor":
		_fire_spinfusor(root, active_cam, fire_marker, dir, info)
	elif weapon_id == "railgun":
		_fire_railgun(root, active_cam, fire_marker, dir, info, beam_col)
	else:
		_fire_repeater(root, active_cam, fire_marker, dir, heat_ratio, beam_col)

	var heat_cost := float(info["heat_cost"]) * (0.5 if overdrive_timer > 0.0 else 1.0)
	heat = minf(heat + heat_cost, 6.0)
	if heat >= 6.0:
		is_overheated = true
		FX.play_sfx(self, "overheat", randf_range(0.95, 1.05), -6.0)
		if root and fire_marker:
			FX.heat_wisp(root, fire_marker.global_position, Color(1.0, 0.3, 0.15))
	ammo_current = ammo_max
	if hud:
		hud.update_ammo(ammo_current, ammo_max)
	var cadence := float(info["fire_rate"])
	var ctw := create_tween()
	ctw.tween_interval(cadence)
	ctw.tween_callback(_reset_can_shoot)

func get_combat_damage_mult() -> float:
	return GameState.get_damage_mult() * (1.4 if overdrive_timer > 0.0 else 1.0)

func _reset_can_shoot() -> void:
	can_shoot = true

func _fire_repeater(root: Node3D, active_cam: Camera3D, fire_marker: Marker3D, dir: Vector3, heat_ratio: float, beam_col: Color) -> void:
	FX.play_sfx(self, "laser", 1.0 + heat_ratio * 0.24 + randf_range(-0.04, 0.04), -10.0)
	var eject_marker: Marker3D = fire_marker if is_third_person() else eject_port
	if root and eject_marker:
		FX.vent_shard(root, eject_marker.global_transform,
			eject_marker.global_transform.basis.x * randf_range(1.4, 2.4) + Vector3(0, 0.8, 0),
			FX.heat_color(heat, 6.0))
	var from = active_cam.global_position
	var to = from + dir * 400.0
	var space = get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.collision_mask = 0b101 # world + enemies
	var hit = space.intersect_ray(q)
	# Camera chooses the crosshair target; the muzzle must have a clear path to it.
	# Use this same endpoint for damage and the visible beam, including nearby cover.
	if fire_marker and not is_third_person():
		var aim_point: Vector3 = hit.position if hit else to
		q.from = fire_marker.global_position
		q.to = aim_point + (aim_point - q.from).normalized() * 0.01
		q.exclude = [get_rid()]
		hit = space.intersect_ray(q)
		to = aim_point
	var hit_pos = to
	var hit_norm = -dir
	var hit_enemy := false
	var was_crit := false
	if hit:
		hit_pos = hit.position
		hit_norm = hit.normal
		var res := _damage_hit_collider(hit.collider, damage_base * get_combat_damage_mult(), hit_pos, "repeater", root, beam_col)
		hit_enemy = bool(res["hit"])
		was_crit = bool(res["crit"])
	if root:
		if fire_marker:
			FX.tracer(root, fire_marker.global_position, hit_pos, beam_col, 0.03,
				fire_marker if not is_third_person() else null)
		if hit:
			FX.impact(root, hit_pos, hit_norm, hit_enemy)
	if hud and hit_enemy:
		if was_crit and hud.has_method("crit_hitmarker"):
			hud.crit_hitmarker()
		else:
			hud.hitmarker(false)
	if hit_enemy:
		FX.play_sfx(self, "crit" if was_crit else "hit", randf_range(0.95, 1.12), -8.0)
	# A shot must not add more recoil than can recover over the 0.085 s cadence.
	recoil = minf(recoil + 0.6, 0.9)
	recoil_pitch = minf(recoil_pitch + (0.003 + heat_ratio * 0.002) * lerpf(1.0, 0.5, aim_blend), 0.008)
	trauma = min(1.0, trauma + 0.10 + heat_ratio * 0.05)

func _fire_spinfusor(root: Node3D, active_cam: Camera3D, fire_marker: Marker3D, dir: Vector3, info: Dictionary) -> void:
	_disc_reload_blend = 0.0
	FX.play_sfx(self, "disc", randf_range(0.94, 1.06), -6.0)
	if root:
		var from := active_cam.global_position
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 240.0)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.collision_mask = 0b101
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		var aim_pt: Vector3 = hit.position if hit else (from + dir * 240.0)
		var spawn_pos: Vector3 = fire_marker.global_position if fire_marker else (from + dir * 0.9)
		var launch_dir: Vector3 = (aim_pt - spawn_pos).normalized()
		var proj := Projectile.new()
		root.add_child(proj)
		var mult := get_combat_damage_mult()
		var proj_vel: Vector3 = launch_dir * float(info["proj_speed"]) + velocity * float(info["inheritance"])
		proj.setup("spinfusor", spawn_pos, proj_vel, float(info["damage"]) * mult, info["accent"], self,
			float(info["splash_damage"]) * mult, float(info["splash_radius"]))
	recoil = minf(recoil + 1.25, 1.45)
	recoil_pitch = minf(recoil_pitch + 0.014 * lerpf(1.0, 0.55, aim_blend), 0.022)
	trauma = minf(1.0, trauma + 0.24)

func _fire_railgun(root: Node3D, active_cam: Camera3D, fire_marker: Marker3D, dir: Vector3, info: Dictionary, beam_col: Color) -> void:
	FX.play_sfx(self, "rail", randf_range(0.96, 1.04), -5.0)
	var from := active_cam.global_position
	var to := from + dir * 480.0
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	var end_pos := to
	var hit_any_enemy := false
	var any_crit := false
	var mult := get_combat_damage_mult()
	# Pierces up to 2 enemies; stops immediately on world geometry
	for _step in 3:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.collision_mask = 0b101
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		end_pos = hit.position
		var res := _damage_hit_collider(hit.collider, float(info["damage"]) * mult, hit.position, "railgun", root, beam_col)
		if root:
			FX.impact(root, hit.position, hit.normal, bool(res["hit"]))
		if bool(res["hit"]):
			hit_any_enemy = true
			if bool(res["crit"]):
				any_crit = true
			if hit.collider is CollisionObject3D:
				exclude.append((hit.collider as CollisionObject3D).get_rid())
			from = hit.position + dir * 0.2
		else:
			break
	if root and fire_marker:
		FX.rail_beam(root, fire_marker.global_position, end_pos, info["accent"],
			fire_marker if not is_third_person() else null)
	if hud and hit_any_enemy:
		if any_crit and hud.has_method("crit_hitmarker"):
			hud.crit_hitmarker()
		else:
			hud.hitmarker(false)
	if hit_any_enemy:
		FX.play_sfx(self, "crit" if any_crit else "hit", randf_range(1.05, 1.2), -6.0)
	recoil = minf(recoil + 1.35, 1.5)
	recoil_pitch = minf(recoil_pitch + 0.018 * lerpf(1.0, 0.5, aim_blend), 0.026)
	trauma = minf(1.0, trauma + 0.28)

func _damage_hit_collider(collider: Object, dmg: float, hit_pos: Vector3, weapon_id: String, root: Node3D, col: Color) -> Dictionary:
	var target: Node = null
	if collider is Node:
		var cn := collider as Node
		if cn.has_method("take_weapon_damage") or cn.has_method("take_damage"):
			target = cn
		elif cn.is_in_group("enemy") and cn.get_parent() and cn.get_parent().has_method("take_damage"):
			target = cn.get_parent()
	if target == null:
		return {"hit": false, "crit": false}
	if target.has_method("take_weapon_damage"):
		var res: Dictionary = target.take_weapon_damage(dmg, global_position, hit_pos, weapon_id)
		var dealt: int = int(round(float(res.get("damage", dmg))))
		var is_crit: bool = bool(res.get("crit", false))
		if root:
			if is_crit:
				FX.crit_number(root, hit_pos, dealt)
			else:
				FX.damage_number(root, hit_pos, dealt, col)
		return {"hit": true, "crit": is_crit}
	target.take_damage(dmg, global_position)
	if root:
		FX.damage_number(root, hit_pos, int(round(dmg)), col)
	return {"hit": true, "crit": false}

## Tribes Blue Plate Special reward for direct mid-air / long-range Spinfusor hits (0.10.0).
func on_blue_plate_hit(_hit_pos := Vector3.ZERO) -> void:
	add_cores(1)
	if hud and hud.has_method("show_style_callout"):
		hud.show_style_callout("BLUE PLATE SPECIAL!", "+1 BONUS CORE", Color(0.25, 1.0, 0.78))

## Supersonic Slipstream Boost Gate impulse + chain bonus (0.12.0).
func apply_slipstream_boost(gate_dir: Vector3, gate_pos: Vector3, boost_speed := 26.0, energy_restore := 45.0) -> void:
	if is_dead:
		return
	var flat_v := Vector3(velocity.x, 0.0, velocity.z)
	var boost_dir := gate_dir
	if flat_v.length() > 6.0:
		# Align with travel direction if passing through either face of the ring
		boost_dir = flat_v.normalized() if flat_v.dot(gate_dir) >= 0.0 else (-gate_dir)
	elif -transform.basis.z.dot(gate_dir) < 0.0:
		boost_dir = -gate_dir
	boost_dir.y = 0.0
	boost_dir = boost_dir.normalized() if boost_dir.length_squared() > 0.001 else Vector3.FORWARD
	velocity += boost_dir * boost_speed + Vector3(0.0, 4.5, 0.0)
	energy = minf(100.0, energy + energy_restore)
	trauma = minf(1.0, trauma + 0.22)
	slipstream_chain = slipstream_chain + 1 if slipstream_timer > 0.0 else 1
	slipstream_timer = 10.0
	var root := get_tree().current_scene as Node3D
	if root:
		FX.slipstream_pop(root, gate_pos, boost_dir)
	FX.play_sfx(self, "boost", minf(1.0 + float(slipstream_chain - 1) * 0.09, 1.5), -5.0)
	var bonus := 0
	var title := "SLIPSTREAM BOOST!"
	var sub := "+45% JET ENERGY"
	var col := Color(0.28, 1.0, 0.88)
	if slipstream_chain >= 2:
		bonus = mini(slipstream_chain, 4)
		title = "SLIPSTREAM ×%d" % slipstream_chain
		sub = "+%d CORES  •  +45%% ENERGY" % bonus
		col = Color(1.0, 0.88, 0.32) if slipstream_chain >= 3 else Color(0.35, 1.0, 0.72)
		add_cores(bonus)
	if hud and hud.has_method("show_style_callout"):
		hud.show_style_callout(title, sub, col)

## Landing impact: camera dip + shake + snow poof (called from _physics_process).
func _update_landing(fall_speed: float) -> void:
	var grounded := is_on_floor()
	if grounded and not was_on_floor and fall_speed < -7.0:
		var impact_ratio: float = clamp((-fall_speed - 7.0) / 18.0, 0.0, 1.0)
		land_dip = 0.10 + impact_ratio * 0.16
		trauma = min(1.0, trauma + 0.15 + impact_ratio * 0.35)
		var root = get_tree().current_scene
		if root:
			FX.particle_burst(root, global_position + Vector3(0, 0.05, 0), Vector3.UP, 16,
				Color(0.85, 0.92, 1.0, 0.75), Color(0.6, 0.7, 0.85, 0.0),
				1.2, 3.2, 0.14, 0.34, 0.6, 1.0, 65.0, true)
			if is_skiing:
				var flat_v := Vector3(velocity.x, 0.0, velocity.z)
				if flat_v.length() > 10.0:
					FX.ski_carve_spray(root, global_position, -flat_v.normalized())
		FX.play_sfx(self, "land", lerpf(1.1, 0.78, impact_ratio), lerpf(-11.0, -5.0, impact_ratio))
	was_on_floor = grounded

func take_damage(amount, from=null):
	if is_dead: return
	var remaining: float = float(amount)
	var is_void: bool = (from is String and from == "VOID")
	var absorbed := 0.0
	var armor_broke := false
	armor_delay_timer = float(armor_spec.get("recharge_delay", 3.6))
	armor_recharging = false
	if not is_void and armor > 0.0:
		absorbed = minf(armor, remaining)
		armor = maxf(0.0, armor - absorbed)
		remaining -= absorbed
		if armor <= 0.0 and absorbed > 0.0:
			armor_broke = true
			FX.play_sfx(self, "shield_break", 0.92, -5.0)
			_trigger_armor_nova()
	if remaining > 0.0:
		health = maxf(0.0, health - remaining)
	if hud:
		if hud.has_method("update_armor"):
			hud.update_armor(armor, armor_max, str(armor_spec.get("name", "AEGIS MK-I")), ArmorSpec.rarity_color(str(armor_spec.get("rarity", "common"))))
		hud.update_health(health, GameState.get_max_health())
		# pass a relative hit angle when we know where it came from (HUD shows a blip)
		var dir_angle := -999.0
		if from is Vector3:
			var active_cam: Camera3D = _active_camera()
			var to_src: Vector3 = from - active_cam.global_position
			to_src.y = 0.0
			if to_src.length_squared() > 0.01:
				var fwd := -active_cam.global_transform.basis.z
				fwd.y = 0.0
				var rightv := active_cam.global_transform.basis.x
				rightv.y = 0.0
				dir_angle = atan2(to_src.dot(rightv), to_src.dot(fwd))
		hud.hit_flash(dir_angle)
	# directional camera shake (softer while armor absorbs the hit)
	var shake_scale := 0.45 if remaining <= 0.0 else 1.0
	trauma = min(1.0, trauma + clamp(amount * 0.008, 0.12, 0.5) * shake_scale)
	if remaining > 0.0 or armor_broke:
		FX.play_sfx(self, "hurt", randf_range(0.9, 1.08), -6.0)
	else:
		FX.play_sfx(self, "hit", randf_range(0.58, 0.72), -8.0)
	if health <= 0:
		die()

func _trigger_armor_nova() -> void:
	var nova_dmg: float = float(armor_spec.get("nova_damage", 0.0))
	if nova_dmg <= 0.0:
		return
	var root := get_tree().current_scene as Node3D
	var col := ArmorSpec.rarity_color(str(armor_spec.get("rarity", "rare")))
	if root:
		FX.plasma_burst(root, global_position + Vector3(0, 1.0, 0), 7.5, col)
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and enemy is Node3D:
			if (enemy as Node3D).global_position.distance_to(global_position) <= 10.0:
				if enemy.has_method("take_damage"):
					enemy.take_damage(nova_dmg, global_position)

## Equip a Borderlands-style rechargeable armor core spec (0.13.0).
func equip_armor(spec: Dictionary) -> void:
	if spec.is_empty():
		return
	armor_spec = spec.duplicate(true)
	armor_max = float(armor_spec.get("capacity", 60.0))
	armor = armor_max
	armor_delay_timer = 0.0
	armor_recharging = false
	var col := ArmorSpec.rarity_color(str(armor_spec.get("rarity", "common")))
	if hud:
		if hud.has_method("update_armor"):
			hud.update_armor(armor, armor_max, str(armor_spec.get("name", "AEGIS MK-I")), col)
		if hud.has_method("show_style_callout"):
			var sub := "%d CAP • %d/s RECHARGE" % [int(armor_max), int(armor_spec.get("recharge_rate", 14.0))]
			if float(armor_spec.get("nova_damage", 0.0)) > 0.0:
				sub += " • EMP NOVA"
			hud.show_style_callout("ARMOR CORE: %s" % str(armor_spec.get("name", "")), sub, col)
	FX.play_sfx(self, "upgrade", 1.05, -5.0)

## Applies a combat pickup collected in the field (0.13.0).
func apply_combat_pickup(kind: String, payload: Dictionary = {}) -> bool:
	if is_dead:
		return false
	match kind:
		"medkit":
			var mh := GameState.get_max_health()
			if health < mh:
				heal(35.0)
			else:
				armor = minf(armor_max, armor + 20.0)
				energy = minf(100.0, energy + 25.0)
			FX.play_sfx(self, "heal", randf_range(0.96, 1.08), -6.0)
			if hud and hud.has_method("show_msg"):
				hud.show_msg("+35 HP MED-CELL", Color(0.25, 1.0, 0.58))
			return true
		"armor_cell":
			armor = minf(armor_max, armor + 40.0)
			armor_delay_timer = 0.0
			energy = minf(100.0, energy + 20.0)
			if hud and hud.has_method("update_armor"):
				hud.update_armor(armor, armor_max, str(armor_spec.get("name", "AEGIS MK-I")), ArmorSpec.rarity_color(str(armor_spec.get("rarity", "common"))))
			FX.play_sfx(self, "pickup", 1.12, -6.0)
			if hud and hud.has_method("show_msg"):
				hud.show_msg("+40 ARMOR • RECHARGE BOOST", Color(0.3, 0.88, 1.0))
			return true
		"overdrive":
			overdrive_timer = maxf(overdrive_timer, 8.0)
			is_overheated = false
			heat = 0.0
			energy = minf(100.0, energy + 40.0)
			FX.play_sfx(self, "boost", 1.15, -5.0)
			if hud and hud.has_method("show_style_callout"):
				hud.show_style_callout("OVERDRIVE ENGAGED!", "+40% DAMAGE • 50% LESS HEAT (8s)", Color(1.0, 0.84, 0.25))
			return true
		"armor_mod":
			var next_spec := payload if not payload.is_empty() else ArmorSpec.roll_upgrade(armor_max)
			equip_armor(next_spec)
			return true
	return false

## Momentum & streak reward hook called by enemy.gd on drone destruction (0.9.0).
func on_enemy_killed_by_player(_enemy_pos := Vector3.ZERO) -> void:
	kill_streak += 1
	kill_streak_timer = 4.5
	trauma = minf(1.0, trauma + 0.16)
	FX.play_sfx(self, "kill", minf(1.0 + float(kill_streak - 1) * 0.08, 1.45), -6.0)
	var flat_spd := Vector3(velocity.x, 0.0, velocity.z).length()
	var airborne := not is_on_floor()
	var high_speed := flat_spd >= 22.0
	var bonus := 0
	var title := ""
	var sub := ""
	var col := Color(0.4, 1.0, 0.85)
	if airborne and high_speed:
		bonus = 2
		title = "APEX AIRSHOT"
		sub = "+2 BONUS CORES"
		col = Color(1.0, 0.88, 0.35)
	elif airborne:
		bonus = 1
		title = "AIRSHOT"
		sub = "+1 BONUS CORE"
		col = Color(0.35, 0.95, 1.0)
	elif high_speed:
		bonus = 1
		title = "HIGH-SPEED KILL"
		sub = "+1 BONUS CORE"
		col = Color(0.4, 1.0, 0.72)
	if kill_streak >= 2:
		var streak_txt := "DOUBLE KILL" if kill_streak == 2 else ("TRIPLE KILL" if kill_streak == 3 else "RAMPAGE ×%d" % kill_streak)
		if title == "":
			title = streak_txt
			col = Color(1.0, 0.65, 0.25)
		else:
			sub = "%s  •  %s" % [streak_txt, sub]
	if bonus > 0:
		add_cores(bonus)
	if title != "" and hud and hud.has_method("show_style_callout"):
		hud.show_style_callout(title, sub, col)

func heal(amount):
	health = min(GameState.get_max_health(), health + amount)
	if hud: hud.update_health(health, GameState.get_max_health())

func add_cores(n):
	GameState.add_cores(n)
	if hud: hud.update_cores()

func die():
	if is_dead: return
	is_dead = true
	if hud:
		hud.show_death()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	# slow mo
	Engine.time_scale = 0.25
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = 1.0

func respawn():
	is_dead = false
	health = GameState.get_max_health()
	armor = armor_max
	armor_delay_timer = 0.0
	armor_recharging = false
	overdrive_timer = 0.0
	energy = 100.0
	var spawn_y := 16.0
	var scene = get_tree().current_scene
	if scene:
		var world = scene.get_node_or_null("World")
		if world and world.has_method("get_height"):
			spawn_y = world.get_height(0.0, 0.0) + 3.0
	global_position = Vector3(0, spawn_y, 0)
	velocity = Vector3.ZERO
	recoil_pitch = 0.0
	land_dip = 0.0
	trauma = 0.0
	if hud:
		if hud.has_method("update_armor"):
			hud.update_armor(armor, armor_max, str(armor_spec.get("name", "AEGIS MK-I")), ArmorSpec.rarity_color(str(armor_spec.get("rarity", "common"))))
		hud.update_health(health, GameState.get_max_health())
		hud.hide_death()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
