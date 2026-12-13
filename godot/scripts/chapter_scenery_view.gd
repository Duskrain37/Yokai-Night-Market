## Independent painted props projected onto the same coordinates as gameplay.
extends RefCounted
const Art = preload("res://ui/market_art.gd")
const ShopTerrain = preload("res://scripts/endless_shop_terrain.gd")
const LAMP_ACTORS = ["scenery-cloud-lamp", "scenery-pact-lamp", "scenery-lotus-lamp"]
const LAMP_PAPER_OFFSETS = [Vector2(-84,-154), Vector2(-80,-152), Vector2(-50,-155)]
const LAMP_LIGHTS := [Color("#a3d5c8"), Color("#f0a451"), Color("#e2a4a8")]
const THEATRE_WEST := 6.0
const THEATRE_EAST := 8.0
const THEATRE_DOOR_HALF := .30
var frames = preload("res://scripts/actor_frames.gd").new()
var deck: Texture2D
var glow: GradientTexture2D
var _deck_mesh: ArrayMesh
var _deck_key: Array = []
func _init() -> void:
	frames.load_sheets("scenery-")
	if ResourceLoader.exists("res://assets/scenery/theatre-deck.png"):deck=load("res://assets/scenery/theatre-deck.png")
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0,.25,.62,1])
	falloff.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.73),Color(1,1,1,.22),Color(1,1,1,0)])
	glow = GradientTexture2D.new()
	glow.gradient = falloff
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5,.5)
	glow.fill_to = Vector2(1,.5)


func point(col: float,row: float) -> Vector2:
	return Geo.to_screen(Vector2(Geo.BOARD_X+col*Geo.CELL_W,Geo.BOARD_Y+row*Geo.cell_h(6)),6)

func cloud_signal(canvas: CanvasItem, sim, state: Dictionary, group: int, start: Vector2, drop: float) -> void:
	var direction: float = state.direction_a if group == 0 else state.direction_b
	if is_zero_approx(direction): return
	var ascending := direction > 0
	var color := Color("#a6e1d4") if ascending else Color("#edb976")
	var remaining: float = maxf(0, state.next_at-sim.time)
	var progress := float(state.progress) if state.moving else clampf(1.0-remaining/8.0,0,1)
	var strength := .5 + .5*sin(progress*PI) if state.moving else smoothstep(0,.28,progress)
	for band in 2:
		var phase := (band+.5)/2.0 if Art.reduced_motion else fposmod(sim.time*.18+band/2.0,1)
		var rise := (phase if ascending else 1.0-phase) * 18.0
		for segment in 3:
			var x := start.x+.65+segment*1.35
			var foot := point(x, start.y+2.83)+Vector2(0,drop+12-rise)
			var extent := Vector2(175,26+7*band)
			canvas.draw_texture_rect(glow,Rect2(foot-extent*.5,extent),false,Color(color,.38*strength*sin(phase*PI)))
	var center := point(start.x+2, start.y+.30) + Vector2(0,drop)
	var plate := PackedVector2Array([center+Vector2(-73,-11),center+Vector2(-63,-22),center+Vector2(63,-22),center+Vector2(73,-11),center+Vector2(63,11),center+Vector2(-63,11)])
	canvas.draw_colored_polygon(plate,Color(.046,.080,.087,.95))
	plate.append(plate[0]); canvas.draw_polyline(plate,Color(color,.84),1.3,true)
	var indicator := center+Vector2(-53,-5)
	var arrow := PackedVector2Array([indicator+Vector2(-5,4*direction),indicator+Vector2(0,-5*direction),indicator+Vector2(5,4*direction)])
	canvas.draw_colored_polygon(arrow,color)
	var status := ("浮台上升" if ascending else "浮台下沉") if state.moving else ("升台" if ascending else "降台")+"  %d 秒" % ceili(remaining)
	canvas.draw_string(Ui.medium_font(),center+Vector2(-37,1),status,HORIZONTAL_ALIGNMENT_CENTER,102,15,color)
	var meter := progress if not state.moving else 1.0-progress
	canvas.draw_line(center+Vector2(-58,8),center+Vector2(-58+116*meter,8),Color(color,.7),1.6,true)
