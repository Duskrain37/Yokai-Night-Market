## Painted projectile models share one texture. Sprite sizes do not affect collision.
extends RefCounted

const SHEET = preload("res://assets/sprites/animation/battle-projectiles.webp")
const BATCH_SHADER = preload("res://scripts/battle_projectiles_batch.gdshader")
const CELL := Vector2(112, 80)
const COLUMNS := 8
const SOURCE := {
	"shooter": 0, "wall": 1, "lantern": 2, "umbrella": 3, "cat": 4, "lobber": 5,
	"star": 6, "needle": 7, "firework": 8, "dragon": 9, "sky-kite": 12, "wish-till": 13,
	"vow-toad": 14, "ember-cicada": 15, "year-banyan": 16, "sky-mortar": 17,
	"blank-orchid": 20, "soul-casket": 21, "ultimate-shooter": 22,
	"ultimate-ember": 32, "ultimate-mortar": 33,
}
const LOOK := {
	"dragon_1": 9, "dragon_2": 10, "dragon_3": 11, "kite": 12, "coin": 13, "vow-coin": 14,
	"ember": 15, "banyan-seed": 16, "mortar-shell": 17, "mortar-soul": 17,
	"mortar-heavy": 18, "mortar-fragment": 19, "orchid": 20, "range-echo": 21,
	"siming-homing": 23, "siming-heavy": 24, "reed": 25, "frost-sign": 26, "sign-rain": 27,
	"ember-ult": 32, "mortar-ult": 33, "mortar-ult-heavy": 34, "mortar-ult-mega": 35, "mortar-ult-frag": 36,
}
const WIDTHS := [36, 37, 31, 34, 38, 35, 34, 39, 40, 40, 43, 45, 38, 31, 34,
	36, 33, 48, 62, 27, 34, 41, 43, 50, 62, 35, 39, 37, 64, 64, 64, 64,
	46, 56, 68, 84, 34]
const SEAL := 28
const MUZZLE := 29
const BURST := 30
const INCENSE := 31
const STEERED_KINDS := ["drift", "homing", "star", "area_echo"]
const LOBBED_KINDS := ["lob", "mortar"]
const TUMBLING_MODELS := [1, 13, 14, 15, 16, 19, 36]


class Batch extends MultiMeshInstance2D:
	const STRIDE := 12
	var _buffer := PackedFloat32Array()
	var _used := 0

	func _ready() -> void:
		texture = SHEET
		var card := QuadMesh.new()
		card.size = Vector2.ONE
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_2D
		multimesh.use_custom_data = true
		multimesh.mesh = card
		multimesh.custom_aabb = AABB(Vector3(-160, -160, -1), Vector3(4300, 2600, 2))
		var ink := ShaderMaterial.new()
		ink.shader = BATCH_SHADER
		material = ink
		z_index = 1
		begin(32)
		commit()

	func begin(count: int) -> void:
		_used = 0
		if count > multimesh.instance_count:
			multimesh.instance_count = nearest_po2(count)
			_buffer.resize(multimesh.instance_count * STRIDE)

	func append(placement: Transform2D, model: int, fired: bool, tempered: bool) -> void:
		var start := _used * STRIDE
		# Transform2D in row-major order, followed by the atlas ID and its tint flags.
		_buffer[start] = placement.x.x
		_buffer[start + 1] = placement.y.x
		_buffer[start + 3] = placement.origin.x
		_buffer[start + 4] = placement.x.y
		_buffer[start + 5] = placement.y.y
		_buffer[start + 7] = placement.origin.y
		_buffer[start + 8] = float(model) / 255.0
		_buffer[start + 9] = 1.0 if fired else .50 if tempered else 0.0
		_used += 1

	func commit() -> void:
		if _used > 0:
			multimesh.buffer = _buffer
		multimesh.visible_instance_count = _used


static func model_index(source: String, look: String, kind: String) -> int:
	if LOOK.has(look):
		return LOOK[look]
	return SOURCE.get(source, 4 if kind == "homing" else 5 if kind == "lob" else 0)


static func screen_position(bullet: Sim.Shot) -> Vector2:
	var at: Vector2 = bullet.pos
	if bullet.src != "ultimate-shooter" or (bullet.kind != "drift" and bullet.kind != "homing"):
		return Geo.to_screen(at)
	var edge_y := clampf(at.y, Geo.BOARD_Y, Geo.BOARD_Y + Geo.BOARD_H)
	if at.y == edge_y:
		return Geo.to_screen(at)
	# Keep the inside projection for collision alignment. Past the top or bottom
	# of the board, continue its tangent instead of pinning the shot to the rim.
	var outside_y := at.y - edge_y
	var direction: Vector2 = bullet.dir
	var rise: float = (Geo.STAGE_NEAR_Y - Geo.STAGE_FAR_Y) / Geo.BOARD_H
	if absf(direction.y) < 0.001:
		return Geo.to_screen(Vector2(at.x, edge_y)) + Vector2(0, outside_y * rise)
	var horizontal := direction.x * outside_y / direction.y
	var edge_x := at.x - horizontal
	var depth := (edge_y - Geo.BOARD_Y) / Geo.BOARD_H
	var edge_half := Geo.half_width_at_depth(depth)
	var width_slope: float = (Geo.STAGE_NEAR_HALF_W - Geo.STAGE_FAR_HALF_W) / Geo.BOARD_H
	var normalized_x := 2.0 * (edge_x - Geo.BOARD_X) / Geo.BOARD_W - 1.0
	var projected_x := horizontal * 2.0 * edge_half / Geo.BOARD_W + normalized_x * width_slope * outside_y
	return Geo.to_screen(Vector2(edge_x, edge_y)) + Vector2(projected_x, outside_y * rise)


static func region(index: int) -> Rect2:
	return Rect2(Vector2(index % COLUMNS, index / COLUMNS) * CELL, CELL)


static func paint(canvas: CanvasItem, index: int, at: Vector2, span: Vector2,
		angle: float = 0.0, color: Color = Color.WHITE) -> void:
	if absf(angle) <= .001:
		canvas.draw_texture_rect_region(SHEET, Rect2(at - span * .5, span), region(index), color, false, true)
	else:
		canvas.draw_set_transform(at, angle)
		canvas.draw_texture_rect_region(SHEET, Rect2(-span * .5, span), region(index), color, false, true)
		canvas.draw_set_transform(Vector2.ZERO)


static func placement(bullet: Sim.Shot, model: int, at: Vector2, clock: float, calm: bool) -> Transform2D:
	var angle := 0.0
	if bullet.kind in STEERED_KINDS and bullet.dir.length_squared() > .01:
		angle = atan2(bullet.dir.y, bullet.dir.x)
	elif bullet.kind in LOBBED_KINDS:
		var progress := clampf(bullet.t / maxf(.001, bullet.flight), 0, 1)
		var velocity: Vector2 = Vector2(bullet.tx, bullet.ty) - bullet.start + Vector2(0, (progress * 2.0 - 1.0) * 432.0)
		angle = velocity.angle() if model != 5 else sin(progress * PI) * .26
	elif model == 25:
		angle = PI
	if not calm:
		if model in TUMBLING_MODELS:
			angle += .45 * sin(clock * (15.8 + model * .14) + bullet.pos.x * .023)
		elif model == 6:
			angle += fposmod(clock * 5.3, TAU)
	var width := float(WIDTHS[model]) * (1.15 if bullet.big and model != 24 else 1.0)
	return Transform2D(angle, Vector2(width, width * CELL.y / CELL.x), 0.0, at)
