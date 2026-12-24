class_name PlayerMovementConfig
extends RefCounted
## Validated configuration parameters for third-person CharacterBody3D movement.

var walk_speed: float
var run_speed: float
var acceleration: float
var deceleration: float
var air_acceleration: float
var gravity: float
var max_fall_speed: float
var floor_max_angle_deg: float
var turn_speed: float
var capsule_radius: float
var capsule_height: float
var run_input_threshold: float


func _init(
	p_walk_speed: float = 4.2,
	p_run_speed: float = 7.4,
	p_acceleration: float = 24.0,
	p_deceleration: float = 28.0,
	p_air_acceleration: float = 8.0,
	p_gravity: float = 24.0,
	p_max_fall_speed: float = 36.0,
	p_floor_max_angle_deg: float = 45.0,
	p_turn_speed: float = 12.0,
	p_capsule_radius: float = 0.38,
	p_capsule_height: float = 1.75,
	p_run_input_threshold: float = 0.85
) -> void:
	walk_speed = p_walk_speed
	run_speed = p_run_speed
	acceleration = p_acceleration
	deceleration = p_deceleration
	air_acceleration = p_air_acceleration
	gravity = p_gravity
	max_fall_speed = p_max_fall_speed
	floor_max_angle_deg = p_floor_max_angle_deg
	turn_speed = p_turn_speed
	capsule_radius = p_capsule_radius
	capsule_height = p_capsule_height
	run_input_threshold = p_run_input_threshold


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not is_finite(walk_speed) or walk_speed <= 0.0:
		result.add_error("PLAYER_INVALID_WALK_SPEED", "walk_speed", "Walk speed must be finite and positive.")
	if not is_finite(run_speed) or run_speed < walk_speed:
		result.add_error("PLAYER_INVALID_RUN_SPEED", "run_speed", "Run speed must be finite and >= walk speed.")
	if not is_finite(acceleration) or acceleration <= 0.0:
		result.add_error("PLAYER_INVALID_ACCEL", "acceleration", "Acceleration must be finite and positive.")
	if not is_finite(deceleration) or deceleration <= 0.0:
		result.add_error("PLAYER_INVALID_DECEL", "deceleration", "Deceleration must be finite and positive.")
	if not is_finite(air_acceleration) or air_acceleration < 0.0:
		result.add_error("PLAYER_INVALID_AIR_ACCEL", "air_acceleration", "Air acceleration must be finite and non-negative.")
	if not is_finite(gravity) or gravity <= 0.0:
		result.add_error("PLAYER_INVALID_GRAVITY", "gravity", "Gravity must be finite and positive.")
	if not is_finite(max_fall_speed) or max_fall_speed <= 0.0:
		result.add_error("PLAYER_INVALID_FALL_SPEED", "max_fall_speed", "Max fall speed must be finite and positive.")
	if not is_finite(floor_max_angle_deg) or floor_max_angle_deg <= 0.0 or floor_max_angle_deg > 80.0:
		result.add_error("PLAYER_INVALID_SLOPE", "floor_max_angle_deg", "Slope angle must be in (0, 80] degrees.")
	if not is_finite(turn_speed) or turn_speed <= 0.0:
		result.add_error("PLAYER_INVALID_TURN_SPEED", "turn_speed", "Turn speed must be finite and positive.")
	if not is_finite(capsule_radius) or capsule_radius <= 0.0:
		result.add_error("PLAYER_INVALID_CAPSULE_RADIUS", "capsule_radius", "Capsule radius must be positive.")
	if not is_finite(capsule_height) or capsule_height < capsule_radius * 2.0:
		result.add_error("PLAYER_INVALID_CAPSULE_HEIGHT", "capsule_height", "Capsule height must be >= 2 * radius.")
	if not is_finite(run_input_threshold) or run_input_threshold <= 0.0 or run_input_threshold > 1.0:
		result.add_error("PLAYER_INVALID_RUN_THRESHOLD", "run_input_threshold", "Run input threshold must be in (0, 1].")
	return result
