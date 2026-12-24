class_name UseInventoryItemUseCase
extends RefCounted
## Controlled data-driven item usage use case. Never executes arbitrary scripts.

var _catalog: ItemCatalog
var _quest_bus: QuestEventBus


func _init(p_catalog: ItemCatalog, p_quest_bus: QuestEventBus = null) -> void:
	_catalog = p_catalog
	_quest_bus = p_quest_bus


func execute(
	item_id: String,
	slotted_inventory: SlottedInventory,
	player: Player = null,
	progression: PlayerProgression = null
) -> UseCaseResult:
	if slotted_inventory == null or _catalog == null:
		return UseCaseResult.from_validation(ValidationResult.fail("ITEM_USE_INVALID_STATE", "", "Catalog and SlottedInventory are required."))
	var def: ItemDefinition = _catalog.get_item(item_id)
	if def == null:
		return UseCaseResult.from_validation(ValidationResult.fail("ITEM_UNKNOWN_DEF", "item_id", "Unknown item '%s'." % item_id))
	if not slotted_inventory.has_item(def.item_id, 1):
		return UseCaseResult.from_validation(ValidationResult.fail("ITEM_INSUFFICIENT", "item_id", "Item '%s' not owned." % def.item_id))
	if not def.usable:
		return UseCaseResult.from_validation(ValidationResult.fail("ITEM_NOT_USABLE", "usable", "Item '%s' cannot be used." % def.item_id))

	var consumed: bool = false
	var energy_restored: int = 0
	if def.effect_kind == ItemDefinition.EffectKind.RESTORE_ENERGY:
		if player != null and player.energy >= Player.MAX_ENERGY:
			return UseCaseResult.from_validation(ValidationResult.fail("ENERGY_ALREADY_FULL", "energy", "Energy is already full."))
		var rm_res: ValidationResult = slotted_inventory.remove_item(def.item_id, 1)
		if not rm_res.is_valid():
			return UseCaseResult.from_validation(rm_res)
		consumed = true
		if player != null:
			var before: int = player.energy
			player.restore_energy(def.effect_value)
			energy_restored = player.energy - before
			slotted_inventory.sync_to_domain_inventory(player.inventory)
	elif def.effect_kind == ItemDefinition.EffectKind.QUEST_TRIGGER:
		if _quest_bus != null:
			_quest_bus.publish(QuestEvent.new("evt_use_%s" % def.item_id, QuestEvent.Type.OBJECTIVE_CONDITION_MET, def.effect_target_id, 1))
		if progression != null and player != null and def.effect_value > 0:
			progression.claim_reward("reward_use_%s" % def.item_id, def.effect_value, player)

	return UseCaseResult.ok({
		"item_id": def.item_id,
		"effect_kind": int(def.effect_kind),
		"effect_value": def.effect_value,
		"consumed": consumed,
		"energy_restored": energy_restored,
	})
