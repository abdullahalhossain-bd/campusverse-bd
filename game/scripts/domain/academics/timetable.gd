class_name Timetable
extends RefCounted
## Domain aggregate for a campus weekly schedule with non-overlapping slot validation.

var campus_id: CampusId
var slots: Array[TimetableSlot] = []


func _init(p_campus_id: CampusId, p_slots: Array[TimetableSlot] = []) -> void:
	campus_id = p_campus_id
	slots = p_slots.duplicate()


func get_slot_at(day: DomainEnums.DayOfWeek, minute_of_day: int) -> TimetableSlot:
	for slot: TimetableSlot in slots:
		if slot != null and slot.day_of_week == day and slot.contains_minute(minute_of_day):
			return slot
	return null


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if campus_id == null:
		result.add_error("CAMPUS_ID_MISSING", "campus_id", "Campus ID is required for timetable.")
	else:
		result.merge(campus_id.validate())

	var seen_ids: Dictionary = {}
	for i: int in range(slots.size()):
		var slot: TimetableSlot = slots[i]
		if slot == null:
			result.add_error("TIMETABLE_NULL_SLOT", "slots[%d]" % i, "Timetable slot cannot be null.")
			continue
		result.merge(slot.validate(), "slots[%d]" % i)
		if seen_ids.has(slot.slot_id):
			result.add_error("TIMETABLE_DUPLICATE_SLOT", "slots[%d].slot_id" % i, "Duplicate slot ID '%s'." % slot.slot_id)
		seen_ids[slot.slot_id] = true
		for j: int in range(i + 1, slots.size()):
			var other: TimetableSlot = slots[j]
			if other != null and slot.overlaps_with(other):
				result.add_error(
					"TIMETABLE_OVERLAP",
					"slots[%d]" % j,
					"Slot '%s' overlaps with '%s'." % [other.slot_id, slot.slot_id]
				)
	return result
