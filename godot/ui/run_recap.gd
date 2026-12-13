extends ColorRect

var recap: Dictionary
var breach: Dictionary


static func add_button(parent: Control, host: Control, record: Dictionary) -> void:
	var data: Dictionary = record.get("recap", {})
	if data.is_empty():
		return
	var button := Ui.button("查看守夜复盘", 18, 0, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func():
		if host.get_node_or_null("RunRecap") != null:
			return
		var page = load("res://ui/run_recap.gd").new()
		page.recap = data
		page.breach = record.get("breach", {})
		host.add_child(page))
	parent.add_child(button)


func _ready() -> void:
	name = "RunRecap"
	z_index = 80
	color = Color(0.019, 0.036, 0.043, 0.83)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := Ui.panel()
	panel.custom_minimum_size = Vector2(1050, 712)
	center.add_child(panel)
	var column := Ui.vbox(13)
	panel.add_child(column)
	var heading := Ui.hbox(14)
	column.add_child(heading)
	var title := Ui.title("守夜复盘", 38)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var close := Ui.button("关闭复盘", 18, 134, 44)
	close.pressed.connect(queue_free)
	heading.add_child(close)
	close.grab_focus()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := Ui.vbox(14)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	if not bool(recap.get("complete", true)):
		body.add_child(Ui.explanation("这场战斗从旧版存档继续。草木的表现从本版接手时开始记录。", 18, Ui.TEXT_DIM))
	_add_totals(body)
	_add_heatmap(body)
	_add_plants(body)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()


func _add_totals(body: VBoxContainer) -> void:
	var row := Ui.hbox(12)
	body.add_child(row)
	for item in [["草木累计伤害", recap.get("damage", 0)], ["草木产出香火", recap.get("incense", 0)],
			["草木击退恶客", recap.get("repelled", 0)], ["全场击退恶首", recap.get("bosses", 0)]]:
		var tile := Ui.panel(0.88)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tile)
		var details := Ui.vbox(3)
		tile.add_child(details)
		details.add_child(Ui.strong(_quantity(item[1]), 32, Ui.GOLD_BRIGHT))
		details.add_child(Ui.label(item[0], 18, Ui.TEXT_DIM))


func _add_heatmap(body: VBoxContainer) -> void:
	body.add_child(Ui.strong("防线热力图", 26, Ui.GOLD))
	var tiles := Ui.hbox(8)
	body.add_child(tiles)
	for lane: Dictionary in recap.get("rows", []):
		var count := int(lane.get("intercepts", 0))
		var breached := bool(lane.get("breach", false))
		var tint := Color("#572221") if breached else (
			Color("#554226").lerp(Color("#843923"), minf(1.0, (count - 1) / 3.0)) if count > 0 else Color("#173b3b"))
		var ink := Color("#ffd1c3") if breached else (Ui.GOLD_BRIGHT if count > 0 else Ui.TEXT)
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var frame := Ui.flat(tint, Color(ink, 0.58), 6, 1)
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			frame.set_content_margin(side, 9)
		tile.add_theme_stylebox_override("panel", frame)
		tiles.add_child(tile)
		var values := Ui.vbox(5)
		tile.add_child(values)
		values.add_child(Ui.strong("第 %d 行" % int(lane.row), 20, ink))
		values.add_child(Ui.label("门神出手 %d 次" % count, 17, ink))
		if breached:
			values.add_child(Ui.strong("防线失守", 17, ink))
	if not breach.is_empty():
		body.add_child(Ui.explanation("第 %d 行的防线最后被%s冲破。" % [int(breach.row), String(breach.guest)], 18, Ui.WARN))


func _add_plants(body: VBoxContainer) -> void:
	body.add_child(Ui.strong("逐株表现", 26, Ui.GOLD))
	var plants: Array = recap.get("plants", []).duplicate()
	if plants.is_empty():
		body.add_child(Ui.explanation("这场战斗还没有记录到草木的表现。", 18, Ui.TEXT_DIM))
		return
	var leaders := PackedStringArray()
	for metric in [["damage", "造成伤害最多"], ["incense", "产出香火最多"], ["repelled", "击退恶客最多"]]:
		var key: String = metric[0]
		var best := 0.0
		var names := PackedStringArray()
		for plant: Dictionary in plants:
			var amount := float(plant.get(key, 0))
			if amount <= 0.0 or amount < best:
				continue
			if amount > best:
				best = amount
				names.clear()
			names.append(_plant_name(plant))
		if not names.is_empty():
			var leader := names[0] if names.size() == 1 else "%s 等 %d 株并列" % [names[0], names.size()]
			leaders.append("%s的是%s（%s）" % [metric[1], leader, _quantity(best)])
	if not leaders.is_empty():
		body.add_child(Ui.explanation("。".join(leaders) + "。", 19, Ui.TEXT))
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 20)
	table.add_theme_constant_override("v_separation", 5)
	body.add_child(table)
	for title in ["草木和种植位置", "造成的伤害", "产出的香火", "击退的恶客"]:
		var label := Ui.strong(title, 19, Ui.GOLD)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		table.add_child(label)
	plants.sort_custom(func(a: Dictionary, b: Dictionary):
		return Vector3(float(a.get("damage", 0)), float(a.get("incense", 0)), float(a.get("repelled", 0))) > (
			Vector3(float(b.get("damage", 0)), float(b.get("incense", 0)), float(b.get("repelled", 0)))))
	for plant: Dictionary in plants:
		table.add_child(Ui.label(_plant_name(plant), 18))
		for key in ["damage", "incense", "repelled"]:
			table.add_child(Ui.label(_quantity(plant.get(key, 0)), 18))


func _plant_name(plant: Dictionary) -> String:
	return "%s · 第 %d 行第 %d 列" % [plant.name, int(plant.row), int(plant.column)]


func _quantity(value: float) -> String:
	return str(roundi(value)) if value >= 1.0 or value == 0.0 else "%.2f" % value
