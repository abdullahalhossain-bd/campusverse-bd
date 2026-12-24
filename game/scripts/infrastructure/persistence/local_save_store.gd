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
## Test fault injection for journaled quest transaction: "after_journal", "before_commit", "during_recovery".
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
			loaded_from_backup = (i > 0)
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
	## Executes a journaled, idempotent quest-completion commit across quest state,
	## completed quest IDs, and player RPG XP inside the single save document.
	if player == null or quest == null or quest.campus_id == null:
		return ValidationResult.fail("TX_INVALID_INPUT", "", "Player, quest, and campus_id are required.")

	var tx_id: String = "quest_complete::%s::%s::%s" % [player.id, quest.campus_id.value, quest.id]
	var prev_doc: Dictionary = document.duplicate(true)

	# Stage 1: Persist durable pending transaction journal entry BEFORE mutating progress.
	var pending: Array = _get_pending_transactions()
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

	if inject_tx_fail_stage == "after_journal":
		inject_tx_fail_stage = ""
		return ValidationResult.fail("TX_INTERRUPTED_AFTER_JOURNAL", "pending_transactions", "Simulated interruption after writing journal entry.")

	if inject_tx_fail_stage == "before_commit":
		inject_tx_fail_stage = ""
		return ValidationResult.fail("TX_INTERRUPTED_BEFORE_COMMIT", "pending_transactions", "Simulated interruption before committing transaction.")

	# Stage 2: Apply idempotent completion mutations + clear pending entry in one persist().
	var apply_res: ValidationResult = _apply_quest_completion_entry(tx_entry)
	if not apply_res.is_valid():
		document = prev_doc
		return apply_res

	_remove_pending_tx(tx_id)
	var commit_res: ValidationResult = persist()
	if not commit_res.is_valid():
		# Journal entry remains on disk from Stage 1 so startup recovery will reconcile cleanly.
		return commit_res

	return ValidationResult.ok()


func recover_pending_transactions() -> ValidationResult:
	var pending: Array = _get_pending_transactions()
	if pending.is_empty():
		return ValidationResult.ok()

	if inject_tx_fail_stage == "during_recovery":
		inject_tx_fail_stage = ""
		return ValidationResult.fail("TX_RECOVERY_FAILED", "pending_transactions", "Simulated failure during pending transaction recovery.")

	var remaining: Array = []
	var recovered_any: bool = false
	for raw_tx: Variant in pending:
		if typeof(raw_tx) != TYPE_DICTIONARY:
			continue
		var tx: Dictionary = raw_tx as Dictionary
		if str(tx.get("type", "")) == "quest_completion":
			var apply_res: ValidationResult = _apply_quest_completion_entry(tx)
			if not apply_res.is_valid():
				return apply_res
			recovered_tx_count += 1
			recovered_any = true
		else:
			remaining.append(tx)

	if recovered_any:
		document["pending_transactions"] = remaining
		var persist_res: ValidationResult = persist()
		if not persist_res.is_valid():
			return ValidationResult.fail("TX_RECOVERY_PERSIST_FAILED", "pending_transactions", "Recovered transactions could not be persisted.")
	return ValidationResult.ok()


func _apply_quest_completion_entry(tx: Dictionary) -> ValidationResult:
	var tx_id: String = str(tx.get("tx_id", ""))
	if tx_id.is_empty():
		return ValidationResult.fail("TX_MISSING_ID", "tx_id", "Transaction entry missing tx_id.")

	var applied_ids: Array = _get_applied_tx_ids()
	if applied_ids.has(tx_id):
		return ValidationResult.ok()

	var player_id: String = str(tx.get("player_id", ""))
	var campus_id_str: String = str(tx.get("campus_id", ""))
	var quest_id: String = str(tx.get("quest_id", ""))
	var awarded_xp: int = int(tx.get("awarded_xp", 0))

	# 1. Update player snapshot (ensure XP matches idempotent completion exactly once).
	var players: Dictionary = document.get("players", {}) as Dictionary
	if tx.has("player_snapshot") and typeof(tx["player_snapshot"]) == TYPE_DICTIONARY:
		players[player_id] = (tx["player_snapshot"] as Dictionary).duplicate(true)
	elif players.has(player_id) and typeof(players[player_id]) == TYPE_DICTIONARY:
		var pd: Dictionary = (players[player_id] as Dictionary).duplicate(true)
		pd["rpg_xp"] = int(pd.get("rpg_xp", 0)) + awarded_xp
		players[player_id] = pd
	document["players"] = players

	# 2. Update quest snapshot to COMPLETED.
	var quests: Dictionary = document.get("quests", {}) as Dictionary
	var q_key: String = "%s::%s" % [campus_id_str, quest_id]
	if tx.has("quest_snapshot") and typeof(tx["quest_snapshot"]) == TYPE_DICTIONARY:
		var qd: Dictionary = (tx["quest_snapshot"] as Dictionary).duplicate(true)
		qd["state"] = int(DomainEnums.QuestState.COMPLETED)
		quests[q_key] = qd
	document["quests"] = quests

	# 3. Record completed quest ID.
	var completed_map: Dictionary = document.get("completed_quests", {}) as Dictionary
	var c_key: String = "%s::%s" % [player_id, campus_id_str]
	var c_list: Array = []
	if completed_map.has(c_key) and typeof(completed_map[c_key]) == TYPE_ARRAY:
		c_list = (completed_map[c_key] as Array).duplicate()
	if not c_list.has(quest_id):
		c_list.append(quest_id)
	completed_map[c_key] = c_list
	document["completed_quests"] = completed_map

	# 4. Record applied tx_id for idempotency across retries/restarts.
	applied_ids.append(tx_id)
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
