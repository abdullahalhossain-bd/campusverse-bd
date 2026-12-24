class_name ScreenNavigator
extends RefCounted
## Manages screen navigation stack, safe replacement, cleanup lifecycle,
## and shared UiState without requiring a global autoload singleton.

signal screen_changed(screen_id: String)
signal state_changed(state: UiState)

var registry: ScreenRegistry
var container: Node
var current_screen_id: String = ""
var current_screen: CvScreen = null
var current_state: UiState = UiState.idle()
var _history: Array[String] = []
var disposed_screen_count: int = 0


func _init(p_registry: ScreenRegistry, p_container: Node = null) -> void:
	registry = p_registry
	container = p_container


func navigate_to(screen_id: String, add_to_history: bool = true) -> ValidationResult:
	if registry == null:
		return ValidationResult.fail("NAV_NO_REGISTRY", "registry", "ScreenRegistry is required.")
	var trimmed: String = screen_id.strip_edges()
	if not registry.has_screen(trimmed):
		set_state(UiState.error("common.error_generic", "Screen '%s' not found." % trimmed))
		return ValidationResult.fail("NAV_SCREEN_NOT_FOUND", "screen_id", "Screen '%s' is not registered." % trimmed)

	var next_screen: CvScreen = registry.create_screen(trimmed)
	if next_screen == null:
		set_state(UiState.error("common.error_generic", "Failed creating screen '%s'." % trimmed))
		return ValidationResult.fail("NAV_SCREEN_CREATE_FAILED", "screen_id", "Factory for '%s' did not return a CvScreen." % trimmed)

	if add_to_history and not current_screen_id.is_empty():
		_history.append(current_screen_id)

	_teardown_current_screen()

	current_screen_id = trimmed
	current_screen = next_screen
	if container != null:
		container.add_child(current_screen)
	current_screen.on_enter()
	set_state(UiState.ready())
	screen_changed.emit(current_screen_id)
	return ValidationResult.ok()


func replace_with(screen_id: String) -> ValidationResult:
	return navigate_to(screen_id, false)


func can_go_back() -> bool:
	return not _history.is_empty()


func go_back() -> ValidationResult:
	if _history.is_empty():
		return ValidationResult.fail("NAV_EMPTY_HISTORY", "history", "No previous screen in navigation history.")
	var previous_id: String = _history.pop_back() as String
	return navigate_to(previous_id, false)


func history_size() -> int:
	return _history.size()


func set_state(new_state: UiState) -> void:
	current_state = new_state if new_state != null else UiState.idle()
	if current_screen != null:
		current_screen.apply_state(current_state)
	state_changed.emit(current_state)


func _teardown_current_screen() -> void:
	if current_screen == null:
		return
	current_screen.on_exit()
	if current_screen.get_parent() != null:
		current_screen.get_parent().remove_child(current_screen)
	current_screen.queue_free()
	current_screen = null
	disposed_screen_count += 1
