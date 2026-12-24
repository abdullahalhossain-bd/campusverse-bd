class_name GradingProfile
extends RefCounted
## Configurable grade boundary profile evaluating ExamResult and weighted GPA.
## Reuses Domain ExamResult and GpaCalculator. Sample profile is DEMO data, not official policy.

var profile_id: String
var boundaries: Array[Dictionary] = [] # sorted descending by min_pct: { min_pct, letter, points }


func _init(p_profile_id: String = "demo_bd_5_0", p_boundaries: Array[Dictionary] = []) -> void:
	profile_id = p_profile_id.strip_edges()
	boundaries = p_boundaries.duplicate()
	boundaries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["min_pct"]) > float(b["min_pct"]))


static func create_bd_sample_profile() -> GradingProfile:
	## Fictional sample profile resembling a Bangladesh 5.0 college scale (demo data only).
	var rules: Array[Dictionary] = [
		{"min_pct": 80.0, "letter": "A+", "points": 5.0},
		{"min_pct": 70.0, "letter": "A", "points": 4.0},
		{"min_pct": 60.0, "letter": "A-", "points": 3.5},
		{"min_pct": 50.0, "letter": "B", "points": 3.0},
		{"min_pct": 40.0, "letter": "C", "points": 2.0},
		{"min_pct": 33.0, "letter": "D", "points": 1.0},
		{"min_pct": 0.0, "letter": "F", "points": 0.0},
	]
	return GradingProfile.new("demo_bd_hsc_sample", rules)


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if boundaries.is_empty():
		result.add_error("GRADING_EMPTY", "boundaries", "Grading profile requires at least one boundary.")
		return result
	for b: Dictionary in boundaries:
		if not b.has("min_pct") or not b.has("letter") or not b.has("points"):
			result.add_error("GRADING_MALFORMED_RULE", "boundaries", "Each boundary requires min_pct, letter, and points.")
			return result
		var pts: float = float(b["points"])
		if pts < 0.0 or pts > ExamResult.MAX_GRADE_POINTS:
			result.add_error("GRADING_INVALID_POINTS", "points", "Grade points must be in [0.0, %.1f]." % ExamResult.MAX_GRADE_POINTS)
	return result


func get_letter_for_percentage(percentage: float) -> String:
	for b: Dictionary in boundaries:
		if percentage >= float(b["min_pct"]):
			return str(b["letter"])
	return "F"


func get_points_for_percentage(percentage: float) -> float:
	for b: Dictionary in boundaries:
		if percentage >= float(b["min_pct"]):
			return float(b["points"])
	return 0.0


func evaluate_exam_result(
	exam_id: String,
	subject_id: String,
	marks_obtained: float,
	max_marks: float
) -> ExamResult:
	var pct: float = (marks_obtained / max_marks) * 100.0 if max_marks > 0.0 else 0.0
	var pts: float = get_points_for_percentage(pct)
	return ExamResult.new(exam_id, subject_id, marks_obtained, max_marks, pts)


func compute_semester_gpa(results: Array[ExamResult], subject_credits: Dictionary) -> float:
	return snappedf(GpaCalculator.compute_weighted_gpa(results, subject_credits), 0.01)
