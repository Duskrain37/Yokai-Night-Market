## 升阶扇形菜单：贴着草木画三片扇叶，不挡住战场，也不抢视野。
##
## 三片扇叶朝上张开（左上、正上、右上），每片写着这一路的名字、当前级数与下一级费用；
## 锁定或满级的那片会变暗并写原因。点扇叶升阶，点别处关掉。
class_name UpgradeFan
extends Control

signal picked(path_id: int)
signal skill_picked
signal ultimate_picked
signal dismissed

const UltimateFocus = preload("res://ui/ultimate_focus.gd")
const SkillArt = preload("res://ui/skill_art.gd")
const INNER := 47.0
const OUTER := 120.0
const SPREAD := 24.0
const GAP := 9.0

var plant = null
var sim: Sim
var entries: Array = []       # [{id, name, color, tier, ok, cost, desc, reason}]
var _hover := -1
var _time := 0.0
var _priority: OptionButton
var _mode: Button
var _ultimate_focus: UltimateFocus
var _evolve_button: Button
var _capstone_skill: Button
var _wish_path := 0
var _wish_status: Dictionary = {}
var _panel_skill: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 1
	if plant.is_ultimate:
		var power_plate := Ui.panel(0.98, Ui.GOLD_DIM, 10, 1)
		power_plate.custom_minimum_size.x = 274.0
		add_child(power_plate)
		power_plate.add_child(make_ultimate_focus(false))
	else:
		_evolve_button = Ui.button("终极进化", 14, 65, 22, true)
		_evolve_button.name = "UltimateEvolve"
		_evolve_button.add_theme_color_override("font_disabled_color", Color("#d4be88"))
		_evolve_button.hide()
		_evolve_button.pressed.connect(func(): ultimate_picked.emit())
		add_child(_evolve_button)
		_capstone_skill = make_capstone_skill(38)
		add_child(_capstone_skill)
	_priority=OptionButton.new()
	_priority.theme=Ui.make_theme()
	_priority.add_item("优先照料：自动选择")
	for card in sim.cards:_priority.add_item("优先照料："+String(card.def.name))
	_priority.item_selected.connect(func(index):
		if plant!=null:plant.seed_priority="" if index==0 else String(sim.cards[index-1].id))
	add_child(_priority)
	_mode=Ui.button("切换契约",17,300,34)
	_mode.pressed.connect(func():skill_picked.emit())
	add_child(_mode)


func _process(delta: float) -> void:
	_time += delta
	if plant!=null:
		if _ultimate_focus != null:
			var power_plate := _ultimate_focus.get_parent() as Control
			var width := power_plate.size.x
			var above := center() - Vector2(width * 0.5, 111.0)
			power_plate.position = Vector2(clampf(above.x, 12.0, size.x - width - 12.0), maxf(104.0, above.y))
		elif _evolve_button.visible:
			for i in entries.size():
				if not is_wish_entry(entries[i]):
					continue
				var angle := _petal_angle(i)
				_evolve_button.position = _point(88, angle) - _evolve_button.size * 0.5
				if _capstone_skill.visible:
					_capstone_skill.position = _point(19, angle) - _capstone_skill.size * 0.5
				break
		_priority.visible=plant.type=="watch-bloom" and plant.tier(3)>=1
		_mode.visible=plant.type=="vow-toad"
		if _priority.visible or _mode.visible:
			var controls_at := Vector2(clampf(center().x-155,12,size.x-322), minf(center().y+59,size.y-_effects_height()-55))
			_priority.position=controls_at;_priority.size=Vector2(310,35)
			_mode.position=controls_at;_mode.size=Vector2(310,35)
		if _priority.visible:
			var selected:=0
			for index in sim.cards.size():
				if sim.cards[index].id==plant.seed_priority:selected=index+1
			_priority.select(selected)
		if _mode.visible:
			var status:Dictionary=sim.active_skill_status(plant)
			var mode_name:String={"hoard":"蓄香","fire":"开火","overclock":"超频"}[plant.toad_mode]
			_mode.text="%s · %s" % [mode_name,"切换契约" if status.ready else "再等%.1f秒" % status.left]
			_mode.tooltip_text = SkillArt.rush_copy(status)
			if not _mode.tooltip_text.is_empty():
				_mode.text = "燃香催阵 · %d 香火" % int(status.rush_cost)
			_mode.disabled=not SkillArt.actionable(status) or (not entries.is_empty() and not bool(entries[0].get("panel_enabled",true)))
	queue_redraw()


