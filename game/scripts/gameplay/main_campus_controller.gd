class_name MainCampusController
extends Node3D
## Task 11.1 — Unified Main Playable Campus Scene Entry Point (F5).
## Composes WorldRoot, GameplaySession (Player + Camera + Touch), NpcSpawnManager (Rahim),
## Dialogue & Quest Runtime (Library Quest), Academic Simulation (Timetable/Attendance/Exam),
## Task 11 Inventory & Progression (WorldItemPickup, SlottedInventory, PlayerProgression),
## Circular HUD Compass, and LocalSaveStore atomic persistence — without duplicating systems.

const PLAYER_ID: String = "player_local"
const PLAYER_NAME: String = "Student"
const DEFAULT_PICKUP_TEA_POS := Vector3(3.2, 0.0, -3.5)
const DEFAULT_PICKUP_BOOK_POS := Vector3(-3.2, 0.0, -5.0)
const DEFAULT_CLASSROOM_POS := Vector3(9.0, 0.0, -8.0)
const DEFAULT_LIBRARY_POS: Vector3 = FirstDayDemoContent.DEFAULT_LIBRARY_POSITION
const INTERACT_RANGE: float = 3.2

var campus_id: CampusId = null
var world_root: WorldRoot = null
var session: GameplaySession = null
var npc_manager: NpcSpawnManager = null

# Dialogue & Quest Runtime (Task 09)
var dialogue_runtime: DialogueRuntime = DialogueRuntime.new()
var quest_event_bus: QuestEventBus = QuestEventBus.new()
var quest_coordinator: QuestRuntimeCoordinator = QuestRuntimeCoordinator.new()

# Academic Simulation Runtime (Task 10)
var calendar: AcademicCalendar = null
var timetable: AcademicTimetableRuntime = AcademicTimetableRuntime.new()
var class_session: ClassSessionRuntime = ClassSessionRuntime.new(15.0, 10.0)
var attendance: AttendanceManager = AttendanceManager.new()
var exams: ExamRuntime = ExamRuntime.new()
var grading: GradingProfile = GradingProfile.create_bd_sample_profile()
var academic_progression: AcademicProgression = AcademicProgression.new()

# Inventory & Progression Runtime (Task 11)
var item_catalog: ItemCatalog = ItemCatalog.create_default_college_catalog()
var slotted_inventory: SlottedInventory = SlottedInventory.new(16)
var player_progression: PlayerProgression = PlayerProgression.new()
var player: Player = null
var pickup_use_case: PickupWorldItemUseCase = null
var use_item_use_case: UseInventoryItemUseCase = null
var pickups: Array[WorldItemPickup] = []
var _collected_pickup_ids: Dictionary = {}

# Persistence (Task 03 — single existing save store)
var save_store: LocalSaveStore = null
var player_repo: FileSystemPlayerRepository = null
var save_path: String = LocalSaveStore.DEFAULT_SAVE_PATH

# Presentation HUD
var touch_ui: TouchControlsOverlay = null
var quest_ui: QuestTrackerOverlay = null
var dialogue_ui: DialoguePanelOverlay = null
var academic_ui: AcademicHudOverlay = null
var inventory_ui: InventoryProgressionOverlay = null
var compass_ui: HudCompassWidget = null

var _status_label: Label = null
var _interact_btn: Button = null
var _toast_label: Label = null
var _library_reached: bool = false
var _last_quest_offered_id: String = ""
var _initialized: bool = false
var _ui_built: bool = false
var _locale: String = "en"


