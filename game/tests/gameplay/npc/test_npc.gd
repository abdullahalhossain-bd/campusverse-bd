class_name TestNpc
extends RefCounted
## Zero-dependency headless tests for Task 08 NPC System & AI Foundation.


static func run_all(t: DomainTestAssert) -> void:
	_test_config_validation(t)
	_test_fsm_transitions_and_throttling(t)
	_test_schedule_evaluator_and_overlaps(t)
	_test_navigation_validation_and_stuck(t)
	_test_spawn_dedup_limits_and_cleanup(t)
	_test_wander_idle_and_goto_behavior(t)
	_test_interaction_detector(t)


static func _make_npc_config(
	id: String,
	spawn_pos: Vector3 = Vector3.ZERO,
	interactable: bool = true,
	interaction_dist: float = 2.8,
	wander_radius: float = 6.0
) -> NpcRuntimeConfig:
	var entity := Npc.new(id, CampusId.hatem_ali_college(), LocalizedText.new("Test NPC", "টেস্ট এনপিসি"), DomainEnums.NpcRole.STUDENT, "courtyard")
	return NpcRuntimeConfig.new(entity, spawn_pos, 2.5, 0.36, 1.72, wander_radius, 1.0, interaction_dist, interactable)


static func _test_config_validation(t: DomainTestAssert) -> void:
	var valid_cfg: NpcRuntimeConfig = _make_npc_config("npc_student_01")
	t.assert_true(valid_cfg.validate().is_valid(), "Valid NpcRuntimeConfig passes validation")

	var missing_entity := NpcRuntimeConfig.new(null)
	t.assert_true(missing_entity.validate().has_code("NPC_CONFIG_MISSING_ENTITY"), "Missing Domain Npc rejected")

	var bad_speed: NpcRuntimeConfig = _make_npc_config("npc_bad_speed")
	bad_speed.walk_speed = -1.0
	t.assert_true(bad_speed.validate().has_code("NPC_INVALID_WALK_SPEED"), "Negative walk speed rejected")

	var bad_capsule: NpcRuntimeConfig = _make_npc_config("npc_bad_cap")
	bad_capsule.capsule_radius = 0.5
	bad_capsule.capsule_height = 0.7
	t.assert_true(bad_capsule.validate().has_code("NPC_INVALID_CAPSULE_HEIGHT"), "Too-short NPC capsule rejected")


static func _test_fsm_transitions_and_throttling(t: DomainTestAssert) -> void:
	var fsm := NpcBehaviorFsm.new(1.5, 42)
	t.assert_eq(fsm.current_state, NpcBehaviorFsm.State.IDLE, "FSM starts in IDLE")
	t.assert_false(fsm.transition_to(NpcBehaviorFsm.State.RETURN_TO_IDLE), "Invalid IDLE -> RETURN_TO_IDLE rejected")
	t.assert_true(fsm.transition_to(NpcBehaviorFsm.State.WANDER, Vector3(4.0, 0.0, 2.0)), "IDLE -> WANDER allowed")
	t.assert_false(fsm.transition_to(NpcBehaviorFsm.State.WANDER, Vector3.ZERO), "Self-transition WANDER -> WANDER rejected")
	t.assert_true(fsm.transition_to(NpcBehaviorFsm.State.RETURN_TO_IDLE), "WANDER -> RETURN_TO_IDLE allowed")
	t.assert_true(fsm.complete_return_to_idle(), "RETURN_TO_IDLE -> IDLE allowed")

	# Decision interval throttling
	t.assert_false(fsm.tick_decision_timer(0.5), "Decision throttled before interval")
	t.assert_false(fsm.tick_decision_timer(0.5), "Decision still throttled at 1.0s")
	t.assert_true(fsm.tick_decision_timer(0.6), "Decision fires once interval elapsed")

	# Deterministic seeded wander destination
	var a: Vector3 = NpcBehaviorFsm.new(1.0, 99).pick_wander_destination(Vector3.ZERO, 8.0)
	var b: Vector3 = NpcBehaviorFsm.new(1.0, 99).pick_wander_destination(Vector3.ZERO, 8.0)
	t.assert_eq(a, b, "Same FSM seed yields deterministic wander destination")


