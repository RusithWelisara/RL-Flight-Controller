extends AIController3D

@onready var rocket: RigidBody3D = get_parent()

var throttle: float = 0.0
var gimbal_x: float = 0.0
var gimbal_z: float = 0.0
var rcs_pitch: float = 0.0
var rcs_roll: float = 0.0

func get_obs() -> Dictionary:
	var pad_pos = rocket.landing_pad.global_position
	# Adjust target Y so 0.0 means rocket bottom is resting on the pad surface
	var target_offset = (pad_pos + Vector3(0, 3.2, 0)) - rocket.global_position
	
	# Transform vectors into rocket's local space for faster learning
	var local_target = rocket.global_transform.basis.inverse() * target_offset
	var local_vel = rocket.global_transform.basis.inverse() * rocket.linear_velocity
	var local_ang_vel = rocket.global_transform.basis.inverse() * rocket.angular_velocity
	var up_vec = rocket.global_transform.basis.y # Tells agent which way is up

	var obs: Array[float] = [
		local_target.x / 30.0,
		local_target.y / 30.0,
		local_target.z / 30.0,
		local_vel.x / 15.0,
		local_vel.y / 15.0,
		local_vel.z / 15.0,
		local_ang_vel.x / 5.0,
		local_ang_vel.z / 5.0,
		up_vec.x,
		up_vec.y,
		up_vec.z,
		rocket.gimbal_pivot.rotation.x / rocket.max_gimbal_angle,
		rocket.gimbal_pivot.rotation.z / rocket.max_gimbal_angle
	]
	return {"obs": obs}

func get_reward() -> float:
	return reward

func get_action_space() -> Dictionary:
	return {
		"throttle": {"size": 1, "action_type": "continuous"},
		"gimbal": {"size": 2, "action_type": "continuous"},
		"rcs": {"size": 2, "action_type": "continuous"}
	}

func set_action(action) -> void:
	throttle = clamp((action["throttle"] + 1.0) * 0.5, 0.0, 1.0)
	gimbal_x = clamp(action["gimbal"], -1.0, 1.0)
	gimbal_z = clamp(action["gimbal"], -1.0, 1.0)
	rcs_pitch = clamp(action["rcs"], -1.0, 1.0)
	rcs_roll = clamp(action["rcs"], -1.0, 1.0)
