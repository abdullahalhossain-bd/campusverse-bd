class_name Inventory
extends RefCounted
## Domain collection tracking items by stable ID without resource-path coupling.

var _items: Dictionary = {}


func add_item(item_id: String, quantity: int = 1) -> ValidationResult:
	if not DomainId.is_valid_entity_id(item_id):
		return ValidationResult.fail("ITEM_INVALID_ID", "item_id", "Invalid item ID '%s'." % item_id)
	if quantity <= 0:
		return ValidationResult.fail("ITEM_INVALID_QUANTITY", "quantity", "Quantity to add must be positive.")
	_items[item_id] = get_quantity(item_id) + quantity
	return ValidationResult.ok()


func remove_item(item_id: String, quantity: int = 1) -> ValidationResult:
	if not DomainId.is_valid_entity_id(item_id):
		return ValidationResult.fail("ITEM_INVALID_ID", "item_id", "Invalid item ID '%s'." % item_id)
	if quantity <= 0:
		return ValidationResult.fail("ITEM_INVALID_QUANTITY", "quantity", "Quantity to remove must be positive.")
	var current: int = get_quantity(item_id)
	if current < quantity:
		return ValidationResult.fail("ITEM_INSUFFICIENT", "quantity", "Not enough '%s' in inventory." % item_id)
	var remaining: int = current - quantity
	if remaining == 0:
		_items.erase(item_id)
	else:
		_items[item_id] = remaining
	return ValidationResult.ok()


func get_quantity(item_id: String) -> int:
	if not _items.has(item_id):
		return 0
	return int(_items[item_id])


func has_item(item_id: String, min_quantity: int = 1) -> bool:
	return get_quantity(item_id) >= min_quantity


func list_entries() -> Array[InventoryItemEntry]:
	var out: Array[InventoryItemEntry] = []
	for key: Variant in _items.keys():
		var item_id: String = str(key)
		out.append(InventoryItemEntry.new(item_id, int(_items[item_id])))
	return out


func total_distinct_items() -> int:
	return _items.size()
