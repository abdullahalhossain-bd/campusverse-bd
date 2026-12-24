class_name QuestTrackerOverlay
extends Control
## Lightweight mobile-first quest offer, active objective tracker, and completion banner.
## Presentation only; emits accept/decline intents without modifying quest state directly.

signal accept_quest_requested(quest_id: String)
signal decline_quest_requested(quest_id: String)

var _locale: String = "bn"
var _offered_quest_id: String = ""
var _title_label: Label = null
var _objective_label: Label = null
var _notice_label: Label = null
var _offer_row: HBoxContainer = null
var _accept_btn: Button = null
var _decline_btn: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func set_locale(p_locale: String) -> void:
	_locale = "en" if p_locale == "en" else "bn"


func show_offer(quest: Quest, description_text: String = "") -> void:
	if quest == null or _title_label == null:
		return
	_offered_quest_id = quest.id
	_title_label.text = quest.title.get_text(_locale)
	_objective_label.text = description_text
	_offer_row.visible = true
	_notice_label.text = ""
	visible = true


func show_active_quest(quest: Quest) -> void:
	if quest == null or _title_label == null:
		return
	_offered_quest_id = ""
	_offer_row.visible = false
	_title_label.text = quest.title.get_text(_locale)
	var lines: Array[String] = []
	for obj: QuestObjective in quest.objectives:
		if obj == null:
			continue
		var mark: String = "✓" if obj.is_completed() else "•"
		lines.append("%s %s (%d/%d)" % [mark, obj.description.get_text(_locale), obj.current_count, obj.target_count])
	_objective_label.text = "\n".join(lines)
	_notice_label.text = ""
	visible = true


func show_completed(quest: Quest) -> void:
	if quest == null or _title_label == null:
		return
	_offer_row.visible = false
	_title_label.text = quest.title.get_text(_locale)
	_notice_label.text = "Quest Completed!" if _locale == "en" else "কুইস্ট সম্পন্ন হয়েছে!"
	show_active_quest_objectives_only(quest)
	visible = true


func hide_offer() -> void:
	_offered_quest_id = ""
	if _offer_row != null:
		_offer_row.visible = false


func show_active_quest_objectives_only(quest: Quest) -> void:
	if quest == null or _objective_label == null:
		return
	var lines: Array[String] = []
	for obj: QuestObjective in quest.objectives:
		if obj == null:
			continue
		var mark: String = "✓" if obj.is_completed() else "•"
		lines.append("%s %s (%d/%d)" % [mark, obj.description.get_text(_locale), obj.current_count, obj.target_count])
	_objective_label.text = "\n".join(lines)


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.name = "QuestTrackerPanel"
	panel.anchor_left = 0.03
	panel.anchor_right = 0.42
	panel.anchor_top = 0.03
	panel.anchor_bottom = 0.28
	add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	_title_label = Label.new()
	_title_label.name = "QuestTitleLabel"
	_title_label.text = ""
	col.add_child(_title_label)

	_objective_label = Label.new()
	_objective_label.name = "QuestObjectiveLabel"
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_objective_label)

	_notice_label = Label.new()
	_notice_label.name = "QuestNoticeLabel"
	col.add_child(_notice_label)

	_offer_row = HBoxContainer.new()
	_offer_row.name = "QuestOfferButtons"
	_offer_row.visible = false
	col.add_child(_offer_row)

	_accept_btn = Button.new()
	_accept_btn.text = "Accept"
	_accept_btn.custom_minimum_size = Vector2(96.0, 48.0)
	_accept_btn.pressed.connect(func() -> void:
		if not _offered_quest_id.is_empty():
			accept_quest_requested.emit(_offered_quest_id)
	)
	_offer_row.add_child(_accept_btn)

	_decline_btn = Button.new()
	_decline_btn.text = "Decline"
	_decline_btn.custom_minimum_size = Vector2(96.0, 48.0)
	_decline_btn.pressed.connect(func() -> void:
		if not _offered_quest_id.is_empty():
			decline_quest_requested.emit(_offered_quest_id)
	)
	_offer_row.add_child(_decline_btn)
