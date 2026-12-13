## Local world effects for 焚夜九尾 and 不夜灯尊. Reads simulation state without emitting particles.
extends RefCounted

const Art = preload("res://ui/market_art.gd")
const Seals = preload("res://scripts/siming_visuals.gd")
const Paint = preload("res://scripts/battle_projectile_view.gd")
const Regions = preload("res://scripts/plant_regions.gd")
const Rites = preload("res://scripts/ultimate_rites_view.gd")
const FOX_RED := Color("#eb4b36")
const FOX_PINK := Color("#ff86b6")
const FOX_PC_ROSE := Color("#ec727c")
const FOX_PC_JADE := Color("#abd9b2")
const HONEY := Color("#f9b54d")
const PALE := Color("#fff1bf")
const FOX_BODY_SCALE := .64
const FOX_PC_BODY_SCALE := .57
const FOX_PC_HIP := Vector2(-.270, -.235)
const FOX_PC_ACTOR := "ultimate-cat-stand"
const TAIL_PATH := "res://assets/sprites/animation/ultimate-cat-tail.webp"
const PC_TAIL_PATH := "res://assets/sprites/animation/ultimate-cat-tail-pc.webp"
const PC_TAIL_CELL := Vector2(88.0, 196.0)
const PC_TAIL_PIVOT := .948
const SPIRIT_PATH := "res://assets/sprites/animation/ultimate-cat-spirit-pc.webp"
const SPIRIT_CELL := Vector2(200.0, 88.0)
const MARK_ATLAS_PATH := "res://assets/sprites/animation/fox-mark-atlas.webp"
const MARK_SIZE := Vector2(32.0, 32.0)
const MARK_CELL := Vector2(128.0, 128.0)
const THREAD_BEND := [0.0, 8.0, 13.8564, 16.0, 13.8564, 8.0, 0.0]
static var _tail: Texture2D
static var _pc_tail: Texture2D
static var _spirit: Texture2D
static var _mark_atlas: Texture2D


static func warm_pc() -> void:
	if _pc_tail == null:
		_pc_tail = load(PC_TAIL_PATH)
	if _spirit == null:
		_spirit = load(SPIRIT_PATH)


static func body_scale(desktop: bool) -> float:
	return FOX_PC_BODY_SCALE if desktop else FOX_BODY_SCALE


static func pose(plant: Sim.Plant, clock: float) -> Dictionary:
	var cast_age: float = clock - plant.skill_cast_at
	var action_age: float = clock - plant.action_at
	var fox: bool = plant.type == "ultimate-cat"
	var duration := 1.6 if fox else 1.8
	if cast_age >= 0.0 and cast_age < duration:
		return {"clip": "skill", "frame": cast_age / duration * 3.99}
	var pulse := .40 if fox else .68
	if action_age >= 0.0 and action_age < pulse:
		# Independent tails may strike on consecutive ticks. Keep their shared body pose advancing.
		var action_frame: float = fposmod(clock * 10.0 + plant.phase, 4.0) if fox else action_age / pulse * 3.99
		return {"clip": "action", "frame": action_frame}
	return {"clip": "idle", "frame": clock * (2.4 if fox else 1.74) + plant.phase}


static func ground(canvas: CanvasItem, foot: Vector2, height: float, fox: bool, tier: int, clock: float,
		desktop := false) -> void:
	var turn: float = 0.0 if Art.reduced_motion else clock * .41
	if fox:
		var radius := height * .60
		canvas.draw_set_transform(foot, 0.0, Vector2(1.0, .28))
		for i in 3:
			var angle := turn + float(i) * TAU / 3.0
			canvas.draw_arc(Vector2.ZERO, radius, angle, angle + 1.78, 18,
				Color(FOX_PC_ROSE if desktop else FOX_RED, .43), 2.4, true)
			var node := Vector2.from_angle(angle) * radius
			Seals.diamond(canvas, node, 2.2, Color(FOX_PC_JADE if desktop else HONEY, .70 if desktop else .58))
		canvas.draw_set_transform(Vector2.ZERO)
	else:
		_octagon(canvas, foot, height * .55, .28 + tier * .13, 0.0)
		_octagon(canvas, foot, height * .67, .17 + tier * .07, turn * .30)


