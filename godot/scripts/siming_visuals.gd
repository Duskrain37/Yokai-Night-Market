## Gold and vermilion feedback for the 万应司命 world and HUD layers.
extends RefCounted

const Art = preload("res://ui/market_art.gd")
const Paint = preload("res://scripts/battle_projectile_view.gd")
const GOLD := Color("#ffc872")
const WHITE_GOLD := Color("#fff1bc")
const RED := Color("#db462a")


static func feed(canvas: CanvasItem, foot: Vector2, height: float, elapsed: float, charged: bool) -> void:
	if elapsed < 0.0 or elapsed > .32:
		return
	var fade := 1.0 - smoothstep(.025, .32, elapsed)
	var outlet := foot + Vector2(height * .32, -height * .65)
	var width := height * (1.08 if charged else .79)
	Paint.paint(canvas, Paint.MUZZLE, outlet, Vector2(width, width * .73), 0.0, Color(1, .91, .72, fade * .83))
	Paint.paint(canvas, Paint.BURST, outlet + Vector2(15, 0), Vector2(width * .55, width * .45), .18,
		Color(1, .76, .49, fade * .66))


static func magic(canvas: CanvasItem, event: Dictionary, rows: int, age: float) -> void:
	var effect := String(event.effect)
	var flat := Vector2(event.x, event.y) + Vector2(0.0, Geo.cell_h(rows) * .30)
	var foot := Geo.to_screen(flat, rows)
	var calm: bool = Art.reduced_motion
	if effect == "siming-sacrifice":
		var target: Vector2 = event.get("target", Vector2(event.x, event.y))
		var end := Geo.to_screen(target + Vector2(0.0, Geo.cell_h(rows) * .30), rows) - Vector2(0, 60)
		_summon_stream(canvas, foot, end, age, calm)
	elif effect == "siming-arrival":
		var fade := (1.0 - age) * lerpf(.38, 1.0, smoothstep(0.0, .12, age))
		var expansion := .72 if calm else smoothstep(0.0, .83, age)
		var radius := lerpf(23.0, 196.0, expansion)
		var wave := lerpf(26.0, Geo.BOARD_W * .51, expansion)
		column(canvas, foot, lerpf(41, 8, age), minf(float(event.size) * .8, foot.y - 90.0), fade * .67)
		Paint.paint(canvas, Paint.SEAL, foot, Vector2(wave * 2.30, wave * 1.40), 0.0, Color(1.0, .81, .49, fade * .61))
		seal(canvas, foot, radius, fade, 0.0 if calm else age * 1.4)
		seal(canvas, foot, radius * .55, fade * .75, 0.0 if calm else -age * 2.0)
		Paint.paint(canvas, Paint.BURST, foot - Vector2(0, 42 + (0 if calm else age * 73)),
			Vector2(radius * 1.41, radius * .95), 0.0, Color(1, .77, .6, fade * .72))
	elif effect == "siming-volley":
		var eye := Geo.to_screen(Vector2(event.x, event.y))
		var reach := 72.0 if calm else lerpf(37.0, 133.0, age)
		Paint.paint(canvas, Paint.MUZZLE, eye + Vector2(12, 0), Vector2(reach, reach * .65), 0.0,
			Color(1, .77, .48, (1.0 - age) * .66))


static func _summon_stream(canvas: CanvasItem, start: Vector2, end: Vector2, age: float, calm: bool) -> void:
	var climb := smoothstep(.07, .89, age)
	var rise := 22.0 if calm else minf(104.0, 35.0 + start.distance_to(end) * .14)
	var fade := smoothstep(0.0, .11, age) * (1.0 - smoothstep(.70, 1.0, age))
	column(canvas, start, 16.0 * (1.0 - age) + 5.0, rise, fade * .56)
	var curve := PackedVector2Array()
	for i in 7:
		var progress := clampf(climb - float(6 - i) * .038, 0.0, 1.0)
		curve.append(start.lerp(end, progress) - Vector2(0, sin(progress * PI) * rise))
	canvas.draw_polyline(curve, Color(RED, fade * .65), 7.0, true)
	canvas.draw_polyline(curve, Color(GOLD, fade), 2.4, true)
	Paint.paint(canvas, Paint.BURST, curve[6], Vector2(34, 23), 0.0, Color(1, .86, .54, fade))