static func _test_schedule_evaluator_and_overlaps(t: DomainTestAssert) -> void:
	var monday_9am := WorldClock.new(1, 9 * 60) # Day 1 = MONDAY
	var entries: Array[NpcScheduleEntry] = [
		NpcScheduleEntry.new("npc_01", DomainEnums.DayOfWeek.MONDAY, 8 * 60, 12 * 60, "zone_courtyard"),
		NpcScheduleEntry.new("npc_01", DomainEnums.DayOfWeek.MONDAY, 9 * 60, 10 * 60, "zone_library"),
		NpcScheduleEntry.new("npc_01", DomainEnums.DayOfWeek.TUESDAY, 8 * 60, 12 * 60, "zone_gate"),
	]
	t.assert_true(NpcScheduleEvaluator.has_overlap(entries, "npc_01"), "Overlap detected on Monday")
	var picked: NpcScheduleEntry = NpcScheduleEvaluator.select_active_entry(entries, "npc_01", monday_9am)
	t.assert_true(picked != null, "Active schedule entry returned for injected clock")
	t.assert_eq(picked.zone_id, "zone_library", "Deterministic overlap tie-break picks later start time")

	var monday_11am := WorldClock.new(1, 11 * 60)
	t.assert_eq(NpcScheduleEvaluator.select_active_entry(entries, "npc_01", monday_11am).zone_id, "zone_courtyard", "Falls back to wider window at 11:00")

	var monday_1pm := WorldClock.new(1, 13 * 60)
	t.assert_true(NpcScheduleEvaluator.select_active_entry(entries, "npc_01", monday_1pm) == null, "No entry active outside schedule hours")


static func _test_navigation_validation_and_stuck(t: DomainTestAssert) -> void:
	var cfg: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(CampusId.hatem_ali_college())
	var nav := NpcNavigationAdapter.new(0.75, 0.5, 1.0, 0.2)
	t.assert_false(nav.is_destination_valid(Vector3(0.0, 0.0, -30.0), cfg), "Destination inside building rejected")
	t.assert_true(nav.is_destination_valid(Vector3(0.0, 0.0, 0.0), cfg), "Open courtyard destination valid")

	# Repath throttling
	t.assert_true(nav.can_repath(0.0), "First repath allowed immediately")
	t.assert_false(nav.can_repath(0.2), "Immediate second repath throttled")
	t.assert_true(nav.can_repath(0.4), "Repath allowed again after cooldown")

	# Stuck detection
	t.assert_false(nav.check_stuck(Vector3.ZERO, 0.0), "Anchor set on first stuck check")
	t.assert_false(nav.check_stuck(Vector3(0.05, 0.0, 0.0), 0.6), "Not stuck before timeout")
	t.assert_true(nav.check_stuck(Vector3(0.05, 0.0, 0.0), 0.5), "Stuck detected after timeout without progress")


static func _test_spawn_dedup_limits_and_cleanup(t: DomainTestAssert) -> void:
	var world := WorldRoot.new()
	var mgr := NpcSpawnManager.new()
	t.assert_true(mgr.initialize(world).has_code("NPC_WORLD_NOT_READY"), "Rejects uninitialized WorldRoot")

	var cfg: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(CampusId.hatem_ali_college())
	t.assert_true(world.initialize(cfg).is_valid(), "Graybox WorldRoot ready")
	t.assert_true(mgr.initialize(world, 2).is_valid(), "NpcSpawnManager initialized with limit 2")

	# Spawn inside building resolves safely outside
	var blocked_cfg: NpcRuntimeConfig = _make_npc_config("npc_01", Vector3(0.0, 0.0, -30.0))
	t.assert_true(mgr.spawn_npc(blocked_cfg).is_valid(), "NPC spawned with safe fallback")
	var npc1: NpcCharacter = mgr.get_npc("npc_01")
	t.assert_true(GameplaySession.is_spawn_clear(cfg, npc1.position, 0.36, 1.72), "Resolved NPC spawn avoids building collision")

	# Duplicate prevention
	t.assert_true(mgr.spawn_npc(_make_npc_config("npc_01", Vector3(2.0, 0.0, 2.0))).has_code("NPC_DUPLICATE_ID"), "Duplicate NPC ID rejected")

	# Max active NPC limit
	t.assert_true(mgr.spawn_npc(_make_npc_config("npc_02", Vector3(3.0, 0.0, 3.0))).is_valid(), "Second NPC allowed within limit")
	t.assert_true(mgr.spawn_npc(_make_npc_config("npc_03", Vector3(5.0, 0.0, 5.0))).has_code("NPC_LIMIT_REACHED"), "Third NPC rejected when limit reached")

	# Repeated initialization safety clears old NPCs
	t.assert_true(mgr.initialize(world, 4).is_valid(), "Repeated manager init succeeds")
	t.assert_eq(mgr.get_active_count(), 0, "Re-initialization clears previous NPC instances")

	# World teardown cleanup
	mgr.spawn_npc(_make_npc_config("npc_04", Vector3(1.0, 0.0, 1.0)))
	t.assert_eq(mgr.get_active_count(), 1, "One NPC active before cleanup")
	mgr.cleanup()
	t.assert_eq(mgr.get_active_count(), 0, "All NPCs removed on cleanup")
	world.cleanup()
	mgr.free()
	world.free()