func deck_mesh() -> ArrayMesh:
	var key := [Geo.canvas_size, Geo.STAGE_CX, Geo.STAGE_FAR_Y, Geo.STAGE_NEAR_Y]
	if _deck_key == key and _deck_mesh != null:
		return _deck_mesh
	var vertices:=PackedVector3Array();var uv:=PackedVector2Array();var indices:=PackedInt32Array()
	const N:=12
	for y in N+1:
		var sy:=y/float(N)
		# The painted planks are a single floor across all rows. Side props and the front lip are separate.
		var v := lerpf(.258, .776, sy)
		var left := lerpf(.338, .310, sy)
		var right := lerpf(.676, .651, sy)
		for x in N+1:
			var sx:=x/float(N)
			var screen := point(lerpf(THEATRE_WEST, THEATRE_EAST, sx), sy * 6.0)
			vertices.append(Vector3(screen.x, screen.y, 0))
			uv.append(Vector2(lerpf(left, right, sx), v))
	for y in N:
		for x in N:
			var a:=y*(N+1)+x
			indices.append_array(PackedInt32Array([a,a+1,a+N+2,a,a+N+2,a+N+1]))
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	_deck_mesh = ArrayMesh.new()
	_deck_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_deck_key = key
	return _deck_mesh


func theatre_door(col: float, row: int) -> Vector2:
	return point(col, row + .5)


func _theatre_rail(canvas: CanvasItem, col: float, lo: float, hi: float) -> void:
	var far := point(col, lo)
	var near := point(col, hi)
	var cap := Vector2(0, -27.0 * Geo.depth_scale((lo + hi) / 12.0))
	var inner := 1.0 if col == THEATRE_WEST else -1.0
	var scatter := Color(.048, .027, .021, .67)
	var timber := Color("#4c2722")
	var edge := Color("#9c6d43")
	canvas.draw_line(far + Vector2(inner * 3, 2), near + Vector2(inner * 3, 2), scatter, 15.0, true)
	for foot: Vector2 in [far, near]:
		canvas.draw_line(foot + Vector2(1.5, 1), foot + cap + Vector2(1.5, 0), Color("#2b1b19"), 8.5, true)
		canvas.draw_line(foot, foot + cap, timber, 5.5, true)
		canvas.draw_line(foot + Vector2(-1, -3), foot + cap + Vector2(-1, 2), edge, 1.0, true)
		canvas.draw_circle(foot + cap, 4.7, Color("#5e3b25"), true, -1, true)
		canvas.draw_circle(foot + cap + Vector2(-1, -1), 3.2, Color("#ad8251"), true, -1, true)
	for band: float in [.27, .70]:
		canvas.draw_line(far + cap * band + Vector2(0, 1.4), near + cap * band + Vector2(0, 1.4), Color("#2d1917"), 5.0, true)
		canvas.draw_line(far + cap * band, near + cap * band, timber, 4.0, true)
		canvas.draw_line(far + cap * band - Vector2(0, 1.8), near + cap * band - Vector2(0, 1.8), edge, 1.0, true)


func _theatre_gate_sill(canvas: CanvasItem, row: int, col: float, lit: bool) -> void:
	var far := point(col, row + .5 - THEATRE_DOOR_HALF)
	var near := point(col, row + .5 + THEATRE_DOOR_HALF)
	canvas.draw_line(far, near, Color(.15, .088, .058, .58), 8.0, true)
	canvas.draw_line(far, near, Color(.76, .48, .25, .76 if lit else .40), 1.6, true)
	if lit:
		var sill := theatre_door(col, row)
		canvas.draw_texture_rect(glow, Rect2(sill - Vector2(33,25),Vector2(66,50)),false,Color(.95,.56,.24,.41))


