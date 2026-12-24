extends SceneTree
## Headless test runner for CampusVerse BD Task 11.1 — Main Playable Campus Integration tests.
## Run with: godot --headless --path game -s res://tests/gameplay/integration/run_main_campus_integration_tests.gd

const MainCampusIntegrationSuite = preload("res://tests/gameplay/integration/test_main_campus_integration.gd")


func _initialize() -> void:
	var t := DomainTestAssert.new()
	MainCampusIntegrationSuite.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Main Campus Integration tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
