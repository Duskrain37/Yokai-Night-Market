extends RefCounted
## Local props follow board projection; the island tide uses aligned whole-scene frames.
const Geo = preload("res://scripts/geo.gd")
const ShoreRules = preload("res://scripts/shore_dynamics.gd")
const ShopTerrain = preload("res://scripts/endless_shop_terrain.gd")
const Art = preload("res://ui/market_art.gd")
const ROOT = "res://assets/scenery/shore/"
var art: Dictionary = {}

func texture(id: String) -> Texture2D:
	if not art.has(id):
		var file := ROOT + id + ".webp"
		if not ResourceLoader.exists(file): return null
		art[id] = load(file)
	return art[id]

func at(s, x: float, row: int) -> Vector2:
	return Geo.to_screen(Vector2(x, s.row_y(row)), s.rows)

func cell(s, c: int, r: int) -> Vector2:
	return Geo.to_screen(s.cell_pos(c, r), s.rows)

func _sprite(canvas: CanvasItem, id: String, foot: Vector2, width: float, tint: Color = Color.WHITE, squish: float = 1.0) -> void:
	var tex := texture(id)
	if tex == null: return
	var h := width * float(tex.get_height()) / float(tex.get_width()) * squish
	canvas.draw_texture_rect(tex, Rect2(foot - Vector2(width*.5,h),Vector2(width,h)),false,tint)

func _label(canvas: CanvasItem, p: Vector2, text: String, ink: Color = Color("#f0d8a0")) -> void:
	var f := Ui.body_font()
	var w := f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	var pos := p-Vector2(w*.5,0)
	canvas.draw_rect(Rect2(pos+Vector2(-6,-16),Vector2(w+12,21)),Color(.065,.081,.079,.84))
	canvas.draw_string(f,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)

const TIDE_FRAMES := Vector2(400, 508)
const TIDE_PATCH := Rect2(1025, 70, 575, 769)
const TIDE_LOOP_SECONDS := 8.0
const ISLAND_STAGE_EDGES := [0.0, 186.0, 1410.0, 1600.0]
const GATE_PANEL_FRAME := Vector2(208,320)
const GATE_IMPACT_FRAME := Vector2(256,128)
const BRIDGE_FRAME := Vector2(208,152)

const GROUPS := {"day2":["dock","cargo","incense-boat","freight-boat","dock-wake","incense-boat-motion","freight-boat-motion"],
		"day3":["mat","buoy","mat-motion"],
		"day4":["island-ebb-base","island-flood-base","island-ebb","island-flood","island-turn","island-recede"],
		"day5":["cave-deck","cave-broken","cave-splinter","cave-gate-stone","cave-gate-grille",
			"cave-gate-motion","cave-gate-impact","cave-bridge-break","cave-bridge-repair"]}
static func resource_paths(key: String) -> Array[String]:
	var paths: Array[String] = []
	for name in GROUPS.get(key,[]): paths.append(ROOT+String(name)+".webp")
	return paths

func warm(key: String) -> void:
	for name in GROUPS.get(key,[]): texture(name)

func background(canvas: CanvasItem, s) -> bool:
	if not s.shore.enabled() or s.shore.map_key() != "island": return false
	var d: Dictionary = s.shore.state
	var still := "island-flood" if d.wet else "island-ebb"
	var plate := texture(still + "-base")
	if plate == null: return false
	_draw_island_region(canvas, plate, Rect2(Vector2.ZERO, Geo.VIEW), Rect2(Vector2.ZERO, Geo.VIEW))
	var transition_start := float(d.tide_at) - ShoreRules.TIDE_TURN_TIME
	var age := float(s.time) - transition_start
	var transition := float(d.tide_at) >= 0 and age >= 0.0 and age < ShoreRules.TIDE_TURN_TIME
	if Art.reduced_motion and not transition:
		return true
	var clip := still
	var index := 0
	if transition:
		clip = "island-turn" if d.tide_next else "island-recede"
		index = roundi(31.0 * age / ShoreRules.TIDE_TURN_TIME)
	else:
		# During the warning, bring the tiny idle ripples back to their first
		# pose. Both ends of the two action sequences join the still loops.
		var clock := float(s.time) - maxf(0.0, float(d.tide_anim))
		var phase := fposmod(clock / TIDE_LOOP_SECONDS, 1.0)
		if float(d.tide_at) >= 0:
			var terminal_phase := fposmod((transition_start - maxf(0.0, float(d.tide_anim))) / TIDE_LOOP_SECONDS, 1.0)
			var correction := roundf(terminal_phase) - terminal_phase
			phase = fposmod(phase + correction * smoothstep(-1.1, 0.0, age), 1.0)
		index = posmod(roundi(phase * 32.0), 32)
	var sheet := texture(clip)
	if sheet != null:
		var coordinates := Vector2(index % 8, floori(index / 8.0))
		_draw_island_region(canvas, sheet, TIDE_PATCH, Rect2(coordinates * TIDE_FRAMES, TIDE_FRAMES))
	return true


