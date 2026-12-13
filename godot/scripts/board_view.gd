## 战场底图：三天地图的绘制底 + 一块有透视的「舞台台面」。
##
## 台面是按深度收窄的梯形：远处窄、近处宽，行线水平、列线向远处汇聚；
## 格子、水面、障碍物、射程提示、门神都按同一套投影画，单位也随深度缩放，
## 所以战场是摆进布景里的，而不是贴上去的一张平面网格。
##
## 「场内地图是否描格子」是设置项：关掉后不画格线，台面与外框仍在。
class_name BoardView
extends Node2D

var sim: Sim = null
var show_grid = true
var hover_cell = Vector2i(-1, -1)
var focus_cell = Vector2i(-1, -1)
var range_hint = 0.0
var range_cells = 0.0
var map_key = "street"
var dim = 0.16
var _textures: Dictionary = {}
var _time = 0.0
var _effect_frames = preload("res://scripts/actor_frames.gd").new()
var _guardian: Texture2D = null
var mower_art: Dictionary = {}
var obstacle_art: Dictionary = {}
var _scenery = preload("res://scripts/chapter_scenery_view.gd").new()
var _shore = preload("res://scripts/shore_scenery.gd").new()
const ShopTerrain = preload("res://scripts/endless_shop_terrain.gd")
var _ambient = preload("res://scripts/map_ambient_view.gd").new()
var _lantern_lights = preload("res://scripts/lantern_realm_view.gd").new()
var _cloud_platform: Texture2D
var _cloud_platform_fringe: Texture2D
var _cloud_deck_meshes: Dictionary = {}
var _sky_background_mesh: ArrayMesh
var _sky_background_key: Array = []
var _stage_mesh: ArrayMesh
var _lamp_pool_mesh: ArrayMesh
var _stage_geometry_size := Vector2.ZERO
var _retain_stage := not OS.has_feature("android") and not "--mobile" in OS.get_cmdline_user_args() \
	and not "--qa-unbatched-stage" in OS.get_cmdline_user_args()
## Permanent terrace lip traced on the day-six painting at its 1600×900 fitting size.
const SKY_TERRACE_LIP = [
	Vector2(982, 169), Vector2(987, 188), Vector2(985, 205), Vector2(1014, 226),
	Vector2(1028, 248), Vector2(1016, 270), Vector2(995, 292), Vector2(989, 314),
	Vector2(998, 336), Vector2(1027, 358), Vector2(1028, 379), Vector2(1033, 401),
	Vector2(1012, 423), Vector2(995, 445), Vector2(986, 467), Vector2(999, 489),
	Vector2(1004, 510), Vector2(1046, 532), Vector2(1038, 554), Vector2(1024, 576),
	Vector2(1000, 598), Vector2(984, 620), Vector2(979, 642), Vector2(981, 664),
	Vector2(948, 686), Vector2(953, 708), Vector2(968, 730), Vector2(981, 754),
	Vector2(973, 788),
]


func _ready() -> void:
	z_index = 0
	_effect_frames.load_sheets("v052-")
	_guardian = Ui.sprite("guardian")
	if ResourceLoader.exists("res://assets/scenery/cloud-platform.png"):
		_cloud_platform = load("res://assets/scenery/cloud-platform.png")
	for kind in ["market", "water", "island"]:
		for variant in [1, 2, 3]:
			var key = "%s-%d" % [kind, variant]
			obstacle_art[key] = load("res://assets/sprites/obstacle-%s.png" % key)


func set_map(key: String) -> void:
	map_key = key
	_stage_mesh = null
	# 切底图同时切舞台：每天的台面在画里的位置不一样
	Geo.set_stage(key)
	_shore.warm(key)
	if key == "day6" and _cloud_platform_fringe == null:
		_cloud_platform_fringe = load("res://assets/scenery/cloud-platform-fringe.webp")
	_ambient.warm(key)
	if not _textures.has(key):
		var path := "res://assets/bg/map-%s.png" % key
		if not ResourceLoader.exists(path):
			path = "res://assets/bg/map-%s.jpg" % key
		if not ResourceLoader.exists(path):
			path = "res://assets/bg/map-day1.png"
		if not ResourceLoader.exists(path):
			path = "res://assets/bg/map-day1.jpg"
		_textures[key] = load(path)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_draw_background()
	_draw_stage()
	_draw_tiles()
	_draw_chapter_terrain()
	_shore.draw(self,sim)
	_draw_shop_terrain()
	_lantern_lights.draw(self, sim)
	_draw_craters()
	if show_grid:
		_draw_grid()
	else:
		_draw_row_lines()
	_draw_hover()
	_draw_tutorial_placement()
	_draw_range_hint()
	_draw_mowers()


