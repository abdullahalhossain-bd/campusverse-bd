extends SceneTree
## Headless test runner for CampusVerse BD College Academic Life Simulation tests.
## Run with: godot --headless --path game -s res://tests/gameplay/academics/run_academics_sim_tests.gd

const AcademicSimulationSuite = preload("res://tests/gameplay/academics/test_academics_sim.gd")


func _initialize() -> void:
	var t := DomainTestAssert.new()
	AcademicSimulationSuite.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Academic Simulation tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
