class_name ContentDialogueRepository
extends DialogueRepository
## Implements DialogueRepository backed by validated CampusContentBundle data.

var _loader: CampusPackageLoader
var _cache: Dictionary = {} # campus_id.value -> CampusContentBundle


func _init(loader: CampusPackageLoader) -> void:
	_loader = loader


func find_node(campus_id: CampusId, node_id: String) -> DialogueNode:
	if _loader == null or campus_id == null or not campus_id.is_valid():
		return null
	var bundle: CampusContentBundle = null
	if _cache.has(campus_id.value):
		bundle = _cache[campus_id.value] as CampusContentBundle
	else:
		var res: Dictionary = _loader.load_bundle(campus_id)
		if not bool(res["ok"]):
			return null
		bundle = res["bundle"] as CampusContentBundle
		_cache[campus_id.value] = bundle
	if bundle == null:
		return null
	return bundle.find_dialogue_node(node_id)


func clear_cache() -> void:
	_cache.clear()
