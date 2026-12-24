class_name TestContentRuntime
extends RefCounted
## Zero-dependency tests for Campus Content Runtime & Package Loader.


static func run_all(t: DomainTestAssert) -> void:
	var base: String = "user://_test_content_runtime_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(base)

	_test_manifest_parser_validation(t)
	_test_multi_campus_discovery_and_errors(t, base)
	_test_loader_bundle_and_repositories(t, base)
	_test_discovery_recovers_interrupted_activation(t, base)

	_cleanup_dir(base)


static func _test_manifest_parser_validation(t: DomainTestAssert) -> void:
	var client_ver := SemanticVersion.new(0, 1, 0)
	var valid_hash: String = "a".repeat(64)

	var valid_json: String = JSON.stringify({
		"schema_version": 1,
		"campus_id": CampusId.HATEM_ALI_COLLEGE_ID,
		"package_version": "0.1.0",
		"minimum_client_version": "0.1.0",
		"display_name": {"en": "Government Syed Hatem Ali College", "bn": "সরকারি সৈয়দ হাতেম আলী কলেজ"},
		"entry_scene": "scenes/campus_entry.tscn",
		"files": [{"path": "scenes/campus_entry.tscn", "size_bytes": 120, "sha256": valid_hash}],
	})
	var ok_res: Dictionary = CampusManifestParser.parse_json_text(valid_json, client_ver)
	t.assert_true(bool(ok_res["ok"]), "Valid manifest JSON parses cleanly")
	t.assert_not_null(ok_res["manifest"], "Parsed manifest returned")

	# Missing required field
	var missing_field_json: String = JSON.stringify({"schema_version": 1, "campus_id": "bd.barishal.test"})
	var mf_res: Dictionary = CampusManifestParser.parse_json_text(missing_field_json, client_ver)
	t.assert_true((mf_res["errors"] as ValidationResult).has_code("MANIFEST_MISSING_FIELD"), "Missing required fields caught")

	# Unknown field rejected
	var unknown_json: String = JSON.stringify({
		"schema_version": 1,
		"campus_id": "bd.barishal.test_campus",
		"package_version": "0.1.0",
		"minimum_client_version": "0.1.0",
		"entry_scene": "scenes/entry.tscn",
		"files": [{"path": "scenes/entry.tscn", "size_bytes": 10, "sha256": valid_hash}],
		"extra_evil_field": true,
	})
	var unk_res: Dictionary = CampusManifestParser.parse_json_text(unknown_json, client_ver)
	t.assert_true((unk_res["errors"] as ValidationResult).has_code("MANIFEST_UNKNOWN_FIELD"), "Unknown manifest field rejected")

	# Unsupported schema version
	var bad_schema: String = JSON.stringify({
		"schema_version": 2,
		"campus_id": "bd.barishal.test_campus",
		"package_version": "0.1.0",
		"minimum_client_version": "0.1.0",
		"entry_scene": "scenes/entry.tscn",
		"files": [{"path": "scenes/entry.tscn", "size_bytes": 10, "sha256": valid_hash}],
	})
	var sch_res: Dictionary = CampusManifestParser.parse_json_text(bad_schema, client_ver)
	t.assert_true((sch_res["errors"] as ValidationResult).has_code("MANIFEST_UNSUPPORTED_SCHEMA"), "Unsupported schema version rejected")

	# Incompatible client version
	var future_client: String = JSON.stringify({
		"schema_version": 1,
		"campus_id": "bd.barishal.test_campus",
		"package_version": "0.2.0",
		"minimum_client_version": "2.0.0",
		"entry_scene": "scenes/entry.tscn",
		"files": [{"path": "scenes/entry.tscn", "size_bytes": 10, "sha256": valid_hash}],
	})
	var inc_res: Dictionary = CampusManifestParser.parse_json_text(future_client, client_ver)
	t.assert_true((inc_res["errors"] as ValidationResult).has_code("MANIFEST_CLIENT_INCOMPATIBLE"), "Incompatible client version rejected")

	# Duplicate normalized paths
	var dup_norm: String = JSON.stringify({
		"schema_version": 1,
		"campus_id": "bd.barishal.test_campus",
		"package_version": "0.1.0",
		"minimum_client_version": "0.1.0",
		"entry_scene": "scenes/entry.tscn",
		"files": [
			{"path": "scenes/entry.tscn", "size_bytes": 10, "sha256": valid_hash},
			{"path": "scenes/./entry.tscn", "size_bytes": 10, "sha256": valid_hash},
		],
	})
	var dup_res: Dictionary = CampusManifestParser.parse_json_text(dup_norm, client_ver)
	t.assert_true((dup_res["errors"] as ValidationResult).has_code("MANIFEST_DUPLICATE_NORMALIZED_PATH"), "Duplicate normalized path rejected")

	# Path traversal, absolute path, forbidden script & native library
	var unsafe_files: String = JSON.stringify({
		"schema_version": 1,
		"campus_id": "bd.barishal.test_campus",
		"package_version": "0.1.0",
		"minimum_client_version": "0.1.0",
		"entry_scene": "scenes/entry.tscn",
		"files": [
			{"path": "scenes/entry.tscn", "size_bytes": 10, "sha256": valid_hash},
			{"path": "../escape.txt", "size_bytes": 10, "sha256": valid_hash},
			{"path": "/abs/file.txt", "size_bytes": 10, "sha256": valid_hash},
			{"path": "scripts/bad.gd", "size_bytes": 10, "sha256": valid_hash},
			{"path": "bin/libhack.so", "size_bytes": 10, "sha256": valid_hash},
		],
	})
	var unsafe_res: Dictionary = CampusManifestParser.parse_json_text(unsafe_files, client_ver)
	var unsafe_errs: ValidationResult = unsafe_res["errors"] as ValidationResult
	t.assert_true(unsafe_errs.has_code("MANIFEST_FILE_UNSAFE_PATH"), "Traversal/absolute paths rejected")
	t.assert_true(unsafe_errs.has_code("MANIFEST_FILE_FORBIDDEN_TYPE"), "Forbidden script/native libraries rejected")


