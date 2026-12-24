class_name InventoryProgressionOverlay
extends Control
## Polished mobile-first Inventory & Progression overlay inspired by CampusVerse BD visual references.
## Sleek translucent dark slate panels, warm gold/amber accents, clear Bangla/English localization.

signal use_requested(item_id: String)
signal drop_requested(item_id: String)
signal split_requested(slot_index: int)
signal close_requested()

var _locale: String = "bn"
var _selected_slot: int = -1
var _selected_item_id: String = ""

var _panel: PanelContainer = null
var _level_label: Label = null
var _xp_bar: ProgressBar = null
var _feedback_label: Label = null
var _grid: GridContainer = null
var _detail_name: Label = null
var _detail_desc: Label = null
var _use_btn: Button = null
var _split_btn: Button = null
var _drop_btn: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	visible = false


func set_locale(p_locale: String) -> void:
	_locale = "en" if p_locale == "en" else "bn"


func _preferred_lang() -> DomainEnums.LanguageCode:
	return DomainEnums.LanguageCode.EN if _locale == "en" else DomainEnums.LanguageCode.BN


func show_inventory(
	slotted: SlottedInventory,
	catalog: ItemCatalog,
	total_xp: int
) -> void:
	if _panel == null or slotted == null:
		return
	var lvl: int = PlayerProgression.compute_level(total_xp)
	var ratio: float = PlayerProgression.compute_progress_ratio(total_xp)
	_level_label.text = ("Lv. %d  •  %d XP" % [lvl, total_xp]) if _locale == "en" else ("লেভেল %d  •  %d XP" % [lvl, total_xp])
	_xp_bar.value = ratio * 100.0

	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.free()

	var lang: DomainEnums.LanguageCode = _preferred_lang()
	var has_any: bool = false
	for i: int in range(slotted.max_slots):
		var slot: Dictionary = slotted.get_slot(i)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(92.0, 68.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.11, 0.14, 0.19, 0.88)
		sb.border_width_left = 2
		sb.border_width_right = 2
		sb.border_width_top = 2
		sb.border_width_bottom = 2
		sb.border_color = Color(0.95, 0.78, 0.22, 0.95) if i == _selected_slot else Color(0.28, 0.34, 0.42, 0.7)
		sb.corner_radius_top_left = 8
		sb.corner_radius_top_right = 8
		sb.corner_radius_bottom_left = 8
		sb.corner_radius_bottom_right = 8
		btn.add_theme_stylebox_override("normal", sb)

		if slot.is_empty():
			btn.text = ""
			btn.disabled = true
		else:
			has_any = true
			var iid: String = str(slot["item_id"])
			var qty: int = int(slot["quantity"])
			var def: ItemDefinition = catalog.get_item(iid) if catalog != null else null
			var title: String = def.display_name.resolve(lang) if def != null else iid
			btn.text = "%s\nx%d" % [title.left(12), qty]
			var idx: int = i
			btn.pressed.connect(func() -> void:
				_select_slot(idx, iid, def)
			)
		_grid.add_child(btn)

	if not has_any:
		_detail_name.text = "Inventory is empty" if _locale == "en" else "ব্যাগ এখন খালি"
		_detail_desc.text = "Explore campus to find books, tea, and quest items." if _locale == "en" else "ক্যাম্পাস ঘুরে বই, চা এবং কুইস্ট আইটেম সংগ্রহ করো।"
		_use_btn.disabled = true
		_split_btn.disabled = true
		_drop_btn.disabled = true

	visible = true


func show_feedback(message: String, is_error: bool = false) -> void:
	if _feedback_label == null:
		return
	_feedback_label.text = message
	_feedback_label.modulate = Color(1.0, 0.45, 0.42, 1.0) if is_error else Color(0.95, 0.80, 0.28, 1.0)


func hide_inventory() -> void:
	visible = false


func _select_slot(slot_idx: int, item_id: String, def: ItemDefinition) -> void:
	_selected_slot = slot_idx
	_selected_item_id = item_id
	var lang: DomainEnums.LanguageCode = _preferred_lang()
	if def != null:
		_detail_name.text = def.display_name.resolve(lang)
		_detail_desc.text = def.description.resolve(lang)
		_use_btn.disabled = not def.usable
		_drop_btn.disabled = not def.droppable
	else:
		_detail_name.text = item_id
		_detail_desc.text = ""
		_use_btn.disabled = true
		_drop_btn.disabled = true
	_split_btn.disabled = false


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "InventoryPanel"
	_panel.anchor_left = 0.12
	_panel.anchor_right = 0.88
	_panel.anchor_top = 0.10
	_panel.anchor_bottom = 0.88

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.10, 0.14, 0.90) # Warm dark slate translucent glass
	bg.border_width_left = 2
	bg.border_width_right = 2
	bg.border_width_top = 2
	bg.border_width_bottom = 2
	bg.border_color = Color(0.95, 0.78, 0.22, 0.65) # Gold accent border
	bg.corner_radius_top_left = 14
	bg.corner_radius_top_right = 14
	bg.corner_radius_bottom_left = 14
	bg.corner_radius_bottom_right = 14
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_panel.add_child(margin)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 10)
	margin.add_child(root_col)

	var header := HBoxContainer.new()
	root_col.add_child(header)

	_level_label = Label.new()
	_level_label.text = "Lv. 1  •  0 XP"
	_level_label.modulate = Color(0.95, 0.80, 0.28, 1.0)
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_level_label)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(44.0, 40.0)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_btn)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0.0, 12.0)
	_xp_bar.show_percentage = false
	root_col.add_child(_xp_bar)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(body)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_grid)

	var details := VBoxContainer.new()
	details.custom_minimum_size = Vector2(210.0, 0.0)
	details.add_theme_constant_override("separation", 8)
	body.add_child(details)

	_detail_name = Label.new()
	_detail_name.modulate = Color(0.98, 0.96, 0.90, 1.0)
	details.add_child(_detail_name)

	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(_detail_desc)

	_use_btn = Button.new()
	_use_btn.text = "Use"
	_use_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_use_btn.pressed.connect(func() -> void:
		if not _selected_item_id.is_empty():
			use_requested.emit(_selected_item_id)
	)
	details.add_child(_use_btn)

	_split_btn = Button.new()
	_split_btn.text = "Split"
	_split_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_split_btn.pressed.connect(func() -> void:
		if _selected_slot >= 0:
			split_requested.emit(_selected_slot)
	)
	details.add_child(_split_btn)

	_drop_btn = Button.new()
	_drop_btn.text = "Drop"
	_drop_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_drop_btn.pressed.connect(func() -> void:
		if not _selected_item_id.is_empty():
			drop_requested.emit(_selected_item_id)
	)
	details.add_child(_drop_btn)

	_feedback_label = Label.new()
	_feedback_label.text = ""
	root_col.add_child(_feedback_label)
