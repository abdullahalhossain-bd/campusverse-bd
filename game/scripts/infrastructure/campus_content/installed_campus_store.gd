class_name InstalledCampusStore
extends RefCounted
## Format-agnostic installed campus package storage boundary (ADR 0002 remains undecided:
## PCK vs GLB + JSON). Keeps package storage separate from save-game persistence.
## Strictly validates relative paths, forbids executable/script extensions, verifies file
## sizes and SHA-256 hashes, stages installations, and preserves the last known-good version.

const DEFAULT_BASE_DIR: String = "user://campus_packages"

var base_dir: String
var inject_fail_activate: bool = false


func _init(p_base_dir: String = DEFAULT_BASE_DIR) -> void:
	base_dir = p_base_dir.strip_edges().trim_suffix("/")


func get_active_dir(campus_id: CampusId) -> String:
	return "%s/active/%s" % [base_dir, campus_id.value]


func get_backup_dir(campus_id: CampusId) -> String:
	return "%s/previous/%s" % [base_dir, campus_id.value]


func get_staging_dir(campus_id: CampusId) -> String:
	return "%s/staging/%s" % [base_dir, campus_id.value]


func validate_staged_manifest(manifest: CampusManifest, staging_dir: String) -> ValidationResult:
	if manifest == null:
		return ValidationResult.fail("PACKAGE_MANIFEST_NULL", "manifest", "Campus manifest is required.")
	var result: ValidationResult = manifest.validate()
	if not result.is_valid():
		return result

	for i: int in range(manifest.files.size()):
		var entry: CampusManifestFile = manifest.files[i]
		if not DomainId.is_safe_relative_path(entry.path):
			result.add_error("PACKAGE_PATH_TRAVERSAL", "files[%d].path" % i, "Unsafe relative path '%s'." % entry.path)
			continue
		if DomainId.has_forbidden_extension(entry.path):
			result.add_error("PACKAGE_FORBIDDEN_FILE", "files[%d].path" % i, "Forbidden file type '%s'." % entry.path)
			continue

		var full_path: String = "%s/%s" % [staging_dir.trim_suffix("/"), entry.path]
		if not FileAccess.file_exists(full_path):
			result.add_error("PACKAGE_FILE_MISSING", "files[%d].path" % i, "Declared file '%s' missing from staging." % entry.path)
			continue

		var f: FileAccess = FileAccess.open(full_path, FileAccess.READ)
		if f == null:
			result.add_error("PACKAGE_FILE_UNREADABLE", "files[%d].path" % i, "Cannot read staged file '%s'." % entry.path)
			continue
		var actual_size: int = f.get_length()
		f.close()
		if actual_size != entry.size_bytes:
			result.add_error(
				"PACKAGE_SIZE_MISMATCH",
				"files[%d].size_bytes" % i,
				"Expected %d bytes for '%s', got %d." % [entry.size_bytes, entry.path, actual_size]
			)
			continue

		var actual_hash: String = FileAccess.get_sha256(full_path).to_lower()
		if actual_hash != entry.sha256:
			result.add_error(
				"PACKAGE_HASH_MISMATCH",
				"files[%d].sha256" % i,
				"SHA-256 mismatch for '%s'." % entry.path
			)
	return result


func activate_staged_package(manifest: CampusManifest) -> ValidationResult:
	if manifest == null or manifest.campus_id == null or not manifest.campus_id.is_valid():
		return ValidationResult.fail("PACKAGE_MANIFEST_INVALID", "manifest", "Valid campus manifest is required.")
	if not AtomicFileStore.is_allowed_write_path(base_dir):
		return ValidationResult.fail("PACKAGE_FORBIDDEN_BASE_DIR", "base_dir", "Cannot store campus packages in '%s'." % base_dir)

	var cid: CampusId = manifest.campus_id
	var staging_dir: String = get_staging_dir(cid)
	var active_dir: String = get_active_dir(cid)
	var backup_dir: String = get_backup_dir(cid)

	var check: ValidationResult = validate_staged_manifest(manifest, staging_dir)
	if not check.is_valid():
		return check

	DirAccess.make_dir_recursive_absolute(active_dir.get_base_dir())
	DirAccess.make_dir_recursive_absolute(backup_dir.get_base_dir())

	var had_previous: bool = DirAccess.dir_exists_absolute(active_dir)
	if had_previous:
		if DirAccess.dir_exists_absolute(backup_dir):
			_remove_dir_recursive(backup_dir)
		var bak_err: Error = DirAccess.rename_absolute(active_dir, backup_dir)
		if bak_err != OK:
			return ValidationResult.fail("PACKAGE_BACKUP_FAILED", "active_dir", "Failed preserving previous campus package (err=%d)." % bak_err)

	if inject_fail_activate:
		inject_fail_activate = false
		if had_previous and DirAccess.dir_exists_absolute(backup_dir):
			DirAccess.rename_absolute(backup_dir, active_dir)
		return ValidationResult.fail("PACKAGE_ACTIVATE_FAILED", "staging_dir", "Simulated activation failure; previous package restored.")

	var promote_err: Error = DirAccess.rename_absolute(staging_dir, active_dir)
	if promote_err != OK:
		if had_previous and DirAccess.dir_exists_absolute(backup_dir):
			DirAccess.rename_absolute(backup_dir, active_dir)
		return ValidationResult.fail("PACKAGE_ACTIVATE_FAILED", "staging_dir", "Failed activating staged package (err=%d)." % promote_err)

	return ValidationResult.ok()


func _remove_dir_recursive(dir_path: String) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var item: String = dir.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var child: String = "%s/%s" % [dir_path, item]
			if dir.current_is_dir():
				_remove_dir_recursive(child)
			else:
				DirAccess.remove_absolute(child)
		item = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(dir_path)
