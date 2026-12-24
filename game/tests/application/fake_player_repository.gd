class_name FakePlayerRepository
extends PlayerRepository
## In-memory fake PlayerRepository supporting injectable save failure.

var players: Dictionary = {}
var fail_next_save: bool = false


func register(player: Player) -> void:
	players[player.id] = player


func find_by_id(player_id: String) -> Player:
	if not players.has(player_id):
		return null
	return players[player_id] as Player


func save(player: Player) -> ValidationResult:
	if fail_next_save:
		fail_next_save = false
		return ValidationResult.fail("STORAGE_WRITE_FAILED", "player", "Simulated player save failure.")
	players[player.id] = player
	return ValidationResult.ok()
