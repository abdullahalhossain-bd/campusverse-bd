class_name FirstDayDemoScene
extends Node3D
## Complete playable demo integrating Tasks 06, 07, 08, and 09:
## WorldRoot -> GameplaySession -> NpcSpawnManager (Rahim) -> DialogueRuntime -> QuestRuntimeCoordinator.

var world_root: WorldRoot = null
var session: GameplaySession = null
var npc_manager: NpcSpawnManager = null
var dialogue_runtime: DialogueRuntime = DialogueRuntime.new()
var quest_event_bus: QuestEventBus = QuestEventBus.new()
var quest_coordinator: QuestRuntimeCoordinator = QuestRuntimeCoordinator.new()

var dialogue_ui: DialoguePanelOverlay = null
var quest_ui: QuestTrackerOverlay = null
var touch_ui: TouchControlsOverlay = null

var library_position: Vector3 = FirstDayDemoContent.DEFAULT_LIBRARY_POSITION
var library_trigger_radius: float = 3.0
var _library_reached: bool = false
var _last_quest_offered_id: String = ""


func initialize(
	campus_id: CampusId = null,
	p_library_position: Vector3 = FirstDayDemoContent.DEFAULT_LIBRARY_POSITION
) -> ValidationResult:
	cleanup()
	var cid: CampusId = campus_id if campus_id != null else CampusId.hatem_ali_college()
	library_position = p_library_position
	_library_reached = false
	_last_quest_offered_id = ""

	world_root = WorldRoot.new()
	world_root.name = "DemoWorldRoot"
	add_child(world_root)
	var env_cfg: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(cid)
	var w_res: ValidationResult = world_root.initialize(env_cfg)
	if not w_res.is_valid():
		return w_res

	session = GameplaySession.new()
	session.name = "DemoGameplaySession"
	add_child(session)
	var s_res: ValidationResult = session.initialize(world_root, PlayerMovementConfig.new(), ThirdPersonCameraConfig.new(), Vector3(0.0, 0.0, 0.0), true)
	if not s_res.is_valid():
		return s_res

	npc_manager = NpcSpawnManager.new()
	npc_manager.name = "DemoNpcManager"
	add_child(npc_manager)
	var m_res: ValidationResult = npc_manager.initialize(world_root, 8)
	if not m_res.is_valid():
		return m_res
	var rahim_res: ValidationResult = npc_manager.spawn_npc(FirstDayDemoContent.build_rahim_npc_config(cid), [], false)
	if not rahim_res.is_valid():
		return rahim_res

	var d_res: ValidationResult = dialogue_runtime.configure(
		FirstDayDemoContent.build_demo_dialogue_nodes(),
		{},
		{},
		FirstDayDemoContent.build_demo_node_actions()
	)
	if not d_res.is_valid():
		return d_res

	var q_list: Array[Quest] = [FirstDayDemoContent.build_library_quest(cid)]
	var q_res: ValidationResult = quest_coordinator.initialize(q_list, quest_event_bus)
	if not q_res.is_valid():
		return q_res
	quest_coordinator.bind_objective_event(
		QuestEvent.Type.LOCATION_REACHED,
		FirstDayDemoContent.TARGET_LIBRARY_ID,
		FirstDayDemoContent.QUEST_LIBRARY_ID,
		FirstDayDemoContent.OBJ_LIBRARY_ID
	)

	_connect_signals()
	return ValidationResult.ok()


func interact_with_nearest_npc() -> ValidationResult:
	if session == null or session.player == null or npc_manager == null:
		return ValidationResult.fail("DEMO_NOT_INITIALIZED", "session", "Demo scene is not initialized.")
	var npc: NpcCharacter = npc_manager.interaction_detector.request_interaction(
		session.player.position,
		npc_manager.get_active_npcs()
	)
	if npc == null:
		return ValidationResult.fail("NPC_NONE_IN_RANGE", "interaction", "No interactable NPC in range.")
	return dialogue_runtime.start_conversation(FirstDayDemoContent.NODE_INTRO_ID, npc.get_npc_id())


func choose_dialogue_option(option_id: String) -> ValidationResult:
	return dialogue_runtime.select_option(option_id, quest_coordinator.get_all_quests())


func accept_quest(quest_id: String = FirstDayDemoContent.QUEST_LIBRARY_ID) -> ValidationResult:
	return quest_coordinator.accept_quest(quest_id)


