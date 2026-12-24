class_name AttendanceRecord
extends RefCounted
## Value object tracking attendance counts and percentage for a single subject.

var subject_id: String
var total_classes: int
var attended_classes: int


func _init(p_subject_id: String, p_total_classes: int = 0, p_attended_classes: int = 0) -> void:
	subject_id = p_subject_id.strip_edges()
	total_classes = maxi(0, p_total_classes)
	attended_classes = clampi(p_attended_classes, 0, total_classes)


func record_session(attended: bool) -> void:
	total_classes += 1
	if attended:
		attended_classes += 1


func get_percentage() -> float:
	if total_classes <= 0:
		return 0.0
	return (float(attended_classes) / float(total_classes)) * 100.0


func meets_threshold(min_percentage: float) -> bool:
	return get_percentage() >= min_percentage


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not DomainId.is_valid_entity_id(subject_id):
		result.add_error("ATTENDANCE_INVALID_SUBJECT", "subject_id", "Invalid subject ID '%s'." % subject_id)
	if total_classes < 0:
		result.add_error("ATTENDANCE_INVALID_TOTAL", "total_classes", "Total classes cannot be negative.")
	if attended_classes < 0 or attended_classes > total_classes:
		result.add_error("ATTENDANCE_INVALID_ATTENDED", "attended_classes", "Attended classes must be between 0 and total_classes.")
	return result
