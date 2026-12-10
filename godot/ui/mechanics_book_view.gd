extends RefCounted

const Book = preload("res://data/mechanics_book.gd")


class Paragraph extends Control:
	const NO_LINE_START := "，。？！、）》」』％%：；”"
	const NO_LINE_END := "（《「『“"
	static var _tracking_fonts: Dictionary = {}
	var text := ""
	var font: Font
	var font_size := 22
	var ink := Color("#4a3727")
	var _lines := PackedStringArray()
	var _widths := PackedFloat32Array()
	var _line_height := 0.0
	var _column_width := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		font = Ui.body_font()
		_line_height = font.get_height(font_size) + 9.0
		custom_minimum_size.y = _line_height
		resized.connect(_layout)
		_layout()

	func _measure(line: String) -> float:
		return font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

	func _layout() -> void:
		if size.x < float(font_size * 8):
			return
		_lines.clear()
		_widths.clear()
		var left := text
		var max_width := size.x - 2.0
		_column_width = minf(max_width, float(font_size) * 32.0)
		var lines_left := maxi(1, ceili(_measure(left) / minf(max_width, _column_width * 1.29)))
		while not left.is_empty():
			var end := left.length() if lines_left == 1 else _break_line(left, _measure(left) / lines_left, max_width)
			var line := left.left(end).strip_edges()
			_lines.append(line)
			_widths.append(_measure(line))
			left = left.substr(end).strip_edges()
			lines_left -= 1
		custom_minimum_size.y = _lines.size() * _line_height
		queue_redraw()

	func _break_line(value: String, preferred: float, maximum: float) -> int:
		var best := 1
		var fallback := 1
		var distance := INF
		for i in range(1, value.length()):
			var width := _measure(value.left(i))
			if width > maximum:
				break
			fallback = i
			if NO_LINE_START.contains(value[i]) or NO_LINE_END.contains(value[i - 1]):
				continue
			if value[i].is_valid_int() and (value[i - 1].is_valid_int() or value[i - 1] == "."):
				continue
			if value[i] == "." and value[i - 1].is_valid_int():
				continue
			if absf(width - preferred) < distance:
				best = i
				distance = absf(width - preferred)
		return fallback if distance == INF else best

	func _draw() -> void:
		if _lines.is_empty():
			return
		for i in _lines.size():
			var line := _lines[i]
			var tracking := clampi(roundi((_column_width - _widths[i]) / maxi(1, line.length() - 1)), -3, 6)
			if not _tracking_fonts.has(tracking):
				var variation := FontVariation.new()
				variation.base_font = font
				variation.spacing_glyph = tracking
				_tracking_fonts[tracking] = variation
			var fitted: Font = _tracking_fonts[tracking]
			var advance := fitted.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var stretch := _column_width / maxf(1.0, advance)
			draw_set_transform(Vector2(0.0, i * _line_height), 0.0, Vector2(stretch, 1.0))
			draw_string(fitted, Vector2(0.0, font.get_ascent(font_size)), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
		draw_set_transform(Vector2.ZERO)


static func page(parent: Control, chapter: int, mobile: bool) -> void:
	var color := Ui.GOLD_BRIGHT if mobile else Color("#753c28")
	var heading := Ui.title(String(Book.CHAPTERS[chapter][0]), 40 if mobile else 32, color)
	heading.name = "MechanicsTopic"
	parent.add_child(heading)
	for entry: Array in Book.entries(chapter):
		var card := Ui.vbox(5 if not mobile else 9)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(card)
		card.add_child(Ui.hline(Color("#675237") if mobile else Color("#b19168"), 1.0))
		var headline := Ui.hbox(14)
		card.add_child(headline)
		var title := Ui.strong(String(entry[0]), 32 if mobile else 22, color)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		headline.add_child(title)
		if entry.size() > 2:
			headline.add_child(Ui.label(String(entry[2]), 24 if mobile else 16, color))
		var paragraph := Paragraph.new()
		paragraph.name = "MechanicsExplanation"
		paragraph.font_size = 29 if mobile else 21
		paragraph.text = String(entry[1])
		paragraph.ink = Ui.TEXT if mobile else Color("#453021")
		paragraph.accessibility_name = paragraph.text
		card.add_child(paragraph)
		var space := Control.new()
		space.custom_minimum_size.y = 6 if mobile else 4
		card.add_child(space)