func decline_quest(quest_id: String = FirstDayDemoContent.QUEST_LIBRARY_ID) -> ValidationResult:
	return quest_coordinator.decline_quest(quest_id)


func check_library_proximity(player_pos: Vector3) -> bool:
	if _library_reached:
		return true
	var q: Quest = quest_coordinator.get_quest(FirstDayDemoContent.QUEST_LIBRARY_ID)
	if q == null or q.state != DomainEnums.QuestState.ACTIVE:
		return false
	if player_pos.distance_to(library_position) <= library_trigger_radius:
		_library_reached = true
		quest_event_bus.publish(QuestEvent.new("evt_reach_library", QuestEvent.Type.LOCATION_REACHED, FirstDayDemoContent.TARGET_LIBRARY_ID, 1))
		return true
	return false


func get_last_offered_quest_id() -> String:
	return _last_quest_offered_id


func cleanup() -> void:
	dialogue_runtime.end_conversation()
	if dialogue_runtime.action_requested.is_connected(quest_coordinator.handle_dialogue_action):
		dialogue_runtime.action_requested.disconnect(quest_coordinator.handle_dialogue_action)
	if quest_coordinator.quest_offered.is_connected(_on_quest_offered):
		quest_coordinator.quest_offered.disconnect(_on_quest_offered)
	quest_coordinator.cleanup()
	quest_event_bus.clear_listeners()

	for child: Node in [npc_manager, session, world_root]:
		if child != null:
			if child.has_method("cleanup"):
				child.call("cleanup")
			if child.get_parent() == self:
				remove_child(child)
			child.free()
	npc_manager = null
	session = null
	world_root = null
	_library_reached = false
	_last_quest_offered_id = ""


func _connect_signals() -> void:
	if not dialogue_runtime.action_requested.is_connected(quest_coordinator.handle_dialogue_action):
		dialogue_runtime.action_requested.connect(quest_coordinator.handle_dialogue_action)
	if not quest_coordinator.quest_offered.is_connected(_on_quest_offered):
		quest_coordinator.quest_offered.connect(_on_quest_offered)


func _on_quest_offered(quest: Quest) -> void:
	if quest != null:
		_last_quest_offered_id = quest.id
		if quest_ui != null:
			quest_ui.show_offer(quest, FirstDayDemoContent.get_quest_description().get_text("bn"))


func _ready() -> void:
	if world_root == null:
		initialize()
	_attach_ui_layer()


func _physics_process(_delta: float) -> void:
	if session != null and session.player != null:
		check_library_proximity(session.player.position)


func _attach_ui_layer() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "DemoHudLayer"
	add_child(canvas)

	touch_ui = TouchControlsOverlay.new()
	canvas.add_child(touch_ui)

	quest_ui = QuestTrackerOverlay.new()
	canvas.add_child(quest_ui)

	dialogue_ui = DialoguePanelOverlay.new()
	canvas.add_child(dialogue_ui)

	dialogue_ui.option_selected.connect(func(opt_id: String) -> void:
		choose_dialogue_option(opt_id)
	)
	dialogue_ui.close_requested.connect(func() -> void:
		dialogue_runtime.end_conversation()
	)
	quest_ui.accept_quest_requested.connect(func(qid: String) -> void:
		accept_quest(qid)
		var q: Quest = quest_coordinator.get_quest(qid)
		if q != null:
			quest_ui.show_active_quest(q)
	)
	quest_ui.decline_quest_requested.connect(func(qid: String) -> void:
		decline_quest(qid)
		quest_ui.hide_offer()
	)
	dialogue_runtime.conversation_started.connect(func(node: DialogueNode) -> void:
		dialogue_ui.show_node("রহিম", node.body, dialogue_runtime.get_available_options(quest_coordinator.get_all_quests()))
	)
	dialogue_runtime.node_changed.connect(func(node: DialogueNode) -> void:
		dialogue_ui.show_node("রহিম", node.body, dialogue_runtime.get_available_options(quest_coordinator.get_all_quests()))
	)
	dialogue_runtime.conversation_ended.connect(func() -> void:
		dialogue_ui.hide_dialogue()
	)
	quest_coordinator.quest_completed.connect(func(q: Quest) -> void:
		quest_ui.show_completed(q)
	)
