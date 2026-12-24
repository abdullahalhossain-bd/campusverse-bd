class_name SemanticVersion
extends RefCounted
## Immutable semantic version value object (MAJOR.MINOR.PATCH).

var major: int
var minor: int
var patch: int


func _init(p_major: int = 0, p_minor: int = 0, p_patch: int = 0) -> void:
	major = p_major
	minor = p_minor
	patch = p_patch


static func try_parse(raw: String) -> SemanticVersion:
	if not DomainId.is_valid_semver(raw):
		return null
	var parts: PackedStringArray = raw.split(".")
	return SemanticVersion.new(
		parts[0].to_int(),
		parts[1].to_int(),
		parts[2].to_int()
	)


func is_valid() -> bool:
	return major >= 0 and minor >= 0 and patch >= 0


func compare_to(other: SemanticVersion) -> int:
	if other == null:
		return 1
	if major != other.major:
		return -1 if major < other.major else 1
	if minor != other.minor:
		return -1 if minor < other.minor else 1
	if patch != other.patch:
		return -1 if patch < other.patch else 1
	return 0


func is_at_least(minimum: SemanticVersion) -> bool:
	return compare_to(minimum) >= 0


func to_version_string() -> String:
	return "%d.%d.%d" % [major, minor, patch]
