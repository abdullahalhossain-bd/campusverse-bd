class_name ThirdPersonCameraConfig
extends RefCounted
## Validated configuration for the smooth collision-aware third-person camera rig.

var follow_distance: float
var min_distance: float
var camera_height: float
var follow_smoothing: float
var look_sensitivity_touch: float
var look_sensitivity_mouse: float
var look_sensitivity_gamepad: float
var min_pitch_deg: float
var max_pitch_deg: float
var collision_margin: float
var collision_mask: int
var fov: float


func _init(
	p_follow_distance: float = 5.2,
	p_min_distance: float = 1.2,
	p_camera_height: float = 1.55,
	p_follow_smoothing: float = 12.0,
	p_look_sensitivity_touch: float = 0.22,
	p_look_sensitivity_mouse: float = 0.16,
	p_look_sensitivity_gamepad: float = 120.0,
	p_min_pitch_deg: float = -35.0,
	p_max_pitch_deg: float = 60.0,
	p_collision_margin: float = 0.25,
	p_collision_mask: int = 1,
	p_fov: float = 65.0
) -> void:
	follow_distance = p_follow_distance
	min_distance = p_min_distance
	camera_height = p_camera_height
	follow_smoothing = p_follow_smoothing
	look_sensitivity_touch = p_look_sensitivity_touch
	look_sensitivity_mouse = p_look_sensitivity_mouse
	look_sensitivity_gamepad = p_look_sensitivity_gamepad
	min_pitch_deg = p_min_pitch_deg
	max_pitch_deg = p_max_pitch_deg
	collision_margin = p_collision_margin
	collision_mask = p_collision_mask
	fov = p_fov


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not is_finite(follow_distance) or follow_distance <= 0.0:
		result.add_error("CAM_INVALID_DISTANCE", "follow_distance", "Follow distance must be finite and positive.")
	if not is_finite(min_distance) or min_distance <= 0.0 or min_distance > follow_distance:
		result.add_error("CAM_INVALID_MIN_DISTANCE", "min_distance", "Min distance must be in (0, follow_distance].")
	if not is_finite(camera_height) or camera_height < 0.0:
		result.add_error("CAM_INVALID_HEIGHT", "camera_height", "Camera height must be finite and non-negative.")
	if not is_finite(follow_smoothing) or follow_smoothing <= 0.0:
		result.add_error("CAM_INVALID_SMOOTHING", "follow_smoothing", "Follow smoothing must be finite and positive.")
	if not is_finite(look_sensitivity_touch) or look_sensitivity_touch <= 0.0:
		result.add_error("CAM_INVALID_TOUCH_SENS", "look_sensitivity_touch", "Touch sensitivity must be positive.")
	if not is_finite(look_sensitivity_mouse) or look_sensitivity_mouse <= 0.0:
		result.add_error("CAM_INVALID_MOUSE_SENS", "look_sensitivity_mouse", "Mouse sensitivity must be positive.")
	if not is_finite(look_sensitivity_gamepad) or look_sensitivity_gamepad <= 0.0:
		result.add_error("CAM_INVALID_GAMEPAD_SENS", "look_sensitivity_gamepad", "Gamepad sensitivity must be positive.")
	if not is_finite(min_pitch_deg) or not is_finite(max_pitch_deg) or min_pitch_deg >= max_pitch_deg or min_pitch_deg < -89.0 or max_pitch_deg > 89.0:
		result.add_error("CAM_INVALID_PITCH_LIMITS", "pitch_limits", "Pitch limits must satisfy -89 <= min < max <= 89.")
	if not is_finite(collision_margin) or collision_margin < 0.0:
		result.add_error("CAM_INVALID_MARGIN", "collision_margin", "Collision margin must be non-negative.")
	if not is_finite(fov) or fov < 30.0 or fov > 120.0:
		result.add_error("CAM_INVALID_FOV", "fov", "FOV must be in [30, 120] degrees.")
	return result
