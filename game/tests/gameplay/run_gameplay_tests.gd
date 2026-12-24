extends SceneTree
## Headless test runner for CampusVerse BD Gameplay Layer tests.
## Run with: godot --headless --path game -s res://tests/gameplay/run_gameplay_tests.gd

const GameplaySuite = preload("res://tests/gameplay/test_gameplay.gd")


func _initialize() -> void:
	# Run after SceneTree initialization so Node3D global transforms are valid.
	call_deferred("_run_tests")


func _run_tests() -> void:
	var t := DomainTestAssert.new()
	GameplaySuite.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Gameplay tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
