class_name InventoryItemEntry
extends RefCounted
## Value object representing a stable item ID and quantity in a player's inventory.

var item_id: String
var quantity: int


func _init(p_item_id: String, p_quantity: int = 1) -> void:
	item_id = p_item_id.strip_edges()
	quantity = p_quantity


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(item_id):
		result.add_error("ITEM_INVALID_ID", "item_id", "Invalid item ID '%s'." % item_id)
	if quantity < 1:
		result.add_error("ITEM_INVALID_QUANTITY", "quantity", "Item quantity must be at least 1.")
	return result
