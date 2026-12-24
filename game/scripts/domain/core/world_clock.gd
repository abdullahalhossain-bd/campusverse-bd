class_name WorldClock
extends RefCounted
## Pure domain clock tracking campus simulation day index and minute of day.

const MINUTES_PER_HOUR: int = 60
const MINUTES_PER_DAY: int = 1440
const DAYS_PER_WEEK: int = 7

var day_index: int
var minute_of_day: int


func _init(p_day_index: int = 0, p_minute_of_day: int = 540) -> void:
	day_index = maxi(0, p_day_index)
	minute_of_day = clampi(p_minute_of_day, 0, MINUTES_PER_DAY - 1)


func get_hour() -> int:
	return minute_of_day / MINUTES_PER_HOUR


func get_minute() -> int:
	return minute_of_day % MINUTES_PER_HOUR


func get_day_of_week() -> DomainEnums.DayOfWeek:
	return (day_index % DAYS_PER_WEEK) as DomainEnums.DayOfWeek


func advance_minutes(delta_minutes: int) -> ValidationResult:
	if delta_minutes < 0:
		return ValidationResult.fail("CLOCK_NEGATIVE_DELTA", "delta_minutes", "Cannot advance clock backwards.")
	var total: int = minute_of_day + delta_minutes
	day_index += total / MINUTES_PER_DAY
	minute_of_day = total % MINUTES_PER_DAY
	return ValidationResult.ok()


func to_total_minutes() -> int:
	return day_index * MINUTES_PER_DAY + minute_of_day


func format_hh_mm() -> String:
	return "%02d:%02d" % [get_hour(), get_minute()]


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if day_index < 0:
		result.add_error("CLOCK_INVALID_DAY", "day_index", "Day index must be non-negative.")
	if minute_of_day < 0 or minute_of_day >= MINUTES_PER_DAY:
		result.add_error("CLOCK_INVALID_MINUTE", "minute_of_day", "Minute of day must be between 0 and 1439.")
	return result
