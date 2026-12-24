class_name ExamRuntime
extends RefCounted
## Extensible examination scheduler and result submission validator.
## Produces validated Domain ExamResult records via GradingProfile; prevents duplicate submissions.

enum ExamType {
	CLASS_TEST,
	MIDTERM,
	FINAL,
}

enum Status {
	SCHEDULED,
	IN_PROGRESS,
	COMPLETED,
}

var _exams: Dictionary = {} # exam_id -> Dictionary metadata
var _results: Dictionary = {} # exam_id -> ExamResult


func schedule_exam(
	exam_id: String,
	subject_id: String,
	exam_type: ExamType,
	day_index: int,
	start_minute: int,
	duration_minutes: int,
	location_id: String,
	max_marks: float
) -> ValidationResult:
	var eid: String = exam_id.strip_edges()
	var sid: String = subject_id.strip_edges()
	if not DomainId.is_valid_entity_id(eid):
		return ValidationResult.fail("EXAM_INVALID_ID", "exam_id", "Invalid exam ID '%s'." % eid)
	if not DomainId.is_valid_entity_id(sid):
		return ValidationResult.fail("EXAM_INVALID_SUBJECT", "subject_id", "Invalid subject ID '%s'." % sid)
	if _exams.has(eid):
		return ValidationResult.fail("EXAM_DUPLICATE_ID", "exam_id", "Exam '%s' already scheduled." % eid)
	if max_marks <= 0.0 or duration_minutes <= 0:
		return ValidationResult.fail("EXAM_INVALID_CONFIG", "max_marks", "Max marks and duration must be positive.")

	_exams[eid] = {
		"exam_id": eid,
		"subject_id": sid,
		"exam_type": exam_type,
		"day_index": maxi(0, day_index),
		"start_minute": clampi(start_minute, 0, WorldClock.MINUTES_PER_DAY - 1),
		"duration_minutes": duration_minutes,
		"location_id": location_id.strip_edges(),
		"max_marks": max_marks,
		"status": Status.SCHEDULED,
	}
	return ValidationResult.ok()


func start_exam(exam_id: String) -> ValidationResult:
	var eid: String = exam_id.strip_edges()
	if not _exams.has(eid):
		return ValidationResult.fail("EXAM_NOT_FOUND", "exam_id", "Exam '%s' not found." % eid)
	if int(_exams[eid]["status"]) == Status.COMPLETED:
		return ValidationResult.fail("EXAM_ALREADY_COMPLETED", "status", "Exam '%s' already completed." % eid)
	_exams[eid]["status"] = Status.IN_PROGRESS
	return ValidationResult.ok()


func submit_marks(
	exam_id: String,
	marks_obtained: float,
	grading: GradingProfile
) -> ValidationResult:
	var eid: String = exam_id.strip_edges()
	if not _exams.has(eid):
		return ValidationResult.fail("EXAM_NOT_FOUND", "exam_id", "Exam '%s' not found." % eid)
	if _results.has(eid):
		return ValidationResult.fail("EXAM_DUPLICATE_RESULT", "exam_id", "Result already submitted for exam '%s'." % eid)
	if grading == null:
		return ValidationResult.fail("EXAM_GRADING_MISSING", "grading", "GradingProfile is required.")

	var meta: Dictionary = _exams[eid]
	var max_marks: float = float(meta["max_marks"])
	var res: ExamResult = grading.evaluate_exam_result(eid, str(meta["subject_id"]), marks_obtained, max_marks)
	var check: ValidationResult = res.validate()
	if not check.is_valid():
		return check

	_results[eid] = res
	meta["status"] = Status.COMPLETED
	return ValidationResult.ok()


func get_exam_status(exam_id: String) -> Status:
	if not _exams.has(exam_id):
		return Status.SCHEDULED
	return int(_exams[exam_id]["status"]) as Status


func get_result(exam_id: String) -> ExamResult:
	return _results.get(exam_id.strip_edges(), null)


func get_all_results() -> Array[ExamResult]:
	var out: Array[ExamResult] = []
	for k: Variant in _results.keys():
		out.append(_results[k])
	return out


func get_all_exams() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: Variant in _exams.keys():
		out.append((_exams[k] as Dictionary).duplicate())
	return out
