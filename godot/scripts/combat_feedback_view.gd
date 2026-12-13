## Painted feedback over the number layer. Settings affect presentation only.
extends RefCounted
const Ledger = preload("res://scripts/combat_numbers.gd")
const Art = preload("res://ui/market_art.gd")
const UltimateRites = preload("res://scripts/ultimate_rites_view.gd")
const LOCAL_SLOTS := [Vector2.ZERO, Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0),
	Vector2(0, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]
const NUMBER_SIZES := {"small": 17, "medium": 23, "large": 30}
var frames = preload("res://scripts/actor_frames.gd").new()
var _measures := {}


class NumberLayout:
	const ROW_HEIGHT := 16.0
	const COLUMNS := 52
	var safe: Rect2
	var _columns: float
	var _rows := PackedInt64Array()

	func _init(area: Rect2) -> void:
		safe = area
		_columns = maxf(1.0, safe.size.x / COLUMNS)
		_rows.resize(maxi(1, ceili(safe.size.y / ROW_HEIGHT)))

	func reserve(baseline: Vector2, half_width: float, above: float, below: float, step: Vector2) -> Vector2:
		var extent := Vector2(half_width * 2.0, above + below)
		if extent.x > safe.size.x or extent.y > safe.size.y:
			return Vector2.INF
		var x := clampf(baseline.x, safe.position.x + half_width, safe.end.x - half_width)
		if absf(x - baseline.x) > 74.0:
			return Vector2.INF
		for offset: Vector2 in LOCAL_SLOTS:
			var point: Vector2 = Vector2(x, baseline.y) + offset * step
			point.x = clampf(point.x, safe.position.x + half_width, safe.end.x - half_width)
			point.y = clampf(point.y, safe.position.y + above, safe.end.y - below)
			var top := maxi(0, floori((point.y - above - safe.position.y) / ROW_HEIGHT))
			var bottom := mini(_rows.size() - 1, floori((point.y + below - safe.position.y) / ROW_HEIGHT))
			var left := maxi(0, floori((point.x - half_width - safe.position.x) / _columns))
			var right := mini(COLUMNS - 1, floori((point.x + half_width - safe.position.x) / _columns))
			var mask := ((1 << (right - left + 1)) - 1) << left
			var blocked := false
			for row in range(top, bottom + 1):
				if _rows[row] & mask:
					blocked = true
					break
			if not blocked:
				for row in range(top, bottom + 1):
					_rows[row] |= mask
				return point
		return Vector2.INF


func _init() -> void:frames.load_sheets("scenery-")


static func play_area(canvas_size: Vector2) -> Rect2:
	var top := maxf(146.0, canvas_size.y * .185)
	return Rect2(20.0, top, canvas_size.x - 40.0, maxf(0.0, canvas_size.y - top - 26.0))


func _text_width(font: Font, value: String, size: int) -> float:
	var key := "%d:%s" % [size, value]
	if not _measures.has(key):
		if _measures.size() >= 512:
			_measures.clear()
		_measures[key] = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return _measures[key]


func draw(canvas: CanvasItem, sim, desktop: bool) -> void:
	if sim == null:
		return
	_draw_lantern_magic(canvas, sim, desktop)
	if sim.vital_numbers.mode == "off" or (sim.vital_numbers.entries.is_empty() and sim.vital_numbers.finishes.is_empty()):
		return
	var font := Ui.medium_font()
	var base: int = NUMBER_SIZES.get(sim.vital_numbers.mode, 23)
	var layout := NumberLayout.new(play_area(Geo.canvas_size))
	var calm: bool = Art.reduced_motion
	var rows: int = sim.rows
	var foot_offset := Vector2(0, Geo.cell_h(rows) * .26)
	var projected_height := Geo.unit_scale(rows) * .78
	for e in sim.vital_numbers.finishes:
		var progress: float = clampf(float(e.age) / float(e.life), 0, 1)
		var fade: float = minf(1, (1 - progress) * 4)
		var at: Vector2 = Geo.to_screen(e.at + foot_offset, rows)
		at.y -= 55.0 + (0.0 if calm else progress * 14.0)
		var value := "连退 %d" % int(e.count)
		var size := 26 + int(e.tier) * 3
		var width := _text_width(font, value, size)
		var center := layout.reserve(at, maxf(54, width * .5 + 9), 42, 39, Vector2(45, 39))
		if center == Vector2.INF:
			continue
		frames.draw_pose(canvas, "scenery-impact-ink", "crowd", 1.5 if calm else minf(3.875, progress * 4),
			center + Vector2(0, -7), 69 + int(e.tier) * 4, false, Color(1, .92, .69, fade * .84))
		_draw_number(canvas, font, center - Vector2(width * .5, 0), value, size, Color(1, .84, .37, fade))
	var entries: Array = sim.vital_numbers.entries
	for index in range(entries.size() - 1, -1, -1):
		var e: Dictionary = entries[index]
		var progress: float = clampf(float(e.age) / float(e.life), 0, 1)
		var amount: float = e.amount
		var healing: bool = e.healing
		var power := Ledger.strength(amount)
		var pop: float = clampf(float(e.pop) / .24, 0, 1)
		var kick: float = sin(pop * PI) * (.12 + power * .28) if not calm else 0.0
		var size := roundi(Ledger.point_size(amount, base, healing, power) * (1.0 + kick))
		var at: Vector2 = Geo.to_screen(e.at + foot_offset, rows)
		at.y -= float(e.height) * projected_height * Geo.scale_at_flat(e.at, rows)
		at += Vector2(17 if healing else -10, -progress * (12 if calm else 26))
		var value := Ledger.text(amount, healing)
		var width := _text_width(font, value, size)
		var half := width * .5 + 7.0
		var center := layout.reserve(at, half, size + 4, 6, Vector2(minf(56, half + 14), minf(39, size + 15)))
		if center == Vector2.INF:
			continue
		var color := Color("#98eca4") if healing else Color("#ffcf46")
		color.a = minf(1, (1 - progress) * 3)
		if not healing and amount >= 250 and e.pop < .42:
			var flash: float = clampf(float(e.pop) / .42, 0, 1)
			frames.draw_pose(canvas, "scenery-impact-ink", "heavy", 1.5 if calm else flash * 3.875,
				center - Vector2(0, size * .39), size, false, Color(1, .85, .5, (1 - flash) * .53))
		_draw_number(canvas, font, center - Vector2(width * .5, 0), value, size, color)


