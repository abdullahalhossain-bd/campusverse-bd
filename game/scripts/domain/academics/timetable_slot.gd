class_name TimetableSlot
extends RefCounted
## Value object representing one scheduled class period in a weekly campus timetable.

var slot_id: String
var subject_id: String
var day_of_week: DomainEnums.DayOfWeek
var start_minute: int
var end_minute: int
var location_id: String


func _init(
	p_slot_id: String,
	p_subject_id: String,
	p_day_of_week: DomainEnums.DayOfWeek,
	p_start_minute: int,
	p_end_minute: int,
	p_location_id: String = ""
) -> void:
	slot_id = p_slot_id.strip_edges()
	subject_id = p_subject_id.strip_edges()
	day_of_week = p_day_of_week
	start_minute = p_start_minute
	end_minute = p_end_minute
	location_id = p_location_id.strip_edges()


func overlaps_with(other: TimetableSlot) -> bool:
	if other == null or day_of_week != other.day_of_week:
		return false
	return start_minute < other.end_minute and other.start_minute < end_minute


func contains_minute(minute_of_day: int) -> bool:
	return minute_of_day >= start_minute and minute_of_day < end_minute


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(slot_id):
		result.add_error("SLOT_INVALID_ID", "slot_id", "Invalid timetable slot ID '%s'." % slot_id)
	if not DomainId.is_valid_entity_id(subject_id):
		result.add_error("SLOT_INVALID_SUBJECT", "subject_id", "Invalid subject ID '%s'." % subject_id)
	if start_minute < 0 or start_minute >= WorldClock.MINUTES_PER_DAY:
		result.add_error("SLOT_INVALID_START", "start_minute", "Start minute must be between 0 and 1439.")
	if end_minute <= start_minute or end_minute > WorldClock.MINUTES_PER_DAY:
		result.add_error("SLOT_INVALID_END", "end_minute", "End minute must be greater than start_minute and <= 1440.")
	if not location_id.is_empty() and not DomainId.is_valid_entity_id(location_id):
		result.add_error("SLOT_INVALID_LOCATION", "location_id", "Invalid location ID '%s'." % location_id)
	return result