func initialize(
	p_campus_id: CampusId = null,
	p_save_path: String = LocalSaveStore.DEFAULT_SAVE_PATH,
	p_spawn_position: Vector3 = Vector3(0.0, 0.0, 2.0)
) -> ValidationResult:
	cleanup()
	campus_id = p_campus_id if p_campus_id != null else CampusId.hatem_ali_college()
	save_path = p_save_path
	_library_reached = false
	_last_quest_offered_id = ""

	# 1. Persistence (load existing save or initialize clean v2 document)
	save_store = LocalSaveStore.new(save_path)
	var load_res: ValidationResult = save_store.load_document()
	if not load_res.is_valid():
		save_store.document = SaveMigrator.create_empty_document()
	player_repo = FileSystemPlayerRepository.new(save_store)

	var raw_collected: Variant = save_store.document.get("collected_world_items", {})
	_collected_pickup_ids = (raw_collected as Dictionary).duplicate(true) if typeof(raw_collected) == TYPE_DICTIONARY else {}

	var loaded_player: Player = player_repo.find_by_id(PLAYER_ID)
	if loaded_player != null:
		player = loaded_player
		slotted_inventory = SlottedInventory.from_domain_inventory(player.inventory, item_catalog, 16)
	else:
		player = Player.new(PLAYER_ID, PLAYER_NAME, campus_id, "zone_courtyard", null, Inventory.new(), 0, 85)
		slotted_inventory = SlottedInventory.new(16)
		slotted_inventory.add_item("id_card_student", 1, item_catalog)
		slotted_inventory.sync_to_domain_inventory(player.inventory)

	var raw_slot_map: Variant = save_store.document.get("inventory_slots", {})
	if loaded_player != null and typeof(raw_slot_map) == TYPE_DICTIONARY:
		var player_slots: Variant = (raw_slot_map as Dictionary).get(PLAYER_ID, null)
		if player_slots != null:
			var slot_restore: ValidationResult = slotted_inventory.restore_from_dict(player_slots, item_catalog)
			if not slot_restore.is_valid():
				slotted_inventory = SlottedInventory.from_domain_inventory(player.inventory, item_catalog, 16)

	var raw_prog: Variant = save_store.document.get("progression", null)
	player_progression = SaveSerializer.deserialize_progression(raw_prog)

	pickup_use_case = PickupWorldItemUseCase.new(item_catalog, player_repo)
	use_item_use_case = UseInventoryItemUseCase.new(item_catalog, quest_event_bus)

	# 2. World & Graybox Campus
	world_root = WorldRoot.new()
	world_root.name = "WorldRoot"
	add_child(world_root)
	var env_cfg: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(campus_id)
	var w_res: ValidationResult = world_root.initialize(env_cfg)
	if not w_res.is_valid():
		return w_res

	# 3. Gameplay Session (Player + Third-Person Camera + Input)
	session = GameplaySession.new()
	session.name = "GameplaySession"
	add_child(session)
	var s_res: ValidationResult = session.initialize(
		world_root,
		PlayerMovementConfig.new(),
		ThirdPersonCameraConfig.new(),
		p_spawn_position,
		true
	)
	if not s_res.is_valid():
		return s_res

	# 4. NPC Manager (Rahim)
	npc_manager = NpcSpawnManager.new()
	npc_manager.name = "NpcManager"
	add_child(npc_manager)
	var m_res: ValidationResult = npc_manager.initialize(world_root, 8)
	if not m_res.is_valid():
		return m_res
	var rahim_res: ValidationResult = npc_manager.spawn_npc(FirstDayDemoContent.build_rahim_npc_config(campus_id), [], false)
	if not rahim_res.is_valid():
		return rahim_res

	# 5. Dialogue & Quest Runtime (Library Quest)
	var d_res: ValidationResult = dialogue_runtime.configure(
		FirstDayDemoContent.build_demo_dialogue_nodes(),
		{},
		{},
		{}
	)
	if not d_res.is_valid():
		return d_res

	var saved_quest: Quest = SaveSerializer.deserialize_quest(save_store.document.get("main_campus_quest", {}))
	var library_quest: Quest = saved_quest if saved_quest != null and saved_quest.id == FirstDayDemoContent.QUEST_LIBRARY_ID and saved_quest.campus_id != null and saved_quest.campus_id.value == campus_id.value else FirstDayDemoContent.build_library_quest(campus_id)
	var quests: Array[Quest] = [library_quest]
	var q_res: ValidationResult = quest_coordinator.initialize(quests, quest_event_bus)
	if not q_res.is_valid():
		return q_res
	_library_reached = library_quest.state == DomainEnums.QuestState.COMPLETED
	quest_coordinator.bind_objective_event(
		QuestEvent.Type.LOCATION_REACHED,
		FirstDayDemoContent.TARGET_LIBRARY_ID,
		FirstDayDemoContent.QUEST_LIBRARY_ID,
		FirstDayDemoContent.OBJ_LIBRARY_ID
	)

	# 6. Academic Simulation (Task 10)
	calendar = AcademicCalendar.new(
		FirstAcademicDayDemoContent.SEMESTER_ID,
		LocalizedText.new("Semester 1", "সেমিস্টার ১"),
		WorldClock.new(1, 9 * 60),
		[5],
		[DomainEnums.DayOfWeek.FRIDAY]
	)
	var t_res: ValidationResult = timetable.configure(
		FirstAcademicDayDemoContent.build_demo_subjects(campus_id),
		FirstAcademicDayDemoContent.build_demo_slots(),
		{"slot_cs_mon": FirstAcademicDayDemoContent.TEACHER_ID}
	)
	if not t_res.is_valid():
		return t_res
	exams.schedule_exam(
		FirstAcademicDayDemoContent.EXAM_CS_MID_ID,
		FirstAcademicDayDemoContent.SUBJ_CS_ID,
		ExamRuntime.ExamType.MIDTERM,
		1,
		13 * 60,
		60,
		FirstAcademicDayDemoContent.ROOM_101_ID,
		100.0
	)

	# 7. World Item Pickups (Task 11 — gold collectible beacons)
	_spawn_world_pickups()

	# 8. Connect runtime signals
	_connect_runtime_signals()

	_initialized = true
	return ValidationResult.ok()


