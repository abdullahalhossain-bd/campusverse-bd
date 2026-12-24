class_name NpcCharacter
extends CharacterBody3D
## Reusable NPC actor backed by CharacterBody3D and optional NavigationAgent3D.
## Separate from PlayerController; shares only low-level Godot physics and mesh pooling.

enum Status {
	IDLE,
	READY,
	ERROR,
	DISPOSED,
}

enum AnimState {
	IDLE,
	WALK,
}

signal status_changed(new_status: Status)
signal anim_state_changed(new_state: AnimState)

var status: Status = Status.IDLE
var active_config: NpcRuntimeConfig = null
var fsm: NpcBehaviorFsm = null
var nav_adapter: NpcNavigationAdapter = null
var anim_state: AnimState = AnimState.IDLE
var last_error: ValidationResult = ValidationResult.ok()

var _collision_shape: CollisionShape3D = null
var _visual_root: Node3D = null
var _nav_agent: NavigationAgent3D = null
var _schedule_entries: Array[NpcScheduleEntry] = []


func initialize(
	config: NpcRuntimeConfig,
	spawn_position: Vector3,
	p_schedule_entries: Array[NpcScheduleEntry] = [],
	shared_mesh: CapsuleMesh = null,
	shared_material: StandardMaterial3D = null,
	enable_nav_agent: bool = true,
	fsm_seed: int = 1337
) -> ValidationResult:
	cleanup()
	if config == null:
		last_error = ValidationResult.fail("NPC_CONFIG_MISSING", "config", "NpcRuntimeConfig is required.")
		_set_status(Status.ERROR)
		return last_error

	var check: ValidationResult = config.validate()
	if not check.is_valid():
		last_error = check
		_set_status(Status.ERROR)
		return last_error

	active_config = config
	_schedule_entries = p_schedule_entries.duplicate()
	fsm = NpcBehaviorFsm.new(config.decision_interval_sec, fsm_seed)
	nav_adapter = NpcNavigationAdapter.new()
	position = spawn_position
	velocity = Vector3.ZERO
	floor_max_angle = deg_to_rad(45.0)
	up_direction = Vector3.UP

	_build_collision(config)
	_build_visual(config, shared_mesh, shared_material)
	if enable_nav_agent:
		_build_nav_agent(config)

	_set_anim_state(AnimState.IDLE)
	last_error = ValidationResult.ok()
	_set_status(Status.READY)
	return last_error


func cleanup() -> void:
	for node: Node in [_collision_shape, _visual_root, _nav_agent]:
		if node != null:
			if node.get_parent() == self:
				remove_child(node)
			node.free()
	_collision_shape = null
	_visual_root = null
	_nav_agent = null
	active_config = null
	fsm = null
	nav_adapter = null
	_schedule_entries.clear()
	velocity = Vector3.ZERO
	_set_anim_state(AnimState.IDLE)
	if status != Status.IDLE:
		_set_status(Status.DISPOSED)


func get_npc_id() -> String:
	return active_config.get_npc_id() if active_config != null else ""


func is_interactable() -> bool:
	return status == Status.READY and active_config != null and active_config.interactable


func get_interaction_distance() -> float:
	return active_config.interaction_distance if active_config != null else 0.0


func request_go_to(destination: Vector3, world_config: WorldEnvironmentConfig = null) -> bool:
	if status != Status.READY or fsm == null or nav_adapter == null or active_config == null:
		return false
	if not nav_adapter.is_destination_valid(destination, world_config, active_config.capsule_radius, active_config.capsule_height):
		return false
	nav_adapter.reset_tracking()
	if _nav_agent != null:
		_nav_agent.target_position = destination
	return fsm.transition_to(NpcBehaviorFsm.State.GO_TO_LOCATION, destination)


