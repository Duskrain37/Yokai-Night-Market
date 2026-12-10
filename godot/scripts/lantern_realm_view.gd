extends RefCounted
## Light is projected onto the existing maps. Decoration does not use combat particles.

const RED := Color("#f46d37")
const AMBER := Color("#ffc56e")
const GOLD := Color("#ffeab1")
const RIVER := Color("#ffdc8b")
const THEATRE := [Color("#e6844c"), Color("#da87a7"), Color("#d5a0ed"), Color("#77bdad")]
var _glow: GradientTexture2D
var _clock := 0.0
var _tier := 0


func draw(canvas: CanvasItem, sim: Sim) -> void:
	_tier = sim.lantern_realm_tier
	if _tier <= 0:
		return
	_clock = 0.0 if MarketArt.reduced_motion else sim.time
	if _glow == null:
		var stops := Gradient.new()
		stops.offsets = PackedFloat32Array([0.0, .24, .57, 1.0])
		stops.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, .69), Color(1, 1, 1, .25), Color(1, 1, 1, 0)])
		_glow = GradientTexture2D.new()
		_glow.gradient = stops
		_glow.width = 96
		_glow.height = 96
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(.5, .5)
		_glow.fill_to = Vector2(1.0, .5)
	var map := "street" if bool(sim.level.get("special", false)) else String(sim.level.get("map", "street"))
	match map:
		"market": _harbour(canvas, sim)
		"water": _river(canvas, sim)
		"island": _island(canvas, sim)
		"cavern": _cavern(canvas, sim)
		"sky": _clouds(canvas, sim)
		"theatre": _theatre(canvas, sim)
		"ghostmarket": _market(canvas, sim)
		_: _street(canvas, sim)


func _pt(sim: Sim, column: float, row: float) -> Vector2:
	return Geo.to_screen(Vector2(Geo.BOARD_X + column * Geo.CELL_W,
		Geo.BOARD_Y + row * Geo.cell_h(sim.rows)), sim.rows)


func _pulse(phase: float, tempo := 1.9) -> float:
	return .76 + .24 * sin(_clock * tempo + phase)


func _light(canvas: CanvasItem, center: Vector2, ellipse: Vector2, tone: Color, alpha: float) -> void:
	canvas.draw_texture_rect(_glow, Rect2(center - ellipse * .5, ellipse), false, Color(tone, alpha))


func _lamp(canvas: CanvasItem, at: Vector2, hue: Color, scale: float, phase: float, suspended := false) -> void:
	var swing := sin(_clock * 1.6 + phase) * 4.0 if suspended else 0.0
	var position := at + Vector2(swing, 0) * scale
	var strength := _pulse(phase, 2.2)
	var size_px := Vector2(73.0, 70.0) * scale * (1.0 + .20 * (_tier - 1))
	_light(canvas, position, size_px, hue, strength * (.38 + .11 * _tier))
	if suspended:
		canvas.draw_line(at - Vector2(0, 18 * scale), position - Vector2(0, 7 * scale), Color("#796048"), scale, true)
	var body := Rect2(position - Vector2(4.8, 7.2) * scale, Vector2(9.6, 14.4) * scale)
	Ui.draw_plate(canvas, body, Color(hue, .86), Color("#634128"), 4, 1)
	canvas.draw_line(position - Vector2(0, 5) * scale, position + Vector2(0, 5) * scale, Color(GOLD, strength), scale, true)
	if suspended:
		canvas.draw_line(position + Vector2(0, 7) * scale, position + Vector2(-swing * .2, 12) * scale, hue, scale, true)


func _replica(canvas: CanvasItem, at: Vector2, hue: Color, phase: float, width: float, count: int) -> void:
	for row in count:
		var offset := row * 3.8
		var time := _clock * 3.0 + row * .92 + phase
		var k := width * (.38 + .60 * (1.0 - row / float(count))) * (.65 + .35 * cos(time))
		canvas.draw_line(at + Vector2(sin(time) * 5 - k, offset), at + Vector2(sin(time) * 4 + k, offset),
			Color(hue, .29 * (1.0 - row / float(count)) * _pulse(phase + row)), 1.25, true)


