class_name PlayerController
extends CharacterBody3D
## Reusable physics-based third-person player controller for CampusVerse BD.
## Consumes Task 05 InputIntent without accessing filesystem, UI, or campus-specific data.

enum Status {
	IDLE,
	READY,
	ERROR,
	DISPOSED,
}

signal status_changed(new_status: Status)

var status: Status = Status.IDLE
var active_config: PlayerMovementConfig = null
var animation_hook: PlayerAnimationHook = PlayerAnimationHook.new()
var last_error: ValidationResult = ValidationResult.ok()

var _input_enabled: bool = true
var _pending_move: Vector2 = Vector2.ZERO
var _pending_running: bool = false
var _camera_yaw_rad: float = 0.0

var _collision_shape: CollisionShape3D = null
var _visual_root: Node3D = null


func initialize(config: PlayerMovementConfig = null, spawn_position: Vector3 = Vector3.ZERO) -> ValidationResult:
	cleanup()
	var resolved: PlayerMovementConfig = config if config != null else PlayerMovementConfig.new()
	var check: ValidationResult = resolved.validate()
	if not check.is_valid():
		last_error = check
		_set_status(Status.ERROR)
		return last_error

	active_config = resolved
	floor_max_angle = deg_to_rad(resolved.floor_max_angle_deg)
	floor_stop_on_slope = true
	floor_block_on_wall = true
	up_direction = Vector3.UP

	_build_collision(resolved)
	_build_placeholder_visual(resolved)

	position = spawn_position
	velocity = Vector3.ZERO
	_pending_move = Vector2.ZERO
	_pending_running = false
	_input_enabled = true
	animation_hook.reset()

	last_error = ValidationResult.ok()
	_set_status(Status.READY)
	return last_error


func cleanup() -> void:
	if _collision_shape != null:
		if _collision_shape.get_parent() == self:
			remove_child(_collision_shape)
		_collision_shape.free()
		_collision_shape = null
	if _visual_root != null:
		if _visual_root.get_parent() == self:
			remove_child(_visual_root)
		_visual_root.free()
		_visual_root = null
	active_config = null
	velocity = Vector3.ZERO
	_pending_move = Vector2.ZERO
	_pending_running = false
	animation_hook.reset()
	if status != Status.IDLE:
		_set_status(Status.DISPOSED)


func is_ready() -> bool:
	return status == Status.READY


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	if not _input_enabled:
		cancel_input()


func is_input_enabled() -> bool:
	return _input_enabled


func cancel_input() -> void:
	_pending_move = Vector2.ZERO
	_pending_running = false


func set_camera_yaw_deg(yaw_deg: float) -> void:
	if is_finite(yaw_deg):
		_camera_yaw_rad = deg_to_rad(yaw_deg)


func apply_input_intent(intent: InputIntent, is_running: bool = false) -> void:
	if not _input_enabled or intent == null:
		cancel_input()
		return
	var norm: Vector2 = PlayerInputSource.normalize_move_vector(intent.move_vector)
	_pending_move = norm
	_pending_running = is_running and norm.length() > 0.01


func _physics_process(delta: float) -> void:
	if status != Status.READY or active_config == null:
		return
	var safe_delta: float = maxf(delta, 0.0)
	var on_floor: bool = is_on_floor()
	var effective_move: Vector2 = _pending_move if _input_enabled else Vector2.ZERO
	var effective_run: bool = _pending_running and _input_enabled

	velocity = compute_step_velocity(
		velocity,
		effective_move,
		effective_run,
		on_floor,
		safe_delta,
		_camera_yaw_rad
	)
	_update_facing(effective_move, safe_delta)
	move_and_slide()

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	animation_hook.update_state(horiz_speed, is_on_floor(), active_config.walk_speed, active_config.run_speed)


