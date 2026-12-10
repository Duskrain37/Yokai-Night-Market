extends Control
## Shared by the desktop and touch HUD, behind all interactive controls.

const SHADER = preload("res://ui/lantern_realm_glow.gdshader")
const TITLES := ["", "一境 · 华灯初上", "二境 · 夜市如昼", "三境 · 不夜天城"]
const GOLD := Color("#ffd287")
const RED := Color("#e8774f")
var game
var _material: ShaderMaterial
var _clock := 0.0
var _tier := 0
var _dawn := false
var _change := 0.0
var _warning := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lights := ColorRect.new()
	lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lights.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lights.show_behind_parent = true
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	lights.material = _material
	add_child(lights)
	hide()


func _process(_dt: float) -> void:
	var sim: Sim = game.sim
	if sim == null:
		hide()
		return
	_tier = clampi(sim.lantern_realm_tier, 0, 3)
	_dawn = sim.is_dawn_active()
	visible = _tier > 0 or _dawn
	if not visible:
		return
	_clock = 0.0 if MarketArt.reduced_motion else sim.time
	_change = clampf(1.0 - (sim.time - sim.lantern_realm_changed_at) / 1.10, 0.0, 1.0)
	_warning = maxf(sim.lantern_below_2_t, sim.lantern_below_3_t)
	_material.set_shader_parameter("realm", float(_tier))
	_material.set_shader_parameter("dawn", float(_dawn))
	_material.set_shader_parameter("clock_seconds", _clock)
	_material.set_shader_parameter("changing", 0.0 if MarketArt.reduced_motion else _change)
	_material.set_shader_parameter("warning", 1.0 if _warning >= 5.0 else 0.0)
	queue_redraw()


func _draw() -> void:
	if _tier > 0:
		var scale_px := minf(size.x / 1600.0, size.y / 900.0)
		for i in 4:
			_corner(i, scale_px)
		_sparks(scale_px)
		if _tier >= 2:
			_border_strands(scale_px)
		if _change > 0.0 or _warning >= 5.0:
			_stamp(scale_px)
	if _dawn:
		_draw_dawn_inscription()


