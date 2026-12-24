class_name TouchControlsOverlay
extends Control
## Android-friendly Presentation layer touch controls (virtual joystick + look drag zone).
## Emits normalized input signals only; contains zero gameplay or physics movement logic.

signal move_input_changed(move_vector: Vector2)
signal look_delta_changed(look_delta: Vector2)
signal run_toggled(is_running: bool)
signal input_cancelled()

var joystick_radius: float = 72.0
var joystick_deadzone: float = 0.12
var input_enabled: bool = true

var _move_finger_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_vector: Vector2 = Vector2.ZERO
var _look_finger_id: int = -1
var _run_active: bool = false

var _joystick_zone: Control = null
var _joystick_base: ColorRect = null
var _joystick_knob: ColorRect = null
var _look_zone: Control = null
var _run_button: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_controls()
	_apply_safe_area_padding()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel_touches()


func set_controls_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not input_enabled:
		cancel_touches()
	visible = enabled


func cancel_touches() -> void:
	_move_finger_id = -1
	_look_finger_id = -1
	_move_vector = Vector2.ZERO
	_run_active = false
	if _joystick_knob != null and _joystick_base != null:
		_joystick_knob.position = (_joystick_base.size - _joystick_knob.size) * 0.5
	move_input_changed.emit(Vector2.ZERO)
	run_toggled.emit(false)
	input_cancelled.emit()


func get_move_vector() -> Vector2:
	return _move_vector


func _input(event: InputEvent) -> void:
	if not input_enabled:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _move_finger_id == -1 and _is_inside_control(_joystick_zone, touch.position):
				_move_finger_id = touch.index
				_move_origin = touch.position
				_update_joystick(touch.position)
			elif _look_finger_id == -1 and _is_inside_control(_look_zone, touch.position):
				_look_finger_id = touch.index
		else:
			if touch.index == _move_finger_id:
				_move_finger_id = -1
				_move_vector = Vector2.ZERO
				if _joystick_knob != null and _joystick_base != null:
					_joystick_knob.position = (_joystick_base.size - _joystick_knob.size) * 0.5
				move_input_changed.emit(Vector2.ZERO)
			elif touch.index == _look_finger_id:
				_look_finger_id = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_finger_id:
			_update_joystick(drag.position)
		elif drag.index == _look_finger_id:
			look_delta_changed.emit(drag.relative)


func _update_joystick(touch_pos: Vector2) -> void:
	var offset: Vector2 = touch_pos - _move_origin
	_move_vector = compute_joystick_vector(offset, joystick_radius, joystick_deadzone)
	if _joystick_knob != null and _joystick_base != null:
		var clamped_offset: Vector2 = offset.limit_length(joystick_radius)
		var center: Vector2 = (_joystick_base.size - _joystick_knob.size) * 0.5
		_joystick_knob.position = center + clamped_offset
	move_input_changed.emit(_move_vector)


static func compute_joystick_vector(offset: Vector2, max_radius: float, deadzone: float = 0.12) -> Vector2:
	if max_radius <= 0.0 or not offset.is_finite():
		return Vector2.ZERO
	var scaled: Vector2 = (offset / max_radius).limit_length(1.0)
	if scaled.length() < deadzone:
		return Vector2.ZERO
	return scaled


func _is_inside_control(ctrl: Control, global_pt: Vector2) -> bool:
	if ctrl == null or not ctrl.visible:
		return false
	return ctrl.get_global_rect().has_point(global_pt)


func _build_controls() -> void:
	_joystick_zone = Control.new()
	_joystick_zone.name = "MoveJoystickZone"
	_joystick_zone.anchor_left = 0.0
	_joystick_zone.anchor_right = 0.45
	_joystick_zone.anchor_top = 0.35
	_joystick_zone.anchor_bottom = 1.0
	_joystick_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_joystick_zone)

	_joystick_base = ColorRect.new()
	_joystick_base.name = "JoystickBase"
	_joystick_base.color = Color(0.1, 0.12, 0.16, 0.35)
	_joystick_base.custom_minimum_size = Vector2(144.0, 144.0)
	_joystick_base.size = Vector2(144.0, 144.0)
	_joystick_base.anchor_left = 0.0
	_joystick_base.anchor_top = 1.0
	_joystick_base.anchor_bottom = 1.0
	_joystick_base.offset_left = 36.0
	_joystick_base.offset_bottom = -36.0
	_joystick_base.offset_right = 180.0
	_joystick_base.offset_top = -180.0
	_joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_zone.add_child(_joystick_base)

	_joystick_knob = ColorRect.new()
	_joystick_knob.name = "JoystickKnob"
	_joystick_knob.color = Color(0.92, 0.94, 0.98, 0.65)
	_joystick_knob.size = Vector2(56.0, 56.0)
	_joystick_knob.position = (_joystick_base.size - _joystick_knob.size) * 0.5
	_joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_base.add_child(_joystick_knob)

	_look_zone = Control.new()
	_look_zone.name = "CameraLookZone"
	_look_zone.anchor_left = 0.45
	_look_zone.anchor_right = 1.0
	_look_zone.anchor_top = 0.0
	_look_zone.anchor_bottom = 1.0
	_look_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_look_zone)

	_run_button = Button.new()
	_run_button.name = "RunButton"
	_run_button.text = "Run"
	_run_button.custom_minimum_size = Vector2(96.0, 64.0)
	_run_button.anchor_left = 1.0
	_run_button.anchor_right = 1.0
	_run_button.anchor_top = 1.0
	_run_button.anchor_bottom = 1.0
	_run_button.offset_left = -132.0
	_run_button.offset_right = -36.0
	_run_button.offset_top = -104.0
	_run_button.offset_bottom = -40.0
	_run_button.toggle_mode = true
	_run_button.toggled.connect(func(pressed: bool) -> void:
		_run_active = pressed and input_enabled
		run_toggled.emit(_run_active)
	)
	add_child(_run_button)


func _apply_safe_area_padding() -> void:
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win: Vector2i = DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return
	var left_pad: float = maxf(float(safe.position.x), 0.0)
	var bottom_pad: float = maxf(float(win.y - safe.end.y), 0.0)
	var right_pad: float = maxf(float(win.x - safe.end.x), 0.0)
	if _joystick_base != null:
		_joystick_base.offset_left = 36.0 + left_pad
		_joystick_base.offset_right = 180.0 + left_pad
		_joystick_base.offset_bottom = -(36.0 + bottom_pad)
		_joystick_base.offset_top = -(180.0 + bottom_pad)
	if _run_button != null:
		_run_button.offset_right = -(36.0 + right_pad)
		_run_button.offset_left = -(132.0 + right_pad)
		_run_button.offset_bottom = -(40.0 + bottom_pad)
		_run_button.offset_top = -(104.0 + bottom_pad)