func make_ultimate_focus(mobile: bool) -> Control:
	_ultimate_focus = UltimateFocus.new()
	_ultimate_focus.sim = sim
	_ultimate_focus.plant = plant
	_ultimate_focus.mobile = mobile
	_ultimate_focus.evolve_requested.connect(func(): ultimate_picked.emit())
	_ultimate_focus.skill_requested.connect(func(): skill_picked.emit())
	return _ultimate_focus


func make_capstone_skill(edge: int) -> Button:
	var button := Ui.button("", 14, edge, edge)
	button.name = "CapstoneSkill"
	button.hide()
	button.pressed.connect(func(): skill_picked.emit())
	button.draw.connect(func(): SkillArt.draw(button, Rect2(Vector2(4, 4), button.size - Vector2(8, 8)), _panel_skill, _time))
	return button


func is_wish_entry(entry: Dictionary) -> bool:
	return _wish_path > 0 and int(entry.get("id", 0)) == _wish_path


func refresh_ultimate(allow_skill: bool) -> void:
	if _ultimate_focus != null:
		_ultimate_focus.allow_skill = allow_skill
		_ultimate_focus.refresh()
		return
	_wish_path = Upgrades.capstone(plant.upgrades) if plant.wish_unlocked() else 0
	_wish_status = sim.ultimate_status(plant) if _wish_path > 0 else {}
	if _evolve_button != null:
		_evolve_button.visible = _wish_path > 0
		_evolve_button.disabled = not bool(_wish_status.get("ready", false))
	if _capstone_skill != null:
		_panel_skill = sim.active_skill_status(plant) if _wish_path > 0 else {}
		_capstone_skill.visible = _wish_path > 0 and int(_panel_skill.get("path", 0)) == _wish_path and bool(_panel_skill.get("unlocked", false))
		_capstone_skill.disabled = not allow_skill or not SkillArt.actionable(_panel_skill)
		_capstone_skill.tooltip_text = String(_panel_skill.get("name", ""))
		var note := SkillArt.rush_copy(_panel_skill)
		if not note.is_empty():
			_capstone_skill.tooltip_text += "\n" + note
			if not allow_skill:
				_capstone_skill.tooltip_text += "\n在草木的技能图标上右键触发。"
		_capstone_skill.queue_redraw()


func center() -> Vector2:
	if plant == null:
		return Vector2.ZERO
	return preload("res://scripts/plant_regions.gd").foot(plant,sim.rows)-Vector2(0,Geo.cell_h(sim.rows)*.3*Geo.scale_at_flat(plant.pos,sim.rows))


func _petal_angle(index: int) -> float:
	var count := maxi(1, entries.size())
	return -90.0 + (float(index) - (count - 1) * 0.5) * (SPREAD * 2.0 + GAP)


func _point(radius: float, degrees: float) -> Vector2:
	var a := deg_to_rad(degrees)
	return center() + Vector2(cos(a), sin(a)) * radius


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		accept_event()
		dismissed.emit()
		return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var hit := hit_test(event.position)
	if hit >= 0:
		accept_event()
		if is_wish_entry(entries[hit]):
			if bool(_wish_status.get("ready", false)):
				ultimate_picked.emit()
		elif bool(entries[hit].get("has_skill",false)) and skill_rect(hit).grow(3).has_point(event.position):skill_picked.emit()
		else:picked.emit(int(entries[hit]["id"]))
		return
	accept_event()
	dismissed.emit()