func _corner(index: int, radius_scale: float) -> void:
	var directions := [Vector2.ONE, Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	var corners := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var sign_vector: Vector2 = directions[index]
	var base: Vector2 = corners[index]
	var color := Color(GOLD, .57 + _tier * .11)
	var margin := 20.0 * radius_scale
	var anchor := base + sign_vector * Vector2(margin, margin)
	var ornament := PackedVector2Array()
	for point in [Vector2(0, 69), Vector2(0, 12), Vector2(12, 0), Vector2(89, 0),
			Vector2(74, 11), Vector2(31, 11), Vector2(11, 29), Vector2(11, 55)]:
		ornament.append(anchor + point * sign_vector * radius_scale)
	draw_polyline(ornament, color, 1.45 * radius_scale, true)
	var center := anchor + Vector2(35, 33) * sign_vector * radius_scale
	var rays := 8 if _tier == 3 else 4
	var ring := PackedVector2Array()
	var rotation := _clock * .36 + index * .7 if _tier == 3 else PI * .25
	for i in rays + 1:
		ring.append(center + Vector2.from_angle(rotation + float(i) * TAU / rays) * radius_scale * 19)
	draw_polyline(ring, Color(RED, .65), 2.0 * radius_scale, true)
	draw_arc(center, 11.0 * radius_scale, 0, TAU, 24, color, radius_scale, true)
	draw_circle(center, 2.8 * radius_scale, GOLD, true, -1, true)


func _sparks(scale_px: float) -> void:
	for i in [0, 14, 32, 56][_tier]:
		var age := fposmod(i * .618 + _clock * (.07 + float(i % 4) * .025), 1.0)
		var along := fposmod(i * .381966, 1.0)
		var x := (.024 + .068 * along) * size.x
		if i % 2 == 1:
			x = size.x - x
		var y := (1.0 - age) * size.y if _tier >= 2 else (1.0 - age * .19) * size.y
		if _tier == 1 and i % 4 < 2:
			y = size.y - y
		var alpha := sin(age * PI) * (.44 + .13 * _tier)
		var radius := (1.4 + .73 * float(i % 3)) * scale_px
		var foot := Vector2(x + sin(_clock * 1.2 + i) * 7.0 * scale_px, y)
		var hue := GOLD if i % 3 != 0 else RED
		draw_circle(foot, radius, Color(hue, alpha), true, -1, true)
		if _tier == 3 and i % 6 == 0:
			draw_line(foot - Vector2(radius * 2.4, 0), foot + Vector2(radius * 2.4, 0), Color(hue, alpha), 1.0, true)
			draw_line(foot - Vector2(0, radius * 2.8), foot + Vector2(0, radius * 2.8), Color(hue, alpha), 1.0, true)


func _border_strands(scale_px: float) -> void:
	var inset := 7.9 * scale_px
	var track := Rect2(inset, inset, size.x - inset * 2.0, size.y - inset * 2.0)
	for i in 42:
		var point := _rim_point(track, i / 42.0)
		var strength := .34 + .36 * (.5 + .5 * sin(_clock * 2.2 + i * 2.4))
		draw_circle(point, (2.7 if i % 3 == 0 else 1.65) * scale_px, Color(GOLD, strength), true, -1, true)
	if _tier == 3:
		for i in 16:
			var point := _rim_point(track.grow(-6 * scale_px), i / 16.0)
			draw_arc(point, 5.0 * scale_px, PI * .13, PI * 1.16, 12, Color(GOLD, .48), 1.15, true)
	var pace := fposmod(_clock * .085, 1.0)
	for i in 11:
		var path_point := _rim_point(track, fposmod(pace - i * .002, 1.0))
		draw_circle(path_point, (6.2 - .4 * i) * scale_px,
			Color(GOLD, (.68 - .055 * i) * (1.0 if _tier == 3 else .58)), true, -1, true)


func _rim_point(track: Rect2, phase: float) -> Vector2:
	var length_px := 2.0 * (track.size.x + track.size.y)
	var travel := clampf(phase, 0, 1) * length_px
	if travel < track.size.x:
		return track.position + Vector2(travel, 0)
	travel -= track.size.x
	if travel < track.size.y:
		return Vector2(track.end.x, track.position.y + travel)
	travel -= track.size.y
	if travel < track.size.x:
		return track.end - Vector2(travel, 0)
	return Vector2(track.position.x, track.end.y - (travel - track.size.x))


func _stamp(scale_px: float) -> void:
	var text: String = TITLES[_tier]
	var alpha := minf(1.0, _change * 2.2)
	if _warning >= 5.0:
		text = "降境将至 · 余 %.1f 秒" % maxf(0.0, 8.0 - _warning)
		alpha = .83
	var center := Vector2(size.x * .5, size.y * (.32 if game.mobile or game.sim.boss != null or not game.sim.banner.is_empty() else .18))
	var plate := Rect2(center.x - 136 * scale_px, center.y - 17 * scale_px, 272 * scale_px, 34 * scale_px)
	Ui.draw_plate(self, plate, Color(.14, .066, .037, .82 * alpha), Color(GOLD, .77 * alpha), 10, 1)
	draw_string(Ui.display_font(), plate.position + Vector2(0, 24 * scale_px), text,
		HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, maxi(16, roundi(20 * scale_px)), Color(GOLD, alpha))


func _draw_dawn_inscription() -> void:
	var position := Vector2(size.x - (156 if game.mobile else 198), size.y - (128 if game.mobile else 63))
	var text := "天明八折 · %.1f 秒" % maxf(0.0, game.sim.dawn_until - game.sim.time)
	var area := Rect2(position - Vector2(103, 0), Vector2(206, 31))
	Ui.draw_plate(self, area, Color("#312014"), Color("#dba764"), 7, 1)
	draw_string(Ui.medium_font(), area.position + Vector2(0, 22), text, HORIZONTAL_ALIGNMENT_CENTER,
		area.size.x, Ui.font_size(16), Color("#fff0c9"))