func _street(canvas: CanvasItem, sim: Sim) -> void:
	for side in [0, sim.rows]:
		for index in 3 + (_tier - 1) * 3:
			var column := 1.0 + float(index) * (7.0 / float(2 + (_tier - 1) * 3))
			var at := _pt(sim, column, float(side)) + Vector2(0, -21 if side == 0 else 29)
			if _tier == 1:
				_light(canvas, at, Vector2(145, 104), AMBER, .32 * _pulse(index))
			else:
				_lamp(canvas, at, RED, 1.05, float(index) + side, true)
				_light(canvas, _pt(sim, column, .39 if side == 0 else sim.rows - .5),
					Vector2(155, 107), AMBER, .24 * _pulse(index * .7))
	if _tier == 3:
		for col in 9:
			_light(canvas, _pt(sim, col + .5, sim.rows * .52), Vector2(169, 300),
				AMBER if col % 2 == 0 else RED, .30 * _pulse(col, 1.1))


func _harbour(canvas: CanvasItem, sim: Sim) -> void:
	for row in 6:
		if _tier < 2 and row not in [1, 4]:
			continue
		var at := _pt(sim, 9.00, row + .44)
		_lamp(canvas, at - Vector2(0, 22), AMBER, 1.0, row * 1.7)
		if _tier >= 2:
			_replica(canvas, at + Vector2(7, 0), GOLD, row, 35 if _tier == 2 else 65, 10)
		if _tier == 3:
			_light(canvas, at - Vector2(29, 0), Vector2(235, 165), AMBER, .42)
			_replica(canvas, at - Vector2(68, 13), AMBER, row + 3.7, 55, 8)


func _river(canvas: CanvasItem, sim: Sim) -> void:
	var flow := int(sim.shore.state.get("flow", 0))
	for row in [1, 3]:
		var direction := float(flow if row == 1 else -flow)
		for i in [0, 3, 7, 11][_tier]:
			var column := fposmod(i * 2.173 + _clock * (direction * .40 + .11), 9.0)
			var at := _pt(sim, column, row + .50 + .23 * sin(i * 2.57))
			_light(canvas, at, Vector2(65, 25) * (1.0 + .26 * _tier), RIVER, .64 * _pulse(i))
			var petals := PackedVector2Array([at + Vector2(-8, 0), at + Vector2(-2, -3), at + Vector2(0, -8),
				at + Vector2(4, -4), at + Vector2(8, 0), at + Vector2(0, 3)])
			canvas.draw_colored_polygon(petals, Color(GOLD, .82))
			if _tier >= 2:
				_replica(canvas, at + Vector2(0, 5), RIVER, i * 1.5, 20.0, 5)
		if _tier == 3:
			for col in [1.0, 3.0, 5.0, 7.0, 9.0]:
				_light(canvas, _pt(sim, col, row + .9), Vector2(195, 109), AMBER, .26)


func _island(canvas: CanvasItem, sim: Sim) -> void:
	for row in 6:
		if _tier == 1 and row % 3 != 0:
			continue
		var waterline: float = sim.shore.waterline(row)
		var at := _pt(sim, waterline - .18, row + .48)
		_lamp(canvas, at - Vector2(0, 14), AMBER, .85, row * 2.3)
		if _tier >= 2:
			_replica(canvas, at + Vector2(32, 7), AMBER, row * .8, 32 if _tier == 2 else 68, 9)
		if _tier == 3:
			_light(canvas, at + Vector2(44, 6), Vector2(220, 143), RED, .39 * _pulse(row))
			_replica(canvas, at + Vector2(104, -4), GOLD, row + .5, 48, 10)