func _ready() -> void:
	if not _initialized:
		initialize()
	if not _ui_built:
		_build_hud()
		_ui_built = true
	_refresh_status_hud()


func _physics_process(_delta: float) -> void:
	if not _initialized or session == null or session.player == null:
		return
	var p_pos: Vector3 = session.player.position
	check_library_proximity(p_pos)
	update_compass_from_camera()
	_refresh_interaction_prompt(p_pos)


func _unhandled_input(event: InputEvent) -> void:
	if not _initialized:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = (event as InputEventKey).keycode
		if key == KEY_E:
			interact_nearest()
		elif key == KEY_I or key == KEY_TAB:
			toggle_inventory()
		elif key == KEY_C:
			toggle_academics()


func update_compass_from_camera() -> void:
	if compass_ui == null:
		return
	if session != null and session.camera_rig != null:
		compass_ui.set_heading_deg(session.camera_rig.yaw_deg)
	elif session != null and session.player != null:
		compass_ui.set_heading_deg(rad_to_deg(session.player.rotation.y))


func interact_nearest() -> ValidationResult:
	if session == null or session.player == null:
		return ValidationResult.fail("MAIN_NOT_INITIALIZED", "session", "Main campus session is not initialized.")
	var p_pos: Vector3 = session.player.position

	# Priority 1: World item pickup in range
	var pickup: WorldItemPickup = _find_nearest_pickup(p_pos)
	if pickup != null:
		var p_res: UseCaseResult = attempt_pickup_item(pickup)
		return ValidationResult.ok() if p_res.success else p_res.errors

	# Priority 2: Rahim NPC in range
	if npc_manager != null:
		var npc: NpcCharacter = npc_manager.interaction_detector.request_interaction(p_pos, npc_manager.get_active_npcs())
		if npc != null:
			return dialogue_runtime.start_conversation(FirstDayDemoContent.NODE_INTRO_ID, npc.get_npc_id())

	# Priority 3: Classroom attendance check
	if p_pos.distance_to(DEFAULT_CLASSROOM_POS) <= INTERACT_RANGE + 1.5:
		return attend_current_class()

	return ValidationResult.fail("INTERACT_NONE_IN_RANGE", "interact", "Nothing interactable nearby.")


func attempt_pickup_item(pickup: WorldItemPickup) -> UseCaseResult:
	if pickup == null:
		return UseCaseResult.fail("PICKUP_NULL", "pickup", "Pickup node is null.")
	var res: UseCaseResult = pickup.attempt_pickup(pickup_use_case, slotted_inventory, player)
	if res.success:
		_mark_pickup_collected(pickup.name)
		save_game_state()
		_show_toast("Collected: %s" % pickup.item_id, false)
		_refresh_status_hud()
	else:
		_show_toast("Cannot pick up: inventory full or already collected.", true)
	return res


func use_inventory_item(item_id: String) -> UseCaseResult:
	var res: UseCaseResult = use_item_use_case.execute(item_id, slotted_inventory, player, player_progression)
	if res.success:
		save_game_state()
		_refresh_status_hud()
		if inventory_ui != null:
			inventory_ui.show_inventory(slotted_inventory, item_catalog, player.rpg_xp)
			inventory_ui.show_feedback("Used %s" % item_id, false)
	else:
		if inventory_ui != null:
			var msg: String = res.errors.format_messages()[0] if res.errors != null and res.errors.error_count() > 0 else "Cannot use item."
			inventory_ui.show_feedback(msg, true)
	return res


