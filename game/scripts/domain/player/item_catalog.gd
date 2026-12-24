class_name ItemCatalog
extends RefCounted
## Validated registry of ItemDefinition objects indexed by stable item_id.

var _defs: Dictionary = {} # item_id -> ItemDefinition


func register_item(def: ItemDefinition) -> ValidationResult:
	if def == null:
		return ValidationResult.fail("ITEM_CATALOG_NULL", "def", "ItemDefinition cannot be null.")
	var check: ValidationResult = def.validate()
	if not check.is_valid():
		return check
	if _defs.has(def.item_id):
		return ValidationResult.fail("ITEM_CATALOG_DUPLICATE", "item_id", "Duplicate item ID '%s'." % def.item_id)
	_defs[def.item_id] = def
	return ValidationResult.ok()


func get_item(item_id: String) -> ItemDefinition:
	return _defs.get(item_id.strip_edges(), null)


func has_item(item_id: String) -> bool:
	return _defs.has(item_id.strip_edges())


func list_items() -> Array[ItemDefinition]:
	var out: Array[ItemDefinition] = []
	for k: Variant in _defs.keys():
		out.append(_defs[k])
	return out


func count() -> int:
	return _defs.size()


static func create_default_college_catalog() -> ItemCatalog:
	var cat := ItemCatalog.new()
	cat.register_item(ItemDefinition.new(
		"book_intro_cs",
		LocalizedText.new("Intro to Computer Science", "কম্পিউটার বিজ্ঞানের পরিচিতি"),
		LocalizedText.new("First-year textbook covering computing fundamentals.", "প্রথম বর্ষের কম্পিউটার বিজ্ঞান পাঠ্যবই।"),
		ItemDefinition.Category.ACADEMIC_BOOK,
		false, 1, false, true, ItemDefinition.EffectKind.QUEST_TRIGGER, 25, "evt_read_cs_book"
	))
	cat.register_item(ItemDefinition.new(
		"notebook_college",
		LocalizedText.new("College Notebook", "কলেজ নোটখাতা"),
		LocalizedText.new("Lined notebook for lecture notes.", "ক্লাসের নোট লেখার খাতা।"),
		ItemDefinition.Category.STATIONERY,
		true, 5, true, false, ItemDefinition.EffectKind.NONE, 0
	))
	cat.register_item(ItemDefinition.new(
		"cha_cup",
		LocalizedText.new("Campus Tea", "ক্যাম্পাসের চা"),
		LocalizedText.new("Warm cup of milk tea from the canteen.", "ক্যান্টিনের গরম দুধ চা।"),
		ItemDefinition.Category.FOOD_DRINK,
		true, 10, true, true, ItemDefinition.EffectKind.RESTORE_ENERGY, 15
	))
	cat.register_item(ItemDefinition.new(
		"id_card_student",
		LocalizedText.new("Student ID Card", "শিক্ষার্থী পরিচয়পত্র"),
		LocalizedText.new("Your campus identification card.", "তোমার কলেজ পরিচয়পত্র।"),
		ItemDefinition.Category.QUEST_ITEM,
		false, 1, false, false, ItemDefinition.EffectKind.SPECIAL, 0
	))
	cat.register_item(ItemDefinition.new(
		"badge_freshman",
		LocalizedText.new("Freshman Badge", "নবীনবরণ ব্যাজ"),
		LocalizedText.new("Commemorative first-day badge.", "প্রথম দিনের স্মারক ব্যাজ।"),
		ItemDefinition.Category.COLLECTIBLE,
		false, 1, false, false, ItemDefinition.EffectKind.NONE, 0
	))
	return cat
