class_name FakeQuestRepository
extends QuestRepository
## In-memory fake QuestRepository supporting completed-set tracking, rollback and failure injection.

var quests: Dictionary = {}
var completed: Dictionary = {}
var fail_next_save: bool = false
var fail_next_mark: bool = false


func register(quest: Quest) -> void:
	quests["%s::%s" % [quest.campus_id.value, quest.id]] = quest


func find_by_id(campus_id: CampusId, quest_id: String) -> Quest:
	if campus_id == null:
		return null
	var key: String = "%s::%s" % [campus_id.value, quest_id]
	if not quests.has(key):
		return null
	return quests[key] as Quest


func get_completed_quest_ids(player_id: String, campus_id: CampusId) -> Array[String]:
	var out: Array[String] = []
	if campus_id == null:
		return out
	var key: String = "%s::%s" % [player_id, campus_id.value]
	if completed.has(key):
		var arr: Array = completed[key] as Array
		for item: Variant in arr:
			out.append(str(item))
	return out


func save(quest: Quest) -> ValidationResult:
	if fail_next_save:
		fail_next_save = false
		return ValidationResult.fail("STORAGE_WRITE_FAILED", "quest", "Simulated quest save failure.")
	quests["%s::%s" % [quest.campus_id.value, quest.id]] = quest
	return ValidationResult.ok()


func mark_completed(player_id: String, campus_id: CampusId, quest_id: String) -> ValidationResult:
	if fail_next_mark:
		fail_next_mark = false
		return ValidationResult.fail("STORAGE_WRITE_FAILED", "completed", "Simulated completion mark failure.")
	var key: String = "%s::%s" % [player_id, campus_id.value]
	if not completed.has(key):
		completed[key] = []
	var arr: Array = completed[key] as Array
	if not arr.has(quest_id):
		arr.append(quest_id)
	return ValidationResult.ok()


func unmark_completed(player_id: String, campus_id: CampusId, quest_id: String) -> ValidationResult:
	var key: String = "%s::%s" % [player_id, campus_id.value]
	if completed.has(key):
		var arr: Array = completed[key] as Array
		arr.erase(quest_id)
	return ValidationResult.ok()