func split_inventory_slot(slot_index: int) -> ValidationResult:
	var slot: Dictionary = slotted_inventory.get_slot(slot_index)
	if slot.is_empty():
		return ValidationResult.fail("SLOT_EMPTY", "slot_index", "Slot is empty.")
	var qty: int = int(slot["quantity"])
	if qty < 2:
		return ValidationResult.fail("ITEM_INVALID_SPLIT", "quantity", "Need at least 2 items to split.")
	var empty_idx: int = -1
	for i: int in range(slotted_inventory.max_slots):
		if slotted_inventory.is_slot_empty(i):
			empty_idx = i
			break
	if empty_idx < 0:
		return ValidationResult.fail("INVENTORY_FULL", "slots", "No empty slot to split into.")
	var res: ValidationResult = slotted_inventory.split_stack(slot_index, qty / 2, empty_idx)
	if res.is_valid():
		save_game_state()
		if inventory_ui != null:
			inventory_ui.show_inventory(slotted_inventory, item_catalog, player.rpg_xp)
			inventory_ui.show_feedback("Stack split.", false)
	return res


func drop_inventory_item(item_id: String) -> ValidationResult:
	var def: ItemDefinition = item_catalog.get_item(item_id)
	if def != null and not def.droppable:
		if inventory_ui != null:
			inventory_ui.show_feedback("This item cannot be dropped.", true)
		return ValidationResult.fail("ITEM_NOT_DROPPABLE", "droppable", "Item cannot be dropped.")
	var res: ValidationResult = slotted_inventory.remove_item(item_id, 1)
	if res.is_valid():
		var dropped_pickup := WorldItemPickup.new()
		dropped_pickup.name = "Dropped_%s_%d" % [item_id, pickups.size()]
		dropped_pickup.initialize(item_id, 1, session.player.position + Vector3(0.0, 0.2, -1.0))
		add_child(dropped_pickup)
		pickups.append(dropped_pickup)
		slotted_inventory.sync_to_domain_inventory(player.inventory)
		save_game_state()
		if inventory_ui != null:
			inventory_ui.show_inventory(slotted_inventory, item_catalog, player.rpg_xp)
			inventory_ui.show_feedback("Dropped 1x %s" % item_id, false)
	return res


func attend_current_class() -> ValidationResult:
	if calendar == null:
		return ValidationResult.fail("ACADEMIC_NOT_READY", "calendar", "Calendar is not initialized.")
	var slot: TimetableSlot = timetable.get_current_slot(calendar.clock)
	if slot == null:
		_show_toast("No class scheduled right now.", true)
		return ValidationResult.fail("CLASS_NONE_ACTIVE", "clock", "No class currently scheduled.")
	var sid: String = "d%d_%s" % [calendar.clock.day_index, slot.slot_id]
	var start_res: ValidationResult = class_session.start_session(slot, sid, FirstAcademicDayDemoContent.ROOM_101_ID, calendar.clock.minute_of_day)
	if not start_res.is_valid():
		_show_toast("Class session already completed or unavailable.", true)
		return start_res
	class_session.advance_participation(45.0)
	var done_res: ValidationResult = class_session.complete_session(attendance)
	if done_res.is_valid():
		timetable.set_slot_status(slot.slot_id, AcademicTimetableRuntime.SlotStatus.COMPLETED)
		player_progression.claim_reward("reward_class_%s" % sid, 30, player)
		save_game_state()
		_show_toast("Class attended! +30 XP", false)
		_refresh_status_hud()
	return done_res


func check_library_proximity(player_pos: Vector3) -> bool:
	if _library_reached:
		return true
	var q: Quest = quest_coordinator.get_quest(FirstDayDemoContent.QUEST_LIBRARY_ID)
	if q == null or q.state != DomainEnums.QuestState.ACTIVE:
		return false
	if player_pos.distance_to(DEFAULT_LIBRARY_POS) <= 3.0:
		_library_reached = true
		quest_event_bus.publish(QuestEvent.new("evt_reach_library", QuestEvent.Type.LOCATION_REACHED, FirstDayDemoContent.TARGET_LIBRARY_ID, 1))
		player_progression.claim_reward("reward_quest_library", 50, player)
		save_game_state()
		_refresh_status_hud()
		return true
	return false


