class_name CampusEntryController
extends RefCounted
## Thin Presentation controller demonstrating Application use-case invocation.
## Depends ONLY on Application use cases and Domain models — never Infrastructure directly.

var _enter_campus_uc: EnterCampusUseCase
var _navigator: ScreenNavigator


func _init(enter_campus_uc: EnterCampusUseCase, navigator: ScreenNavigator) -> void:
	_enter_campus_uc = enter_campus_uc
	_navigator = navigator


func request_enter_campus(player_id: String, campus_id: CampusId, zone_id: String = "") -> UseCaseResult:
	if _navigator != null:
		_navigator.set_state(UiState.loading("common.loading"))

	if _enter_campus_uc == null:
		if _navigator != null:
			_navigator.set_state(UiState.error("common.error_generic", "EnterCampusUseCase missing."))
		return UseCaseResult.fail("USE_CASE_MISSING", "enter_campus_uc", "EnterCampusUseCase is required.")

	var res: UseCaseResult = _enter_campus_uc.execute(player_id, campus_id, zone_id)
	if _navigator != null:
		if res.success:
			_navigator.set_state(UiState.ready())
		else:
			var err_key: String = "campus.unavailable" if res.has_error_code("CAMPUS_UNAVAILABLE") else "common.error_generic"
			_navigator.set_state(UiState.error(err_key))
	return res