func _has_point(pos: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(pos)


func hit_test(pos: Vector2) -> int:
	var offset := pos - center()
	var dist := offset.length()
	if dist < INNER or dist > OUTER + 8.0:
		return -1
	var angle := rad_to_deg(atan2(offset.y, offset.x))
	for i in entries.size():
		var mid := _petal_angle(i)
		var delta := wrapf(angle - mid, -180.0, 180.0)
		if absf(delta) <= SPREAD and dist <= OUTER + (8.0 if i == _hover else 0.0):
			return i
	return -1


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hit := -1
		if visible:
			hit = hit_test(event.position)
		if hit != _hover:
			_hover = hit
			queue_redraw()


func _draw() -> void:
	if plant == null:
		return
	if plant.is_ultimate:
		_draw_effects()
		return
	if entries.is_empty():
		if not sim.plant_recap_lines(plant).is_empty():
			_draw_effects()
		return
	var origin := center()
	# 起点小环：告诉玩家"这是这株草木的菜单"
	draw_arc(origin, INNER - 8.0, 0.0, TAU, 28,
		Color(1.0, 0.86, 0.55, 0.25 + 0.05 * sin(_time * 3.0)), 1.6)
	draw_circle(origin, 4.0, Color(1.0, 0.86, 0.55, 0.5))
	for i in entries.size():
		_draw_petal(i)
	_draw_legend()
	_draw_effects()
	_draw_tooltip()


func _draw_petal(index: int) -> void:
	var entry: Dictionary = entries[index]
	var mid := _petal_angle(index)
	var color: Color = entry["color"]
	var wish := is_wish_entry(entry)
	var ok := bool(_wish_status.get("ready", false)) if wish else bool(entry["ok"])
	var hovered := index == _hover
	var segments := 10
	var outer := OUTER + (8.0 if hovered else 0.0)
	var points := PackedVector2Array()
	for s in segments + 1:
		var a := mid - SPREAD + (SPREAD * 2.0) * float(s) / segments
		points.append(_point(outer, a))
	for s in segments + 1:
		var a := mid + SPREAD - (SPREAD * 2.0) * float(s) / segments
		points.append(_point(INNER, a))
	var alpha := (0.42 if ok else 0.13) + (0.12 if hovered else 0.0)
	var lacquer := Color(0.11, 0.12, 0.105, 0.96).lerp(color, alpha * 0.27)
	draw_colored_polygon(points, lacquer)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, Color(Ui.GOLD_DIM, 0.93 if ok else 0.45), 2.2 if hovered else 1.3, true)
	var band := PackedVector2Array()
	for segment in segments + 1:
		band.append(_point(outer - 5, mid - SPREAD + 3 + (SPREAD * 2 - 6) * float(segment) / segments))
	draw_polyline(band, Color(color.lerp(Ui.GOLD_BRIGHT, 0.44), alpha + 0.22), 1.1, true)
	var seal := _point(outer - 10.0, mid)
	draw_colored_polygon(PackedVector2Array([seal + Vector2(-3, 0), seal + Vector2(0, -4),
		seal + Vector2(3, 0), seal + Vector2(0, 4)]), Color(Ui.GOLD_BRIGHT, alpha + 0.32))
	# 填充一层颜色，越靠外越淡
	for s in segments:
		var a0 := mid - SPREAD + (SPREAD * 2.0) * float(s) / segments
		var a1 := mid - SPREAD + (SPREAD * 2.0) * float(s + 1) / segments
		var quad := PackedVector2Array([
			_point(INNER, a0), _point(outer, a0), _point(outer, a1), _point(INNER, a1),
		])
		draw_colored_polygon(quad, Color(color.r, color.g, color.b, alpha * 0.55))
	# 名字与费用都压在这一片的质心上、上下错开两行：左右两片也不会互相压字
	var font := Ui.medium_font()
	var body := Ui.body_font()
	var anchor := _point((INNER + outer) * 0.56, mid)
	if wish:
		anchor = _point(88, mid)
		for line in [["愿力 %d" % plant.wish_total(), -15.0], ["%d 香火" % int(_wish_status.get("cost", 0)), 24.0]]:
			var width := font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(font, anchor + Vector2(-width * 0.5, line[1]), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.GOLD_BRIGHT)
		return
	if bool(entry.get("has_skill",false)):
		var status:Dictionary=sim.active_skill_status(plant)
		if not bool(entry.get("panel_enabled",true)):
			status.ready = false
			status.rush_ready = false
		SkillArt.draw(self,skill_rect(index),status,_time)
		var tag := "催阵" if int(status.get("rush_cost", 0)) > 0 else ("唯一" if bool(status.unique) else "主动")
		var label_at:=_point(INNER+10,mid)
		draw_string(body,label_at+Vector2(-12,6),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Ui.GOLD_BRIGHT)
		return
	var name_text := String(entry["name"])
	var name_w := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		Ui.font_size(15)).x
	draw_string(font, anchor + Vector2(-name_w * 0.5, -2.0), name_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.font_size(15),
		Color(1, 0.96, 0.86, 0.95) if ok else Color(0.8, 0.76, 0.66, 0.8))
	var sub := ""
	var sub_color := Color(0.95, 0.85, 0.66, 0.95)
	if ok:
		sub = "%d 香火" % int(entry["cost"])
		if sim.is_dawn_active():
			sub_color = Color("#ffe4a6")
		if not bool(entry.get("affordable", true)):
			sub_color = Color(0.9, 0.5, 0.42, 0.95)
	else:
		sub = String(entry["reason"])
		match String(entry.get("kind","")):
			"maxed":sub="已到三阶"
			"locked":sub="两路已选"
			"locked3":sub="三阶已锁"
		sub_color = Color(0.72, 0.68, 0.58, 0.8)
	var sub_w := body.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.font_size(12)).x
	draw_string(body, anchor + Vector2(-sub_w * 0.5, 13.0), sub,
		HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.font_size(12), sub_color)
	# 级数点：贴在内缘
	var dots_pos := _point(INNER + 12.0, mid)
	for t in 3:
		var filled := t < int(entry["tier"])
		var p := dots_pos + Vector2((t - 1) * 8.0, 0.0)
		if filled:
			draw_circle(p, 2.6, color)
		else:
			draw_arc(p, 2.6, 0.0, TAU, 10, Color(color.r, color.g, color.b, 0.5), 1.0)


