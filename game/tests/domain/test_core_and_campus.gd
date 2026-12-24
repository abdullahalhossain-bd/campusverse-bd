class_name TestCoreAndCampus
extends RefCounted
## Focused unit tests for Core value objects and Campus/Manifest domain rules.


static func run_all(t: DomainTestAssert) -> void:
	_test_validation_result(t)
	_test_domain_ids_and_paths(t)
	_test_semantic_version(t)
	_test_localized_text(t)
	_test_world_clock(t)
	_test_campus_id_and_campus(t)
	_test_campus_manifest(t)


static func _test_validation_result(t: DomainTestAssert) -> void:
	var ok_res: ValidationResult = ValidationResult.ok()
	t.assert_true(ok_res.is_valid(), "ValidationResult.ok() should be valid")
	var fail_res: ValidationResult = ValidationResult.fail("E_CODE", "name", "bad")
	t.assert_false(fail_res.is_valid(), "ValidationResult.fail() should be invalid")
	t.assert_true(fail_res.has_code("E_CODE"), "ValidationResult should retain error code")
	ok_res.merge(fail_res, "item")
	t.assert_false(ok_res.is_valid(), "Merged result should be invalid")
	t.assert_eq(ok_res.errors()[0].field, "item.name", "Merged field should be prefixed")


static func _test_domain_ids_and_paths(t: DomainTestAssert) -> void:
	t.assert_true(DomainId.is_valid_campus_id("bd.barishal.govt_syed_hatem_ali_college"), "Valid Hatem Ali College ID")
	t.assert_true(DomainId.is_valid_campus_id("bd.dhaka.notre_dame_college"), "Valid second campus ID")
	t.assert_false(DomainId.is_valid_campus_id("InvalidCampus"), "Uppercase/single-segment campus ID rejected")
	t.assert_true(DomainId.is_safe_relative_path("scenes/campus_entry.tscn"), "Safe relative path accepted")
	t.assert_false(DomainId.is_safe_relative_path("../escape.tscn"), "Traversal path rejected")
	t.assert_false(DomainId.is_safe_relative_path("/abs/path.tscn"), "Absolute path rejected")
	t.assert_true(DomainId.is_valid_entry_scene_path("scenes/campus_entry.tscn"), "Valid entry scene path accepted")
	t.assert_false(DomainId.is_valid_entry_scene_path("scripts/hack.gd"), "GDScript entry scene rejected")
	t.assert_true(DomainId.has_forbidden_extension("plugins/native.so"), "Native library extension flagged")
	t.assert_false(DomainId.has_forbidden_extension("assets/building.glb"), "GLB asset extension allowed")


static func _test_semantic_version(t: DomainTestAssert) -> void:
	var v1: SemanticVersion = SemanticVersion.try_parse("0.1.0")
	var v2: SemanticVersion = SemanticVersion.try_parse("0.2.0")
	t.assert_not_null(v1, "Valid semver parses")
	t.assert_null(SemanticVersion.try_parse("0.1"), "Incomplete semver rejected")
	t.assert_true(v2.is_at_least(v1), "0.2.0 >= 0.1.0")
	t.assert_false(v1.is_at_least(v2), "0.1.0 < 0.2.0")
	t.assert_eq(v1.to_version_string(), "0.1.0", "to_version_string formats cleanly")


static func _test_localized_text(t: DomainTestAssert) -> void:
	var name := LocalizedText.new("Government Syed Hatem Ali College", "সরকারি সৈয়দ হাতেম আলী কলেজ")
	t.assert_true(name.validate().is_valid(), "Bilingual LocalizedText is valid")
	t.assert_eq(name.resolve(DomainEnums.LanguageCode.EN), "Government Syed Hatem Ali College", "EN resolves EN")
	t.assert_eq(name.resolve(DomainEnums.LanguageCode.BN), "সরকারি সৈয়দ হাতেম আলী কলেজ", "BN resolves BN")
	var empty_text := LocalizedText.new("", "")
	t.assert_false(empty_text.validate().is_valid(), "Empty LocalizedText rejected")


static func _test_world_clock(t: DomainTestAssert) -> void:
	var clock := WorldClock.new(0, 1430)
	t.assert_eq(clock.format_hh_mm(), "23:50", "Formats 23:50")
	t.assert_true(clock.advance_minutes(20).is_valid(), "Advances across midnight")
	t.assert_eq(clock.day_index, 1, "Day rolls over to 1")
	t.assert_eq(clock.format_hh_mm(), "00:10", "Time rolls over to 00:10")
	t.assert_false(clock.advance_minutes(-5).is_valid(), "Negative delta rejected")


static func _test_campus_id_and_campus(t: DomainTestAssert) -> void:
	var cid: CampusId = CampusId.hatem_ali_college()
	t.assert_true(cid.is_valid(), "Hatem Ali College ID constant is valid")
	var campus := Campus.new(
		cid,
		LocalizedText.new("Government Syed Hatem Ali College", "সরকারি সৈয়দ হাতেম আলী কলেজ"),
		SemanticVersion.new(0, 1, 0),
		"main_gate",
		["main_gate", "academic_block"] as Array[String]
	)
	t.assert_true(campus.validate().is_valid(), "Valid campus passes validation")
	var bad_zone_campus := Campus.new(
		cid,
		LocalizedText.new("Test Campus"),
		SemanticVersion.new(0, 1, 0),
		"missing_zone",
		["main_gate"] as Array[String]
	)
	t.assert_true(bad_zone_campus.validate().has_code("CAMPUS_DEFAULT_ZONE_NOT_LISTED"), "Unlisted default zone caught")


static func _test_campus_manifest(t: DomainTestAssert) -> void:
	var valid_hash: String = "a".repeat(64)
	var files: Array[CampusManifestFile] = [
		CampusManifestFile.new("scenes/campus_entry.tscn", 1234, valid_hash),
	]
	var manifest := CampusManifest.new(
		1,
		CampusId.hatem_ali_college(),
		SemanticVersion.new(0, 1, 0),
		SemanticVersion.new(0, 1, 0),
		LocalizedText.new("Government Syed Hatem Ali College", "সরকারি সৈয়দ হাতেম আলী কলেজ"),
		"scenes/campus_entry.tscn",
		files
	)
	t.assert_true(manifest.validate().is_valid(), "Valid v1 manifest passes validation")
	t.assert_true(manifest.is_compatible_with_client(SemanticVersion.new(0, 1, 0)), "Exact min client version compatible")
	t.assert_false(manifest.is_compatible_with_client(SemanticVersion.new(0, 0, 9)), "Older client version rejected")

	var bad_files: Array[CampusManifestFile] = [
		CampusManifestFile.new("scenes/campus_entry.tscn", 1234, valid_hash),
		CampusManifestFile.new("scripts/payload.gd", 100, valid_hash),
	]
	var bad_manifest := CampusManifest.new(
		1,
		CampusId.hatem_ali_college(),
		SemanticVersion.new(0, 1, 0),
		SemanticVersion.new(0, 1, 0),
		LocalizedText.new("Test"),
		"scenes/campus_entry.tscn",
		bad_files
	)
	t.assert_true(bad_manifest.validate().has_code("MANIFEST_FILE_FORBIDDEN_TYPE"), "Forbidden .gd file rejected")
