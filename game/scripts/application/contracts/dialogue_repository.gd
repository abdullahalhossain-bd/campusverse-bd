class_name DialogueRepository
extends RefCounted
## Repository contract for loading campus-scoped DialogueNode data.


func find_node(_campus_id: CampusId, _node_id: String) -> DialogueNode:
	## Returns the DialogueNode for campus_id and node_id, or null if not found.
	return null
