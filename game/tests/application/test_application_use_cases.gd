class_name TestApplicationUseCases
extends RefCounted
## Unit tests for EnterCampus, InteractWithNpc, ChooseDialogue, and CompleteQuest use cases.


static func run_all(t: DomainTestAssert) -> void:
	_test_enter_campus(t)
	_test_interact_with_npc(t)
	_test_choose_dialogue(t)
	_test_complete_quest(t)


static func _make_hatem_ali_campus() -> Campus:
	return Campus.new(
		CampusId.hatem_ali_college(),
		LocalizedText.new("Government Syed Hatem Ali College", "সরকারি সৈয়দ হাতেম আলী কলেজ"),
		SemanticVersion.new(0, 1, 0),
		"main_gate",
		["main_gate", "academic_block"] as Array[String]
	)


static func _test_enter_campus(t: DomainTestAssert) -> void:
	var campus_repo := FakeCampusRepository.new()
	var player_repo := FakePlayerRepository.new()
	var campus: Campus = _make_hatem_ali_campus()
	campus_repo.register(campus, true)
	var player := Player.new("player_01", "Rafi", CampusId.hatem_ali_college(), "main_gate")
	player_repo.register(player)

	var uc := EnterCampusUseCase.new(campus_repo, player_repo)

	var missing_player: UseCaseResult = uc.execute("unknown_player", campus.id)
	t.assert_true(missing_player.has_error_code("PLAYER_NOT_FOUND"), "Missing player rejected")

	var missing_campus: UseCaseResult = uc.execute("player_01", CampusId.new("bd.dhaka.missing_college"))
	t.assert_true(missing_campus.has_error_code("CAMPUS_UNAVAILABLE"), "Unavailable campus rejected")

	var bad_zone: UseCaseResult = uc.execute("player_01", campus.id, "secret_rooftop")
	t.assert_true(bad_zone.has_error_code("CAMPUS_ZONE_NOT_FOUND"), "Unknown zone rejected")

	player_repo.fail_next_save = true
	var save_fail: UseCaseResult = uc.execute("player_01", campus.id, "academic_block")
	t.assert_true(save_fail.has_error_code("STORAGE_WRITE_FAILED"), "Save failure propagated")
	t.assert_eq(player.current_zone_id, "main_gate", "Player zone rolled back on save failure")

	var ok_res: UseCaseResult = uc.execute("player_01", campus.id, "academic_block")
	t.assert_true(ok_res.success, "Valid campus entry succeeds")
	t.assert_eq(player.current_zone_id, "academic_block", "Player moved to requested zone")


static func _test_interact_with_npc(t: DomainTestAssert) -> void:
	var player_repo := FakePlayerRepository.new()
	var npc_repo := FakeNpcRepository.new()
	var dialogue_repo := FakeDialogueRepository.new()
	var active_cid: CampusId = CampusId.hatem_ali_college()
	var other_cid := CampusId.new("bd.dhaka.other_college")

	player_repo.register(Player.new("player_01", "Rafi", active_cid, "main_gate"))
	var local_npc := Npc.new("npc_teacher", active_cid, LocalizedText.new("Mr. Rahman"), DomainEnums.NpcRole.TEACHER, "academic_block")
	npc_repo.register_npc(local_npc)

	var foreign_npc := Npc.new("npc_foreign", other_cid, LocalizedText.new("Guest"), DomainEnums.NpcRole.VISITOR)
	npc_repo.register_npc(foreign_npc, active_cid.value)

	var intro_node := DialogueNode.new("node_intro", "npc_teacher", LocalizedText.new("Welcome!"))
	dialogue_repo.register(active_cid, intro_node)

	var uc := InteractWithNpcUseCase.new(player_repo, npc_repo, dialogue_repo)

	var wrong_campus: UseCaseResult = uc.execute("player_01", "npc_foreign")
	t.assert_true(wrong_campus.has_error_code("NPC_WRONG_CAMPUS"), "NPC from another campus rejected")

	var ok_res: UseCaseResult = uc.execute("player_01", "npc_teacher", "node_intro")
	t.assert_true(ok_res.success, "Valid NPC interaction succeeds")
	t.assert_not_null(ok_res.data["dialogue_node"], "Entry dialogue node resolved")


