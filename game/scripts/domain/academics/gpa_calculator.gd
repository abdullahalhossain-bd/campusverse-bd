class_name GpaCalculator
extends RefCounted
## Pure domain service computing credit-weighted academic GPA (strictly separate from RPG XP).


static func compute_weighted_gpa(results: Array[ExamResult], subject_credits: Dictionary) -> float:
	var weighted_sum: float = 0.0
	var total_credits: float = 0.0
	for res: ExamResult in results:
		if res == null:
			continue
		if not subject_credits.has(res.subject_id):
			continue
		var credits: float = float(subject_credits[res.subject_id])
		if credits <= 0.0:
			continue
		weighted_sum += res.grade_points * credits
		total_credits += credits
	if total_credits <= 0.0:
		return 0.0
	return weighted_sum / total_credits


static func grade_points_for_percentage_bd_hsc(percentage: float) -> float:
	## Reference Bangladesh HSC 5.0 scale mapping; campus packages may supply custom grading later.
	if percentage >= 80.0:
		return 5.0
	if percentage >= 70.0:
		return 4.0
	if percentage >= 60.0:
		return 3.5
	if percentage >= 50.0:
		return 3.0
	if percentage >= 40.0:
		return 2.0
	if percentage >= 33.0:
		return 1.0
	return 0.0
