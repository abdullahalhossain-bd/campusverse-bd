class_name FirstAcademicDayDemoContent
extends RefCounted
## Fictional demonstration fixture for Task 10: "A Day at College — First Academic Day".
## NOT an official Government Syed Hatem Ali College schedule or grading policy.

const SEMESTER_ID: String = "sem_demo_2026_1"
const TEACHER_ID: String = "npc_prof_karim"
const SUBJ_CS_ID: String = "subj_intro_cs"
const SUBJ_ENG_ID: String = "subj_english_comm"
const SUBJ_BGS_ID: String = "subj_bd_studies"
const ROOM_101_ID: String = "room_101"
const ROOM_102_ID: String = "room_102"
const EXAM_CS_MID_ID: String = "exam_cs_midterm"


static func build_demo_subjects(campus_id: CampusId = null) -> Array[Subject]:
	var cid: CampusId = campus_id if campus_id != null else CampusId.hatem_ali_college()
	return [
		Subject.new(SUBJ_CS_ID, cid, "CS101", LocalizedText.new("Introduction to Computer Science", "কম্পিউটার বিজ্ঞানের পরিচিতি"), 3.0),
		Subject.new(SUBJ_ENG_ID, cid, "ENG101", LocalizedText.new("English Communication", "ইংরেজি যোগাযোগ"), 3.0),
		Subject.new(SUBJ_BGS_ID, cid, "BGS101", LocalizedText.new("Bangladesh Studies", "বাংলাদেশ স্টাডিজ"), 2.0),
	] as Array[Subject]


static func build_demo_slots() -> Array[TimetableSlot]:
	return [
		TimetableSlot.new("slot_cs_mon", SUBJ_CS_ID, DomainEnums.DayOfWeek.MONDAY, 9 * 60, 10 * 60, ROOM_101_ID),
		TimetableSlot.new("slot_eng_mon", SUBJ_ENG_ID, DomainEnums.DayOfWeek.MONDAY, 10 * 60 + 15, 11 * 60 + 15, ROOM_102_ID),
		TimetableSlot.new("slot_bgs_mon", SUBJ_BGS_ID, DomainEnums.DayOfWeek.MONDAY, 11 * 60 + 30, 12 * 60 + 30, ROOM_101_ID),
	] as Array[TimetableSlot]


static func build_demo_teacher_config(campus_id: CampusId = null) -> NpcRuntimeConfig:
	var cid: CampusId = campus_id if campus_id != null else CampusId.hatem_ali_college()
	var teacher := Npc.new(
		TEACHER_ID,
		cid,
		LocalizedText.new("Prof. Karim (Demo)", "অধ্যাপক করিম (ডেমো)"),
		DomainEnums.NpcRole.TEACHER,
		ROOM_101_ID
	)
	return NpcRuntimeConfig.new(teacher, Vector3(-6.0, 0.0, -8.0), 2.0, 0.36, 1.72, 0.0, 2.0, 3.2, true)
