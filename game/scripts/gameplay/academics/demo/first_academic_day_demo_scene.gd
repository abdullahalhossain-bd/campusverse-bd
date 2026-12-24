class_name FirstAcademicDayDemoScene
extends Node3D
## Offline playable demo: "A Day at College — First Academic Day".
## Integrates WorldRoot, GameplaySession, NpcSpawnManager, and Task 10 Academic Simulation.

var world_root: WorldRoot = null
var session: GameplaySession = null
var npc_manager: NpcSpawnManager = null

var calendar: AcademicCalendar = null
var timetable: AcademicTimetableRuntime = AcademicTimetableRuntime.new()
var class_session: ClassSessionRuntime = ClassSessionRuntime.new(15.0, 10.0)
var attendance: AttendanceManager = AttendanceManager.new()
var exams: ExamRuntime = ExamRuntime.new()
var grading: GradingProfile = GradingProfile.create_bd_sample_profile()
var progression: AcademicProgression = AcademicProgression.new()
var hud_overlay: AcademicHudOverlay = null


func initialize(campus_id: CampusId = null) -> ValidationResult:
	cleanup()
	var cid: CampusId = campus_id if campus_id != null else CampusId.hatem_ali_college()

	world_root = WorldRoot.new()
	add_child(world_root)
	var w_res: ValidationResult = world_root.initialize(GrayboxCampusFactory.create_default_graybox(cid))
	if not w_res.is_valid():
		return w_res

	session = GameplaySession.new()
	add_child(session)
	var s_res: ValidationResult = session.initialize(world_root)
	if not s_res.is_valid():
		return s_res

	npc_manager = NpcSpawnManager.new()
	add_child(npc_manager)
	npc_manager.initialize(world_root, 4)
	npc_manager.spawn_npc(FirstAcademicDayDemoContent.build_demo_teacher_config(cid), [], false)

	calendar = AcademicCalendar.new(
		FirstAcademicDayDemoContent.SEMESTER_ID,
		LocalizedText.new("Demo Semester 1", "ডেমো সেমিস্টার ১"),
		WorldClock.new(1, 9 * 60), # Monday 09:00
		[5],
		[DomainEnums.DayOfWeek.FRIDAY]
	)

	var t_res: ValidationResult = timetable.configure(
		FirstAcademicDayDemoContent.build_demo_subjects(cid),
		FirstAcademicDayDemoContent.build_demo_slots(),
		{"slot_cs_mon": FirstAcademicDayDemoContent.TEACHER_ID}
	)
	if not t_res.is_valid():
		return t_res

	return exams.schedule_exam(
		FirstAcademicDayDemoContent.EXAM_CS_MID_ID,
		FirstAcademicDayDemoContent.SUBJ_CS_ID,
		ExamRuntime.ExamType.MIDTERM,
		1,
		13 * 60,
		60,
		FirstAcademicDayDemoContent.ROOM_101_ID,
		100.0
	)


func attend_current_class(entered_room_id: String, participation_minutes: float) -> ValidationResult:
	var slot: TimetableSlot = timetable.get_current_slot(calendar.clock)
	if slot == null:
		return ValidationResult.fail("CLASS_NONE_ACTIVE", "clock", "No class currently scheduled.")
	var sid: String = "d%d_%s" % [calendar.clock.day_index, slot.slot_id]
	var start_res: ValidationResult = class_session.start_session(slot, sid, entered_room_id, calendar.clock.minute_of_day)
	if not start_res.is_valid():
		return start_res
	class_session.advance_participation(participation_minutes)
	var done_res: ValidationResult = class_session.complete_session(attendance)
	if done_res.is_valid():
		timetable.set_slot_status(slot.slot_id, AcademicTimetableRuntime.SlotStatus.COMPLETED)
	return done_res


func complete_demo_exam(marks_obtained: float) -> ValidationResult:
	exams.start_exam(FirstAcademicDayDemoContent.EXAM_CS_MID_ID)
	var res: ValidationResult = exams.submit_marks(FirstAcademicDayDemoContent.EXAM_CS_MID_ID, marks_obtained, grading)
	if res.is_valid():
		progression.mark_course_completed(FirstAcademicDayDemoContent.SUBJ_CS_ID)
	return res


func get_current_gpa() -> float:
	return grading.compute_semester_gpa(exams.get_all_results(), timetable.get_subject_credits_map())


func cleanup() -> void:
	for child: Node in [npc_manager, session, world_root]:
		if child != null:
			if child.has_method("cleanup"):
				child.call("cleanup")
			if child.get_parent() == self:
				remove_child(child)
			child.free()
	npc_manager = null
	session = null
	world_root = null
