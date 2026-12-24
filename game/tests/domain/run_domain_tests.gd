extends SceneTree
## Headless test runner for CampusVerse BD Domain Layer tests.
## Run with: godot --headless --path game -s res://tests/domain/run_domain_tests.gd


func _initialize() -> void:
	var t := DomainTestAssert.new()
	TestCoreAndCampus.run_all(t)
	TestPlayerAndInventory.run_all(t)
	TestSocialAndQuests.run_all(t)
	TestAcademics.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Domain tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
