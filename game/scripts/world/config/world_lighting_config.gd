class_name WorldLightingConfig
extends RefCounted
## Lightweight lighting and atmosphere settings tuned for Android GL Compatibility.

var sun_color: Color
var sun_energy: float
var sun_pitch_deg: float
var sun_yaw_deg: float
var ambient_color: Color
var ambient_energy: float
var sky_top_color: Color
var sky_horizon_color: Color
var shadows_enabled: bool
var shadow_max_distance: float


func _init(
	p_sun_color: Color = Color(1.0, 0.96, 0.88, 1.0),
	p_sun_energy: float = 1.1,
	p_sun_pitch_deg: float = -48.0,
	p_sun_yaw_deg: float = 35.0,
	p_ambient_color: Color = Color(0.72, 0.80, 0.88, 1.0),
	p_ambient_energy: float = 0.55,
	p_sky_top_color: Color = Color(0.28, 0.52, 0.82, 1.0),
	p_sky_horizon_color: Color = Color(0.78, 0.86, 0.94, 1.0),
	p_shadows_enabled: bool = true,
	p_shadow_max_distance: float = 60.0
) -> void:
	sun_color = p_sun_color
	sun_energy = p_sun_energy
	sun_pitch_deg = p_sun_pitch_deg
	sun_yaw_deg = p_sun_yaw_deg
	ambient_color = p_ambient_color
	ambient_energy = p_ambient_energy
	sky_top_color = p_sky_top_color
	sky_horizon_color = p_sky_horizon_color
	shadows_enabled = p_shadows_enabled
	shadow_max_distance = p_shadow_max_distance


static func low_end_mobile_preset() -> WorldLightingConfig:
	## Conservative Android preset disabling real-time directional shadows for low-end GPUs.
	return WorldLightingConfig.new(
		Color(1.0, 0.96, 0.88, 1.0),
		1.0,
		-50.0,
		35.0,
		Color(0.78, 0.84, 0.90, 1.0),
		0.7,
		Color(0.32, 0.56, 0.84, 1.0),
		Color(0.82, 0.88, 0.94, 1.0),
		false,
		0.0
	)


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if sun_energy < 0.0 or sun_energy > 8.0:
		result.add_error("LIGHT_INVALID_SUN_ENERGY", "sun_energy", "sun_energy must be between 0.0 and 8.0.")
	if ambient_energy < 0.0 or ambient_energy > 4.0:
		result.add_error("LIGHT_INVALID_AMBIENT", "ambient_energy", "ambient_energy must be between 0.0 and 4.0.")
	if shadow_max_distance < 0.0 or shadow_max_distance > 250.0:
		result.add_error("LIGHT_INVALID_SHADOW_DIST", "shadow_max_distance", "shadow_max_distance must be between 0.0 and 250.0.")
	return result
