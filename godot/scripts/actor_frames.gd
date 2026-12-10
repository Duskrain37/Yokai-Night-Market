extends RefCounted

const MANIFEST = "res://data/actor_frames.json"
const MOTION_MANIFEST = "res://data/actor_motion.json"
const WATER_MANIFEST = "res://data/water_motion.json"
const MOTION_STEPS_PER_KEY := 8
const MotionStorage = preload("res://scripts/motion_storage.gd")

class PreparedClip:
	var texture: Texture2D
	var regions: Array[Rect2] = []
	var pivots := PackedVector2Array()
	var body_height: float
	var samples_per_key: int
	var faces_left: bool

var catalog: Dictionary = {}
var motion: Dictionary = {}
var motion_sheets: Dictionary = {}
var direct_rects := false
var _prepared: Dictionary = {}
var _prefix := ""
var _pending: Dictionary = {}
var _resolved_paths: Dictionary = {}
var _last_use: Dictionary = {}
var _mobile := OS.has_feature("android") or "--mobile" in OS.get_cmdline_user_args()
var sheets: Dictionary = {}
static var _water: Dictionary = {}
static var _key_catalog: Dictionary = {}
static var _motion_catalogs: Dictionary = {}


static func water_catalog() -> Dictionary:
	if _water.is_empty() and FileAccess.file_exists(WATER_MANIFEST):
		var loaded = JSON.parse_string(FileAccess.get_file_as_string(WATER_MANIFEST))
		if loaded is Dictionary:
			_water = loaded
	return _water


func load_sheets(prefix: String = "") -> void:
	_prefix = prefix
	_prepared.clear()
	if _key_catalog.is_empty() and FileAccess.file_exists(MANIFEST):
		var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if data is Dictionary:
			_key_catalog = data
	catalog = _key_catalog
	var motion_path = "res://data/actor_motion_mobile.json" if _mobile and FileAccess.file_exists("res://data/actor_motion_mobile.json") else MOTION_MANIFEST
	if not _motion_catalogs.has(motion_path) and FileAccess.file_exists(motion_path):
		var motion_data = JSON.parse_string(FileAccess.get_file_as_string(motion_path))
		if motion_data is Dictionary:
			_motion_catalogs[motion_path] = motion_data
	motion = _motion_catalogs.get(motion_path, {})


func key_sheet(actor: String) -> Texture2D:
	if not catalog.has(actor):
		return null
	if not sheets.has(actor):
		var path = "res://" + String(catalog[actor]["file"])
		if ResourceLoader.exists(path):
			sheets[actor] = load(path)
	return sheets.get(actor)


func draw_pose(canvas: CanvasItem, actor: String, clip: String, key_position: float,
		foot: Vector2, height: float, facing_left: bool, tint: Color, deform := Vector2.ONE, rotation: float=0.0,
		crop: Rect2 = Rect2(0, 0, 1, 1), water_cut: float = 0.0) -> bool:
	if direct_rects:
		var by_clip: Variant = _prepared.get(actor)
		if by_clip != null:
			var prepared: PreparedClip = by_clip.get(clip)
			if prepared != null:
				return _draw_prepared(canvas, prepared, key_position, foot, height, facing_left, tint,
					deform, rotation, crop, water_cut)
	if not catalog.has(actor):
		return false
	if _prefix.is_empty() and actor.begins_with("boss-"):
		return false
	if not _prefix.is_empty() and not actor.begins_with(_prefix):
		return false
	var info: Dictionary = catalog[actor]
	var texture: Texture2D = null
	var frame_index = int(floor(key_position))
	var frame_rate := 1
	var water_form: Dictionary = water_catalog().get(actor, {}) if clip in ["swim", "swim_bite"] else {}
	var animated: Dictionary = water_form if not water_form.is_empty() else motion.get(actor, {})
	if not animated.is_empty():
		var resolved_clip := clip
		if not animated.clips.has(resolved_clip):resolved_clip="walk" if clip=="swim" else "attack"
		var clip_files: Dictionary = animated.get("clip_files", {})
		var sheet_key: String = "water:" + actor if not water_form.is_empty() else (
			actor + "#" + resolved_clip if clip_files.has(resolved_clip) else actor)
		if _mobile: _last_use[sheet_key]=Time.get_ticks_msec()
		if not motion_sheets.has(sheet_key):
			if not _resolved_paths.has(sheet_key):
				_resolved_paths[sheet_key]=MotionStorage.path_for("res://"+String(clip_files.get(resolved_clip, animated.file)))
			var path: String=_resolved_paths[sheet_key]
			if ResourceLoader.exists(path):
				if not _mobile or ResourceLoader.has_cached(path):
					motion_sheets[sheet_key]=load(path)
				elif not _pending.has(sheet_key):
					ResourceLoader.load_threaded_request(path)
					_pending[sheet_key]=true
					return false
				elif ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_LOADED:
					motion_sheets[sheet_key]=ResourceLoader.load_threaded_get(path)
					_pending.erase(sheet_key)
				else:return false
		if motion_sheets.has(sheet_key):
			info = animated
			texture = motion_sheets[sheet_key]
			frame_rate = MOTION_STEPS_PER_KEY
			frame_index = int(floor(key_position * MOTION_STEPS_PER_KEY))
	if texture == null:
		texture = key_sheet(actor)
	if texture == null:
		return false
	var sequence: Array = info["clips"].get(clip, [])
	var submerged := false
	if sequence.is_empty() and clip in ["swim", "swim_bite"]:
		sequence = info["clips"].get("walk" if clip == "swim" else "attack", [])
		submerged = true
	if sequence.is_empty():
		return false
	if direct_rects:
		var prepared := _prepare_clip(texture, info, sequence, frame_rate, submerged)
		if not _prepared.has(actor):
			_prepared[actor] = {}
		_prepared[actor][clip] = prepared
		return _draw_prepared(canvas, prepared, key_position, foot, height, facing_left, tint,
			deform, rotation, crop, water_cut)
	var frame: Dictionary = sequence[posmod(frame_index, sequence.size())]
	var r: Array = frame["rect"]
	var anchor: Array = frame["anchor"]
	var scale = height / maxf(1.0, float(info["body_px"]))
	var flip = (String(info["facing"]) == "left") != facing_left
	var size = Vector2(r[2], r[3])
	if submerged:
		var lower := float(info["body_px"]) * 0.34
		size.y = minf(size.y, anchor[1] - lower)
		anchor = [anchor[0], size.y]
	return _draw_frame(canvas, texture, Rect2(Vector2(r[0], r[1]), size), Vector2(anchor[0], anchor[1]),
		foot, scale, flip, tint, deform, rotation, crop, water_cut)