static func attached_tails(canvas: CanvasItem, plant: Sim.Plant, foot: Vector2,
		height: float, rows: int, clock: float, tint: Color, desktop: bool, lifted := false) -> void:
	if desktop:
		var count := plant.fox_spirits.size()
		if count == 0 or _pc_tail == null:
			return
		var frame := floori(clock * 15.0 + plant.phase * 2.0)
		for i in count:
			var slot := float(i) / maxf(1.0, count - 1)
			var length := height * (.62 + .44 * sin(slot * PI) + .04 * (i % 2))
			var width := length * lerpf(.42, .32, float(count - 5) / 4.0)
			var root := foot + (FOX_PC_HIP + Vector2(slot * .060, 0)) * height
			var angle := fan_angle(i, count, clock, plant.phase, true)
			var tick := 0 if Art.reduced_motion else posmod(frame + i * 5, 32)
			var region := Rect2(Vector2(tick % 8, tick / 8) * PC_TAIL_CELL, PC_TAIL_CELL)
			canvas.draw_set_transform(root, angle)
			canvas.draw_texture_rect_region(_pc_tail, Rect2(-width * .50, -length * PC_TAIL_PIVOT, width, length),
				region, tint * (Color("#ffded2") if i % 2 == 0 else Color.WHITE))
		canvas.draw_set_transform(Vector2.ZERO)
		return
	for spirit: Dictionary in plant.fox_spirits:
		var flight := 0.0 if lifted else _tail_flight(plant, spirit)
		if flight >= .43:
			continue
		_draw_tail(canvas, plant, spirit, foot, height, rows, clock, flight, tint)


static func spirits(canvas: CanvasItem, sim: Sim, desktop: bool) -> void:
	for plant in sim.plants:
		if plant.dead or plant.type != "ultimate-cat":
			continue
		var height := Regions.height(plant, sim.rows)
		var foot := Vector2.ZERO if desktop else Regions.foot(plant, sim.rows)
		for spirit: Dictionary in plant.fox_spirits:
			var flight := _tail_flight(plant, spirit)
			if desktop:
				_draw_spirit(canvas, spirit, height, sim.rows, sim.time, flight)
			elif flight >= .43:
				_draw_tail(canvas, plant, spirit, foot, height, sim.rows, sim.time, flight, Color.WHITE)


static func fan_angle(index: int, count: int, clock: float, phase: float, standing := false) -> float:
	var slot := float(index) / maxf(1.0, count - 1)
	var sway := 0.0 if Art.reduced_motion else sin(clock * 2.7 + phase + index * .61) * .065
	if standing:
		return lerpf(-1.83, 1.39, slot) + sway * .82
	return lerpf(-1.59, .82, slot) + sway


static func _draw_spirit(canvas: CanvasItem, spirit: Dictionary, height: float, rows: int,
		clock: float, flight: float) -> void:
	if _spirit == null:
		return
	var attacking := not String(spirit.target_uid).is_empty()
	var visibility := maxf(flight, .52 if attacking and bool(spirit.orbit) else .0)
	if visibility <= .01:
		return
	var point: Vector2 = spirit.pos
	var trail: Array = spirit.trail
	var prior: Vector2 = trail[0] if not trail.is_empty() else point - Vector2.RIGHT
	var at := _air_point(point, rows)
	var forward := at - _air_point(prior, rows)
	var flip := -1.0 if forward.x < 0.0 else 1.0
	var turn := clampf((forward * flip).angle(), -.65, .65)
	var tick := 0 if Art.reduced_motion else posmod(floori(clock * 28.0) + int(spirit.id) * 5, 32)
	var region := Rect2(Vector2(tick % 8, tick / 8) * SPIRIT_CELL, SPIRIT_CELL)
	var size := Vector2(1.0, .44) * height * lerpf(.47, .73, visibility)
	canvas.draw_set_transform(at, turn, Vector2(flip, 1.0))
	canvas.draw_texture_rect_region(_spirit, Rect2(Vector2(-.66, -.50) * size, size), region,
		Color(1.0, .97, .94, minf(.97, visibility * 1.67)))
	canvas.draw_set_transform(Vector2.ZERO)


