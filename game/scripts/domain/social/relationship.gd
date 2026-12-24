class_name Relationship
extends RefCounted
## Tracks player affinity with a single NPC and derives a discrete relationship tier.

const MIN_AFFINITY: int = 0
const MAX_AFFINITY: int = 100

var npc_id: String
var affinity: int


func _init(p_npc_id: String, p_affinity: int = 0) -> void:
	npc_id = p_npc_id.strip_edges()
	affinity = clampi(p_affinity, MIN_AFFINITY, MAX_AFFINITY)


func adjust_affinity(delta: int) -> void:
	affinity = clampi(affinity + delta, MIN_AFFINITY, MAX_AFFINITY)


func get_tier() -> DomainEnums.RelationshipTier:
	if affinity >= 85:
		return DomainEnums.RelationshipTier.CLOSE_FRIEND
	if affinity >= 60:
		return DomainEnums.RelationshipTier.FRIEND
	if affinity >= 30:
		return DomainEnums.RelationshipTier.ACQUAINTANCE
	return DomainEnums.RelationshipTier.STRANGER


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(npc_id):
		result.add_error("RELATIONSHIP_INVALID_NPC", "npc_id", "Invalid NPC ID '%s'." % npc_id)
	if affinity < MIN_AFFINITY or affinity > MAX_AFFINITY:
		result.add_error("RELATIONSHIP_INVALID_AFFINITY", "affinity", "Affinity must be between %d and %d." % [MIN_AFFINITY, MAX_AFFINITY])
	return result
