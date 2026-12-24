class_name LocalSaveStore
extends RefCounted
## Coordinates versioned JSON save documents, migrations, transaction journal recovery,
## corruption detection, backup recovery, and recoverable writes via AtomicFileStore.

const DEFAULT_SAVE_PATH: String = "user://saves/save_v2.json"

var save_path: String
var file_store: AtomicFileStore
var document: Dictionary = {}
var loaded_from_backup: bool = false
var last_load_source: String = ""
var is_missing_save: bool = false
var recovered_tx_count: int = 0
## Test fault injection: "after_journal", "before_commit", "commit_persist", "during_recovery".
var inject_tx_fail_stage: String = ""


func _init(p_save_path: String = DEFAULT_SAVE_PATH, p_file_store: AtomicFileStore = null) -> void:
	save_path = p_save_path.strip_edges()
	file_store = p_file_store if p_file_store != null else AtomicFileStore.new()
	document = SaveMigrator.create_empty_document()


func load_document() -> ValidationResult:
	loaded_from_backup = false
	last_load_source = ""
	is_missing_save = false
	recovered_tx_count = 0

	if not AtomicFileStore.is_allowed_write_path(save_path):
		return ValidationResult.fail("SAVE_FORBIDDEN_PATH", "save_path", "Save path '%s' is forbidden." % save_path)

	var candidates: Array[String] = file_store.read_candidates(save_path)
	if candidates.is_empty():
		is_missing_save = true
		document = SaveMigrator.create_empty_document()
		return ValidationResult.ok()

	var last_error: ValidationResult = ValidationResult.fail("SAVE_LOAD_FAILED", "save_path", "No valid save file found.")
	var loaded: bool = false
	for i: int in range(candidates.size()):
		var candidate_path: String = candidates[i]
		var parse_res: Dictionary = _read_and_parse_file(candidate_path)
		if bool(parse_res["ok"]):
			document = parse_res["data"] as Dictionary
			last_load_source = candidate_path
			loaded_from_backup = (candidate_path != save_path)
			loaded = true
			break
		last_error = parse_res["error"] as ValidationResult
		if i == 0 and last_error.has_code("SAVE_UNSUPPORTED_FUTURE_VERSION"):
			return last_error

	if not loaded:
		return last_error

	# Recover any pending journaled transactions before repositories expose progress data.
	var recovery_res: ValidationResult = recover_pending_transactions()
	if not recovery_res.is_valid():
		return recovery_res
	return ValidationResult.ok()


func persist() -> ValidationResult:
	if not AtomicFileStore.is_allowed_write_path(save_path):
		return ValidationResult.fail("SAVE_FORBIDDEN_PATH", "save_path", "Save path '%s' is forbidden." % save_path)
	document["schema_version"] = SaveMigrator.CURRENT_SCHEMA_VERSION
	var json_text: String = JSON.stringify(document, "\t")
	return file_store.write_text_recoverable(save_path, json_text)