static func _tail_flight(plant: Sim.Plant, spirit: Dictionary) -> float:
	var guard: Vector2 = plant.pos + Vector2(0, -40) + Vector2.from_angle(float(spirit.angle)) * Vector2(37, 21)
	var at: Vector2 = spirit.pos
	return smoothstep(30.0, 116.0, at.distance_to(guard))


static func _draw_tail(canvas: CanvasItem, plant: Sim.Plant, spirit: Dictionary, foot: Vector2, height: float,
		rows: int, clock: float, flight: float, tint: Color) -> void:
	if _tail == null:
		if not ResourceLoader.exists(TAIL_PATH):
			return
		_tail = load(TAIL_PATH)
	var index := int(spirit.id)
	var slot := float(index) / maxf(1.0, plant.fox_spirits.size() - 1)
	var fold := fan_angle(index, plant.fox_spirits.size(), clock, plant.phase)
	var tail_length := height * lerpf(.62 + sin(slot * PI) * .24 + .101 * float(index % 2), .27, flight)
	var angle := fold
	var root := foot + Vector2(-.285 * height + slot * 7.0, -.365 * height)
	if flight > .001:
		var at: Vector2 = spirit.pos
		var trail: Array = spirit.trail
		var prior: Vector2 = trail.back() if not trail.is_empty() else at
		var air := _air_point(at, rows)
		var forward := air - _air_point(prior, rows)
		if forward.length_squared() < 1.0:
			forward = Vector2.from_angle(float(spirit.angle))
		angle = lerp_angle(fold, forward.angle() + PI * .5, flight)
		var crest := air - Vector2.UP.rotated(angle) * tail_length * .77
		root = root.lerp(crest, flight)
	var narrow := clampf(float(plant.fox_spirits.size() - 5) / 4.0, 0.0, 1.0)
	var width := tail_length * lerpf(lerpf(.48, .32, narrow), .70, flight)
	var model := Rect2(Vector2(-width * .50, -tail_length * .978), Vector2(width, tail_length))
	var shade := .90 + .10 * float(index % 2)
	canvas.draw_set_transform(root, angle)
	canvas.draw_texture_rect(_tail, model, false, tint * Color(1, shade, shade * .91, 1))
	canvas.draw_set_transform(Vector2.ZERO)


static func links(canvas: CanvasItem, sim: Sim, desktop := false) -> void:
	if sim.fox_link_pulses.is_empty():
		return
	var points := PackedVector2Array()
	var glow := PackedColorArray()
	var core := PackedColorArray()
	var sparks := PackedVector2Array()
	var sparks_ink := PackedColorArray()
	for pulse: Dictionary in sim.fox_link_pulses:
		var life := maxf(.01, float(pulse.until) - float(pulse.at))
		var progress := clampf((sim.time - float(pulse.at)) / life, 0.0, 1.0)
		var a := _air_point(pulse.from, sim.rows)
		var b := _air_point(pulse.to, sim.rows)
		if a.distance_squared_to(b) <= 1.0:
			continue
		var fade := (1.0 - progress) * .88
		var previous := a
		var outer := Color(FOX_RED, fade * .49)
		var inner := Color(HONEY, fade)
		for step in range(1, THREAD_BEND.size()):
			var at := a.lerp(b, float(step) / 6.0) - Vector2(0.0, THREAD_BEND[step])
			points.append(previous)
			points.append(at)
			glow.append(outer)
			core.append(inner)
			previous = at
		var spark := a.lerp(b, progress) - Vector2(0.0, sin(progress * PI) * 16.0)
		if desktop:
			var axis := (b - a).normalized()
			var wing := axis.orthogonal()
			for side in [-1.0, 1.0]:
				var tip := spark + wing * float(side) * 7.0
				sparks.append(spark - axis * 14.0)
				sparks.append(tip)
				sparks.append(tip)
				sparks.append(spark + axis * 5.5)
				sparks_ink.append(Color(FOX_PINK, fade * .88))
				sparks_ink.append(Color(PALE, fade))
		sparks.append(spark - Vector2(0.0, 4.5))
		sparks.append(spark + Vector2(0.0, 4.5))
		sparks_ink.append(Color(PALE, fade))
	if not points.is_empty():
		canvas.draw_multiline_colors(points, glow, 6.0, true)
		canvas.draw_multiline_colors(points, core, 1.65, true)
		canvas.draw_multiline_colors(sparks, sparks_ink, 2.2, true)


