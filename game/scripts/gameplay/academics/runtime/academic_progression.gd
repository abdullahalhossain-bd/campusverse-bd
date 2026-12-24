class_name AcademicProgression
extends RefCounted
## Minimal academic progression tracking course/semester completion and past GPA summaries.
## Does not implement player skill trees or inventory.

var completed_courses: Dictionary = {} # subject_id -> true
var completed_semesters: Dictionary = {} # semester_id -> float (GPA)


func mark_course_completed(subject_id: String) -> void:
	var sid: String = subject_id.strip_edges()
	if DomainId.is_valid_entity_id(sid):
		completed_courses[sid] = true


func is_course_completed(subject_id: String) -> bool:
	return completed_courses.has(subject_id.strip_edges())


func complete_semester(semester_id: String, gpa: float) -> ValidationResult:
	var sid: String = semester_id.strip_edges()
	if not DomainId.is_valid_entity_id(sid):
		return ValidationResult.fail("ACADEMIC_INVALID_SEMESTER", "semester_id", "Invalid semester ID '%s'." % sid)
	if not is_finite(gpa) or gpa < 0.0 or gpa > ExamResult.MAX_GRADE_POINTS:
		return ValidationResult.fail("ACADEMIC_INVALID_GPA", "gpa", "GPA must be in [0.0, %.1f]." % ExamResult.MAX_GRADE_POINTS)
	completed_semesters[sid] = snappedf(gpa, 0.01)
	return ValidationResult.ok()


func get_semester_gpa(semester_id: String) -> float:
	return float(completed_semesters.get(semester_id.strip_edges(), 0.0))


func get_summary() -> Dictionary:
	return {
		"completed_course_count": completed_courses.size(),
		"completed_semester_count": completed_semesters.size(),
		"semesters": completed_semesters.duplicate(),
	}
