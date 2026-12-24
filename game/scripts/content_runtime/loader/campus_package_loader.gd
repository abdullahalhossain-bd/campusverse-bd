class_name CampusPackageLoader
extends RefCounted
## Format-independent campus content loader.
## Reads validated JSON data files inside an installed campus directory into a CampusContentBundle.
## Never executes downloaded scripts or native code.

const CAMPUS_FILE: String = "data/campus.json"
const LANDMARKS_FILE: String = "data/landmarks.json"
const NPCS_FILE: String = "data/npcs.json"
const SCHEDULES_FILE: String = "data/npc_schedules.json"
const DIALOGUES_FILE: String = "data/dialogues.json"
const QUESTS_FILE: String = "data/quests.json"
const SUBJECTS_FILE: String = "data/subjects.json"
const TIMETABLE_FILE: String = "data/timetable.json"

var package_store: InstalledCampusStore
var client_version: SemanticVersion


func _init(p_package_store: InstalledCampusStore, p_client_version: SemanticVersion) -> void:
	package_store = p_package_store
	client_version = p_client_version


func load_bundle(campus_id: CampusId) -> Dictionary:
	## Returns { "ok": bool, "bundle": CampusContentBundle, "errors": ValidationResult }.
	if package_store == null:
		return _fail("PACKAGE_STORE_MISSING", "", "InstalledCampusStore is required.")
	if campus_id == null or not campus_id.is_valid():
		return _fail("CAMPUS_ID_INVALID", "campus_id", "Valid campus_id is required.")

	var recovery_res: ValidationResult = package_store.recover_interrupted_activation(campus_id)
	if not recovery_res.is_valid():
		return {"ok": false, "bundle": null, "errors": recovery_res}

	var active_dir: String = package_store.get_active_dir(campus_id)
	var manifest_path: String = "%s/manifest.json" % active_dir
	if not FileAccess.file_exists(manifest_path):
		return _fail("MANIFEST_MISSING", manifest_path, "manifest.json not found.")

	var parsed: Dictionary = CampusManifestParser.parse_json_text(FileAccess.get_file_as_string(manifest_path), client_version)
	if not bool(parsed["ok"]):
		return {"ok": false, "bundle": null, "errors": parsed["errors"]}

	var manifest: CampusManifest = parsed["manifest"] as CampusManifest
	if not manifest.campus_id.equals(campus_id):
		return _fail("CAMPUS_ID_MISMATCH", "campus_id", "Manifest campus_id does not match requested campus.")

	var integrity_res: ValidationResult = package_store.validate_staged_manifest(manifest, active_dir)
	if not integrity_res.is_valid():
		return {"ok": false, "bundle": null, "errors": integrity_res}

	# Build base Campus entity from manifest display name / version, refined by data/campus.json if present.
	var campus := Campus.new(
		manifest.campus_id,
		manifest.display_name if manifest.display_name != null else LocalizedText.new(manifest.campus_id.value),
		manifest.package_version
	)
	var errors := ValidationResult.new()

	var campus_json: Dictionary = _read_optional_json_object(active_dir, CAMPUS_FILE, errors)
	if not campus_json.is_empty():
		campus.default_zone_id = str(campus_json.get("default_zone_id", ""))
		var z_ids: Array[String] = []
		if typeof(campus_json.get("zone_ids", null)) == TYPE_ARRAY:
			for z: Variant in (campus_json["zone_ids"] as Array):
				z_ids.append(str(z))
		campus.zone_ids = z_ids
	errors.merge(campus.validate(), "campus")

	var bundle := CampusContentBundle.new(manifest, campus)

	# Optional structured content files (landmarks, npcs, schedules, dialogues, quests, subjects, timetable)
	for raw_lm: Variant in _read_optional_json_array(active_dir, LANDMARKS_FILE, errors):
		if typeof(raw_lm) == TYPE_DICTIONARY:
			var lmd: Dictionary = raw_lm as Dictionary
			var lm := CampusLandmark.new(
				str(lmd.get("id", "")),
				str(lmd.get("zone_id", "")),
				SaveSerializer.deserialize_localized_text(lmd.get("display_name", {})),
				str(lmd.get("kind", "building")),
				str(lmd.get("asset_ref", ""))
			)
			errors.merge(lm.validate(), "landmarks.%s" % lm.id)
			bundle.landmarks.append(lm)

	for raw_npc: Variant in _read_optional_json_array(active_dir, NPCS_FILE, errors):
		if typeof(raw_npc) == TYPE_DICTIONARY:
			var nd: Dictionary = raw_npc as Dictionary
			var npc := Npc.new(
				str(nd.get("id", "")),
				manifest.campus_id,
				SaveSerializer.deserialize_localized_text(nd.get("display_name", {})),
				int(nd.get("role", DomainEnums.NpcRole.STUDENT)) as DomainEnums.NpcRole,
				str(nd.get("default_zone_id", ""))
			)
			errors.merge(npc.validate(), "npcs.%s" % npc.id)
			bundle.npcs.append(npc)

	for raw_sch: Variant in _read_optional_json_array(active_dir, SCHEDULES_FILE, errors):
		if typeof(raw_sch) == TYPE_DICTIONARY:
			var sd: Dictionary = raw_sch as Dictionary
			var entry := NpcScheduleEntry.new(
				str(sd.get("npc_id", "")),
				int(sd.get("day_of_week", 0)) as DomainEnums.DayOfWeek,
				int(sd.get("start_minute", 0)),
				int(sd.get("end_minute", 0)),
				str(sd.get("zone_id", ""))
			)
			errors.merge(entry.validate(), "npc_schedules.%s" % entry.npc_id)
			bundle.npc_schedules.append(entry)

	for raw_dlg: Variant in _read_optional_json_array(active_dir, DIALOGUES_FILE, errors):
		if typeof(raw_dlg) == TYPE_DICTIONARY:
			var dd: Dictionary = raw_dlg as Dictionary
			var opts: Array[DialogueOption] = []
			if typeof(dd.get("options", null)) == TYPE_ARRAY:
				for raw_opt: Variant in (dd["options"] as Array):
					if typeof(raw_opt) == TYPE_DICTIONARY:
						var od: Dictionary = raw_opt as Dictionary
						opts.append(DialogueOption.new(
							str(od.get("option_id", "")),
							SaveSerializer.deserialize_localized_text(od.get("label", {})),
							str(od.get("next_node_id", "")),
							str(od.get("required_item_id", "")),
							int(od.get("required_min_affinity", 0)),
							int(od.get("affinity_delta", 0))
						))
			var node := DialogueNode.new(
				str(dd.get("node_id", "")),
				str(dd.get("speaker_npc_id", "")),
				SaveSerializer.deserialize_localized_text(dd.get("body", {})),
				opts
			)
			errors.merge(node.validate(), "dialogues.%s" % node.node_id)
			bundle.dialogues[node.node_id] = node

	for raw_q: Variant in _read_optional_json_array(active_dir, QUESTS_FILE, errors):
		if typeof(raw_q) == TYPE_DICTIONARY:
			var quest: Quest = SaveSerializer.deserialize_quest(raw_q)
			if quest != null:
				quest.campus_id = manifest.campus_id
				errors.merge(quest.validate(), "quests.%s" % quest.id)
				bundle.quests.append(quest)

	for raw_s: Variant in _read_optional_json_array(active_dir, SUBJECTS_FILE, errors):
		if typeof(raw_s) == TYPE_DICTIONARY:
			var subd: Dictionary = raw_s as Dictionary
			var subject := Subject.new(
				str(subd.get("id", "")),
				manifest.campus_id,
				str(subd.get("code", "")),
				SaveSerializer.deserialize_localized_text(subd.get("title", {})),
				float(subd.get("credit_hours", 3.0))
			)
			errors.merge(subject.validate(), "subjects.%s" % subject.id)
			bundle.subjects.append(subject)

	var slots_arr: Array = _read_optional_json_array(active_dir, TIMETABLE_FILE, errors)
	if not slots_arr.is_empty():
		var slots: Array[TimetableSlot] = []
		for raw_slot: Variant in slots_arr:
			if typeof(raw_slot) == TYPE_DICTIONARY:
				var td: Dictionary = raw_slot as Dictionary
				slots.append(TimetableSlot.new(
					str(td.get("slot_id", "")),
					str(td.get("subject_id", "")),
					int(td.get("day_of_week", 0)) as DomainEnums.DayOfWeek,
					int(td.get("start_minute", 0)),
					int(td.get("end_minute", 0)),
					str(td.get("location_id", ""))
				))
		var timetable := Timetable.new(manifest.campus_id, slots)
		errors.merge(timetable.validate(), "timetable")
		bundle.timetable = timetable

	if not errors.is_valid():
		return {"ok": false, "bundle": null, "errors": errors}

	return {"ok": true, "bundle": bundle, "errors": ValidationResult.ok()}


