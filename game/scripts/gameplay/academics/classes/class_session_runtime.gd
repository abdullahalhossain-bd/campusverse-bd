class_name ClassSessionRuntime
extends RefCounted
## Coordinates entering, participating in, completing, or leaving a classroom session early.
## Attendance eligibility requires matching room, minimum duration, and no duplicate completion.

enum State {
	IDLE,
	IN_PROGRESS,
	COMPLETED,
	LEFT_EARLY,
}

var min_participation_minutes: float
var late_threshold_minutes: float

var state: State = State.IDLE
var active_slot: TimetableSlot = null
var active_session_id: String = ""
var elapsed_minutes: float = 0.0
var joined_late_minutes: float = 0.0

var _completed_sessions: Dictionary = {} # session_id -> true


func _init(
	p_min_participation_minutes: float = 15.0,
	p_late_threshold_minutes: float = 10.0
) -> void:
	min_participation_minutes = maxf(p_min_participation_minutes, 1.0)
	late_threshold_minutes = maxf(p_late_threshold_minutes, 0.0)


func start_session(
	slot: TimetableSlot,
	session_id: String,
	entered_location_id: String,
	current_minute_of_day: int
) -> ValidationResult:
	if slot == null:
		return ValidationResult.fail("CLASS_SLOT_MISSING", "slot", "TimetableSlot is required.")
	var sid: String = session_id.strip_edges()
	if sid.is_empty():
		return ValidationResult.fail("CLASS_SESSION_ID_MISSING", "session_id", "Session ID is required.")
	if _completed_sessions.has(sid):
		return ValidationResult.fail("CLASS_ALREADY_COMPLETED", "session_id", "Session '%s' has already been completed." % sid)
	if not slot.location_id.is_empty() and entered_location_id.strip_edges() != slot.location_id:
		return ValidationResult.fail("CLASS_WRONG_ROOM", "location_id", "Expected classroom '%s', got '%s'." % [slot.location_id, entered_location_id])

	active_slot = slot
	active_session_id = sid
	elapsed_minutes = 0.0
	joined_late_minutes = maxf(float(current_minute_of_day - slot.start_minute), 0.0)
	state = State.IN_PROGRESS
	return ValidationResult.ok()


func advance_participation(delta_minutes: float) -> void:
	if state == State.IN_PROGRESS and delta_minutes > 0.0:
		elapsed_minutes += delta_minutes


func complete_session(attendance_mgr: AttendanceManager = null) -> ValidationResult:
	if state != State.IN_PROGRESS or active_slot == null:
		return ValidationResult.fail("CLASS_NOT_IN_PROGRESS", "state", "No active class session to complete.")
	if _completed_sessions.has(active_session_id):
		return ValidationResult.fail("CLASS_ALREADY_COMPLETED", "session_id", "Session already completed.")

	var status: AttendanceManager.Status = AttendanceManager.Status.ABSENT
	if elapsed_minutes >= min_participation_minutes:
		status = AttendanceManager.Status.LATE if joined_late_minutes > late_threshold_minutes else AttendanceManager.Status.PRESENT

	if attendance_mgr != null:
		var att_res: ValidationResult = attendance_mgr.record_session_attendance(active_session_id, active_slot.subject_id, status)
		if not att_res.is_valid():
			return att_res

	_completed_sessions[active_session_id] = true
	state = State.COMPLETED
	return ValidationResult.ok()


func leave_early(attendance_mgr: AttendanceManager = null) -> ValidationResult:
	if state != State.IN_PROGRESS or active_slot == null:
		return ValidationResult.fail("CLASS_NOT_IN_PROGRESS", "state", "No active class session to leave.")
	if elapsed_minutes >= min_participation_minutes:
		return complete_session(attendance_mgr)
	if attendance_mgr != null:
		attendance_mgr.record_session_attendance(active_session_id, active_slot.subject_id, AttendanceManager.Status.ABSENT)
	_completed_sessions[active_session_id] = true
	state = State.LEFT_EARLY
	return ValidationResult.ok()
