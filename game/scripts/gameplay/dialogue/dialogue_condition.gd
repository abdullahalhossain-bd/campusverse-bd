class_name DialogueCondition
extends RefCounted
## Safe data-only dialogue condition (no arbitrary script or expression evaluation).

enum Kind {
	NONE,
	QUEST_STATE_EQUALS,
	QUEST_COMPLETED,
	OBJECTIVE_COMPLETED,
}

var kind: Kind
var quest_id: String
var objective_id: String
var expected_state: DomainEnums.QuestState


func _init(
	p_kind: Kind = Kind.NONE,
	p_quest_id: String = "",
	p_objective_id: String = "",
	p_expected_state: DomainEnums.QuestState = DomainEnums.QuestState.AVAILABLE
) -> void:
	kind = p_kind
	quest_id = p_quest_id.strip_edges()
	objective_id = p_objective_id.strip_edges()
	expected_state = p_expected_state


func evaluate(quests_by_id: Dictionary) -> bool:
	match kind:
		Kind.NONE:
			return true
		Kind.QUEST_STATE_EQUALS:
			var q: Quest = quests_by_id.get(quest_id, null)
			return q != null and q.state == expected_state
		Kind.QUEST_COMPLETED:
			var qc: Quest = quests_by_id.get(quest_id, null)
			return qc != null and qc.state == DomainEnums.QuestState.COMPLETED
		Kind.OBJECTIVE_COMPLETED:
			var qo: Quest = quests_by_id.get(quest_id, null)
			if qo == null:
				return false
			for obj: QuestObjective in qo.objectives:
				if obj != null and obj.objective_id == objective_id:
					return obj.is_completed()
			return false
	return false


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if kind != Kind.NONE and not DomainId.is_valid_entity_id(quest_id):
		result.add_error("DLG_COND_INVALID_QUEST", "quest_id", "Invalid quest ID '%s'." % quest_id)
	if kind == Kind.OBJECTIVE_COMPLETED and not DomainId.is_valid_entity_id(objective_id):
		result.add_error("DLG_COND_INVALID_OBJECTIVE", "objective_id", "Invalid objective ID '%s'." % objective_id)
	return result
