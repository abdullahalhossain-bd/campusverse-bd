class_name TestGameplay
extends RefCounted
## Zero-dependency headless tests for Task 07 Player Controller & Third-Person Camera.


static func run_all(t: DomainTestAssert) -> void:
	_test_configs_validation(t)
	_test_player_initialization_and_reinit(t)
	_test_input_normalization_and_diagonal_speed(t)
	_test_acceleration_deceleration_and_gravity(t)
	_test_input_cancellation_and_disabled_state(t)
	_test_animation_hook_transitions(t)
	_test_camera_follow_pitch_and_collision(t)
	_test_camera_follow_inside_tree(t)
	_test_touch_controls_joystick_math(t)
	_test_world_spawn_integration_and_cleanup(t)


static func _test_configs_validation(t: DomainTestAssert) -> void:
	var move_cfg := PlayerMovementConfig.new()
	t.assert_true(move_cfg.validate().is_valid(), "Default PlayerMovementConfig valid")

	var bad_move := PlayerMovementConfig.new()
	bad_move.run_speed = 1.0
	bad_move.walk_speed = 4.0
	t.assert_true(bad_move.validate().has_code("PLAYER_INVALID_RUN_SPEED"), "run_speed < walk_speed rejected")

	var bad_capsule := PlayerMovementConfig.new()
	bad_capsule.capsule_radius = 0.6
	bad_capsule.capsule_height = 0.8
	t.assert_true(bad_capsule.validate().has_code("PLAYER_INVALID_CAPSULE_HEIGHT"), "Short capsule rejected")

	var cam_cfg := ThirdPersonCameraConfig.new()
	t.assert_true(cam_cfg.validate().is_valid(), "Default ThirdPersonCameraConfig valid")

	var bad_cam := ThirdPersonCameraConfig.new()
	bad_cam.min_pitch_deg = 40.0
	bad_cam.max_pitch_deg = 10.0
	t.assert_true(bad_cam.validate().has_code("CAM_INVALID_PITCH_LIMITS"), "Inverted pitch limits rejected")


static func _test_player_initialization_and_reinit(t: DomainTestAssert) -> void:
	var player := PlayerController.new()
	t.assert_eq(player.status, PlayerController.Status.IDLE, "Initial player status is IDLE")

	var res1: ValidationResult = player.initialize(PlayerMovementConfig.new(), Vector3(1.0, 0.0, 2.0))
	t.assert_true(res1.is_valid(), "First player initialization succeeds")
	t.assert_eq(player.status, PlayerController.Status.READY, "Player status READY after init")
	t.assert_eq(player.position, Vector3(1.0, 0.0, 2.0), "Player spawned at requested position")
	t.assert_eq(player.get_child_count(), 2, "Player has collision and placeholder visual children")

	# Repeated initialization must cleanly replace children without duplicates.
	var res2: ValidationResult = player.initialize(PlayerMovementConfig.new(), Vector3(4.0, 0.0, -3.0))
	t.assert_true(res2.is_valid(), "Second player initialization succeeds")
	t.assert_eq(player.get_child_count(), 2, "Repeated init does not leak duplicate child nodes")
	t.assert_eq(player.position, Vector3(4.0, 0.0, -3.0), "Player position updated on re-init")

	# Invalid config transitions to ERROR.
	var bad_cfg := PlayerMovementConfig.new()
	bad_cfg.walk_speed = -2.0
	t.assert_true(player.initialize(bad_cfg).has_code("PLAYER_INVALID_WALK_SPEED"), "Invalid config rejected")
	t.assert_eq(player.status, PlayerController.Status.ERROR, "Player status ERROR on invalid config")

	player.cleanup()
	t.assert_eq(player.status, PlayerController.Status.DISPOSED, "Player status DISPOSED after cleanup")
	t.assert_eq(player.get_child_count(), 0, "All player child nodes freed on cleanup")
	player.free()


