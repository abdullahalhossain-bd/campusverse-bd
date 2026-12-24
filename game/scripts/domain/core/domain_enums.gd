class_name DomainEnums
extends RefCounted
## Shared enumerations for the CampusVerse BD Domain Layer.

enum LanguageCode {
	EN,
	BN,
}

enum NpcRole {
	STUDENT,
	TEACHER,
	STAFF,
	SHOPKEEPER,
	VISITOR,
}

enum QuestState {
	LOCKED,
	AVAILABLE,
	ACTIVE,
	COMPLETED,
	FAILED,
}

enum RelationshipTier {
	STRANGER,
	ACQUAINTANCE,
	FRIEND,
	CLOSE_FRIEND,
	MENTOR,
}

enum DayOfWeek {
	SUNDAY = 0,
	MONDAY = 1,
	TUESDAY = 2,
	WEDNESDAY = 3,
	THURSDAY = 4,
	FRIDAY = 5,
	SATURDAY = 6,
}

enum SignatureAlgorithm {
	ED25519,
}


static func language_code_to_key(lang: LanguageCode) -> String:
	match lang:
		LanguageCode.EN:
			return "en"
		LanguageCode.BN:
			return "bn"
	return "en"