func _draw_tutorial_placement() -> void:
	if sim.tutorial == null:
		return
	var cell := sim.tutorial_planting_cell()
	if sim.tutorial_lesson == 4 and sim.tutorial_step() in ["wish", "evolve", "skill"]:
		cell = Vector2i(2, 2)
	if cell.x < 0:
		return
	var boundary := _cell_quad(cell.x, cell.y)
	draw_colored_polygon(boundary, Color(1.0, 0.72, 0.32, 0.17))
	boundary.append(boundary[0])
	draw_polyline(boundary, Color(1.0, 0.84, 0.5, 0.92), 3.0, true)


# ── 投影小工具 ──────────────────────────────────────────────────────────────
static func _p(u: float, t: float) -> Vector2:
	var rows = 0
	if Geo.BANDS.size() >= 2:
		rows = Geo.BANDS.size() - 1
	if rows > 0:
		var f = clampf(t, 0.0, 1.0) * float(rows)
		var idx = mini(int(f), rows - 1)
		var k = f - float(idx)
		var y = lerpf(float(Geo.BANDS[idx]), float(Geo.BANDS[idx + 1]), k)
		var half = lerpf(float(Geo.HALVES[idx]), float(Geo.HALVES[idx + 1]), k) \
			if Geo.HALVES.size() == rows + 1 else Geo.half_width_at_depth(t)
		return Vector2(Geo.STAGE_CX + (u * 2.0 - 1.0) * half, y)
	return Vector2(Geo.STAGE_CX + (u * 2.0 - 1.0) * Geo.half_width_at_depth(t),
		Geo.y_at_depth(t))


func _cell_quad(col: int, row: int) -> PackedVector2Array:
	if map_key=="day6":return sim.chapter.cell_polygon(col,row)
	var u0 := float(col) / Geo.COLS
	var u1 := float(col + 1) / Geo.COLS
	var t0 := float(row) / float(sim.rows)
	var t1 := float(row + 1) / float(sim.rows)
	return PackedVector2Array([_p(u0, t0), _p(u1, t0), _p(u1, t1), _p(u0, t1)])


# ── 背景 ────────────────────────────────────────────────────────────────────
func _draw_background() -> void:
	if not _shore.background(self, sim):
		var texture: Texture2D = _textures.get(map_key)
		if texture != null and map_key == "day6":
			draw_mesh(_sky_terrace_background(), texture)
		elif texture != null: draw_texture_rect(texture, Rect2(Vector2.ZERO, Geo.canvas_size), false)
		else: draw_rect(Rect2(Vector2.ZERO, Geo.canvas_size), Ui.INK)
	_ambient.draw(self, sim, _time)
	draw_rect(Rect2(Vector2.ZERO, Geo.canvas_size), Color(0.02, 0.05, 0.07, dim))

func _sky_terrace_background() -> ArrayMesh:
	var key := [Geo.canvas_size, Geo.STAGE_CX, Geo.STAGE_FAR_Y, Geo.STAGE_NEAR_Y]
	if _sky_background_key == key and _sky_background_mesh != null:
		return _sky_background_mesh
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var profile := [Vector2(SKY_TERRACE_LIP[0].x, 0.0)]
	profile.append_array(SKY_TERRACE_LIP)
	profile.append(Vector2(SKY_TERRACE_LIP[-1].x, Geo.VIEW.y))
	const POINTS_PER_ROW := 5
	for lip: Vector2 in profile:
		var texel := lip / Geo.VIEW
		var reference_x := _p(6.0 / Geo.COLS, inverse_lerp(205.0, 730.0, lip.y)).x / Geo.canvas_size.x
		var strength := smoothstep(169, 205, lip.y) * (1.0 - smoothstep(730, 788, lip.y))
		var edge_x := lerpf(texel.x, reference_x - .003, strength)
		var left := minf(.534, edge_x - .042)
		var right := maxf(.741, edge_x + .042)
		var painted := [0.0, left, texel.x, right, 1.0]
		var projected := [0.0, left, edge_x, right, 1.0]
		for column in POINTS_PER_ROW:
			vertices.append(Vector3(projected[column] * Geo.canvas_size.x, texel.y * Geo.canvas_size.y, 0))
			uv.append(Vector2(painted[column], texel.y))
	for row in profile.size() - 1:
		for column in POINTS_PER_ROW - 1:
			var a := row * POINTS_PER_ROW + column
			indices.append_array([a, a + 1, a + POINTS_PER_ROW + 1, a, a + POINTS_PER_ROW + 1, a + POINTS_PER_ROW])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	_sky_background_mesh = ArrayMesh.new()
	_sky_background_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_sky_background_key = key
	return _sky_background_mesh


