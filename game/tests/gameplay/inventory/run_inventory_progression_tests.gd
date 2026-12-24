extends SceneTree
## Headless test runner for CampusVerse BD Task 11 — Inventory & Progression System tests.
## Run with: godot --headless --path game -s res://tests/gameplay/inventory/run_inventory_progression_tests.gd

const InventoryProgressionSuite = preload("res://tests/gameplay/inventory/test_inventory_progression.gd")


func _initialize() -> void:
	var t := DomainTestAssert.new()
	InventoryProgressionSuite.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Inventory & Progression tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