static func _test_multi_campus_discovery_and_errors(t: DomainTestAssert, base: String) -> void:
	var store := InstalledCampusStore.new("%s/discovery" % base)
	var client_ver := SemanticVersion.new(0, 2, 0)
	var discovery := InstalledCampusDiscovery.new(store, client_ver)

	# Campus 1: valid Hatem Ali College
	var cid1: CampusId = CampusId.hatem_ali_college()
	_write_sample_package("%s/active/%s" % [store.base_dir, cid1.value], cid1.value, "0.1.0", "0.1.0", "Government Syed Hatem Ali College")

	# Campus 2: valid second campus
	var cid2 := CampusId.new("bd.barishal.demo_college")
	_write_sample_package("%s/active/%s" % [store.base_dir, cid2.value], cid2.value, "0.2.0", "0.1.0", "Demo College")

	# Campus 3: incompatible version
	var cid3 := CampusId.new("bd.dhaka.future_college")
	_write_sample_package("%s/active/%s" % [store.base_dir, cid3.value], cid3.value, "1.0.0", "9.0.0", "Future College")

	# Campus 4: duplicate campus_id inside mismatched folder name
	_write_sample_package("%s/active/bd.barishal.duplicate_slot" % store.base_dir, cid2.value, "0.2.0", "0.1.0", "Duplicate Demo")

	# Campus 5: corrupted hash
	var cid5 := CampusId.new("bd.khulna.bad_hash_college")
	var dir5: String = "%s/active/%s" % [store.base_dir, cid5.value]
	_write_sample_package(dir5, cid5.value, "0.1.0", "0.1.0", "Bad Hash College")
	_write_raw("%s/scenes/campus_entry.tscn" % dir5, "[gd_scene format=3]\n; tampered")

	var found: Array[InstalledCampusInfo] = discovery.discover_all()
	t.assert_eq(found.size(), 5, "Discovers all 5 campus folders offline")
	t.assert_not_null(discovery.find_ready(cid1), "Hatem Ali College is READY")
	t.assert_not_null(discovery.find_ready(cid2), "Second campus is READY")
	t.assert_null(discovery.find_ready(cid3), "Incompatible campus is not READY")
	t.assert_null(discovery.find_ready(cid5), "Tampered hash campus is not READY")

	var saw_incompat: bool = false
	var saw_dup: bool = false
	var saw_corrupt: bool = false
	for info: InstalledCampusInfo in found:
		if info.status == InstalledCampusInfo.Status.INCOMPATIBLE_VERSION:
			saw_incompat = true
		elif info.status == InstalledCampusInfo.Status.DUPLICATE_ID:
			saw_dup = true
		elif info.campus_id != null and info.campus_id.equals(cid5) and info.status == InstalledCampusInfo.Status.CORRUPTED:
			saw_corrupt = true
	t.assert_true(saw_incompat, "Incompatible status detected")
	t.assert_true(saw_dup, "Duplicate campus ID detected")
	t.assert_true(saw_corrupt, "Hash-tampered campus flagged CORRUPTED")


