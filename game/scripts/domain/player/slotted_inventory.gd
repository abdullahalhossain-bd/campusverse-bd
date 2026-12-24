class_name SlottedInventory
extends RefCounted
## Capacity- and stack-aware slot container compatible with existing Domain Inventory.
## Prevents negative quantities, duplicate unique items, stack overflow, and silent loss.

var max_slots: int
var _slots: Array[Dictionary] = [] # each slot: { "item_id": String, "quantity": int } or empty {}


func _init(p_max_slots: int = 16) -> void:
	max_slots = maxi(1, p_max_slots)
	_slots.resize(max_slots)
	for i: int in range(max_slots):
		_slots[i] = {}


func get_slot(index: int) -> Dictionary:
	if index < 0 or index >= max_slots:
		return {}
	return _slots[index].duplicate()


func is_slot_empty(index: int) -> bool:
	if index < 0 or index >= max_slots:
		return true
	return _slots[index].is_empty()


func get_total_quantity(item_id: String) -> int:
	var target: String = item_id.strip_edges()
	var total: int = 0
	for s: Dictionary in _slots:
		if not s.is_empty() and str(s["item_id"]) == target:
			total += int(s["quantity"])
	return total


func has_item(item_id: String, min_qty: int = 1) -> bool:
	return get_total_quantity(item_id) >= min_qty


func has_space_for(item_id: String, quantity: int, catalog: ItemCatalog = null) -> bool:
	if not DomainId.is_valid_entity_id(item_id) or quantity <= 0:
		return false
	var def: ItemDefinition = catalog.get_item(item_id) if catalog != null else null
	var stackable: bool = def.stackable if def != null else true
	var max_stack: int = def.max_stack if def != null else 99
	if not stackable:
		if has_item(item_id, 1) or quantity > 1:
			return false
		return _find_first_empty_slot() >= 0

	var remaining: int = quantity
	for s: Dictionary in _slots:
		if not s.is_empty() and str(s["item_id"]) == item_id:
			remaining -= maxi(0, max_stack - int(s["quantity"]))
		elif s.is_empty():
			remaining -= max_stack
		if remaining <= 0:
			return true
	return false


func add_item(item_id: String, quantity: int, catalog: ItemCatalog = null) -> ValidationResult:
	var id: String = item_id.strip_edges()
	if not DomainId.is_valid_entity_id(id):
		return ValidationResult.fail("ITEM_INVALID_ID", "item_id", "Invalid item ID '%s'." % id)
	if quantity <= 0:
		return ValidationResult.fail("ITEM_INVALID_QUANTITY", "quantity", "Quantity must be positive.")

	var def: ItemDefinition = catalog.get_item(id) if catalog != null else null
	if catalog != null and def == null:
		return ValidationResult.fail("ITEM_UNKNOWN_DEF", "item_id", "Unknown item ID '%s'." % id)

	var stackable: bool = def.stackable if def != null else true
	var max_stack: int = def.max_stack if def != null else 99

	if not stackable and (has_item(id, 1) or quantity > 1):
		return ValidationResult.fail("ITEM_DUPLICATE_UNIQUE", "item_id", "Cannot hold duplicate non-stackable item '%s'." % id)
	if not has_space_for(id, quantity, catalog):
		return ValidationResult.fail("INVENTORY_FULL", "slots", "Not enough space in inventory for '%s'." % id)

	var remaining: int = quantity
	if stackable:
		for s: Dictionary in _slots:
			if remaining <= 0:
				break
			if not s.is_empty() and str(s["item_id"]) == id:
				var space: int = max_stack - int(s["quantity"])
				if space > 0:
					var take: int = mini(space, remaining)
					s["quantity"] = int(s["quantity"]) + take
					remaining -= take

	while remaining > 0:
		var empty_idx: int = _find_first_empty_slot()
		if empty_idx < 0:
			return ValidationResult.fail("INVENTORY_FULL", "slots", "Inventory became full unexpectedly.")
		var put: int = mini(max_stack, remaining)
		_slots[empty_idx] = {"item_id": id, "quantity": put}
		remaining -= put

	return ValidationResult.ok()


