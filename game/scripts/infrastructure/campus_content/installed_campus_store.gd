class_name InstalledCampusStore
extends RefCounted
## Format-agnostic installed campus package storage boundary (ADR 0002 remains undecided:
## PCK vs GLB + JSON). Keeps package storage separate from save-game persistence.
## Strictly validates relative paths, forbids executable/script/native extensions, verifies
## file sizes and SHA-256 hashes, supports startup crash recovery, and explicitly checks
## every filesystem operation error.

const DEFAULT_BASE_DIR: String = "user://campus_packages"

var base_dir: String
## Test fault injection: "after_backup_move", "during_restore", "before_promote".
var inject_fail_stage: String = ""


func _init(p_base_dir: String = DEFAULT_BASE_DIR) -> void:
	base_dir = p_base_dir.strip_edges().trim_suffix("/")


func get_active_dir(campus_id: CampusId) -> String:
	return "%s/active/%s" % [base_dir, campus_id.value]


func get_backup_dir(campus_id: CampusId) -> String:
	return "%s/previous/%s" % [base_dir, campus_id.value]


func get_staging_dir(campus_id: CampusId) -> String:
	return "%s/staging/%s" % [base_dir, campus_id.value]


func recover_interrupted_activation(campus_id: CampusId) -> ValidationResult:
	## Call before exposing campus content.
	if campus_id == null or not campus_id.is_valid():
		return ValidationResult.fail("CAMPUS_ID_INVALID", "campus_id", "Valid campus_id is required for recovery.")

	var active_dir: String = get_active_dir(campus_id)
	var backup_dir: String = get_backup_dir(campus_id)
	var staging_dir: String = get_staging_dir(campus_id)
	var has_active: bool = DirAccess.dir_exists_absolute(active_dir)
	var has_backup: bool = DirAccess.dir_exists_absolute(backup_dir)
	var has_staging: bool = DirAccess.dir_exists_absolute(staging_dir)

	if not has_active and has_backup:
		if inject_fail_stage == "during_restore":
			inject_fail_stage = ""
			return ValidationResult.fail("PACKAGE_RECOVERY_FAILED", active_dir, "Simulated failure restoring previous campus package.")
		var mkdir_err: Error = DirAccess.make_dir_recursive_absolute(active_dir.get_base_dir())
		if mkdir_err != OK and mkdir_err != ERR_ALREADY_EXISTS:
			return ValidationResult.fail("PACKAGE_RECOVERY_FAILED", active_dir, "Could not prepare active parent dir (err=%d)." % mkdir_err)
		var restore_err: Error = DirAccess.rename_absolute(backup_dir, active_dir)
		if restore_err != OK:
			return ValidationResult.fail("PACKAGE_RECOVERY_FAILED", active_dir, "Failed restoring backup campus package (err=%d)." % restore_err)
		has_active = true

	# First-install interruption: no old active package exists to restore. Do not
	# report success or silently discard staging; require validation and retry.
	if not has_active and not has_backup and has_staging:
		return ValidationResult.fail("PACKAGE_RECOVERY_NO_PREVIOUS", staging_dir, "Initial installation was interrupted before activation; staged package is retained but no active package exists. Revalidate and retry activation.")

	if has_active and has_staging:
		var cleanup_res: ValidationResult = _remove_dir_recursive(staging_dir)
		if not cleanup_res.is_valid():
			return cleanup_res
	return ValidationResult.ok()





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

	var mk_active: Error = DirAccess.make_dir_recursive_absolute(active_dir.get_base_dir())
	if mk_active != OK and mk_active != ERR_ALREADY_EXISTS:
		return ValidationResult.fail("PACKAGE_DIR_CREATE_FAILED", active_dir, "Could not prepare active dir (err=%d)." % mk_active)
	var mk_backup: Error = DirAccess.make_dir_recursive_absolute(backup_dir.get_base_dir())
	if mk_backup != OK and mk_backup != ERR_ALREADY_EXISTS:
		return ValidationResult.fail("PACKAGE_DIR_CREATE_FAILED", backup_dir, "Could not prepare backup dir (err=%d)." % mk_backup)

	var had_previous: bool = DirAccess.dir_exists_absolute(active_dir)
	if had_previous:
		if DirAccess.dir_exists_absolute(backup_dir):
			var rm_res: ValidationResult = _remove_dir_recursive(backup_dir)
			if not rm_res.is_valid():
				return rm_res
		var bak_err: Error = DirAccess.rename_absolute(active_dir, backup_dir)
		if bak_err != OK:
			return ValidationResult.fail("PACKAGE_BACKUP_FAILED", "active_dir", "Failed preserving previous campus package (err=%d)." % bak_err)

	# Simulate process crash after moving active -> previous and before promoting staging -> active.
	if inject_fail_stage == "after_backup_move":
		inject_fail_stage = ""
		return ValidationResult.fail("PACKAGE_INTERRUPTED_AFTER_BACKUP", "active_dir", "Simulated crash after moving active to previous.")

	if inject_fail_stage == "before_promote":
		inject_fail_stage = ""
		return _restore_after_activation_failure(had_previous, backup_dir, active_dir, "Simulated failure before promoting staging.")

	var promote_err: Error = DirAccess.rename_absolute(staging_dir, active_dir)
	if promote_err != OK:
		return _restore_after_activation_failure(had_previous, backup_dir, active_dir, "Failed activating staged package (err=%d)." % promote_err)

	return ValidationResult.ok()


func _restore_after_activation_failure(had_previous: bool, backup_dir: String, active_dir: String, cause_msg: String) -> ValidationResult:
	var result := ValidationResult.new()
	result.add_error("PACKAGE_ACTIVATE_FAILED", "staging_dir", cause_msg)
	if had_previous and DirAccess.dir_exists_absolute(backup_dir):
		if inject_fail_stage == "during_restore":
			inject_fail_stage = ""
			result.add_error("PACKAGE_RECOVERY_FAILED", active_dir, "Simulated failure restoring previous campus package.")
			return result
		var restore_err: Error = DirAccess.rename_absolute(backup_dir, active_dir)
		if restore_err != OK:
			result.add_error("PACKAGE_RECOVERY_FAILED", active_dir, "Failed restoring previous campus package (err=%d)." % restore_err)
	return result


func _remove_dir_recursive(dir_path: String) -> ValidationResult:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return ValidationResult.fail("PACKAGE_DIR_OPEN_FAILED", dir_path, "Could not open directory for removal.")
	dir.list_dir_begin()
	var item: String = dir.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var child: String = "%s/%s" % [dir_path, item]
			if dir.current_is_dir():
				var sub_res: ValidationResult = _remove_dir_recursive(child)
				if not sub_res.is_valid():
					dir.list_dir_end()
					return sub_res
			else:
				var rm_file_err: Error = DirAccess.remove_absolute(child)
				if rm_file_err != OK:
					dir.list_dir_end()
					return ValidationResult.fail("PACKAGE_CLEANUP_FAILED", child, "Failed removing file (err=%d)." % rm_file_err)
		item = dir.get_next()
	dir.list_dir_end()
	var rm_dir_err: Error = DirAccess.remove_absolute(dir_path)
	if rm_dir_err != OK:
		return ValidationResult.fail("PACKAGE_CLEANUP_FAILED", dir_path, "Failed removing directory (err=%d)." % rm_dir_err)
	return ValidationResult.ok()