static func _test_loader_bundle_and_repositories(t: DomainTestAssert, base: String) -> void:
	var store := InstalledCampusStore.new("%s/loader" % base)
	var client_ver := SemanticVersion.new(0, 1, 0)
	var cid: CampusId = CampusId.hatem_ali_college()
	var pkg_dir: String = "%s/active/%s" % [store.base_dir, cid.value]

	var extra_files: Dictionary = {
		"data/campus.json": JSON.stringify({
			"default_zone_id": "main_gate",
			"zone_ids": ["main_gate", "academic_block"],
		}),
		"data/landmarks.json": JSON.stringify([
			{"id": "lm_gate", "zone_id": "main_gate", "display_name": {"en": "Main Gate"}, "kind": "gate", "asset_ref": "assets/gate.glb"},
		]),
		"data/npcs.json": JSON.stringify([
			{"id": "npc_guide", "display_name": {"en": "Senior Guide"}, "role": 0, "default_zone_id": "main_gate"},
		]),
		"data/npc_schedules.json": JSON.stringify([
			{"npc_id": "npc_guide", "day_of_week": 0, "start_minute": 540, "end_minute": 720, "zone_id": "main_gate"},
		]),
		"data/dialogues.json": JSON.stringify([
			{"node_id": "node_welcome", "speaker_npc_id": "npc_guide", "body": {"en": "Welcome to campus!"}, "options": []},
		]),
		"data/quests.json": JSON.stringify([
			{
				"id": "quest_tour",
				"campus_id": cid.value,
				"title": {"en": "Campus Tour"},
				"state": 1,
				"prerequisite_quest_ids": [],
				"objectives": [{"objective_id": "obj_gate", "description": {"en": "Check the gate"}, "target_count": 1, "current_count": 0}],
				"rpg_xp_reward": 50,
			}
		]),
		"data/subjects.json": JSON.stringify([
			{"id": "subj_ict", "code": "ICT-101", "title": {"en": "ICT"}, "credit_hours": 3.0},
		]),
		"data/timetable.json": JSON.stringify([
			{"slot_id": "slot_1", "subject_id": "subj_ict", "day_of_week": 0, "start_minute": 540, "end_minute": 600, "location_id": "room_101"},
		]),
	}
	_write_sample_package(pkg_dir, cid.value, "0.1.0", "0.1.0", "Government Syed Hatem Ali College", extra_files)

	var loader := CampusPackageLoader.new(store, client_ver)
	var discovery := InstalledCampusDiscovery.new(store, client_ver)
	var loaded: Dictionary = loader.load_bundle(cid)
	t.assert_true(bool(loaded["ok"]), "Full campus content bundle loads cleanly")
	var bundle: CampusContentBundle = loaded["bundle"] as CampusContentBundle
	t.assert_eq(bundle.landmarks.size(), 1, "Landmark loaded")
	t.assert_eq(bundle.npcs.size(), 1, "NPC loaded")
	t.assert_eq(bundle.npc_schedules.size(), 1, "NPC schedule loaded")
	t.assert_not_null(bundle.find_dialogue_node("node_welcome"), "Dialogue node loaded")
	t.assert_eq(bundle.quests.size(), 1, "Quest loaded")
	t.assert_eq(bundle.subjects.size(), 1, "Subject loaded")
	t.assert_not_null(bundle.timetable, "Timetable loaded")

	var campus_repo := ContentCampusRepository.new(discovery, loader)
	var dialogue_repo := ContentDialogueRepository.new(loader)
	t.assert_true(campus_repo.is_available(cid), "ContentCampusRepository reports campus available")
	t.assert_not_null(campus_repo.find_by_id(cid), "ContentCampusRepository loads Campus entity")
	t.assert_not_null(dialogue_repo.find_node(cid, "node_welcome"), "ContentDialogueRepository loads DialogueNode")


static func _test_discovery_recovers_interrupted_activation(t: DomainTestAssert, base: String) -> void:
	var store := InstalledCampusStore.new("%s/recover" % base)
	var cid: CampusId = CampusId.hatem_ali_college()
	# Place valid package only in previous/ (simulating crash after active -> previous)
	_write_sample_package("%s/previous/%s" % [store.base_dir, cid.value], cid.value, "0.1.0", "0.1.0", "Recovered Campus")

	var discovery := InstalledCampusDiscovery.new(store, SemanticVersion.new(0, 1, 0))
	var ready_info: InstalledCampusInfo = discovery.find_ready(cid)
	t.assert_not_null(ready_info, "Discovery recovers interrupted activation from previous/")
	t.assert_true(DirAccess.dir_exists_absolute(store.get_active_dir(cid)), "Active directory restored during discovery")


static func _write_sample_package(
	pkg_dir: String,
	campus_id_str: String,
	pkg_version: String,
	min_client_version: String,
	en_name: String,
	extra_files: Dictionary = {}
) -> void:
	var files_list: Array = []
	var scene_rel: String = "scenes/campus_entry.tscn"
	var scene_content: String = "[gd_scene format=3]\n"
	var scene_path: String = "%s/%s" % [pkg_dir, scene_rel]
	_write_raw(scene_path, scene_content)
	files_list.append({
		"path": scene_rel,
		"size_bytes": scene_content.to_utf8_buffer().size(),
		"sha256": FileAccess.get_sha256(scene_path).to_lower(),
	})

	for rel_v: Variant in extra_files.keys():
		var rel: String = str(rel_v)
		var content: String = str(extra_files[rel_v])
		var full: String = "%s/%s" % [pkg_dir, rel]
		_write_raw(full, content)
		files_list.append({
			"path": rel,
			"size_bytes": content.to_utf8_buffer().size(),
			"sha256": FileAccess.get_sha256(full).to_lower(),
		})

	var manifest_dict: Dictionary = {
		"schema_version": 1,
		"campus_id": campus_id_str,
		"package_version": pkg_version,
		"minimum_client_version": min_client_version,
		"display_name": {"en": en_name},
		"entry_scene": scene_rel,
		"files": files_list,
	}
	_write_raw("%s/manifest.json" % pkg_dir, JSON.stringify(manifest_dict, "\t"))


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
