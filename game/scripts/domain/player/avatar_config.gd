class_name AvatarConfig
extends RefCounted
## Campus-agnostic avatar customization IDs. Never stores source avatar photos by default.

var preset_id: String
var hair_style_id: String
var outfit_id: String
var skin_tone_id: String
var accessory_ids: Array[String] = []


func _init(
	p_preset_id: String = "default",
	p_hair_style_id: String = "hair_default",
	p_outfit_id: String = "outfit_casual",
	p_skin_tone_id: String = "tone_default",
	p_accessory_ids: Array[String] = []
) -> void:
	preset_id = p_preset_id.strip_edges()
	hair_style_id = p_hair_style_id.strip_edges()
	outfit_id = p_outfit_id.strip_edges()
	skin_tone_id = p_skin_tone_id.strip_edges()
	accessory_ids = p_accessory_ids.duplicate()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(preset_id):
		result.add_error("AVATAR_INVALID_PRESET", "preset_id", "Invalid preset ID '%s'." % preset_id)
	if not DomainId.is_valid_entity_id(hair_style_id):
		result.add_error("AVATAR_INVALID_HAIR", "hair_style_id", "Invalid hair style ID '%s'." % hair_style_id)
	if not DomainId.is_valid_entity_id(outfit_id):
		result.add_error("AVATAR_INVALID_OUTFIT", "outfit_id", "Invalid outfit ID '%s'." % outfit_id)
	if not DomainId.is_valid_entity_id(skin_tone_id):
		result.add_error("AVATAR_INVALID_SKIN_TONE", "skin_tone_id", "Invalid skin tone ID '%s'." % skin_tone_id)
	var seen: Dictionary = {}
	for i: int in range(accessory_ids.size()):
		var acc_id: String = accessory_ids[i]
		if not DomainId.is_valid_entity_id(acc_id):
			result.add_error("AVATAR_INVALID_ACCESSORY", "accessory_ids[%d]" % i, "Invalid accessory ID '%s'." % acc_id)
		if seen.has(acc_id):
			result.add_error("AVATAR_DUPLICATE_ACCESSORY", "accessory_ids[%d]" % i, "Duplicate accessory ID '%s'." % acc_id)
		seen[acc_id] = true
	return result
