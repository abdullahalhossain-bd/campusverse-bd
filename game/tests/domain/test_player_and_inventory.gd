class_name TestPlayerAndInventory
extends RefCounted
## Focused unit tests for AvatarConfig, Inventory, and Player domain rules.


static func run_all(t: DomainTestAssert) -> void:
	_test_avatar_config(t)
	_test_inventory(t)
	_test_player_and_campus_switch(t)


static func _test_avatar_config(t: DomainTestAssert) -> void:
	var avatar := AvatarConfig.new("default", "hair_short", "outfit_college", "tone_medium", ["glasses"] as Array[String])
	t.assert_true(avatar.validate().is_valid(), "Valid avatar config passes")
	var dup_avatar := AvatarConfig.new("default", "hair_short", "outfit_college", "tone_medium", ["glasses", "glasses"] as Array[String])
	t.assert_true(dup_avatar.validate().has_code("AVATAR_DUPLICATE_ACCESSORY"), "Duplicate accessory rejected")


static func _test_inventory(t: DomainTestAssert) -> void:
	var inv := Inventory.new()
	t.assert_true(inv.add_item("notebook", 2).is_valid(), "Adding valid item succeeds")
	t.assert_eq(inv.get_quantity("notebook"), 2, "Inventory count matches")
	t.assert_true(inv.has_item("notebook", 2), "has_item checks minimum quantity")
	t.assert_false(inv.remove_item("notebook", 5).is_valid(), "Removing more than owned fails")
	t.assert_true(inv.remove_item("notebook", 2).is_valid(), "Removing exact quantity succeeds")
	t.assert_eq(inv.total_distinct_items(), 0, "Zero-quantity entry is pruned")


static func _test_player_and_campus_switch(t: DomainTestAssert) -> void:
	var player := Player.new("player_01", "Rafi", CampusId.hatem_ali_college(), "main_gate")
	t.assert_true(player.validate().is_valid(), "Valid player passes validation")
	t.assert_true(player.add_rpg_xp(50).is_valid(), "Adding RPG XP succeeds")
	t.assert_eq(player.rpg_xp, 50, "RPG XP updated")
	t.assert_false(player.add_rpg_xp(-10).is_valid(), "Negative RPG XP rejected")
	var second_campus := CampusId.new("bd.barishal.test_campus")
	t.assert_true(player.move_to_campus(second_campus, "entry_zone").is_valid(), "Player can switch campuses")
	t.assert_true(player.active_campus_id.equals(second_campus), "Active campus updated cleanly")
