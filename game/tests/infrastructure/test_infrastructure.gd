class_name TestInfrastructure
extends RefCounted
## Zero-dependency Infrastructure Layer tests using isolated user:// temp directories.


static func run_all(t: DomainTestAssert) -> void:
	var base: String = "user://_test_infra_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(base)

	_test_res_path_rejected(t)
	_test_missing_save_and_round_trip(t, base)
	_test_migrations_and_future_version(t, base)
	_test_corrupted_save_and_backup_recovery(t, base)
	_test_interrupted_write_and_rotation_failures(t, base)
	_test_repositories_and_duplicate_reward_after_reload(t, base)
	_test_journaled_quest_transaction_crash_recovery(t, base)
	_test_campus_store_validation_and_crash_recovery(t, base)

	_cleanup_dir(base)


static func _test_res_path_rejected(t: DomainTestAssert) -> void:
	var store := LocalSaveStore.new("res://forbidden_save.json")
	t.assert_true(store.persist().has_code("SAVE_FORBIDDEN_PATH"), "Writing to res:// is forbidden")
	var absolute_store := LocalSaveStore.new("/tmp/campusverse-forbidden.json")
	t.assert_true(absolute_store.persist().has_code("SAVE_FORBIDDEN_PATH"), "Absolute paths are forbidden")
	var traversal_store := LocalSaveStore.new("user://saves/../escape.json")
	t.assert_true(traversal_store.persist().has_code("SAVE_FORBIDDEN_PATH"), "Traversal paths are forbidden")


static func _test_missing_save_and_round_trip(t: DomainTestAssert, base: String) -> void:
	var path: String = "%s/round_trip.json" % base
	var store := LocalSaveStore.new(path)
	t.assert_true(store.load_document().is_valid(), "Missing save loads cleanly")
	t.assert_true(store.is_missing_save, "Missing save flag is set")

	var player := Player.new("player_01", "Rafi", CampusId.hatem_ali_college(), "main_gate")
	player.inventory.add_item("notebook", 3)
	player.add_rpg_xp(75)
	var player_repo := FileSystemPlayerRepository.new(store)
	t.assert_true(player_repo.save(player).is_valid(), "Player saves successfully")

	var exam := ExamResult.new("exam_1", "subj_ict", 82.0, 100.0, 5.0)
	var att := AttendanceRecord.new("subj_ict", 10, 9)
	store.document["academics"] = {
		"subjects": {},
		"attendance": {"subj_ict": SaveSerializer.serialize_attendance(att)},
		"exam_results": [SaveSerializer.serialize_exam_result(exam)],
		"gpa": 5.0,
	}
	store.document["achievements"] = ["first_day"]
	store.document["installed_campus_versions"] = {CampusId.HATEM_ALI_COLLEGE_ID: "0.1.0"}
	t.assert_true(store.persist().is_valid(), "Full save persists")

	var reloaded := LocalSaveStore.new(path)
	t.assert_true(reloaded.load_document().is_valid(), "Saved file reloads cleanly")
	t.assert_false(reloaded.loaded_from_backup, "Primary save used on clean reload")
	var reloaded_player: Player = FileSystemPlayerRepository.new(reloaded).find_by_id("player_01")
	t.assert_not_null(reloaded_player, "Player loaded from disk")
	t.assert_eq(reloaded_player.rpg_xp, 75, "RPG XP preserved")
	t.assert_eq(reloaded_player.inventory.get_quantity("notebook"), 3, "Inventory preserved")
	t.assert_approx(float((reloaded.document["academics"] as Dictionary)["gpa"]), 5.0, 0.001, "GPA preserved separately from XP")