func _deck_ends(canvas: CanvasItem) -> void:
	var far_left := point(THEATRE_WEST, 0)
	var far_right := point(THEATRE_EAST, 0)
	var near_left := point(THEATRE_WEST, 6)
	var near_right := point(THEATRE_EAST, 6)
	var front := PackedVector2Array([near_left, near_right, near_right + Vector2(0, 23), near_left + Vector2(0, 23)])
	# Keep the cloth and wood lip only at the stage's real front edge.
	var atlas_uv := PackedVector2Array([Vector2(.18,.787), Vector2(.81,.787), Vector2(.81,.934), Vector2(.18,.934)])
	canvas.draw_polygon(front, PackedColorArray([Color(.74,.70,.65)]), atlas_uv, deck)
	canvas.draw_line(far_left, far_right, Color("#442b22"), 7.0, true)
	canvas.draw_line(far_left + Vector2(0, -2), far_right + Vector2(0, -2), Color("#a07b53"), 1.4, true)


func theatre(canvas: CanvasItem,sim) -> void:
	var elapsed:float=sim.time-sim.chapter.event_start
	var active:bool=sim.chapter.event_active()
	var warning:bool=elapsed>=0 and elapsed<6
	var guiding: bool = (active or warning) and sim.chapter.event_mode == "guide"
	var charter := ShopTerrain.active(sim, "theatre_charter")
	if deck != null:
		canvas.draw_mesh(deck_mesh(), deck, Transform2D.IDENTITY, Color(.56,.63,.62,.94))
		_deck_ends(canvas)
	for col: float in [THEATRE_WEST, THEATRE_EAST]:
		var last_edge := 0.0
		for row in 6:
			var center := row + .5
			_theatre_rail(canvas, col, last_edge, center - THEATRE_DOOR_HALF)
			var entry := (row % 2 == 1) == bool(sim.chapter.guide_up)
			_theatre_gate_sill(canvas, row, col, guiding and entry == (col == THEATRE_EAST))
			last_edge = center + THEATRE_DOOR_HALF
		_theatre_rail(canvas, col, last_edge, 6.0)
	for pair in 3:
		if guiding:
			var source:float=pair*2+(1.5 if sim.chapter.guide_up else .5)
			var target:float=pair*2+(.5 if sim.chapter.guide_up else 1.5)
			_guide_silk(canvas,source,target,elapsed,active)
		elif active and sim.chapter.event_mode=="haste" and not charter:
			for k in 3:
				var f:float=(k+.5)/3.0 if Art.reduced_motion else fposmod(sim.time*.65+k/3.0,1)
				var path:=PackedVector2Array()
				for i in 17:path.append(point(lerpf(THEATRE_EAST, THEATRE_WEST, f),pair*2+i/8.0))
				canvas.draw_polyline(path,Color(.95,.66,.32,sin(f*PI)*.37),3,true)
		var clip := "idle"
		if (active or warning) and (guiding or not charter):
			clip = ("guide_up" if sim.chapter.guide_up else "guide_down") if guiding else "haste"
		var tempo := 2.4 if active else 1.2
		var pose := 0.0 if Art.reduced_motion else fposmod(sim.time * tempo + pair * .35, 4.0)
		# The foot shadow and costume are above the ribbons, with room for the sleeves inside the rail.
		var foot := point(7.25, pair * 2 + 1.84)
		canvas.draw_texture_rect(glow, Rect2(foot - Vector2(49,13),Vector2(98,26)),false,Color(.093,.036,.024,.65))
		frames.draw_pose(canvas,"scenery-troupe",clip,pose,foot,74,false,Color(.90,.85,.76,1))

