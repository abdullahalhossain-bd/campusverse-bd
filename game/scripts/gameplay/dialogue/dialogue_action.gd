class_name DialogueAction
extends RefCounted
## Controlled data-only action triggered by selecting a dialogue option or entering a node.
## Never executes arbitrary GDScript or downloaded code.

enum Kind {
	NONE,
	OFFER_QUEST,
	ACCEPT_QUEST,
	ADVANCE_OBJECTIVE,
	END_CONVERSATION,
}

var kind: Kind
var quest_id: String
var objective_id: String
var delta: int


func _init(
	p_kind: Kind = Kind.NONE,
	p_quest_id: String = "",
	p_objective_id: String = "",
	p_delta: int = 1
) -> void:
	kind = p_kind
	quest_id = p_quest_id.strip_edges()
	objective_id = p_objective_id.strip_edges()
	delta = maxi(1, p_delta)


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if kind in [Kind.OFFER_QUEST, Kind.ACCEPT_QUEST, Kind.ADVANCE_OBJECTIVE]:
		if not DomainId.is_valid_entity_id(quest_id):
			result.add_error("DLG_ACTION_INVALID_QUEST", "quest_id", "Invalid quest ID '%s'." % quest_id)
	if kind == Kind.ADVANCE_OBJECTIVE and not DomainId.is_valid_entity_id(objective_id):
		result.add_error("DLG_ACTION_INVALID_OBJECTIVE", "objective_id", "Invalid objective ID '%s'." % objective_id)
	return result
