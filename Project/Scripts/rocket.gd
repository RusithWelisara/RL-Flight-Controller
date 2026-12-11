extends RigidBody3D

@export var landing_pad: Node3D
#@export var max_main_thrust: float = 2800.0 # ~2.8x gravity weight (100kg * 9.8 = 980N)
@export var rocket_mass: float = 25000.0
@export var max_main_thrust: float = 900000.0
@export var max_gimbal_angle: float = deg_to_rad(8.0)
@export var gimbal_speed: float = deg_to_rad(15.0)
@export var rcs_thrust: float = 2000.0

@onready var gimbal_pivot: Node3D = $GimbalPivot
@onready var main_nozzle: Marker3D = $GimbalPivot/MainNozzle
@onready var ai_controller: AIController3D = $AIController3D

var prev_distance: float = 0.0

var success_count: int = 0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	reset_rocket()

func reset_rocket() -> void:
	# Spawn 25m to 35m above the pad with slight random horizontal offset and tilt
	var spawn_x = randf_range(-8.0, 8.0)
	var spawn_y = randf_range(25.0, 35.0)
	var spawn_z = randf_range(-8.0, 8.0)
	
	global_position = landing_pad.global_position + Vector3(spawn_x, spawn_y, spawn_z)
	rotation = Vector3(randf_range(-0.25, 0.25), 0.0, randf_range(-0.25, 0.25))
	
	linear_velocity = Vector3(randf_range(-2.0, 2.0), randf_range(-5.0, -1.0), randf_range(-2.0, 2.0))
	angular_velocity = Vector3.ZERO
	gimbal_pivot.rotation = Vector3.ZERO
	
	prev_distance = global_position.distance_to(landing_pad.global_position)

func _physics_process(delta: float) -> void:
	if ai_controller.needs_reset:
		ai_controller.reset()
		reset_rocket()
		return

	# 1. Tilt Gimbal
	var target_x = ai_controller.gimbal_x * max_gimbal_angle
	var target_z = ai_controller.gimbal_z * max_gimbal_angle
	gimbal_pivot.rotation.x = move_toward(gimbal_pivot.rotation.x, target_x, gimbal_speed * delta)
	gimbal_pivot.rotation.z = move_toward(gimbal_pivot.rotation.z, target_z, gimbal_speed * delta)

	# 2. Apply Main Engine Force
	var thrust_dir = main_nozzle.global_transform.basis.y
	var main_force = thrust_dir * (ai_controller.throttle * max_main_thrust)
	apply_force(main_force, main_nozzle.global_position - global_position)

	# 3. Apply Top RCS Thrusters
	_apply_rcs($RCS_Forward, $RCS_Back, ai_controller.rcs_pitch)
	_apply_rcs($RCS_Left, $RCS_Right, ai_controller.rcs_roll)

	# 4. Step Rewards & Bounds Check
	_calculate_step_reward()

func _apply_rcs(neg_node: Marker3D, pos_node: Marker3D, input: float) -> void:
	if abs(input) < 0.05:
		return
	var active = neg_node if input < 0.0 else pos_node
	var force = active.global_transform.basis.z * (abs(input) * rcs_thrust)
	apply_force(force, active.global_position - global_position)

func _calculate_step_reward() -> void:
	var dist = global_position.distance_to(landing_pad.global_position)
	var up_alignment = global_transform.basis.y.dot(Vector3.UP) # 1.0 = straight up

	# Reward getting closer to pad, penalize tilting and wasting fuel
	var progress_reward = (prev_distance - dist) * 2.0
	var upright_reward = up_alignment * 0.05
	var fuel_penalty = ai_controller.throttle * 0.02
	
	ai_controller.reward += progress_reward + upright_reward - fuel_penalty
	prev_distance = dist

	# Out of bounds check (flew too far away or flipped upside down)
	if dist > 60.0 or up_alignment < 0.2:
		ai_controller.reward -= 50.0
		ai_controller.done = true
		ai_controller.needs_reset = true

func _on_body_entered(body: Node) -> void:
	if ai_controller.done:
		return
		
	var speed = linear_velocity.length()
	var up_alignment = global_transform.basis.y.dot(Vector3.UP)
	
	# Successful landing criteria: hit the pad, slow speed (< 3.5 m/s), upright
	if body.is_in_group("landing_pad") and speed < 3.5 and up_alignment > 0.92:
		ai_controller.reward += 100.0
		success_count += 1
		print("Succesful Landings: " , success_count)
	else:
		# Crashed on ground, hit pad too fast, or tipped over
		ai_controller.reward -= 50.0
		
	ai_controller.done = true
	ai_controller.needs_reset = true
