## Bespoke pictorial skill badges. Font glyphs never substitute for the artwork.
extends RefCounted
static var _textures:Dictionary={}
static func texture(path: String) -> Texture2D:
	if not _textures.has(path):_textures[path]=load(path) if not path.is_empty() else null
	return _textures[path]

static func rush_copy(status: Dictionary) -> String:
	var price := int(status.get("rush_cost", 0))
	if price <= 0:
		return ""
	var note := "燃香催阵 · 立刻就绪。消耗 %d 香火。" % price
	if not bool(status.get("rush_ready", false)):
		note += "当前香火不足。"
	return note

static func actionable(status: Dictionary) -> bool:
	return bool(status.get("ready", false)) or bool(status.get("rush_ready", false))

static func draw(canvas: CanvasItem, rect: Rect2, status: Dictionary, clock: float, glow: bool = true) -> void:
	var at:=rect.get_center();var radius:=rect.size.x*.5
	var ready:=bool(status.get("ready",false));var left:=float(status.get("left",0))
	if ready and glow:
		var beat:=.5+.5*sin(clock*4.5)
		canvas.draw_circle(at,radius+5+beat*2,Color(1,.75,.3,.12+beat*.10))
		canvas.draw_arc(at,radius+3,-PI/2,TAU-PI/2,40,Color(1,.86,.52,.8),2,true)
	var tex:=texture(String(status.get("icon","")))
	if tex!=null:canvas.draw_texture_rect(tex,rect,false,Color.WHITE if ready else Color(.72,.77,.77,.9))
	var remaining := clampf(left / maxf(.01, float(status.get("cooldown", 1))), 0.0, 1.0)
	if remaining >= 0.999:
		canvas.draw_circle(at, radius, Color(.025, .055, .065, .74))
	elif remaining > 0.001:
		var points:=PackedVector2Array([at])
		var start:float=-PI/2+TAU*(1.0-remaining)
		var steps := maxi(2, ceili(remaining * 48.0))
		for i in steps + 1:
			points.append(at + Vector2.from_angle(lerpf(start, TAU - PI / 2.0, float(i) / steps)) * radius)
		canvas.draw_colored_polygon(points,Color(.025,.055,.065,.74))
		canvas.draw_arc(at,radius,-PI/2,start,48,Color("#f6d98b"),2.2,true)
	elif not ready:canvas.draw_circle(at,radius,Color(.04,.07,.08,.35))
	if bool(status.get("rush_ready", false)):
		canvas.draw_arc(at, radius + 2.0, 0.0, TAU, 32, Color("#ffc763"), 2.4, true)