static func _test_migrations_and_future_version(t: DomainTestAssert, base: String) -> void:
	var v1_raw: Dictionary = {"schema_version": 1, "players": {}}
	var mig: Dictionary = SaveMigrator.migrate_to_current(v1_raw)
	t.assert_true(bool(mig["ok"]), "v1 migrates to v2")
	var v2: Dictionary = mig["data"] as Dictionary
	t.assert_eq(int(v2["schema_version"]), SaveMigrator.CURRENT_SCHEMA_VERSION, "Migrated version is current")
	t.assert_true(v2.has("pending_transactions") and v2.has("applied_tx_ids"), "v2 adds journal fields")

	var future_path: String = "%s/future.json" % base
	_write_raw(future_path, JSON.stringify({"schema_version": 99}))
	var future_store := LocalSaveStore.new(future_path)
	t.assert_true(future_store.load_document().has_code("SAVE_UNSUPPORTED_FUTURE_VERSION"), "Unsupported future save version rejected")


static func _test_corrupted_save_and_backup_recovery(t: DomainTestAssert, base: String) -> void:
	var path: String = "%s/corrupt.json" % base
	var store := LocalSaveStore.new(path)
	var player := Player.new("player_01", "Rafi", CampusId.hatem_ali_college(), "main_gate")
	FileSystemPlayerRepository.new(store).save(player)
	player.add_rpg_xp(50)
	FileSystemPlayerRepository.new(store).save(player)

	_write_raw(path, "{ invalid json !!!")

	var recover := LocalSaveStore.new(path)
	t.assert_true(recover.load_document().is_valid(), "Recovers from backup when primary save corrupted")
	t.assert_true(recover.loaded_from_backup, "Reports loaded_from_backup = true")
	t.assert_not_null(FileSystemPlayerRepository.new(recover).find_by_id("player_01"), "Backup contains valid player")


static func _test_interrupted_write_and_rotation_failures(t: DomainTestAssert, base: String) -> void:
	var path: String = "%s/interrupted.json" % base
	var fs := AtomicFileStore.new(2)
	var store := LocalSaveStore.new(path, fs)
	var p := Player.new("player_01", "Rafi", CampusId.hatem_ali_college(), "main_gate")
	t.assert_true(FileSystemPlayerRepository.new(store).save(p).is_valid(), "Initial save succeeds")

	# Inject temp write, backup rotation, and promote failures
	for stage: String in ["write_tmp", "rotate_backup", "rename_tmp"]:
		fs.inject_fail_stage = stage
		p.add_rpg_xp(100)
		var res: ValidationResult = FileSystemPlayerRepository.new(store).save(p)
		t.assert_false(res.is_valid(), "Injected %s failure reported" % stage)
		p.rpg_xp -= 100

	var check := LocalSaveStore.new(path)
	t.assert_true(check.load_document().is_valid(), "Previous intact save readable after write/rotate/rename failures")
	t.assert_eq(FileSystemPlayerRepository.new(check).find_by_id("player_01").rpg_xp, 0, "XP unchanged after failed saves")

	# A crash after primary removal must load the verified backup.
	t.assert_true(check.loaded_from_backup, "Backup source is reported when primary is missing")

	var restore_path: String = "%s/restore_failure.json" % base
	var restore_fs := AtomicFileStore.new(2)
	var restore_store := LocalSaveStore.new(restore_path, restore_fs)
	var restore_player := Player.new("restore_player", "Rafi", CampusId.hatem_ali_college(), "main_gate")
	t.assert_true(FileSystemPlayerRepository.new(restore_store).save(restore_player).is_valid(), "Restore test initial save succeeds")
	restore_player.add_rpg_xp(25)
	restore_fs.inject_fail_stage = "restore_backup"
	var restore_failure: ValidationResult = FileSystemPlayerRepository.new(restore_store).save(restore_player)
	t.assert_true(restore_failure.has_code("SAVE_RECOVERY_FAILED"), "Backup restore failure is surfaced")
	var restore_reload := LocalSaveStore.new(restore_path)
	t.assert_true(restore_reload.load_document().is_valid(), "Backup remains loadable after restore failure")
	t.assert_true(restore_reload.loaded_from_backup, "Restore failure reload uses backup")
	t.assert_eq(FileSystemPlayerRepository.new(restore_reload).find_by_id("restore_player").rpg_xp, 0, "Restore failure does not lose previous save")


