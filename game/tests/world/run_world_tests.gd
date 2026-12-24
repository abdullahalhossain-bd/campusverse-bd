extends SceneTree
## Headless test runner for CampusVerse BD 3D World & Environment tests.
## Run with: godot --headless --path game -s res://tests/world/run_world_tests.gd


func _initialize() -> void:
	var t := DomainTestAssert.new()
	TestWorld.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("World tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
