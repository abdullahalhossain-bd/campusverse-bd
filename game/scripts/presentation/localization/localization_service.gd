class_name LocalizationService
extends RefCounted
## Centralized Bangla/English localization boundary with runtime language switching
## and deterministic missing-key fallback. No unapproved third-party fonts bundled.

signal language_changed(new_language: DomainEnums.LanguageCode)

var current_language: DomainEnums.LanguageCode
var _tables: Dictionary = {
	"en": {
		"app.title": "CampusVerse BD",
		"common.loading": "Loading...",
		"common.empty": "Nothing to display yet.",
		"common.error_generic": "Something went wrong. Please try again.",
		"common.retry": "Retry",
		"common.cancel": "Cancel",
		"common.confirm": "Confirm",
		"common.back": "Back",
		"menu.play": "Enter Campus",
		"menu.settings": "Settings",
		"menu.language": "বাংলা",
		"campus.unavailable": "This campus package is not available offline.",
	},
	"bn": {
		"app.title": "ক্যাম্পাসভার্স বিডি",
		"common.loading": "লোড হচ্ছে...",
		"common.empty": "এখনও কিছু দেখানোর নেই।",
		"common.error_generic": "একটি সমস্যা হয়েছে। আবার চেষ্টা করুন।",
		"common.retry": "আবার চেষ্টা করুন",
		"common.cancel": "বাতিল",
		"common.confirm": "নিশ্চিত করুন",
		"common.back": "পেছনে",
		"menu.play": "ক্যাম্পাসে প্রবেশ করুন",
		"menu.settings": "সেটিংস",
		"menu.language": "English",
		"campus.unavailable": "এই ক্যাম্পাস প্যাকেজটি অফলাইনে পাওয়া যায়নি।",
	},
}


func _init(initial_language: DomainEnums.LanguageCode = DomainEnums.LanguageCode.EN) -> void:
	current_language = initial_language


func set_language(language: DomainEnums.LanguageCode) -> void:
	if current_language == language:
		return
	current_language = language
	language_changed.emit(current_language)


func toggle_language() -> void:
	if current_language == DomainEnums.LanguageCode.EN:
		set_language(DomainEnums.LanguageCode.BN)
	else:
		set_language(DomainEnums.LanguageCode.EN)


func register_translations(language: DomainEnums.LanguageCode, entries: Dictionary) -> void:
	var lang_key: String = DomainEnums.language_code_to_key(language)
	if not _tables.has(lang_key):
		_tables[lang_key] = {}
	var table: Dictionary = _tables[lang_key] as Dictionary
	for k: Variant in entries.keys():
		table[str(k)] = str(entries[k])


func has_key(key: String) -> bool:
	var lang_key: String = DomainEnums.language_code_to_key(current_language)
	var table: Dictionary = _tables.get(lang_key, {}) as Dictionary
	return table.has(key)


func translate(key: String) -> String:
	var lang_key: String = DomainEnums.language_code_to_key(current_language)
	var table: Dictionary = _tables.get(lang_key, {}) as Dictionary
	if table.has(key):
		return str(table[key])
	# Fallback to English if missing in Bangla
	var en_table: Dictionary = _tables.get("en", {}) as Dictionary
	if en_table.has(key):
		return str(en_table[key])
	# Deterministic sentinel so missing translation keys are immediately visible in QA
	return "[%s]" % key


func resolve_localized_text(text: LocalizedText) -> String:
	if text == null:
		return ""
	return text.resolve(current_language)