func _draw_number(canvas: CanvasItem, font: Font, at: Vector2, value: String, size: int, color: Color) -> void:
	canvas.draw_string_outline(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(.055, .026, .014, color.a))
	canvas.draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_lantern_magic(canvas: CanvasItem, sim, desktop: bool) -> void:
	var gold := Color("#ffc969")
	var white_gold := Color("#fff2bc")
	for plant in sim.plants:
		var left: float = plant.lantern_invuln_until - sim.time
		if plant.dead or left <= 0.0:
			continue
		var foot := Geo.to_screen(plant.pos, sim.rows) + Vector2(0.0, 9.0)
		var scale := Geo.unit_scale(sim.rows) * Geo.scale_at_flat(plant.pos, sim.rows)
		var radius := 52.0 * scale
		var opacity := smoothstep(0.0, 0.35, left)
		var dome := PackedVector2Array()
		for i in range(25):
			var angle := PI * float(i) / 24.0
			dome.append(foot + Vector2(cos(angle) * radius, -sin(angle) * radius * 1.8))
		canvas.draw_colored_polygon(dome, Color(gold, opacity * 0.07))
		canvas.draw_polyline(dome, Color(gold, opacity * 0.28), 6.0, true)
		canvas.draw_polyline(dome, Color(white_gold, opacity * 0.88), 2.0, true)
		var rim := PackedVector2Array()
		for i in range(25):
			var angle := TAU * float(i) / 24.0
			rim.append(foot + Vector2(cos(angle) * radius, sin(angle) * radius * 0.22))
		canvas.draw_polyline(rim, Color(gold, opacity * 0.65), 1.8, true)
		if desktop:
			UltimateRites.lantern_guard(canvas, foot, radius, opacity)
	for effect in sim.particles:
		var name := String(effect.get("effect", ""))
		if name not in ["lantern-save", "lantern-dawn"]:
			continue
		var age := 1.0 - float(effect.life) / float(effect.max)
		var at := Geo.to_screen(Vector2(float(effect.x), float(effect.y)), sim.rows)
		if name == "lantern-save" and age < 0.23:
			var from := Geo.to_screen(Vector2(effect.source), sim.rows)
			var bend := (from + at) * 0.5 + Vector2(0.0, -28.0)
			var line := PackedVector2Array()
			for i in range(17):
				var t := float(i) / 16.0
				line.append(from.lerp(bend, t).lerp(bend.lerp(at, t), t))
			var fade := 1.0 - age / 0.23
			canvas.draw_polyline(line, Color(gold, fade * 0.32), 7.0, true)
			canvas.draw_polyline(line, Color(white_gold, fade), 2.0, true)
		elif name == "lantern-dawn":
			if desktop:
				UltimateRites.lantern_dawn(canvas, at, age)
			var radius := lerpf(35.0, 190.0, smoothstep(0.0, 1.0, age)) if not Art.reduced_motion else 110.0
			for i in 2:
				var wave := PackedVector2Array()
				var ring_radius := radius * (1.0 - 0.28 * i)
				for j in range(49):
					var angle := TAU * float(j) / 48.0
					wave.append(at + Vector2(cos(angle) * ring_radius, sin(angle) * ring_radius * 0.35))
				canvas.draw_polyline(wave, Color(white_gold, (1.0 - age) * 0.72), 3.0 - i, true)
