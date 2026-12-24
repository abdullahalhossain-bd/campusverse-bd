class_name WorldObjectPlacement
extends RefCounted
## Pure placement metadata separating transforms and sizing from reusable 3D primitive builders.

enum Kind {
	GROUND_PATCH,
	ROAD,
	COURTYARD,
	GREEN_AREA,
	BUILDING,
	ENTRANCE_GATE,
	BOUNDARY_WALL,
	TREE,
	BENCH,
}

var object_id: String
var kind: Kind
var position: Vector3
var size: Vector3
var rotation_y_deg: float
var has_collision: bool
var label_hint: String


func _init(
	p_object_id: String,
	p_kind: Kind,
	p_position: Vector3,
	p_size: Vector3,
	p_rotation_y_deg: float = 0.0,
	p_has_collision: bool = true,
	p_label_hint: String = ""
) -> void:
	object_id = p_object_id.strip_edges()
	kind = p_kind
	position = p_position
	size = p_size
	rotation_y_deg = p_rotation_y_deg
	has_collision = p_has_collision
	label_hint = p_label_hint.strip_edges()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(object_id):
		result.add_error("WORLD_OBJECT_INVALID_ID", "object_id", "Invalid world object ID '%s'." % object_id)
	if size.x <= 0.0 or size.y <= 0.0 or size.z <= 0.0:
		result.add_error("WORLD_OBJECT_INVALID_SIZE", "size", "Object '%s' size components must be positive." % object_id)
	return result
