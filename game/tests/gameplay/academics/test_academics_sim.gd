class_name TestAcademicsSim
extends RefCounted
## Zero-dependency deterministic tests for Task 10 College Academic Life Simulation.


static func run_all(t: DomainTestAssert) -> void:
	_test_calendar_and_holidays(t)
	_test_timetable_overlaps_and_selection(t)
	_test_class_session_and_attendance(t)
	_test_exams_grading_and_gpa(t)
	_test_first_academic_day_demo_flow(t)


static func _test_calendar_and_holidays(t: DomainTestAssert) -> void:
	var cal := AcademicCalendar.new("sem_2026_1", LocalizedText.new("Spring", "বসন্ত"), WorldClock.new(1, 9 * 60), [3], [DomainEnums.DayOfWeek.FRIDAY])
	t.assert_true(cal.validate().is_valid(), "Valid AcademicCalendar passes validation")
	t.assert_true(cal.is_class_day(1), "Monday is a class day")
	t.assert_false(cal.is_class_day(3), "Holiday day index blocked")
	t.assert_false(cal.is_class_day(5), "Friday weekday blocked")
	t.assert_true(cal.advance_minutes(15 * 60 + 30).is_valid(), "Day rollover succeeds")
	t.assert_eq(cal.clock.day_index, 2, "Day index rolled over to 2")


static func _test_timetable_overlaps_and_selection(t: DomainTestAssert) -> void:
	var subjects: Array[Subject] = FirstAcademicDayDemoContent.build_demo_subjects()
	var rt := AcademicTimetableRuntime.new()
	var overlap_slots: Array[TimetableSlot] = [
		TimetableSlot.new("s1", FirstAcademicDayDemoContent.SUBJ_CS_ID, DomainEnums.DayOfWeek.MONDAY, 9 * 60, 10 * 60, "room_101"),
		TimetableSlot.new("s2", FirstAcademicDayDemoContent.SUBJ_ENG_ID, DomainEnums.DayOfWeek.MONDAY, 9 * 60 + 30, 10 * 60 + 30, "room_102"),
	]
	t.assert_true(rt.configure(subjects, overlap_slots).has_code("TIMETABLE_OVERLAP"), "Overlapping timetable slots rejected")

	t.assert_true(rt.configure(subjects, FirstAcademicDayDemoContent.build_demo_slots()).is_valid(), "Valid non-overlapping timetable accepted")
	var current: TimetableSlot = rt.get_current_slot(WorldClock.new(1, 9 * 60 + 15))
	t.assert_true(current != null and current.slot_id == "slot_cs_mon", "Current class resolved for injected clock")
	t.assert_true(rt.cancel_slot("slot_cs_mon"), "Slot cancelled cleanly")
	t.assert_true(rt.get_current_slot(WorldClock.new(1, 9 * 60 + 15)) == null, "Cancelled slot no longer active")