func _draw_stage() -> void:
	# 不再画台面的黑边、护栏和台唇：关掉描格子时，草木与恶客就是直接在背景图里打。
	# 只保留一层几乎看不见的暖光与轻压暗，让单位有"落地"的感觉。
	var tint := Color(0.06, 0.10, 0.12, 0.012)
	if map_key == "day2":
		tint = Color(0.10, 0.08, 0.06, 0.016)
	elif map_key == "day3":
		tint = Color(0.04, 0.10, 0.10, 0.014)
	var pool := _p(0.5, 0.66)
	var warm_light := Color(1.0, 0.72, 0.36, 0.014)
	if _retain_stage:
		if _stage_mesh == null or _stage_geometry_size != Geo.canvas_size:
			_rebuild_stage_mesh()
		draw_mesh(_stage_mesh, null, Transform2D.IDENTITY, tint)
		draw_mesh(_lamp_pool_mesh, null, Transform2D(0.0, pool), warm_light)
		return
	const BANDS := 14
	for i in BANDS:
		var t0 := float(i) / BANDS
		var t1 := float(i + 1) / BANDS
		var quad := PackedVector2Array([
			_p(0.0, t0), _p(1.0, t0), _p(1.0, t1), _p(0.0, t1),
		])
		draw_colored_polygon(quad, tint)
	# 灯下的一滩暖光：靠中前，像摊前的灯笼照下来
	for i in 4:
		var k := 1.0 - i * 0.22
		draw_set_transform(pool, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 340.0 * k, warm_light)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _rebuild_stage_mesh() -> void:
	const BANDS := 14
	const SEGMENTS := 64
	var stage := PackedVector2Array()
	var stage_indices := PackedInt32Array()
	for i in BANDS + 1:
		var depth := float(i) / BANDS
		stage.append(_p(0.0, depth))
		stage.append(_p(1.0, depth))
		if i < BANDS:
			var k := i * 2
			stage_indices.append_array([k, k + 1, k + 3, k, k + 3, k + 2])
	_stage_mesh = _geometry_mesh(stage, stage_indices)
	_stage_geometry_size = Geo.canvas_size
	if _lamp_pool_mesh != null:
		return
	var light := PackedVector2Array()
	var light_indices := PackedInt32Array()
	for ring in 4:
		var anchor := light.size()
		var radius := 340.0 * (1.0 - ring * 0.22)
		light.append(Vector2.ZERO)
		for corner in SEGMENTS:
			light.append(Vector2.from_angle(corner * TAU / SEGMENTS) * radius * Vector2(1.0, 0.45))
			light_indices.append_array([anchor, anchor + corner + 1, anchor + (corner + 1) % SEGMENTS + 1])
	_lamp_pool_mesh = _geometry_mesh(light, light_indices)


