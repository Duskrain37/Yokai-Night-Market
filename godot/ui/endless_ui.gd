extends RefCounted

const Records = preload("res://scripts/endless_records.gd")
const BADGE_RIM := Color("#d9b474")
const BADGE_FILL := Color("#173d3b")


class FormationPreview extends Control:
	const CELL := Vector2(30, 26)
	const MARGIN := Vector2(23, 9)
	var rows := 0
	var slots: Dictionary = {}

	func _init(formation: Dictionary) -> void:
		name = "BestFormation"
		rows = int(formation.get("rows", 0))
		custom_minimum_size = MARGIN + Vector2(CELL.x * Geo.COLS + 9, CELL.y * rows + 9)
		for record in formation.get("plants", []):
			if not record is Array or record.size() != 5:
				continue
			var cell := Vector2i(int(record[0]), int(record[1]))
			if cell.x < 0 or cell.x >= Geo.COLS or cell.y < 0 or cell.y >= rows:
				continue
			var type := String(record[2])
			if not Content.PLANTS.has(type):
				continue
			var contents: Dictionary = slots.get(cell, {})
			contents["lily" if type == "lily" else "host"] = record
			slots[cell] = contents

	func _draw() -> void:
		var board := Rect2(MARGIN, Vector2(CELL.x * Geo.COLS, CELL.y * rows))
		draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), Color("#0e1d20"))
		for row in rows:
			draw_string(Ui.body_font(), Vector2(0, MARGIN.y + (row + 0.7) * CELL.y),
				str(row + 1), HORIZONTAL_ALIGNMENT_CENTER, MARGIN.x, 12, Ui.TEXT_DIM)
			for col in Geo.COLS:
				var cell := Vector2i(col, row)
				var rect := Rect2(board.position + Vector2(cell) * CELL, CELL)
				var contents: Dictionary = slots.get(cell, {})
				draw_rect(rect.grow(-1), Color("#234345") if not contents.is_empty() else Color("#172c2f"))
				if contents.has("lily"):
					var lily_rect := rect.grow(-2)
					if contents.has("host"):
						lily_rect = Rect2(rect.position + Vector2(2, 17), Vector2(rect.size.x - 4, 8))
					Ui.draw_plant_icon(self, "lily", lily_rect)
				if contents.has("host"):
					var host: Array = contents.host
					var icon := rect.grow(-2)
					if contents.has("lily"):
						icon.size.y -= 5
					var type := String(host[2])
					var portrait := Ui.capstone_sprite(type, int(host[3])) if int(host[3]) > 0 else null
					if portrait != null:
						var size_px := portrait.get_size()
						var fitted := size_px * minf(icon.size.x / size_px.x, icon.size.y / size_px.y)
						draw_texture_rect(portrait, Rect2(icon.get_center() - fitted * 0.5, fitted), false)
					else:
						Ui.draw_plant_icon(self, "ultimate-cat-portrait" if type == "ultimate-cat" else type, icon)
					if bool(host[4]):
						Ui.draw_plant_icon(self, "shell", Rect2(rect.end - Vector2(12, 13), Vector2(10, 10)))

	func _get_tooltip(at_position: Vector2) -> String:
		var grid := (at_position - MARGIN) / CELL
		var contents: Dictionary = slots.get(Vector2i(floori(grid.x), floori(grid.y)), {})
		var names: Array[String] = []
		if contents.has("host"):
			var host: Array = contents.host
			names.append(String(Content.PLANTS[String(host[2])].name))
			if bool(host[4]):
				names.append("龟甲罩")
		if contents.has("lily"):
			names.append("夜莲")
		return "、".join(names)


static func compact(value: float) -> String:
	return "%.1f万" % (value / 10000.0) if value >= 100000.0 else str(ceili(value))


static func duration(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d" % [total / 60, total % 60]


static func best_waves(game, level_id: int) -> int:
	return int(Records.entry(game.records, level_id, String(game.settings.difficulty)).get("best_waves", 0))


static func draw_badge(canvas: CanvasItem, top_right: Vector2, waves: int, size_px: int = 14) -> void:
	if waves <= 0:
		return
	var caption := "无尽 %d 波" % waves
	var font := Ui.medium_font()
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + 18.0
	var plate := Rect2(top_right - Vector2(width, 0), Vector2(width, size_px + 9))
	Ui.draw_plate(canvas, plate, BADGE_FILL, BADGE_RIM, 5, 1)
	canvas.draw_string(font, plate.position + Vector2(0, size_px + 2), caption,
		HORIZONTAL_ALIGNMENT_CENTER, width, size_px, Ui.GOLD_BRIGHT)


static func ultimate_names(forms: Array) -> String:
	var names: Array[String] = []
	for form in forms:
		var type := String(form.get("type", ""))
		if Content.PLANTS.has(type):
			names.append("%s · 愿能 %d" % [Content.PLANTS[type].name, int(form.get("power", 0))])
	return "、".join(names) if not names.is_empty() else "未达成终极进化"


static func result_heading(report: Dictionary) -> String:
	return "主关已通关｜无尽止步第 %d 波（已清 %d 波）" % [maxi(1, int(report.wave)), int(report.waves)]


static func result_lines(report: Dictionary) -> Array[String]:
	return [
		"击退恶首 %s 次 · 总击退恶客 %s 位" % [compact(report.boss_kills), compact(report.kills)],
		"总用时 %s · 无尽用时 %s" % [duration(report.get("total_time", report.time)), duration(report.time)],
		ultimate_names(report.get("ultimates", [])),
		"已记入调整战绩" if bool(report.get("cheated", false)) else "",
	]


static func records_book(parent: Control, game) -> void:
	var tabs := Ui.hbox(12)
	parent.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 500 if game.mobile else 556)
	parent.add_child(scroll)
	var list := Ui.vbox(11)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var regular := Ui.button("常规战绩", 28 if game.mobile else 20, 0, 66 if game.mobile else 44)
	var endless := Ui.button("无尽战绩", 28 if game.mobile else 20, 0, 66 if game.mobile else 44)
	var buttons: Array[Button] = [regular, endless]
	if not game.mobile:
		buttons.append(Ui.button("调整战绩", 20, 0, 44))
	for tab in buttons:
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
	var show_tab := func(index: int):
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		for tab_index in buttons.size():
			Ui.set_button_active(buttons[tab_index], index == tab_index)
		scroll.scroll_vertical = 0
		if index > 0:
			_endless_book(list, game, index == 2)
		else:
			_regular_book(list, game)
	for index in buttons.size():
		buttons[index].pressed.connect(show_tab.bind(index))
	show_tab.call(0)


