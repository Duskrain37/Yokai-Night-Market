## World visual effects for 曜夜金蝉 and 鸣霄神炮. Reads simulation state cleanly without emitting particles.
extends RefCounted

const Art = preload("res://ui/market_art.gd")
const Seals = preload("res://scripts/siming_visuals.gd")
const Paint = preload("res://scripts/battle_projectile_view.gd")

const EMBER_GOLD := Color("#ffaa3b")
const EMBER_CORE := Color("#fff2b8")
const EMBER_RED := Color("#e85d35")
const MORTAR_BRONZE := Color("#d98448")
const MORTAR_JADE := Color("#8ed6ba")
const MORTAR_CRIMSON := Color("#eb4b36")


static func pose(plant: Sim.Plant, clock: float) -> Dictionary:
	var cast_age: float = clock - plant.skill_cast_at
	var action_age: float = clock - plant.action_at
	if plant.type == "ultimate-ember":
		if plant.ember_ready_at >= 0.0:
			return {"clip": "reload", "frame": clock * 3.0 + plant.phase}
		if plant.ember_flare_at >= 0.0 or (cast_age >= 0.0 and cast_age < 1.6):
			var span := fposmod(maxf(0.0, cast_age) / 0.8 * 3.99, 4.0)
			return {"clip": "skill", "frame": span}
		if action_age >= 0.0 and action_age < 0.44:
			return {"clip": "action", "frame": action_age / 0.44 * 3.99}
		return {"clip": "idle", "frame": clock * 2.5 + plant.phase}
	if plant.mortar_salvo_heavy or plant.mortar_mega_at >= 0.0 or (cast_age >= 0.0 and cast_age < 1.8):
		return {"clip": "skill", "frame": fposmod(clock * 3.2 + plant.phase, 4.0)}
	if action_age >= 0.0 and action_age < 0.56:
		return {"clip": "action", "frame": action_age / 0.56 * 3.99}
	return {"clip": "idle", "frame": clock * 1.9 + plant.phase}


static func ground(canvas: CanvasItem, plant: Sim.Plant, foot: Vector2, height: float, clock: float) -> void:
	var turn: float = 0.0 if Art.reduced_motion else clock * 0.38
	if plant.type == "ultimate-ember":
		var overdrive := clock < plant.ember_overdrive_until
		var radius := height * (0.64 if overdrive else 0.54)
		canvas.draw_set_transform(foot, 0.0, Vector2(1.0, 0.30))
		for i in 3:
			var angle := turn + float(i) * TAU / 3.0
			canvas.draw_arc(Vector2.ZERO, radius, angle, angle + 1.55, 18,
				Color(EMBER_GOLD if not overdrive else EMBER_CORE, 0.55 if overdrive else 0.36), 2.3, true)
			var pt := Vector2.from_angle(angle) * radius
			Seals.diamond(canvas, pt, 2.4 if overdrive else 1.8, Color(EMBER_CORE, 0.72))
		if overdrive:
			canvas.draw_arc(Vector2.ZERO, radius * 1.18, -turn * 1.5, -turn * 1.5 + TAU * 0.85, 28,
				Color(EMBER_RED, 0.46), 3.0, true)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	var r := height * 0.58
	var outline := PackedVector2Array()
	for i in 9:
		var a := float(i) * TAU / 8.0 + turn * 0.25
		outline.append(foot + Vector2.from_angle(a) * r * Vector2(1.0, 0.30))
	canvas.draw_polyline(outline, Color(MORTAR_BRONZE, 0.38), 3.2, true)
	canvas.draw_polyline(outline, Color(MORTAR_JADE, 0.45), 1.4, true)
	var charge := clampf(plant.charge, 0.0, 1.0)
	if charge > 0.05:
		canvas.draw_set_transform(foot, 0.0, Vector2(1.0, 0.30))
		canvas.draw_arc(Vector2.ZERO, r * 0.82, -PI * 0.5, -PI * 0.5 + TAU * charge, 24,
			Color(EMBER_GOLD, 0.62 * charge), 2.4, true)
		canvas.draw_set_transform(Vector2.ZERO)


static func overlay(canvas: CanvasItem, plant: Sim.Plant, foot: Vector2, height: float, clock: float) -> void:
	if plant.type == "ultimate-ember" and plant.ember_ready_at >= 0.0:
		var dome := foot + Vector2(0.0, -height * 0.46)
		var pulse := 0.86 + 0.14 * (0.5 + 0.5 * sin(clock * 6.0 + plant.phase))
		canvas.draw_circle(dome, height * 0.48, Color(EMBER_GOLD, 0.16 * pulse), true, -1, true)
		canvas.draw_arc(dome, height * 0.49, 0.0, TAU, 32, Color(EMBER_CORE, 0.58 * pulse), 2.2, true)
		for i in 4:
			var a := (0.0 if Art.reduced_motion else clock * 1.6) + float(i) * TAU / 4.0
			canvas.draw_arc(dome, height * 0.56, a, a + 0.85, 14, Color(EMBER_RED, 0.48 * pulse), 2.0, true)


