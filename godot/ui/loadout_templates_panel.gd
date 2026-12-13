## 卡组模板只保存名称和卡牌顺序。应用后仍在备战页检查开战条件。
extends AcceptDialog

signal applied(cards: Array)

var game
var cards: Array = []
var _rows: Array[Dictionary] = []


func _ready() -> void:
	Ui.style_dialog(self)
	title = "卡组模板"
	min_size = Vector2i(1000, 780)
	max_size = min_size
	get_ok_button().text = "关闭"
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.offset_left = 24
	margin.offset_top = 20
	margin.offset_right = -24
	margin.offset_bottom = -60
	add_child(margin)
	var box := Ui.vbox(12)
	margin.add_child(box)
	var note := Ui.explanation("保存会记下备战页当前的卡牌和顺序。应用模板后，你可以先调整卡组，再开战。", 17, Ui.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var list := Ui.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for index in game.LOADOUT_TEMPLATE_COUNT:
		var panel := Ui.panel(0.92)
		list.add_child(panel)
		var row := Ui.hbox(10)
		panel.add_child(row)
		var details := Ui.vbox(6)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		var title_edit := LineEdit.new()
		title_edit.name = "TemplateName_%d" % index
		title_edit.placeholder_text = "卡组 %d" % (index + 1)
		title_edit.max_length = game.LOADOUT_TEMPLATE_NAME_LIMIT
		title_edit.add_theme_font_size_override("font_size", Ui.font_size(17))
		details.add_child(title_edit)
		var summary := Ui.label("", 15, Ui.TEXT_DIM)
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(summary)
		var rename_button := Ui.button("改名", 15, 72, 40)
		row.add_child(rename_button)
		rename_button.pressed.connect(_rename.bind(index))
		var save_button := Ui.button("保存当前卡组", 15, 145, 40)
		save_button.disabled = cards.is_empty()
		row.add_child(save_button)
		save_button.pressed.connect(_ask_save.bind(index))
		var use_button := Ui.button("应用", 16, 86, 40, true)
		row.add_child(use_button)
		use_button.pressed.connect(_apply.bind(index))
		_rows.append({"title": title_edit, "summary": summary, "rename": rename_button, "use": use_button})
		_refresh(index)


func _refresh(index: int) -> void:
	var entry: Dictionary = game.loadout_template(index)
	var widgets := _rows[index]
	widgets.title.text = String(entry.get("name", ""))
	widgets.rename.disabled = entry.is_empty()
	widgets.use.disabled = entry.is_empty()
	var names := PackedStringArray()
	for plant in entry.get("cards", []):
		names.append(String(Content.PLANTS[plant].name))
	widgets.summary.text = "空模板" if names.is_empty() else "、".join(names)


func _ask_save(index: int) -> void:
	var wanted_title := String(_rows[index].title.text)
	var entry: Dictionary = game.loadout_template(index)
	if entry.is_empty():
		_save(index, wanted_title, cards)
		return
	var previous := String(entry.name)
	if previous.is_empty():
		previous = "卡组 %d" % (index + 1)
	var confirm := ConfirmationDialog.new()
	Ui.style_dialog(confirm)
	confirm.title = "覆盖卡组模板"
	confirm.dialog_text = "要用当前卡组覆盖「%s」吗？" % previous
	confirm.ok_button_text = "覆盖模板"
	confirm.cancel_button_text = "继续编辑"
	confirm.confirmed.connect(func():
		_save(index, wanted_title, cards)
		confirm.queue_free())
	confirm.canceled.connect(confirm.queue_free)
	add_child(confirm)
	confirm.popup_centered(Vector2i(520, 184))


func _rename(index: int) -> void:
	var entry: Dictionary = game.loadout_template(index)
	if not entry.is_empty():
		_save(index, String(_rows[index].title.text), entry.cards)


func _save(index: int, title_text: String, selection: Array) -> void:
	if game.store_loadout_template(index, title_text, selection):
		_refresh(index)
		game.play_sfx("click")


func _apply(index: int) -> void:
	var entry: Dictionary = game.loadout_template(index)
	if not entry.is_empty():
		applied.emit(entry.cards)
		queue_free()
