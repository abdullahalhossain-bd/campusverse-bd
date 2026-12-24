class_name NpcNavigationAdapter
extends RefCounted
## Navigation validation, repath throttling, and stuck-detection helper for campus NPCs.
## Keeps navigation independent of hardcoded campus geometry and degrades gracefully offline.

var stopping_distance: float
var min_repath_interval_sec: float
var stuck_timeout_sec: float
var min_progress_distance: float

var _repath_cooldown: float = 0.0
var _stuck_timer: float = 0.0
var _last_progress_pos: Vector3 = Vector3.ZERO
var _has_progress_anchor: bool = false


func _init(
	p_stopping_distance: float = 0.75,
	p_min_repath_interval_sec: float = 0.75,
	p_stuck_timeout_sec: float = 2.5,
	p_min_progress_distance: float = 0.15
) -> void:
	stopping_distance = maxf(p_stopping_distance, 0.1)
	min_repath_interval_sec = maxf(p_min_repath_interval_sec, 0.1)
	stuck_timeout_sec = maxf(p_stuck_timeout_sec, 0.5)
	min_progress_distance = maxf(p_min_progress_distance, 0.02)


func is_destination_valid(
	destination: Vector3,
	world_config: WorldEnvironmentConfig,
	capsule_radius: float = 0.36,
	capsule_height: float = 1.72
) -> bool:
	if not destination.is_finite():
		return false
	if world_config == null:
		return true
	return GameplaySession.is_spawn_clear(world_config, destination, capsule_radius, capsule_height)


func can_repath(delta: float) -> bool:
	_repath_cooldown = maxf(_repath_cooldown - maxf(delta, 0.0), 0.0)
	if _repath_cooldown > 0.0:
		return false
	_repath_cooldown = min_repath_interval_sec
	return true


func check_stuck(current_pos: Vector3, delta: float) -> bool:
	if not _has_progress_anchor:
		_last_progress_pos = current_pos
		_has_progress_anchor = true
		_stuck_timer = 0.0
		return false

	var moved: float = Vector2(current_pos.x - _last_progress_pos.x, current_pos.z - _last_progress_pos.z).length()
	if moved >= min_progress_distance:
		_last_progress_pos = current_pos
		_stuck_timer = 0.0
		return false

	_stuck_timer += maxf(delta, 0.0)
	return _stuck_timer >= stuck_timeout_sec


func reset_tracking() -> void:
	_repath_cooldown = 0.0
	_stuck_timer = 0.0
	_has_progress_anchor = false