static func _test_input_normalization_and_diagonal_speed(t: DomainTestAssert) -> void:
	var norm_diag: Vector2 = PlayerInputSource.normalize_move_vector(Vector2(1.0, 1.0))
	t.assert_true(absf(norm_diag.length() - 1.0) < 0.001, "Diagonal input normalized to length 1.0")

	var player := PlayerController.new()
	var cfg := PlayerMovementConfig.new()
	cfg.walk_speed = 4.0
	cfg.run_speed = 7.0
	cfg.acceleration = 100.0
	player.initialize(cfg)

	var v_straight: Vector3 = player.compute_step_velocity(Vector3.ZERO, Vector2(0.0, -1.0), false, true, 0.2, 0.0)
	var v_diag: Vector3 = player.compute_step_velocity(Vector3.ZERO, Vector2(1.0, -1.0), false, true, 0.2, 0.0)
	var speed_straight: float = Vector2(v_straight.x, v_straight.z).length()
	var speed_diag: float = Vector2(v_diag.x, v_diag.z).length()
	t.assert_true(absf(speed_straight - speed_diag) < 0.001, "No diagonal speed advantage")
	t.assert_true(absf(speed_diag - cfg.walk_speed) < 0.001, "Normalized diagonal speed equals walk_speed")

	var v_run: Vector3 = player.compute_step_velocity(Vector3.ZERO, Vector2(0.0, -1.0), true, true, 0.2, 0.0)
	t.assert_true(absf(Vector2(v_run.x, v_run.z).length() - cfg.run_speed) < 0.001, "Run speed applied cleanly")

	player.cleanup()
	player.free()


static func _test_acceleration_deceleration_and_gravity(t: DomainTestAssert) -> void:
	var player := PlayerController.new()
	var cfg := PlayerMovementConfig.new()
	cfg.walk_speed = 5.0
	cfg.acceleration = 10.0
	cfg.deceleration = 20.0
	cfg.gravity = 24.0
	cfg.max_fall_speed = 30.0
	player.initialize(cfg)

	# Accelerate for 0.1s -> horizontal speed should be 1.0 m/s.
	var v1: Vector3 = player.compute_step_velocity(Vector3.ZERO, Vector2(1.0, 0.0), false, true, 0.1, 0.0)
	t.assert_true(absf(v1.x - 1.0) < 0.001, "Acceleration increases horizontal velocity deterministically")

	# Decelerate for 0.1s from 3.0 m/s -> 1.0 m/s.
	var v2: Vector3 = player.compute_step_velocity(Vector3(3.0, 0.0, 0.0), Vector2.ZERO, false, true, 0.1, 0.0)
	t.assert_true(absf(v2.x - 1.0) < 0.001, "Deceleration slows horizontal velocity deterministically")

	# Gravity when airborne.
	var v_air: Vector3 = player.compute_step_velocity(Vector3.ZERO, Vector2.ZERO, false, false, 0.5, 0.0)
	t.assert_true(absf(v_air.y - (-12.0)) < 0.001, "Gravity applies when airborne")

	# Clamp to terminal fall speed.
	var v_term: Vector3 = player.compute_step_velocity(Vector3(0.0, -28.0, 0.0), Vector2.ZERO, false, false, 1.0, 0.0)
	t.assert_true(absf(v_term.y - (-30.0)) < 0.001, "Fall speed clamped to max_fall_speed")

	# Floor sticks softly instead of accumulating negative velocity.
	var v_floor: Vector3 = player.compute_step_velocity(Vector3(0.0, -5.0, 0.0), Vector2.ZERO, false, true, 0.016, 0.0)
	t.assert_true(absf(v_floor.y - (-0.1)) < 0.001, "Floor detection resets downward fall velocity")

	player.cleanup()
	player.free()