func _guide_silk(canvas: CanvasItem, source: float, target: float, elapsed: float, active: bool) -> void:
	var length := 1.0 if active or Art.reduced_motion else smoothstep(0,2.4,elapsed)
	if length < .01: return
	var pins := PackedVector2Array()
	var low := PackedVector2Array()
	var high := PackedVector2Array()
	var shadow := PackedVector2Array()
	var far_shadow := PackedVector2Array()
	var colors := PackedColorArray()
	var alpha := 1.0 if active else .64
	for i in 33:
		var fraction := length*i/32.0
		var at := point(lerpf(THEATRE_EAST, THEATRE_WEST, fraction),lerpf(source,target,smoothstep(0,1,fraction)))
		var before := point(lerpf(THEATRE_EAST, THEATRE_WEST, fraction-.01),lerpf(source,target,smoothstep(0,1,fraction-.01)))
		var normal := (at-before).normalized().orthogonal()
		var shimmer := .5 if Art.reduced_motion else .5+.5*cos(fraction*22-elapsed*5.5)
		var taper := 4.0+6.0*sin(fraction*PI)
		var drift := normal*(shimmer-0.5)*1.6
		pins.append(at+drift)
		low.append(at+normal*taper+drift)
		high.append(at-normal*taper+drift)
		shadow.append(at+Vector2(1,4)+normal*(taper+1))
		far_shadow.append(at+Vector2(1,4)-normal*(taper+1))
		colors.append(Color(.32+.22*shimmer,.09+.08*shimmer,.065+.038*shimmer,.87*alpha))
	far_shadow.reverse();shadow.append_array(far_shadow)
	canvas.draw_colored_polygon(shadow,Color(.06,.024,.017,.61*alpha))
	var edge := high.duplicate();edge.reverse()
	var silk := low.duplicate();silk.append_array(edge)
	var reverse_colors := colors.duplicate();reverse_colors.reverse();colors.append_array(reverse_colors)
	canvas.draw_polygon(silk,colors)
	canvas.draw_polyline(low,Color(.79,.49,.23,.86*alpha),1.8,true)
	canvas.draw_polyline(high,Color(.91,.66,.35,.88*alpha),1.3,true)
	for i in range(3,32,5):
		var back := pins[i-2]
		var cross := (low[i]-high[i])*.25
		canvas.draw_polyline(PackedVector2Array([back-cross,pins[i],back+cross]),Color(1,.79,.47,.67*alpha),1.5,true)
	if not Art.reduced_motion:
		var lead := fposmod(elapsed*9,32.0) if active else 31.0
		var center := pins[int(lead)]
		canvas.draw_texture_rect(glow,Rect2(center-Vector2(24,15),Vector2(48,30)),false,Color(.94,.58,.23,.58))

func market_lamp_foot(pair: int) -> Vector2:
	return point(9.50, pair * 2 + 1.0)

func market(canvas: CanvasItem,sim) -> void:
	for pair in 3:
		var state:Dictionary=sim.chapter.lamp_pose(pair)
		var at := market_lamp_foot(pair)
		var actor: String = LAMP_ACTORS[pair]
		var info: Dictionary = frames.catalog.get(actor, {})
		var height := 172.0 * Geo.depth_scale((pair * 2 + 1.0) / 6.0)
		var light := clampf(float(state.light),0,1)
		var clip := String(state.clip)
		var key := float(state.key)
		if Art.reduced_motion:
			clip = "lit" if light >= .45 else "dark"
			key = 0.0
		var flame: Vector2 = at + LAMP_PAPER_OFFSETS[pair] * height / float(info.get("body_px", 260.0))
		var glow_color: Color = LAMP_LIGHTS[pair]
		if light > .01:
			for row in range(pair * 2, pair * 2 + 2):
				var pool := point(8.69, row + .5) - Vector2(110,43)
				canvas.draw_texture_rect(glow,Rect2(pool,Vector2(220,86)),false,Color(glow_color,light*.22))
			canvas.draw_texture_rect(glow,Rect2(flame-Vector2(62,55),Vector2(124,110)),false,Color(glow_color,light*.23))
		canvas.draw_texture_rect(glow,Rect2(at-Vector2(30,10),Vector2(60,22)),false,Color(.025,.032,.026,.73))
		# All frames share the same hardware and anchor. Only paper and flame change.
		frames.draw_pose(canvas, actor, clip, key, at, height, true, Color(.94,.91,.86))
