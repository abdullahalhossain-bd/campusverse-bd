class_name FileSystemQuestRepository
extends QuestRepository
## Persistent QuestRepository backed by LocalSaveStore.
## Preserves quest states and completed quest IDs across restarts with rollback on write failure.

var _store: LocalSaveStore


func _init(store: LocalSaveStore) -> void:
	_store = store


func find_by_id(campus_id: CampusId, quest_id: String) -> Quest:
	if _store == null or campus_id == null:
		return null
	var quests: Dictionary = _store.document.get("quests", {}) as Dictionary
	var key: String = "%s::%s" % [campus_id.value, quest_id]
	if not quests.has(key):
		return null
	return SaveSerializer.deserialize_quest(quests[key])


func get_completed_quest_ids(player_id: String, campus_id: CampusId) -> Array[String]:
	var out: Array[String] = []
	if _store == null or campus_id == null:
		return out
	var completed_map: Dictionary = _store.document.get("completed_quests", {}) as Dictionary
	var key: String = "%s::%s" % [player_id, campus_id.value]
	if completed_map.has(key) and typeof(completed_map[key]) == TYPE_ARRAY:
		for item: Variant in (completed_map[key] as Array):
			out.append(str(item))
	return out


func save(quest: Quest) -> ValidationResult:
	if _store == null:
		return ValidationResult.fail("STORAGE_NOT_READY", "store", "LocalSaveStore is required.")
	if quest == null or quest.campus_id == null:
		return ValidationResult.fail("QUEST_INVALID", "quest", "Cannot save null quest or missing campus_id.")
	var quests: Dictionary = _store.document.get("quests", {}) as Dictionary
	var key: String = "%s::%s" % [quest.campus_id.value, quest.id]
	var had_prev: bool = quests.has(key)
	var prev_entry: Variant = quests[key] if had_prev else null

	quests[key] = SaveSerializer.serialize_quest(quest)
	_store.document["quests"] = quests

	var persist_res: ValidationResult = _store.persist()
	if not persist_res.is_valid():
		if had_prev:
			quests[key] = prev_entry
		else:
			quests.erase(key)
		_store.document["quests"] = quests
	return persist_res


func mark_completed(player_id: String, campus_id: CampusId, quest_id: String) -> ValidationResult:
	if _store == null:
		return ValidationResult.fail("STORAGE_NOT_READY", "store", "LocalSaveStore is required.")
	if campus_id == null:
		return ValidationResult.fail("CAMPUS_ID_MISSING", "campus_id", "Campus ID is required.")
	var completed_map: Dictionary = _store.document.get("completed_quests", {}) as Dictionary
	var key: String = "%s::%s" % [player_id, campus_id.value]
	var list: Array = []
	if completed_map.has(key) and typeof(completed_map[key]) == TYPE_ARRAY:
		list = (completed_map[key] as Array).duplicate()
	if list.has(quest_id):
		return ValidationResult.ok()
	var prev_list: Array = list.duplicate()
	list.append(quest_id)
	completed_map[key] = list
	_store.document["completed_quests"] = completed_map

	var persist_res: ValidationResult = _store.persist()
	if not persist_res.is_valid():
		completed_map[key] = prev_list
		_store.document["completed_quests"] = completed_map
	return persist_res


func unmark_completed(player_id: String, campus_id: CampusId, quest_id: String) -> ValidationResult:
	if _store == null:
		return ValidationResult.fail("STORAGE_NOT_READY", "store", "LocalSaveStore is required.")
	if campus_id == null:
		return ValidationResult.fail("CAMPUS_ID_MISSING", "campus_id", "Campus ID is required.")
	var completed_map: Dictionary = _store.document.get("completed_quests", {}) as Dictionary
	var key: String = "%s::%s" % [player_id, campus_id.value]
	if not completed_map.has(key) or typeof(completed_map[key]) != TYPE_ARRAY:
		return ValidationResult.ok()
	var list: Array = (completed_map[key] as Array).duplicate()
	var prev_list: Array = list.duplicate()
	list.erase(quest_id)
	completed_map[key] = list
	_store.document["completed_quests"] = completed_map

	var persist_res: ValidationResult = _store.persist()
	if not persist_res.is_valid():
		completed_map[key] = prev_list
		_store.document["completed_quests"] = completed_map
	return persist_res
