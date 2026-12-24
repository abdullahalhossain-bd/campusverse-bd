class_name TestPresentation
extends RefCounted
## Zero-dependency tests for Presentation Architecture & UI Foundation.


static func run_all(t: DomainTestAssert) -> void:
	_test_ui_state(t)
	_test_localization_service(t)
	_test_input_intent(t)
	_test_screen_registry_and_navigation(t)
	_test_campus_entry_controller(t)


static func _test_ui_state(t: DomainTestAssert) -> void:
	var idle_s: UiState = UiState.idle()
	t.assert_false(idle_s.is_loading() or idle_s.is_error(), "Idle state is neither loading nor error")
	t.assert_true(UiState.loading().is_loading(), "Loading state flag")
	t.assert_true(UiState.empty().is_empty(), "Empty state flag")
	t.assert_true(UiState.ready().is_ready(), "Ready state flag")
	var err_s: UiState = UiState.error("campus.unavailable", "missing")
	t.assert_true(err_s.is_error(), "Error state flag")
	t.assert_eq(err_s.message_key, "campus.unavailable", "Error message key preserved")


static func _test_localization_service(t: DomainTestAssert) -> void:
	var loc := LocalizationService.new(DomainEnums.LanguageCode.EN)
	var changed_count: Array[int] = [0]
	loc.language_changed.connect(func(_lang: DomainEnums.LanguageCode) -> void: changed_count[0] += 1)

	t.assert_eq(loc.translate("menu.play"), "Enter Campus", "English lookup works")
	loc.set_language(DomainEnums.LanguageCode.BN)
	t.assert_eq(changed_count[0], 1, "language_changed emitted on switch")
	t.assert_eq(loc.translate("menu.play"), "ক্যাম্পাসে প্রবেশ করুন", "Bangla lookup works")
	t.assert_eq(loc.translate("nonexistent.key"), "[nonexistent.key]", "Missing key returns sentinel")

	# Bangla falls back to English when a key is registered only in English
	loc.register_translations(DomainEnums.LanguageCode.EN, {"test.only_en": "Fallback EN"})
	t.assert_eq(loc.translate("test.only_en"), "Fallback EN", "Missing BN key falls back to EN")

	loc.toggle_language()
	t.assert_eq(loc.current_language, DomainEnums.LanguageCode.EN, "toggle_language switches back to EN")


static func _test_input_intent(t: DomainTestAssert) -> void:
	var intent := InputIntent.new(InputIntent.DeviceKind.TOUCH, InputIntent.Action.NONE, Vector2(3.0, 4.0))
	t.assert_approx(intent.move_vector.length(), 1.0, 0.001, "move_vector clamped to unit length")
	var back_intent: InputIntent = InputIntent.ui_action(InputIntent.Action.BACK, InputIntent.DeviceKind.KEYBOARD_MOUSE)
	t.assert_eq(back_intent.action, InputIntent.Action.BACK, "UI action preserved")


static func _test_screen_registry_and_navigation(t: DomainTestAssert) -> void:
	var loc := LocalizationService.new()
	var reg := ScreenRegistry.new()

	var invalid_res: ValidationResult = reg.register_screen("INVALID!", func() -> CvScreen: return CvScreen.new())
	t.assert_true(invalid_res.has_code("SCREEN_INVALID_ID"), "Invalid screen ID rejected")

	t.assert_true(reg.register_screen("main_menu", func() -> CvScreen: return CvMainMenuScreen.new(loc)).is_valid(), "Main menu registers")
	t.assert_true(reg.register_screen("settings", func() -> CvScreen:
		var s := CvScreen.new()
		s.setup("settings", loc)
		return s
	).is_valid(), "Settings screen registers")
	t.assert_true(reg.register_screen("main_menu", func() -> CvScreen: return CvScreen.new()).has_code("SCREEN_DUPLICATE_ID"), "Duplicate screen ID rejected")

	var nav := ScreenNavigator.new(reg, null)
	t.assert_false(nav.can_go_back(), "Initially cannot go back")
	t.assert_true(nav.go_back().has_code("NAV_EMPTY_HISTORY"), "Empty history back rejected")

	t.assert_true(nav.navigate_to("main_menu").is_valid(), "Navigates to main_menu")
	var first_screen: CvScreen = nav.current_screen
	t.assert_eq(first_screen.entered_count, 1, "on_enter called on main_menu")
	t.assert_true(nav.current_state.is_ready(), "State is READY after navigation")

	t.assert_true(nav.navigate_to("settings").is_valid(), "Navigates to settings")
	t.assert_eq(first_screen.exited_count, 1, "on_exit called on previous screen")
	t.assert_eq(nav.disposed_screen_count, 1, "Previous screen cleaned up")
	t.assert_true(nav.can_go_back(), "Can go back to main_menu")

	t.assert_true(nav.go_back().is_valid(), "Back navigation succeeds")
	t.assert_eq(nav.current_screen_id, "main_menu", "Returned to main_menu")

	t.assert_true(nav.navigate_to("does_not_exist").has_code("NAV_SCREEN_NOT_FOUND"), "Invalid screen rejected")
	t.assert_true(nav.current_state.is_error(), "Invalid navigation transitions state to ERROR")

	nav.set_state(UiState.loading("common.loading"))
	t.assert_true(nav.current_state.is_loading(), "Loading state applied")

	# Clean up final screen node created in test
	nav._teardown_current_screen()


static func _test_campus_entry_controller(t: DomainTestAssert) -> void:
	var campus_repo := FakeCampusRepository.new()
	var player_repo := FakePlayerRepository.new()
	var cid: CampusId = CampusId.hatem_ali_college()
	campus_repo.register(Campus.new(cid, LocalizedText.new("Hatem Ali College"), SemanticVersion.new(0, 1, 0), "main_gate", ["main_gate"] as Array[String]), true)
	player_repo.register(Player.new("player_01", "Rafi", cid, "main_gate"))

	var uc := EnterCampusUseCase.new(campus_repo, player_repo)
	var nav := ScreenNavigator.new(ScreenRegistry.new(), null)
	var controller := CampusEntryController.new(uc, nav)

	var ok_res: UseCaseResult = controller.request_enter_campus("player_01", cid, "main_gate")
	t.assert_true(ok_res.success, "Controller invokes EnterCampusUseCase cleanly")
	t.assert_true(nav.current_state.is_ready(), "Navigator state READY on success")

	var fail_res: UseCaseResult = controller.request_enter_campus("player_01", CampusId.new("bd.dhaka.missing"))
	t.assert_false(fail_res.success, "Unavailable campus fails through controller")
	t.assert_true(nav.current_state.is_error(), "Navigator state ERROR on failure")
	t.assert_eq(nav.current_state.message_key, "campus.unavailable", "Maps CAMPUS_UNAVAILABLE to localized error key")
