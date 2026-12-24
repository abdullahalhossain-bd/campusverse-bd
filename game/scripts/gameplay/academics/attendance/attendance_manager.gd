class_name AttendanceManager
extends RefCounted
## Tracks session-level attendance outcomes and aggregates subject-wise AttendanceRecord models.
## Strictly prevents duplicate attendance records for the same session_id.

enum Status {
	PRESENT,
	LATE,
	ABSENT,
	EXCUSED,
}

var _session_records: Dictionary = {} # session_id -> { subject_id, status }
var _subject_records: Dictionary = {} # subject_id -> AttendanceRecord
var _status_counts: Dictionary = {} # subject_id -> { PRESENT, LATE, ABSENT, EXCUSED }


func record_session_attendance(
	session_id: String,
	subject_id: String,
	status: Status
) -> ValidationResult:
	var sid: String = session_id.strip_edges()
	var sub_id: String = subject_id.strip_edges()
	if sid.is_empty():
		return ValidationResult.fail("ATTENDANCE_INVALID_SESSION", "session_id", "Session ID is required.")
	if not DomainId.is_valid_entity_id(sub_id):
		return ValidationResult.fail("ATTENDANCE_INVALID_SUBJECT", "subject_id", "Invalid subject ID '%s'." % sub_id)
	if _session_records.has(sid):
		return ValidationResult.fail("ATTENDANCE_DUPLICATE_SESSION", "session_id", "Attendance already recorded for session '%s'." % sid)

	if not _subject_records.has(sub_id):
		_subject_records[sub_id] = AttendanceRecord.new(sub_id, 0, 0)
		_status_counts[sub_id] = {
			Status.PRESENT: 0,
			Status.LATE: 0,
			Status.ABSENT: 0,
			Status.EXCUSED: 0,
		}

	var rec: AttendanceRecord = _subject_records[sub_id]
	var counts: Dictionary = _status_counts[sub_id]
	counts[status] = int(counts.get(status, 0)) + 1

	var attended: bool = status == Status.PRESENT or status == Status.LATE
	var rec_res: ValidationResult = rec.record_session(attended)
	if not rec_res.is_valid():
		return rec_res

	_session_records[sid] = {
		"subject_id": sub_id,
		"status": status,
	}
	return ValidationResult.ok()


func has_session_record(session_id: String) -> bool:
	return _session_records.has(session_id.strip_edges())


func get_subject_record(subject_id: String) -> AttendanceRecord:
	return _subject_records.get(subject_id.strip_edges(), null)


func get_subject_status_counts(subject_id: String) -> Dictionary:
	return (_status_counts.get(subject_id.strip_edges(), {}) as Dictionary).duplicate()


func get_semester_summary() -> Dictionary:
	var total: int = 0
	var attended: int = 0
	for sid: Variant in _subject_records.keys():
		var rec: AttendanceRecord = _subject_records[sid]
		total += rec.total_classes
		attended += rec.attended_classes
	var pct: float = (float(attended) / float(total)) * 100.0 if total > 0 else 0.0
	return {
		"total_classes": total,
		"attended_classes": attended,
		"percentage": snappedf(pct, 0.01),
		"subject_count": _subject_records.size(),
	}
