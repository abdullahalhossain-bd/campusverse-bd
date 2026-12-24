class_name CampusContentBundle
extends RefCounted
## Format-independent container holding all validated data loaded from a single campus package.

var manifest: CampusManifest
var campus: Campus
var landmarks: Array[CampusLandmark] = []
var npcs: Array[Npc] = []
var npc_schedules: Array[NpcScheduleEntry] = []
var dialogues: Dictionary = {} # node_id (String) -> DialogueNode
var quests: Array[Quest] = []
var subjects: Array[Subject] = []
var timetable: Timetable


func _init(p_manifest: CampusManifest, p_campus: Campus) -> void:
	manifest = p_manifest
	campus = p_campus


func find_dialogue_node(node_id: String) -> DialogueNode:
	if not dialogues.has(node_id):
		return null
	return dialogues[node_id] as DialogueNode


func find_npc(npc_id: String) -> Npc:
	for npc: Npc in npcs:
		if npc != null and npc.id == npc_id:
			return npc
	return null


func find_quest(quest_id: String) -> Quest:
	for quest: Quest in quests:
		if quest != null and quest.id == quest_id:
			return quest
	return null