func commit_quest_completion(player: Player, quest: Quest, awarded_xp: int) -> ValidationResult:
	## Commits quest state, completed IDs, and player XP through a durable journal.
	if player == null or quest == null or quest.campus_id == null:
		return ValidationResult.fail("TX_INVALID_INPUT", "", "Player, quest, and campus_id are required.")
	if awarded_xp < 0:
		return ValidationResult.fail("TX_INVALID_XP", "awarded_xp", "Awarded XP cannot be negative.")

	var tx_id: String = "quest_complete::%s::%s::%s" % [player.id, quest.campus_id.value, quest.id]
	if _get_applied_tx_ids().has(tx_id):
		return ValidationResult.ok()

	var prev_doc: Dictionary = document.duplicate(true)
	var pending: Array = _get_pending_transactions()
	for raw_tx: Variant in pending:
		if typeof(raw_tx) == TYPE_DICTIONARY and str((raw_tx as Dictionary).get("tx_id", "")) == tx_id:
			var retry_recovery: ValidationResult = recover_pending_transactions()
			if not retry_recovery.is_valid():
				return retry_recovery
			return ValidationResult.ok() if _get_applied_tx_ids().has(tx_id) else ValidationResult.fail("TX_PENDING_NOT_APPLIED", "pending_transactions", "Existing transaction was not applied during recovery.")

	var tx_entry: Dictionary = {
			"tx_id": tx_id,
		"type": "quest_completion",
		"player_id": player.id,
		"campus_id": quest.campus_id.value,
		"quest_id": quest.id,
		"awarded_xp": awarded_xp,
		"player_snapshot": SaveSerializer.serialize_player(player),
		"quest_snapshot": SaveSerializer.serialize_quest(quest),
	}
	pending.append(tx_entry)
	document["pending_transactions"] = pending

	var journal_res: ValidationResult = persist()
	if not journal_res.is_valid():
		document = prev_doc
		return journal_res
	var durable_journal_doc: Dictionary = document.duplicate(true)

	if inject_tx_fail_stage == "after_journal":
		inject_tx_fail_stage = ""
		return ValidationResult.fail("TX_INTERRUPTED_AFTER_JOURNAL", "pending_transactions", "Simulated interruption after writing journal entry.")
	if inject_tx_fail_stage == "before_commit":
		inject_tx_fail_stage = ""
		return ValidationResult.fail("TX_INTERRUPTED_BEFORE_COMMIT", "pending_transactions", "Simulated interruption before committing transaction.")

	var apply_res: ValidationResult = _apply_quest_completion_entry(tx_entry)
	if not apply_res.is_valid():
		document = durable_journal_doc
		return apply_res

	_remove_pending_tx(tx_id)
	if inject_tx_fail_stage == "commit_persist":
		inject_tx_fail_stage = ""
		document = durable_journal_doc
		var injected_recovery: ValidationResult = recover_pending_transactions()
		if injected_recovery.is_valid() and _get_applied_tx_ids().has(tx_id):
			return ValidationResult.ok()
		document = durable_journal_doc
		return ValidationResult.fail("TX_COMMIT_RECOVERY_FAILED", "pending_transactions", "Injected commit persistence failure could not be reconciled.")
	var commit_res: ValidationResult = persist()
	if not commit_res.is_valid():
		# Reconcile this process with the durable journal. A successful replay means
		# the logical transaction committed despite the failed promotion attempt.
		document = durable_journal_doc
		var recovery_res: ValidationResult = recover_pending_transactions()
		if recovery_res.is_valid() and _get_applied_tx_ids().has(tx_id):
			return ValidationResult.ok()
		document = durable_journal_doc
		return ValidationResult.fail(
			"TX_COMMIT_RECOVERY_FAILED",
			"pending_transactions",
			"Commit persistence failed and journal replay could not be completed. Commit: %s; recovery: %s" % ["commit persistence failed", "journal recovery failed"]
		)

	return ValidationResult.ok()


func recover_pending_transactions() -> ValidationResult:
	var raw_pending: Variant = document.get("pending_transactions", [])
	if typeof(raw_pending) != TYPE_ARRAY:
		return ValidationResult.fail("TX_JOURNAL_INVALID", "pending_transactions", "Transaction journal must be an array.")
	var pending: Array = (raw_pending as Array).duplicate(true)
	if pending.is_empty():
		return ValidationResult.ok()

	if inject_tx_fail_stage == "during_recovery":
		inject_tx_fail_stage = ""
		return ValidationResult.fail("TX_RECOVERY_FAILED", "pending_transactions", "Simulated failure during pending transaction recovery.")

	# Validate the complete journal before changing any progress data. Never silently
	# discard malformed or unknown entries.
	for i: int in range(pending.size()):
		if typeof(pending[i]) != TYPE_DICTIONARY:
			return ValidationResult.fail("TX_JOURNAL_INVALID", "pending_transactions[%d]" % i, "Journal entry must be an object.")
		var tx: Dictionary = pending[i] as Dictionary
		if str(tx.get("type", "")) != "quest_completion":
			return ValidationResult.fail("TX_JOURNAL_UNKNOWN_TYPE", "pending_transactions[%d].type" % i, "Unsupported transaction type '%s'." % str(tx.get("type", "")))
		var validation: ValidationResult = _validate_quest_completion_entry(tx)
		if not validation.is_valid():
			return validation

	var original_doc: Dictionary = document.duplicate(true)
	var applied_count: int = 0
	for raw_tx: Variant in pending:
		var apply_res: ValidationResult = _apply_quest_completion_entry(raw_tx as Dictionary)
		if not apply_res.is_valid():
			document = original_doc
			return apply_res
		applied_count += 1

	document["pending_transactions"] = []
	var persist_res: ValidationResult = persist()
	if not persist_res.is_valid():
		document = original_doc
		return ValidationResult.fail("TX_RECOVERY_PERSIST_FAILED", "pending_transactions", "Recovered transactions could not be persisted: %s" % "filesystem persistence failed")
	recovered_tx_count += applied_count
	return ValidationResult.ok()