static func _test_class_session_and_attendance(t: DomainTestAssert) -> void:
	var slot := TimetableSlot.new("slot_cs", FirstAcademicDayDemoContent.SUBJ_CS_ID, DomainEnums.DayOfWeek.MONDAY, 9 * 60, 10 * 60, "room_101")
	var sess := ClassSessionRuntime.new(15.0, 10.0)
	var att := AttendanceManager.new()

	t.assert_true(sess.start_session(slot, "sess_wrong", "room_999", 9 * 60).has_code("CLASS_WRONG_ROOM"), "Wrong classroom rejected")
	t.assert_true(sess.start_session(slot, "sess_1", "room_101", 9 * 60).is_valid(), "Valid session started")
	sess.advance_participation(20.0)
	t.assert_true(sess.complete_session(att).is_valid(), "Session completed and Present recorded")
	t.assert_true(sess.start_session(slot, "sess_1", "room_101", 9 * 60).has_code("CLASS_ALREADY_COMPLETED"), "Duplicate session rejected")
	t.assert_true(att.record_session_attendance("sess_1", FirstAcademicDayDemoContent.SUBJ_CS_ID, AttendanceManager.Status.PRESENT).has_code("ATTENDANCE_DUPLICATE_SESSION"), "Duplicate attendance rejected")

	# Late attendance
	var sess_late := ClassSessionRuntime.new(15.0, 10.0)
	sess_late.start_session(slot, "sess_2", "room_101", 9 * 60 + 15)
	sess_late.advance_participation(20.0)
	sess_late.complete_session(att)
	var counts: Dictionary = att.get_subject_status_counts(FirstAcademicDayDemoContent.SUBJ_CS_ID)
	t.assert_eq(int(counts[AttendanceManager.Status.PRESENT]), 1, "1 Present recorded")
	t.assert_eq(int(counts[AttendanceManager.Status.LATE]), 1, "1 Late recorded")

	# Early departure records Absent
	var sess_early := ClassSessionRuntime.new(15.0, 10.0)
	sess_early.start_session(slot, "sess_3", "room_101", 9 * 60)
	sess_early.advance_participation(5.0)
	sess_early.leave_early(att)
	t.assert_eq(sess_early.state, ClassSessionRuntime.State.LEFT_EARLY, "Early departure state set")
	var rec: AttendanceRecord = att.get_subject_record(FirstAcademicDayDemoContent.SUBJ_CS_ID)
	t.assert_eq(rec.total_classes, 3, "3 total sessions tracked")
	t.assert_eq(rec.attended_classes, 2, "Present + Late counted as attended")


static func _test_exams_grading_and_gpa(t: DomainTestAssert) -> void:
	var grading: GradingProfile = GradingProfile.create_bd_sample_profile()
	t.assert_true(grading.validate().is_valid(), "Sample BD grading profile valid")
	t.assert_eq(grading.get_letter_for_percentage(85.0), "A+", "85% maps to A+")
	t.assert_eq(grading.get_letter_for_percentage(25.0), "F", "25% maps to F")

	var exams := ExamRuntime.new()
	t.assert_true(exams.schedule_exam("ex_1", FirstAcademicDayDemoContent.SUBJ_CS_ID, ExamRuntime.ExamType.MIDTERM, 1, 600, 60, "room_101", 100.0).is_valid(), "Exam scheduled")
	t.assert_true(exams.submit_marks("ex_1", 120.0, grading).has_code("EXAM_INVALID_MARKS"), "Marks above max rejected")
	t.assert_true(exams.submit_marks("ex_1", 82.0, grading).is_valid(), "Valid exam marks recorded")
	t.assert_true(exams.submit_marks("ex_1", 82.0, grading).has_code("EXAM_DUPLICATE_RESULT"), "Duplicate exam result rejected")

	var gpa: float = grading.compute_semester_gpa(exams.get_all_results(), {FirstAcademicDayDemoContent.SUBJ_CS_ID: 3.0})
	t.assert_true(absf(gpa - 5.0) < 0.01, "GPA computed accurately as 5.0")


static func _test_first_academic_day_demo_flow(t: DomainTestAssert) -> void:
	var demo := FirstAcademicDayDemoScene.new()
	t.assert_true(demo.initialize().is_valid(), "First Academic Day demo initializes cleanly")
	t.assert_true(demo.attend_current_class(FirstAcademicDayDemoContent.ROOM_101_ID, 20.0).is_valid(), "Player attends first CS class")
	t.assert_eq(demo.attendance.get_semester_summary()["attended_classes"], 1, "Attendance recorded in demo summary")
	t.assert_true(demo.complete_demo_exam(76.0).is_valid(), "Player completes demo exam")
	t.assert_true(demo.progression.is_course_completed(FirstAcademicDayDemoContent.SUBJ_CS_ID), "CS course marked completed")
	t.assert_true(absf(demo.get_current_gpa() - 4.0) < 0.01, "76% demo score yields 4.0 GPA")
	demo.cleanup()
	demo.free()
