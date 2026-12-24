class_name QuestRuntimeCoordinator
extends RefCounted
## Coordinates quest offer/accept/decline/objective updates/completion.
## Reuses Domain Quest/QuestObjective and optionally delegates persistence/rewards
## to Application CompleteQuestUseCase.

signal quest_offered(quest: Quest)
signal quest_accepted(quest: Quest)
signal quest_declined(quest: Quest)
signal objective_updated(quest: Quest, objective: QuestObjective)
signal quest_completed(quest: Quest)
signal quest_error(result: ValidationResult)

var event_bus: QuestEventBus = null
var _quests_by_id: Dictionary = {} # quest_id -> Quest
var _declined_ids: Dictionary = {} # quest_id -> true
var _offered_ids: Dictionary = {} # quest_id -> true
var _bindings: Array[Dictionary] = [] # { event_type, target_id, quest_id, objective_id }
var _complete_use_case: CompleteQuestUseCase = null
var _player_id: String = ""


func initialize(
	quests: Array[Quest],
	p_event_bus: QuestEventBus,
	p_complete_use_case: CompleteQuestUseCase = null,
	p_player_id: String = ""
) -> ValidationResult:
	cleanup()
	var result := ValidationResult.new()
	for q: Quest in quests:
		if q == null:
			result.add_error("QUEST_RUNTIME_NULL", "quests", "Quest entry cannot be null.")
			continue
		var qcheck: ValidationResult = q.validate()
		if not qcheck.is_valid():
			result.merge(qcheck, q.id)
			continue
		if _quests_by_id.has(q.id):
			result.add_error("QUEST_RUNTIME_DUPLICATE_ID", q.id, "Duplicate quest ID '%s'." % q.id)
			continue
		_quests_by_id[q.id] = q

	if not result.is_valid():
		_quests_by_id.clear()
		return result

	event_bus = p_event_bus
	_complete_use_case = p_complete_use_case
	_player_id = p_player_id.strip_edges()
	if event_bus != null:
		event_bus.event_published.connect(_on_quest_event)
	return ValidationResult.ok()


func cleanup() -> void:
	if event_bus != null and event_bus.event_published.is_connected(_on_quest_event):
		event_bus.event_published.disconnect(_on_quest_event)
	event_bus = null
	_quests_by_id.clear()
	_declined_ids.clear()
	_offered_ids.clear()
	_bindings.clear()
	_complete_use_case = null
	_player_id = ""


func bind_objective_event(
	event_type: QuestEvent.Type,
	target_id: String,
	quest_id: String,
	objective_id: String
) -> void:
	_bindings.append({
		"event_type": event_type,
		"target_id": target_id.strip_edges(),
		"quest_id": quest_id.strip_edges(),
		"objective_id": objective_id.strip_edges(),
	})


func get_quest(quest_id: String) -> Quest:
	return _quests_by_id.get(quest_id.strip_edges(), null)


func get_all_quests() -> Dictionary:
	return _quests_by_id.duplicate()


func is_quest_declined(quest_id: String) -> bool:
	return _declined_ids.has(quest_id.strip_edges())


func offer_quest(quest_id: String) -> ValidationResult:
	var q: Quest = get_quest(quest_id)
	if q == null:
		var err := ValidationResult.fail("QUEST_NOT_FOUND", "quest_id", "Quest '%s' not found." % quest_id)
		quest_error.emit(err)
		return err
	if q.state != DomainEnums.QuestState.AVAILABLE:
		var err2 := ValidationResult.fail("QUEST_NOT_OFFERABLE", "state", "Quest '%s' is not AVAILABLE." % quest_id)
		quest_error.emit(err2)
		return err2
	_offered_ids[q.id] = true
	quest_offered.emit(q)
	return ValidationResult.ok()


func accept_quest(quest_id: String) -> ValidationResult:
	var q: Quest = get_quest(quest_id)
	if q == null:
		var err := ValidationResult.fail("QUEST_NOT_FOUND", "quest_id", "Quest '%s' not found." % quest_id)
		quest_error.emit(err)
		return err
	var start_res: ValidationResult = q.start()
	if not start_res.is_valid():
		quest_error.emit(start_res)
		return start_res
	_declined_ids.erase(q.id)
	quest_accepted.emit(q)
	return ValidationResult.ok()


func decline_quest(quest_id: String) -> ValidationResult:
	var q: Quest = get_quest(quest_id)
	if q == null:
		var err := ValidationResult.fail("QUEST_NOT_FOUND", "quest_id", "Quest '%s' not found." % quest_id)
		quest_error.emit(err)
		return err
	if q.state != DomainEnums.QuestState.AVAILABLE:
		var err2 := ValidationResult.fail("QUEST_INVALID_DECLINE", "state", "Only AVAILABLE quests can be declined.")
		quest_error.emit(err2)
		return err2
	_declined_ids[q.id] = true
	quest_declined.emit(q)
	return ValidationResult.ok()


func advance_objective(quest_id: String, objective_id: String, delta: int = 1) -> ValidationResult:
	var q: Quest = get_quest(quest_id)
	if q == null:
		return ValidationResult.fail("QUEST_NOT_FOUND", "quest_id", "Quest '%s' not found." % quest_id)
	if q.state != DomainEnums.QuestState.ACTIVE:
		return ValidationResult.fail("QUEST_NOT_ACTIVE", "state", "Quest '%s' is not ACTIVE." % quest_id)

	var target_obj: QuestObjective = null
	for obj: QuestObjective in q.objectives:
		if obj != null and obj.objective_id == objective_id:
			target_obj = obj
			break
	if target_obj == null:
		return ValidationResult.fail("OBJECTIVE_NOT_FOUND", "objective_id", "Objective '%s' not found in quest '%s'." % [objective_id, quest_id])

	var adv_res: ValidationResult = target_obj.advance(delta)
	if not adv_res.is_valid():
		quest_error.emit(adv_res)
		return adv_res

	objective_updated.emit(q, target_obj)
	if q.are_all_objectives_complete():
		return complete_quest(q.id)
	return ValidationResult.ok()


func complete_quest(quest_id: String) -> ValidationResult:
	var q: Quest = get_quest(quest_id)
	if q == null:
		return ValidationResult.fail("QUEST_NOT_FOUND", "quest_id", "Quest '%s' not found." % quest_id)

	if _complete_use_case != null and not _player_id.is_empty():
		var uc_res: UseCaseResult = _complete_use_case.execute(_player_id, q.id)
		if not uc_res.is_ok():
			quest_error.emit(uc_res.validation)
			return uc_res.validation
		q.state = DomainEnums.QuestState.COMPLETED
		quest_completed.emit(q)
		return ValidationResult.ok()

	var comp_res: ValidationResult = q.complete()
	if not comp_res.is_valid():
		quest_error.emit(comp_res)
		return comp_res
	quest_completed.emit(q)
	return ValidationResult.ok()


func handle_dialogue_action(action: DialogueAction) -> void:
	if action == null:
		return
	match action.kind:
		DialogueAction.Kind.OFFER_QUEST:
			offer_quest(action.quest_id)
		DialogueAction.Kind.ACCEPT_QUEST:
			accept_quest(action.quest_id)
		DialogueAction.Kind.ADVANCE_OBJECTIVE:
			advance_objective(action.quest_id, action.objective_id, action.delta)


func _on_quest_event(event: QuestEvent) -> void:
	if event == null:
		return
	for binding: Dictionary in _bindings:
		if int(binding["event_type"]) == int(event.event_type) and str(binding["target_id"]) == event.target_id:
			advance_objective(str(binding["quest_id"]), str(binding["objective_id"]), event.delta)
