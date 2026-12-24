class_name EnterCampusUseCase
extends RefCounted
## Orchestrates validating and entering a locally installed campus for a player.

var _campus_repo: CampusRepository
var _player_repo: PlayerRepository


func _init(campus_repo: CampusRepository, player_repo: PlayerRepository) -> void:
	_campus_repo = campus_repo
	_player_repo = player_repo


func execute(player_id: String, campus_id: CampusId, requested_zone_id: String = "") -> UseCaseResult:
	if _campus_repo == null or _player_repo == null:
		return UseCaseResult.fail("REPOSITORY_MISSING", "", "Campus and player repositories are required.")
	if not DomainId.is_valid_entity_id(player_id):
		return UseCaseResult.fail("PLAYER_INVALID_ID", "player_id", "Invalid player ID '%s'." % player_id)
	if campus_id == null or not campus_id.is_valid():
		return UseCaseResult.fail("CAMPUS_ID_INVALID", "campus_id", "Target campus ID is invalid.")

	var player: Player = _player_repo.find_by_id(player_id)
	if player == null:
		return UseCaseResult.fail("PLAYER_NOT_FOUND", "player_id", "Player '%s' was not found." % player_id)

	if not _campus_repo.is_available(campus_id):
		return UseCaseResult.fail("CAMPUS_UNAVAILABLE", "campus_id", "Campus '%s' is not available." % campus_id.value)

	var campus: Campus = _campus_repo.find_by_id(campus_id)
	if campus == null:
		return UseCaseResult.fail("CAMPUS_NOT_FOUND", "campus_id", "Campus '%s' could not be loaded." % campus_id.value)

	var campus_validation: ValidationResult = campus.validate()
	if not campus_validation.is_valid():
		return UseCaseResult.from_validation(campus_validation)

	var target_zone: String = requested_zone_id.strip_edges()
	if target_zone.is_empty():
		target_zone = campus.default_zone_id
	elif not DomainId.is_valid_entity_id(target_zone):
		return UseCaseResult.fail("CAMPUS_INVALID_ZONE", "requested_zone_id", "Invalid spawn zone ID '%s'." % target_zone)
	elif not campus.zone_ids.is_empty() and not campus.has_zone(target_zone):
		return UseCaseResult.fail("CAMPUS_ZONE_NOT_FOUND", "requested_zone_id", "Zone '%s' does not exist in campus '%s'." % [target_zone, campus.id.value])

	var prev_campus: CampusId = player.active_campus_id
	var prev_zone: String = player.current_zone_id

	var move_result: ValidationResult = player.move_to_campus(campus.id, target_zone)
	if not move_result.is_valid():
		return UseCaseResult.from_validation(move_result)

	var save_result: ValidationResult = _player_repo.save(player)
	if not save_result.is_valid():
		player.active_campus_id = prev_campus
		player.current_zone_id = prev_zone
		return UseCaseResult.from_validation(save_result)

	return UseCaseResult.ok({
		"player": player,
		"campus": campus,
		"spawn_zone_id": target_zone,
	})
