class_name CampusManifestFile
extends RefCounted
## Value object describing a single data/asset file entry inside a campus package manifest.

const MAX_FILE_SIZE_BYTES: int = 1073741824

var path: String
var size_bytes: int
var sha256: String


func _init(p_path: String, p_size_bytes: int, p_sha256: String) -> void:
	path = p_path.strip_edges()
	size_bytes = p_size_bytes
	sha256 = p_sha256.strip_edges().to_lower()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_safe_relative_path(path):
		result.add_error("MANIFEST_FILE_UNSAFE_PATH", "path", "File path '%s' is not a safe relative path." % path)
	if DomainId.has_forbidden_extension(path):
		result.add_error("MANIFEST_FILE_FORBIDDEN_TYPE", "path", "File '%s' has a forbidden executable/script extension." % path)
	if size_bytes < 1 or size_bytes > MAX_FILE_SIZE_BYTES:
		result.add_error("MANIFEST_FILE_INVALID_SIZE", "size_bytes", "File size must be between 1 and %d bytes." % MAX_FILE_SIZE_BYTES)
	if not DomainId.is_valid_sha256(sha256):
		result.add_error("MANIFEST_FILE_INVALID_HASH", "sha256", "SHA-256 hash must be 64 lowercase hex characters.")
	return result