func remove_item(item_id: String, quantity: int = 1) -> ValidationResult:
	var id: String = item_id.strip_edges()
	if not DomainId.is_valid_entity_id(id):
		return ValidationResult.fail("ITEM_INVALID_ID", "item_id", "Invalid item ID '%s'." % id)
	if quantity <= 0:
		return ValidationResult.fail("ITEM_INVALID_QUANTITY", "quantity", "Quantity must be positive.")
	if get_total_quantity(id) < quantity:
		return ValidationResult.fail("ITEM_INSUFFICIENT", "quantity", "Not enough '%s' in inventory." % id)

	var remaining: int = quantity
	for i: int in range(max_slots - 1, -1, -1):
		if remaining <= 0:
			break
		var s: Dictionary = _slots[i]
		if not s.is_empty() and str(s["item_id"]) == id:
			var cur: int = int(s["quantity"])
			if cur <= remaining:
				remaining -= cur
				_slots[i] = {}
			else:
				s["quantity"] = cur - remaining
				remaining = 0
	return ValidationResult.ok()


func move_slot(from_idx: int, to_idx: int) -> ValidationResult:
	if from_idx < 0 or from_idx >= max_slots or to_idx < 0 or to_idx >= max_slots:
		return ValidationResult.fail("SLOT_OUT_OF_RANGE", "index", "Slot index out of range.")
	if from_idx == to_idx:
		return ValidationResult.ok()
	var tmp: Dictionary = _slots[from_idx]
	_slots[from_idx] = _slots[to_idx]
	_slots[to_idx] = tmp
	return ValidationResult.ok()


func split_stack(from_idx: int, split_qty: int, to_idx: int) -> ValidationResult:
	if from_idx < 0 or from_idx >= max_slots or to_idx < 0 or to_idx >= max_slots:
		return ValidationResult.fail("SLOT_OUT_OF_RANGE", "index", "Slot index out of range.")
	if _slots[from_idx].is_empty():
		return ValidationResult.fail("SLOT_EMPTY", "from_idx", "Source slot is empty.")
	if not _slots[to_idx].is_empty():
		return ValidationResult.fail("SLOT_OCCUPIED", "to_idx", "Destination slot must be empty.")
	var cur: int = int(_slots[from_idx]["quantity"])
	if split_qty <= 0 or split_qty >= cur:
		return ValidationResult.fail("ITEM_INVALID_SPLIT", "split_qty", "Split quantity must be in (0, %d)." % cur)
	var id: String = str(_slots[from_idx]["item_id"])
	_slots[from_idx]["quantity"] = cur - split_qty
	_slots[to_idx] = {"item_id": id, "quantity": split_qty}
	return ValidationResult.ok()


func merge_slots(from_idx: int, to_idx: int, catalog: ItemCatalog = null) -> ValidationResult:
	if from_idx < 0 or from_idx >= max_slots or to_idx < 0 or to_idx >= max_slots or from_idx == to_idx:
		return ValidationResult.fail("SLOT_OUT_OF_RANGE", "index", "Invalid slot indices for merge.")
	if _slots[from_idx].is_empty() or _slots[to_idx].is_empty():
		return ValidationResult.fail("SLOT_EMPTY", "slots", "Both slots must be occupied to merge.")
	var id_a: String = str(_slots[from_idx]["item_id"])
	var id_b: String = str(_slots[to_idx]["item_id"])
	if id_a != id_b:
		return ValidationResult.fail("SLOT_ITEM_MISMATCH", "slots", "Cannot merge different items.")
	var def: ItemDefinition = catalog.get_item(id_a) if catalog != null else null
	var max_stack: int = def.max_stack if def != null else 99
	var space: int = max_stack - int(_slots[to_idx]["quantity"])
	if space <= 0:
		return ValidationResult.fail("STACK_LIMIT_REACHED", "slots", "Destination stack is already full.")
	var moved: int = mini(space, int(_slots[from_idx]["quantity"]))
	_slots[to_idx]["quantity"] = int(_slots[to_idx]["quantity"]) + moved
	var left: int = int(_slots[from_idx]["quantity"]) - moved
	_slots[from_idx] = {} if left == 0 else {"item_id": id_a, "quantity": left}
	return ValidationResult.ok()


