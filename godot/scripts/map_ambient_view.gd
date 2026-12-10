## Targeted environment plates aligned to the painted map. The unchanged base is shared.
extends RefCounted

const MANIFEST := "res://data/map_ambient.json"
const AUTHOR_SIZE := Vector2(640.0, 360.0)
const FLOW_NAMES := {0: "canals-calm", 1: "canals-forward", -1: "canals-reverse"}
const Art = preload("res://ui/market_art.gd")

static var _catalog: Dictionary = {}
var _layers: Array = []
var _textures: Dictionary = {}
var _map_key := ""
var _previous_flow := 0
var _flow := 0
var _flow_at := -2.0


static func _layers_for(key: String) -> Array:
	if _catalog.is_empty() and FileAccess.file_exists(MANIFEST):
		var content = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if content is Dictionary:
			_catalog = content
	return _catalog.get(key, [])


static func resource_paths(key: String) -> Array[String]:
	var paths: Array[String] = []
	for layer in _layers_for(key):
		paths.append("res://" + String(layer.file))
	return paths


func warm(key: String) -> void:
	_map_key = key
	_layers = _layers_for(key)
	_textures.clear()
	_flow = 0
	_previous_flow = 0
	_flow_at = -2.0
	for layer in _layers:
		var path := "res://" + String(layer.file)
		if ResourceLoader.exists(path):
			_textures[layer.name] = load(path)


func draw(canvas: CanvasItem, sim: Sim, clock: float) -> void:
	var active_flow := clampi(int(sim.shore.state.get("flow", 0)), -1, 1)
	if active_flow != _flow:
		_previous_flow = _flow
		_flow = active_flow
		_flow_at = clock
	var flow_blend := smoothstep(0.0, .38, clock - _flow_at)
	var scale := Geo.canvas_size / AUTHOR_SIZE
	var lifts: Dictionary = sim.chapter.lift_state(sim.time) if _map_key == "day6" else {}
	for layer in _layers:
		var name := String(layer.name)
		var opacity := 1.0
		if name.begins_with("canals-"):
			if name == FLOW_NAMES[_flow]:
				opacity = flow_blend
			elif name == FLOW_NAMES[_previous_flow]:
				opacity = 1.0 - flow_blend
			else:
				continue
		elif name.begins_with("cloud-"):
			var height := float(lifts.a if name.begins_with("cloud-far-") else lifts.b)
			opacity = height if name.ends_with("-raised") else 1.0 - height
		var texture: Texture2D = _textures.get(name)
		if texture == null or opacity <= .005:
			continue
		var rect: Array = layer.rect
		var size := Vector2(rect[2], rect[3])
		var dest := Rect2(Vector2(rect[0], rect[1]) * scale, size * scale)
		var total := int(layer.frames)
		var columns := int(layer.columns)
		var sample := fposmod(clock / float(layer.seconds), 1.0) * total if not Art.reduced_motion else 0.0
		var index := floori(sample)
		var mix_ := fmod(sample, 1.0)
		_draw_frame(canvas, texture, dest, size, columns, index, opacity * (1.0 - mix_))
		if mix_ > .04:
			_draw_frame(canvas, texture, dest, size, columns, (index + 1) % total, opacity * mix_)


func _draw_frame(canvas: CanvasItem, texture: Texture2D, dest: Rect2, size: Vector2,
		columns: int, index: int, opacity: float) -> void:
	if opacity <= .005:
		return
	var region := Rect2(Vector2(index % columns, floori(float(index) / columns)) * size, size)
	canvas.draw_texture_rect_region(texture, dest, region, Color(1.0, 1.0, 1.0, opacity))