static func scorch_grounds(canvas: CanvasItem, sim: Sim) -> void:
	for g: Dictionary in sim.grounds:
		if String(g.get("kind", "")) != "mortar_scorch":
			continue
		var life := float(g.get("life", 0.0))
		if life <= 0.0:
			continue
		var fade := clampf(life / 0.65, 0.0, 1.0)
		var pos := Vector2(g.get("pos", Vector2.ZERO))
		var center := Geo.to_screen(pos, sim.rows)
		var radius := float(g.get("radius", Geo.CELL_W * 1.3))
		var mega := radius >= Geo.CELL_W * 1.8
		canvas.draw_set_transform(center, 0.0, Vector2(1.0, 0.36))
		canvas.draw_circle(Vector2.ZERO, radius, Color(0.24, 0.07, 0.04, 0.32 * fade), true, -1, true)
		canvas.draw_circle(Vector2.ZERO, radius * 0.72, Color(0.85, 0.34, 0.12, (0.26 if mega else 0.18) * fade), true, -1, true)
		canvas.draw_arc(Vector2.ZERO, radius * 0.96, 0.0, TAU, 32, Color(EMBER_GOLD, (0.65 if mega else 0.48) * fade), 2.4, true)
		var crack_spin := 0.0 if Art.reduced_motion else sim.time * 1.4
		for i in (6 if mega else 4):
			var a := crack_spin + float(i) * TAU / (6.0 if mega else 4.0)
			var p1 := Vector2.from_angle(a) * (radius * 0.25)
			var p2 := Vector2.from_angle(a + 0.18) * (radius * 0.88)
			canvas.draw_line(p1, p2, Color(EMBER_CORE, 0.52 * fade), 1.8, true)
		canvas.draw_set_transform(Vector2.ZERO)


static func reveal_mark(canvas: CanvasItem, guest: Sim.Zombie, at: Vector2, clock: float) -> void:
	if guest.revealed_tier < 4 or not guest.alive():
		return
	var shift := Vector2(18.0, 0.0) if (guest.fox_linked or guest.charmed_until > clock) else Vector2.ZERO
	var bob := 0.0 if Art.reduced_motion else 2.0 * sin(clock * 4.5 + guest.phase)
	var center := at + shift + Vector2(0.0, bob)
	canvas.draw_circle(center, 10.5, Color(0.20, 0.11, 0.05, 0.76), true, -1, true)
	canvas.draw_arc(center, 10.5, 0.0, TAU, 20, Color(EMBER_GOLD, 0.92), 1.5, true)
	var eye := PackedVector2Array([
		center + Vector2(-7.5, 0.0), center + Vector2(0.0, -4.6),
		center + Vector2(7.5, 0.0), center + Vector2(0.0, 4.6),
	])
	canvas.draw_colored_polygon(eye, Color(EMBER_GOLD, 0.95))
	canvas.draw_circle(center, 2.5, Color(EMBER_CORE, 0.98), true, -1, true)


