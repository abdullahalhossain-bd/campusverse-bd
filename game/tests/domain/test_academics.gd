class_name TestAcademics
extends RefCounted
## Focused unit tests for Subject, Timetable, Attendance, ExamResult, and GpaCalculator.


static func run_all(t: DomainTestAssert) -> void:
	_test_subject_and_timetable(t)
	_test_attendance(t)
	_test_exam_and_gpa(t)


static func _test_subject_and_timetable(t: DomainTestAssert) -> void:
	var subject := Subject.new("subj_ict", CampusId.hatem_ali_college(), "ICT-101", LocalizedText.new("ICT", "তথ্য ও যোগাযোগ প্রযুক্তি"), 3.0)
	t.assert_true(subject.validate().is_valid(), "Valid subject passes")

	var s1 := TimetableSlot.new("slot_1", "subj_ict", DomainEnums.DayOfWeek.SUNDAY, 540, 600, "room_101")
	var s2 := TimetableSlot.new("slot_2", "subj_ict", DomainEnums.DayOfWeek.SUNDAY, 580, 640, "room_102")
	var tt := Timetable.new(CampusId.hatem_ali_college(), [s1, s2] as Array[TimetableSlot])
	t.assert_true(tt.validate().has_code("TIMETABLE_OVERLAP"), "Overlapping timetable slots rejected")

	var s3 := TimetableSlot.new("slot_3", "subj_ict", DomainEnums.DayOfWeek.SUNDAY, 600, 660, "room_101")
	var tt_ok := Timetable.new(CampusId.hatem_ali_college(), [s1, s3] as Array[TimetableSlot])
	t.assert_true(tt_ok.validate().is_valid(), "Adjacent non-overlapping slots accepted")
	t.assert_not_null(tt_ok.get_slot_at(DomainEnums.DayOfWeek.SUNDAY, 600), "Boundary minute resolves to next slot")


static func _test_attendance(t: DomainTestAssert) -> void:
	var rec := AttendanceRecord.new("subj_ict", 10, 7)
	t.assert_approx(rec.get_percentage(), 70.0, 0.01, "Attendance percentage is 70%")
	t.assert_false(rec.meets_threshold(75.0), "70% below 75% threshold")
	rec.record_session(true)
	rec.record_session(true)
	t.assert_approx(rec.get_percentage(), 75.0, 0.01, "9/12 attendance is 75%")
	t.assert_true(rec.meets_threshold(75.0), "75% meets 75% threshold")


static func _test_exam_and_gpa(t: DomainTestAssert) -> void:
	var e1 := ExamResult.new("exam_ict_mid", "subj_ict", 84.0, 100.0, GpaCalculator.grade_points_for_percentage_bd_hsc(84.0))
	var e2 := ExamResult.new("exam_eng_mid", "subj_eng", 72.0, 100.0, GpaCalculator.grade_points_for_percentage_bd_hsc(72.0))
	t.assert_true(e1.validate().is_valid(), "Valid exam result passes")
	t.assert_approx(e1.grade_points, 5.0, 0.001, "84% maps to 5.0 on BD HSC scale")
	t.assert_approx(e2.grade_points, 4.0, 0.001, "72% maps to 4.0 on BD HSC scale")

	var credits: Dictionary = {"subj_ict": 3.0, "subj_eng": 1.0}
	var gpa: float = GpaCalculator.compute_weighted_gpa([e1, e2] as Array[ExamResult], credits)
	t.assert_approx(gpa, 4.75, 0.001, "Weighted GPA is (5*3 + 4*1)/4 = 4.75")