static func _test_choose_dialogue(t: DomainTestAssert) -> void:
	var player_repo := FakePlayerRepository.new()
	var npc_repo := FakeNpcRepository.new()
	var dialogue_repo := FakeDialogueRepository.new()
	var cid: CampusId = CampusId.hatem_ali_college()

	var player := Player.new("player_01", "Rafi", cid, "main_gate")
	player_repo.register(player)
	npc_repo.save_relationship("player_01", Relationship.new("npc_teacher", 20))

	var opt_locked := DialogueOption.new("opt_notes", LocalizedText.new("Ask for notes"), "node_end", "id_card", 10, 5)
	var opt_open := DialogueOption.new("opt_greet", LocalizedText.new("Greet"), "node_end", "", 0, 10)
	var opt_broken_next := DialogueOption.new("opt_broken", LocalizedText.new("Broken branch"), "node_missing", "", 0, 15)
	var node_start := DialogueNode.new(
		"node_start",
		"npc_teacher",
		LocalizedText.new("Hello"),
		[opt_locked, opt_open, opt_broken_next] as Array[DialogueOption]
	)
	var node_end := DialogueNode.new("node_end", "npc_teacher", LocalizedText.new("See you!"))
	dialogue_repo.register(cid, node_start)
	dialogue_repo.register(cid, node_end)

	var uc := ChooseDialogueUseCase.new(player_repo, npc_repo, dialogue_repo)

	var missing_item: UseCaseResult = uc.execute("player_01", "node_start", "opt_notes")
	t.assert_true(missing_item.has_error_code("DIALOGUE_OPTION_UNAVAILABLE"), "Option unavailable without required item")

	var bad_opt: UseCaseResult = uc.execute("player_01", "node_start", "opt_missing")
	t.assert_true(bad_opt.has_error_code("DIALOGUE_OPTION_NOT_FOUND"), "Missing option rejected")

	# Regression test: missing next node must NOT persist relationship mutation
	var broken_next: UseCaseResult = uc.execute("player_01", "node_start", "opt_broken")
	t.assert_true(broken_next.has_error_code("DIALOGUE_NEXT_NODE_NOT_FOUND"), "Missing next node rejected")
	t.assert_eq(npc_repo.get_relationship("player_01", "npc_teacher").affinity, 20, "Affinity unchanged when next node missing")

	# Save failure rollback
	npc_repo.fail_next_relationship_save = true
	var save_fail: UseCaseResult = uc.execute("player_01", "node_start", "opt_greet")
	t.assert_true(save_fail.has_error_code("STORAGE_WRITE_FAILED"), "Relationship save failure propagated")
	t.assert_eq(npc_repo.get_relationship("player_01", "npc_teacher").affinity, 20, "Affinity rolled back on save failure")

	# Success after adding required item
	player.inventory.add_item("id_card", 1)
	var ok_res: UseCaseResult = uc.execute("player_01", "node_start", "opt_notes")
	t.assert_true(ok_res.success, "Option succeeds once item requirement is met")
	t.assert_eq(npc_repo.get_relationship("player_01", "npc_teacher").affinity, 25, "Affinity updated by option delta")


static func _test_complete_quest(t: DomainTestAssert) -> void:
	var player_repo := FakePlayerRepository.new()
	var quest_repo := FakeQuestRepository.new()
	var cid: CampusId = CampusId.hatem_ali_college()

	var player := Player.new("player_01", "Rafi", cid, "main_gate")
	player_repo.register(player)

	var obj := QuestObjective.new("obj_1", LocalizedText.new("Visit classroom"), 1, 0)
	var quest := Quest.new(
		"quest_main",
		cid,
		LocalizedText.new("First Class"),
		DomainEnums.QuestState.ACTIVE,
		["quest_prereq"] as Array[String],
		[obj] as Array[QuestObjective],
		150
	)
	quest_repo.register(quest)

	var uc := CompleteQuestUseCase.new(player_repo, quest_repo)

	var prereq_fail: UseCaseResult = uc.execute("player_01", "quest_main")
	t.assert_true(prereq_fail.has_error_code("QUEST_PREREQUISITES_UNMET"), "Missing prerequisite blocks completion")

	quest_repo.mark_completed("player_01", cid, "quest_prereq")
	var obj_fail: UseCaseResult = uc.execute("player_01", "quest_main")
	t.assert_true(obj_fail.has_error_code("QUEST_OBJECTIVES_INCOMPLETE"), "Incomplete objective blocks completion")

	obj.advance(1)

	# Failure injection 1: mark_completed fails
	quest_repo.fail_next_mark = true
	var mark_fail: UseCaseResult = uc.execute("player_01", "quest_main")
	t.assert_true(mark_fail.has_error_code("STORAGE_WRITE_FAILED"), "mark_completed failure propagated")
	t.assert_eq(quest.state, DomainEnums.QuestState.ACTIVE, "Quest state rolled back on mark failure")
	t.assert_eq(player.rpg_xp, 0, "XP not awarded on mark failure")

	# Failure injection 2: quest_repo.save fails -> completion mark rolled back
	quest_repo.fail_next_save = true
	var q_save_fail: UseCaseResult = uc.execute("player_01", "quest_main")
	t.assert_true(q_save_fail.has_error_code("STORAGE_WRITE_FAILED"), "quest save failure propagated")
	t.assert_false(quest_repo.get_completed_quest_ids("player_01", cid).has("quest_main"), "Completion mark rolled back on quest save failure")
	t.assert_eq(quest.state, DomainEnums.QuestState.ACTIVE, "Quest state rolled back on quest save failure")
	t.assert_eq(player.rpg_xp, 0, "XP not awarded on quest save failure")

	# Failure injection 3: player_repo.save fails -> mark, quest state, and XP all rolled back
	player_repo.fail_next_save = true
	var p_save_fail: UseCaseResult = uc.execute("player_01", "quest_main")
	t.assert_true(p_save_fail.has_error_code("STORAGE_WRITE_FAILED"), "player save failure propagated")
	t.assert_false(quest_repo.get_completed_quest_ids("player_01", cid).has("quest_main"), "Completion mark rolled back on player save failure")
	t.assert_eq(quest.state, DomainEnums.QuestState.ACTIVE, "Quest state rolled back on player save failure")
	t.assert_eq(player.rpg_xp, 0, "XP rolled back on player save failure")

	# Retry succeeds and grants reward exactly once
	var ok_res: UseCaseResult = uc.execute("player_01", "quest_main")
	t.assert_true(ok_res.success, "Retry after failures succeeds")
	t.assert_eq(quest.state, DomainEnums.QuestState.COMPLETED, "Quest state transitioned to COMPLETED")
	t.assert_eq(player.rpg_xp, 150, "RPG XP granted once")

	# Duplicate completion prevention
	var dup_res: UseCaseResult = uc.execute("player_01", "quest_main")
	t.assert_true(dup_res.has_error_code("QUEST_ALREADY_COMPLETED"), "Duplicate completion prevented")
	t.assert_eq(player.rpg_xp, 150, "RPG XP not granted a second time")
