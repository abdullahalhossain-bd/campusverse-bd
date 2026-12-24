class_name UiState
extends RefCounted
## Lightweight UI state model representing screen lifecycle without coupling to scene nodes.

enum Status {
	IDLE,
	LOADING,
	READY,
	EMPTY,
	ERROR,
}

var status: Status
var message_key: String
var detail_text: String


func _init(
	p_status: Status = Status.IDLE,
	p_message_key: String = "",
	p_detail_text: String = ""
) -> void:
	status = p_status
	message_key = p_message_key
	detail_text = p_detail_text


static func idle() -> UiState:
	return UiState.new(Status.IDLE)


static func loading(p_message_key: String = "common.loading") -> UiState:
	return UiState.new(Status.LOADING, p_message_key)


static func ready() -> UiState:
	return UiState.new(Status.READY)


static func empty(p_message_key: String = "common.empty") -> UiState:
	return UiState.new(Status.EMPTY, p_message_key)


static func error(p_message_key: String = "common.error_generic", p_detail: String = "") -> UiState:
	return UiState.new(Status.ERROR, p_message_key, p_detail)


func is_loading() -> bool:
	return status == Status.LOADING


func is_error() -> bool:
	return status == Status.ERROR


func is_empty() -> bool:
	return status == Status.EMPTY


func is_ready() -> bool:
	return status == Status.READY
