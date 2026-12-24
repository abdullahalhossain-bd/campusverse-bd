class_name FileSystemNpcRepository
extends NpcRepository
## Persistent NpcRepository backed by LocalSaveStore for relationship state
## plus an injectable in-memory NPC definition registry (keeps NPC content data separate from saves).

var _store: LocalSaveStore
var _npc_definitions: Dictionary = {}


func _init(store: LocalSaveStore) -> void:
	_store = store


func register_npc_definition(npc: Npc) -> void:
	if npc == null or npc.campus_id == null:
		return
	_npc_definitions["%s::%s" % [npc.campus_id.value, npc.id]] = npc


func find_by_id(campus_id: CampusId, npc_id: String) -> Npc:
	if campus_id == null:
		return null
	var key: String = "%s::%s" % [campus_id.value, npc_id]
	if not _npc_definitions.has(key):
		return null
	return _npc_definitions[key] as Npc


func get_relationship(player_id: String, npc_id: String) -> Relationship:
	if _store == null:
		return null
	var rels: Dictionary = _store.document.get("relationships", {}) as Dictionary
	var key: String = "%s::%s" % [player_id, npc_id]
	if not rels.has(key):
		return null
	return SaveSerializer.deserialize_relationship(rels[key])


func save_relationship(player_id: String, relationship: Relationship) -> ValidationResult:
	if _store == null:
		return ValidationResult.fail("STORAGE_NOT_READY", "store", "LocalSaveStore is required.")
	if relationship == null:
		return ValidationResult.fail("RELATIONSHIP_NULL", "relationship", "Cannot save null relationship.")
	var rels: Dictionary = _store.document.get("relationships", {}) as Dictionary
	var key: String = "%s::%s" % [player_id, relationship.npc_id]
	var had_prev: bool = rels.has(key)
	var prev_entry: Variant = rels[key] if had_prev else null

	rels[key] = SaveSerializer.serialize_relationship(relationship)
	_store.document["relationships"] = rels

	var persist_res: ValidationResult = _store.persist()
	if not persist_res.is_valid():
		if had_prev:
			rels[key] = prev_entry
		else:
			rels.erase(key)
		_store.document["relationships"] = rels
	return persist_res
