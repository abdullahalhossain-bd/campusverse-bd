class_name DialogueOption
extends RefCounted
## Value object representing a selectable branch in a dialogue node.

const MAX_LABEL_LENGTH: int = 160

var option_id: String
var label: LocalizedText
var next_node_id: String
var required_item_id: String
var required_min_affinity: int
var affinity_delta: int


func _init(
	p_option_id: String,
	p_label: LocalizedText,
	p_next_node_id: String = "",
	p_required_item_id: String = "",
	p_required_min_affinity: int = 0,
	p_affinity_delta: int = 0
) -> void:
	option_id = p_option_id.strip_edges()
	label = p_label
	next_node_id = p_next_node_id.strip_edges()
	required_item_id = p_required_item_id.strip_edges()
	required_min_affinity = p_required_min_affinity
	affinity_delta = p_affinity_delta


func is_available_for(inventory: Inventory, relationship: Relationship) -> bool:
	if not required_item_id.is_empty():
		if inventory == null or not inventory.has_item(required_item_id):
			return false
	if required_min_affinity > 0:
		if relationship == null or relationship.affinity < required_min_affinity:
			return false
	return true


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(option_id):
		result.add_error("DIALOGUE_INVALID_OPTION_ID", "option_id", "Invalid option ID '%s'." % option_id)
	if label == null:
		result.add_error("DIALOGUE_OPTION_LABEL_MISSING", "label", "Dialogue option label is required.")
	else:
		result.merge(label.validate(MAX_LABEL_LENGTH), "label")
	if not next_node_id.is_empty() and not DomainId.is_valid_entity_id(next_node_id):
		result.add_error("DIALOGUE_INVALID_NEXT_NODE", "next_node_id", "Invalid next node ID '%s'." % next_node_id)
	if not required_item_id.is_empty() and not DomainId.is_valid_entity_id(required_item_id):
		result.add_error("DIALOGUE_INVALID_REQUIRED_ITEM", "required_item_id", "Invalid required item ID '%s'." % required_item_id)
	if required_min_affinity < Relationship.MIN_AFFINITY or required_min_affinity > Relationship.MAX_AFFINITY:
		result.add_error("DIALOGUE_INVALID_MIN_AFFINITY", "required_min_affinity", "Minimum affinity must be 0..100.")
	return result