static func _test_repositories_and_duplicate_reward_after_reload(t: DomainTestAssert, base: String) -> void:
	var path: String = "%s/quests_reload.json" % base
	var store := LocalSaveStore.new(path)
	var player_repo := FileSystemPlayerRepository.new(store)
	var quest_repo := FileSystemQuestRepository.new(store)
	var npc_repo := FileSystemNpcRepository.new(store)
	var tx := FileSystemQuestCompletionTransaction.new(store)
	var cid: CampusId = CampusId.hatem_ali_college()

	var player := Player.new("player_01", "Rafi", cid, "main_gate")
	player_repo.save(player)

	var obj := QuestObjective.new("obj_1", LocalizedText.new("Enter gate"), 1, 1)
	var quest := Quest.new("quest_first", cid, LocalizedText.new("Welcome"), DomainEnums.QuestState.ACTIVE, [] as Array[String], [obj] as Array[QuestObjective], 200)
	quest_repo.save(quest)

	var rel := Relationship.new("npc_tea_seller", 45)
	npc_repo.save_relationship("player_01", rel)

	var uc := CompleteQuestUseCase.new(player_repo, quest_repo, tx)
	t.assert_true(uc.execute("player_01", "quest_first").success, "Quest completes via transaction")

	var restarted := LocalSaveStore.new(path)
	t.assert_true(restarted.load_document().is_valid(), "Restarted store loads")
	var r_player_repo := FileSystemPlayerRepository.new(restarted)
	var r_quest_repo := FileSystemQuestRepository.new(restarted)
	var r_npc_repo := FileSystemNpcRepository.new(restarted)
	var r_tx := FileSystemQuestCompletionTransaction.new(restarted)

	t.assert_eq(r_player_repo.find_by_id("player_01").rpg_xp, 200, "XP survived restart")
	t.assert_eq(r_npc_repo.get_relationship("player_01", "npc_tea_seller").affinity, 45, "Relationship survived restart")

	var dup := CompleteQuestUseCase.new(r_player_repo, r_quest_repo, r_tx).execute("player_01", "quest_first")
	t.assert_true(dup.has_error_code("QUEST_ALREADY_COMPLETED"), "Duplicate completion rejected after restart")
	t.assert_eq(r_player_repo.find_by_id("player_01").rpg_xp, 200, "No duplicate XP awarded after restart")


