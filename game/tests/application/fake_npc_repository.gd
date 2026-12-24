class_name FakeNpcRepository
extends NpcRepository
## In-memory fake NpcRepository supporting campus scoping and relationship save failure.

var npcs: Dictionary = {}
var relationships: Dictionary = {}
var fail_next_relationship_save: bool = false


func register_npc(npc: Npc, key_campus_id: String = "") -> void:
	var cid: String = key_campus_id if not key_campus_id.is_empty() else npc.campus_id.value
	npcs["%s::%s" % [cid, npc.id]] = npc


func find_by_id(campus_id: CampusId, npc_id: String) -> Npc:
	if campus_id == null:
		return null
	var key: String = "%s::%s" % [campus_id.value, npc_id]
	if not npcs.has(key):
		return null
	return npcs[key] as Npc


func get_relationship(player_id: String, npc_id: String) -> Relationship:
	var key: String = "%s::%s" % [player_id, npc_id]
	if not relationships.has(key):
		return null
	return relationships[key] as Relationship


func save_relationship(player_id: String, relationship: Relationship) -> ValidationResult:
	if fail_next_relationship_save:
		fail_next_relationship_save = false
		return ValidationResult.fail("STORAGE_WRITE_FAILED", "relationship", "Simulated relationship save failure.")
	relationships["%s::%s" % [player_id, relationship.npc_id]] = relationship
	return ValidationResult.ok()
