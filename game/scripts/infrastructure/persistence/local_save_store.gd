class_name LocalSaveStore
extends RefCounted
## Coordinates versioned JSON save documents, migrations, corruption detection,
## backup recovery, and recoverable writes via AtomicFileStore.

const DEFAULT_SAVE_PATH: String = "user://saves/save_v2.json"

var save_path: String
var file_store: AtomicFileStore
var document: Dictionary = {}
var loaded_from_backup: bool = false
var last_load_source: String = ""
var is_missing_save: bool = false


func _init(p_save_path: String = DEFAULT_SAVE_PATH, p_file_store: AtomicFileStore = null) -> void:
	save_path = p_save_path.strip_edges()
	file_store = p_file_store if p_file_store != null else AtomicFileStore.new()
	document = SaveMigrator.create_empty_document()


func load_document() -> ValidationResult:
	loaded_from_backup = false
	last_load_source = ""
	is_missing_save = false

	if not AtomicFileStore.is_allowed_write_path(save_path):
		return ValidationResult.fail("SAVE_FORBIDDEN_PATH", "save_path", "Save path '%s' is forbidden." % save_path)

	var candidates: Array[String] = file_store.read_candidates(save_path)
	if candidates.is_empty():
		is_missing_save = true
		document = SaveMigrator.create_empty_document()
		return ValidationResult.ok()

	var last_error: ValidationResult = ValidationResult.fail("SAVE_LOAD_FAILED", "save_path", "No valid save file found.")
	for i: int in range(candidates.size()):
		var candidate_path: String = candidates[i]
		var parse_res: Dictionary = _read_and_parse_file(candidate_path)
		if bool(parse_res["ok"]):
			document = parse_res["data"] as Dictionary
			last_load_source = candidate_path
			loaded_from_backup = (i > 0)
			return ValidationResult.ok()
		last_error = parse_res["error"] as ValidationResult
		# Never fall back past an unsupported future save schema version on primary file.
		if i == 0 and last_error.has_code("SAVE_UNSUPPORTED_FUTURE_VERSION"):
			return last_error

	return last_error


func persist() -> ValidationResult:
	if not AtomicFileStore.is_allowed_write_path(save_path):
		return ValidationResult.fail("SAVE_FORBIDDEN_PATH", "save_path", "Save path '%s' is forbidden." % save_path)
	document["schema_version"] = SaveMigrator.CURRENT_SCHEMA_VERSION
	var json_text: String = JSON.stringify(document, "\t")
	return file_store.write_text_recoverable(save_path, json_text)


func _read_and_parse_file(path: String) -> Dictionary:
	var raw_text: String = FileAccess.get_file_as_string(path)
	if raw_text.strip_edges().is_empty():
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_CORRUPTED", path, "Save file is empty."),
		}
	var json := JSON.new()
	var err: Error = json.parse(raw_text)
	if err != OK:
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_CORRUPTED", path, "Invalid JSON in save file (line %d)." % json.get_error_line()),
		}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_INVALID_FORMAT", path, "Save root JSON value must be an object."),
		}
	return SaveMigrator.migrate_to_current(json.data as Dictionary)
