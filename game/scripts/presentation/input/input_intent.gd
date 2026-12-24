class_name InputIntent
extends RefCounted
## Extensible input abstraction decoupling UI/future gameplay from touch, keyboard,
## mouse, or controller devices. Movement and camera execution are intentionally deferred.

enum DeviceKind {
	TOUCH,
	KEYBOARD_MOUSE,
	GAMEPAD,
}

enum Action {
	NONE,
	CONFIRM,
	CANCEL,
	BACK,
	INTERACT,
	PAUSE,
}

var device: DeviceKind
var action: Action
var move_vector: Vector2
var look_delta: Vector2


func _init(
	p_device: DeviceKind = DeviceKind.TOUCH,
	p_action: Action = Action.NONE,
	p_move_vector: Vector2 = Vector2.ZERO,
	p_look_delta: Vector2 = Vector2.ZERO
) -> void:
	device = p_device
	action = p_action
	move_vector = p_move_vector.limit_length(1.0)
	look_delta = p_look_delta


static func ui_action(p_action: Action, p_device: DeviceKind = DeviceKind.TOUCH) -> InputIntent:
	return InputIntent.new(p_device, p_action, Vector2.ZERO, Vector2.ZERO)
