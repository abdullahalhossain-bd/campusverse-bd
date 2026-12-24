class_name SaveMigrator
extends RefCounted
## Schema versioning and migration pipeline for CampusVerse BD save documents.

const CURRENT_SCHEMA_VERSION: int = 2


static func create_empty_document() -> Dictionary:
	return {
		"schema_version": CURRENT_SCHEMA_VERSION,
		"players": {},
		"quests": {},
		"completed_quests": {},
		"relationships": {},
		"academics": {
			"subjects": {},
			"attendance": {},
			"exam_results": [],
			"gpa": 0.0,
		},
		"achievements": [],
		"progression": {
			"claimed_reward_ids": [],
			"unlocked_features": [],
		},
		"settings": {
			"language": "en",
		},
		"installed_campus_versions": {},
		"pending_transactions": [],
		"applied_tx_ids": [],
	}


static func migrate_to_current(raw: Dictionary) -> Dictionary:
	## Returns { "ok": bool, "data": Dictionary, "error": ValidationResult }.
	if not raw.has("schema_version"):
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_MISSING_VERSION", "schema_version", "Save document is missing schema_version."),
		}

	var version: int = int(raw["schema_version"])
	if version < 1:
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_INVALID_VERSION", "schema_version", "Unsupported save schema version %d." % version),
		}
	if version > CURRENT_SCHEMA_VERSION:
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail(
				"SAVE_UNSUPPORTED_FUTURE_VERSION",
				"schema_version",
				"Save schema version %d is newer than supported version %d." % [version, CURRENT_SCHEMA_VERSION]
			),
		}

	var data: Dictionary = raw.duplicate(true)
	if version == 1:
		data = _migrate_v1_to_v2(data)
		version = 2
	else:
		# Ensure journal & progression fields exist on earlier v2 documents.
		if not data.has("pending_transactions"):
			data["pending_transactions"] = []
		if not data.has("applied_tx_ids"):
			data["applied_tx_ids"] = []
		if not data.has("progression"):
			data["progression"] = {"claimed_reward_ids": [], "unlocked_features": []}

	if version != CURRENT_SCHEMA_VERSION:
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_MIGRATION_FAILED", "schema_version", "Failed to migrate save document to version %d." % CURRENT_SCHEMA_VERSION),
		}

	return {
		"ok": true,
		"data": data,
		"error": ValidationResult.ok(),
	}


static func _migrate_v1_to_v2(v1: Dictionary) -> Dictionary:
	var v2: Dictionary = v1.duplicate(true)
	v2["schema_version"] = 2
	if not v2.has("players"):
		v2["players"] = {}
	if not v2.has("quests"):
		v2["quests"] = {}
	if not v2.has("completed_quests"):
		v2["completed_quests"] = {}
	if not v2.has("relationships"):
		v2["relationships"] = {}
	if not v2.has("academics"):
		v2["academics"] = {
			"subjects": {},
			"attendance": {},
			"exam_results": [],
			"gpa": 0.0,
		}
	if not v2.has("achievements"):
		v2["achievements"] = []
	if not v2.has("progression"):
		v2["progression"] = {"claimed_reward_ids": [], "unlocked_features": []}
	if not v2.has("settings"):
		v2["settings"] = {"language": "en"}
	if not v2.has("installed_campus_versions"):
		v2["installed_campus_versions"] = {}
	if not v2.has("pending_transactions"):
		v2["pending_transactions"] = []
	if not v2.has("applied_tx_ids"):
		v2["applied_tx_ids"] = []
	return v2