static func _prepare_clip(texture: Texture2D, info: Dictionary, sequence: Array, rate: int,
		submerged: bool) -> PreparedClip:
	var prepared := PreparedClip.new()
	prepared.texture = texture
	prepared.body_height = maxf(1.0, float(info["body_px"]))
	prepared.faces_left = String(info["facing"]) == "left"
	prepared.samples_per_key = rate
	var submerged_pixels := float(info["body_px"]) * 0.34 if submerged else 0.0
	for frame: Dictionary in sequence:
		var r: Array = frame["rect"]
		var pivot: Array = frame["anchor"]
		var region := Rect2(r[0], r[1], r[2], r[3])
		var at := Vector2(pivot[0], pivot[1])
		if submerged:
			region.size.y = minf(region.size.y, pivot[1] - submerged_pixels)
			at.y = region.size.y
		prepared.regions.append(region)
		prepared.pivots.append(at)
	return prepared


func _draw_prepared(canvas: CanvasItem, clip: PreparedClip, key_position: float,
		foot: Vector2, height: float, facing_left: bool, tint: Color, deform: Vector2,
		rotation: float, crop: Rect2, water_cut: float) -> bool:
	var frame_index := posmod(floori(key_position * clip.samples_per_key), clip.regions.size())
	return _draw_frame(canvas, clip.texture, clip.regions[frame_index], clip.pivots[frame_index], foot,
		height / clip.body_height, clip.faces_left != facing_left, tint, deform, rotation, crop, water_cut)


func _draw_frame(canvas: CanvasItem, texture: Texture2D, region: Rect2, pivot: Vector2,
		foot: Vector2, scale: float, flip: bool, tint: Color, deform: Vector2,
		rotation: float, crop: Rect2, water_cut: float) -> bool:
	var inset := region.size * crop.position
	var cropped := region.size * crop.size
	if water_cut > 0.0:
		cropped.y = minf(cropped.y, pivot.y - water_cut / (scale * deform.y) - inset.y)
	if cropped.y <= 0.0:
		return false
	var local := -pivot + inset
	var source := Rect2(region.position + inset, cropped)
	var factor: Vector2 = deform * scale
	if direct_rects and rotation == 0.0 and factor.x > 0.0 and factor.y > 0.0:
		var at := foot + local * factor
		var extent := cropped * factor
		if flip:
			at.x = foot.x - (local.x + cropped.x) * factor.x
			extent.x = -extent.x
		canvas.draw_texture_rect_region(texture, Rect2(at, extent), source, tint, false, true)
	else:
		canvas.draw_set_transform(foot, rotation, Vector2(-factor.x if flip else factor.x, factor.y))
		canvas.draw_texture_rect_region(texture, Rect2(local, cropped), source, tint, false, true)
		canvas.draw_set_transform(Vector2.ZERO)
	return true


func release_unused(age_ms: int = 8000) -> void:
	if not _mobile:return
	var now:=Time.get_ticks_msec()
	for actor in motion_sheets.keys():
		if now-int(_last_use.get(actor,now))>age_ms:
			motion_sheets.erase(actor)
			_last_use.erase(actor)