func save_game_state() -> ValidationResult:
	if save_store == null or player == null:
		return ValidationResult.fail("SAVE_NOT_READY", "save_store", "Save store not initialized.")
	slotted_inventory.sync_to_domain_inventory(player.inventory)
	save_store.document["progression"] = SaveSerializer.serialize_progression(player_progression)
	save_store.document["inventory_slots"] = {PLAYER_ID: slotted_inventory.to_dict()}
	save_store.document["collected_world_items"] = _collected_pickup_ids.duplicate(true)
	var saved_quest: Quest = quest_coordinator.get_quest(FirstDayDemoContent.QUEST_LIBRARY_ID)
	if saved_quest != null:
		save_store.document["main_campus_quest"] = SaveSerializer.serialize_quest(saved_quest)
	var res: ValidationResult = player_repo.save(player)
	if res.is_valid():
		_show_toast("Game saved.", false)
	return res


func toggle_inventory() -> void:
	if inventory_ui == null:
		return
	if inventory_ui.visible:
		inventory_ui.hide_inventory()
	else:
		inventory_ui.set_locale(_locale)
		inventory_ui.show_inventory(slotted_inventory, item_catalog, player.rpg_xp)


func toggle_academics() -> void:
	if academic_ui == null:
		return
	if academic_ui.visible:
		academic_ui.hide_panel()
	else:
		var lines: Array[String] = [
			"Day %d • %s" % [calendar.clock.day_index, calendar.clock.format_hh_mm()],
			"Current Room: %s" % FirstAcademicDayDemoContent.ROOM_101_ID,
			"GPA: %.2f" % grading.compute_semester_gpa(exams.get_all_results(), timetable.get_subject_credits_map()),
			"Press E near Classroom to attend class.",
		]
		academic_ui.show_section("Academic Schedule", lines)


func get_active_pickups_count() -> int:
	var count: int = 0
	for p: WorldItemPickup in pickups:
		if p != null and not p.is_collected:
			count += 1
	return count


func get_last_offered_quest_id() -> String:
	return _last_quest_offered_id


func cleanup() -> void:
	dialogue_runtime.end_conversation()
	if dialogue_runtime.node_changed.is_connected(_on_main_dialogue_node_changed):
		dialogue_runtime.node_changed.disconnect(_on_main_dialogue_node_changed)
	if dialogue_runtime.action_requested.is_connected(quest_coordinator.handle_dialogue_action):
		dialogue_runtime.action_requested.disconnect(quest_coordinator.handle_dialogue_action)
	if quest_coordinator.quest_offered.is_connected(_on_quest_offered):
		quest_coordinator.quest_offered.disconnect(_on_quest_offered)
	quest_coordinator.cleanup()
	quest_event_bus.clear_listeners()

	for p: WorldItemPickup in pickups:
		if p != null:
			if p.get_parent() == self:
				remove_child(p)
			p.free()
	pickups.clear()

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
	_initialized = false


func _spawn_world_pickups() -> void:
	var specs: Array[Dictionary] = [
		{"id": "cha_cup", "qty": 2, "pos": DEFAULT_PICKUP_TEA_POS},
		{"id": "book_intro_cs", "qty": 1, "pos": DEFAULT_PICKUP_BOOK_POS},
	]
	for spec: Dictionary in specs:
		var item_id: String = str(spec["id"])
		if _is_pickup_collected("Pickup_%s" % item_id):
			continue
		if slotted_inventory.has_item(item_id, 1) and not item_catalog.get_item(item_id).stackable:
			continue
		var pickup := WorldItemPickup.new()
		pickup.name = "Pickup_%s" % item_id
		pickup.initialize(item_id, int(spec["qty"]), spec["pos"] as Vector3)
		add_child(pickup)
		pickups.append(pickup)


func _find_nearest_pickup(p_pos: Vector3) -> WorldItemPickup:
	var best: WorldItemPickup = null
	var best_dist: float = INTERACT_RANGE
	for p: WorldItemPickup in pickups:
		if p == null or p.is_collected:
			continue
		var d: float = p_pos.distance_to(p.position)
		if d <= best_dist:
			best_dist = d
			best = p
	return best


