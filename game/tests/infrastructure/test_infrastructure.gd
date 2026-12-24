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
	_test_interrupted_write_recovery(t, base)
	_test_repositories_and_duplicate_reward_after_reload(t, base)
	_test_campus_store_validation_and_rollback(t, base)

	_cleanup_dir(base)


static func _test_res_path_rejected(t: DomainTestAssert) -> void:
	var store := LocalSaveStore.new("res://forbidden_save.json")
	t.assert_true(store.persist().has_code("SAVE_FORBIDDEN_PATH"), "Writing to res:// is forbidden")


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

	# Store academic exam/GPA metadata separately from RPG XP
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

	# Reload in a brand new LocalSaveStore instance
	var reloaded := LocalSaveStore.new(path)
	t.assert_true(reloaded.load_document().is_valid(), "Saved file reloads cleanly")
	t.assert_false(reloaded.loaded_from_backup, "Primary save used on clean reload")
	var reloaded_player: Player = FileSystemPlayerRepository.new(reloaded).find_by_id("player_01")
	t.assert_not_null(reloaded_player, "Player loaded from disk")
	t.assert_eq(reloaded_player.rpg_xp, 75, "RPG XP preserved")
	t.assert_eq(reloaded_player.inventory.get_quantity("notebook"), 3, "Inventory preserved")
	t.assert_approx(float((reloaded.document["academics"] as Dictionary)["gpa"]), 5.0, 0.001, "GPA preserved separately from XP")


static func _test_migrations_and_future_version(t: DomainTestAssert, base: String) -> void:
	var v1_raw: Dictionary = {
		"schema_version": 1,
		"players": {},
	}
	var mig: Dictionary = SaveMigrator.migrate_to_current(v1_raw)
	t.assert_true(bool(mig["ok"]), "v1 migrates to v2")
	var v2: Dictionary = mig["data"] as Dictionary
	t.assert_eq(int(v2["schema_version"]), SaveMigrator.CURRENT_SCHEMA_VERSION, "Migrated version is current")
	t.assert_true(v2.has("achievements") and v2.has("installed_campus_versions"), "v2 adds missing fields")

	var future_path: String = "%s/future.json" % base
	_write_raw(future_path, JSON.stringify({"schema_version": 99}))
	var future_store := LocalSaveStore.new(future_path)
	t.assert_true(future_store.load_document().has_code("SAVE_UNSUPPORTED_FUTURE_VERSION"), "Unsupported future save version rejected")


static func _test_corrupted_save_and_backup_recovery(t: DomainTestAssert, base: String) -> void:
	var path: String = "%s/corrupt.json" % base
	var store := LocalSaveStore.new(path)
	var player := Player.new("player_01", "Rafi", CampusId.hatem_ali_college(), "main_gate")
	FileSystemPlayerRepository.new(store).save(player)
	# Second save rotates first save into .bak.1
	player.add_rpg_xp(50)
	FileSystemPlayerRepository.new(store).save(player)

	# Corrupt primary file
	_write_raw(path, "{ invalid json !!!")

	var recover := LocalSaveStore.new(path)
	t.assert_true(recover.load_document().is_valid(), "Recovers from backup when primary save corrupted")
	t.assert_true(recover.loaded_from_backup, "Reports loaded_from_backup = true")
	t.assert_not_null(FileSystemPlayerRepository.new(recover).find_by_id("player_01"), "Backup contains valid player")


static func _test_interrupted_write_recovery(t: DomainTestAssert, base: String) -> void:
	var path: String = "%s/interrupted.json" % base
	var fs := AtomicFileStore.new(2)
	var store := LocalSaveStore.new(path, fs)
	var p := Player.new("player_01", "Rafi", CampusId.hatem_ali_college(), "main_gate")
	t.assert_true(FileSystemPlayerRepository.new(store).save(p).is_valid(), "Initial save succeeds")

	# Inject interrupted temp write
	fs.inject_fail_stage = "write_tmp"
	p.add_rpg_xp(999)
	t.assert_false(FileSystemPlayerRepository.new(store).save(p).is_valid(), "Interrupted write fails cleanly")

	# Reload must preserve previous intact save
	var check := LocalSaveStore.new(path)
	t.assert_true(check.load_document().is_valid(), "Previous intact save still readable after failed temp write")
	t.assert_eq(FileSystemPlayerRepository.new(check).find_by_id("player_01").rpg_xp, 0, "Interrupted write did not corrupt XP")


static func _test_repositories_and_duplicate_reward_after_reload(t: DomainTestAssert, base: String) -> void:
	var path: String = "%s/quests_reload.json" % base
	var store := LocalSaveStore.new(path)
	var player_repo := FileSystemPlayerRepository.new(store)
	var quest_repo := FileSystemQuestRepository.new(store)
	var npc_repo := FileSystemNpcRepository.new(store)
	var cid: CampusId = CampusId.hatem_ali_college()

	var player := Player.new("player_01", "Rafi", cid, "main_gate")
	player_repo.save(player)

	var obj := QuestObjective.new("obj_1", LocalizedText.new("Enter gate"), 1, 1)
	var quest := Quest.new("quest_first", cid, LocalizedText.new("Welcome"), DomainEnums.QuestState.ACTIVE, [] as Array[String], [obj] as Array[QuestObjective], 200)
	quest_repo.save(quest)

	var rel := Relationship.new("npc_tea_seller", 45)
	npc_repo.save_relationship("player_01", rel)

	var uc := CompleteQuestUseCase.new(player_repo, quest_repo)
	t.assert_true(uc.execute("player_01", "quest_first").success, "Quest completes and saves")

	# Simulate full application restart
	var restarted := LocalSaveStore.new(path)
	t.assert_true(restarted.load_document().is_valid(), "Restarted store loads")
	var r_player_repo := FileSystemPlayerRepository.new(restarted)
	var r_quest_repo := FileSystemQuestRepository.new(restarted)
	var r_npc_repo := FileSystemNpcRepository.new(restarted)

	t.assert_eq(r_player_repo.find_by_id("player_01").rpg_xp, 200, "XP survived restart")
	t.assert_eq(r_npc_repo.get_relationship("player_01", "npc_tea_seller").affinity, 45, "Relationship survived restart")

	var dup := CompleteQuestUseCase.new(r_player_repo, r_quest_repo).execute("player_01", "quest_first")
	t.assert_true(dup.has_error_code("QUEST_ALREADY_COMPLETED"), "Duplicate completion rejected after restart")
	t.assert_eq(r_player_repo.find_by_id("player_01").rpg_xp, 200, "No duplicate XP awarded after restart")


static func _test_campus_store_validation_and_rollback(t: DomainTestAssert, base: String) -> void:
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

	# Stage v0.2.0 and inject activation failure -> previous v0.1.0 preserved
	DirAccess.make_dir_recursive_absolute("%s/scenes" % staging)
	_write_raw(scene_path, scene_content)
	store.inject_fail_activate = true
	var fail_act: ValidationResult = store.activate_staged_package(valid_manifest)
	t.assert_true(fail_act.has_code("PACKAGE_ACTIVATE_FAILED"), "Activation failure reported")
	t.assert_true(FileAccess.file_exists("%s/scenes/campus_entry.tscn" % store.get_active_dir(cid)), "Previous known-good campus preserved after rollback")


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
