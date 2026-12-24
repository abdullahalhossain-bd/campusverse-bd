class_name FirstDayDemoContent
extends RefCounted
## Generic sample fixture for the mandatory Task 09 playable demo: "First Day at College".
## Kept separate from production campus content; contains zero real Hatem Ali coordinates.

const NPC_RAHIM_ID: String = "npc_rahim"
const QUEST_LIBRARY_ID: String = "quest_find_library"
const OBJ_LIBRARY_ID: String = "obj_reach_library"
const NODE_INTRO_ID: String = "dlg_rahim_intro"
const NODE_WELCOME_ID: String = "dlg_rahim_welcome"
const NODE_RETURNING_ID: String = "dlg_rahim_returning"
const OPT_FIRST_DAY_ID: String = "opt_first_day"
const OPT_ALREADY_STUDY_ID: String = "opt_already_study"
const TARGET_LIBRARY_ID: String = "zone_library_entrance"
const DEFAULT_LIBRARY_POSITION := Vector3(0.0, 0.0, -18.0)


static func build_rahim_npc_config(
	campus_id: CampusId = null,
	spawn_pos: Vector3 = Vector3(2.0, 0.0, -2.0)
) -> NpcRuntimeConfig:
	var cid: CampusId = campus_id if campus_id != null else CampusId.hatem_ali_college()
	var npc := Npc.new(
		NPC_RAHIM_ID,
		cid,
		LocalizedText.new("Rahim (Senior Student)", "রহিম (সিনিয়র ছাত্র)"),
		DomainEnums.NpcRole.STUDENT,
		"courtyard"
	)
	return NpcRuntimeConfig.new(npc, spawn_pos, 2.2, 0.36, 1.72, 0.0, 2.0, 3.2, true)


static func build_library_quest(campus_id: CampusId = null) -> Quest:
	var cid: CampusId = campus_id if campus_id != null else CampusId.hatem_ali_college()
	var obj := QuestObjective.new(
		OBJ_LIBRARY_ID,
		LocalizedText.new("Reach the library entrance.", "লাইব্রেরির প্রবেশদ্বারে পৌঁছান।"),
		1,
		0
	)
	return Quest.new(
		QUEST_LIBRARY_ID,
		cid,
		LocalizedText.new("Find the Library", "লাইব্রেরি খুঁজে বের করুন"),
		DomainEnums.QuestState.AVAILABLE,
		[] as Array[String],
		[obj] as Array[QuestObjective],
		50
	)


static func build_demo_dialogue_nodes() -> Dictionary:
	var opt_new := DialogueOption.new(
		OPT_FIRST_DAY_ID,
		LocalizedText.new("Yes, today is my first day.", "হ্যাঁ, আজই প্রথম এসেছি।"),
		NODE_WELCOME_ID
	)
	var opt_old := DialogueOption.new(
		OPT_ALREADY_STUDY_ID,
		LocalizedText.new("No, I already study here.", "না, আমি আগে থেকেই এখানে পড়ি।"),
		NODE_RETURNING_ID
	)
	var intro := DialogueNode.new(
		NODE_INTRO_ID,
		NPC_RAHIM_ID,
		LocalizedText.new(
			"Assalamu Alaikum! Are you newly admitted?",
			"আসসালামু আলাইকুম! তুমি কি নতুন ভর্তি হয়েছ?"
		),
		[opt_new, opt_old] as Array[DialogueOption]
	)
	var welcome := DialogueNode.new(
		NODE_WELCOME_ID,
		NPC_RAHIM_ID,
		LocalizedText.new(
			"Welcome! If you like, I can show you the college library.",
			"স্বাগতম! চাইলে আমি তোমাকে কলেজের লাইব্রেরি চিনিয়ে দিতে পারি।"
		),
		[] as Array[DialogueOption]
	)
	var returning := DialogueNode.new(
		NODE_RETURNING_ID,
		NPC_RAHIM_ID,
		LocalizedText.new(
			"Great to see you again! Have a nice day on campus.",
			"আবার দেখা হয়ে ভালো লাগলো! ক্যাম্পাসে তোমার দিনটি সুন্দর হোক।"
		),
		[] as Array[DialogueOption]
	)
	return {
		NODE_INTRO_ID: intro,
		NODE_WELCOME_ID: welcome,
		NODE_RETURNING_ID: returning,
	}


static func build_demo_node_actions() -> Dictionary:
	return {
		NODE_WELCOME_ID: DialogueAction.new(DialogueAction.Kind.OFFER_QUEST, QUEST_LIBRARY_ID),
	}


static func get_quest_description() -> LocalizedText:
	return LocalizedText.new(
		"Visit the library to complete your first campus task.",
		"আপনার প্রথম ক্যাম্পাস কাজ সম্পন্ন করতে লাইব্রেরিতে যান।"
	)
