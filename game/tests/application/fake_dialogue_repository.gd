class_name FakeDialogueRepository
extends DialogueRepository
## In-memory fake DialogueRepository for Application Layer unit tests.

var nodes: Dictionary = {}


func register(campus_id: CampusId, node: DialogueNode) -> void:
	nodes["%s::%s" % [campus_id.value, node.node_id]] = node


func find_node(campus_id: CampusId, node_id: String) -> DialogueNode:
	if campus_id == null:
		return null
	var key: String = "%s::%s" % [campus_id.value, node_id]
	if not nodes.has(key):
		return null
	return nodes[key] as DialogueNode
