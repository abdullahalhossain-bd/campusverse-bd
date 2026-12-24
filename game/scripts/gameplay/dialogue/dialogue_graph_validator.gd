class_name DialogueGraphValidator
extends RefCounted
## Validates a collection of Domain DialogueNode entities for broken links and cycles.


static func validate_graph(nodes_by_id: Dictionary, root_node_id: String = "") -> ValidationResult:
	var result := ValidationResult.new()
	if nodes_by_id.is_empty():
		result.add_error("DIALOGUE_GRAPH_EMPTY", "nodes", "Dialogue graph cannot be empty.")
		return result

	if not root_node_id.is_empty() and not nodes_by_id.has(root_node_id):
		result.add_error("DIALOGUE_ROOT_MISSING", "root_node_id", "Root node '%s' not found." % root_node_id)

	for key: Variant in nodes_by_id.keys():
		var node: DialogueNode = nodes_by_id[key]
		if node == null:
			result.add_error("DIALOGUE_NULL_NODE", str(key), "Dialogue node entry cannot be null.")
			continue
		if str(key) != node.node_id:
			result.add_error("DIALOGUE_KEY_MISMATCH", str(key), "Key '%s' does not match node_id '%s'." % [str(key), node.node_id])
		result.merge(node.validate(), node.node_id)
		for opt: DialogueOption in node.options:
			if opt == null:
				continue
			if not opt.next_node_id.is_empty() and not nodes_by_id.has(opt.next_node_id):
				result.add_error("DIALOGUE_MISSING_TARGET", "%s.%s" % [node.node_id, opt.option_id], "Target node '%s' does not exist." % opt.next_node_id)

	# Detect cycles using DFS 3-color marking (0=unvisited, 1=visiting, 2=done).
	var color: Dictionary = {}
	for key: Variant in nodes_by_id.keys():
		color[str(key)] = 0
	for key: Variant in nodes_by_id.keys():
		var id: String = str(key)
		if int(color[id]) == 0 and _dfs_has_cycle(id, nodes_by_id, color):
			result.add_error("DIALOGUE_CYCLE_DETECTED", id, "Dialogue graph contains a cycle involving '%s'." % id)
			break

	return result


static func _dfs_has_cycle(node_id: String, nodes_by_id: Dictionary, color: Dictionary) -> bool:
	color[node_id] = 1
	var node: DialogueNode = nodes_by_id.get(node_id, null)
	if node != null:
		for opt: DialogueOption in node.options:
			if opt == null or opt.next_node_id.is_empty() or not nodes_by_id.has(opt.next_node_id):
				continue
			var next_id: String = opt.next_node_id
			var next_color: int = int(color.get(next_id, 0))
			if next_color == 1:
				return true
			if next_color == 0 and _dfs_has_cycle(next_id, nodes_by_id, color):
				return true
	color[node_id] = 2
	return false
