class_name Quest
extends RefCounted
## Domain entity managing campus quest lifecycle, objectives, prerequisites and RPG XP reward.

var id: String
var campus_id: CampusId
var title: LocalizedText
var state: DomainEnums.QuestState
var prerequisite_quest_ids: Array[String] = []
var objectives: Array[QuestObjective] = []
var rpg_xp_reward: int


func _init(
	p_id: String,
	p_campus_id: CampusId,
	p_title: LocalizedText,
	p_state: DomainEnums.QuestState = DomainEnums.QuestState.LOCKED,
	p_prerequisite_quest_ids: Array[String] = [],
	p_objectives: Array[QuestObjective] = [],
	p_rpg_xp_reward: int = 0
) -> void:
	id = p_id.strip_edges()
	campus_id = p_campus_id
	title = p_title
	state = p_state
	prerequisite_quest_ids = p_prerequisite_quest_ids.duplicate()
	objectives = p_objectives.duplicate()
	rpg_xp_reward = maxi(0, p_rpg_xp_reward)


func prerequisites_met(completed_quest_ids: Array[String]) -> bool:
	for prereq_id: String in prerequisite_quest_ids:
		if not completed_quest_ids.has(prereq_id):
			return false
	return true


func are_all_objectives_complete() -> bool:
	if objectives.is_empty():
		return false
	for obj: QuestObjective in objectives:
		if obj == null or not obj.is_completed():
			return false
	return true


func unlock(completed_quest_ids: Array[String]) -> ValidationResult:
	if state != DomainEnums.QuestState.LOCKED:
		return ValidationResult.fail("QUEST_INVALID_TRANSITION", "state", "Only LOCKED quests can be unlocked.")
	if not prerequisites_met(completed_quest_ids):
		return ValidationResult.fail("QUEST_PREREQUISITES_UNMET", "prerequisite_quest_ids", "Quest prerequisites are not yet completed.")
	state = DomainEnums.QuestState.AVAILABLE
	return ValidationResult.ok()


func start() -> ValidationResult:
	if state != DomainEnums.QuestState.AVAILABLE:
		return ValidationResult.fail("QUEST_INVALID_TRANSITION", "state", "Only AVAILABLE quests can be started.")
	state = DomainEnums.QuestState.ACTIVE
	return ValidationResult.ok()


func complete() -> ValidationResult:
	if state != DomainEnums.QuestState.ACTIVE:
		return ValidationResult.fail("QUEST_INVALID_TRANSITION", "state", "Only ACTIVE quests can be completed.")
	if not are_all_objectives_complete():
		return ValidationResult.fail("QUEST_OBJECTIVES_INCOMPLETE", "objectives", "All objectives must be completed first.")
	state = DomainEnums.QuestState.COMPLETED
	return ValidationResult.ok()


func fail() -> ValidationResult:
	if state != DomainEnums.QuestState.ACTIVE:
		return ValidationResult.fail("QUEST_INVALID_TRANSITION", "state", "Only ACTIVE quests can fail.")
	state = DomainEnums.QuestState.FAILED
	return ValidationResult.ok()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(id):
		result.add_error("QUEST_INVALID_ID", "id", "Invalid quest ID '%s'." % id)
	if campus_id == null:
		result.add_error("CAMPUS_ID_MISSING", "campus_id", "Campus ID is required for quest.")
	else:
		result.merge(campus_id.validate())
	if title == null:
		result.add_error("QUEST_TITLE_MISSING", "title", "Quest title is required.")
	else:
		result.merge(title.validate(), "title")
	if rpg_xp_reward < 0:
		result.add_error("QUEST_INVALID_XP", "rpg_xp_reward", "RPG XP reward cannot be negative.")
	for i: int in range(prerequisite_quest_ids.size()):
		var prereq: String = prerequisite_quest_ids[i]
		if not DomainId.is_valid_entity_id(prereq):
			result.add_error("QUEST_INVALID_PREREQ", "prerequisite_quest_ids[%d]" % i, "Invalid prerequisite quest ID '%s'." % prereq)
		if prereq == id:
			result.add_error("QUEST_SELF_PREREQ", "prerequisite_quest_ids[%d]" % i, "Quest cannot require itself.")
	if objectives.is_empty():
		result.add_error("QUEST_NO_OBJECTIVES", "objectives", "Quest must have at least one objective.")
	var seen_objs: Dictionary = {}
	for i: int in range(objectives.size()):
		var obj: QuestObjective = objectives[i]
		if obj == null:
			result.add_error("QUEST_NULL_OBJECTIVE", "objectives[%d]" % i, "Quest objective cannot be null.")
			continue
		result.merge(obj.validate(), "objectives[%d]" % i)
		if seen_objs.has(obj.objective_id):
			result.add_error("QUEST_DUPLICATE_OBJECTIVE", "objectives[%d].objective_id" % i, "Duplicate objective ID '%s'." % obj.objective_id)
		seen_objs[obj.objective_id] = true
	return result
