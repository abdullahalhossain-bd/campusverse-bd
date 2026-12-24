class_name ThirdPersonCameraRig
extends Node3D
## Reusable smooth third-person orbit camera with solid-world collision avoidance.
## Reuses a single PhysicsRayQueryParameters3D instance to avoid per-frame allocations.
## Supports both in-tree (world-space) and detached (shared-parent local-space) use.

enum Status {
	IDLE,
	READY,
	ERROR,
	DISPOSED,
}

signal status_changed(new_status: Status)

var status: Status = Status.IDLE
var active_config: ThirdPersonCameraConfig = null
var yaw_deg: float = 0.0
var pitch_deg: float = 15.0
var last_error: ValidationResult = ValidationResult.ok()

var _target: Node3D = null
var _camera: Camera3D = null
var _ray_params: PhysicsRayQueryParameters3D = null
var _pivot_pos: Vector3 = Vector3.ZERO
var _current_distance: float = 5.2


func initialize(target: Node3D, config: ThirdPersonCameraConfig = null) -> ValidationResult:
	cleanup()
	if target == null:
		last_error = ValidationResult.fail("CAM_TARGET_MISSING", "target", "Camera follow target is required.")
		_set_status(Status.ERROR)
		return last_error
	if target.is_inside_tree() != is_inside_tree():
		last_error = ValidationResult.fail(
			"CAM_TREE_CONTEXT_MISMATCH",
			"target",
			"Camera rig and follow target must both be inside the SceneTree or both be detached."
		)
		_set_status(Status.ERROR)
		return last_error

	var resolved: ThirdPersonCameraConfig = config if config != null else ThirdPersonCameraConfig.new()
	var check: ValidationResult = resolved.validate()
	if not check.is_valid():
		last_error = check
		_set_status(Status.ERROR)
		return last_error

	_target = target
	active_config = resolved
	_current_distance = resolved.follow_distance
	pitch_deg = clamp_pitch(pitch_deg)
	_pivot_pos = _get_target_position() + Vector3(0.0, resolved.camera_height, 0.0)

	_camera = Camera3D.new()
	_camera.name = "FollowCamera"
	_camera.fov = resolved.fov
	_camera.current = true
	add_child(_camera)

	_ray_params = PhysicsRayQueryParameters3D.new()
	_ray_params.collision_mask = resolved.collision_mask
	_ray_params.collide_with_areas = false
	_ray_params.collide_with_bodies = true
	if target is CollisionObject3D:
		_ray_params.exclude = [(target as CollisionObject3D).get_rid()]

	_apply_camera_transform(_current_distance)

	last_error = ValidationResult.ok()
	_set_status(Status.READY)
	return last_error


func cleanup() -> void:
	if _camera != null:
		if _camera.get_parent() == self:
			remove_child(_camera)
		_camera.free()
		_camera = null
	_target = null
	_ray_params = null
	active_config = null
	if status != Status.IDLE:
		_set_status(Status.DISPOSED)


func is_ready() -> bool:
	return status == Status.READY


func get_camera() -> Camera3D:
	return _camera


func apply_look_delta(delta: Vector2, device: InputIntent.DeviceKind = InputIntent.DeviceKind.TOUCH) -> void:
	if active_config == null or not delta.is_finite():
		return
	var sens: float = active_config.look_sensitivity_touch
	match device:
		InputIntent.DeviceKind.KEYBOARD_MOUSE:
			sens = active_config.look_sensitivity_mouse
		InputIntent.DeviceKind.GAMEPAD:
			sens = active_config.look_sensitivity_gamepad
	yaw_deg = wrapf(yaw_deg - delta.x * sens, -180.0, 180.0)
	pitch_deg = clamp_pitch(pitch_deg + delta.y * sens)


func clamp_pitch(raw_pitch_deg: float) -> float:
	if active_config == null:
		return clampf(raw_pitch_deg, -35.0, 60.0)
	return clampf(raw_pitch_deg, active_config.min_pitch_deg, active_config.max_pitch_deg)


