class_name PlayerAnimationHook
extends RefCounted
## Minimal animation state integration hook for idle, walk, and run.
## Decoupled from any specific AnimationTree or licensed character asset.

enum AnimState {
	IDLE,
	WALK,
	RUN,
}

signal state_changed(new_state: AnimState)

var current_state: AnimState = AnimState.IDLE


func update_state(
	horizontal_speed: float,
	_is_on_floor: bool,
	walk_speed: float,
	run_speed: float
) -> AnimState:
	var next_state: AnimState = AnimState.IDLE
	var run_threshold: float = maxf(walk_speed * 1.15, (walk_speed + run_speed) * 0.5)
	if horizontal_speed >= run_threshold:
		next_state = AnimState.RUN
	elif horizontal_speed >= 0.15:
		next_state = AnimState.WALK
	if next_state != current_state:
		current_state = next_state
		state_changed.emit(current_state)
	return current_state


func reset() -> void:
	if current_state != AnimState.IDLE:
		current_state = AnimState.IDLE
		state_changed.emit(current_state)