func step_ai(delta: float, clock: WorldClock = null, world_config: WorldEnvironmentConfig = null) -> void:
	if status != Status.READY or active_config == null or fsm == null or nav_adapter == null:
		return

	if fsm.current_state == NpcBehaviorFsm.State.RETURN_TO_IDLE:
		fsm.complete_return_to_idle()
		velocity = Vector3.ZERO
		_set_anim_state(AnimState.IDLE)
		return

	# Throttled decision-making (schedule check -> wander).
	if fsm.tick_decision_timer(delta):
		if clock != null and not _schedule_entries.is_empty():
			var active_entry: NpcScheduleEntry = NpcScheduleEvaluator.select_active_entry(_schedule_entries, get_npc_id(), clock)
			if active_entry != null and active_config.zone_positions.has(active_entry.zone_id):
				var zone_pos: Vector3 = active_config.zone_positions[active_entry.zone_id]
				if position.distance_to(zone_pos) > nav_adapter.stopping_distance and nav_adapter.is_destination_valid(zone_pos, world_config, active_config.capsule_radius, active_config.capsule_height):
					if nav_adapter.can_repath(delta):
						if _nav_agent != null:
							_nav_agent.target_position = zone_pos
						fsm.transition_to(NpcBehaviorFsm.State.SCHEDULED_MOVE, zone_pos)

		if fsm.current_state == NpcBehaviorFsm.State.IDLE and active_config.wander_radius > 0.1:
			var candidate: Vector3 = fsm.pick_wander_destination(active_config.spawn_position, active_config.wander_radius)
			if nav_adapter.is_destination_valid(candidate, world_config, active_config.capsule_radius, active_config.capsule_height):
				nav_adapter.reset_tracking()
				if _nav_agent != null:
					_nav_agent.target_position = candidate
				fsm.transition_to(NpcBehaviorFsm.State.WANDER, candidate)

	# Movement execution for active movement states.
	if fsm.current_state == NpcBehaviorFsm.State.WANDER or fsm.current_state == NpcBehaviorFsm.State.SCHEDULED_MOVE or fsm.current_state == NpcBehaviorFsm.State.GO_TO_LOCATION:
		var dist: float = Vector2(position.x - fsm.target_position.x, position.z - fsm.target_position.z).length()
		if dist <= nav_adapter.stopping_distance or nav_adapter.check_stuck(position, delta):
			fsm.transition_to(NpcBehaviorFsm.State.RETURN_TO_IDLE)
			velocity = Vector3.ZERO
			_set_anim_state(AnimState.IDLE)
			return

		var move_target: Vector3 = fsm.target_position
		if _nav_agent != null and is_inside_tree() and not _nav_agent.is_navigation_finished():
			move_target = _nav_agent.get_next_path_position()

		var to_target := Vector3(move_target.x - position.x, 0.0, move_target.z - position.z)
		if to_target.length_squared() > 0.0001:
			var dir: Vector3 = to_target.normalized()
			velocity = dir * active_config.walk_speed
			_set_anim_state(AnimState.WALK)
			if _visual_root != null:
				_visual_root.rotation.y = atan2(dir.x, dir.z)
			if is_inside_tree():
				move_and_slide()
			else:
				position += velocity * maxf(delta, 0.0)
	else:
		velocity = Vector3.ZERO
		_set_anim_state(AnimState.IDLE)


func _build_collision(cfg: NpcRuntimeConfig) -> void:
	_collision_shape = CollisionShape3D.new()
	_collision_shape.name = "NpcCollision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = cfg.capsule_radius
	capsule.height = cfg.capsule_height
	_collision_shape.shape = capsule
	_collision_shape.position = Vector3(0.0, cfg.capsule_height * 0.5, 0.0)
	add_child(_collision_shape)


func _build_visual(
	cfg: NpcRuntimeConfig,
	shared_mesh: CapsuleMesh,
	shared_material: StandardMaterial3D
) -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "PlaceholderVisual"
	var body := MeshInstance3D.new()
	body.name = "BodyCapsule"
	if shared_mesh != null:
		body.mesh = shared_mesh
	else:
		var capsule := CapsuleMesh.new()
		capsule.radius = cfg.capsule_radius * 0.9
		capsule.height = cfg.capsule_height
		body.mesh = capsule

	if shared_material != null:
		body.material_override = shared_material
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = cfg.tint_color
		mat.roughness = 0.85
		body.material_override = mat

	body.position = Vector3(0.0, cfg.capsule_height * 0.5, 0.0)
	_visual_root.add_child(body)
	add_child(_visual_root)


func _build_nav_agent(cfg: NpcRuntimeConfig) -> void:
	_nav_agent = NavigationAgent3D.new()
	_nav_agent.name = "NavAgent"
	_nav_agent.radius = cfg.capsule_radius
	_nav_agent.height = cfg.capsule_height
	_nav_agent.path_desired_distance = 0.6
	_nav_agent.target_desired_distance = 0.75
	add_child(_nav_agent)


func _set_anim_state(next_state: AnimState) -> void:
	if anim_state == next_state:
		return
	anim_state = next_state
	anim_state_changed.emit(anim_state)


func _set_status(new_status: Status) -> void:
	if status == new_status:
		return
	status = new_status
	status_changed.emit(status)
