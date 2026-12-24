class_name AcademicCalendar
extends RefCounted
## Configurable campus academic calendar reusing Domain WorldClock.
## Uses injected simulation time only; never reads system wall-clock time.

var semester_id: String
var term_name: LocalizedText
var clock: WorldClock
var holiday_day_indices: Array[int] = []
var non_class_weekdays: Array[DomainEnums.DayOfWeek] = []


func _init(
	p_semester_id: String,
	p_term_name: LocalizedText,
	p_clock: WorldClock = null,
	p_holiday_day_indices: Array[int] = [],
	p_non_class_weekdays: Array[DomainEnums.DayOfWeek] = []
) -> void:
	semester_id = p_semester_id.strip_edges()
	term_name = p_term_name
	clock = p_clock if p_clock != null else WorldClock.new(0, 8 * 60)
	holiday_day_indices = p_holiday_day_indices.duplicate()
	non_class_weekdays = p_non_class_weekdays.duplicate()


func is_class_day(day_index: int = -1) -> bool:
	var target_day: int = clock.day_index if day_index < 0 else day_index
	if holiday_day_indices.has(target_day):
		return false
	var dow: DomainEnums.DayOfWeek = (target_day % WorldClock.DAYS_PER_WEEK) as DomainEnums.DayOfWeek
	if non_class_weekdays.has(dow):
		return false
	return true


func advance_minutes(delta_minutes: int) -> ValidationResult:
	if clock == null:
		return ValidationResult.fail("ACADEMIC_CLOCK_MISSING", "clock", "WorldClock is required.")
	return clock.advance_minutes(delta_minutes)


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(semester_id):
		result.add_error("ACADEMIC_INVALID_SEMESTER", "semester_id", "Invalid semester ID '%s'." % semester_id)
	if term_name == null:
		result.add_error("ACADEMIC_TERM_MISSING", "term_name", "Term name is required.")
	else:
		result.merge(term_name.validate(), "term_name")
	if clock == null:
		result.add_error("ACADEMIC_CLOCK_MISSING", "clock", "WorldClock is required.")
	else:
		result.merge(clock.validate(), "clock")
	return result