static func _record_line(list: Control, text: String, size_px: int, ink: Color = Ui.TEXT) -> void:
	var line := Ui.label(text, size_px, ink)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(line)


static func _regular_book(list: Control, game) -> void:
	var size_px := 25 if game.mobile else 18
	_record_line(list, "已守住 %d / %d 夜" % [game.progress.get("cleared", []).size(), Content.LEVELS.size()],
		size_px + 3, Ui.GOLD_BRIGHT)
	var books: Dictionary = game.records.get("by_diff", {})
	for difficulty in game.DIFFICULTY_LABEL:
		var entry: Dictionary = books.get(difficulty, {})
		_record_line(list, game.DIFFICULTY_LABEL[difficulty], size_px + 2, Ui.GOLD)
		var seconds = entry.get("best_time")
		var groups := int(entry.get("best_groups", int(entry.get("best_wave", 0)) / Content.WAVES_PER_GROUP))
		_record_line(list, "天亮 %d 次 · 最多击退 %d 波 · 最快天亮 %s" % [
			int(entry.get("wins", 0)), groups, "暂无" if seconds == null else duration(float(seconds))], size_px)
		_record_line(list, "最多击退 %d 位恶客" % int(entry.get("best_kills", 0)), size_px - 2, Ui.TEXT_DIM)
		list.add_child(Ui.hline(Color(Ui.GOLD_DIM, 0.35)))


static func _endless_book(list: Control, game, cheated := false) -> void:
	var size_px := 25 if game.mobile else 18
	var summaries: Dictionary = game.records.get("endless_summary", {})
	if cheated:
		_record_line(list, "这里记录开启作弊选项后打出的无尽成绩。", size_px, Ui.TEXT_DIM)
	for difficulty in game.DIFFICULTY_LABEL:
		var summary: Dictionary = summaries.get(difficulty, {})
		_record_line(list, game.DIFFICULTY_LABEL[difficulty], size_px + 3, Ui.GOLD_BRIGHT)
		var best_id := int(summary.get("best_level_id", 0))
		var best_waves_count := int(summary.get("best_waves", 0))
		var location := " · %s" % _level_name(Content.get_level(best_id)) if best_waves_count > 0 and best_id > 0 else ""
		if not cheated:
			_record_line(list, "全图最高守到第 %d 波%s · 累计击退 %s 位恶首" % [
				best_waves_count, location, compact(summary.get("total_boss_kills", 0))], size_px, Ui.JADE_LIGHT)
		var has_results := false
		for level in Content.LEVELS:
			var entry := Records.entry(game.records, int(level.id), difficulty, cheated)
			if entry.is_empty():
				continue
			has_results = true
			var lineup: Array[String] = []
			for type in entry.get("best_loadout", []):
				if Content.PLANTS.has(type):
					lineup.append(Content.PLANTS[type].name)
			_record_line(list, "%s · %d 波 · 斩首 %s · 击退 %s" % [
				_level_name(level), int(entry.best_waves), compact(entry.best_boss_kills), compact(entry.best_kills)], size_px)
			var formation: Dictionary = entry.get("best_formation", {})
			if not game.mobile and int(formation.get("rows", 0)) in [5, 6]:
				var details := Ui.hbox(16)
				list.add_child(details)
				details.add_child(FormationPreview.new(formation))
				var names := Ui.vbox(5)
				names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				details.add_child(names)
				_record_line(names, "结算时的草木阵形", size_px - 1, Ui.GOLD)
				_record_line(names, "携带草木  %s" % "、".join(lineup), size_px - 2, Ui.TEXT_DIM)
				_record_line(names, ultimate_names(entry.get("best_ultimates", [])), size_px - 2, Ui.TEXT_DIM)
			else:
				_record_line(list, "阵容  %s\n%s" % [
					"、".join(lineup), ultimate_names(entry.get("best_ultimates", []))], size_px - 2, Ui.TEXT_DIM)
		if cheated and not has_results:
			_record_line(list, "这个难度还没有调整战绩。", size_px - 2, Ui.TEXT_DIM)
		list.add_child(Ui.hline(Color(Ui.GOLD_DIM, 0.45)))


static func _level_name(level: Dictionary) -> String:
	if bool(level.get("special", false)):
		return "鬼市深处"
	return "%s · %s" % [level.day_name, level.name]
