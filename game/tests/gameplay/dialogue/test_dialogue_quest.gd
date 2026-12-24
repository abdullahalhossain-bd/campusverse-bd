class_name TestDialogueQuest
extends RefCounted
## Zero-dependency headless tests for Task 09 Dialogue & Quest Runtime + First Day Demo.


static func run_all(t: DomainTestAssert) -> void:
	_test_dialogue_validation_and_cycles(t)
	_test_dialogue_conditions_and_flow(t)
	_test_quest_lifecycle_and_events(t)
	_test_quest_duplicate_events_and_invalid_transitions(t)
	_test_demo_first_response_accept_complete(t)
	_test_demo_first_response_decline(t)
	_test_demo_second_response_no_quest_offer(t)


static func _test_dialogue_validation_and_cycles(t: DomainTestAssert) -> void:
	# Valid demo graph passes
	var valid_nodes: Dictionary = FirstDayDemoContent.build_demo_dialogue_nodes()
	t.assert_true(DialogueGraphValidator.validate_graph(valid_nodes, FirstDayDemoContent.NODE_INTRO_ID).is_valid(), "Demo dialogue graph valid")

	# Missing target node caught
	var broken_opt := DialogueOption.new("opt_broken", LocalizedText.new("Go", "যান"), "node_missing")
	var broken_node := DialogueNode.new("node_start", "npc_a", LocalizedText.new("Hi", "হাই"), [broken_opt] as Array[DialogueOption])
	t.assert_true(DialogueGraphValidator.validate_graph({"node_start": broken_node}).has_code("DIALOGUE_MISSING_TARGET"), "Missing dialogue target rejected")

	# Cycle detected
	var a_opt := DialogueOption.new("to_b", LocalizedText.new("B", "বি"), "node_b")
	var b_opt := DialogueOption.new("to_a", LocalizedText.new("A", "এ"), "node_a")
	var node_a := DialogueNode.new("node_a", "npc_a", LocalizedText.new("A", "এ"), [a_opt] as Array[DialogueOption])
	var node_b := DialogueNode.new("node_b", "npc_a", LocalizedText.new("B", "বি"), [b_opt] as Array[DialogueOption])
	t.assert_true(DialogueGraphValidator.validate_graph({"node_a": node_a, "node_b": node_b}).has_code("DIALOGUE_CYCLE_DETECTED"), "Cyclic dialogue graph rejected")


static func _test_dialogue_conditions_and_flow(t: DomainTestAssert) -> void:
	var q: Quest = FirstDayDemoContent.build_library_quest()
	var quests: Dictionary = {q.id: q}

	var cond_avail := DialogueCondition.new(DialogueCondition.Kind.QUEST_STATE_EQUALS, q.id, "", DomainEnums.QuestState.AVAILABLE)
	t.assert_true(cond_avail.evaluate(quests), "Condition matches AVAILABLE quest")

	var cond_done := DialogueCondition.new(DialogueCondition.Kind.QUEST_COMPLETED, q.id)
	t.assert_false(cond_done.evaluate(quests), "Completed condition false while AVAILABLE")

	var opt_show := DialogueOption.new("opt_show", LocalizedText.new("Show", "দেখান"), "node_end")
	var opt_hide := DialogueOption.new("opt_hide", LocalizedText.new("Hide", "লুকান"), "node_end")
	var start := DialogueNode.new("node_start", "npc_a", LocalizedText.new("Start", "শুরু"), [opt_show, opt_hide] as Array[DialogueOption])
	var end_node := DialogueNode.new("node_end", "npc_a", LocalizedText.new("End", "শেষ"), [] as Array[DialogueOption])

	var rt := DialogueRuntime.new()
	t.assert_true(rt.configure(
		{"node_start": start, "node_end": end_node},
		{"node_start::opt_show": cond_avail, "node_start::opt_hide": cond_done}
	).is_valid(), "DialogueRuntime configured with conditions")

	t.assert_true(rt.start_conversation("node_start", "npc_a").is_valid(), "Conversation started")
	var opts: Array[DialogueOption] = rt.get_available_options(quests)
	t.assert_eq(opts.size(), 1, "Only matching conditional branch is offered")
	t.assert_eq(opts[0].option_id, "opt_show", "Correct conditional option visible")

	t.assert_true(rt.select_option("opt_hide", quests).has_code("DIALOGUE_INVALID_OPTION"), "Hidden conditional option cannot be selected")
	t.assert_true(rt.select_option("opt_show", quests).is_valid(), "Valid option advances node")
	t.assert_eq(rt.current_node.node_id, "node_end", "Reached node_end")
	rt.end_conversation()
	t.assert_eq(rt.state, DialogueRuntime.State.ENDED, "Conversation ended cleanly")


