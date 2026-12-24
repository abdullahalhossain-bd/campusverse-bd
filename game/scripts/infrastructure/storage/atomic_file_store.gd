class_name AtomicFileStore
extends RefCounted
## Recoverable file store using temp-file write, read-back verification, backup rotation,
## and rename promotion. Strictly forbids writing into res://.
## Note: rename atomicity varies by OS/filesystem (especially Android/FAT); backup rotation
## ensures the previous known-good file remains recoverable after an interrupted write.

var max_backups: int
## Optional test fault injection: "write_tmp", "verify_tmp", "rotate_backup", "rename_tmp".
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
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var tmp_path: String = target_path + ".tmp"

	if inject_fail_stage == "write_tmp":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_TEMP_WRITE_FAILED", "tmp_path", "Simulated temp file write failure.")

	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return ValidationResult.fail("SAVE_TEMP_OPEN_FAILED", "tmp_path", "Could not open temp file '%s'." % tmp_path)
	file.store_string(content)
	file.flush()
	file.close()

	if inject_fail_stage == "verify_tmp":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_TEMP_VERIFY_FAILED", "tmp_path", "Simulated temp file verification failure.")

	var verify_text: String = FileAccess.get_file_as_string(tmp_path)
	if verify_text != content:
		return ValidationResult.fail("SAVE_TEMP_VERIFY_FAILED", "tmp_path", "Temp file verification mismatch.")

	if inject_fail_stage == "rotate_backup":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", "target_path", "Simulated backup rotation failure.")

	if FileAccess.file_exists(target_path):
		var rotate_res: ValidationResult = _rotate_backups(target_path)
		if not rotate_res.is_valid():
			return rotate_res

	if inject_fail_stage == "rename_tmp":
		inject_fail_stage = ""
		return ValidationResult.fail("SAVE_PROMOTE_FAILED", "target_path", "Simulated temp promotion failure.")

	# Copy primary backup before replacing on platforms where rename does not overwrite cleanly.
	if FileAccess.file_exists(target_path):
		var remove_err: Error = DirAccess.remove_absolute(target_path)
		if remove_err != OK:
			return ValidationResult.fail("SAVE_REPLACE_FAILED", "target_path", "Could not remove old target before promotion (err=%d)." % remove_err)

	var rename_err: Error = DirAccess.rename_absolute(tmp_path, target_path)
	if rename_err != OK:
		# Attempt immediate recovery from .bak.1 if available.
		var bak1: String = target_path + ".bak.1"
		if FileAccess.file_exists(bak1):
			DirAccess.copy_absolute(bak1, target_path)
		return ValidationResult.fail("SAVE_PROMOTE_FAILED", "target_path", "Could not rename temp file into place (err=%d)." % rename_err)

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


func _rotate_backups(target_path: String) -> ValidationResult:
	for i: int in range(max_backups, 1, -1):
		var src: String = "%s.bak.%d" % [target_path, i - 1]
		var dst: String = "%s.bak.%d" % [target_path, i]
		if FileAccess.file_exists(src):
			if FileAccess.file_exists(dst):
				DirAccess.remove_absolute(dst)
			var err: Error = DirAccess.copy_absolute(src, dst)
			if err != OK:
				return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", dst, "Failed rotating backup (err=%d)." % err)
	var bak1: String = "%s.bak.1" % target_path
	if FileAccess.file_exists(bak1):
		DirAccess.remove_absolute(bak1)
	var copy_err: Error = DirAccess.copy_absolute(target_path, bak1)
	if copy_err != OK:
		return ValidationResult.fail("SAVE_BACKUP_ROTATE_FAILED", bak1, "Failed writing primary backup (err=%d)." % copy_err)
	return ValidationResult.ok()
