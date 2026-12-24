class_name DialogueNode
extends RefCounted
## Domain entity representing a single branching conversation node.

const MAX_BODY_LENGTH: int = 800

var node_id: String
var speaker_npc_id: String
var body: LocalizedText
var options: Array[DialogueOption] = []


func _init(
	p_node_id: String,
	p_speaker_npc_id: String,
	p_body: LocalizedText,
	p_options: Array[DialogueOption] = []
) -> void:
	node_id = p_node_id.strip_edges()
	speaker_npc_id = p_speaker_npc_id.strip_edges()
	body = p_body
	options = p_options.duplicate()


func is_terminal() -> bool:
	return options.is_empty()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(node_id):
		result.add_error("DIALOGUE_INVALID_NODE_ID", "node_id", "Invalid node ID '%s'." % node_id)
	if not speaker_npc_id.is_empty() and not DomainId.is_valid_entity_id(speaker_npc_id):
		result.add_error("DIALOGUE_INVALID_SPEAKER", "speaker_npc_id", "Invalid speaker NPC ID '%s'." % speaker_npc_id)
	if body == null:
		result.add_error("DIALOGUE_BODY_MISSING", "body", "Dialogue body text is required.")
	else:
		result.merge(body.validate(MAX_BODY_LENGTH), "body")

	var seen_options: Dictionary = {}
	for i: int in range(options.size()):
		var opt: DialogueOption = options[i]
		if opt == null:
			result.add_error("DIALOGUE_NULL_OPTION", "options[%d]" % i, "Dialogue option cannot be null.")
			continue
		result.merge(opt.validate(), "options[%d]" % i)
		if seen_options.has(opt.option_id):
			result.add_error("DIALOGUE_DUPLICATE_OPTION", "options[%d].option_id" % i, "Duplicate option ID '%s'." % opt.option_id)
		seen_options[opt.option_id] = true
	return result
