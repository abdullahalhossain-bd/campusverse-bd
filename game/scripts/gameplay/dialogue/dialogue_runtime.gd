class_name DialogueRuntime
extends RefCounted
## Lightweight conversation runtime reusing Domain DialogueNode & DialogueOption.
## Supports conditional branches, controlled actions, and loop protection.

enum State {
	IDLE,
	ACTIVE,
	ENDED,
}

signal conversation_started(node: DialogueNode)
signal node_changed(node: DialogueNode)
signal action_requested(action: DialogueAction)
signal conversation_ended()

var state: State = State.IDLE
var current_node: DialogueNode = null
var active_npc_id: String = ""
var max_steps: int = 32

var _nodes_by_id: Dictionary = {} # node_id -> DialogueNode
var _option_conditions: Dictionary = {} # "node_id::option_id" -> DialogueCondition
var _option_actions: Dictionary = {} # "node_id::option_id" -> DialogueAction
var _node_actions: Dictionary = {} # node_id -> DialogueAction
var _visited_nodes: Dictionary = {} # node_id -> bool
var _step_count: int = 0


func configure(
	nodes: Dictionary,
	p_option_conditions: Dictionary = {},
	p_option_actions: Dictionary = {},
	p_node_actions: Dictionary = {}
) -> ValidationResult:
	end_conversation()
	var check: ValidationResult = DialogueGraphValidator.validate_graph(nodes)
	if not check.is_valid():
		return check
	_nodes_by_id = nodes.duplicate()
	_option_conditions = p_option_conditions.duplicate()
	_option_actions = p_option_actions.duplicate()
	_node_actions = p_node_actions.duplicate()
	return ValidationResult.ok()


func start_conversation(start_node_id: String, npc_id: String = "") -> ValidationResult:
	if not _nodes_by_id.has(start_node_id):
		return ValidationResult.fail("DIALOGUE_NODE_NOT_FOUND", "start_node_id", "Start node '%s' not found." % start_node_id)
	var node: DialogueNode = _nodes_by_id[start_node_id]
	if not npc_id.is_empty() and not node.speaker_npc_id.is_empty() and node.speaker_npc_id != npc_id:
		return ValidationResult.fail("DIALOGUE_SPEAKER_MISMATCH", "npc_id", "Start node speaker '%s' does not match NPC '%s'." % [node.speaker_npc_id, npc_id])

	_visited_nodes.clear()
	_step_count = 0
	active_npc_id = npc_id if not npc_id.is_empty() else node.speaker_npc_id
	current_node = node
	_visited_nodes[node.node_id] = true
	state = State.ACTIVE
	conversation_started.emit(current_node)
	_emit_node_action(current_node.node_id)
	return ValidationResult.ok()


func get_available_options(quests_by_id: Dictionary = {}) -> Array[DialogueOption]:
	var available: Array[DialogueOption] = []
	if state != State.ACTIVE or current_node == null:
		return available
	for opt: DialogueOption in current_node.options:
		if opt == null:
			continue
		var key: String = _option_key(current_node.node_id, opt.option_id)
		var cond: DialogueCondition = _option_conditions.get(key, null)
		if cond == null or cond.evaluate(quests_by_id):
			available.append(opt)
	return available


func select_option(option_id: String, quests_by_id: Dictionary = {}) -> ValidationResult:
	if state != State.ACTIVE or current_node == null:
		return ValidationResult.fail("DIALOGUE_NOT_ACTIVE", "state", "No active conversation.")

	var chosen: DialogueOption = null
	for opt: DialogueOption in get_available_options(quests_by_id):
		if opt.option_id == option_id:
			chosen = opt
			break
	if chosen == null:
		return ValidationResult.fail("DIALOGUE_INVALID_OPTION", "option_id", "Option '%s' is not available on node '%s'." % [option_id, current_node.node_id])

	var key: String = _option_key(current_node.node_id, chosen.option_id)
	if _option_actions.has(key):
		var opt_action: DialogueAction = _option_actions[key]
		if opt_action != null:
			action_requested.emit(opt_action)
			if opt_action.kind == DialogueAction.Kind.END_CONVERSATION:
				end_conversation()
				return ValidationResult.ok()

	if chosen.next_node_id.is_empty():
		end_conversation()
		return ValidationResult.ok()

	if not _nodes_by_id.has(chosen.next_node_id):
		end_conversation()
		return ValidationResult.fail("DIALOGUE_MISSING_TARGET", "next_node_id", "Target node '%s' is missing." % chosen.next_node_id)

	_step_count += 1
	if _visited_nodes.has(chosen.next_node_id) or _step_count > max_steps:
		end_conversation()
		return ValidationResult.fail("DIALOGUE_LOOP_PREVENTED", "next_node_id", "Loop or step limit reached at node '%s'." % chosen.next_node_id)

	current_node = _nodes_by_id[chosen.next_node_id]
	_visited_nodes[current_node.node_id] = true
	node_changed.emit(current_node)
	_emit_node_action(current_node.node_id)
	return ValidationResult.ok()


func end_conversation() -> void:
	if state == State.IDLE and current_node == null:
		return
	current_node = null
	active_npc_id = ""
	_visited_nodes.clear()
	_step_count = 0
	state = State.ENDED
	conversation_ended.emit()


static func _option_key(node_id: String, option_id: String) -> String:
	return "%s::%s" % [node_id, option_id]


func _emit_node_action(node_id: String) -> void:
	if _node_actions.has(node_id):
		var act: DialogueAction = _node_actions[node_id]
		if act != null:
			action_requested.emit(act)