static func _test_quest_lifecycle_and_events(t: DomainTestAssert) -> void:
	var bus := QuestEventBus.new()
	var coord := QuestRuntimeCoordinator.new()
	var q: Quest = FirstDayDemoContent.build_library_quest()
	t.assert_true(coord.initialize([q] as Array[Quest], bus).is_valid(), "Coordinator initialized")
	coord.bind_objective_event(QuestEvent.Type.LOCATION_REACHED, FirstDayDemoContent.TARGET_LIBRARY_ID, q.id, FirstDayDemoContent.OBJ_LIBRARY_ID)

	t.assert_true(coord.offer_quest(q.id).is_valid(), "Quest offered while AVAILABLE")
	t.assert_true(coord.accept_quest(q.id).is_valid(), "Quest accepted -> ACTIVE")
	t.assert_eq(q.state, DomainEnums.QuestState.ACTIVE, "Quest state is ACTIVE")

	t.assert_true(bus.publish(QuestEvent.new("evt_1", QuestEvent.Type.LOCATION_REACHED, FirstDayDemoContent.TARGET_LIBRARY_ID, 1)), "Location event published")
	t.assert_eq(q.state, DomainEnums.QuestState.COMPLETED, "Reaching location completes objective and quest")

	coord.cleanup()
	bus.clear_listeners()


static func _test_quest_duplicate_events_and_invalid_transitions(t: DomainTestAssert) -> void:
	var bus := QuestEventBus.new()
	var coord := QuestRuntimeCoordinator.new()
	var q: Quest = FirstDayDemoContent.build_library_quest()
	coord.initialize([q] as Array[Quest], bus)

	# Cannot advance objective while still AVAILABLE
	t.assert_true(coord.advance_objective(q.id, FirstDayDemoContent.OBJ_LIBRARY_ID).has_code("QUEST_NOT_ACTIVE"), "Cannot advance unaccepted quest")
	# Duplicate event ID ignored
	t.assert_true(bus.publish(QuestEvent.new("dup_evt", QuestEvent.Type.LOCATION_REACHED, "zone_x", 1)), "First event accepted")
	t.assert_false(bus.publish(QuestEvent.new("dup_evt", QuestEvent.Type.LOCATION_REACHED, "zone_x", 1)), "Duplicate event_id rejected")

	coord.cleanup()
	bus.clear_listeners()


static func _test_demo_first_response_accept_complete(t: DomainTestAssert) -> void:
	var demo := FirstDayDemoScene.new()
	t.assert_true(demo.initialize().is_valid(), "Demo initialized cleanly")

	# Move player near Rahim (spawned at 2, 0, -2)
	demo.session.player.position = Vector3(1.0, 0.0, -2.0)
	t.assert_true(demo.interact_with_nearest_npc().is_valid(), "Player interacts with Rahim")
	t.assert_eq(demo.dialogue_runtime.current_node.node_id, FirstDayDemoContent.NODE_INTRO_ID, "Intro dialogue displayed")

	# Select response 1 -> welcome node + quest offered
	t.assert_true(demo.choose_dialogue_option(FirstDayDemoContent.OPT_FIRST_DAY_ID).is_valid(), "Selected first day response")
	t.assert_eq(demo.get_last_offered_quest_id(), FirstDayDemoContent.QUEST_LIBRARY_ID, "Library quest offered on response 1")

	# Accept quest -> ACTIVE
	t.assert_true(demo.accept_quest().is_valid(), "Player accepts Find the Library quest")
	t.assert_eq(demo.quest_coordinator.get_quest(FirstDayDemoContent.QUEST_LIBRARY_ID).state, DomainEnums.QuestState.ACTIVE, "Demo quest is ACTIVE")

	# Reach library -> COMPLETED
	t.assert_true(demo.check_library_proximity(FirstDayDemoContent.DEFAULT_LIBRARY_POSITION), "Reaching library triggers quest event")
	t.assert_eq(demo.quest_coordinator.get_quest(FirstDayDemoContent.QUEST_LIBRARY_ID).state, DomainEnums.QuestState.COMPLETED, "Demo quest COMPLETED")

	demo.cleanup()
	demo.free()


static func _test_demo_first_response_decline(t: DomainTestAssert) -> void:
	var demo := FirstDayDemoScene.new()
	demo.initialize()
	demo.session.player.position = Vector3(1.0, 0.0, -2.0)
	demo.interact_with_nearest_npc()
	demo.choose_dialogue_option(FirstDayDemoContent.OPT_FIRST_DAY_ID)
	t.assert_true(demo.decline_quest().is_valid(), "Player declines quest offer")
	t.assert_eq(demo.quest_coordinator.get_quest(FirstDayDemoContent.QUEST_LIBRARY_ID).state, DomainEnums.QuestState.AVAILABLE, "Declined quest stays unaccepted (AVAILABLE)")
	t.assert_true(demo.quest_coordinator.is_quest_declined(FirstDayDemoContent.QUEST_LIBRARY_ID), "Quest recorded as declined")
	demo.cleanup()
	demo.free()


static func _test_demo_second_response_no_quest_offer(t: DomainTestAssert) -> void:
	var demo := FirstDayDemoScene.new()
	demo.initialize()
	demo.session.player.position = Vector3(1.0, 0.0, -2.0)
	demo.interact_with_nearest_npc()
	t.assert_true(demo.choose_dialogue_option(FirstDayDemoContent.OPT_ALREADY_STUDY_ID).is_valid(), "Selected already-study response")
	t.assert_eq(demo.dialogue_runtime.current_node.node_id, FirstDayDemoContent.NODE_RETURNING_ID, "Alternate short dialogue shown")
	t.assert_eq(demo.get_last_offered_quest_id(), "", "Second response does NOT offer introductory quest")
	demo.cleanup()
	demo.free()