func _draw_island_region(canvas: CanvasItem, tex: Texture2D, destination: Rect2, source: Rect2) -> void:
	var ratio_y := Geo.canvas_size.y / Geo.VIEW.y
	var shift_x: float = Geo.STAGE_CX - 798.0
	if absf(shift_x) < .01:
		canvas.draw_texture_rect_region(tex,
			Rect2(destination.position * Vector2(1, ratio_y), destination.size * Vector2(1, ratio_y)), source)
		return
	var edges := [0.0, 186.0 + shift_x, 1410.0 + shift_x, Geo.canvas_size.x]
	for band in 3:
		var left := maxf(destination.position.x, ISLAND_STAGE_EDGES[band])
		var right := minf(destination.end.x, ISLAND_STAGE_EDGES[band + 1])
		if right <= left: continue
		var project_left := remap(left, ISLAND_STAGE_EDGES[band], ISLAND_STAGE_EDGES[band + 1], edges[band], edges[band + 1])
		var project_right := remap(right, ISLAND_STAGE_EDGES[band], ISLAND_STAGE_EDGES[band + 1], edges[band], edges[band + 1])
		var offset := (left - destination.position.x) / destination.size.x
		var width := (right - left) / destination.size.x
		var rectangle := Rect2(project_left, destination.position.y * ratio_y, project_right - project_left, destination.size.y * ratio_y)
		var subregion := Rect2(source.position.x + source.size.x * offset, source.position.y, source.size.x * width, source.size.y)
		canvas.draw_texture_rect_region(tex, rectangle, subregion)

func draw(canvas: CanvasItem, s) -> void:
	if not s.shore.enabled(): return
	match s.shore.map_key():
		"market": _market(canvas,s)
		"water": _rivers(canvas,s)
		"cavern": _cave(canvas,s)

func _market(canvas:CanvasItem,s) -> void:
	var d: Dictionary = s.shore.state
	var cargo: Array = d.cargo
	for r in s.shore.DOCK_ROWS:
		_sprite(canvas, "dock", _dock_foot(s, int(r)), 119, Color(.85, .80, .72))
	for index in cargo.size():
		var c: Dictionary = cargo[index]
		if not bool(c.removed) and not c.has("hauled_at"):
			_draw_cargo(canvas, index % 3, cell(s, int(c.col), int(c.row)) + Vector2(0, 22), 95.0)
	for b in d.boats:
		var foot := _boat_foot(s, b)
		var progress := _boat_progress(s, b)
		var phase := String(b.phase)
		var width := 216.0 if bool(b.cargo) else 206.0
		_draw_boat_wake(canvas, foot, phase, progress, float(s.time))
		var extension := 1.0 if phase == "unload" else 0.0
		if phase == "dock":
			extension = smoothstep(.42, .94, progress)
		elif phase == "leave" and not bool(b.get("leave_from_wait", false)):
			extension = 1.0 - smoothstep(0.0, .18, progress)
		var actor := "freight-boat" if bool(b.cargo) else "incense-boat"
		var frame := Vector2(180, 104 if bool(b.cargo) else 158)
		_draw_prop_motion(canvas, actor, frame, foot, width, float(s.time) * 12.0 + int(b.row), Color(.91, .89, .82))
		if b.has("charter_reward"):
			_label(canvas, _dock_foot(s, int(b.row)) + Vector2(-76, -56), "满载香舟", Color("#ffe0a1"))
		if extension > .01:
			var ramp_joint := foot + Vector2(-width * .23, -width * .125)
			var shore_joint := _dock_foot(s, int(b.row)) + Vector2(31, -30)
			_draw_gangplank(canvas, ramp_joint, ramp_joint.lerp(shore_joint, extension))
		if b.phase == "wait":
			_label(canvas,foot+Vector2(-52,-55),"候泊 %d" % ceili(float(b.until)-s.time))
		elif not b.haul.is_empty() and b.phase == "unload":
			for index in cargo.size():
				var c: Dictionary = cargo[index]
				if c.row == b.haul.row and c.col == b.haul.col:
					var start := cell(s, int(c.col), int(c.row)) + Vector2(0, 22)
					var hold := foot + Vector2(-13, -22)
					var loading := start.lerp(hold, progress) - Vector2(0, sin(progress * PI) * 46.0)
					var pulley := foot + Vector2(-54, -83)
					var sling := loading - Vector2(4, lerpf(57, 25, progress))
					canvas.draw_polyline(PackedVector2Array([pulley, pulley.lerp(sling, .58) + Vector2(0, 6), sling]), Color("#b3a17d"), 1.8, true)
					_draw_cargo(canvas, index % 3, loading, lerpf(95.0, 52.0, progress))
					break


