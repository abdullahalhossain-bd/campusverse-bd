extends SceneTree
## Headless test runner for CampusVerse BD Application Layer tests.
## Run with: godot --headless --path game -s res://tests/application/run_application_tests.gd


func _initialize() -> void:
	var t := DomainTestAssert.new()
	TestApplicationUseCases.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Application tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