static func _test_input_cancellation_and_disabled_state(t: DomainTestAssert) -> void:
	var src := PlayerInputSource.new()
	src.set_touch_move(Vector2(0.0, -1.0))
	src.set_touch_running(true)
	src.add_touch_look_delta(Vector2(10.0, -4.0))

	var active: InputIntent = src.consume_intent()
	t.assert_true(active.move_vector.length() > 0.9, "Active touch intent carries movement")
	t.assert_true(src.is_touch_running(), "Running flag active while enabled")

	src.cancel_all()
	var cancelled: InputIntent = src.consume_intent()
	t.assert_eq(cancelled.move_vector, Vector2.ZERO, "Cancel clears move vector")
	t.assert_eq(cancelled.look_delta, Vector2.ZERO, "Cancel clears look delta")
	t.assert_false(src.is_touch_running(), "Cancel clears running state")

	src.set_touch_move(Vector2(1.0, 0.0))
	src.set_input_enabled(false)
	var disabled_intent: InputIntent = src.consume_intent()
	t.assert_eq(disabled_intent.move_vector, Vector2.ZERO, "Disabling input zeroes movement")
	t.assert_false(src.is_enabled(), "InputSource reports disabled")

	# Even new touch updates while disabled are ignored.
	src.set_touch_move(Vector2(0.0, 1.0))
	t.assert_eq(src.consume_intent().move_vector, Vector2.ZERO, "Disabled input ignores new movement")


static func _test_animation_hook_transitions(t: DomainTestAssert) -> void:
	var hook := PlayerAnimationHook.new()
	t.assert_eq(hook.current_state, PlayerAnimationHook.AnimState.IDLE, "Initial anim state IDLE")
	t.assert_eq(hook.update_state(2.5, true, 4.2, 7.4), PlayerAnimationHook.AnimState.WALK, "Walk speed triggers WALK")
	t.assert_eq(hook.update_state(7.0, true, 4.2, 7.4), PlayerAnimationHook.AnimState.RUN, "Run speed triggers RUN")
	t.assert_eq(hook.update_state(0.0, true, 4.2, 7.4), PlayerAnimationHook.AnimState.IDLE, "Zero speed returns to IDLE")


static func _test_camera_follow_pitch_and_collision(t: DomainTestAssert) -> void:
	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, 0.0)
	var rig := ThirdPersonCameraRig.new()
	var cfg := ThirdPersonCameraConfig.new()
	cfg.min_pitch_deg = -30.0
	cfg.max_pitch_deg = 55.0
	cfg.follow_distance = 6.0
	cfg.min_distance = 1.2
	cfg.collision_margin = 0.25

	t.assert_true(rig.initialize(target, cfg).is_valid(), "Camera rig initializes cleanly")
	t.assert_eq(rig.status, ThirdPersonCameraRig.Status.READY, "Camera rig status READY")

	# Pitch clamping
	rig.apply_look_delta(Vector2(0.0, 10000.0), InputIntent.DeviceKind.TOUCH)
	t.assert_true(absf(rig.pitch_deg - cfg.max_pitch_deg) < 0.001, "Pitch clamped at max_pitch_deg")
	rig.apply_look_delta(Vector2(0.0, -10000.0), InputIntent.DeviceKind.TOUCH)
	t.assert_true(absf(rig.pitch_deg - cfg.min_pitch_deg) < 0.001, "Pitch clamped at min_pitch_deg")

	# Collision distance avoidance
	var safe_hit: float = rig.resolve_collision_distance(0.5, 6.0)
	t.assert_true(absf(safe_hit - 2.75) < 0.001, "Camera pulls in before obstacle using margin")
	var min_hit: float = rig.resolve_collision_distance(0.05, 6.0)
	t.assert_true(absf(min_hit - cfg.min_distance) < 0.001, "Camera respects min_distance when close to wall")
	var clear_hit: float = rig.resolve_collision_distance(1.0, 6.0)
	t.assert_true(absf(clear_hit - (6.0 - 0.25)) < 0.001, "Hit at full distance pulls in by margin")

	# Detached rigs use local transforms and can still follow detached targets.
	target.position = Vector3(10.0, 0.0, 0.0)
	rig.step_follow(0.1)
	t.assert_true(rig.position.x > 0.0 and rig.position.x < 10.0, "Camera smoothly follows detached target")

	# Repeated initialization & cleanup
	t.assert_true(rig.initialize(target, cfg).is_valid(), "Camera rig re-initializes cleanly")
	t.assert_eq(rig.get_child_count(), 1, "No duplicate Camera3D after re-init")
	rig.cleanup()
	t.assert_eq(rig.status, ThirdPersonCameraRig.Status.DISPOSED, "Camera rig status DISPOSED after cleanup")
	t.assert_eq(rig.get_child_count(), 0, "Camera child freed on cleanup")
	rig.free()
	target.free()