func _dock_foot(s, row: int) -> Vector2:
	var end := Geo.BOARD_X + Geo.BOARD_W
	return at(s, end + (71.0 if row == 1 else 103.0), row) + Vector2(9, 24)


func _boat_progress(s, boat: Dictionary) -> float:
	return smoothstep(0.0, 1.0, (s.time - float(boat.at)) / maxf(.1, float(boat.until) - float(boat.at)))


func _boat_foot(s, boat: Dictionary) -> Vector2:
	var row := int(boat.row)
	var progress := _boat_progress(s, boat)
	var moored := 162.0 if row == 1 else 185.0
	var offset := moored
	match String(boat.phase):
		"in": offset = lerpf(355.0, moored + 54.0, progress)
		"wait": offset = moored + 54.0
		"dock": offset = lerpf(moored + 54.0, moored, progress)
		"leave": offset = lerpf(moored + (54.0 if bool(boat.get("leave_from_wait", false)) else 0.0), 355.0, progress)
	return at(s, Geo.BOARD_X + Geo.BOARD_W + offset, row) + Vector2(0, 18 + 2.6 * sin(s.time * 3.3 + row))


func _draw_cargo(canvas: CanvasItem, variant: int, foot: Vector2, width: float) -> void:
	if variant == 0:
		_sprite(canvas, "cargo", foot, width, Color(.90, .88, .80))
	else:
		var tex := Ui.sprite("obstacle-market-%d" % variant)
		if tex != null:
			var size := Vector2(width * 1.09, width * 1.09 * tex.get_height() / tex.get_width())
			canvas.draw_texture_rect(tex, Rect2(foot - Vector2(size.x * .5, size.y), size), false, Color(.99, .92, .79))
	var seal := foot + Vector2(width * .22, -width * .27)
	canvas.draw_line(seal - Vector2(0, 5), seal + Vector2(0, 6), Color("#a88254"), 1.5, true)
	canvas.draw_colored_polygon(PackedVector2Array([seal, seal + Vector2(5, 4), seal + Vector2(1, 11), seal + Vector2(-3, 4)]), Color("#9e542f"))


func _draw_gangplank(canvas: CanvasItem, joint: Vector2, end: Vector2) -> void:
	if end.distance_squared_to(joint) < 16.0:
		return
	var rail := (end - joint).normalized().orthogonal() * 7.4
	var vertices := PackedVector2Array([joint - rail, end - rail * .83, end + rail * .83, joint + rail])
	canvas.draw_colored_polygon(vertices, Color("#705238"))
	canvas.draw_line(vertices[0], vertices[1], Color("#bc9664"), 2.1, true)
	canvas.draw_line(vertices[3], vertices[2], Color("#382e24"), 2.1, true)
	var planks := maxi(2, floori(joint.distance_to(end) / 9.5))
	for i in range(1, planks):
		var peg := joint.lerp(end, float(i) / planks)
		canvas.draw_line(peg - rail * .93, peg + rail * .93, Color("#493624"), 1.6, true)
	canvas.draw_circle(joint, 3.2, Color("#856843"), true, -1, true)


func _draw_boat_wake(canvas: CanvasItem, foot: Vector2, phase: String, progress: float, clock: float) -> void:
	var wake := texture("dock-wake")
	if wake == null:
		return
	var index := posmod(floori(clock * 17.0), 32)
	var strength := .68 if phase == "in" or phase == "leave" else .24
	if phase == "dock":
		index = roundi(progress * 31.0)
		strength = .24 + .71 * sin(progress * PI)
	var frame := Rect2(Vector2(index % 8, floori(float(index) / 8.0)) * Vector2(190, 76), Vector2(190, 76))
	canvas.draw_texture_rect_region(wake, Rect2(foot - Vector2(143, 24), Vector2(318, 61)), frame, Color(1, 1, 1, strength))


