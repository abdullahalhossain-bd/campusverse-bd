class_name AtomicFileStore
extends RefCounted
## Recoverable file replacement store using temp-file write, read-back verification,
## verified backup rotation, and checked rename/remove promotion.
## Strictly forbids writing into res://.
## Platform note: GDScript/DirAccess does not guarantee single-syscall atomic overwrite
## across all filesystems (e.g., Windows, FAT32, Android external storage). Recovery
## relies on preserving a verified .bak.1 copy before removing the previous primary.

var max_backups: int
## Test fault injection: "write_tmp", "verify_tmp", "rotate_backup", "rename_tmp", "restore_backup".
var inject_fail_stage: String = ""


func _init(p_max_backups: int = 2) -> void:
	max_backups = maxi(1, p_max_backups)


static func is_allowed_write_path(target_path: String) -> bool:
	var normalized: String = target_path.strip_edges().replace("\\", "/")
	if not normalized.begins_with("user://"):
		return false
	var relative: String = normalized.trim_prefix("user://")
	if relative.is_empty() or relative.begins_with("/"):
		return false
	for segment: String in relative.split("/"):
		if segment == ".." or segment == "." or segment.is_empty():
			return false
	return true





func write_text_recoverable(target_path: String, content: String) -> ValidationResult:
	if not is_allowed_write_path(target_path):
		return ValidationResult.fail("SAVE_FORBIDDEN_PATH", "target_path", "Only normalized user:// paths are writable: '%s'." % target_path)

	var parent_dir: String = target_path.get_base_dir()
	if not parent_dir.is_empty():
		var mkdir_err: Error = DirAccess.make_dir_recursive_absolute(parent_dir)
		if mkdir_err != OK and mkdir_err != ERR_ALREADY_EXISTS:
			return ValidationResult.fail("SAVE_DIR_CREATE_FAILED", parent_dir, "Could not create save directory (err=%d)." % mkdir_err)

	var tmp_path: String = target_path + ".tmp"
	if inject_fail_stage == "write_tmp":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_TEMP_WRITE_FAILED", "tmp_path", "Simulated temp file write failure.")

	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return ValidationResult.fail("SAVE_TEMP_OPEN_FAILED", "tmp_path", "Could not open temp file '%s'." % tmp_path)
	file.store_string(content)
	file.flush()
	var write_err: Error = file.get_error()
	file.close()
	if write_err != OK:
		return ValidationResult.fail("SAVE_TEMP_WRITE_FAILED", "tmp_path", "Temp file write error (err=%d)." % write_err)

	if inject_fail_stage == "verify_tmp":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_TEMP_VERIFY_FAILED", "tmp_path", "Simulated temp file verification failure.")
	if FileAccess.get_file_as_string(tmp_path) != content:
		return ValidationResult.fail("SAVE_TEMP_VERIFY_FAILED", "tmp_path", "Temp file verification mismatch.")

	if inject_fail_stage == "rotate_backup":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", "target_path", "Simulated backup rotation failure.")

	var had_primary: bool = FileAccess.file_exists(target_path)
	if had_primary:
		var rotate_res: ValidationResult = _rotate_backups(target_path)
		if not rotate_res.is_valid():
			return rotate_res
		var bak1: String = target_path + ".bak.1"
		if not FileAccess.file_exists(bak1) or FileAccess.get_file_as_string(bak1) != FileAccess.get_file_as_string(target_path):
			return ValidationResult.fail("SAVE_BACKUP_VERIFY_FAILED", bak1, "Verified primary backup is required before replacement.")

	# The previous primary is now safely represented by .bak.1. If the process dies
	# after removal but before promotion, startup reads that backup as the save.
	if had_primary:
		var remove_err: Error = DirAccess.remove_absolute(target_path)
		if remove_err != OK:
			return ValidationResult.fail("SAVE_REPLACE_FAILED", "target_path", "Could not remove old target (err=%d)." % remove_err)

	if inject_fail_stage == "rename_tmp":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_PROMOTE_INTERRUPTED", "target_path", "Simulated interruption after old primary removal and before temp promotion.")
	if inject_fail_stage == "restore_backup":
		return _restore_primary_from_backup(target_path, ERR_FILE_CANT_WRITE)

	var rename_err: Error = DirAccess.rename_absolute(tmp_path, target_path)
	if rename_err != OK:
		return _restore_primary_from_backup(target_path, rename_err)

	if FileAccess.get_file_as_string(target_path) != content:
		var verify_result := ValidationResult.new()
		verify_result.add_error("SAVE_PROMOTED_VERIFY_FAILED", target_path, "Promoted save failed read-back verification.")
		if had_primary:
			var restore_result: ValidationResult = _restore_primary_from_backup(target_path, ERR_FILE_CORRUPT)
			verify_result.merge(restore_result, "restore")
		return verify_result
	return ValidationResult.ok()





