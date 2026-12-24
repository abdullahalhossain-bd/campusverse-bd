class_name CampusManifestParser
extends RefCounted
## Parses and strictly validates campus package manifests against
## docs/campus-manifest.schema.json (v1).
## Note: SHA-256 checks verify package INTEGRITY against the manifest only.
## Cryptographic AUTHENTICITY (Ed25519 signature verification) is NOT yet implemented.

const ALLOWED_ROOT_KEYS: Array[String] = [
	"schema_version",
	"campus_id",
	"package_version",
	"minimum_client_version",
	"display_name",
	"entry_scene",
	"files",
	"signature",
]

const REQUIRED_ROOT_KEYS: Array[String] = [
	"schema_version",
	"campus_id",
	"package_version",
	"minimum_client_version",
	"entry_scene",
	"files",
]

const ALLOWED_FILE_KEYS: Array[String] = ["path", "size_bytes", "sha256"]
const ALLOWED_NAME_KEYS: Array[String] = ["en", "bn"]
const ALLOWED_SIG_KEYS: Array[String] = ["algorithm", "key_id", "value"]


static func normalize_relative_path(raw_path: String) -> String:
	var stripped: String = raw_path.strip_edges().replace("\\", "/")
	var segments: PackedStringArray = stripped.split("/", false)
	var normalized: Array[String] = []
	for seg: String in segments:
		if seg == "." or seg.is_empty():
			continue
		normalized.append(seg)
	return "/".join(normalized)


static func parse_json_text(json_text: String, client_version: SemanticVersion = null) -> Dictionary:
	## Returns { "ok": bool, "manifest": CampusManifest, "errors": ValidationResult }.
	if json_text.strip_edges().is_empty():
		return _fail("MANIFEST_EMPTY", "manifest", "Manifest JSON text is empty.")

	var json := JSON.new()
	var err: Error = json.parse(json_text)
	if err != OK:
		return _fail("MANIFEST_INVALID_JSON", "manifest", "Invalid JSON syntax at line %d." % json.get_error_line())

	if typeof(json.data) != TYPE_DICTIONARY:
		return _fail("MANIFEST_INVALID_ROOT", "manifest", "Manifest root must be a JSON object.")

	return parse_dictionary(json.data as Dictionary, client_version)