func _draw_prop_motion(canvas: CanvasItem, id: String, frame_size: Vector2, foot: Vector2,
		width: float, clock: float, tint: Color) -> void:
	var sheet := texture(id + "-motion")
	if sheet == null:
		_sprite(canvas, id, foot, width, tint)
		return
	var index := posmod(floori(clock), 32)
	var size := Vector2(width, width * frame_size.y / frame_size.x)
	var source := Rect2(Vector2(index % 8, floori(float(index) / 8.0)) * frame_size, frame_size)
	canvas.draw_texture_rect_region(sheet, Rect2(foot - Vector2(size.x * .5, size.y), size), source, tint)

func _rivers(canvas:CanvasItem,s) -> void:
	var d: Dictionary = s.shore.state
	for m in d.mats:
		var r := int(m.row)
		var p := cell(s,int(m.ends[0]),r)
		var q := cell(s,int(m.ends[1]),r)
		var rope := PackedVector2Array()
		for i in 17:
			var u := float(i)/16
			rope.append(p.lerp(q,u)+Vector2(0,22+7*sin(u*PI)+sin(s.time*2+u*4)))
		canvas.draw_polyline(rope,Color(.07,.10,.09,.75),4,true)
		canvas.draw_polyline(rope,Color(.55,.49,.34,.84),1.6,true)
		for f in [p,q]: _sprite(canvas,"buoy",f+Vector2(0,19),42,Color(.81,.84,.74))
		var foot := p if int(m.current)==0 else q
		if float(m.end)>s.time:
			foot=foot.lerp(q if int(m.to)==1 else p,smoothstep(0,1,(s.time-float(m.start))/(float(m.end)-float(m.start))))
		var notice: bool = float(d.flow_at)>s.time
		if float(m.end) > s.time:
			var heading := 1.0 if int(m.to) == 1 else -1.0
			var tail := foot + Vector2(-29 * heading, 15)
			for ripple in 3:
				var spread := fposmod(s.time * 1.9 + float(ripple) / 3.0, 1.0)
				var x := -heading * (11 + 33 * spread)
				var y := 3 + 4 * spread
				canvas.draw_polyline(PackedVector2Array([tail + Vector2(x, -y), tail + Vector2(x - 8 * heading, 0),
					tail + Vector2(x, y)]), Color(.61, .77, .72, .43 * (1.0 - spread)), 1.6, true)
		_draw_prop_motion(canvas, "mat", Vector2(158, 62), foot + Vector2(0, 22), 108,
			float(s.time) * 10.0 + r, Color(.80,.86,.76))
		if not notice:
			continue
		var flow := -1 if int(d.flow) > 0 else 1
		flow*=1 if r==1 else -1
		for j in 3:
			var marker := cell(s, 3 + j, r) + Vector2(sin(s.time * 3) * 7 * flow, 14)
			canvas.draw_polyline(PackedVector2Array([marker + Vector2(-7 * flow, -6),
				marker + Vector2(7 * flow, 0), marker + Vector2(-7 * flow, 6)]), Color(.74,.82,.62,.75), 2.2, true)
		_label(canvas,cell(s,5,r)+Vector2(0,37),"顺流将至" if flow>0 else "逆流将至",Color("#c6d8bc"))

static func cave_gate_lowering(clock: float, start: float, until: float) -> float:
	return minf(smoothstep(0.0,.32,clock-start), 1.0-smoothstep(0.0,.44,clock-until))


func _cave_runner(canvas: CanvasItem, s) -> void:
	var start := at(s, ShoreRules.CAVE_GATE_X, 0) - Vector2(0, 22)
	var finish := at(s, ShoreRules.CAVE_GATE_X, 3) + Vector2(0, 51)
	var runner := PackedVector2Array([start-Vector2(14,0), start+Vector2(14,0),
		finish+Vector2(20,0), finish-Vector2(20,0)])
	canvas.draw_colored_polygon(runner, Color(.078,.092,.087,.84))
	for side: float in [-1.0,1.0]:
		canvas.draw_line(start+Vector2(12*side,0),finish+Vector2(18*side,0),Color("#58605a"),4.5,true)
		canvas.draw_line(start+Vector2(14*side,0),finish+Vector2(20*side,0),Color("#797667"),1.25,true)
	canvas.draw_line(start, finish, Color("#151e1e"), 6.5, true)
	canvas.draw_line(start+Vector2(-3,0),finish+Vector2(-3,0),Color("#72695a"),1.2,true)


static func local_prop_frame(progress: float) -> int:
	return roundi(clampf(progress, 0.0, 1.0) * 31.0)


