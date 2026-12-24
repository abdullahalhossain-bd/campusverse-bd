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
	var trimmed: String = target_path.strip_edges()
	if trimmed.is_empty():
		return false
	if trimmed.begins_with("res://"):
		return false
	return true


func write_text_recoverable(target_path: String, content: String) -> ValidationResult:
	if not is_allowed_write_path(target_path):
		return ValidationResult.fail("SAVE_FORBIDDEN_PATH", "target_path", "Refusing to write to forbidden path '%s'." % target_path)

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

	var verify_text: String = FileAccess.get_file_as_string(tmp_path)
	if verify_text != content:
		return ValidationResult.fail("SAVE_TEMP_VERIFY_FAILED", "tmp_path", "Temp file verification mismatch.")

	if inject_fail_stage == "rotate_backup":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", "target_path", "Simulated backup rotation failure.")

	var had_primary: bool = FileAccess.file_exists(target_path)
	if had_primary:
		var rotate_res: ValidationResult = _rotate_backups(target_path)
		if not rotate_res.is_valid():
			return rotate_res
		var bak1_check: String = "%s.bak.1" % target_path
		if not FileAccess.file_exists(bak1_check) or FileAccess.get_file_as_string(bak1_check) != FileAccess.get_file_as_string(target_path):
			return ValidationResult.fail("SAVE_BACKUP_VERIFY_FAILED", bak1_check, "Backup verification failed before primary replacement.")

	if inject_fail_stage == "rename_tmp":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_PROMOTE_FAILED", "target_path", "Simulated temp promotion failure.")

	# Replace primary only after a verified .bak.1 exists.
	if had_primary:
		var remove_err: Error = DirAccess.remove_absolute(target_path)
		if remove_err != OK:
			return ValidationResult.fail("SAVE_REPLACE_FAILED", "target_path", "Could not remove old target before promotion (err=%d)." % remove_err)

	var rename_err: Error = DirAccess.rename_absolute(tmp_path, target_path)
	if rename_err != OK:
		return _restore_primary_from_backup(target_path, rename_err)

	if inject_fail_stage == "restore_backup":
		inject_fail_stage = ""
		# Simulate post-promotion failure requiring backup restoration check.
		return ValidationResult.fail("SAVE_RECOVERY_FAILED", target_path, "Simulated backup restoration failure.")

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
	result.add_error("SAVE_PROMOTE_FAILED", "target_path", "Could not rename temp file into place (err=%d)." % cause_err)
	var bak1: String = "%s.bak.1" % target_path
	if not FileAccess.file_exists(bak1):
		result.add_error("SAVE_RECOVERY_FAILED", bak1, "No primary backup available to restore target.")
		return result
	var restore_err: Error = DirAccess.copy_absolute(bak1, target_path)
	if restore_err != OK:
		result.add_error("SAVE_RECOVERY_FAILED", target_path, "Failed restoring primary from backup (err=%d)." % restore_err)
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
