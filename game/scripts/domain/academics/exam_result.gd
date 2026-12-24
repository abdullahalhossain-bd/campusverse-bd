class_name ExamResult
extends RefCounted
## Value object representing a scored exam attempt for a subject.

const MAX_GRADE_POINTS: float = 5.0

var exam_id: String
var subject_id: String
var marks_obtained: float
var max_marks: float
var grade_points: float


func _init(
	p_exam_id: String,
	p_subject_id: String,
	p_marks_obtained: float,
	p_max_marks: float,
	p_grade_points: float
) -> void:
	exam_id = p_exam_id.strip_edges()
	subject_id = p_subject_id.strip_edges()
	marks_obtained = p_marks_obtained
	max_marks = p_max_marks
	grade_points = p_grade_points


func get_percentage() -> float:
	if max_marks <= 0.0:
		return 0.0
	return (marks_obtained / max_marks) * 100.0


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(exam_id):
		result.add_error("EXAM_INVALID_ID", "exam_id", "Invalid exam ID '%s'." % exam_id)
	if not DomainId.is_valid_entity_id(subject_id):
		result.add_error("EXAM_INVALID_SUBJECT", "subject_id", "Invalid subject ID '%s'." % subject_id)
	if max_marks <= 0.0:
		result.add_error("EXAM_INVALID_MAX_MARKS", "max_marks", "Max marks must be positive.")
	if marks_obtained < 0.0 or marks_obtained > max_marks:
		result.add_error("EXAM_INVALID_MARKS", "marks_obtained", "Marks obtained must be between 0 and max_marks.")
	if grade_points < 0.0 or grade_points > MAX_GRADE_POINTS:
		result.add_error("EXAM_INVALID_GRADE_POINTS", "grade_points", "Grade points must be between 0.0 and %.1f." % MAX_GRADE_POINTS)
	return result