func _draw_prop_atlas(canvas: CanvasItem, id: String, at: Vector2, frame_size: Vector2, anchor: Vector2,
		progress: float, pixel_scale: float, tint := Color.WHITE) -> bool:
	var atlas := texture(id)
	if atlas == null:
		return false
	var index := local_prop_frame(progress)
	var cell_index := Vector2(index % 8, floori(index / 8.0))
	canvas.draw_texture_rect_region(atlas, Rect2(at-anchor*pixel_scale,frame_size*pixel_scale),
		Rect2(cell_index*frame_size,frame_size), tint, false, true)
	return true


func _gate_impact(canvas: CanvasItem, base: Vector2, scale: float, age: float) -> void:
	if age < 0.0 or age > .45:
		return
	_draw_prop_atlas(canvas,"cave-gate-impact",base+Vector2(0,-28)*scale,
		GATE_IMPACT_FRAME,GATE_IMPACT_FRAME*.5,age/.45,scale*.5)


func _cave_gate(canvas: CanvasItem, s, row: int, d: Dictionary) -> void:
	var x := ShoreRules.CAVE_GATE_X
	var scale := Geo.scale_at_flat(Vector2(x,s.row_y(row)),s.rows)
	var base := at(s,x,row) + Vector2(0,36)*scale
	var active := row == int(d.gate_row)
	var lowering := cave_gate_lowering(s.time, float(d.gate_start), float(d.gate_until)) if active else 0.0
	var grille := base - Vector2(0, 58.0 * (1.0 - lowering)) * scale
	var far := base + Vector2(20,-60)*scale
	var near := base + Vector2(-18,-4)*scale
	_sprite(canvas,"cave-gate-stone",base,74*scale,Color(.95,.96,.91),.83)
	canvas.draw_line(far,near,Color("#8f8570"),10.0*scale,true)
	canvas.draw_line(far+Vector2(1,0),near+Vector2(1,0),Color("#222a29"),6.0*scale,true)
	canvas.draw_line(far+Vector2(3,0),near+Vector2(3,0),Color("#b4a181"),1.1*scale,true)
	var top := Vector2(0,-92)*scale
	for foot: Vector2 in [far,near]:
		canvas.draw_line(foot,foot+top,Color("#293130"),11.0*scale,true)
		canvas.draw_line(foot+Vector2(-2,0),foot+top+Vector2(-2,0),Color("#64655a"),5.0*scale,true)
		canvas.draw_line(foot+Vector2(2,0),foot+top+Vector2(2,0),Color("#151c1c"),2.5*scale,true)
		canvas.draw_circle(foot+top, 4.2*scale, Color("#8d7958"), true, -1, true)
	if not _draw_prop_atlas(canvas,"cave-gate-motion",base,GATE_PANEL_FRAME,Vector2(104,318),lowering,scale*.5):
		_sprite(canvas,"cave-gate-grille",grille,60*scale,Color(.80+.12*lowering,.77+.12*lowering,.70),.82)
	if lowering > .20:
		canvas.draw_line(far,near,Color(.89,.68,.37,.46*lowering),2.4*scale,true)
	if ShopTerrain.active(s, "cavern_heavy_gate") or (active and bool(d.get("gate_shock", false))):
		canvas.draw_line(far + top, near + top, Color(0.93, 0.68, 0.32, .74), 2.4 * scale, true)
	if active:
		_gate_impact(canvas, base, scale, s.time - float(d.gate_start) - .32)


func _cave(canvas:CanvasItem,s) -> void:
	var d: Dictionary = s.shore.state
	_cave_runner(canvas, s)
	for row in 4:
		_cave_gate(canvas, s, row, d)
	for b in d.bridges:
		var c := int(b.col); var r := int(b.row)
		var p := cell(s,c,r)+Vector2(0,22)
		var f := clampf((s.time-float(b.at))/.84,0,1)
		var x_scale := 1.10 if c in [6,7] else 1.0
		var w := 145.0*x_scale
		_sprite(canvas,"cave-broken",p,w,Color(.80,.78,.73),.53)
		if f < 1.0:
			var clip := "cave-bridge-repair" if bool(b.intact) else "cave-bridge-break"
			if not _draw_prop_atlas(canvas,clip,p,BRIDGE_FRAME,Vector2(104,82),f,x_scale,Color(.80,.78,.73)):
				_sprite(canvas,"cave-deck",p,w,Color(.80,.78,.73,f if b.intact else 1-f),.53)
		elif bool(b.intact):
			_sprite(canvas,"cave-deck",p,w,Color(.80,.78,.73),.53)
		elif int(d.wood)>0:
			_label(canvas,p+Vector2(0,6),"补桥",Color("#dec394"))
	if int(d.wood)>0:
		_label(canvas,cell(s,7,0)-Vector2(0,56),"木材  %d" % int(d.wood))
