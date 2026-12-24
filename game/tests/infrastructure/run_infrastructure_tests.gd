extends SceneTree
## Headless test runner for CampusVerse BD Infrastructure Layer tests.
## Run with: godot --headless --path game -s res://tests/infrastructure/run_infrastructure_tests.gd


func _initialize() -> void:
	var t := DomainTestAssert.new()
	TestInfrastructure.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Infrastructure tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