func compute_desired_camera_position(
	pivot: Vector3,
	p_yaw_deg: float,
	p_pitch_deg: float,
	distance: float
) -> Vector3:
	var yaw_rad: float = deg_to_rad(p_yaw_deg)
	var pitch_rad: float = deg_to_rad(clamp_pitch(p_pitch_deg))
	var horiz: float = cos(pitch_rad) * distance
	var offset := Vector3(
		sin(yaw_rad) * horiz,
		sin(pitch_rad) * distance,
		cos(yaw_rad) * horiz
	)
	return pivot + offset


func resolve_collision_distance(hit_fraction: float, desired_dist: float) -> float:
	if active_config == null:
		return maxf(desired_dist, 0.5)
	var clamped_fraction: float = clampf(hit_fraction, 0.0, 1.0)
	var hit_dist: float = desired_dist * clamped_fraction - active_config.collision_margin
	return clampf(hit_dist, active_config.min_distance, desired_dist)


func step_follow(delta: float) -> void:
	if status != Status.READY or _target == null or active_config == null:
		return
	var safe_delta: float = maxf(delta, 0.0)
	var target_pivot: Vector3 = _get_target_position() + Vector3(0.0, active_config.camera_height, 0.0)
	var weight: float = 1.0 - exp(-active_config.follow_smoothing * safe_delta)
	_pivot_pos = _pivot_pos.lerp(target_pivot, clampf(weight, 0.0, 1.0))

	var desired_dist: float = active_config.follow_distance
	var safe_dist: float = _query_safe_distance(desired_dist)
	_current_distance = lerpf(_current_distance, safe_dist, clampf(weight, 0.0, 1.0))
	if safe_dist < _current_distance:
		# Pull in immediately on obstruction so camera never clips through walls.
		_current_distance = safe_dist

	_apply_camera_transform(_current_distance)


func _physics_process(delta: float) -> void:
	step_follow(delta)


func _get_target_position() -> Vector3:
	if _target == null:
		return Vector3.ZERO
	return _target.global_position if _target.is_inside_tree() else _target.position


func _query_safe_distance(desired_dist: float) -> float:
	if _ray_params == null or not is_inside_tree():
		return desired_dist
	var world_3d: World3D = get_world_3d()
	if world_3d == null or world_3d.direct_space_state == null:
		return desired_dist

	var desired_pos: Vector3 = compute_desired_camera_position(_pivot_pos, yaw_deg, pitch_deg, desired_dist)
	_ray_params.from = _pivot_pos
	_ray_params.to = desired_pos

	var hit: Dictionary = world_3d.direct_space_state.intersect_ray(_ray_params)
	if hit.is_empty():
		return desired_dist
	var hit_pos: Vector3 = hit.get("position", desired_pos)
	var total_len: float = _pivot_pos.distance_to(desired_pos)
	if total_len <= 0.001:
		return active_config.min_distance
	var fraction: float = _pivot_pos.distance_to(hit_pos) / total_len
	return resolve_collision_distance(fraction, desired_dist)


func _apply_camera_transform(distance: float) -> void:
	if _camera == null:
		return
	var cam_pos: Vector3 = compute_desired_camera_position(_pivot_pos, yaw_deg, pitch_deg, distance)
	if is_inside_tree():
		# World-space transforms are only valid after the rig enters the SceneTree.
		global_position = _pivot_pos
		_camera.global_position = cam_pos
		_camera.look_at(_pivot_pos, Vector3.UP)
	else:
		# Detached nodes use local transforms; global_position/look_at require tree membership.
		position = _pivot_pos
		_camera.position = cam_pos - _pivot_pos
		if _camera.position.length_squared() > 0.000001:
			_camera.basis = Basis.looking_at(-_camera.position, Vector3.UP)


func _set_status(new_status: Status) -> void:
	if status == new_status:
		return
	status = new_status
	status_changed.emit(status)
