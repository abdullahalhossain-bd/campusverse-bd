class_name ItemDefinition
extends RefCounted
## Data-driven definition for a campus-life item. Zero resource/script execution coupling.

enum Category {
	ACADEMIC_BOOK,
	STATIONERY,
	PERSONAL,
	FOOD_DRINK,
	QUEST_ITEM,
	COLLECTIBLE,
	MISC,
}

enum EffectKind {
	NONE,
	RESTORE_ENERGY,
	READ_BOOK,
	QUEST_TRIGGER,
	SPECIAL,
}

var item_id: String
var display_name: LocalizedText
var description: LocalizedText
var category: Category
var stackable: bool
var max_stack: int
var droppable: bool
var usable: bool
var effect_kind: EffectKind
var effect_value: int
var effect_target_id: String


func _init(
	p_item_id: String,
	p_display_name: LocalizedText,
	p_description: LocalizedText,
	p_category: Category = Category.MISC,
	p_stackable: bool = true,
	p_max_stack: int = 10,
	p_droppable: bool = true,
	p_usable: bool = false,
	p_effect_kind: EffectKind = EffectKind.NONE,
	p_effect_value: int = 0,
	p_effect_target_id: String = ""
) -> void:
	item_id = p_item_id.strip_edges()
	display_name = p_display_name
	description = p_description
	category = p_category
	stackable = p_stackable
	max_stack = p_max_stack if p_stackable else 1
	droppable = p_droppable
	usable = p_usable
	effect_kind = p_effect_kind
	effect_value = p_effect_value
	effect_target_id = p_effect_target_id.strip_edges()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(item_id):
		result.add_error("ITEM_DEF_INVALID_ID", "item_id", "Invalid item ID '%s'." % item_id)
	if display_name == null:
		result.add_error("ITEM_DEF_MISSING_NAME", "display_name", "Item display name is required.")
	else:
		result.merge(display_name.validate(), "display_name")
	if description == null:
		result.add_error("ITEM_DEF_MISSING_DESC", "description", "Item description is required.")
	else:
		result.merge(description.validate(300), "description")
	if max_stack < 1:
		result.add_error("ITEM_DEF_INVALID_STACK", "max_stack", "max_stack must be at least 1.")
	if not stackable and max_stack != 1:
		result.add_error("ITEM_DEF_NONSTACKABLE_LIMIT", "max_stack", "Non-stackable items must have max_stack == 1.")
	if effect_kind == EffectKind.QUEST_TRIGGER and effect_target_id.is_empty():
		result.add_error("ITEM_DEF_MISSING_EFFECT_TARGET", "effect_target_id", "QUEST_TRIGGER items require effect_target_id.")
	return result