func _read_optional_json_object(active_dir: String, rel_path: String, errors: ValidationResult) -> Dictionary:
	if not DomainId.is_safe_relative_path(rel_path):
		errors.add_error("PACKAGE_PATH_TRAVERSAL", rel_path, "Unsafe content file path.")
		return {}
	var full_path: String = "%s/%s" % [active_dir, rel_path]
	if not FileAccess.file_exists(full_path):
		return {}
	var json := JSON.new()
	var err: Error = json.parse(FileAccess.get_file_as_string(full_path))
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.add_error("CONTENT_INVALID_JSON", rel_path, "Expected valid JSON object in '%s'." % rel_path)
		return {}
	return json.data as Dictionary


func _read_optional_json_array(active_dir: String, rel_path: String, errors: ValidationResult) -> Array:
	if not DomainId.is_safe_relative_path(rel_path):
		errors.add_error("PACKAGE_PATH_TRAVERSAL", rel_path, "Unsafe content file path.")
		return []
	var full_path: String = "%s/%s" % [active_dir, rel_path]
	if not FileAccess.file_exists(full_path):
		return []
	var json := JSON.new()
	var err: Error = json.parse(FileAccess.get_file_as_string(full_path))
	if err != OK or typeof(json.data) != TYPE_ARRAY:
		errors.add_error("CONTENT_INVALID_JSON", rel_path, "Expected valid JSON array in '%s'." % rel_path)
		return []
	return json.data as Array


static func _fail(code: String, field: String, message: String) -> Dictionary:
	return {"ok": false, "bundle": null, "errors": ValidationResult.fail(code, field, message)}
