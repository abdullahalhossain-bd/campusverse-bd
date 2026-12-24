class_name NpcBehaviorFsm
extends RefCounted
## Lightweight deterministic finite state machine for campus NPCs.
## Enforces explicit transitions and throttles decision intervals for Android efficiency.

enum State {
	IDLE,
	WANDER,
	SCHEDULED_MOVE,
	GO_TO_LOCATION,
	RETURN_TO_IDLE,
}

signal state_changed(from_state: State, to_state: State)

var current_state: State = State.IDLE
var target_position: Vector3 = Vector3.ZERO
var decision_interval_sec: float = 2.0

var _decision_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

const ALLOWED_TRANSITIONS: Dictionary = {
	State.IDLE: [State.WANDER, State.SCHEDULED_MOVE, State.GO_TO_LOCATION],
	State.WANDER: [State.RETURN_TO_IDLE, State.SCHEDULED_MOVE, State.GO_TO_LOCATION, State.IDLE],
	State.SCHEDULED_MOVE: [State.RETURN_TO_IDLE, State.GO_TO_LOCATION, State.IDLE],
	State.GO_TO_LOCATION: [State.RETURN_TO_IDLE, State.SCHEDULED_MOVE, State.IDLE],
	State.RETURN_TO_IDLE: [State.IDLE, State.SCHEDULED_MOVE, State.GO_TO_LOCATION],
}


func _init(p_decision_interval_sec: float = 2.0, p_seed: int = 1337) -> void:
	decision_interval_sec = maxf(p_decision_interval_sec, 0.1)
	_rng.seed = p_seed


func can_transition(to_state: State) -> bool:
	if to_state == current_state:
		return false
	var allowed: Array = ALLOWED_TRANSITIONS.get(current_state, [])
	return allowed.has(to_state)


func transition_to(to_state: State, p_target_position: Vector3 = Vector3.ZERO) -> bool:
	if not can_transition(to_state):
		return false
	var prev: State = current_state
	current_state = to_state
	if to_state == State.WANDER or to_state == State.SCHEDULED_MOVE or to_state == State.GO_TO_LOCATION:
		target_position = p_target_position
	state_changed.emit(prev, current_state)
	return true


func complete_return_to_idle() -> bool:
	if current_state != State.RETURN_TO_IDLE:
		return false
	return transition_to(State.IDLE)


func tick_decision_timer(delta: float) -> bool:
	_decision_timer += maxf(delta, 0.0)
	if _decision_timer < decision_interval_sec:
		return false
	_decision_timer = 0.0
	return true


func pick_wander_destination(origin: Vector3, radius: float) -> Vector3:
	if radius <= 0.1:
		return origin
	var angle: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(radius * 0.25, radius)
	return Vector3(origin.x + cos(angle) * dist, origin.y, origin.z + sin(angle) * dist)


func reset() -> void:
	var prev: State = current_state
	current_state = State.IDLE
	target_position = Vector3.ZERO
	_decision_timer = 0.0
	if prev != State.IDLE:
		state_changed.emit(prev, State.IDLE)
