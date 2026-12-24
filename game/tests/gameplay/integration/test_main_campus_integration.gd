extends RefCounted
## Headless integration tests for Task 11.1 — Main Playable Campus Integration.
## Verifies scene composition, spawning, NPC/dialogue/quest flow, pickups, energy restoration,
## save/load persistence round-trip, academic interaction, and compass heading updates.

const TEST_SAVE_PATH: String = "user://saves/test_main_campus_integration.json"


static func run_all(t: DomainTestAssert) -> void:
	_test_main_scene_initialization_and_spawn(t)
	_test_npc_dialogue_and_library_quest_flow(t)
	_test_world_item_pickup_use_and_energy(t)
	_test_save_and_restore_round_trip(t)
	_test_academic_attendance_and_compass(t)


static func _make_controller() -> MainCampusController:
	# AtomicFileStore keeps verified backups; clear every candidate for an isolated test.
	for suffix: String in ["", ".bak.1", ".bak.2", ".tmp", ".restore.tmp"]:
		var candidate: String = TEST_SAVE_PATH + suffix
		if FileAccess.file_exists(candidate):
			var remove_err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
			if remove_err != OK:
				push_error("Could not clean integration test save: %s (err=%d)" % [candidate, remove_err])
	return MainCampusController.new()


static func _test_main_scene_initialization_and_spawn(t: DomainTestAssert) -> void:
	var mc: MainCampusController = _make_controller()
	var res: ValidationResult = mc.initialize(CampusId.hatem_ali_college(), TEST_SAVE_PATH, Vector3(0.0, 0.0, 2.0))
	t.assert_true(res.is_valid(), "MainCampusController initializes cleanly")
	t.assert_not_null(mc.world_root, "WorldRoot created")
	t.assert_not_null(mc.session, "GameplaySession created")
	t.assert_not_null(mc.session.player, "Player spawned")
	t.assert_eq(mc.npc_manager.get_active_npcs().size(), 1, "Rahim NPC spawned")
	t.assert_eq(mc.get_active_pickups_count(), 2, "2 gold WorldItemPickups spawned")
	t.assert_true(mc.slotted_inventory.has_item("id_card_student", 1), "Fresh player starts with student ID card")
	mc.cleanup()
	mc.free()


static func _test_npc_dialogue_and_library_quest_flow(t: DomainTestAssert) -> void:
	var mc: MainCampusController = _make_controller()
	mc.initialize(CampusId.hatem_ali_college(), TEST_SAVE_PATH, Vector3(0.0, 0.0, 2.0))
	var rahim: NpcCharacter = mc.npc_manager.get_active_npcs()[0]
	# Keep the player inside Rahim's interaction radius but outside both pickup
	# radii. interact_nearest() intentionally prioritizes nearby world pickups.
	mc.session.player.position = Vector3(0.0, 0.0, 0.0)
	t.assert_true(mc.session.player.position.distance_to(rahim.position) <= MainCampusController.INTERACT_RANGE, "Dialogue fixture is within Rahim interaction range")

	var talk_res: ValidationResult = mc.interact_nearest()
	t.assert_true(talk_res.is_valid(), "Interacting near Rahim starts dialogue")
	t.assert_eq(mc.dialogue_runtime.state, DialogueRuntime.State.ACTIVE, "Rahim interaction starts an active conversation")

	var option_res: ValidationResult = mc.choose_dialogue_option(FirstDayDemoContent.OPT_FIRST_DAY_ID)
	t.assert_true(option_res.is_valid(), "Selecting first-day dialogue option succeeds")
	t.assert_eq(mc.get_last_offered_quest_id(), FirstDayDemoContent.QUEST_LIBRARY_ID, "Library quest offered through dialogue")

	t.assert_true(mc.quest_coordinator.accept_quest(FirstDayDemoContent.QUEST_LIBRARY_ID).is_valid(), "Library quest accepted")
	t.assert_true(mc.check_library_proximity(MainCampusController.DEFAULT_LIBRARY_POS), "Reaching library completes quest proximity")
	t.assert_true(mc.player.rpg_xp >= 50, "Library quest reward XP granted")
	mc.cleanup()
	mc.free()


