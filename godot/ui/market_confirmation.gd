extends ColorRect

signal accepted
signal dismissed

var heading := ""
var description := ""
var action := ""
var mobile := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	color = Color(0.015, 0.024, 0.03, 0.83)
	z_index = 20
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := Ui.panel(0.99, Ui.GOLD, 18, 2)
	panel.custom_minimum_size.x = 920 if mobile else 680
	center.add_child(panel)
	var box := Ui.vbox(16)
	panel.add_child(box)
	box.add_child(Ui.title(heading, 44 if mobile else 33, Ui.GOLD_BRIGHT))
	box.add_child(Ui.hline(Ui.GOLD_DIM))
	var details := Ui.label(description, 32 if mobile else 20)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(details)
	var row := Ui.hbox(14)
	box.add_child(row)
	var back := Ui.button("返回", 28 if mobile else 20, 0, 74 if mobile else 52)
	var commit := Ui.button(action, 28 if mobile else 20, 0, 74 if mobile else 52, true)
	for button in [back, commit]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	back.pressed.connect(_dismiss)
	commit.pressed.connect(func():
		hide()
		accepted.emit()
		queue_free())
	back.grab_focus()


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_dismiss()


func _dismiss() -> void:
	hide()
	dismissed.emit()
	queue_free()