## 悬停某片扇叶时，在上方浮一张纸条，写下一级叫什么、做什么
func _draw_tooltip() -> void:
	if _hover < 0 or _hover >= entries.size():
		return
	var entry: Dictionary = entries[_hover]
	var wish := is_wish_entry(entry)
	var text := String(_wish_status.get("reason", "") if wish else entry.get("next_desc", ""))
	if not wish and bool(entry.get("has_skill", false)):
		var rush := SkillArt.rush_copy(sim.active_skill_status(plant))
		if not rush.is_empty():
			if not bool(entry.get("panel_enabled", true)):
				rush += "在草木的技能图标上右键触发。"
			text = rush + " " + text
	if not wish and not bool(entry.get("ok",false)) and not bool(entry.get("has_skill",false)):
		text=String(entry.get("reason",""))+"。"+text
	if text == "":
		return
	var title := "终极进化条件" if wish else "%s · %s" % [String(entry["name"]),
		String(entry.get("next_name", "")) if String(entry.get("next_name", "")) != "" \
		else "已满"]
	var font := Ui.medium_font()
	var body := Ui.body_font()
	var max_w := 300.0
	var lines := _wrap(body, text, 15, max_w)
	var h := 26.0 + float(lines.size()) * 20.0 + 10.0
	var w := max_w + 20.0
	var anchor := _point(OUTER + 26.0, _petal_angle(_hover))
	var position_on_screen := Vector2(anchor.x - w * 0.5, anchor.y - h)
	if position_on_screen.y < 12.0:
		var side := 1.0 if center().x < size.x * 0.5 else -1.0
		position_on_screen.x = center().x + side * (OUTER + 16.0 + w * 0.5) - w * 0.5
		position_on_screen.y = anchor.y - h * 0.5
	var rect := Rect2(Vector2(clampf(position_on_screen.x, 12.0, size.x - w - 12.0),
		clampf(position_on_screen.y, 12.0, size.y - h - 16.0)), Vector2(w, h))
	draw_style_box(MarketArt.surface("paper", "normal", Vector2.ZERO), rect)
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, rect.position + Vector2(w * 0.5 - tw * 0.5, 20.0), title,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.22, 0.13, 0.09))
	for i in lines.size():
		draw_string(body, rect.position + Vector2(10.0, 40.0 + float(i) * 20.0),
			lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.30, 0.21, 0.14))


## 按像素宽度折行（中文按字切）
func _wrap(font: Font, text: String, size: int, max_w: float) -> Array:
	var lines: Array = []
	var line := ""
	for ch in text:
		var probe = line + ch
		if font.get_string_size(probe, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
			lines.append(line)
			line = ch
		else:
			line = probe
	if line != "":
		lines.append(line)
	return lines


func _draw_legend() -> void:
	# 菜单下端一行说明，贴着草木，不铺满屏
	var origin := center()
	var text := "最多两路 · 一路可到三阶"
	if bool(plant.dual_capstone):
		text = "最多两路 · 两路均可到三阶"
	if sim.is_dawn_active():
		text += " · 天明八折"
	var font := Ui.body_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var at := origin + Vector2(-width * 0.5, 46.0)
	Ui.draw_plate(self, Rect2(at + Vector2(-8, -14), Vector2(width + 16, 19)),
		Color(0.09, 0.09, 0.075, 0.87), Ui.GOLD_DIM, 9, 1)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ui.GOLD_BRIGHT)