static func _test_world_item_pickup_use_and_energy(t: DomainTestAssert) -> void:
	var mc: MainCampusController = _make_controller()
	mc.initialize(CampusId.hatem_ali_college(), TEST_SAVE_PATH, Vector3(0.0, 0.0, 2.0))
	mc.player.energy = 60

	var tea_pickup: WorldItemPickup = mc.pickups[0]
	var p_res: UseCaseResult = mc.attempt_pickup_item(tea_pickup)
	t.assert_true(p_res.success, "Tea pickup succeeds")
	t.assert_true(tea_pickup.is_collected, "Tea pickup marked collected")
	t.assert_eq(mc.slotted_inventory.get_total_quantity("cha_cup"), 2, "Inventory has 2 cha_cup")

	var use_res: UseCaseResult = mc.use_inventory_item("cha_cup")
	t.assert_true(use_res.success, "Using cha_cup succeeds")
	t.assert_eq(mc.player.energy, 75, "cha_cup restored energy from 60 to 75")
	t.assert_eq(mc.slotted_inventory.get_total_quantity("cha_cup"), 1, "1 cha_cup left after drinking")

	mc.player.energy = Player.MAX_ENERGY
	var full_use: UseCaseResult = mc.use_inventory_item("cha_cup")
	t.assert_false(full_use.success, "Refuses to waste tea when energy is already full")
	t.assert_true(full_use.has_error_code("ENERGY_ALREADY_FULL"), "ENERGY_ALREADY_FULL code returned")
	var drop_res: ValidationResult = mc.drop_inventory_item("cha_cup")
	t.assert_true(drop_res.is_valid(), "Dropping an item creates a world pickup")
	var dropped_found: bool = false
	for candidate: WorldItemPickup in mc.pickups:
		if candidate != null and candidate.name.begins_with("Dropped_cha_cup_") and not candidate.is_collected:
			dropped_found = true
	t.assert_true(dropped_found, "Dropped tea exists in the world")
	mc.cleanup()
	mc.free()


static func _test_save_and_restore_round_trip(t: DomainTestAssert) -> void:
	var mc1: MainCampusController = _make_controller()
	mc1.initialize(CampusId.hatem_ali_college(), TEST_SAVE_PATH, Vector3(0.0, 0.0, 2.0))
	mc1.attempt_pickup_item(mc1.pickups[0])
	mc1.slotted_inventory.move_slot(1, 5)
	mc1.player.energy = 42
	mc1.quest_coordinator.accept_quest(FirstDayDemoContent.QUEST_LIBRARY_ID)
	mc1.player_progression.claim_reward("rew_integration_test", 100, mc1.player)
	t.assert_true(mc1.save_game_state().is_valid(), "Save succeeds")
	mc1.cleanup()
	mc1.free()

	var mc2 := MainCampusController.new()
	mc2.initialize(CampusId.hatem_ali_college(), TEST_SAVE_PATH, Vector3(0.0, 0.0, 2.0))
	t.assert_eq(mc2.slotted_inventory.get_total_quantity("cha_cup"), 2, "Restored inventory keeps 2 cha_cup")
	t.assert_eq(mc2.player.rpg_xp, 100, "Restored player keeps 100 XP")
	t.assert_true(mc2.player_progression.has_claimed_reward("rew_integration_test"), "Restored progression keeps claimed reward")
	t.assert_eq(mc2.player.energy, 42, "Restored player keeps energy")
	t.assert_eq(mc2.slotted_inventory.get_slot(5).get("item_id", ""), "cha_cup", "Restored inventory preserves slot position")
	t.assert_eq(mc2.get_active_pickups_count(), 1, "Collected tea pickup does not respawn after loading")
	t.assert_eq(mc2.quest_coordinator.get_quest(FirstDayDemoContent.QUEST_LIBRARY_ID).state, DomainEnums.QuestState.ACTIVE, "Restored quest keeps active state")
	mc2.cleanup()
	mc2.free()


static func _test_academic_attendance_and_compass(t: DomainTestAssert) -> void:
	var mc: MainCampusController = _make_controller()
	mc.initialize(CampusId.hatem_ali_college(), TEST_SAVE_PATH, Vector3(0.0, 0.0, 2.0))

	var att_res: ValidationResult = mc.attend_current_class()
	t.assert_true(att_res.is_valid(), "Academic class attendance succeeds during scheduled slot")
	t.assert_true(mc.player.rpg_xp >= 30, "Attendance grants one-time XP reward")

	mc.compass_ui = HudCompassWidget.new()
	mc.session.camera_rig.yaw_deg = 135.0
	mc.update_compass_from_camera()
	t.assert_approx(mc.compass_ui.heading_deg, 135.0, 0.001, "Compass updates from camera yaw_deg")
	mc.compass_ui.free()
	mc.compass_ui = null
	mc.cleanup()
	mc.free()
