extends RefCounted

const SIZE := 32
const DOT := 0
const FROST := 1
const INK := 2
const EMBER := 3
const INSTANCE_STRIDE := 12

static var _sheet: ImageTexture
static var _dot: ImageTexture
static var _solid_disc: ArrayMesh
var _batch: MultiMesh
var _used := 0
var _buffer := PackedFloat32Array()
var _bulk := not OS.has_feature("android") and not "--mobile" in OS.get_cmdline_user_args()


static func _load_stamps() -> void:
	if _sheet != null:
		return
	var atlas := Image.create_empty(SIZE * 4, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / (SIZE * 0.5) - Vector2.ONE
			var disc := 1.0 - smoothstep(0.85, 1.0, p.length())
			var cross := minf(absf(p.x), absf(p.y))
			var ink := absf(absf(p.x) - absf(p.y))
			var flare := (p + Vector2(0.0, -0.1)) / Vector2(0.48 + p.y * 0.17, 0.88)
			atlas.set_pixel(x, y, Color(1, 1, 1, disc))
			atlas.set_pixel(x + SIZE, y, Color(1, 1, 1, disc * (1.0 - smoothstep(0.12, 0.27, cross))))
			atlas.set_pixel(x + SIZE * 2, y, Color(1, 1, 1, disc * (1.0 - smoothstep(0.14, 0.33, ink))))
			atlas.set_pixel(x + SIZE * 3, y, Color(1, 1, 1, 1.0 - smoothstep(0.46, 1.0, flare.length())))
	_sheet = ImageTexture.create_from_image(atlas)
	_dot = ImageTexture.create_from_image(atlas.get_region(Rect2i(0, 0, SIZE, SIZE)))


static func paint(canvas: CanvasItem, stamp: int, at: Vector2, size: Vector2, color: Color) -> void:
	_load_stamps()
	var source := Rect2(stamp * SIZE, 0, SIZE, SIZE)
	canvas.draw_texture_rect_region(_sheet, Rect2(at - size * 0.5, size), source, color, false, true)


static func paint_disc(canvas: CanvasItem, at: Vector2, radius: Vector2, color: Color) -> void:
	if _solid_disc == null:
		const SEGMENTS := 64
		var vertices := PackedVector2Array([Vector2.ZERO])
		var indices := PackedInt32Array()
		for i in SEGMENTS:
			vertices.append(Vector2.from_angle(i * TAU / SEGMENTS))
			indices.append_array([0, i + 1, (i + 1) % SEGMENTS + 1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_INDEX] = indices
		_solid_disc = ArrayMesh.new()
		_solid_disc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var transform := Transform2D(Vector2(radius.x, 0), Vector2(0, radius.y), at)
	canvas.draw_mesh(_solid_disc, null, transform, color)


func begin(capacity: int) -> void:
	_used = 0
	if _batch == null:
		_load_stamps()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		_batch = MultiMesh.new()
		_batch.transform_format = MultiMesh.TRANSFORM_2D
		_batch.use_colors = true
		_batch.mesh = quad
	if capacity > _batch.instance_count:
		_batch.instance_count = maxi(32, ceili(float(capacity) / 32.0) * 32)
		if _bulk:
			_buffer.resize(_batch.instance_count * INSTANCE_STRIDE)


func stamp(at: Vector2, size: Vector2, color: Color) -> void:
	if _bulk:
		var first := _used * INSTANCE_STRIDE
		_buffer[first] = size.x
		_buffer[first + 3] = at.x
		_buffer[first + 5] = size.y
		_buffer[first + 7] = at.y
		_buffer[first + 8] = color.r
		_buffer[first + 9] = color.g
		_buffer[first + 10] = color.b
		_buffer[first + 11] = color.a
	else:
		_batch.set_instance_transform_2d(_used, Transform2D(0.0, size, 0.0, at))
		_batch.set_instance_color(_used, color)
	_used += 1


func draw(canvas: CanvasItem) -> void:
	_batch.visible_instance_count = _used
	if _used > 0:
		if _bulk:
			_batch.buffer = _buffer
		canvas.draw_multimesh(_batch, _dot)
