class_name FileSystemPlayerRepository
extends PlayerRepository
## Persistent PlayerRepository backed by LocalSaveStore.

var _store: LocalSaveStore


func _init(store: LocalSaveStore) -> void:
	_store = store


func find_by_id(player_id: String) -> Player:
	if _store == null:
		return null
	var players: Dictionary = _store.document.get("players", {}) as Dictionary
	if not players.has(player_id):
		return null
	return SaveSerializer.deserialize_player(players[player_id])


func save(player: Player) -> ValidationResult:
	if _store == null:
		return ValidationResult.fail("STORAGE_NOT_READY", "store", "LocalSaveStore is required.")
	if player == null:
		return ValidationResult.fail("PLAYER_NULL", "player", "Cannot save a null player.")
	var players: Dictionary = _store.document.get("players", {}) as Dictionary
	var had_prev: bool = players.has(player.id)
	var prev_entry: Variant = players[player.id] if had_prev else null

	players[player.id] = SaveSerializer.serialize_player(player)
	_store.document["players"] = players

	var persist_res: ValidationResult = _store.persist()
	if not persist_res.is_valid():
		if had_prev:
			players[player.id] = prev_entry
		else:
			players.erase(player.id)
		_store.document["players"] = players
	return persist_res
