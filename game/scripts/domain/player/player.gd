class_name Player
extends RefCounted
## Domain entity for the player character. RPG XP is explicitly separate from academic GPA.

const MAX_ENERGY: int = 100

var id: String
var display_name: String
var active_campus_id: CampusId
var current_zone_id: String
var avatar: AvatarConfig
var inventory: Inventory
var rpg_xp: int
var energy: int


func _init(
	p_id: String,
	p_display_name: String,
	p_active_campus_id: CampusId,
	p_current_zone_id: String = "",
	p_avatar: AvatarConfig = null,
	p_inventory: Inventory = null,
	p_rpg_xp: int = 0,
	p_energy: int = MAX_ENERGY
) -> void:
	id = p_id.strip_edges()
	display_name = p_display_name.strip_edges()
	active_campus_id = p_active_campus_id
	current_zone_id = p_current_zone_id.strip_edges()
	avatar = p_avatar if p_avatar != null else AvatarConfig.new()
	inventory = p_inventory if p_inventory != null else Inventory.new()
	rpg_xp = maxi(0, p_rpg_xp)
	energy = clampi(p_energy, 0, MAX_ENERGY)


func add_rpg_xp(amount: int) -> ValidationResult:
	if amount < 0:
		return ValidationResult.fail("XP_NEGATIVE_DELTA", "amount", "Cannot add negative RPG XP.")
	rpg_xp += amount
	return ValidationResult.ok()


func restore_energy(amount: int) -> ValidationResult:
	if amount < 0:
		return ValidationResult.fail("ENERGY_NEGATIVE_DELTA", "amount", "Cannot restore negative energy.")
	energy = clampi(energy + amount, 0, MAX_ENERGY)
	return ValidationResult.ok()


func consume_energy(amount: int) -> ValidationResult:
	if amount < 0:
		return ValidationResult.fail("ENERGY_NEGATIVE_DELTA", "amount", "Cannot consume negative energy.")
	energy = clampi(energy - amount, 0, MAX_ENERGY)
	return ValidationResult.ok()


func move_to_campus(campus_id: CampusId, entry_zone_id: String) -> ValidationResult:
	if campus_id == null or not campus_id.is_valid():
		return ValidationResult.fail("CAMPUS_ID_INVALID", "campus_id", "Target campus ID is invalid.")
	if not entry_zone_id.is_empty() and not DomainId.is_valid_entity_id(entry_zone_id):
		return ValidationResult.fail("PLAYER_INVALID_ZONE", "entry_zone_id", "Invalid entry zone ID '%s'." % entry_zone_id)
	active_campus_id = campus_id
	current_zone_id = entry_zone_id
	return ValidationResult.ok()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(id):
		result.add_error("PLAYER_INVALID_ID", "id", "Invalid player ID '%s'." % id)
	if display_name.is_empty() or display_name.length() > 64:
		result.add_error("PLAYER_INVALID_NAME", "display_name", "Player display name must be 1..64 characters.")
	if active_campus_id == null:
		result.add_error("CAMPUS_ID_MISSING", "active_campus_id", "Active campus ID is required.")
	else:
		result.merge(active_campus_id.validate(), "active_campus_id")
	if not current_zone_id.is_empty() and not DomainId.is_valid_entity_id(current_zone_id):
		result.add_error("PLAYER_INVALID_ZONE", "current_zone_id", "Invalid current zone ID '%s'." % current_zone_id)
	if rpg_xp < 0:
		result.add_error("XP_INVALID", "rpg_xp", "RPG XP cannot be negative.")
	if energy < 0 or energy > MAX_ENERGY:
		result.add_error("ENERGY_INVALID", "energy", "Player energy must be between 0 and %d." % MAX_ENERGY)
	if avatar != null:
		result.merge(avatar.validate(), "avatar")
	return result
