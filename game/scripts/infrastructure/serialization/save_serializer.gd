class_name SaveSerializer
extends RefCounted
## Explicit JSON-safe Dictionary serialization/deserialization for Domain Layer models.
## Keeps academic GPA strictly separate from RPG XP.


static func serialize_localized_text(text: LocalizedText) -> Dictionary:
	if text == null:
		return {"en": "", "bn": ""}
	return {"en": text.en, "bn": text.bn}


static func deserialize_localized_text(raw: Variant) -> LocalizedText:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = raw as Dictionary
	return LocalizedText.new(str(d.get("en", "")), str(d.get("bn", "")))


static func serialize_avatar(avatar: AvatarConfig) -> Dictionary:
	var a: AvatarConfig = avatar if avatar != null else AvatarConfig.new()
	var accs: Array[String] = a.accessory_ids.duplicate()
	return {
		"preset_id": a.preset_id,
		"hair_style_id": a.hair_style_id,
		"outfit_id": a.outfit_id,
		"skin_tone_id": a.skin_tone_id,
		"accessory_ids": accs,
	}


static func deserialize_avatar(raw: Variant) -> AvatarConfig:
	if typeof(raw) != TYPE_DICTIONARY:
		return AvatarConfig.new()
	var d: Dictionary = raw as Dictionary
	var accs: Array[String] = []
	if typeof(d.get("accessory_ids", null)) == TYPE_ARRAY:
		for item: Variant in (d["accessory_ids"] as Array):
			accs.append(str(item))
	return AvatarConfig.new(
		str(d.get("preset_id", "default")),
		str(d.get("hair_style_id", "hair_default")),
		str(d.get("outfit_id", "outfit_casual")),
		str(d.get("skin_tone_id", "tone_default")),
		accs
	)


static func serialize_inventory(inventory: Inventory) -> Dictionary:
	var out: Dictionary = {}
	if inventory == null:
		return out
	for entry: InventoryItemEntry in inventory.list_entries():
		out[entry.item_id] = entry.quantity
	return out


static func deserialize_inventory(raw: Variant) -> Inventory:
	var inv := Inventory.new()
	if typeof(raw) != TYPE_DICTIONARY:
		return inv
	var d: Dictionary = raw as Dictionary
	for key: Variant in d.keys():
		inv.add_item(str(key), int(d[key]))
	return inv


static func serialize_player(player: Player) -> Dictionary:
	return {
		"id": player.id,
		"display_name": player.display_name,
		"active_campus_id": player.active_campus_id.value if player.active_campus_id != null else "",
		"current_zone_id": player.current_zone_id,
		"avatar": serialize_avatar(player.avatar),
		"inventory": serialize_inventory(player.inventory),
		"rpg_xp": player.rpg_xp,
		"energy": player.energy,
	}


static func deserialize_player(raw: Variant) -> Player:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = raw as Dictionary
	if not d.has("id") or not d.has("active_campus_id"):
		return null
	var cid := CampusId.new(str(d.get("active_campus_id", "")))
	return Player.new(
		str(d.get("id", "")),
		str(d.get("display_name", "")),
		cid,
		str(d.get("current_zone_id", "")),
		deserialize_avatar(d.get("avatar", {})),
		deserialize_inventory(d.get("inventory", {})),
		int(d.get("rpg_xp", 0)),
		int(d.get("energy", Player.MAX_ENERGY))
	)


static func serialize_quest(quest: Quest) -> Dictionary:
	var objs: Array = []
	for obj: QuestObjective in quest.objectives:
		objs.append({
			"objective_id": obj.objective_id,
			"description": serialize_localized_text(obj.description),
			"target_count": obj.target_count,
			"current_count": obj.current_count,
		})
	return {
		"id": quest.id,
		"campus_id": quest.campus_id.value if quest.campus_id != null else "",
		"title": serialize_localized_text(quest.title),
		"state": int(quest.state),
		"prerequisite_quest_ids": quest.prerequisite_quest_ids.duplicate(),
		"objectives": objs,
		"rpg_xp_reward": quest.rpg_xp_reward,
	}


static func deserialize_quest(raw: Variant) -> Quest:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = raw as Dictionary
	if not d.has("id") or not d.has("campus_id"):
		return null
	var prereqs: Array[String] = []
	if typeof(d.get("prerequisite_quest_ids", null)) == TYPE_ARRAY:
		for item: Variant in (d["prerequisite_quest_ids"] as Array):
			prereqs.append(str(item))
	var objs: Array[QuestObjective] = []
	if typeof(d.get("objectives", null)) == TYPE_ARRAY:
		for raw_obj: Variant in (d["objectives"] as Array):
			if typeof(raw_obj) != TYPE_DICTIONARY:
				continue
			var od: Dictionary = raw_obj as Dictionary
			objs.append(QuestObjective.new(
				str(od.get("objective_id", "")),
				deserialize_localized_text(od.get("description", {})),
				int(od.get("target_count", 1)),
				int(od.get("current_count", 0))
			))
	return Quest.new(
		str(d.get("id", "")),
		CampusId.new(str(d.get("campus_id", ""))),
		deserialize_localized_text(d.get("title", {})),
		int(d.get("state", DomainEnums.QuestState.LOCKED)) as DomainEnums.QuestState,
		prereqs,
		objs,
		int(d.get("rpg_xp_reward", 0))
	)


static func serialize_relationship(rel: Relationship) -> Dictionary:
	return {
		"npc_id": rel.npc_id,
		"affinity": rel.affinity,
	}


static func deserialize_relationship(raw: Variant) -> Relationship:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = raw as Dictionary
	if not d.has("npc_id"):
		return null
	return Relationship.new(str(d.get("npc_id", "")), int(d.get("affinity", 0)))


static func serialize_attendance(rec: AttendanceRecord) -> Dictionary:
	return {
		"subject_id": rec.subject_id,
		"total_classes": rec.total_classes,
		"attended_classes": rec.attended_classes,
	}


static func deserialize_attendance(raw: Variant) -> AttendanceRecord:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = raw as Dictionary
	if not d.has("subject_id"):
		return null
	return AttendanceRecord.new(
		str(d.get("subject_id", "")),
		int(d.get("total_classes", 0)),
		int(d.get("attended_classes", 0))
	)


static func serialize_exam_result(exam: ExamResult) -> Dictionary:
	return {
		"exam_id": exam.exam_id,
		"subject_id": exam.subject_id,
		"marks_obtained": exam.marks_obtained,
		"max_marks": exam.max_marks,
		"grade_points": exam.grade_points,
	}


static func deserialize_exam_result(raw: Variant) -> ExamResult:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = raw as Dictionary
	if not d.has("exam_id") or not d.has("subject_id"):
		return null
	return ExamResult.new(
		str(d.get("exam_id", "")),
		str(d.get("subject_id", "")),
		float(d.get("marks_obtained", 0.0)),
		float(d.get("max_marks", 100.0)),
		float(d.get("grade_points", 0.0))
	)


static func serialize_progression(progression: PlayerProgression) -> Dictionary:
	if progression == null:
		return {"claimed_reward_ids": [], "unlocked_features": []}
	return progression.to_dict()


static func deserialize_progression(raw: Variant) -> PlayerProgression:
	return PlayerProgression.from_dict(raw)