static func mark(canvas: CanvasItem, guest: Sim.Zombie, at: Vector2, clock: float) -> void:
	var charm: bool = guest.charmed_until > clock
	var linked: bool = guest.fox_linked
	if not charm and not linked:
		return
	var center := mark_center(guest, at, clock)
	if charm:
		canvas.draw_circle(center, 14.0, Color(.65, .15, .31, .34), true, -1, true)
		var sigil := PackedVector2Array([center + Vector2(-11, -8), center + Vector2(-3, -4), center + Vector2(0, -6),
			center + Vector2(3, -4), center + Vector2(11, -8), center + Vector2(7, 3), center + Vector2(0, 9), center + Vector2(-7, 3)])
		canvas.draw_colored_polygon(sigil, FOX_PINK)
		canvas.draw_polyline(PackedVector2Array([center + Vector2(-6, -1), center + Vector2(-2, 1),
			center + Vector2(0, 6), center + Vector2(2, 1), center + Vector2(6, -1)]), Color("#662e4c"), 1.7, true)
	elif linked:
		canvas.draw_circle(center, 10.0, Color(FOX_RED, .38), true, -1, true)
		Seals.diamond(canvas, center, 5.0, FOX_RED)
		Seals.diamond(canvas, center, 2.0, HONEY)


static func mark_atlas() -> Texture2D:
	if _mark_atlas == null:
		_mark_atlas = load(MARK_ATLAS_PATH)
	return _mark_atlas


static func mark_region(guest: Sim.Zombie, clock: float) -> Rect2:
	if guest.charmed_until > clock:
		return Rect2(Vector2(MARK_CELL.x, 0.0), MARK_CELL)
	if guest.fox_linked:
		return Rect2(Vector2.ZERO, MARK_CELL)
	return Rect2()


static func mark_center(guest: Sim.Zombie, at: Vector2, clock: float) -> Vector2:
	var bob: float = 0.0 if Art.reduced_motion else 2.5 * sin(clock * 5.0 + guest.phase)
	return at + Vector2(-4.0, bob)


