extends Control
const EndlessUI = preload("res://ui/endless_ui.gd")
var game
var font: Font

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	font=Ui.body_font()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if game.sim==null or game.sim.boss==null:return
	var members: Array=game.sim.active_bosses()
	if members.size()>1:
		for index in members.size():_draw_member(members[index],index,members.size())
		return
	var boss=game.sim.boss
	if game.mobile:
		if game.hud!=null and game.hud._banner_band!=null and game.hud._banner_band.visible:return
		_draw_mobile(boss)
		return
	var left = 400.0
	var top = 148.0
	var width = 820.0
	draw_style_box(MarketArt.surface("panel", "normal", Vector2.ZERO), Rect2(left, top, width, 61.0))
	var ratio = clampf(float(boss.hp) / maxf(1.0, float(boss.max_hp)), 0.0, 1.0)
	var trough = Rect2(left + 24.0, top + 33.0, width - 48.0, 16.0)
	Ui.draw_gauge(self, trough, ratio, Color("#a94c36"))
	_draw_pending_thresholds(boss, trough)
	var status = " · 退散" if not boss.alive() else (" · 露出破绽，受到的伤害增加 25%" if boss.state == "recovery" else "")
	var title := "%s · 第 %d、%d 行%s" % [String(boss.config.name), int(boss.body_row) + 1, int(boss.body_row) + 2, status]
	draw_string(font, Vector2(left + 28, top + 26), title, HORIZONTAL_ALIGNMENT_LEFT, width - 265.0,
		Ui.fit_font(font, title, width - 265.0, Ui.font_size(17)), Color("#f1d9ad"))
	_draw_hp(boss, Vector2(left + width - 228, top + 25), 200, 15)

func _draw_mobile(boss) -> void:
	var rect:=Rect2(300,138,1116,84)
	Ui.draw_plate(self,rect,Color("#151c23"),Color("#a78353"),22,2)
	var ratio:=clampf(float(boss.hp)/maxf(1.0,float(boss.max_hp)),0,1)
	var trough:=Rect2(rect.position+Vector2(24,55),Vector2(rect.size.x-48,18))
	Ui.draw_gauge(self,trough,ratio,Color("#a94c36"))
	for threshold in boss.config.major_thresholds:
		draw_circle(Vector2(trough.position.x+trough.size.x*float(threshold),trough.get_center().y),4,Color("#806446") if boss.fired.has(threshold) else Color("#f3ce8b"))
	var suffix:=" · 退散" if not boss.alive() else (" · 破绽" if boss.state=="recovery" else "")
	draw_string(font,rect.position+Vector2(24,37),String(boss.config.name)+suffix,HORIZONTAL_ALIGNMENT_LEFT,750,Ui.font_size(28),Ui.GOLD_BRIGHT)
	_draw_hp(boss, rect.position + Vector2(800, 36), 292, Ui.font_size(23))

func member_rect(index: int,count: int) -> Rect2:
	var columns:=mini(2,count)
	var width:=1110.0/columns-10.0
	return Rect2(350.0+(index%columns)*(width+10.0),148.0+int(index/columns)*64.0,width,60)

func _draw_member(boss, index: int, count: int) -> void:
	var rect:=member_rect(index,count)
	draw_style_box(MarketArt.surface("panel", "normal", Vector2.ZERO), rect)
	var trough:=Rect2(rect.position+Vector2(18,37),Vector2(rect.size.x-36,13))
	Ui.draw_gauge(self,trough,clampf(boss.hp/maxf(1.0,boss.max_hp),0,1),Color("#ae493d") if index%2==0 else Color("#965b94"))
	if game.mobile:
		var status := "退散" if not boss.alive() else ("蓄势" if boss.state in ["small_warning", "major_warning", "major_hits"] else "")
		draw_string(font, rect.position + Vector2(18, 25), "%s · %s %s" % [String(boss.config.name), str(index + 1), status],
			HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 170, Ui.font_size(16), Ui.GOLD_BRIGHT)
		_draw_hp(boss, rect.position + Vector2(rect.size.x - 170, 25), 150, 14)
		for threshold in boss.config.major_thresholds:
			draw_circle(Vector2(trough.position.x + trough.size.x * float(threshold), trough.get_center().y),
				3, Color("#806446") if boss.fired.has(threshold) else Ui.GOLD_BRIGHT)
		return
	var status := " · 退散" if not boss.alive() else (" · 蓄势" if boss.state in ["small_warning", "major_warning", "major_hits"] else "")
	var identity := int(boss.encounter_slot) + 1
	var title := "影 %d · %s · 第 %d、%d 行%s" % [identity, String(boss.config.name), int(boss.body_row) + 1, int(boss.body_row) + 2, status]
	var title_color := Color("#f2cf8f") if identity == 1 else Color("#deb1d9")
	var title_width := rect.size.x - 195.0
	draw_string(font, rect.position + Vector2(18, 25), title, HORIZONTAL_ALIGNMENT_LEFT, title_width,
		Ui.fit_font(font, title, title_width, Ui.font_size(16)), title_color)
	_draw_hp(boss, rect.position + Vector2(rect.size.x - 170, 25), 150, 14)
	_draw_pending_thresholds(boss, trough)

func _draw_pending_thresholds(boss, trough: Rect2) -> void:
	if not boss.alive():
		return
	var fill := trough.grow(-2.0)
	for threshold in boss.config.major_thresholds:
		if boss.fired.has(threshold):
			continue
		var x := roundf(fill.position.x + fill.size.x * float(threshold))
		var top := Vector2(x, trough.position.y - 2.0)
		var bottom := Vector2(x, trough.end.y + 2.0)
		draw_line(top, bottom, Color("#38281d"), 5.0)
		draw_line(top, bottom, Color("#f3ce8b"), 2.0)


func _draw_hp(boss, at: Vector2, width: float, preferred: int) -> void:
	var text := "%s / %s" % [EndlessUI.compact(boss.hp), EndlessUI.compact(boss.max_hp)]
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, width,
		Ui.fit_font(font, text, width, preferred), Ui.TEXT)