func _connect_runtime_signals() -> void:
	if not dialogue_runtime.node_changed.is_connected(_on_main_dialogue_node_changed):
		dialogue_runtime.node_changed.connect(_on_main_dialogue_node_changed)
	if not dialogue_runtime.action_requested.is_connected(quest_coordinator.handle_dialogue_action):
		dialogue_runtime.action_requested.connect(quest_coordinator.handle_dialogue_action)
	if not quest_coordinator.quest_offered.is_connected(_on_quest_offered):
		quest_coordinator.quest_offered.connect(_on_quest_offered)


func _on_main_dialogue_node_changed(node: DialogueNode) -> void:
	# Offer the introductory quest only after the player chooses the first-day response.
	if node == null or node.node_id != FirstDayDemoContent.NODE_WELCOME_ID:
		return
	var quest: Quest = quest_coordinator.get_quest(FirstDayDemoContent.QUEST_LIBRARY_ID)
	if quest != null and quest.state == DomainEnums.QuestState.AVAILABLE:
		quest_coordinator.offer_quest(quest.id)


func _is_pickup_collected(pickup_key: String) -> bool:
	var raw_ids: Variant = _collected_pickup_ids.get(campus_id.value, [])
	return typeof(raw_ids) == TYPE_ARRAY and (raw_ids as Array).has(pickup_key)


func _mark_pickup_collected(pickup_key: String) -> void:
	var raw_ids: Variant = _collected_pickup_ids.get(campus_id.value, [])
	var ids: Array = (raw_ids as Array).duplicate() if typeof(raw_ids) == TYPE_ARRAY else []
	if not ids.has(pickup_key):
		ids.append(pickup_key)
	_collected_pickup_ids[campus_id.value] = ids


func _on_quest_offered(quest: Quest) -> void:
	if quest != null:
		_last_quest_offered_id = quest.id
		if quest_ui != null:
			var lang: DomainEnums.LanguageCode = DomainEnums.LanguageCode.EN if _locale == "en" else DomainEnums.LanguageCode.BN
			quest_ui.show_offer(quest, FirstDayDemoContent.get_quest_description().resolve(lang))


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "MainHudLayer"
	add_child(canvas)

	# Touch controls (Android + drag look)
	touch_ui = TouchControlsOverlay.new()
	canvas.add_child(touch_ui)

	# Top-left compact dark-slate status card
	var status_panel := PanelContainer.new()
	status_panel.position = Vector2(16.0, 14.0)
	status_panel.custom_minimum_size = Vector2(260.0, 0.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.14, 0.84)
	sb.border_width_left = 2
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.95, 0.78, 0.22, 0.72)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	status_panel.add_theme_stylebox_override("panel", sb)
	canvas.add_child(status_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	status_panel.add_child(margin)

	_status_label = Label.new()
	_status_label.modulate = Color(0.96, 0.95, 0.90, 1.0)
	margin.add_child(_status_label)

	# Top-right circular compass
	compass_ui = HudCompassWidget.new()
	compass_ui.anchor_left = 1.0
	compass_ui.anchor_right = 1.0
	compass_ui.offset_left = -112.0
	compass_ui.offset_right = -16.0
	compass_ui.offset_top = 14.0
	compass_ui.offset_bottom = 110.0
	canvas.add_child(compass_ui)

	# Right-side quick action buttons (Bag / Study / Save)
	var btn_col := VBoxContainer.new()
	btn_col.anchor_left = 1.0
	btn_col.anchor_right = 1.0
	btn_col.offset_left = -116.0
	btn_col.offset_right = -16.0
	btn_col.offset_top = 122.0
	btn_col.add_theme_constant_override("separation", 6)
	canvas.add_child(btn_col)

	var bag_btn := _make_hud_button("Bag (I)")
	bag_btn.pressed.connect(toggle_inventory)
	btn_col.add_child(bag_btn)

	var acad_btn := _make_hud_button("Class (C)")
	acad_btn.pressed.connect(toggle_academics)
	btn_col.add_child(acad_btn)

	var save_btn := _make_hud_button("Save")
	save_btn.pressed.connect(func() -> void: save_game_state())
	btn_col.add_child(save_btn)

	# Bottom-center contextual Interact prompt
	_interact_btn = _make_hud_button("Interact (E)")
	_interact_btn.anchor_left = 0.5
	_interact_btn.anchor_right = 0.5
	_interact_btn.anchor_top = 1.0
	_interact_btn.anchor_bottom = 1.0
	_interact_btn.offset_left = -85.0
	_interact_btn.offset_right = 85.0
	_interact_btn.offset_top = -72.0
	_interact_btn.offset_bottom = -28.0
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func() -> void: interact_nearest())
	canvas.add_child(_interact_btn)

	# Lightweight feedback toast
	_toast_label = Label.new()
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.offset_left = -180.0
	_toast_label.offset_right = 180.0
	_toast_label.offset_top = 18.0
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate = Color(0.95, 0.80, 0.28, 1.0)
	canvas.add_child(_toast_label)

	# Existing overlays
	quest_ui = QuestTrackerOverlay.new()
	canvas.add_child(quest_ui)

	dialogue_ui = DialoguePanelOverlay.new()
	canvas.add_child(dialogue_ui)

	academic_ui = AcademicHudOverlay.new()
	canvas.add_child(academic_ui)

	inventory_ui = InventoryProgressionOverlay.new()
	inventory_ui.set_locale(_locale)
	canvas.add_child(inventory_ui)

	# Signal wiring
	dialogue_ui.option_selected.connect(func(opt_id: String) -> void:
		dialogue_runtime.select_option(opt_id, quest_coordinator.get_all_quests())
	)
	dialogue_ui.close_requested.connect(func() -> void:
		dialogue_runtime.end_conversation()
	)
	dialogue_runtime.conversation_started.connect(func(node: DialogueNode) -> void:
		dialogue_ui.show_node("Rahim", node.body, dialogue_runtime.get_available_options(quest_coordinator.get_all_quests()))
	)
	dialogue_runtime.node_changed.connect(func(node: DialogueNode) -> void:
		dialogue_ui.show_node("Rahim", node.body, dialogue_runtime.get_available_options(quest_coordinator.get_all_quests()))
	)
	dialogue_runtime.conversation_ended.connect(func() -> void:
		dialogue_ui.hide_dialogue()
	)

	quest_ui.accept_quest_requested.connect(func(qid: String) -> void:
		quest_coordinator.accept_quest(qid)
		var q: Quest = quest_coordinator.get_quest(qid)
		if q != null:
			quest_ui.show_active_quest(q)
	)
	quest_ui.decline_quest_requested.connect(func(qid: String) -> void:
		quest_coordinator.decline_quest(qid)
		quest_ui.hide_offer()
	)
	quest_coordinator.quest_completed.connect(func(q: Quest) -> void:
		quest_ui.show_completed(q)
		_refresh_status_hud()
	)

	inventory_ui.close_requested.connect(func() -> void: inventory_ui.hide_inventory())
	inventory_ui.use_requested.connect(func(iid: String) -> void: use_inventory_item(iid))
	inventory_ui.split_requested.connect(func(idx: int) -> void: split_inventory_slot(idx))
	inventory_ui.drop_requested.connect(func(iid: String) -> void: drop_inventory_item(iid))


