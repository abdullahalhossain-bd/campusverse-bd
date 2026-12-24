extends SceneTree
## Headless test runner for CampusVerse BD Dialogue, Quest & Demo tests.
## Run with: godot --headless --path game -s res://tests/gameplay/dialogue/run_dialogue_quest_tests.gd

const DialogueQuestSuite = preload("res://tests/gameplay/dialogue/test_dialogue_quest.gd")


func _initialize() -> void:
	var t := DomainTestAssert.new()
	DialogueQuestSuite.run_all(t)

	for msg: String in t.failures:
		push_error(msg)
		print(msg)

	print("Dialogue & Quest tests finished: %d passed, %d failed." % [t.passed, t.failed])
	quit(0 if t.failed == 0 else 1)
