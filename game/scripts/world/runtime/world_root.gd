class_name WorldRoot
extends Node3D
## Reusable 3D world root managing modular campus environment lifecycle.
## No UI, presentation controller, persistence, player movement, camera-follow, or NPC logic.

enum Status {
	IDLE,
	INITIALIZING,
	READY,
	ERROR,
	DISPOSED,
}

signal status_changed(new_status: Status)

var status: Status = Status.IDLE
var active_config: WorldEnvironmentConfig = null
var last_error: ValidationResult = ValidationResult.ok()

var _ground_group: Node3D = null
var _buildings_group: Node3D = null
var _paths_group: Node3D = null
var _vegetation_group: Node3D = null
var _props_group: Node3D = null
var _lighting_group: Node3D = null
var _materials: WorldMaterialLibrary = null


func initialize(config: WorldEnvironmentConfig) -> ValidationResult:
	# Safe re-initialization: clean up any previously generated environment first.
	cleanup()
	_set_status(Status.INITIALIZING)

	if config == null:
		last_error = ValidationResult.fail("WORLD_CONFIG_MISSING", "config", "WorldEnvironmentConfig is required.")
		_set_status(Status.ERROR)
		return last_error

	var check: ValidationResult = config.validate()
	if not check.is_valid():
		last_error = check
		_set_status(Status.ERROR)
		return last_error

	active_config = config
	_materials = WorldMaterialLibrary.new()

	_ground_group = _make_group("Ground")
	_paths_group = _make_group("PathsAndCourtyard")
	_buildings_group = _make_group("BuildingsAndWalls")
	_vegetation_group = _make_group("Vegetation")
	_props_group = _make_group("Props")
	_lighting_group = _make_group("LightingAndSky")

	_build_lighting(config.lighting)
	_ground_group.add_child(WorldObjectFactory.create_ground_base(config.world_size, config.ground_thickness, _materials))

	for placement: WorldObjectPlacement in config.placements:
		var node: Node3D = WorldObjectFactory.build_placement_node(placement, _materials)
		_target_group_for(placement.kind).add_child(node)

	last_error = ValidationResult.ok()
	_set_status(Status.READY)
	return last_error


func cleanup() -> void:
	for group: Node3D in [_ground_group, _paths_group, _buildings_group, _vegetation_group, _props_group, _lighting_group]:
		if group != null:
			if group.get_parent() == self:
				remove_child(group)
			group.free()
	_ground_group = null
	_paths_group = null
	_buildings_group = null
	_vegetation_group = null
	_props_group = null
	_lighting_group = null
	_materials = null
	active_config = null
	if status != Status.IDLE:
		_set_status(Status.DISPOSED)


func get_generated_object_count() -> int:
	var count: int = 0
	for group: Node3D in [_buildings_group, _paths_group, _vegetation_group, _props_group]:
		if group != null:
			count += group.get_child_count()
	return count


func is_ready() -> bool:
	return status == Status.READY


func _build_lighting(cfg: WorldLightingConfig) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = cfg.sun_color
	sun.light_energy = cfg.sun_energy
	sun.rotation_degrees = Vector3(cfg.sun_pitch_deg, cfg.sun_yaw_deg, 0.0)
	sun.shadow_enabled = cfg.shadows_enabled
	if cfg.shadows_enabled:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = cfg.shadow_max_distance
	_lighting_group.add_child(sun)

	var world_env := WorldEnvironment.new()
	world_env.name = "CampusWorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = cfg.sky_top_color
	sky_mat.sky_horizon_color = cfg.sky_horizon_color
	sky_mat.ground_horizon_color = cfg.sky_horizon_color
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = cfg.ambient_color
	env.ambient_light_energy = cfg.ambient_energy
	world_env.environment = env
	_lighting_group.add_child(world_env)


func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	add_child(g)
	return g


func _target_group_for(kind: WorldObjectPlacement.Kind) -> Node3D:
	match kind:
		WorldObjectPlacement.Kind.ROAD, WorldObjectPlacement.Kind.COURTYARD:
			return _paths_group
		WorldObjectPlacement.Kind.BUILDING, WorldObjectPlacement.Kind.ENTRANCE_GATE, WorldObjectPlacement.Kind.BOUNDARY_WALL:
			return _buildings_group
		WorldObjectPlacement.Kind.GREEN_AREA, WorldObjectPlacement.Kind.TREE:
			return _vegetation_group
		_:
			return _props_group


func _set_status(new_status: Status) -> void:
	if status == new_status:
		return
	status = new_status
	status_changed.emit(status)
