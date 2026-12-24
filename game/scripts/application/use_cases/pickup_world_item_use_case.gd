class_name PickupWorldItemUseCase
extends RefCounted
## Coordinates safe world item pickup into SlottedInventory + Domain Inventory + optional persistence.
## Never marks a pickup succeeded when inventory is full or validation fails.

var _catalog: ItemCatalog
var _player_repo: PlayerRepository


func _init(p_catalog: ItemCatalog, p_player_repo: PlayerRepository = null) -> void:
	_catalog = p_catalog
	_player_repo = p_player_repo


func execute(
	item_id: String,
	quantity: int,
	slotted_inventory: SlottedInventory,
	player: Player = null
) -> UseCaseResult:
	if slotted_inventory == null:
		return UseCaseResult.from_validation(ValidationResult.fail("INVENTORY_MISSING", "slotted_inventory", "SlottedInventory is required."))
	var add_res: ValidationResult = slotted_inventory.add_item(item_id, quantity, _catalog)
	if not add_res.is_valid():
		return UseCaseResult.from_validation(add_res)

	if player != null:
		slotted_inventory.sync_to_domain_inventory(player.inventory)
		if _player_repo != null:
			var save_res: ValidationResult = _player_repo.save(player)
			if not save_res.is_valid():
				# Roll back in-memory slot addition so world item stays intact.
				slotted_inventory.remove_item(item_id, quantity)
				slotted_inventory.sync_to_domain_inventory(player.inventory)
				return UseCaseResult.from_validation(save_res)

	return UseCaseResult.ok({"item_id": item_id, "quantity": quantity})