func _status_lines() -> PackedStringArray:
	var lines := sim.plant_effect_lines(plant, plant.is_ultimate)
	if lines.is_empty():
		lines.append("当前没有额外增益或减益")
	var recap := sim.plant_recap_lines(plant)
	recap.append_array(lines)
	return recap


func _draw_effects() -> void:
	if sim == null:
		return
	var lines := _status_lines()
	var wrapped:Array=[]
	for text in lines:wrapped.append_array(_wrap(Ui.body_font(),text,Ui.font_size(15),310))
	lines=wrapped
	var columns := 2 if lines.size() > 5 else 1
	var row_count := ceili(float(lines.size()) / columns)
	var column_width := 330.0
	var row_height := float(Ui.font_size(15) + 5)
	var w := 20.0 + column_width * columns
	var h := 38.0 + row_height * row_count
	var origin := center()
	var at := Vector2(clampf(origin.x - w * 0.5, 12.0, size.x - w - 12.0),
		minf(origin.y + (104.0 if plant.type=="vow-toad" or (plant.type=="watch-bloom" and plant.tier(3)>=1) else 56.0), size.y - h - 10.0))
	Ui.draw_plate(self, Rect2(at, Vector2(w, h)), Color("#1b211f"), Ui.GOLD_DIM, 12, 2)
	draw_string(Ui.display_font(), at + Vector2(13, 23), "草木状态",
		HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.font_size(17), Ui.GOLD_BRIGHT)
	draw_line(at + Vector2(13, 29), at + Vector2(w - 13, 29), Ui.GOLD_DIM, 1.0, true)
	for i in lines.size():
		var text := lines[i]
		_draw_effect_text(at + Vector2(13 + int(i / row_count) * column_width,
			31 + float(i % row_count + 1) * row_height), text)

var _effect_numbers := RegEx.create_from_string("[0-9]+(?:\\.[0-9]+)?%?")

func _draw_effect_text(at: Vector2, text: String) -> void:
	var font := Ui.body_font()
	var size_px := Ui.font_size(15)
	var harmful := ("降低" in text and "受到的伤害降低" not in text) or "沉睡" in text or "封印" in text
	var body := Ui.WARN if harmful else Ui.TEXT
	var cursor := 0
	for n in _effect_numbers.search_all(text):
		var segment := text.substr(cursor, n.get_start() - cursor)
		var context := segment
		for delimiter in ["·", "、", "，", "（"]:
			if context.contains(delimiter): context = context.get_slice(delimiter,context.get_slice_count(delimiter)-1)
		draw_string(font,at,segment,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,body)
		at.x += font.get_string_size(segment,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
		var ink := Color("#daa58d") if harmful else Color("#ddc5a0")
		if "攻击速度" in context: ink = Color("#8bcfc1")
		elif "生产间隔" in context or "生产速度" in context: ink = Color("#bbb5ee")
		elif "产出" in context or "香火" in context: ink = Color("#d5cf82")
		elif "伤害" in context: ink = Color("#f0bd7d")
		elif "护盾" in context or "罩" in text or "伞盾" in text or "愿盾" in text: ink = Color("#9cbdda")
		var number := n.get_string()
		draw_string(font,at,number,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,ink)
		at.x += font.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
		cursor = n.get_end()
	draw_string(font,at,text.substr(cursor),HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,body)

func _effects_height() -> float:
	var count:=0
	for line in _status_lines():
		count += _wrap(Ui.body_font(), line, Ui.font_size(15), 310).size()
	count=maxi(1,count)
	return 38.0+(Ui.font_size(15)+5)*ceili(float(count)/(2 if count>5 else 1))

func skill_rect(index: int) -> Rect2:
	return Rect2(_point(OUTER-28,_petal_angle(index))-Vector2(20,20),Vector2(40,40))
