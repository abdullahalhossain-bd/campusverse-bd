class_name TestSocialAndQuests
extends RefCounted
## Focused unit tests for Npc, Relationship, Dialogue, and Quest lifecycle rules.


static func run_all(t: DomainTestAssert) -> void:
	_test_npc_and_relationship(t)
	_test_dialogue(t)
	_test_quest_lifecycle(t)


static func _test_npc_and_relationship(t: DomainTestAssert) -> void:
	var npc := Npc.new("npc_tea_seller", CampusId.hatem_ali_college(), LocalizedText.new("Chacha", "চাচা"), DomainEnums.NpcRole.SHOPKEEPER, "main_gate")
	t.assert_true(npc.validate().is_valid(), "Valid NPC passes validation")

	var rel := Relationship.new("npc_tea_seller", 25)
	t.assert_eq(rel.get_tier(), DomainEnums.RelationshipTier.STRANGER, "25 affinity is STRANGER")
	rel.adjust_affinity(40)
	t.assert_eq(rel.get_tier(), DomainEnums.RelationshipTier.FRIEND, "65 affinity is FRIEND")
	rel.adjust_affinity(100)
	t.assert_eq(rel.affinity, 100, "Affinity clamped to 100")


static func _test_dialogue(t: DomainTestAssert) -> void:
	var inv := Inventory.new()
	var rel := Relationship.new("npc_01", 50)
	var opt := DialogueOption.new("opt_ask", LocalizedText.new("Ask for notes"), "node_2", "id_card", 40, 5)
	t.assert_false(opt.is_available_for(inv, rel), "Option unavailable without required item")
	inv.add_item("id_card", 1)
	t.assert_true(opt.is_available_for(inv, rel), "Option available with item and affinity")

	var node := DialogueNode.new("node_1", "npc_01", LocalizedText.new("Hello!"), [opt] as Array[DialogueOption])
	t.assert_true(node.validate().is_valid(), "Valid dialogue node passes")


static func _test_quest_lifecycle(t: DomainTestAssert) -> void:
	var obj := QuestObjective.new("obj_talk", LocalizedText.new("Speak to teacher"), 2, 0)
	var quest := Quest.new(
		"quest_intro",
		CampusId.hatem_ali_college(),
		LocalizedText.new("First Day"),
		DomainEnums.QuestState.LOCKED,
		["quest_prereq"] as Array[String],
		[obj] as Array[QuestObjective],
		100
	)
	t.assert_true(quest.validate().is_valid(), "Valid quest passes")
	t.assert_false(quest.unlock([] as Array[String]).is_valid(), "Cannot unlock without prerequisites")
	t.assert_true(quest.unlock(["quest_prereq"] as Array[String]).is_valid(), "Unlocks when prerequisite completed")
	t.assert_true(quest.start().is_valid(), "Starts from AVAILABLE")
	t.assert_false(quest.complete().is_valid(), "Cannot complete while objectives incomplete")
	obj.advance(2)
	t.assert_true(quest.complete().is_valid(), "Completes once all objectives finished")
	t.assert_eq(quest.state, DomainEnums.QuestState.COMPLETED, "State is COMPLETED")