static func _test_wander_idle_and_goto_behavior(t: DomainTestAssert) -> void:
	var cfg: WorldEnvironmentConfig = GrayboxCampusFactory.create_default_graybox(CampusId.hatem_ali_college())
	var npc_cfg: NpcRuntimeConfig = _make_npc_config("npc_walker", Vector3(0.0, 0.0, 0.0), true, 2.8, 5.0)
	var character := NpcCharacter.new()
	t.assert_true(character.initialize(npc_cfg, Vector3.ZERO, [], null, null, false, 77).is_valid(), "NPC initializes without nav agent")

	# Invalid GoTo inside building rejected
	t.assert_false(character.request_go_to(Vector3(0.0, 0.0, -30.0), cfg), "GoTo inside building rejected")

	# Valid GoTo moves NPC and returns to IDLE upon arrival
	t.assert_true(character.request_go_to(Vector3(2.0, 0.0, 0.0), cfg), "Valid GoTo accepted")
	t.assert_eq(character.fsm.current_state, NpcBehaviorFsm.State.GO_TO_LOCATION, "State entered GO_TO_LOCATION")
	character.step_ai(0.5, null, cfg)
	t.assert_true(character.position.x > 0.0, "NPC moves toward GoTo destination")
	character.step_ai(1.0, null, cfg)
	t.assert_eq(character.fsm.current_state, NpcBehaviorFsm.State.RETURN_TO_IDLE, "Arrived NPC transitions to RETURN_TO_IDLE")
	character.step_ai(0.1, null, cfg)
	t.assert_eq(character.fsm.current_state, NpcBehaviorFsm.State.IDLE, "NPC safely returns to IDLE")

	# Idle triggers wander after decision interval
	character.step_ai(1.2, null, cfg)
	t.assert_eq(character.fsm.current_state, NpcBehaviorFsm.State.WANDER, "NPC transitions from IDLE to WANDER on decision tick")

	character.cleanup()
	t.assert_eq(character.status, NpcCharacter.Status.DISPOSED, "NPC DISPOSED after cleanup")
	character.free()


static func _test_interaction_detector(t: DomainTestAssert) -> void:
	var near := NpcCharacter.new()
	near.initialize(_make_npc_config("npc_near", Vector3(1.5, 0.0, 0.0), true, 3.0), Vector3(1.5, 0.0, 0.0), [], null, null, false)
	var far := NpcCharacter.new()
	far.initialize(_make_npc_config("npc_far", Vector3(10.0, 0.0, 0.0), true, 3.0), Vector3(10.0, 0.0, 0.0), [], null, null, false)
	var disabled := NpcCharacter.new()
	disabled.initialize(_make_npc_config("npc_disabled", Vector3(0.5, 0.0, 0.0), false, 3.0), Vector3(0.5, 0.0, 0.0), [], null, null, false)

	var list: Array[NpcCharacter] = [far, disabled, near]
	var detector := NpcInteractionDetector.new(3.0)
	var nearest: NpcCharacter = detector.find_nearest_interactable(Vector3.ZERO, list)
	t.assert_true(nearest == near, "Nearest valid interactable NPC selected (skips disabled and out-of-range)")

	var started: NpcCharacter = detector.request_interaction(Vector3.ZERO, list)
	t.assert_true(started == near and detector.active_npc == near, "Interaction started with nearest NPC")
	detector.end_interaction()
	t.assert_true(detector.active_npc == null, "Interaction ended cleanly")

	near.free()
	far.free()
	disabled.free()