static func _test_camera_follow_inside_tree(t: DomainTestAssert) -> void:
	var scene_tree := Engine.get_main_loop() as SceneTree
	t.assert_true(scene_tree != null, "Gameplay camera tests run under SceneTree")
	if scene_tree == null:
		return

	var target := Node3D.new()
	target.name = "CameraTestTarget"
	var rig := ThirdPersonCameraRig.new()
	rig.name = "CameraTestRig"
	scene_tree.root.add_child(target)
	scene_tree.root.add_child(rig)

	t.assert_true(rig.initialize(target, ThirdPersonCameraConfig.new()).is_valid(), "In-tree camera rig initializes")
	target.position.x = 10.0
	rig.step_follow(0.1)
	t.assert_true(rig.global_position.x > 0.0 and rig.global_position.x < 10.0, "In-tree camera smoothly follows target")

	rig.cleanup()
	scene_tree.root.remove_child(rig)
	scene_tree.root.remove_child(target)
	rig.free()
	target.free()


static func _test_touch_controls_joystick_math(t: DomainTestAssert) -> void:
	t.assert_eq(TouchControlsOverlay.compute_joystick_vector(Vector2(2.0, 2.0), 72.0, 0.12), Vector2.ZERO, "Small drag inside deadzone returns zero")
	var full: Vector2 = TouchControlsOverlay.compute_joystick_vector(Vector2(150.0, 150.0), 72.0, 0.12)
	t.assert_true(absf(full.length() - 1.0) < 0.001, "Oversized diagonal joystick drag clamped to unit length")


static func _test_world_spawn_integration_and_cleanup(t: DomainTestAssert) -> void:
	var cfg: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(CampusId.hatem_ali_college())
	# Inside building_north (center 0,0,-30, size 44x10x14) must be rejected.
	t.assert_false(GameplaySession.is_spawn_clear(cfg, Vector3(0.0, 0.0, -30.0)), "Spawn inside building rejected")
	# Inside wall_east (center 56,0,0) must be rejected.
	t.assert_false(GameplaySession.is_spawn_clear(cfg, Vector3(56.0, 0.0, 0.0)), "Spawn inside boundary wall rejected")
	# Open courtyard center must be allowed.
	t.assert_true(GameplaySession.is_spawn_clear(cfg, Vector3(0.0, 0.0, 0.0)), "Open courtyard spawn accepted")
	# Blocked preferred spawn resolves to a clear fallback position.
	var fallback: Vector3 = GameplaySession.resolve_safe_spawn(cfg, Vector3(0.0, 0.0, -30.0), true)
	t.assert_true(GameplaySession.is_spawn_clear(cfg, fallback), "Fallback spawn is guaranteed clear")

	# Full GameplaySession lifecycle against Task 06 WorldRoot
	var world := WorldRoot.new()
	var session := GameplaySession.new()
	t.assert_true(session.initialize(world).has_code("GAMEPLAY_WORLD_NOT_READY"), "Rejects uninitialized WorldRoot")

	t.assert_true(world.initialize(cfg).is_valid(), "Graybox WorldRoot initialized")
	t.assert_true(session.initialize(world).is_valid(), "GameplaySession initializes with ready WorldRoot")
	t.assert_true(session.player != null and session.player.is_ready(), "Player ready inside session")
	t.assert_true(session.camera_rig != null and session.camera_rig.is_ready(), "Camera rig ready inside session")

	# Safe teardown
	session.cleanup()
	t.assert_true(session.player == null and session.camera_rig == null, "Session clears player and camera references")
	world.cleanup()
	session.free()
	world.free()
