extends SceneTree
## Headless test runner for CampusVerse BD NPC System & AI tests.
## Run with: godot --headless --path game -s res://tests/gameplay/npc/run_npc_tests.gd

const NpcSuite = preload("res://tests/gameplay/npc/test_npc.gd")


func _initialize() -> void:
	var t := DomainTestAssert.new()
	NpcSuite.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("NPC tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
