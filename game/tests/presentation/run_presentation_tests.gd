extends SceneTree
## Headless test runner for CampusVerse BD Presentation Layer tests.
## Run with: godot --headless --path game -s res://tests/presentation/run_presentation_tests.gd

const PresentationSuite = preload("res://tests/presentation/test_presentation.gd")


func _initialize() -> void:
	var t := DomainTestAssert.new()
	PresentationSuite.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Presentation tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
