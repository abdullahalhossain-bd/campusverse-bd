class_name NpcScheduleEntry
extends RefCounted
## Format-independent data model for a scheduled NPC presence window.

var npc_id: String
var day_of_week: DomainEnums.DayOfWeek
var start_minute: int
var end_minute: int
var zone_id: String


func _init(
	p_npc_id: String,
	p_day_of_week: DomainEnums.DayOfWeek,
	p_start_minute: int,
	p_end_minute: int,
	p_zone_id: String
) -> void:
	npc_id = p_npc_id.strip_edges()
	day_of_week = p_day_of_week
	start_minute = p_start_minute
	end_minute = p_end_minute
	zone_id = p_zone_id.strip_edges()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(npc_id):
		result.add_error("SCHEDULE_INVALID_NPC", "npc_id", "Invalid NPC ID '%s'." % npc_id)
	if start_minute < 0 or start_minute >= WorldClock.MINUTES_PER_DAY:
		result.add_error("SCHEDULE_INVALID_START", "start_minute", "Start minute must be between 0 and 1439.")
	if end_minute <= start_minute or end_minute > WorldClock.MINUTES_PER_DAY:
		result.add_error("SCHEDULE_INVALID_END", "end_minute", "End minute must be greater than start_minute and <= 1440.")
	if not DomainId.is_valid_entity_id(zone_id):
		result.add_error("SCHEDULE_INVALID_ZONE", "zone_id", "Invalid zone ID '%s'." % zone_id)
	return result
