class_name InstalledCampusDiscovery
extends RefCounted
## Discovers multiple installed campuses offline by reusing InstalledCampusStore.
## Runs startup recovery per campus folder, validates manifest & asset integrity,
## detects incompatible versions, missing/corrupted packages, and duplicate campus IDs.

const MANIFEST_FILENAME: String = "manifest.json"

var package_store: InstalledCampusStore
var client_version: SemanticVersion


func _init(p_package_store: InstalledCampusStore, p_client_version: SemanticVersion) -> void:
	package_store = p_package_store
	client_version = p_client_version


func discover_all() -> Array[InstalledCampusInfo]:
	var results: Array[InstalledCampusInfo] = []
	if package_store == null:
		return results

	var active_root: String = "%s/active" % package_store.base_dir
	var previous_root: String = "%s/previous" % package_store.base_dir

	# Collect candidate campus folder names from both active/ and previous/ so
	# interrupted activations (active missing, previous present) are recovered automatically.
	var candidate_names: Dictionary = {}
	_collect_subdirs(active_root, candidate_names)
	_collect_subdirs(previous_root, candidate_names)

	var seen_campus_ids: Dictionary = {}
	var sorted_names: Array[String] = []
	for name_v: Variant in candidate_names.keys():
		sorted_names.append(str(name_v))
	sorted_names.sort()

	for folder_name: String in sorted_names:
		var folder_cid := CampusId.new(folder_name)
		var active_dir: String = "%s/%s" % [active_root, folder_name]

		if not folder_cid.is_valid():
			results.append(InstalledCampusInfo.new(
				folder_cid,
				active_dir,
				InstalledCampusInfo.Status.CORRUPTED,
				ValidationResult.fail("CAMPUS_ID_INVALID", "folder_name", "Invalid campus folder ID '%s'." % folder_name)
			))
			continue

		# Run startup crash recovery before reading manifest or content.
		var recovery_res: ValidationResult = package_store.recover_interrupted_activation(folder_cid)
		if not recovery_res.is_valid():
			results.append(InstalledCampusInfo.new(
				folder_cid,
				active_dir,
				InstalledCampusInfo.Status.CORRUPTED,
				recovery_res
			))
			continue

		if not DirAccess.dir_exists_absolute(active_dir):
			results.append(InstalledCampusInfo.new(
				folder_cid,
				active_dir,
				InstalledCampusInfo.Status.MISSING,
				ValidationResult.fail("PACKAGE_MISSING", active_dir, "Active package directory missing.")
			))
			continue

		var manifest_path: String = "%s/%s" % [active_dir, MANIFEST_FILENAME]
		if not FileAccess.file_exists(manifest_path):
			results.append(InstalledCampusInfo.new(
				folder_cid,
				active_dir,
				InstalledCampusInfo.Status.MISSING,
				ValidationResult.fail("MANIFEST_MISSING", manifest_path, "manifest.json not found in package.")
			))
			continue

		var raw_manifest: String = FileAccess.get_file_as_string(manifest_path)
		var parsed: Dictionary = CampusManifestParser.parse_json_text(raw_manifest, client_version)
		var errors: ValidationResult = parsed["errors"] as ValidationResult
		if not bool(parsed["ok"]):
			var status: InstalledCampusInfo.Status = InstalledCampusInfo.Status.CORRUPTED
			if errors.has_code("MANIFEST_CLIENT_INCOMPATIBLE"):
				status = InstalledCampusInfo.Status.INCOMPATIBLE_VERSION
			results.append(InstalledCampusInfo.new(folder_cid, active_dir, status, errors))
			continue

		var manifest: CampusManifest = parsed["manifest"] as CampusManifest
		if seen_campus_ids.has(manifest.campus_id.value):
			results.append(InstalledCampusInfo.new(
				manifest.campus_id,
				active_dir,
				InstalledCampusInfo.Status.DUPLICATE_ID,
				ValidationResult.fail("CAMPUS_DUPLICATE_ID", "campus_id", "Duplicate installed campus ID '%s'." % manifest.campus_id.value),
				manifest.package_version,
				manifest.display_name
			))
			continue
		seen_campus_ids[manifest.campus_id.value] = true

		# Reject mismatched folder vs declared campus_id.
		if not manifest.campus_id.equals(folder_cid):
			results.append(InstalledCampusInfo.new(
				manifest.campus_id,
				active_dir,
				InstalledCampusInfo.Status.CORRUPTED,
				ValidationResult.fail("CAMPUS_ID_MISMATCH", "campus_id", "Manifest campus_id does not match directory name."),
				manifest.package_version,
				manifest.display_name
			))
			continue

		# Verify symlinks are absent inside package directory.
		var symlink_check: ValidationResult = _check_no_symlinks(active_dir)
		if not symlink_check.is_valid():
			results.append(InstalledCampusInfo.new(
				manifest.campus_id,
				active_dir,
				InstalledCampusInfo.Status.CORRUPTED,
				symlink_check,
				manifest.package_version,
				manifest.display_name
			))
			continue

		# Reuse InstalledCampusStore file size & SHA-256 integrity checks.
		var integrity_res: ValidationResult = package_store.validate_staged_manifest(manifest, active_dir)
		if not integrity_res.is_valid():
			results.append(InstalledCampusInfo.new(
				manifest.campus_id,
				active_dir,
				InstalledCampusInfo.Status.CORRUPTED,
				integrity_res,
				manifest.package_version,
				manifest.display_name
			))
			continue

		results.append(InstalledCampusInfo.new(
			manifest.campus_id,
			active_dir,
			InstalledCampusInfo.Status.READY,
			ValidationResult.ok(),
			manifest.package_version,
			manifest.display_name
		))

	return results


func find_ready(campus_id: CampusId) -> InstalledCampusInfo:
	if campus_id == null:
		return null
	for info: InstalledCampusInfo in discover_all():
		if info.campus_id != null and info.campus_id.equals(campus_id) and info.is_ready():
			return info
	return null


func _collect_subdirs(root_dir: String, out: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(root_dir):
		return
	var dir: DirAccess = DirAccess.open(root_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var item: String = dir.get_next()
	while not item.is_empty():
		if item != "." and item != ".." and dir.current_is_dir():
			out[item] = true
		item = dir.get_next()
	dir.list_dir_end()


func _check_no_symlinks(dir_path: String) -> ValidationResult:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return ValidationResult.fail("PACKAGE_DIR_OPEN_FAILED", dir_path, "Cannot scan package directory.")
	dir.list_dir_begin()
	var item: String = dir.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var child: String = "%s/%s" % [dir_path, item]
			if dir.is_link(item):
				dir.list_dir_end()
				return ValidationResult.fail("PACKAGE_SYMLINK_FORBIDDEN", child, "Symlinks are forbidden inside campus packages.")
			if dir.current_is_dir():
				var sub_res: ValidationResult = _check_no_symlinks(child)
				if not sub_res.is_valid():
					dir.list_dir_end()
					return sub_res
		item = dir.get_next()
	dir.list_dir_end()
	return ValidationResult.ok()
