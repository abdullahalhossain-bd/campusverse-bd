extends RefCounted
## Headless unit and integration tests for Task 11 — Inventory & Progression System.
## Covers Domain, Application, Infrastructure serialization/migration, Gameplay pickup, and Presentation UI.


static func run_all(t: DomainTestAssert) -> void:
	_test_item_definition_and_catalog(t)
	_test_slotted_inventory_operations(t)
	_test_player_progression_and_rewards(t)
	_test_pickup_and_use_item_use_cases(t)
	_test_world_item_pickup_component(t)
	_test_save_migration_and_progression_serialization(t)
	_test_hud_compass_and_inventory_overlay(t)


static func _make_player() -> Player:
	var cid := CampusId.new("campus_test")
	return Player.new("player_1", "Rahim", cid, "zone_gate", null, Inventory.new(), 0)


static func _test_item_definition_and_catalog(t: DomainTestAssert) -> void:
	var cat: ItemCatalog = ItemCatalog.create_default_college_catalog()
	t.assert_eq(cat.count(), 5, "Default college catalog has 5 items")
	t.assert_true(cat.has_item("book_intro_cs"), "Catalog includes book_intro_cs")
	t.assert_true(cat.has_item("cha_cup"), "Catalog includes cha_cup")

	var dup := ItemDefinition.new(
		"cha_cup",
		LocalizedText.new("Dup Tea", "ডুপ চা"),
		LocalizedText.new("Duplicate item.", "ডুপ্লিকেট আইটেম।"),
		ItemDefinition.Category.FOOD_DRINK
	)
	var dup_res: ValidationResult = cat.register_item(dup)
	t.assert_false(dup_res.is_valid(), "Duplicate item_id is rejected")
	t.assert_true(dup_res.has_code("ITEM_CATALOG_DUPLICATE"), "Duplicate error code matches")

	var bad_trigger := ItemDefinition.new(
		"bad_quest_item",
		LocalizedText.new("Bad", "খারাপ"),
		LocalizedText.new("Missing target.", "টার্গেট নেই।"),
		ItemDefinition.Category.QUEST_ITEM,
		false, 1, false, true, ItemDefinition.EffectKind.QUEST_TRIGGER, 10, ""
	)
	t.assert_false(bad_trigger.validate().is_valid(), "QUEST_TRIGGER without target_id fails validation")


static func _test_slotted_inventory_operations(t: DomainTestAssert) -> void:
	var cat: ItemCatalog = ItemCatalog.create_default_college_catalog()
	var inv := SlottedInventory.new(3)

	t.assert_false(inv.add_item("cha_cup", 0, cat).is_valid(), "Zero quantity rejected")
	t.assert_false(inv.add_item("cha_cup", -2, cat).is_valid(), "Negative quantity rejected")
	t.assert_false(inv.add_item("unknown_item", 1, cat).is_valid(), "Unknown item rejected")

	t.assert_true(inv.add_item("cha_cup", 7, cat).is_valid(), "Adds 7 cha_cup")
	t.assert_eq(inv.get_total_quantity("cha_cup"), 7, "Total cha_cup is 7")
	t.assert_true(inv.add_item("cha_cup", 6, cat).is_valid(), "Spills 3 into existing slot and 3 into next slot")
	t.assert_eq(int(inv.get_slot(0)["quantity"]), 10, "First stack capped at max_stack 10")
	t.assert_eq(int(inv.get_slot(1)["quantity"]), 3, "Overflow placed in second slot")

	# Non-stackable unique item check
	t.assert_true(inv.add_item("id_card_student", 1, cat).is_valid(), "Adds unique student ID")
	var dup_unique: ValidationResult = inv.add_item("id_card_student", 1, cat)
	t.assert_false(dup_unique.is_valid(), "Duplicate non-stackable item rejected")
	t.assert_true(dup_unique.has_code("ITEM_DUPLICATE_UNIQUE"), "Unique duplicate error code matches")

	# Inventory now full (3/3 slots used)
	var full_res: ValidationResult = inv.add_item("badge_freshman", 1, cat)
	t.assert_false(full_res.is_valid(), "Adding to full inventory rejected")
	t.assert_true(full_res.has_code("INVENTORY_FULL"), "Inventory full error code matches")

	# Remove / Split / Move / Merge
	t.assert_true(inv.remove_item("id_card_student", 1).is_valid(), "Removes unique item to free slot 2")
	t.assert_true(inv.split_stack(0, 4, 2).is_valid(), "Splits 4 from slot 0 into empty slot 2")
	t.assert_eq(int(inv.get_slot(0)["quantity"]), 6, "Slot 0 reduced to 6 after split")
	t.assert_eq(int(inv.get_slot(2)["quantity"]), 4, "Slot 2 has 4 after split")

	t.assert_true(inv.merge_slots(2, 0, cat).is_valid(), "Merges slot 2 back into slot 0")
	t.assert_eq(int(inv.get_slot(0)["quantity"]), 10, "Slot 0 restored to 10")
	t.assert_true(inv.is_slot_empty(2), "Slot 2 empty after full merge")

	t.assert_true(inv.move_slot(0, 2).is_valid(), "Moves slot 0 to slot 2")
	t.assert_true(inv.is_slot_empty(0), "Slot 0 empty after move")
	t.assert_eq(int(inv.get_slot(2)["quantity"]), 10, "Slot 2 holds moved stack")

	# Round-trip sync to existing Domain Inventory
	var domain_inv := Inventory.new()
	inv.sync_to_domain_inventory(domain_inv)
	t.assert_eq(domain_inv.get_quantity("cha_cup"), 13, "Synced Domain Inventory matches total qty")
	var rebuilt: SlottedInventory = SlottedInventory.from_domain_inventory(domain_inv, cat, 8)
	t.assert_eq(rebuilt.get_total_quantity("cha_cup"), 13, "Rebuilt SlottedInventory preserves qty")