static func column(canvas: CanvasItem, foot: Vector2, radius: float, height: float, strength: float) -> void:
	var top := foot - Vector2(0.0, maxf(0.0, height))
	var points := PackedVector2Array([foot - Vector2(radius, 0), top - Vector2(radius * .36, 0),
		top + Vector2(radius * .36, 0), foot + Vector2(radius, 0)])
	canvas.draw_polygon(points, PackedColorArray([Color(RED, strength), Color(RED, 0.0),
		Color(GOLD, 0.0), Color(GOLD, strength * .80)]))
	canvas.draw_line(foot - Vector2(0, 4), foot.lerp(top, .69), Color(WHITE_GOLD, strength * .52), 2.4, true)


static func seal(canvas: CanvasItem, foot: Vector2, radius: float, opacity: float, turn: float) -> void:
	if opacity < .025:
		return
	var pulse := .91 + .09 * cos(turn * 2.0)
	Paint.paint(canvas, Paint.SEAL, foot, Vector2(radius * 2.40, radius * 1.68), 0.0,
		Color(1, .93, .75, opacity * pulse))


static func diamond(canvas: CanvasItem, at: Vector2, radius: float, ink: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius * 1.6),
		at + Vector2(radius, 0), at + Vector2(0, radius * 1.6), at + Vector2(-radius, 0)]), ink)


static func banner(canvas: CanvasItem, size: Vector2, stage: float) -> void:
	var fade := 1.0 - smoothstep(.73, 1.0, stage)
	var calm: bool = Art.reduced_motion
	var middle := size.x * .5
	var stripe := PackedVector2Array([Vector2(0, 0),Vector2(middle, 0),Vector2(size.x, 0),
		Vector2(0, size.y),Vector2(middle, size.y),Vector2(size.x, size.y)])
	var ends := Color("#26121000")
	var lacquer := Color("#251518ed")
	canvas.draw_polygon(PackedVector2Array([stripe[0], stripe[1], stripe[4], stripe[3]]),
		PackedColorArray([ends, lacquer, lacquer, ends]))
	canvas.draw_polygon(PackedVector2Array([stripe[1], stripe[2], stripe[5], stripe[4]]),
		PackedColorArray([lacquer, ends, ends, lacquer]))
	for y in [6.0, size.y - 6.0]:
		canvas.draw_line(Vector2(size.x * .10,y),Vector2(size.x * .90,y),Color(RED, .78),3.6,true)
		canvas.draw_line(Vector2(size.x * .18,y),Vector2(size.x * .82,y),Color(GOLD, .84),1.4,true)
		diamond(canvas, Vector2(middle, y), 4.0, GOLD)
	for sign_ in [-1.0, 1.0]:
		var flank := Vector2(middle + sign_ * size.x * .36, size.y * .48)
		for layer in 3:
			var radius := 10.0 + layer * 9.0
			canvas.draw_arc(flank, radius, 0.0, TAU, 22, Color(RED, .58 - layer * .12), 1.4, true)
		diamond(canvas, flank, 10.0, Color(GOLD, .75))
		for i in 7:
			var flicker := 1.0 if calm else .47 + .53 * pow(absf(sin(stage * 12.0 + i * 5.3)), 1.6)
			var offset := Vector2(sign_ * (-3.0 - i * 16.0), sin(i * 2.5) * 38.0)
			diamond(canvas, flank + offset, 1.7 + float(i % 3) * .78, Color(GOLD, fade * flicker * .65))
