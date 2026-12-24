class_name WorldEnvironmentConfig
extends RefCounted
## Validated configuration describing a reusable 3D campus environment.
## Reuses Domain CampusId (no duplicate campus identity system).

var environment_id: String
var campus_id: CampusId
var world_size: Vector2 # width (X) x depth (Z) in meters
var ground_thickness: float
var lighting: WorldLightingConfig
var placements: Array[WorldObjectPlacement] = []


func _init(
	p_environment_id: String,
	p_campus_id: CampusId,
	p_world_size: Vector2 = Vector2(120.0, 120.0),
	p_ground_thickness: float = 0.5,
	p_lighting: WorldLightingConfig = null,
	p_placements: Array[WorldObjectPlacement] = []
) -> void:
	environment_id = p_environment_id.strip_edges()
	campus_id = p_campus_id
	world_size = p_world_size
	ground_thickness = p_ground_thickness
	lighting = p_lighting if p_lighting != null else WorldLightingConfig.new()
	placements = p_placements.duplicate()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(environment_id):
		result.add_error("WORLD_ENV_INVALID_ID", "environment_id", "Invalid environment ID '%s'." % environment_id)
	if campus_id == null:
		result.add_error("CAMPUS_ID_MISSING", "campus_id", "Campus ID is required for world environment.")
	else:
		result.merge(campus_id.validate())
	if world_size.x <= 0.0 or world_size.y <= 0.0:
		result.add_error("WORLD_ENV_INVALID_SIZE", "world_size", "World width and depth must be positive.")
	if ground_thickness <= 0.0:
		result.add_error("WORLD_ENV_INVALID_GROUND", "ground_thickness", "Ground thickness must be positive.")
	if lighting == null:
		result.add_error("WORLD_ENV_MISSING_LIGHTING", "lighting", "Lighting config is required.")
	else:
		result.merge(lighting.validate(), "lighting")

	var seen_ids: Dictionary = {}
	for i: int in range(placements.size()):
		var item: WorldObjectPlacement = placements[i]
		if item == null:
			result.add_error("WORLD_OBJECT_NULL", "placements[%d]" % i, "Placement entry cannot be null.")
			continue
		result.merge(item.validate(), "placements[%d]" % i)
		if seen_ids.has(item.object_id):
			result.add_error("WORLD_OBJECT_DUPLICATE_ID", "placements[%d].object_id" % i, "Duplicate object ID '%s'." % item.object_id)
		seen_ids[item.object_id] = true
	return result


func get_placements_of_kind(kind: WorldObjectPlacement.Kind) -> Array[WorldObjectPlacement]:
	var out: Array[WorldObjectPlacement] = []
	for item: WorldObjectPlacement in placements:
		if item != null and item.kind == kind:
			out.append(item)
	return out