static func _test_player_progression_and_rewards(t: DomainTestAssert) -> void:
	t.assert_eq(PlayerProgression.compute_level(0), 1, "0 XP is Level 1")
	t.assert_eq(PlayerProgression.compute_level(99), 1, "99 XP is Level 1")
	t.assert_eq(PlayerProgression.compute_level(100), 2, "100 XP is Level 2")
	t.assert_approx(PlayerProgression.compute_progress_ratio(150), 0.5, 0.001, "150 XP progress ratio is 0.5")

	var player: Player = _make_player()
	var prog := PlayerProgression.new()
	t.assert_false(prog.claim_reward("bad reward", 50, player).is_valid(), "Invalid reward ID rejected")
	t.assert_false(prog.claim_reward("rew_neg", -10, player).is_valid(), "Negative XP reward rejected")

	t.assert_true(prog.claim_reward("rew_first_day", 120, player).is_valid(), "First reward claim succeeds")
	t.assert_eq(player.rpg_xp, 120, "Player rpg_xp incremented to 120")
	t.assert_eq(PlayerProgression.compute_level(player.rpg_xp), 2, "Player reached Level 2")
	t.assert_true(prog.unlocked_features.has("campus_fast_walk"), "Level 2 unlock granted")

	var repeat_res: ValidationResult = prog.claim_reward("rew_first_day", 120, player)
	t.assert_false(repeat_res.is_valid(), "Duplicate reward claim rejected")
	t.assert_true(repeat_res.has_code("REWARD_ALREADY_CLAIMED"), "Already claimed code matches")
	t.assert_eq(player.rpg_xp, 120, "XP unchanged on rejected duplicate claim")


