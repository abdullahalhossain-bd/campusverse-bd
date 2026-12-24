class_name NpcSpawnManager
extends Node3D
## Spawns, deduplicates, pools visuals for, ticks, and cleans up campus NPCs.
## Requires a ready WorldRoot; never hardcodes specific real-campus NPC identities.

var max_active_npcs: int = 16
var world_root: WorldRoot = null
var navigation_region: NavigationRegion3D = null
var interaction_detector: NpcInteractionDetector = NpcInteractionDetector.new()

var _npcs_by_id: Dictionary = {} # String (npc_id) -> NpcCharacter
var _npc_list: Array[NpcCharacter] = []
var _shared_mesh: CapsuleMesh = null
var _shared_material: StandardMaterial3D = null


func initialize(
	p_world_root: WorldRoot,
	p_max_active_npcs: int = 16,
	p_navigation_region: NavigationRegion3D = null
) -> ValidationResult:
	cleanup()
	if p_world_root == null or not p_world_root.is_ready():
		return ValidationResult.fail("NPC_WORLD_NOT_READY", "world_root", "WorldRoot must be initialized and READY before spawning NPCs.")
	if p_max_active_npcs < 1:
		return ValidationResult.fail("NPC_INVALID_LIMIT", "max_active_npcs", "max_active_npcs must be at least 1.")

	world_root = p_world_root
	max_active_npcs = p_max_active_npcs
	navigation_region = p_navigation_region

	_shared_mesh = CapsuleMesh.new()
	_shared_mesh.radius = 0.34
	_shared_mesh.height = 1.72
	_shared_material = StandardMaterial3D.new()
	_shared_material.albedo_color = Color(0.28, 0.56, 0.44, 1.0)
	_shared_material.roughness = 0.85
	return ValidationResult.ok()


func spawn_npc(
	config: NpcRuntimeConfig,
	schedule_entries: Array[NpcScheduleEntry] = [],
	enable_nav_agent: bool = true
) -> ValidationResult:
	if world_root == null or not world_root.is_ready():
		return ValidationResult.fail("NPC_WORLD_NOT_READY", "world_root", "SpawnManager not initialized with a ready WorldRoot.")
	if config == null:
		return ValidationResult.fail("NPC_CONFIG_MISSING", "config", "NpcRuntimeConfig is required.")
	var check: ValidationResult = config.validate()
	if not check.is_valid():
		return check

	var id: String = config.get_npc_id()
	if _npcs_by_id.has(id):
		return ValidationResult.fail("NPC_DUPLICATE_ID", "npc.id", "NPC '%s' is already spawned." % id)
	if _npc_list.size() >= max_active_npcs:
		return ValidationResult.fail("NPC_LIMIT_REACHED", "max_active_npcs", "Maximum active NPC limit (%d) reached." % max_active_npcs)

	var safe_spawn: Vector3 = GameplaySession.resolve_safe_spawn(
		world_root.active_config,
		config.spawn_position,
		true,
		config.capsule_radius,
		config.capsule_height
	)

	var character := NpcCharacter.new()
	character.name = "Npc_%s" % id
	add_child(character)

	var seed_val: int = id.hash()
	var init_res: ValidationResult = character.initialize(
		config,
		safe_spawn,
		schedule_entries,
		_shared_mesh,
		_shared_material,
		enable_nav_agent,
		seed_val
	)
	if not init_res.is_valid():
		if character.get_parent() == self:
			remove_child(character)
		character.free()
		return init_res

	_npcs_by_id[id] = character
	_npc_list.append(character)
	return ValidationResult.ok()


func despawn_npc(npc_id: String) -> bool:
	var id: String = npc_id.strip_edges()
	if not _npcs_by_id.has(id):
		return false
	var character: NpcCharacter = _npcs_by_id[id]
	if interaction_detector.active_npc == character:
		interaction_detector.end_interaction()
	_npcs_by_id.erase(id)
	_npc_list.erase(character)
	character.cleanup()
	if character.get_parent() == self:
		remove_child(character)
	character.free()
	return true


func get_npc(npc_id: String) -> NpcCharacter:
	return _npcs_by_id.get(npc_id.strip_edges(), null)


func get_active_npcs() -> Array[NpcCharacter]:
	return _npc_list.duplicate()


func get_active_count() -> int:
	return _npc_list.size()


func step_all(delta: float, clock: WorldClock = null) -> void:
	var cfg: WorldEnvironmentConfig = world_root.active_config if world_root != null else null
	for character: NpcCharacter in _npc_list:
		if character != null and character.status == NpcCharacter.Status.READY:
			character.step_ai(delta, clock, cfg)


func cleanup() -> void:
	interaction_detector.end_interaction()
	for character: NpcCharacter in _npc_list:
		if character != null:
			character.cleanup()
			if character.get_parent() == self:
				remove_child(character)
			character.free()
	_npc_list.clear()
	_npcs_by_id.clear()
	_shared_mesh = null
	_shared_material = null
	navigation_region = null
	world_root = null