func read_candidates(target_path: String) -> Array[String]:
	## Returns existing candidate file paths in priority order: primary, .bak.1, .bak.2, ...
	var out: Array[String] = []
	if FileAccess.file_exists(target_path):
		out.append(target_path)
	for i: int in range(1, max_backups + 1):
		var bak_path: String = "%s.bak.%d" % [target_path, i]
		if FileAccess.file_exists(bak_path):
			out.append(bak_path)
	return out


func _restore_primary_from_backup(target_path: String, cause_err: Error) -> ValidationResult:
	var result := ValidationResult.new()
	result.add_error("SAVE_PROMOTE_FAILED", "target_path", "Could not promote temp file (err=%d)." % cause_err)
	var bak1: String = target_path + ".bak.1"
	if not FileAccess.file_exists(bak1):
		result.add_error("SAVE_RECOVERY_FAILED", bak1, "No verified primary backup is available.")
		return result
	if inject_fail_stage == "restore_backup":
		inject_fail_stage = ""
		result.add_error("SAVE_RECOVERY_FAILED", target_path, "Injected backup restoration failure.")
		return result
	var restore_tmp: String = target_path + ".restore.tmp"
	if FileAccess.file_exists(restore_tmp):
		var old_tmp_err: Error = DirAccess.remove_absolute(restore_tmp)
		if old_tmp_err != OK:
			result.add_error("SAVE_RECOVERY_FAILED", restore_tmp, "Could not remove stale restore temp (err=%d)." % old_tmp_err)
			return result
	var copy_err: Error = DirAccess.copy_absolute(bak1, restore_tmp)
	if copy_err != OK:
		result.add_error("SAVE_RECOVERY_FAILED", restore_tmp, "Failed copying backup to restore temp (err=%d)." % copy_err)
		return result
	var backup_text: String = FileAccess.get_file_as_string(bak1)
	if FileAccess.get_file_as_string(restore_tmp) != backup_text:
		result.add_error("SAVE_RECOVERY_FAILED", restore_tmp, "Restored temp did not match verified backup.")
		return result
	var promote_restore_err: Error = DirAccess.rename_absolute(restore_tmp, target_path)
	if promote_restore_err != OK:
		result.add_error("SAVE_RECOVERY_FAILED", target_path, "Failed promoting restored backup (err=%d)." % promote_restore_err)
		return result
	if FileAccess.get_file_as_string(target_path) != backup_text:
		result.add_error("SAVE_RECOVERY_FAILED", target_path, "Restored primary verification mismatch.")
	return result





func _rotate_backups(target_path: String) -> ValidationResult:
	for i: int in range(max_backups, 1, -1):
		var src: String = "%s.bak.%d" % [target_path, i - 1]
		var dst: String = "%s.bak.%d" % [target_path, i]
		if FileAccess.file_exists(src):
			if FileAccess.file_exists(dst):
				var rm_err: Error = DirAccess.remove_absolute(dst)
				if rm_err != OK:
					return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", dst, "Failed removing old backup (err=%d)." % rm_err)
			var err: Error = DirAccess.copy_absolute(src, dst)
			if err != OK:
				return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", dst, "Failed rotating backup (err=%d)." % err)
	var bak1: String = "%s.bak.1" % target_path
	if FileAccess.file_exists(bak1):
		var rm1_err: Error = DirAccess.remove_absolute(bak1)
		if rm1_err != OK:
			return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", bak1, "Failed removing previous primary backup (err=%d)." % rm1_err)
	var copy_err: Error = DirAccess.copy_absolute(target_path, bak1)
	if copy_err != OK:
		return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", bak1, "Failed writing primary backup (err=%d)." % copy_err)
	return ValidationResult.ok()
