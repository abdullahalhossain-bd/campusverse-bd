class_name PlayerInputSource
extends RefCounted
## Lightweight input adapter producing Task 05 InputIntent instances.
## Reuses InputIntent directly without duplicating input models.

var _enabled: bool = true
var _touch_move: Vector2 = Vector2.ZERO
var _touch_look_delta: Vector2 = Vector2.ZERO
var _touch_running: bool = false
var _last_device: InputIntent.DeviceKind = InputIntent.DeviceKind.TOUCH


func is_enabled() -> bool:
	return _enabled


func set_input_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not _enabled:
		cancel_all()


func set_touch_move(move_vector: Vector2) -> void:
	if not _enabled:
		_touch_move = Vector2.ZERO
		return
	_touch_move = normalize_move_vector(move_vector)
	_last_device = InputIntent.DeviceKind.TOUCH


func add_touch_look_delta(delta: Vector2) -> void:
	if not _enabled:
		return
	if delta.is_finite():
		_touch_look_delta += delta
		_last_device = InputIntent.DeviceKind.TOUCH


func set_touch_running(is_running: bool) -> void:
	_touch_running = _enabled and is_running


func is_touch_running() -> bool:
	return _enabled and _touch_running


func cancel_all() -> void:
	_touch_move = Vector2.ZERO
	_touch_look_delta = Vector2.ZERO
	_touch_running = false


func consume_intent(
	p_move_override: Vector2 = Vector2.ZERO,
	p_look_override: Vector2 = Vector2.ZERO,
	p_device_override: InputIntent.DeviceKind = InputIntent.DeviceKind.TOUCH,
	p_has_override: bool = false
) -> InputIntent:
	if not _enabled:
		cancel_all()
		return InputIntent.new(_last_device, InputIntent.Action.NONE, Vector2.ZERO, Vector2.ZERO)

	var look_out: Vector2 = _touch_look_delta
	_touch_look_delta = Vector2.ZERO

	if p_has_override:
		_last_device = p_device_override
		return InputIntent.new(
			p_device_override,
			InputIntent.Action.NONE,
			normalize_move_vector(p_move_override),
			p_look_override if p_look_override.is_finite() else Vector2.ZERO
		)

	return InputIntent.new(
		_last_device,
		InputIntent.Action.NONE,
		_touch_move,
		look_out
	)


static func normalize_move_vector(raw: Vector2) -> Vector2:
	if not raw.is_finite():
		return Vector2.ZERO
	return raw.limit_length(1.0)


static func read_keyboard_move_vector() -> Vector2:
	var x: float = 0.0
	var y: float = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		y += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		y -= 1.0
	return normalize_move_vector(Vector2(x, y))


static func read_gamepad_move_vector(device_id: int = 0, deadzone: float = 0.15) -> Vector2:
	var raw := Vector2(
		Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y)
	)
	if raw.length() < deadzone:
		return Vector2.ZERO
	return normalize_move_vector(raw)
