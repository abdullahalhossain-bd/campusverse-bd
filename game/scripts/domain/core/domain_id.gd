class_name DomainId
extends RefCounted
## Pure validation helpers for stable domain identifiers and package paths.

const ENTITY_ID_PATTERN: String = "^[a-z][a-z0-9_.-]{0,127}$"
const CAMPUS_ID_PATTERN: String = "^[a-z0-9]+(\\.[a-z0-9_]+)+$"
const SEMVER_PATTERN: String = "^[0-9]+\\.[0-9]+\\.[0-9]+$"
const SHA256_PATTERN: String = "^[a-f0-9]{64}$"
const RELATIVE_PATH_PATTERN: String = "^(?!/)(?!.*(?:^|/)\\.\\.(?:/|$))[A-Za-z0-9_./-]+$"
const ENTRY_SCENE_PATTERN: String = "^(?!/)(?!.*(?:^|/)\\.\\.(?:/|$))[A-Za-z0-9_./-]+\\.(tscn|scn)$"

const MAX_CAMPUS_ID_LENGTH: int = 128
const MAX_ENTITY_ID_LENGTH: int = 128
const MAX_RELATIVE_PATH_LENGTH: int = 512

const FORBIDDEN_PACKAGE_EXTENSIONS: Array[String] = [
	".gd",
	".gdc",
	".cs",
	".dll",
	".so",
	".dylib",
	".exe",
	".sh",
	".bat",
	".ps1",
	".py",
	".js",
	".wasm",
]


static func _matches(pattern: String, value: String) -> bool:
	var regex := RegEx.new()
	if regex.compile(pattern) != OK:
		return false
	return regex.search(value) != null


static func is_valid_entity_id(value: String) -> bool:
	if value.is_empty() or value.length() > MAX_ENTITY_ID_LENGTH:
		return false
	return _matches(ENTITY_ID_PATTERN, value)


static func is_valid_campus_id(value: String) -> bool:
	if value.is_empty() or value.length() > MAX_CAMPUS_ID_LENGTH:
		return false
	return _matches(CAMPUS_ID_PATTERN, value)


static func is_valid_semver(value: String) -> bool:
	return _matches(SEMVER_PATTERN, value)


static func is_valid_sha256(value: String) -> bool:
	return _matches(SHA256_PATTERN, value)


static func is_safe_relative_path(value: String) -> bool:
	if value.is_empty() or value.length() > MAX_RELATIVE_PATH_LENGTH:
		return false
	if value.contains("\\") or value.contains("//"):
		return false
	return _matches(RELATIVE_PATH_PATTERN, value)


static func is_valid_entry_scene_path(value: String) -> bool:
	if not is_safe_relative_path(value):
		return false
	return _matches(ENTRY_SCENE_PATTERN, value)


static func has_forbidden_extension(path: String) -> bool:
	var lower: String = path.to_lower()
	for ext: String in FORBIDDEN_PACKAGE_EXTENSIONS:
		if lower.ends_with(ext):
			return true
	return false
