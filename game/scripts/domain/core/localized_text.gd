class_name LocalizedText
extends RefCounted
## Bilingual English/Bangla text value object for data-driven campus content.

const MAX_DISPLAY_NAME_LENGTH: int = 120

var en: String
var bn: String


func _init(p_en: String = "", p_bn: String = "") -> void:
	en = p_en.strip_edges()
	bn = p_bn.strip_edges()


func has_any() -> bool:
	return not en.is_empty() or not bn.is_empty()


func resolve(preferred: DomainEnums.LanguageCode = DomainEnums.LanguageCode.EN) -> String:
	if preferred == DomainEnums.LanguageCode.BN:
		return bn if not bn.is_empty() else en
	return en if not en.is_empty() else bn


func validate(max_length: int = MAX_DISPLAY_NAME_LENGTH) -> ValidationResult:
	var result := ValidationResult.new()
	if not has_any():
		result.add_error("LOCALIZED_TEXT_EMPTY", "", "At least one of 'en' or 'bn' must be provided.")
		return result
	if en.length() > max_length:
		result.add_error("LOCALIZED_TEXT_TOO_LONG", "en", "English text exceeds max length of %d." % max_length)
	if bn.length() > max_length:
		result.add_error("LOCALIZED_TEXT_TOO_LONG", "bn", "Bangla text exceeds max length of %d." % max_length)
	return result
