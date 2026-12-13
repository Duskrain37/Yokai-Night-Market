## Desktop spell ornaments. Each stamp reuses one texture and changes no battle state.
extends RefCounted

const Art = preload("res://ui/market_art.gd")
const PATH := "res://assets/sprites/animation/ultimate-rites-pc.webp"
const CELL := Vector2(256, 256)
const SIMING_RING := 0
const FOX_RING := 1
const LANTERN_RING := 2
const FORTUNE_SLIP := 3
const FOX_BLOSSOM := 4
const DAWN_LIGHT := 5
const GUARDIAN_DOME := 6
const SPARK := 7
static var _sheet: Texture2D


static func warm_pc() -> void:
	if _sheet == null:
		_sheet = load(PATH)


static func stamp(canvas: CanvasItem, index: int, at: Vector2, span: Vector2, strength: float,
		turn := 0.0, color := Color.WHITE) -> void:
	if _sheet == null or strength <= .014:
		return
	var source := Rect2(Vector2(index % 4, index / 4) * CELL, CELL)
	var tint := Color(color, clampf(strength, 0.0, 1.0))
	if is_zero_approx(turn):
		canvas.draw_texture_rect_region(_sheet, Rect2(at - span * .5, span), source, tint)
	else:
		canvas.draw_set_transform(at, turn)
		canvas.draw_texture_rect_region(_sheet, Rect2(-span * .5, span), source, tint)
		canvas.draw_set_transform(Vector2.ZERO)


static func siming_cast(canvas: CanvasItem, foot: Vector2, height: float, age: float) -> void:
	if age < 0.0 or age >= 2.2:
		return
	var strength := smoothstep(0.0, .18, age) * (1.0 - smoothstep(1.78, 2.2, age))
	var calm: bool = Art.reduced_motion
	var motion := .32 if calm else age
	var reach := height * lerpf(.78, 1.40, smoothstep(0.0, .45, motion))
	stamp(canvas, SIMING_RING, foot, Vector2(1.96, .72) * reach, strength * .86)
	stamp(canvas, DAWN_LIGHT, foot + Vector2(0, -1.04 * height), Vector2(1.22, .81) * height,
		strength * .63, motion * -.42, Color("#ffba76"))
	for i in 10:
		var turn := motion * 2.7 + i * TAU / 10.0
		var at := foot + Vector2(cos(turn) * reach * .72, sin(turn) * reach * .28 - height * (.47 + .25 * (i % 3)))
		var near := .64 + sin(turn) * .24
		stamp(canvas, FORTUNE_SLIP, at, Vector2.ONE * height * near, strength * (.62 + .19 * sin(turn)), cos(turn) * .42)
		stamp(canvas, SPARK, at - Vector2(0, height * .20), Vector2.ONE * height * .16, strength * .62)


static func fox_array(canvas: CanvasItem, foot: Vector2, height: float, age: float, remaining: float) -> void:
	if remaining <= 0.0:
		return
	var calm: bool = Art.reduced_motion
	var motion := .48 if calm else age
	var strength := minf(smoothstep(0.0, .26, age), smoothstep(0.0, .45, remaining))
	var radius := height * (1.42 + .08 * sin(motion * 4.4))
	stamp(canvas, FOX_RING, foot, Vector2(2.0, .70) * radius, strength * .82)
	stamp(canvas, FOX_RING, foot - Vector2(0, 12), Vector2(1.47, .45) * radius, strength * .35, 0.0, Color("#ffc489"))
	var bloom := foot - Vector2(0, height * 1.08)
	var crest := strength * (.34 + .38 * (1.0 - smoothstep(.30, 1.25, age)))
	stamp(canvas, FOX_BLOSSOM, bloom, Vector2.ONE * height * 1.46, crest, motion * -.30)
	for i in 7:
		var angle := motion * 1.7 + i * TAU / 7.0
		var at := foot + Vector2(cos(angle) * radius * .70,
			sin(angle) * radius * .21 - height * (.20 + .28 * (i % 3)))
		stamp(canvas, SPARK, at, Vector2.ONE * height * .23, strength * .74, angle, Color("#ffa995"))


static func fox_detonation(canvas: CanvasItem, foot: Vector2, air: Vector2, age: float, strength: float) -> void:
	var motion := .38 if Art.reduced_motion else age
	var size := lerpf(45.0, 132.0, smoothstep(.0, .69, motion))
	stamp(canvas, FOX_BLOSSOM, air - Vector2(0, 18 + motion * 28), Vector2.ONE * size * 1.38,
		strength * .75, motion * .95)
	stamp(canvas, FOX_RING, foot, Vector2(1.9, .74) * size, strength * .52)
	stamp(canvas, SPARK, air - Vector2(0, 43), Vector2(.93, 1.67) * size,
		strength * (1.0 - smoothstep(.07, .29, age)))


static func fox_slash(canvas: CanvasItem, at: Vector2, age: float, strength: float) -> void:
	var motion := .35 if Art.reduced_motion else age
	var edge := Vector2.from_angle(motion * 2.25 - .52)
	stamp(canvas, SPARK, at + edge * (15.0 + motion * 10.0), Vector2(18.0, 47.0),
		strength * .90, edge.angle() + PI * .41, Color("#ffb088"))


static func lantern_dawn(canvas: CanvasItem, at: Vector2, age: float) -> void:
	var motion := .47 if Art.reduced_motion else age
	var strength := smoothstep(0.0, .09, age) * (1.0 - smoothstep(.56, 1.0, age))
	var span := lerpf(104.0, 377.0, smoothstep(0.0, .84, motion))
	stamp(canvas, LANTERN_RING, at + Vector2(0, 20), Vector2(1.65, .62) * span, strength * .91)
	stamp(canvas, LANTERN_RING, at + Vector2(0, 11), Vector2(1.21, .40) * span, strength * .56)
	stamp(canvas, DAWN_LIGHT, at - Vector2(0, 54 + 36 * motion), Vector2(1.0, .92) * span,
		strength * .77, motion * .85)
	stamp(canvas, SPARK, at - Vector2(0, 76), Vector2(.57, 1.18) * span, strength * (1.0 - motion) * .69)
	for i in 12:
		var angle := i * TAU / 12.0 + motion * .52
		var at_spark := at + Vector2(cos(angle) * span * .61, sin(angle) * span * .16 - motion * (50.0 + float(i % 4) * 27.0))
		stamp(canvas, SPARK, at_spark, Vector2.ONE * (14 + i % 3 * 6), strength * .84, angle)


static func lantern_guard(canvas: CanvasItem, foot: Vector2, radius: float, opacity: float) -> void:
	var size := Vector2.ONE * radius * 2.40
	stamp(canvas, GUARDIAN_DOME, foot - Vector2(0, size.y * .37), size, opacity * .76)
