extends SceneTree
## Headless test runner for CampusVerse BD Content Runtime tests.
## Run with: godot --headless --path game -s res://tests/content_runtime/run_content_runtime_tests.gd


func _initialize() -> void:
	var t := DomainTestAssert.new()
	TestContentRuntime.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Content Runtime tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