func _validate_quest_completion_entry(tx: Dictionary) -> ValidationResult:
	var required_strings: Array[String] = ["tx_id", "player_id", "campus_id", "quest_id"]
	for key: String in required_strings:
		if str(tx.get(key, "")).strip_edges().is_empty():
			return ValidationResult.fail("TX_JOURNAL_INVALID", key, "Transaction journal field '%s' is required." % key)
	var xp_value: Variant = tx.get("awarded_xp", null)
	if (typeof(xp_value) != TYPE_INT and typeof(xp_value) != TYPE_FLOAT) or int(xp_value) < 0 or float(xp_value) != float(int(xp_value)):
		return ValidationResult.fail("TX_JOURNAL_INVALID", "awarded_xp", "Transaction XP must be a non-negative whole number.")
	if typeof(tx.get("player_snapshot", null)) != TYPE_DICTIONARY:
		return ValidationResult.fail("TX_JOURNAL_INVALID", "player_snapshot", "Player snapshot is required.")
	if typeof(tx.get("quest_snapshot", null)) != TYPE_DICTIONARY:
		return ValidationResult.fail("TX_JOURNAL_INVALID", "quest_snapshot", "Quest snapshot is required.")
	return ValidationResult.ok()



func _apply_quest_completion_entry(tx: Dictionary) -> ValidationResult:
	var validation: ValidationResult = _validate_quest_completion_entry(tx)
	if not validation.is_valid():
		return validation
	var tx_id: String = str(tx["tx_id"])
	var applied_ids: Array = _get_applied_tx_ids()
	if applied_ids.has(tx_id):
		return ValidationResult.ok()

	var player_id: String = str(tx["player_id"])
	var campus_id_str: String = str(tx["campus_id"])
	var quest_id: String = str(tx["quest_id"])
	var players_value: Variant = document.get("players", {})
	var quests_value: Variant = document.get("quests", {})
	var completed_value: Variant = document.get("completed_quests", {})
	if typeof(players_value) != TYPE_DICTIONARY or typeof(quests_value) != TYPE_DICTIONARY or typeof(completed_value) != TYPE_DICTIONARY:
		return ValidationResult.fail("TX_PROGRESS_CORRUPTED", "", "Player, quest, and completion collections must be objects.")
	var players: Dictionary = (players_value as Dictionary).duplicate(true)
	var quests: Dictionary = (quests_value as Dictionary).duplicate(true)
	var completed_map: Dictionary = (completed_value as Dictionary).duplicate(true)
	var c_key: String = "%s::%s" % [player_id, campus_id_str]
	var completed_ids: Array = []
	if completed_map.has(c_key):
		if typeof(completed_map[c_key]) != TYPE_ARRAY:
			return ValidationResult.fail("TX_PROGRESS_CORRUPTED", c_key, "Completed quest IDs must be an array.")
		completed_ids = (completed_map[c_key] as Array).duplicate()

	players[player_id] = (tx["player_snapshot"] as Dictionary).duplicate(true)
	var q_key: String = "%s::%s" % [campus_id_str, quest_id]
	var quest_snapshot: Dictionary = (tx["quest_snapshot"] as Dictionary).duplicate(true)
	quest_snapshot["state"] = int(DomainEnums.QuestState.COMPLETED)
	quests[q_key] = quest_snapshot
	if not completed_ids.has(quest_id):
		completed_ids.append(quest_id)
	completed_map[c_key] = completed_ids

	applied_ids.append(tx_id)
	document["players"] = players
	document["quests"] = quests
	document["completed_quests"] = completed_map
	document["applied_tx_ids"] = applied_ids
	return ValidationResult.ok()



func _get_pending_transactions() -> Array:
	if typeof(document.get("pending_transactions", null)) != TYPE_ARRAY:
		document["pending_transactions"] = []
	return (document["pending_transactions"] as Array).duplicate(true)


func _get_applied_tx_ids() -> Array:
	if typeof(document.get("applied_tx_ids", null)) != TYPE_ARRAY:
		document["applied_tx_ids"] = []
	return (document["applied_tx_ids"] as Array).duplicate()


func _remove_pending_tx(tx_id: String) -> void:
	var pending: Array = _get_pending_transactions()
	var filtered: Array = []
	for raw_tx: Variant in pending:
		if typeof(raw_tx) == TYPE_DICTIONARY and str((raw_tx as Dictionary).get("tx_id", "")) == tx_id:
			continue
		filtered.append(raw_tx)
	document["pending_transactions"] = filtered


func _read_and_parse_file(path: String) -> Dictionary:
	var raw_text: String = FileAccess.get_file_as_string(path)
	if raw_text.strip_edges().is_empty():
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_CORRUPTED", path, "Save file is empty."),
		}
	var json := JSON.new()
	var err: Error = json.parse(raw_text)
	if err != OK:
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_CORRUPTED", path, "Invalid JSON in save file (line %d)." % json.get_error_line()),
		}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {
			"ok": false,
			"data": {},
			"error": ValidationResult.fail("SAVE_INVALID_FORMAT", path, "Save root JSON value must be an object."),
		}
	return SaveMigrator.migrate_to_current(json.data as Dictionary)
