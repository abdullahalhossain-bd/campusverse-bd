class_name GameplaySession
extends Node3D
## Coordinates a Task 06 WorldRoot with PlayerController, ThirdPersonCameraRig, and PlayerInputSource.
## Generic across any campus environment; contains no hardcoded real-campus coordinates.

var world_root: WorldRoot = null
var player: PlayerController = null
var camera_rig: ThirdPersonCameraRig = null
var input_source: PlayerInputSource = PlayerInputSource.new()


func initialize(
	p_world_root: WorldRoot,
	p_movement_config: PlayerMovementConfig = null,
	p_camera_config: ThirdPersonCameraConfig = null,
	p_preferred_spawn: Vector3 = Vector3.ZERO,
	p_has_preferred_spawn: bool = false
) -> ValidationResult:
	cleanup()
	if p_world_root == null or not p_world_root.is_ready():
		return ValidationResult.fail("GAMEPLAY_WORLD_NOT_READY", "world_root", "WorldRoot must be initialized and READY before starting gameplay.")

	world_root = p_world_root
	var move_cfg: PlayerMovementConfig = p_movement_config if p_movement_config != null else PlayerMovementConfig.new()
	var cam_cfg: ThirdPersonCameraConfig = p_camera_config if p_camera_config != null else ThirdPersonCameraConfig.new()
	var spawn_pos: Vector3 = resolve_safe_spawn(world_root.active_config, p_preferred_spawn, p_has_preferred_spawn, move_cfg.capsule_radius, move_cfg.capsule_height)

	player = PlayerController.new()
	player.name = "Player"
	add_child(player)
	var p_res: ValidationResult = player.initialize(move_cfg, spawn_pos)
	if not p_res.is_valid():
		cleanup()
		return p_res

	camera_rig = ThirdPersonCameraRig.new()
	camera_rig.name = "ThirdPersonCameraRig"
	add_child(camera_rig)
	var c_res: ValidationResult = camera_rig.initialize(player, cam_cfg)
	if not c_res.is_valid():
		cleanup()
		return c_res

	player.set_camera_yaw_deg(camera_rig.yaw_deg)
	return ValidationResult.ok()


func cleanup() -> void:
	input_source.cancel_all()
	if camera_rig != null:
		camera_rig.cleanup()
		if camera_rig.get_parent() == self:
			remove_child(camera_rig)
		camera_rig.free()
		camera_rig = null
	if player != null:
		player.cleanup()
		if player.get_parent() == self:
			remove_child(player)
		player.free()
		player = null
	world_root = null


func set_input_enabled(enabled: bool) -> void:
	input_source.set_input_enabled(enabled)
	if player != null:
		player.set_input_enabled(enabled)


func cancel_input() -> void:
	input_source.cancel_all()
	if player != null:
		player.cancel_input()


static func is_spawn_clear(
	world_config: WorldEnvironmentConfig,
	candidate: Vector3,
	capsule_radius: float = 0.38,
	capsule_height: float = 1.75
) -> bool:
	if world_config == null:
		return true
	var half_w: float = world_config.world_size.x * 0.5 - capsule_radius
	var half_d: float = world_config.world_size.y * 0.5 - capsule_radius
	if absf(candidate.x) > half_w or absf(candidate.z) > half_d:
		return false

	var min_y: float = candidate.y
	var max_y: float = candidate.y + capsule_height
	for item: WorldObjectPlacement in world_config.placements:
		if item == null or not item.has_collision:
			continue
		var ext_x: float = item.size.x * 0.5
		var ext_z: float = item.size.z * 0.5
		if absf(item.rotation_y_deg) > 0.1:
			var max_ext: float = maxf(ext_x, ext_z)
			ext_x = max_ext
			ext_z = max_ext
		var overlap_x: bool = absf(candidate.x - item.position.x) < (ext_x + capsule_radius)
		var overlap_z: bool = absf(candidate.z - item.position.z) < (ext_z + capsule_radius)
		var overlap_y: bool = max_y > item.position.y and min_y < (item.position.y + item.size.y)
		if overlap_x and overlap_z and overlap_y:
			return false
	return true


static func resolve_safe_spawn(
	world_config: WorldEnvironmentConfig,
	preferred_spawn: Vector3 = Vector3.ZERO,
	has_preferred_spawn: bool = false,
	capsule_radius: float = 0.38,
	capsule_height: float = 1.75
) -> Vector3:
	if has_preferred_spawn and is_spawn_clear(world_config, preferred_spawn, capsule_radius, capsule_height):
		return preferred_spawn

	# Generic origin-relative spiral search that works across any campus layout.
	var base: Vector3 = Vector3(preferred_spawn.x, 0.0, preferred_spawn.z) if has_preferred_spawn else Vector3.ZERO
	if is_spawn_clear(world_config, base, capsule_radius, capsule_height):
		return base

	for radius: float in [2.0, 4.0, 6.0, 10.0, 14.0, 20.0]:
		for step: int in range(8):
			var angle: float = (TAU / 8.0) * float(step)
			var candidate := Vector3(base.x + cos(angle) * radius, 0.0, base.z + sin(angle) * radius)
			if is_spawn_clear(world_config, candidate, capsule_radius, capsule_height):
				return candidate

	return Vector3(0.0, 2.0, 0.0)
