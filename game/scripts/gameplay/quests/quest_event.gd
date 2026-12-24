class_name QuestEvent
extends RefCounted
## Typed gameplay event used to advance quest objectives deterministically.

enum Type {
	NPC_INTERACTED,
	DIALOGUE_NODE_COMPLETED,
	LOCATION_REACHED,
	OBJECTIVE_CONDITION_MET,
}

var event_id: String
var event_type: Type
var target_id: String
var delta: int


func _init(
	p_event_id: String,
	p_event_type: Type,
	p_target_id: String,
	p_delta: int = 1
) -> void:
	event_id = p_event_id.strip_edges()
	event_type = p_event_type
	target_id = p_target_id.strip_edges()
	delta = maxi(1, p_delta)


func is_valid() -> bool:
	return not event_id.is_empty() and not target_id.is_empty() and delta > 0