static func parse_dictionary(raw: Dictionary, client_version: SemanticVersion = null) -> Dictionary:
	var result := ValidationResult.new()

	for req_key: String in REQUIRED_ROOT_KEYS:
		if not raw.has(req_key):
			result.add_error("MANIFEST_MISSING_FIELD", req_key, "Required manifest field '%s' is missing." % req_key)

	for key_v: Variant in raw.keys():
		var key: String = str(key_v)
		if not ALLOWED_ROOT_KEYS.has(key):
			result.add_error("MANIFEST_UNKNOWN_FIELD", key, "Unexpected manifest field '%s'." % key)

	var schema_ver_val: Variant = raw.get("schema_version", -1)
	var schema_version: int = -1
	if typeof(schema_ver_val) == TYPE_INT or typeof(schema_ver_val) == TYPE_FLOAT:
		schema_version = int(schema_ver_val)
	else:
		result.add_error("MANIFEST_INVALID_SCHEMA_TYPE", "schema_version", "schema_version must be integer 1.")

	var campus_id_str: String = str(raw.get("campus_id", "")) if typeof(raw.get("campus_id", "")) == TYPE_STRING else ""
	var campus_id := CampusId.new(campus_id_str)

	var pkg_ver_str: String = str(raw.get("package_version", "")) if typeof(raw.get("package_version", "")) == TYPE_STRING else ""
	var pkg_ver: SemanticVersion = SemanticVersion.try_parse(pkg_ver_str)

	var min_client_str: String = str(raw.get("minimum_client_version", "")) if typeof(raw.get("minimum_client_version", "")) == TYPE_STRING else ""
	var min_client_ver: SemanticVersion = SemanticVersion.try_parse(min_client_str)

	var display_name: LocalizedText = null
	if raw.has("display_name"):
		if typeof(raw["display_name"]) != TYPE_DICTIONARY:
			result.add_error("MANIFEST_INVALID_DISPLAY_NAME", "display_name", "display_name must be an object with 'en' and/or 'bn'.")
		else:
			var nd: Dictionary = raw["display_name"] as Dictionary
			for nk_v: Variant in nd.keys():
				if not ALLOWED_NAME_KEYS.has(str(nk_v)):
					result.add_error("MANIFEST_UNKNOWN_FIELD", "display_name.%s" % str(nk_v), "Unexpected display_name key.")
			display_name = LocalizedText.new(str(nd.get("en", "")), str(nd.get("bn", "")))

	var entry_scene: String = str(raw.get("entry_scene", "")) if typeof(raw.get("entry_scene", "")) == TYPE_STRING else ""

	var files: Array[CampusManifestFile] = []
	var seen_normalized: Dictionary = {}
	if raw.has("files"):
		if typeof(raw["files"]) != TYPE_ARRAY:
			result.add_error("MANIFEST_INVALID_FILES", "files", "files must be an array.")
		else:
			var raw_files: Array = raw["files"] as Array
			for i: int in range(raw_files.size()):
				var entry_v: Variant = raw_files[i]
				if typeof(entry_v) != TYPE_DICTIONARY:
					result.add_error("MANIFEST_INVALID_FILE_ENTRY", "files[%d]" % i, "File entry must be an object.")
					continue
				var ed: Dictionary = entry_v as Dictionary
				for ek_v: Variant in ed.keys():
					if not ALLOWED_FILE_KEYS.has(str(ek_v)):
						result.add_error("MANIFEST_UNKNOWN_FIELD", "files[%d].%s" % [i, str(ek_v)], "Unexpected file entry key.")
				if not ed.has("path") or not ed.has("size_bytes") or not ed.has("sha256"):
					result.add_error("MANIFEST_MISSING_FILE_FIELD", "files[%d]" % i, "File entry must have path, size_bytes, and sha256.")
					continue
				var fpath: String = str(ed["path"]) if typeof(ed["path"]) == TYPE_STRING else ""
				var fsize: int = int(ed["size_bytes"]) if (typeof(ed["size_bytes"]) == TYPE_INT or typeof(ed["size_bytes"]) == TYPE_FLOAT) else -1
				var fhash: String = str(ed["sha256"]) if typeof(ed["sha256"]) == TYPE_STRING else ""

				var norm_path: String = normalize_relative_path(fpath)
				if seen_normalized.has(norm_path):
					result.add_error("MANIFEST_DUPLICATE_NORMALIZED_PATH", "files[%d].path" % i, "Duplicate normalized path '%s'." % norm_path)
				else:
					seen_normalized[norm_path] = true

				files.append(CampusManifestFile.new(fpath, fsize, fhash))

	var manifest := CampusManifest.new(schema_version, campus_id, pkg_ver, min_client_ver, display_name, entry_scene, files)

	if raw.has("signature"):
		if typeof(raw["signature"]) != TYPE_DICTIONARY:
			result.add_error("MANIFEST_INVALID_SIGNATURE", "signature", "signature must be an object.")
		else:
			var sd: Dictionary = raw["signature"] as Dictionary
			for sk_v: Variant in sd.keys():
				if not ALLOWED_SIG_KEYS.has(str(sk_v)):
					result.add_error("MANIFEST_UNKNOWN_FIELD", "signature.%s" % str(sk_v), "Unexpected signature key.")
			manifest.signature_algorithm = str(sd.get("algorithm", ""))
			manifest.signature_key_id = str(sd.get("key_id", ""))
			manifest.signature_value = str(sd.get("value", ""))

	result.merge(manifest.validate())

	if client_version != null and min_client_ver != null and not manifest.is_compatible_with_client(client_version):
		result.add_error(
			"MANIFEST_CLIENT_INCOMPATIBLE",
			"minimum_client_version",
			"Campus requires client >= %s (current %s)." % [min_client_ver.to_version_string(), client_version.to_version_string()]
		)

	return {
		"ok": result.is_valid(),
		"manifest": manifest if result.is_valid() else null,
		"errors": result,
	}


static func _fail(code: String, field: String, message: String) -> Dictionary:
	return {
		"ok": false,
		"manifest": null,
		"errors": ValidationResult.fail(code, field, message),
	}