static func _test_journaled_quest_transaction_crash_recovery(t: DomainTestAssert, base: String) -> void:
	var path: String = "%s/tx_crash.json" % base
	var store := LocalSaveStore.new(path)
	var player_repo := FileSystemPlayerRepository.new(store)
	var quest_repo := FileSystemQuestRepository.new(store)
	var tx := FileSystemQuestCompletionTransaction.new(store)
	var cid: CampusId = CampusId.hatem_ali_college()

	player_repo.save(Player.new("player_01", "Rafi", cid, "main_gate"))
	var obj := QuestObjective.new("obj_1", LocalizedText.new("Visit library"), 1, 1)
	quest_repo.save(Quest.new("quest_tx", cid, LocalizedText.new("Library"), DomainEnums.QuestState.ACTIVE, [] as Array[String], [obj] as Array[QuestObjective], 300))

	# Simulate process crash right after persisting the pending transaction journal entry.
	store.inject_tx_fail_stage = "after_journal"
	var interrupted := CompleteQuestUseCase.new(player_repo, quest_repo, tx).execute("player_01", "quest_tx")
	t.assert_false(interrupted.success, "Interrupted transaction reports failure")
	t.assert_true(interrupted.has_error_code("TX_INTERRUPTED_AFTER_JOURNAL"), "Specific interruption code surfaced")

	# Simulate failure during recovery -> must be surfaced, never ignored.
	var fail_recover := LocalSaveStore.new(path)
	fail_recover.inject_tx_fail_stage = "during_recovery"
	t.assert_true(fail_recover.load_document().has_code("TX_RECOVERY_FAILED"), "Recovery failure surfaced explicitly")

	# Now restart cleanly -> startup recovery replays pending journal entry idempotently.
	var recovered := LocalSaveStore.new(path)
	t.assert_true(recovered.load_document().is_valid(), "Fresh store recovers pending journal transaction")
	t.assert_eq(recovered.recovered_tx_count, 1, "Exactly one pending transaction recovered")
	t.assert_eq(FileSystemPlayerRepository.new(recovered).find_by_id("player_01").rpg_xp, 300, "Recovered XP granted once")
	t.assert_eq(FileSystemQuestRepository.new(recovered).find_by_id(cid, "quest_tx").state, DomainEnums.QuestState.COMPLETED, "Recovered quest is COMPLETED")
	t.assert_true(FileSystemQuestRepository.new(recovered).get_completed_quest_ids("player_01", cid).has("quest_tx"), "Recovered completed quest ID recorded")

	# Retry must NOT award XP a second time.
	var retry := CompleteQuestUseCase.new(
		FileSystemPlayerRepository.new(recovered),
		FileSystemQuestRepository.new(recovered),
		FileSystemQuestCompletionTransaction.new(recovered)
	).execute("player_01", "quest_tx")
	t.assert_true(retry.has_error_code("QUEST_ALREADY_COMPLETED"), "Retry blocked after recovery")
	t.assert_eq(FileSystemPlayerRepository.new(recovered).find_by_id("player_01").rpg_xp, 300, "XP not duplicated on retry")

	# A failed final commit write is reconciled from the durable journal.
	var retry_path: String = "%s/tx_commit_failure.json" % base
	var retry_store := LocalSaveStore.new(retry_path)
	var retry_player_repo := FileSystemPlayerRepository.new(retry_store)
	var retry_quest_repo := FileSystemQuestRepository.new(retry_store)
	var retry_cid: CampusId = CampusId.hatem_ali_college()
	retry_player_repo.save(Player.new("player_commit", "Rafi", retry_cid, "main_gate"))
	var retry_obj := QuestObjective.new("obj_commit", LocalizedText.new("Attend class"), 1, 1)
	retry_quest_repo.save(Quest.new("quest_commit", retry_cid, LocalizedText.new("Class"), DomainEnums.QuestState.ACTIVE, [] as Array[String], [retry_obj] as Array[QuestObjective], 125))
	retry_store.inject_tx_fail_stage = "commit_persist"
	var commit_result := CompleteQuestUseCase.new(retry_player_repo, retry_quest_repo, FileSystemQuestCompletionTransaction.new(retry_store)).execute("player_commit", "quest_commit")
	t.assert_true(commit_result.success, "Commit write failure is reconciled through journal replay")
	t.assert_eq(retry_player_repo.find_by_id("player_commit").rpg_xp, 125, "Reconciled transaction grants XP once")
	t.assert_true(retry_quest_repo.get_completed_quest_ids("player_commit", retry_cid).has("quest_commit"), "Reconciled transaction records completed quest")