static func magic(canvas: CanvasItem, event: Dictionary, rows: int, age: float) -> void:
	var effect := String(event.effect)
	var flat := Vector2(event.x, event.y)
	var foot := Geo.to_screen(flat + Vector2(0.0, Geo.cell_h(rows) * 0.30), rows)
	var air := Geo.to_screen(flat, rows) - Vector2(0.0, 20.0)
	var calm: bool = Art.reduced_motion
	var fade := 1.0 - smoothstep(0.18, 1.0, age)
	match effect:
		"ember-sacrifice", "mortar-sacrifice":
			var target: Vector2 = event.get("target", flat)
			var end := Geo.to_screen(target, rows) - Vector2(0.0, 19.0)
			var at := foot.lerp(end, age) - Vector2(0.0, sin(age * PI) * (28.0 if calm else 68.0))
			var prev := foot.lerp(end, maxf(0.0, age - 0.14)) - Vector2(0.0, sin(maxf(0.0, age - 0.14) * PI) * (28.0 if calm else 68.0))
			var col := EMBER_GOLD if effect == "ember-sacrifice" else MORTAR_CRIMSON
			canvas.draw_line(prev, at, Color(col, fade * 0.72), 4.6, true)
			canvas.draw_circle(at, 8.0, Color(EMBER_CORE, fade * 0.9), true, -1, true)
		"ember-arrival", "mortar-arrival":
			var accent := EMBER_GOLD if effect == "ember-arrival" else MORTAR_BRONZE
			var span := 84.0 if calm else lerpf(24.0, 148.0, smoothstep(0.0, 0.78, age))
			Seals.column(canvas, foot, 26.0 + 12.0 * fade, minf(310.0, foot.y - 40.0), fade * 0.76)
			canvas.draw_set_transform(foot, 0.0, Vector2(1.0, 0.32))
			canvas.draw_arc(Vector2.ZERO, span, 0.0, TAU, 40, Color(accent, fade * 0.85), 3.4, true)
			canvas.draw_arc(Vector2.ZERO, span * 0.74, 0.0, TAU, 36, Color(EMBER_CORE, fade * 0.65), 1.8, true)
			canvas.draw_set_transform(Vector2.ZERO)
		"ember-molt":
			var radius := lerpf(32.0, float(event.get("size", 210.0)) * 0.72, smoothstep(0.0, 0.7, age))
			canvas.draw_circle(air, radius, Color(EMBER_RED, fade * 0.24), true, -1, true)
			canvas.draw_arc(air, radius, 0.0, TAU, 36, Color(EMBER_GOLD, fade * 0.85), 4.5, true)
			canvas.draw_arc(air, radius * 0.68, 0.0, TAU, 28, Color(EMBER_CORE, fade * 0.72), 2.0, true)
		"ember-shatter":
			var radius := lerpf(20.0, float(event.get("size", 130.0)) * 0.72, age)
			canvas.draw_arc(air, radius, 0.0, TAU, 28, Color(EMBER_GOLD, fade * 0.90), 3.5, true)
			for i in 8:
				var a := float(i) * TAU / 8.0 + age * 1.4
				var pt := air + Vector2.from_angle(a) * radius * 0.92
				Seals.diamond(canvas, pt, 3.2, Color(EMBER_CORE, fade))
		"ember-flare-rise":
			var h := age * 210.0
			canvas.draw_line(foot, foot - Vector2(0.0, h), Color(EMBER_GOLD, fade * 0.82), 5.0, true)
			canvas.draw_circle(foot - Vector2(0.0, h), 14.0, Color(EMBER_CORE, fade * 0.92), true, -1, true)
		"ember-flare-burst":
			var center := Vector2(800.0, 290.0)
			canvas.draw_circle(center, 180.0 + age * 460.0, Color(EMBER_GOLD, fade * 0.16), true, -1, true)
			canvas.draw_arc(center, 140.0 + age * 480.0, 0.0, TAU, 48, Color(EMBER_CORE, fade * 0.65), 4.5, true)
		"ember-flare-stun":
			var radius := lerpf(16.0, 56.0, smoothstep(0.0, 0.45, age))
			canvas.draw_circle(air, radius * 0.55, Color(EMBER_GOLD, fade * 0.22), true, -1, true)
			canvas.draw_arc(air, radius, 0.0, TAU, 24, Color(EMBER_CORE, fade * 0.72), 2.0, true)
		"mortar-mega-lock":
			var span := lerpf(Geo.CELL_W * 2.5, Geo.CELL_W * 1.85, age)
			canvas.draw_set_transform(Geo.to_screen(flat, rows), 0.0, Vector2(1.0, 0.34))
			canvas.draw_arc(Vector2.ZERO, span, 0.0, TAU, 44, Color(MORTAR_CRIMSON, 0.75 + 0.2 * fade), 4.0, true)
			canvas.draw_arc(Vector2.ZERO, span * 0.74, age * 4.0, age * 4.0 + TAU * 0.85, 36, Color(EMBER_GOLD, 0.88), 2.5, true)
			canvas.draw_set_transform(Vector2.ZERO)
		"mortar-ult-blast", "mortar-mega-blast":
			var mega := effect == "mortar-mega-blast"
			var max_r := float(event.get("size", 320.0)) * (0.68 if mega else 0.56)
			var radius := lerpf(24.0, max_r, smoothstep(0.0, 0.55, age))
			if mega:
				Seals.column(canvas, Geo.to_screen(flat, rows), 42.0 * fade + 16.0, 340.0, fade * 0.82)
			canvas.draw_circle(air, radius * 0.8, Color(EMBER_RED if mega else EMBER_GOLD, fade * 0.24), true, -1, true)
			canvas.draw_arc(air, radius, 0.0, TAU, 44, Color(EMBER_CORE if mega else EMBER_GOLD, fade * 0.88), 6.0 if mega else 4.0, true)