static func _test_pickup_and_use_item_use_cases(t: DomainTestAssert) -> void:
	var cat: ItemCatalog = ItemCatalog.create_default_college_catalog()
	var inv := SlottedInventory.new(4)
	var player: Player = _make_player()
	var prog := PlayerProgression.new()
	var bus := QuestEventBus.new()

	var pickup_uc := PickupWorldItemUseCase.new(cat)
	t.assert_true(pickup_uc.execute("cha_cup", 2, inv, player).success, "Pickup adds cha_cup")
	t.assert_true(pickup_uc.execute("book_intro_cs", 1, inv, player).success, "Pickup adds book_intro_cs")
	t.assert_true(pickup_uc.execute("notebook_college", 1, inv, player).success, "Pickup adds notebook")

	var use_uc := UseInventoryItemUseCase.new(cat, bus)
	var tea_res: UseCaseResult = use_uc.execute("cha_cup", inv, player, prog)
	t.assert_true(tea_res.success, "Using cha_cup succeeds")
	t.assert_true(bool(tea_res.data.get("consumed", false)), "cha_cup is consumed")
	t.assert_eq(inv.get_total_quantity("cha_cup"), 1, "1 cha_cup remaining")

	var book_res: UseCaseResult = use_uc.execute("book_intro_cs", inv, player, prog)
	t.assert_true(book_res.success, "Using book_intro_cs succeeds")
	t.assert_false(bool(book_res.data.get("consumed", true)), "Book is not consumed")
	t.assert_true(bus.has_processed("evt_use_book_intro_cs"), "QuestEventBus received book trigger event")
	t.assert_eq(player.rpg_xp, 25, "One-time XP reward granted for reading book")

	var nb_res: UseCaseResult = use_uc.execute("notebook_college", inv, player, prog)
	t.assert_false(nb_res.success, "Unusable notebook cannot be used")
	t.assert_true(nb_res.has_error_code("ITEM_NOT_USABLE"), "ITEM_NOT_USABLE code matches")


static func _test_world_item_pickup_component(t: DomainTestAssert) -> void:
	var cat: ItemCatalog = ItemCatalog.create_default_college_catalog()
	var full_inv := SlottedInventory.new(1)
	full_inv.add_item("badge_freshman", 1, cat)
	var pickup_uc := PickupWorldItemUseCase.new(cat)

	var pickup := WorldItemPickup.new()
	t.assert_true(pickup.initialize("cha_cup", 1, Vector3(2.0, 0.0, 3.0)).is_valid(), "Pickup initialized")

	# Attempt on full inventory must preserve world item
	var fail_res: UseCaseResult = pickup.attempt_pickup(pickup_uc, full_inv)
	t.assert_false(fail_res.success, "Pickup fails when inventory is full")
	t.assert_false(pickup.is_collected, "World item stays uncollected on failure")
	t.assert_true(pickup.visible, "World item stays visible on failure")

	# Free slot and retry pickup
	var open_inv := SlottedInventory.new(2)
	var ok_res: UseCaseResult = pickup.attempt_pickup(pickup_uc, open_inv)
	t.assert_true(ok_res.success, "Pickup succeeds when space available")
	t.assert_true(pickup.is_collected, "World item marked collected")
	t.assert_false(pickup.visible, "World item hidden after pickup")

	# Duplicate pickup blocked
	var dup_res: UseCaseResult = pickup.attempt_pickup(pickup_uc, open_inv)
	t.assert_false(dup_res.success, "Duplicate pickup rejected")
	t.assert_true(dup_res.has_error_code("PICKUP_ALREADY_COLLECTED"), "Already collected error code matches")
	pickup.free()


static func _test_save_migration_and_progression_serialization(t: DomainTestAssert) -> void:
	var empty_doc: Dictionary = SaveMigrator.create_empty_document()
	t.assert_true(empty_doc.has("progression"), "Empty v2 save document includes progression")

	var old_v2: Dictionary = empty_doc.duplicate(true)
	old_v2.erase("progression")
	var migrated: Dictionary = SaveMigrator.migrate_to_current(old_v2)
	t.assert_true(migrated["ok"], "Legacy v2 document without progression migrates cleanly")
	var mdata: Dictionary = migrated["data"]
	t.assert_true(mdata.has("progression"), "Migrated v2 document backfills progression")

	var prog := PlayerProgression.new()
	prog.claimed_reward_ids.append("rew_a")
	prog.unlocked_features.append("campus_fast_walk")
	var raw: Dictionary = SaveSerializer.serialize_progression(prog)
	var restored: PlayerProgression = SaveSerializer.deserialize_progression(raw)
	t.assert_true(restored.has_claimed_reward("rew_a"), "Restored progression keeps claimed rewards")
	t.assert_true(restored.unlocked_features.has("campus_fast_walk"), "Restored progression keeps unlocked features")


static func _test_hud_compass_and_inventory_overlay(t: DomainTestAssert) -> void:
	var compass := HudCompassWidget.new()
	compass.set_heading_deg(450.0)
	t.assert_approx(compass.heading_deg, 90.0, 0.001, "Compass wraps heading cleanly into [0, 360)")
	compass.free()

	var overlay := InventoryProgressionOverlay.new()
	overlay.set_locale("en")
	overlay.free()