func _make_hud_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(96.0, 40.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.13, 0.18, 0.88)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.95, 0.78, 0.22, 0.70)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	btn.add_theme_stylebox_override("normal", sb)
	return btn


func _refresh_status_hud() -> void:
	if _status_label == null or player == null or calendar == null:
		return
	var lvl: int = PlayerProgression.compute_level(player.rpg_xp)
	_status_label.text = "Day %d  •  %s\nLv. %d  (%d XP)  •  Energy %d/%d" % [
		calendar.clock.day_index,
		calendar.clock.format_hh_mm(),
		lvl,
		player.rpg_xp,
		player.energy,
		Player.MAX_ENERGY,
	]


func _refresh_interaction_prompt(p_pos: Vector3) -> void:
	if _interact_btn == null:
		return
	var pickup: WorldItemPickup = _find_nearest_pickup(p_pos)
	if pickup != null:
		_interact_btn.text = "Pick up %s (E)" % pickup.item_id
		_interact_btn.visible = true
		return
	if npc_manager != null and npc_manager.interaction_detector.request_interaction(p_pos, npc_manager.get_active_npcs()) != null:
		_interact_btn.text = "Talk to Rahim (E)"
		_interact_btn.visible = true
		return
	if p_pos.distance_to(DEFAULT_CLASSROOM_POS) <= INTERACT_RANGE + 1.5:
		_interact_btn.text = "Attend Class (E)"
		_interact_btn.visible = true
		return
	_interact_btn.visible = false


func _show_toast(msg: String, is_error: bool) -> void:
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.modulate = Color(1.0, 0.45, 0.42, 1.0) if is_error else Color(0.95, 0.80, 0.28, 1.0)