func compute_step_velocity(
	current_velocity: Vector3,
	input_move: Vector2,
	is_running: bool,
	on_floor: bool,
	delta: float,
	basis_yaw_rad: float = 0.0
) -> Vector3:
	if active_config == null:
		return current_velocity
	var safe_delta: float = maxf(delta, 0.0)
	var norm: Vector2 = PlayerInputSource.normalize_move_vector(input_move)

	# Transform 2D input into camera/world horizontal direction.
	var sin_y: float = sin(basis_yaw_rad)
	var cos_y: float = cos(basis_yaw_rad)
	var wish_dir := Vector3(
		norm.x * cos_y + norm.y * sin_y,
		0.0,
		-norm.x * sin_y + norm.y * cos_y
	)
	var input_mag: float = norm.length()
	var target_speed: float = active_config.run_speed if is_running else active_config.walk_speed
	var target_horiz: Vector3 = wish_dir.normalized() * (target_speed * input_mag) if input_mag > 0.001 else Vector3.ZERO

	var horiz := Vector3(current_velocity.x, 0.0, current_velocity.z)
	var rate: float = active_config.acceleration if input_mag > 0.001 else active_config.deceleration
	if not on_floor:
		rate = active_config.air_acceleration
	horiz = horiz.move_toward(target_horiz, rate * safe_delta)

	var next_y: float = current_velocity.y
	if on_floor and next_y < 0.0:
		next_y = -0.1 # Keep subtle downward contact for reliable slope/floor sticking.
	elif not on_floor:
		next_y = maxf(next_y - active_config.gravity * safe_delta, -active_config.max_fall_speed)

	return Vector3(horiz.x, next_y, horiz.z)


func _update_facing(input_move: Vector2, delta: float) -> void:
	if _visual_root == null or active_config == null:
		return
	var norm: Vector2 = PlayerInputSource.normalize_move_vector(input_move)
	if norm.length() < 0.05:
		return
	var sin_y: float = sin(_camera_yaw_rad)
	var cos_y: float = cos(_camera_yaw_rad)
	var dir_x: float = norm.x * cos_y + norm.y * sin_y
	var dir_z: float = -norm.x * sin_y + norm.y * cos_y
	var target_yaw: float = atan2(dir_x, dir_z)
	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, minf(active_config.turn_speed * delta, 1.0))


func _build_collision(cfg: PlayerMovementConfig) -> void:
	_collision_shape = CollisionShape3D.new()
	_collision_shape.name = "PlayerCollision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = cfg.capsule_radius
	capsule.height = cfg.capsule_height
	_collision_shape.shape = capsule
	_collision_shape.position = Vector3(0.0, cfg.capsule_height * 0.5, 0.0)
	add_child(_collision_shape)


func _build_placeholder_visual(cfg: PlayerMovementConfig) -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "PlaceholderVisual"

	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "BodyCapsule"
	var capsule := CapsuleMesh.new()
	capsule.radius = cfg.capsule_radius * 0.92
	capsule.height = cfg.capsule_height
	body_mesh.mesh = capsule
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.18, 0.48, 0.62, 1.0)
	body_mat.roughness = 0.85
	body_mesh.material_override = body_mat
	body_mesh.position = Vector3(0.0, cfg.capsule_height * 0.5, 0.0)
	_visual_root.add_child(body_mesh)

	var visor_mesh := MeshInstance3D.new()
	visor_mesh.name = "FacingIndicator"
	var box := BoxMesh.new()
	box.size = Vector3(cfg.capsule_radius * 1.1, 0.14, 0.16)
	visor_mesh.mesh = box
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.95, 0.95, 0.92, 1.0)
	visor_mat.roughness = 0.6
	visor_mesh.material_override = visor_mat
	visor_mesh.position = Vector3(0.0, cfg.capsule_height * 0.78, cfg.capsule_radius * 0.82)
	_visual_root.add_child(visor_mesh)

	add_child(_visual_root)


func _set_status(new_status: Status) -> void:
	if status == new_status:
		return
	status = new_status
	status_changed.emit(status)
