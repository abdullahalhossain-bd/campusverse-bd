class_name NpcRuntimeConfig
extends RefCounted
## Runtime configuration wrapping the existing Domain Npc entity.
## Reuses Npc (id, campus_id, display_name, role) without duplicating identity models.

var npc: Npc
var spawn_position: Vector3
var walk_speed: float
var capsule_radius: float
var capsule_height: float
var wander_radius: float
var decision_interval_sec: float
var interaction_distance: float
var interactable: bool
var tint_color: Color
var zone_positions: Dictionary # String (zone_id) -> Vector3


func _init(
	p_npc: Npc,
	p_spawn_position: Vector3 = Vector3.ZERO,
	p_walk_speed: float = 2.6,
	p_capsule_radius: float = 0.36,
	p_capsule_height: float = 1.72,
	p_wander_radius: float = 8.0,
	p_decision_interval_sec: float = 2.0,
	p_interaction_distance: float = 2.8,
	p_interactable: bool = true,
	p_tint_color: Color = Color(0.28, 0.56, 0.44, 1.0),
	p_zone_positions: Dictionary = {}
) -> void:
	npc = p_npc
	spawn_position = p_spawn_position
	walk_speed = p_walk_speed
	capsule_radius = p_capsule_radius
	capsule_height = p_capsule_height
	wander_radius = p_wander_radius
	decision_interval_sec = p_decision_interval_sec
	interaction_distance = p_interaction_distance
	interactable = p_interactable
	tint_color = p_tint_color
	zone_positions = p_zone_positions.duplicate()


func get_npc_id() -> String:
	return npc.id if npc != null else ""


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if npc == null:
		result.add_error("NPC_CONFIG_MISSING_ENTITY", "npc", "Domain Npc entity is required.")
	else:
		result.merge(npc.validate(), "npc")
	if not spawn_position.is_finite():
		result.add_error("NPC_INVALID_SPAWN", "spawn_position", "Spawn position must be finite.")
	if not is_finite(walk_speed) or walk_speed <= 0.0:
		result.add_error("NPC_INVALID_WALK_SPEED", "walk_speed", "Walk speed must be finite and positive.")
	if not is_finite(capsule_radius) or capsule_radius <= 0.0:
		result.add_error("NPC_INVALID_CAPSULE_RADIUS", "capsule_radius", "Capsule radius must be positive.")
	if not is_finite(capsule_height) or capsule_height < capsule_radius * 2.0:
		result.add_error("NPC_INVALID_CAPSULE_HEIGHT", "capsule_height", "Capsule height must be >= 2 * radius.")
	if not is_finite(wander_radius) or wander_radius < 0.0:
		result.add_error("NPC_INVALID_WANDER_RADIUS", "wander_radius", "Wander radius must be non-negative.")
	if not is_finite(decision_interval_sec) or decision_interval_sec <= 0.0:
		result.add_error("NPC_INVALID_DECISION_INTERVAL", "decision_interval_sec", "Decision interval must be positive.")
	if not is_finite(interaction_distance) or interaction_distance <= 0.0:
		result.add_error("NPC_INVALID_INTERACTION_DISTANCE", "interaction_distance", "Interaction distance must be positive.")
	return result
