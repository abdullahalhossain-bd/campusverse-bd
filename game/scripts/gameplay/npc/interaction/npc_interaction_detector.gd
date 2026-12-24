class_name NpcInteractionDetector
extends RefCounted
## Detects nearby interactable NPCs for future dialogue integration (Task 09).
## Contains zero dialogue trees, UI, quests, rewards, or conversation persistence.

signal interaction_started(npc: NpcCharacter)
signal interaction_ended(npc: NpcCharacter)

var max_detection_distance: float
var active_npc: NpcCharacter = null


func _init(p_max_detection_distance: float = 3.0) -> void:
	max_detection_distance = maxf(p_max_detection_distance, 0.1)


func find_nearest_interactable(
	player_position: Vector3,
	npcs: Array[NpcCharacter]
) -> NpcCharacter:
	if not player_position.is_finite():
		return null

	var best_npc: NpcCharacter = null
	var best_dist_sq: float = INF

	for npc: NpcCharacter in npcs:
		if npc == null or not npc.is_interactable():
			continue
		var allowed_dist: float = minf(max_detection_distance, npc.get_interaction_distance())
		var dist_sq: float = player_position.distance_squared_to(npc.position)
		if dist_sq <= allowed_dist * allowed_dist and dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_npc = npc

	return best_npc


func request_interaction(
	player_position: Vector3,
	npcs: Array[NpcCharacter]
) -> NpcCharacter:
	var target: NpcCharacter = find_nearest_interactable(player_position, npcs)
	if target == null:
		return null
	if active_npc != null and active_npc != target:
		end_interaction()
	if active_npc != target:
		active_npc = target
		interaction_started.emit(active_npc)
	return active_npc


func end_interaction() -> void:
	if active_npc == null:
		return
	var ended: NpcCharacter = active_npc
	active_npc = null
	interaction_ended.emit(ended)