static func _geometry_mesh(vertices: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _draw_grid() -> void:
	if map_key in ["day6", "day7"]:
		for row in sim.rows:
			for col in Geo.COLS:
				if not sim.chapter.placement(col,row).is_empty(): continue
				var quad := _cell_quad(col,row)
				draw_polyline(PackedVector2Array([quad[0],quad[1],quad[2],quad[3],quad[0]]),Color(.88,.80,.61,.10),1,true)
		return
	if map_key == "day4":
		for row in sim.rows:
			for col in Geo.COLS:
				if sim.tile_at(col, row).kind == "edge" or sim.shore.flooded(col,row):
					continue
				var quad := _cell_quad(col, row)
				draw_polyline(PackedVector2Array([quad[0], quad[1], quad[2], quad[3], quad[0]]), Color(0.9, 0.82, 0.65, 0.065), 1.0, true)
		return
	# 只要格线，不要外框：外框会在背景上切出一条生硬的边
	var line := Color(Ui.GOLD.r, Ui.GOLD.g, Ui.GOLD.b, 0.13)
	for col in Geo.COLS + 1:
		var u := float(col) / Geo.COLS
		draw_line(_p(u, 0.0), _p(u, 1.0), line, 1.0)
	for row in sim.rows + 1:
		var t := float(row) / float(sim.rows)
		draw_line(_p(0.0, t), _p(1.0, t), line, 1.0)


## 关掉描格子也要留一道淡行界：五条行是这游戏的骨架，
## 全抹掉就只能凭感觉判断"这株到底罩不罩得住那一行"。
func _draw_row_lines() -> void:
	if map_key in ["day4", "day5", "day6", "day7"]:
		return
	var line := Color(Ui.GOLD.r, Ui.GOLD.g, Ui.GOLD.b, 0.055)
	for row in sim.rows + 1:
		var t := float(row) / float(sim.rows)
		draw_line(_p(0.0, t), _p(1.0, t), line, 1.0)


# ── 格子内容：水面 / 物件 / 障碍 ────────────────────────────────────────────
func _draw_tiles() -> void:
	for row in sim.rows:
		for col in Geo.COLS:
			var tile: Dictionary = sim.tiles[row][col]
			match String(tile["kind"]):
				"water":
					if map_key != "day5":
						_draw_water(_cell_quad(col, row), String(tile["water"]))
				"object":
					_draw_water(_cell_quad(col, row), String(tile["water"]))
					_draw_object(col, row, int(tile["obj"]))
				"blocked":
					if not (map_key=="day2" and sim.shore.enabled()): _draw_blocked(col, row, int(tile["obj"]))
				"obstacle":
					_paint_obstacle("island", col, row, int(tile["obj"]))


func _draw_water(quad: PackedVector2Array, kind: String) -> void:
	# 底图自己画了水道，这里只压一层极淡的提示色，避免"又刷了一遍水"
	var tint := Color(0.07, 0.20, 0.24, 0.10) if kind == "river" \
		else Color(0.08, 0.18, 0.16, 0.12)
	draw_colored_polygon(quad, tint)
	if map_key == "day3":
		return
	for i in 2:
		var k := 0.32 + i * 0.34
		var y := quad[0].y + (quad[3].y - quad[0].y) * k
		var wobble := sin(_time * 1.6 + quad[0].x * 0.03 + i * 1.7) * 2.0
		draw_line(Vector2(quad[0].x + 6, y + wobble),
			Vector2(quad[1].x - 6, y - wobble),
			Color(0.55, 0.86, 0.84, 0.10), 1.4)


## 两周障碍使用与底图同笔触的透明立绘，脚底随行投影。
func _obstacle_texture(kind: String, variant: int) -> Texture2D:
	var key = "%s-%d" % [kind, posmod(variant, 3) + 1]
	return obstacle_art[key]


func _paint_obstacle(kind: String, col: int, row: int, variant: int) -> void:
	var flat = Geo.cell_center(col, row, sim.rows)
	var center = Geo.to_screen(flat, sim.rows)
	var scale = Geo.scale_at_flat(flat, sim.rows) * Geo.unit_scale(sim.rows)
	var art = _obstacle_texture(kind, variant)
	if art == null:
		return
	var size = (Vector2(87.0, 87.0 * art.get_height() / art.get_width()) if kind == "island" else Vector2(68.0, 68.0)) * scale
	var foot = center + Vector2(0.0, 20.0 * scale)
	draw_texture_rect(art, Rect2(foot - Vector2(size.x * 0.5, size.y), size), false)


func _draw_object(col: int, row: int, variant: int) -> void:
	_paint_obstacle("water", col, row, variant)


func _draw_blocked(col: int, row: int, variant: int) -> void:
	_paint_obstacle("market", col, row, variant)


# ── 悬停、射程、门神 ────────────────────────────────────────────────────────
func _draw_hover() -> void:
	if hover_cell.x < 0 or hover_cell.x >= Geo.COLS or hover_cell.y < 0 \
			or hover_cell.y >= sim.rows:
		return
	if sim.tile_at(hover_cell.x, hover_cell.y).kind in ["edge", "pit", "obstacle"]:
		return
	var quad := _cell_quad(hover_cell.x, hover_cell.y)
	draw_colored_polygon(quad, Color(1, 0.9, 0.62, 0.10))
	draw_polyline(PackedVector2Array([quad[0], quad[1], quad[2], quad[3], quad[0]]),
		Color(Ui.GOLD.r, Ui.GOLD.g, Ui.GOLD.b, 0.6), 2.0)
	var arm := 9.0
	for i in 4:
		var p := quad[i]
		var q := quad[(i + 1) % 4]
		draw_line(p, p + (q - p).normalized() * arm,
			Color(Ui.GOLD_BRIGHT.r, Ui.GOLD_BRIGHT.g, Ui.GOLD_BRIGHT.b, 0.75), 1.6)


func _draw_range_hint() -> void:
	if focus_cell.x < 0:
		return
	var flat := Geo.cell_center(focus_cell.x, focus_cell.y, sim.rows)
	var center := Geo.to_screen(flat)
	if range_hint > 0.0:
		var r := Geo.range_ellipse(flat, range_hint)
		draw_set_transform(center, 0.0, Vector2(1.0, r.y / maxf(1.0, r.x)))
		draw_arc(Vector2.ZERO, r.x, 0.0, TAU, 56,
			Color(Ui.GOLD_BRIGHT.r, Ui.GOLD_BRIGHT.g, Ui.GOLD_BRIGHT.b, 0.3), 2.0)
		draw_circle(Vector2.ZERO, r.x, Color(1, 0.86, 0.55, 0.05))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if range_cells > 0.0:
		var t := Geo.row_depth(focus_cell.y, sim.rows)
		var u0 := (float(focus_cell.x) + 0.5) / Geo.COLS
		var u1 := minf(1.0, u0 + range_cells / Geo.COLS)
		var quad := PackedVector2Array([
			_p(u0, t - 0.5 / float(sim.rows)), _p(u1, t - 0.5 / float(sim.rows)),
			_p(u1, t + 0.5 / float(sim.rows)), _p(u0, t + 0.5 / float(sim.rows)),
		])
		draw_colored_polygon(quad, Color(1, 0.85, 0.5, 0.07))
		draw_polyline(PackedVector2Array([quad[0], quad[1], quad[2], quad[3], quad[0]]),
			Color(1, 0.85, 0.5, 0.25), 1.4)


## 门神：站在本行左侧的"门"上，脚底线与该行草木一致；
## 样貌随地图换——街上是石狮，河埠口是铜锣架，暗河是石灯笼。
func _draw_mowers() -> void:
	for mower in sim.mowers:
		if bool(mower.get("absent",false)):continue
		var row = int(mower["row"])
		var flat = Vector2(float(mower["x"]), Geo.row_y(row, sim.rows) + Geo.cell_h(sim.rows) * 0.3)
		var foot = Geo.to_screen(flat)
		var s = Geo.scale_at_flat(flat)
		var cell_h = Geo.cell_h(sim.rows)
		var alpha = 1.0 if bool(mower["ready"]) else 0.3
		var moving = bool(mower["active"])
		# 脚下的一块石台，让门神"站"在画的地面上
		draw_set_transform(foot, 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 26.0 * s, Color(0, 0, 0, 0.30 * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([
			foot + Vector2(-22 * s, 0), foot + Vector2(0, -8 * s),
			foot + Vector2(22 * s, 0), foot + Vector2(0, 8 * s),
		]), Color(0.24, 0.22, 0.19, 0.9 * alpha))
		draw_colored_polygon(PackedVector2Array([
			foot + Vector2(-22 * s, 0), foot + Vector2(0, 8 * s),
			foot + Vector2(22 * s, 0), foot + Vector2(0, 26 * s),
		]), Color(0.15, 0.14, 0.12, 0.95 * alpha))
		var height = cell_h * 0.86 * s
		# 美术交付后用 mower-dayN.png；没有就退回程序画的临时样子
		var art = _mower_art()
		if art != null:
			var size = art.get_size()
			var scale = height / size.y
			var draw_size = size * scale
			draw_texture_rect(art, Rect2(
				Vector2(foot.x - draw_size.x * 0.5, foot.y + 2.0 - draw_size.y),
				draw_size), false, Color(1, 1, 1, alpha))
		else:
			match map_key:
				"day2":
					_draw_drum_gate(foot, height, alpha, moving)
				"day3":
					_draw_stone_lantern(foot, height, alpha, moving)
				_:
					if _guardian != null:
						var size = _guardian.get_size()
						var scale = height / size.y
						var draw_size = size * scale
						draw_texture_rect(_guardian, Rect2(
							Vector2(foot.x - draw_size.x * 0.5,
								foot.y + 2.0 - draw_size.y),
							draw_size), false, Color(1, 1, 1, alpha))


## 门神立绘：assets/sprites/mower-dayN.png（美术交付后放这里）
func _mower_art() -> Texture2D:
	var key = "mower-%s" % map_key
	if mower_art.has(key):
		return mower_art[key]
	var path = "res://assets/sprites/%s-v2.png" % key
	if not ResourceLoader.exists(path):
		path = "res://assets/sprites/%s.png" % key
	var texture = load(path) if ResourceLoader.exists(path) else null
	mower_art[key] = texture
	return texture


## 河埠口：一副铜锣架
func _draw_drum_gate(foot: Vector2, height: float, alpha: float, moving: bool) -> void:
	var h = height * 0.92
	var w = height * 0.5
	var wood = Color(0.26, 0.19, 0.13, alpha)
	var gold = Color(0.72, 0.55, 0.28, alpha)
	draw_rect(Rect2(foot + Vector2(-w * 0.5, -h), Vector2(w * 0.16, h)), wood)
	draw_rect(Rect2(foot + Vector2(w * 0.34, -h), Vector2(w * 0.16, h)), wood)
	draw_rect(Rect2(foot + Vector2(-w * 0.56, -h), Vector2(w * 1.12, h * 0.1)), wood)
	var gong_c = foot + Vector2(0, -h * 0.62)
	var gong_r = w * 0.46
	draw_circle(gong_c, gong_r, gold)
	draw_arc(gong_c, gong_r, 0.0, TAU, 24, Color(0.35, 0.24, 0.12, alpha), 1.6)
	draw_circle(gong_c, gong_r * 0.16, Color(0.92, 0.78, 0.45, alpha))
	if moving:
		draw_arc(gong_c, gong_r * (1.2 + 0.2 * sin(_time * 20.0)), 0.0, TAU, 20,
			Color(0.95, 0.82, 0.5, 0.4 * alpha), 2.0)


## 暗河：一盏石灯笼
func _draw_stone_lantern(foot: Vector2, height: float, alpha: float, moving: bool) -> void:
	var h = height * 0.9
	var w = height * 0.42
	var stone = Color(0.30, 0.32, 0.31, alpha)
	var stone_hi = Color(0.42, 0.44, 0.42, alpha)
	draw_rect(Rect2(foot + Vector2(-w * 0.5, -h * 0.18), Vector2(w, h * 0.18)), stone)
	draw_rect(Rect2(foot + Vector2(-w * 0.22, -h * 0.72), Vector2(w * 0.44, h * 0.56)), stone)
	var lamp = foot + Vector2(0, -h * 0.8)
	draw_circle(lamp, w * 0.5, Color(1.0, 0.78, 0.42, 0.5 * alpha + (0.25 if moving else 0.0)))
	draw_rect(Rect2(lamp + Vector2(-w * 0.42, -w * 0.42), Vector2(w * 0.84, w * 0.84)),
		Color(0.9, 0.72, 0.4, 0.55 * alpha))
	draw_colored_polygon(PackedVector2Array([
		lamp + Vector2(-w * 0.62, -w * 0.42), lamp + Vector2(w * 0.62, -w * 0.42),
		lamp + Vector2(0, -w * 1.05),
	]), stone_hi)



func _draw_craters() -> void:
	for crater in sim.ruin_craters:
		var at := Geo.to_screen(sim.cell_pos(int(crater.c), int(crater.r)), sim.rows)
		var clip := "water" if not String(crater.base.get("water", "")).is_empty() else "land"
		var remaining: float = float(crater.until) - sim.time
		var height := Geo.cell_h(sim.rows) * 1.08
		_effect_frames.draw_pose(self, "v052-craters", clip, sim.time * 2.0,
			at + Vector2(0, height * 0.37), height, true,
			Color(1, 1, 1, clampf(remaining / 0.8, 0.0, 1.0)))


func _draw_chapter_terrain() -> void:
	if map_key == "day6":
		var state: Dictionary = sim.chapter.lift_state(sim.time)
		# A occupies the far three rows, B the near three. Lift height does not change their depth order.
		for group in [0, 1]:
			var elevation: float = state.a if group == 0 else state.b
			var start: Vector2 = sim.chapter.platform_start(group,sim.time)
			var drop := (1.0-elevation)*38.0
			if _cloud_platform != null:
				# Project the painted top as four columns and three rows. The chains hang from its front face.
				var tint := Color(.70+.30*elevation,.80+.20*elevation,.94+.06*elevation,.50+.50*elevation)
				if _retain_stage:
					var mesh := _cloud_deck_mesh(group, Vector2(0.0, start.y), 0.0)
					draw_mesh(mesh, _cloud_platform, _cloud_deck_transform(start.x, drop), tint)
				else:
					draw_mesh(_cloud_deck_mesh(group, start, drop), _cloud_platform, Transform2D.IDENTITY, tint)
				if _cloud_platform_fringe != null:
					_draw_cloud_fringe(group, start, drop, tint)
			if state.warning or state.moving:
				_scenery.cloud_signal(self,sim,state,group,start,drop)
			if elevation < .999 and ShopTerrain.active(sim, "sky_cloud_cable"):
				var left := _p(start.x / Geo.COLS, (start.y + 3.0) / sim.rows)
				var right := _p((start.x + 4.0) / Geo.COLS, (start.y + 3.0) / sim.rows)
				var cable := PackedVector2Array([left - Vector2(0, 7), (left + right) * .5 + Vector2(0, drop + 14),
					right - Vector2(0, 7)])
				draw_polyline(cable, Color(0.93, 0.75, 0.43, .75), 2.1, true)
	elif map_key == "day7": _draw_alley_lights()
	elif map_key == "day8": _draw_market_lights()


func _draw_shop_terrain() -> void:
	if not sim.endless_active:
		return
	var terrain: Dictionary = sim.endless_shop.get("terrain", {})
	for tag in ShopTerrain.CELL_TERRAINS:
		for key in terrain.get(tag, {}):
			var cell := ShopTerrain.decode_cell(String(key))
			if not ShopTerrain.has_cell(sim, tag, cell.x, cell.y):
				continue
			_draw_shop_tile(cell, tag)
	if ShopTerrain.active(sim, "street_fireline"):
		var from := _p(8.0 / Geo.COLS, 0.0)
		var to := _p(8.0 / Geo.COLS, 1.0)
		draw_line(from, to, Color(0.33, 0.12, 0.07, 0.63), 12.0, true)
		draw_line(from, to, Color(1.0, 0.47, 0.22, 0.79), 4.0, true)
		draw_line(from, to, Color(1.0, 0.82, 0.54, 0.78), 1.0, true)
		for row in sim.rows:
			var p := from.lerp(to, (row + 0.5) / sim.rows)
			var flicker := .55 if MarketArt.reduced_motion else .55 + .18 * sin(sim.time * 3.5 + row)
			draw_circle(p, 11.0, Color(0.95, 0.42, 0.19, flicker * .26), true, -1.0, true)
			draw_circle(p, 4.0, Color(1.0, 0.77, 0.40, flicker), true, -1.0, true)
	if ShopTerrain.active(sim, "water_stele"):
		for row in [1, 3]:
			var foot := _p(0.95, (row + 0.6) / sim.rows)
			var stone := PackedVector2Array([foot + Vector2(-12, 1), foot + Vector2(-9, -27),
				foot + Vector2(6, -31), foot + Vector2(11, -3)])
			draw_colored_polygon(stone, Color("#284348"))
			stone.append(stone[0])
			draw_polyline(stone, Color("#86c4c0"), 1.2, true)
			draw_line(foot + Vector2(-2, -21), foot + Vector2(-1, -8), Color("#a7e0da"), 1.6, true)
	if ShopTerrain.active(sim, "market_pick_lamps"):
		var group := clampi(int(sim.endless_shop.get("targets", {}).get("market_pick_lamps", 0)), 0, 2)
		var top := _p(0.99, (group * 2.0 + 0.12) / sim.rows)
		var bottom := _p(0.99, (group * 2.0 + 1.88) / sim.rows)
		draw_line(top, bottom, Color(0.91, 0.69, 0.33, 0.68), 4.0, true)


func _draw_shop_tile(cell: Vector2i, tag: String) -> void:
	var quad := _cell_quad(cell.x, cell.y)
	var center := (quad[0] + quad[1] + quad[2] + quad[3]) * .25
	for index in quad.size():
		quad[index] = quad[index].lerp(center, .1)
	var fill := Color(0.34, 0.31, 0.25, 0.90)
	var rim := Color(0.73, 0.61, 0.43, 0.85)
	match tag:
		"cleared_rocks":
			fill = Color(0.29, 0.31, 0.26, 0.23)
			rim = Color(0.77, 0.68, 0.47, 0.59)
		"skywalk":
			fill = Color(0.36, 0.43, 0.43, 0.96)
			rim = Color(0.66, 0.87, 0.88, 0.81)
		"balconies":
			fill = Color(0.34, 0.18, 0.19, 0.81)
			rim = Color(0.87, 0.58, 0.42, 0.91)
	if tag in ["skywalk", "filled_pits", "balconies"]:
		var side := PackedVector2Array([quad[3], quad[2], quad[2] + Vector2(0, 9), quad[3] + Vector2(0, 9)])
		draw_colored_polygon(side, fill.darkened(.44))
	draw_colored_polygon(quad, fill)
	draw_line(quad[0].lerp(quad[3], .55), quad[1].lerp(quad[2], .55), rim.darkened(.35), 0.8, true)
	quad.append(quad[0])
	draw_polyline(quad, rim, 1.65, true)


static func _cloud_deck_transform(column: float, drop: float) -> Transform2D:
	# A sideways step is wider at the near edge. The projection changes width
	# linearly with screen Y, so one shear and offset move the whole mesh exactly.
	var lateral: float = column * 2.0 / Geo.COLS
	var shear: float = lateral * (Geo.STAGE_NEAR_HALF_W - Geo.STAGE_FAR_HALF_W) \
		/ (Geo.STAGE_NEAR_Y - Geo.STAGE_FAR_Y)
	var translation := Vector2(lateral * Geo.STAGE_FAR_HALF_W - shear * Geo.STAGE_FAR_Y, drop)
	return Transform2D(Vector2.RIGHT, Vector2(shear, 1.0), translation)


func _cloud_deck_mesh(group: int,start: Vector2,drop: float) -> ArrayMesh:
	var key := [start,drop,Geo.canvas_size,Geo.STAGE_FAR_Y,Geo.STAGE_NEAR_Y]
	var old: Dictionary = _cloud_deck_meshes.get(group,{})
	if old.get("key",[])==key:return old.mesh
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	const X_SEGMENTS := 12
	const TOP_SEGMENTS := 12
	const FRONT_EDGE_UV := .665
	for y in TOP_SEGMENTS + 1:
		var sy := FRONT_EDGE_UV * y / TOP_SEGMENTS
		var v := minf(1.0, (sy - .065) / .600)
		var left := lerpf(.065, .030, v)
		var right := lerpf(.940, .970, v)
		for x in X_SEGMENTS + 1:
			var sx := x / float(X_SEGMENTS)
			var u := (sx-left)/(right-left)
			var world_u := (start.x+u*4.0)/9.0
			var world_t := (start.y+v*3.0)/6.0
			var half := lerpf(Geo.STAGE_FAR_HALF_W,Geo.STAGE_NEAR_HALF_W,world_t)
			vertices.append(Vector3(Geo.STAGE_CX+(world_u*2-1)*half,lerpf(Geo.STAGE_FAR_Y,Geo.STAGE_NEAR_Y,world_t)+drop,0))
			uv.append(Vector2(sx,sy))
	for y in TOP_SEGMENTS:
		for x in X_SEGMENTS:
			var a := y*(X_SEGMENTS+1)+x
			indices.append_array(PackedInt32Array([a,a+1,a+X_SEGMENTS+2,a,a+X_SEGMENTS+2,a+X_SEGMENTS+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_cloud_deck_meshes[group]={"key":key,"mesh":mesh}
	return mesh


func _draw_cloud_fringe(group: int, start: Vector2, drop: float, tint: Color) -> void:
	var tick := 0 if MarketArt.reduced_motion else posmod(floori(sim.time * 6.0) + group * 10, 32)
	var seam := (start.y + 3.0) / 6.0
	var left := _p((start.x - .030 / .940 * 4.0) / 9.0, seam) + Vector2(0.0, drop - .2)
	var right := _p((start.x + .970 / .940 * 4.0) / 9.0, seam) + Vector2(0.0, drop - .2)
	var height := 76.0 * Geo.depth_scale(seam)
	var frame_size := _cloud_platform_fringe.get_size() / Vector2(8, 4)
	var source := Rect2(Vector2(tick % 8, floori(tick / 8.0)) * frame_size, frame_size)
	draw_texture_rect_region(_cloud_platform_fringe, Rect2(left, Vector2(right.x - left.x, height)), source, tint)


func _draw_alley_lights() -> void:
	_scenery.theatre(self,sim)

func _draw_market_lights() -> void:
	_scenery.market(self,sim)
