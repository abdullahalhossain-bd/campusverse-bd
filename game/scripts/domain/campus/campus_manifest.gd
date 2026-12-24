class_name CampusManifest
extends RefCounted
## Domain model for a campus package manifest aligned with docs/campus-manifest.schema.json (v1).

const SUPPORTED_SCHEMA_VERSION: int = 1
const MAX_FILES: int = 10000

var schema_version: int
var campus_id: CampusId
var package_version: SemanticVersion
var minimum_client_version: SemanticVersion
var display_name: LocalizedText
var entry_scene: String
var files: Array[CampusManifestFile] = []
var signature_algorithm: String
var signature_key_id: String
var signature_value: String


func _init(
	p_schema_version: int,
	p_campus_id: CampusId,
	p_package_version: SemanticVersion,
	p_minimum_client_version: SemanticVersion,
	p_display_name: LocalizedText,
	p_entry_scene: String,
	p_files: Array[CampusManifestFile] = []
) -> void:
	schema_version = p_schema_version
	campus_id = p_campus_id
	package_version = p_package_version
	minimum_client_version = p_minimum_client_version
	display_name = p_display_name
	entry_scene = p_entry_scene.strip_edges()
	files = p_files.duplicate()
	signature_algorithm = ""
	signature_key_id = ""
	signature_value = ""


func has_signature() -> bool:
	return not signature_algorithm.is_empty() or not signature_key_id.is_empty() or not signature_value.is_empty()


func is_compatible_with_client(client_version: SemanticVersion) -> bool:
	if client_version == null or minimum_client_version == null:
		return false
	return client_version.is_at_least(minimum_client_version)


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if schema_version != SUPPORTED_SCHEMA_VERSION:
		result.add_error(
			"MANIFEST_UNSUPPORTED_SCHEMA",
			"schema_version",
			"Schema version %d is not supported (expected %d)." % [schema_version, SUPPORTED_SCHEMA_VERSION]
		)
	if campus_id == null:
		result.add_error("CAMPUS_ID_MISSING", "campus_id", "Campus ID is required.")
	else:
		result.merge(campus_id.validate())
	if package_version == null or not package_version.is_valid():
		result.add_error("MANIFEST_INVALID_VERSION", "package_version", "Valid package_version is required.")
	if minimum_client_version == null or not minimum_client_version.is_valid():
		result.add_error("MANIFEST_INVALID_CLIENT_VERSION", "minimum_client_version", "Valid minimum_client_version is required.")
	if display_name != null:
		result.merge(display_name.validate(), "display_name")
	if not DomainId.is_valid_entry_scene_path(entry_scene):
		result.add_error("MANIFEST_INVALID_ENTRY_SCENE", "entry_scene", "Entry scene '%s' must be a safe relative .tscn or .scn path." % entry_scene)
	if files.is_empty():
		result.add_error("MANIFEST_NO_FILES", "files", "Manifest must declare at least one file.")
	elif files.size() > MAX_FILES:
		result.add_error("MANIFEST_TOO_MANY_FILES", "files", "Manifest exceeds max file count of %d." % MAX_FILES)

	var seen_paths: Dictionary = {}
	var has_entry_scene: bool = false
	for i: int in range(files.size()):
		var entry: CampusManifestFile = files[i]
		if entry == null:
			result.add_error("MANIFEST_NULL_FILE", "files[%d]" % i, "File entry cannot be null.")
			continue
		result.merge(entry.validate(), "files[%d]" % i)
		if seen_paths.has(entry.path):
			result.add_error("MANIFEST_DUPLICATE_PATH", "files[%d].path" % i, "Duplicate file path '%s'." % entry.path)
		else:
			seen_paths[entry.path] = true
		if entry.path == entry_scene:
			has_entry_scene = true

	if not entry_scene.is_empty() and not files.is_empty() and not has_entry_scene:
		result.add_error("MANIFEST_ENTRY_SCENE_MISSING", "entry_scene", "Entry scene '%s' is not listed in files." % entry_scene)

	if has_signature():
		if signature_algorithm != "ed25519":
			result.add_error("MANIFEST_INVALID_SIGNATURE_ALG", "signature.algorithm", "Only 'ed25519' signature algorithm is supported.")
		if signature_key_id.is_empty() or signature_key_id.length() > 128:
			result.add_error("MANIFEST_INVALID_KEY_ID", "signature.key_id", "Signature key_id must be 1..128 characters.")
		if signature_value.is_empty():
			result.add_error("MANIFEST_EMPTY_SIGNATURE", "signature.value", "Signature value cannot be empty.")
	return result