static func _test_campus_store_validation_and_crash_recovery(t: DomainTestAssert, base: String) -> void:
	var store := InstalledCampusStore.new("%s/packages" % base)
	var cid: CampusId = CampusId.hatem_ali_college()
	var staging: String = store.get_staging_dir(cid)
	DirAccess.make_dir_recursive_absolute("%s/scenes" % staging)

	var scene_content: String = "[gd_scene format=3]\n"
	var scene_path: String = "%s/scenes/campus_entry.tscn" % staging
	_write_raw(scene_path, scene_content)
	var scene_hash: String = FileAccess.get_sha256(scene_path).to_lower()
	var scene_size: int = scene_content.to_utf8_buffer().size()

	var valid_manifest := CampusManifest.new(
		1,
		cid,
		SemanticVersion.new(0, 1, 0),
		SemanticVersion.new(0, 1, 0),
		LocalizedText.new("Government Syed Hatem Ali College"),
		"scenes/campus_entry.tscn",
		[CampusManifestFile.new("scenes/campus_entry.tscn", scene_size, scene_hash)] as Array[CampusManifestFile]
	)
	t.assert_true(store.activate_staged_package(valid_manifest).is_valid(), "Valid staged campus activates")

	# Reject forbidden file type
	var bad_manifest := CampusManifest.new(
		1,
		cid,
		SemanticVersion.new(0, 2, 0),
		SemanticVersion.new(0, 1, 0),
		LocalizedText.new("Bad Campus"),
		"scenes/campus_entry.tscn",
		[CampusManifestFile.new("scripts/evil.gd", 10, "a".repeat(64))] as Array[CampusManifestFile]
	)
	t.assert_false(store.validate_staged_manifest(bad_manifest, staging).is_valid(), "Forbidden script file rejected")

	# Simulate crash right after moving active -> previous, before staging -> active
	DirAccess.make_dir_recursive_absolute("%s/scenes" % staging)
	_write_raw(scene_path, scene_content)
	store.inject_fail_stage = "after_backup_move"
	var crash_res: ValidationResult = store.activate_staged_package(valid_manifest)
	t.assert_true(crash_res.has_code("PACKAGE_INTERRUPTED_AFTER_BACKUP"), "Interrupted activation after backup move reported")

	# Failed restore surfaced explicitly
	store.inject_fail_stage = "during_restore"
	t.assert_true(store.recover_interrupted_activation(cid).has_code("PACKAGE_RECOVERY_FAILED"), "Failed startup restore surfaced explicitly")

	# Clean startup recovery restores previous active package
	t.assert_true(store.recover_interrupted_activation(cid).is_valid(), "Startup recovery restores interrupted campus package")
	t.assert_true(FileAccess.file_exists("%s/scenes/campus_entry.tscn" % store.get_active_dir(cid)), "Previous known-good campus restored and intact")


	# Initial installation interrupted before staging -> active promotion has no
	# previous package to restore. Startup must surface this state, not claim success.
	var first_install := InstalledCampusStore.new("%s/first_install_packages" % base)
	var first_stage: String = first_install.get_staging_dir(cid)
	DirAccess.make_dir_recursive_absolute("%s/scenes" % first_stage)
	_write_raw("%s/scenes/campus_entry.tscn" % first_stage, scene_content)
	first_install.inject_fail_stage = "after_backup_move"
	var first_res: ValidationResult = first_install.activate_staged_package(valid_manifest)
	t.assert_true(first_res.has_code("PACKAGE_INTERRUPTED_AFTER_BACKUP"), "Initial activation interruption is surfaced")
	var first_recovery: ValidationResult = first_install.recover_interrupted_activation(cid)
	t.assert_true(first_recovery.has_code("PACKAGE_RECOVERY_NO_PREVIOUS"), "Interrupted first install cannot report successful recovery")
	t.assert_false(DirAccess.dir_exists_absolute(first_install.get_active_dir(cid)), "Interrupted first install has no false active package")
	t.assert_true(DirAccess.dir_exists_absolute(first_stage), "Interrupted staging package is retained for retry")


static func _write_raw(path: String, content: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(content)
		f.flush()
		f.close()


static func _cleanup_dir(dir_path: String) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var item: String = dir.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var child: String = "%s/%s" % [dir_path, item]
			if dir.current_is_dir():
				_cleanup_dir(child)
			else:
				DirAccess.remove_absolute(child)
		item = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(dir_path)