static func magic(canvas: CanvasItem, event: Dictionary, rows: int, age: float, desktop: bool) -> void:
	var effect := String(event.effect)
	var flat := Vector2(event.x, event.y)
	var foot := Geo.to_screen(flat + Vector2(0, Geo.cell_h(rows) * .30), rows)
	var air := _air_point(flat, rows)
	var calm: bool = Art.reduced_motion
	var fade := 1.0 - smoothstep(.19, 1.0, age)
	match effect:
		"fox-sacrifice", "lantern-sacrifice":
			var fox := effect == "fox-sacrifice"
			var target: Vector2 = event.get("target", flat)
			var end := _air_point(target, rows) - Vector2(0.0, 19.0)
			var at := foot.lerp(end, age) - Vector2(0, sin(age * PI) * (31.0 if calm else 73.0))
			var prev := foot.lerp(end, maxf(0.0, age - .14)) - Vector2(0, sin(maxf(0.0, age - .14) * PI) * (31.0 if calm else 73.0))
			var facing := (at - prev).normalized() if at.distance_squared_to(prev) > 1.0 else Vector2.UP
			canvas.draw_line(prev, at, Color(FOX_RED if fox else HONEY, fade * .64), 5.0, true)
			_flame(canvas, at, facing, 16.0, FOX_RED if fox else HONEY, FOX_PINK if fox else PALE, fade)
		"fox-arrival", "fox-cast":
			var span := 58.0 if effect == "fox-cast" else 112.0
			var opening := .65 if calm else smoothstep(.0, .63, age)
			var radius := lerpf(23.0, span, opening)
			canvas.draw_set_transform(foot, 0.0, Vector2(1.0, .32))
			canvas.draw_arc(Vector2.ZERO, radius, 0, TAU, 44, Color(FOX_RED, fade * .75), 3.1, true)
			canvas.draw_arc(Vector2.ZERO, radius * .79, 0, TAU, 44, Color(FOX_PINK, fade * .61), 1.4, true)
			canvas.draw_set_transform(Vector2.ZERO)
			Paint.paint(canvas, Paint.BURST, foot - Vector2(0, 22 + age * 39),
				Vector2(radius * 1.39, radius * 1.13), .15, Color(1, .69, .57, fade * .64))
		"fox-slash":
			var angle := -.9 + age * 1.8
			var radius := 17.0 + age * 20.0
			canvas.draw_arc(air, radius, angle, angle + 1.8, 22, Color(FOX_RED, fade * .66), 6.0, true)
			canvas.draw_arc(air, radius, angle + .12, angle + 1.72, 22, Color(PALE, fade), 2.7, true)
			if desktop:
				Rites.fox_slash(canvas, air, age, fade)
		"fox-detonation":
			var seed := int(flat.x + flat.y) % 7
			var fork := PackedVector2Array([air - Vector2(7, 112), air - Vector2(-19, 84),
				air - Vector2(9, 67), air - Vector2(-8, 46), air - Vector2(11, 31), air])
			canvas.draw_polyline(fork, Color(FOX_RED, fade * .68), 13.0, true)
			canvas.draw_polyline(fork, Color(HONEY, fade), 5.0, true)
			canvas.draw_polyline(fork, Color(PALE, fade * .94), 1.6, true)
			_octagon(canvas, foot, 22.0 + age * (50.0 + seed), fade * .76, 0.0)
			if desktop:
				Rites.fox_detonation(canvas, foot, air, age, fade)
		"lantern-arrival":
			var span := 82.0 if calm else lerpf(22.0, 152.0, smoothstep(.0, .81, age))
			Seals.column(canvas, foot, 28.0 + 12.0 * fade, minf(315.0, foot.y - 44.0), fade * .74)
			_octagon(canvas, foot, span, fade * .82, 0.0)
			_octagon(canvas, foot, span * .77, fade * .58, PI / 8.0)
			for i in 8:
				var theta := i * TAU / 8.0
				var spark := foot + Vector2(cos(theta) * span, sin(theta) * span * .32 - age * (45.0 + i * 8.0))
				Seals.diamond(canvas, spark, 2.3, Color(PALE, fade))


static func _air_point(flat: Vector2, rows: int) -> Vector2:
	return Geo.to_screen(flat, rows) - Vector2(0, 19)


static func _flame(canvas: CanvasItem, at: Vector2, facing: Vector2, size: float,
		surface: Color, core: Color, strength: float) -> void:
	if strength < .015:
		return
	var side := facing.orthogonal() * size * .36
	var crown := at + facing * size * .47
	var tail := at - facing * size * 1.18 + side * .75
	canvas.draw_circle(at, size * .72, Color(surface, strength * .22), true, -1, true)
	var points := PackedVector2Array([tail, at - side, crown, at + side])
	canvas.draw_colored_polygon(points, Color(surface, strength * .93))
	canvas.draw_line(at - facing * size * .38, crown, Color(core, strength), size * .27, true)
	canvas.draw_circle(at, size * .17, Color(PALE, strength), true, -1, true)


static func _octagon(canvas: CanvasItem, foot: Vector2, radius: float, opacity: float, tilt: float) -> void:
	if opacity <= .01:
		return
	var outline := PackedVector2Array()
	for i in 9:
		var ray := Vector2.from_angle(i * TAU / 8.0 + tilt)
		outline.append(foot + ray * radius * Vector2(1.0, .31))
	canvas.draw_polyline(outline, Color(HONEY, opacity * .33), 6.0, true)
	canvas.draw_polyline(outline, Color(PALE, opacity), 1.45, true)
