class_name AcademicTimetableRuntime
extends RefCounted
## Reusable timetable runtime reusing Domain Subject and TimetableSlot.
## Tracks per-slot status transitions and detects schedule overlaps deterministically.

enum SlotStatus {
	UPCOMING,
	IN_PROGRESS,
	COMPLETED,
	MISSED,
	CANCELLED,
}

var _subjects_by_id: Dictionary = {} # subject_id -> Subject
var _slots: Array[TimetableSlot] = []
var _slot_statuses: Dictionary = {} # slot_id -> SlotStatus
var _slot_teachers: Dictionary = {} # slot_id -> teacher_npc_id


func configure(
	subjects: Array[Subject],
	slots: Array[TimetableSlot],
	teacher_by_slot: Dictionary = {}
) -> ValidationResult:
	_subjects_by_id.clear()
	_slots.clear()
	_slot_statuses.clear()
	_slot_teachers.clear()

	var result := ValidationResult.new()
	for subj: Subject in subjects:
		if subj == null:
			result.add_error("TIMETABLE_NULL_SUBJECT", "subjects", "Subject cannot be null.")
			continue
		var s_check: ValidationResult = subj.validate()
		if not s_check.is_valid():
			result.merge(s_check, subj.id)
			continue
		if _subjects_by_id.has(subj.id):
			result.add_error("TIMETABLE_DUP_SUBJECT", subj.id, "Duplicate subject ID '%s'." % subj.id)
			continue
		_subjects_by_id[subj.id] = subj

	var seen_slot_ids: Dictionary = {}
	for i: int in range(slots.size()):
		var slot: TimetableSlot = slots[i]
		if slot == null:
			result.add_error("TIMETABLE_NULL_SLOT", "slots[%d]" % i, "TimetableSlot cannot be null.")
			continue
		var check: ValidationResult = slot.validate()
		if not check.is_valid():
			result.merge(check, slot.slot_id)
			continue
		if seen_slot_ids.has(slot.slot_id):
			result.add_error("TIMETABLE_DUP_SLOT", slot.slot_id, "Duplicate slot ID '%s'." % slot.slot_id)
			continue
		if not _subjects_by_id.has(slot.subject_id):
			result.add_error("TIMETABLE_UNKNOWN_SUBJECT", slot.slot_id, "Slot '%s' references unknown subject '%s'." % [slot.slot_id, slot.subject_id])
			continue
		seen_slot_ids[slot.slot_id] = true
		_slots.append(slot)
		_slot_statuses[slot.slot_id] = SlotStatus.UPCOMING
		if teacher_by_slot.has(slot.slot_id):
			_slot_teachers[slot.slot_id] = str(teacher_by_slot[slot.slot_id])

	# Overlap check across all validated slots
	for i: int in range(_slots.size()):
		for j: int in range(i + 1, _slots.size()):
			if _slots[i].overlaps_with(_slots[j]):
				result.add_error(
					"TIMETABLE_OVERLAP",
					_slots[j].slot_id,
					"Slot '%s' overlaps with '%s'." % [_slots[j].slot_id, _slots[i].slot_id]
				)

	if not result.is_valid():
		_subjects_by_id.clear()
		_slots.clear()
		_slot_statuses.clear()
		_slot_teachers.clear()
	return result


func get_subject(subject_id: String) -> Subject:
	return _subjects_by_id.get(subject_id.strip_edges(), null)


func get_slot_status(slot_id: String) -> SlotStatus:
	return int(_slot_statuses.get(slot_id, SlotStatus.UPCOMING)) as SlotStatus


func set_slot_status(slot_id: String, new_status: SlotStatus) -> bool:
	if not _slot_statuses.has(slot_id):
		return false
	_slot_statuses[slot_id] = new_status
	return true


func cancel_slot(slot_id: String) -> bool:
	return set_slot_status(slot_id, SlotStatus.CANCELLED)


func get_current_slot(clock: WorldClock) -> TimetableSlot:
	if clock == null:
		return null
	var dow: DomainEnums.DayOfWeek = clock.get_day_of_week()
	for slot: TimetableSlot in _slots:
		if get_slot_status(slot.slot_id) == SlotStatus.CANCELLED:
			continue
		if slot.day_of_week == dow and slot.contains_minute(clock.minute_of_day):
			return slot
	return null


func get_upcoming_slots(clock: WorldClock) -> Array[TimetableSlot]:
	var out: Array[TimetableSlot] = []
	if clock == null:
		return out
	var dow: DomainEnums.DayOfWeek = clock.get_day_of_week()
	for slot: TimetableSlot in _slots:
		if slot.day_of_week != dow:
			continue
		if get_slot_status(slot.slot_id) == SlotStatus.CANCELLED:
			continue
		if slot.start_minute >= clock.minute_of_day:
			out.append(slot)
	out.sort_custom(func(a: TimetableSlot, b: TimetableSlot) -> bool: return a.start_minute < b.start_minute)
	return out


func get_all_slots() -> Array[TimetableSlot]:
	return _slots.duplicate()


func get_subject_credits_map() -> Dictionary:
	var out: Dictionary = {}
	for sid: Variant in _subjects_by_id.keys():
		var subj: Subject = _subjects_by_id[sid]
		out[str(sid)] = subj.credit_hours
	return out