func sync_to_domain_inventory(inv: Inventory) -> void:
	if inv == null:
		return
	for existing: InventoryItemEntry in inv.list_entries():
		inv.remove_item(existing.item_id, existing.quantity)
	for s: Dictionary in _slots:
		if not s.is_empty():
			inv.add_item(str(s["item_id"]), int(s["quantity"]))


static func from_domain_inventory(inv: Inventory, catalog: ItemCatalog = null, p_max_slots: int = 16) -> SlottedInventory:
	var out := SlottedInventory.new(p_max_slots)
	if inv == null:
		return out
	for entry: InventoryItemEntry in inv.list_entries():
		if entry != null and entry.validate().is_valid():
			out.add_item(entry.item_id, entry.quantity, catalog)
	return out


func to_dict() -> Dictionary:
	return {"max_slots": max_slots, "slots": _slots.duplicate(true)}


func restore_from_dict(raw: Variant, catalog: ItemCatalog = null) -> ValidationResult:
	if typeof(raw) != TYPE_DICTIONARY:
		return ValidationResult.fail("INVENTORY_SAVE_INVALID", "inventory_slots", "Saved inventory slots must be an object.")
	var data: Dictionary = raw as Dictionary
	var raw_slots: Variant = data.get("slots", null)
	if typeof(raw_slots) != TYPE_ARRAY or (raw_slots as Array).size() > max_slots:
		return ValidationResult.fail("INVENTORY_SAVE_INVALID", "inventory_slots.slots", "Saved slot list is invalid or exceeds capacity.")
	var restored: Array[Dictionary] = []
	restored.resize(max_slots)
	for i: int in range(max_slots):
		restored[i] = {}
	var saved_slots: Array = raw_slots as Array
	for i: int in range(saved_slots.size()):
		if typeof(saved_slots[i]) != TYPE_DICTIONARY:
			return ValidationResult.fail("INVENTORY_SAVE_INVALID", "inventory_slots.slots[%d]" % i, "Saved slot must be an object.")
		var entry: Dictionary = saved_slots[i] as Dictionary
		if entry.is_empty():
			continue
		var item_id: String = str(entry.get("item_id", "")).strip_edges()
		var quantity: int = int(entry.get("quantity", 0))
		if not DomainId.is_valid_entity_id(item_id) or quantity <= 0:
			return ValidationResult.fail("INVENTORY_SAVE_INVALID", "inventory_slots.slots[%d]" % i, "Saved item ID or quantity is invalid.")
		var def: ItemDefinition = catalog.get_item(item_id) if catalog != null else null
		if catalog != null and def == null:
			return ValidationResult.fail("INVENTORY_SAVE_UNKNOWN_ITEM", "inventory_slots.slots[%d]" % i, "Saved item '%s' is not in the current catalog." % item_id)
		var max_stack: int = def.max_stack if def != null else 99
		if quantity > max_stack or (def != null and not def.stackable and quantity != 1):
			return ValidationResult.fail("INVENTORY_SAVE_INVALID_STACK", "inventory_slots.slots[%d]" % i, "Saved stack quantity exceeds item limits.")
		restored[i] = {"item_id": item_id, "quantity": quantity}
	_slots = restored
	return ValidationResult.ok()


func _find_first_empty_slot() -> int:
	for i: int in range(max_slots):
		if _slots[i].is_empty():
			return i
	return -1