func _cavern(canvas: CanvasItem, sim: Sim) -> void:
	for row in 6:
		if _tier == 1 and row % 2 == 1:
			continue
		for column in ([.10] if _tier == 1 else [.10, 8.08]):
			var foot := _pt(sim, column, row + .66)
			_light(canvas, foot - Vector2(0, 10), Vector2(100, 90) * _tier * .67, RED, .48)
			var flame := foot - Vector2(sin(_clock * 5.7 + row) * 2.4, 12 + 2 * _pulse(row, 6.4))
			var points := PackedVector2Array([foot + Vector2(-6, 0), flame + Vector2(-2, -5),
				flame + Vector2(2, -15), flame + Vector2(5, -4), foot + Vector2(7, 0)])
			canvas.draw_colored_polygon(points, Color(AMBER, .86))
			if _tier == 3 and row >= 4:
				_replica(canvas, foot, GOLD, row, 72, 9)


func _clouds(canvas: CanvasItem, sim: Sim) -> void:
	var state: Dictionary = sim.chapter.lift_state(sim.time)
	for group in 2:
		var start: Vector2 = sim.chapter.platform_start(group, sim.time)
		var elevation: float = state.a if group == 0 else state.b
		var drop := Vector2(0, (1.0 - elevation) * 38.0)
		for side in [start.y + .09, start.y + 2.95]:
			for i in (2 if _tier == 1 else 6):
				var column := start.x + .10 + i * (3.8 if _tier == 1 else .76)
				var at := _pt(sim, column, side) + drop
				_lamp(canvas, at - Vector2(0, 8), GOLD, .9 if _tier == 1 else 1.08, column + side, true)
				if _tier == 3:
					_light(canvas, at + Vector2(0, 23), Vector2(229, 114), RED, .35)


func _theatre(canvas: CanvasItem, sim: Sim) -> void:
	for row in (3 if _tier == 1 else 8):
		var depth: float = .04 + (sim.rows - .12) * row / (2.0 if _tier == 1 else 7.0)
		for side in ([6.06] if _tier == 1 else [6.06, 7.96]):
			var at := _pt(sim, side, depth)
			_lamp(canvas, at - Vector2(0, 12), THEATRE[row % THEATRE.size()], .98, row + side, true)
			if _tier == 3:
				_light(canvas, at - Vector2(65, 0), Vector2(247, 130), THEATRE[row % THEATRE.size()], .30)


func _market(canvas: CanvasItem, sim: Sim) -> void:
	for row in (4 if _tier == 1 else 12):
		var at := _pt(sim, .42 + row * (2.8 if _tier == 1 else .71), .10)
		_lamp(canvas, at - Vector2(0, 24), RED, .92, row * 2.2, true)
	if _tier >= 2 and sim.chapter.event_active():
		for row in sim.rows:
			if not sim.chapter.market_all and row / 2 != sim.chapter.market_pair:
				continue
			_market_carpet(canvas, sim, row)
	if _tier == 3:
		for i in 18:
			var row := fposmod(_clock * .22 + i * .73, float(sim.rows))
			var column := fposmod(i * 1.643 + sin(_clock * .5 + i) * .16, 9.0)
			_lamp(canvas, _pt(sim, column, row) - Vector2(0, 41), GOLD, .54, i * 4.1, true)


func _market_carpet(canvas: CanvasItem, sim: Sim, row: int) -> void:
	for col in 9:
		var foot := _pt(sim, col + .5, row + .51)
		var variation := _pulse(col * 1.73 + row * .8, 2.1)
		_light(canvas, foot, Vector2(156, 84), AMBER, .36 * variation)
		var diamond := PackedVector2Array([_pt(sim, col + .5, row + .23), _pt(sim, col + .67, row + .50),
			_pt(sim, col + .50, row + .77), _pt(sim, col + .33, row + .50), _pt(sim, col + .50, row + .23)])
		canvas.draw_polyline(diamond, Color(GOLD, .46 * variation), 1.4, true)
		for dust in 2:
			var progress := fposmod(_clock * .33 + col * .24 + dust * .5, 1.0)
			var dot := foot + Vector2(sin(col + dust * 2.6) * 35, -18 * progress)
			canvas.draw_circle(dot, 1.9 + progress, Color(GOLD, sin(progress * PI) * .76), true, -1, true)
