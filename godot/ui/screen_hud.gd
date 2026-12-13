## 局内界面：香火、卡槽、唤波/铲子/作弊/暂停、升阶面板、教学引导、暂停与结算。
##
## 与 v0.2.4 的布局差异（本轮的美术与排版优化）：
##  * 香火与波次放在左侧竖栏，工具按钮放在右侧竖栏，棋盘居中不遮不挡；
##  * 升阶从扇形菜单改为贴着草木的信息卡，三路状态、费用、锁定原因一屏读完；
##  * 所有数值（含教学文案里的升阶费用）都从数据表取，不再写死。
extends Control
const Art = preload("res://ui/market_art.gd")
const SimingVisuals = preload("res://scripts/siming_visuals.gd")
const EndlessUI = preload("res://ui/endless_ui.gd")
const MarketConfirmation = preload("res://ui/market_confirmation.gd")

var game = null
var result_mode = false
var pause_mode_ui = false
var won = false
var result: Dictionary = {}

var card_selected = -1
var shovel_mode = false
var focus_plant = null
var transplant_source = null
var cheat_open = false
var cheat_tab = "misc"
var spawn_type = "ghost"
var spawn_tier := "l"
var spawn_count = 1
var spawn_lane = -1
var _hover_card = -1

var _factor_label: Label = null
var _factor_alert: PanelContainer
var _factor_alert_body: Label
var _factor_alert_levels: Dictionary = {}
var _factor_alert_until := -1.0
var _sun_label: Label = null
var _wave_label: Label = null
var _hint_label: Label = null
var _banner_label: Label = null
var _banner_sub: Label = null
var _banner_band: ColorRect = null
var _banner_t = 0.0
var _card_nodes: Array = []
var _card_tray: HBoxContainer
var _hud_furniture: Control
var _endless_shop_view: Control
var _tool_wave: Button = null
var _tool_shovel: Button = null
var _shovel_cursor: Image = null
var _tool_cheat: Button = null
var _fan: UpgradeFan = null
var _confirmation: ColorRect
var _pause_click_away: Node
var _shell_panel: PanelContainer
var _shell_host = null
var _shell_value: Label
var _fan_sig = ""
var _fan_rows: Array = []
var _cheat_panel: PanelContainer = null
var _tutorial_panel: PanelContainer = null
var _tutorial_label: Label = null
var _lantern_status: PanelContainer
var _lantern_status_line: Label
var _lantern_status_progress: ProgressBar
var _tutorial_dots: Control = null
var _tutorial_almanac: Button = null
var _tutorial_help: Button = null
var _tutorial_skip: Button = null
var _tutorial_next: Button = null
var _tutorial_tasks_box: VBoxContainer = null
var _tutorial_task_sig := ""
var _wave_pips: Control = null
var _endless_preview: PanelContainer
var _endless_preview_values: Dictionary = {}
var _endless_preview_wave := 0
var _danger: Control = null
var _tooltip: Label = null
var _speed_pills: Array = []
var _placement_signature := Vector4i(-1, -1, -1, -1)
var _placement_warnings: Dictionary = {}

const SPEEDS = [0.1, 1.0, 1.5, 2.0, 3.0]
# 所有模式常驻慢放档，正式局不记作作弊。
const SPEEDS_TRAINING = SPEEDS


static func _speed_text(value: float) -> String:
	if is_equal_approx(value, round(value)):
		return str(int(round(value)))
	return String.num(value, 1)


## 局内直接切速度：写回设置，下次开局沿用
func _set_speed(value: float) -> void:
	if game == null:
		return
	game.apply_speed(value)
	game.set_setting("speed", value)
	if game.tutorial_active and game.sim != null and not is_equal_approx(value, 1.0):
		game.sim.tutorial_task("speed")
	game.play_sfx("click")
	refresh()


func step_speed(direction: int) -> void:
	var choices: Array = SPEEDS_TRAINING if game.speed_floor() < 1.0 else SPEEDS
	var current := choices.find(game.speed)
	_set_speed(float(choices[clampi(current + direction, 0, choices.size() - 1)]))


func _refresh_speed_pills() -> void:
	for pill in _speed_pills:
		var active := is_equal_approx(game.speed, float(pill.get_meta("speed_value")))
		if pill.get_meta("active", not active) != active:
			Ui.set_button_active(pill, active)
		pill.disabled = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if result_mode:
		_build_result()
		return
	if pause_mode_ui:
		_build_pause()
		return
	var realm_lights = preload("res://ui/lantern_realm_hud_fx.gd").new()
	realm_lights.game = game
	add_child(realm_lights)
	_build_hud()
	if _banner_band != null:
		_banner_band.draw.connect(_draw_ultimate_banner)
	refresh()


# ── 主 HUD ──────────────────────────────────────────────────────────────────
func _build_hud() -> void:
	var sim: Sim = game.sim
	if not game.mobile:
		var furniture = Control.new()
		_hud_furniture = furniture
		furniture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		furniture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		furniture.draw.connect(func():
			furniture.draw_style_box(Art.surface("panel", "normal", Vector2.ZERO), Rect2(14, 12, 270, 190))
			var count := sim.cards.size()
			var tray_width := minf(986, count * _card_width(count) + maxi(0, count - 1) * _card_spacing(count) + 20)
			furniture.draw_style_box(Art.surface("panel", "normal", Vector2.ZERO), Rect2(294 + (986 - tray_width) / 2, 12, tray_width, 132))
			furniture.draw_style_box(Art.surface("panel", "normal", Vector2.ZERO), Rect2(1290, 12, 196, 78)))
		add_child(furniture)
	# 左侧经济栏
	var left = VBoxContainer.new()
	left.position = Vector2(26, 22)
	left.add_theme_constant_override("separation", 10)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)

	var sun_row = HBoxContainer.new()
	sun_row.add_theme_constant_override("separation", 10)
	left.add_child(sun_row)
	var sun_seal = Control.new()
	sun_seal.custom_minimum_size = Vector2(76, 76)
	sun_seal.size = Vector2(76, 76)
	sun_row.add_child(sun_seal)
	var seal_panel = Panel.new()
	seal_panel.add_theme_stylebox_override("panel",
		Ui.flat(Color(0.05, 0.09, 0.11, 0.86), Ui.GOLD_DIM, 38, 2))
	seal_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	sun_seal.add_child(seal_panel)
	_sun_label = Ui.strong("225", 26, Ui.GOLD_BRIGHT)
	_sun_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sun_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sun_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	sun_seal.add_child(_sun_label)

	var sun_text = Ui.vbox(0)
	sun_row.add_child(sun_text)
	sun_text.add_child(Ui.label("香火", 18, Ui.TEXT_DIM))
	_wave_label = Ui.label("第 1 / 4 大波", 17, Ui.TEXT)
	sun_text.add_child(_wave_label)

	_danger=preload("res://ui/threat_meter.gd").new()
	_danger.custom_minimum_size=Vector2(112,16)
	left.add_child(_danger)

	_wave_pips = Control.new()
	_wave_pips.custom_minimum_size = Vector2(258, 53)
	_wave_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_pips.draw.connect(_draw_wave_pips)
	left.add_child(_wave_pips)

	if not game.mobile:
		_build_endless_preview(left)
		_lantern_status = Ui.panel(.94, Color("#b99154"))
		_lantern_status.name = "LanternRealmStatus"
		_lantern_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left.add_child(_lantern_status)
		var realm_column := Ui.vbox(4)
		_lantern_status.add_child(realm_column)
		_lantern_status_line = Ui.label("", 16, Ui.GOLD_BRIGHT)
		realm_column.add_child(_lantern_status_line)
		_lantern_status_progress = ProgressBar.new()
		_lantern_status_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lantern_status_progress.show_percentage = false
		_lantern_status_progress.max_value = 1.0
		_lantern_status_progress.step = 0.0
		_lantern_status_progress.custom_minimum_size.y = 5
		_lantern_status_progress.add_theme_stylebox_override("background", Ui.flat(Color("#132a2b"), Color("#635b46"), 4, 1))
		_lantern_status_progress.add_theme_stylebox_override("fill", Ui.flat(Color("#ce9f54"), Color.TRANSPARENT, 4, 0))
		realm_column.add_child(_lantern_status_progress)
		_lantern_status.hide()

	# 建议压在灯笼与屋檐上会看不清：给一块窄暗底，字用亮色
	var hint_plate = PanelContainer.new()
	hint_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_plate.add_theme_stylebox_override("panel", Ui.flat(
		(Color(0.05, 0.06, 0.08, 0.62) if game.mobile else Ui.NOTICE_PLATE), Color(Ui.GOLD_DIM.r, Ui.GOLD_DIM.g,
			Ui.GOLD_DIM.b, 0.28), 6, 1))
	left.add_child(hint_plate)
	_hint_label = Ui.label("", 17, Color(0.94, 0.90, 0.82)) if game.mobile else Ui.explanation("", 17)
	_hint_label.custom_minimum_size = Vector2(258, 0)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_plate.add_child(_hint_label)

	if sim.difficulty=="nightmare" and sim.factor_points()>0:
		var factor_plate:=preload("res://ui/danger_art.gd").new()
		factor_plate.set_risk(preload("res://data/nightmare.gd").danger_band(sim.factor_points()),3,true)
		factor_plate.position=Vector2(18,340);factor_plate.custom_minimum_size=Vector2(220,0)
		factor_plate.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(factor_plate)
		_factor_label=Ui.label("",14,Ui.GOLD_BRIGHT)
		_factor_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_factor_label.custom_minimum_size=Vector2(184,0)
		factor_plate.add_child(_factor_label)
		_factor_alert = Ui.panel(.98, Color("#d08b48"))
		_factor_alert.name = "NightmareLimitWarning"
		_factor_alert.position = Vector2(18,505)
		_factor_alert.custom_minimum_size.x = 220
		_factor_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var warning_box := Ui.vbox(4)
		warning_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		warning_box.add_child(Ui.strong("夜契将触限", 17, Color("#ffd090")))
		_factor_alert_body = Ui.label("", 14, Ui.TEXT)
		_factor_alert_body.custom_minimum_size.x = 184
		_factor_alert_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warning_box.add_child(_factor_alert_body)
		_factor_alert.add_child(warning_box)
		_factor_alert.hide()
		add_child(_factor_alert)
	# 卡槽
	var cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 5)
	cards.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cards.anchor_left = 0.0
	cards.anchor_right = 1.0
	cards.offset_left = 292.0
	cards.offset_right = -300.0
	cards.offset_top = 18.0
	cards.offset_bottom = 138.0
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cards)
	_card_tray = cards
	refresh_cards()

	# 卡槽右边的战斗速度：随时切，含 0.1x 救场档
	var speed_box := VBoxContainer.new()
	speed_box.add_theme_constant_override("separation", 4)
	speed_box.position = Vector2(1292, 16)
	speed_box.custom_minimum_size = Vector2(200, 0)
	speed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(speed_box)
	var speed_title := Ui.label("战斗速度", 13, Ui.TEXT_DIM)
	speed_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_box.add_child(speed_title)
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 4)
	speed_box.add_child(speed_row)
	for value in SPEEDS:
		var pill := Ui.button(_speed_text(value), 14, 36, 34)
		pill.set_meta("speed_value", value)
		pill.set_meta("style_padding", Vector2(5, 6))
		pill.pressed.connect(func(): _set_speed(value))
		speed_row.add_child(pill)
		_speed_pills.append(pill)

	# 右侧工具
	var tools = VBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	tools.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tools.offset_left = -96.0
	tools.offset_right = -26.0
	tools.offset_top = 22.0
	add_child(tools)
	_tool_wave = _tool_button("唤波", "提前放下一波恶客", func(): _on_quick_wave())
	tools.add_child(_tool_wave)
	_tool_shovel = _tool_button("", "起土铲 · 移除草木，先拆外面的龟甲罩", func(): _on_shovel())
	var tool_art: Texture2D = load("res://assets/sprites/lotus-trowel.png")
	_tool_shovel.icon = tool_art
	_tool_shovel.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tool_shovel.expand_icon = true
	_tool_shovel.add_theme_constant_override("icon_max_width", 42)
	if tool_art != null and DisplayServer.get_name() != "headless":
		_shovel_cursor = tool_art.get_image()
		_shovel_cursor.resize(48, 48, Image.INTERPOLATE_LANCZOS)
	tools.add_child(_tool_shovel)
	_tool_cheat = _tool_button("作弊", "功能与召唤", func(): _toggle_cheat())
	_tool_cheat.visible = bool(game.settings.get("cheats", false)) or sim.training
	if sim.training:
		_tool_cheat.free()
		_tool_cheat=Ui.button("作弊",22,184,54,true);_tool_cheat.name="TrainingCheat"
		_tool_cheat.tooltip_text="训练功能与分阶召唤";_tool_cheat.pressed.connect(_toggle_cheat)
		_tool_cheat.position=Vector2(1292,99);add_child(_tool_cheat)
	else:tools.add_child(_tool_cheat)
	var pause_button = _tool_button("暂停", "Esc 暂停", func(): game.toggle_pause())
	tools.add_child(pause_button)

	# 横幅
	_banner_band = ColorRect.new()
	_banner_band.color = Color(0.02, 0.02, 0.03, 0.78)
	_banner_band.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_band.anchor_left = 0.5
	_banner_band.anchor_right = 0.5
	_banner_band.offset_left = -560.0
	_banner_band.offset_right = 560.0
	_banner_band.offset_top = 128.0
	_banner_band.offset_bottom = 268.0
	_banner_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_band.visible = false
	add_child(_banner_band)
	_banner_sub = Ui.label("", 20, Ui.GOLD)
	_banner_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_sub.anchor_left = 0.5
	_banner_sub.anchor_right = 0.5
	_banner_sub.offset_left = -420.0
	_banner_sub.offset_right = 420.0
	_banner_sub.offset_top = 226.0
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_sub.modulate.a = 0.0
	add_child(_banner_sub)
	_banner_label = Ui.title("", 46, Ui.GOLD_BRIGHT)
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.anchor_left = 0.5
	_banner_label.anchor_right = 0.5
	_banner_label.offset_left = -420.0
	_banner_label.offset_right = 420.0
	_banner_label.offset_top = 140.0
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.modulate.a = 0.0
	add_child(_banner_label)
	move_child(_banner_band, 0)

	_tooltip = Ui.label("", 17, Ui.GOLD_BRIGHT)
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.visible = false
	add_child(_tooltip)

	if game.tutorial_active:
		_build_tutorial()


func _tool_button(text: String, tip: String, action: Callable) -> Button:
	var node = Ui.button(text, 17, 70, 56)
	node.tooltip_text = tip
	node.pressed.connect(action)
	return node


func _build_tutorial() -> void:
	_tutorial_panel = Ui.panel(0.92)
	_tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tutorial_panel.anchor_left = 0.5
	_tutorial_panel.anchor_right = 0.5
	_tutorial_panel.offset_left = -410.0
	_tutorial_panel.offset_right = 410.0
	_tutorial_panel.offset_top = -186.0
	_tutorial_panel.offset_bottom = -26.0
	# 面板宽度写死一档，避免内容多少把整块面板拉偏。
	_tutorial_panel.custom_minimum_size = Vector2(820, 0)
	add_child(_tutorial_panel)
	var row = Ui.hbox(16)
	_tutorial_panel.add_child(row)
	var column = Ui.vbox(6)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	_tutorial_label = Ui.strong("", 20, Ui.GOLD_BRIGHT)
	_tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_label.custom_minimum_size.x = 620
	column.add_child(_tutorial_label)
	_tutorial_tasks_box = Ui.vbox(3)
	column.add_child(_tutorial_tasks_box)
	_tutorial_dots = Control.new()
	_tutorial_dots.custom_minimum_size = Vector2(180, 12)
	_tutorial_dots.draw.connect(_draw_tutorial_dots)
	column.add_child(_tutorial_dots)
	var lesson_actions := Ui.vbox(8)
	row.add_child(lesson_actions)
	_tutorial_almanac = Ui.button("打开图鉴" if game.mobile else "翻开门道考", 17, 132, 38, true)
	_tutorial_almanac.pressed.connect(func():
		if game.mobile:
			game.open_almanac("plant")
			game.sim.tutorial_task("almanac")
		else:
			game.open_almanac("guide"))
	_tutorial_almanac.hide()
	lesson_actions.add_child(_tutorial_almanac)
	_tutorial_help = Ui.button("打开作弊菜单", 17, 132, 38)
	_tutorial_help.pressed.connect(_toggle_cheat)
	_tutorial_help.hide()
	lesson_actions.add_child(_tutorial_help)
	if not game.mobile:
		_tutorial_next = Ui.button("下一步", 17, 132, 38, true)
		_tutorial_next.tooltip_text = "结束这段演示，继续学习下一种草木。"
		_tutorial_next.pressed.connect(func():
			if game.sim != null and game.sim.advance_tutorial_plant_demo():
				_refresh_tutorial())
		_tutorial_next.hide()
		lesson_actions.add_child(_tutorial_next)
	var quit = Ui.button("退出教程", 15, 132, 32)
	quit.pressed.connect(func(): game.back_to_menu())
	lesson_actions.add_child(quit)
	# 跳过教程放在卡槽正下方：玩家想走随时能走，不用先点暂停。
	_tutorial_skip = Ui.button("跳过教程", 15, 118, 30)
	_tutorial_skip.position = Vector2(741, 146)
	_tutorial_skip.pressed.connect(_ask_skip_tutorial)
	add_child(_tutorial_skip)
	# 手机版是竖屏布局，这块留给它的「退出教程」，桌面版才在卡槽下露出来。
	if game.mobile:
		_tutorial_skip.hide()


## 跳过之前先问一句：三课都能从开始界面重新进来，别让人以为再也看不到了。
func _ask_skip_tutorial() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.04, 0.74)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.z_index = 300
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := Ui.panel(0.98)
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var box := Ui.vbox(16)
	panel.add_child(box)
	box.add_child(Ui.title("要跳过教程吗", 30, Ui.GOLD_BRIGHT))
	var text := Ui.label("每一课都可以单独练习。跳过后，随时可以从封面进入「训练与教程」，再选想学的课程。", 18)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 500
	box.add_child(text)
	var row := Ui.hbox(12)
	box.add_child(row)
	var back := Ui.button("返回", 19, 0, 48)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(func(): shade.queue_free())
	row.add_child(back)
	var skip := Ui.button("确定跳过", 19, 0, 48, true)
	skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip.pressed.connect(func(): shade.queue_free(); game.back_to_menu())
	row.add_child(skip)
	Art.enter(panel, 0.18)


func _draw_tutorial_dots() -> void:
	var sim: Sim = game.sim
	if sim == null or sim.tutorial == null:
		return
	var lesson := int(sim.tutorial.get("lesson", 1))
	var step = String(sim.tutorial["step"])
	var order: Array = ["collect", "plant", "upgrade", "wall", "battle", "finishing"]
	if lesson == 2:
		order = Sim.TUTORIAL_PLANT_CELLS.keys()
		if step == "show": step = String(sim.tutorial.demo)
	elif lesson == 3:
		order = ["tasks"]
	elif lesson == 4:
		order = ["wish", "evolve", "skill", "finishing"]
	var index = order.find(step)
	for i in order.size():
		var color = Ui.GOLD if i <= index else Color(1, 1, 1, 0.25)
		_tutorial_dots.draw_circle(Vector2(8 + i * 22, 6), 5.0, color)


## One horizontal page of up to four major waves, each ending at a banner.
func _draw_wave_pips() -> void:
	var sim: Sim = game.sim
	if sim == null or sim.training or sim.tutorial != null:
		return
	if sim.endless_active:
		_draw_endless_status(sim)
		return
	var groups = Content.visible_wave_groups(sim.level, sim.displayed_wave_count())
	if groups.is_empty():
		return
	var start = int(groups.front()) * Content.WAVES_PER_GROUP
	var steps = groups.size() * Content.WAVES_PER_GROUP
	var progress = clampf(float(sim.wave_index - start), 0.0, float(steps))
	if sim.boss != null and sim.boss.alive():
		var boss_share = 1.0 - sim.boss.hp / maxf(1.0, sim.boss.max_hp)
		var boss_span = 1.0
		progress = steps - boss_span * (1.0 - boss_share)
	elif progress > 0.0 and progress < steps and sim.wave_index < sim.level.waves.size():
		var released_at = float(sim.level.waves[sim.wave_index - 1]["t"]) + sim.wave_time_offset
		var next_at = float(sim.level.waves[sim.wave_index]["t"]) + sim.wave_time_offset
		var fraction = (sim.time - released_at) / maxf(0.001, next_at - released_at)
		progress += clampf(fraction, 0.0, 0.99)
	var bar := Rect2(8, 27, 242, 10)
	Ui.draw_gauge(_wave_pips, bar, progress / steps, Color("#b65a3c"))
	var tip = Vector2(bar.position.x + bar.size.x * (progress / steps), bar.get_center().y)
	_wave_pips.draw_circle(tip, 4.0, Color("#eac478"))
	var font = Ui.body_font()
	for i in groups.size():
		var end_step = (i + 1) * Content.WAVES_PER_GROUP
		var x = bar.position.x + bar.size.x * float(end_step) / steps
		var active = progress > i * Content.WAVES_PER_GROUP
		var raised = progress >= end_step
		_draw_wave_flag(Vector2(x, bar.get_center().y), active, raised)
		var number = str(int(groups[i]) + 1)
		var width = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_wave_pips.draw_string(font, Vector2(x - width * 0.5, 50), number,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ui.GOLD_BRIGHT if active else Ui.TEXT_DIM)


func _draw_wave_flag(at: Vector2, active: bool, raised: bool) -> void:
	var gold = Color("#efd18c") if active else Color("#897653")
	var silk = Color("#c9593c") if raised else (Color("#8c4431") if active else Color("#443832"))
	var top = at + Vector2(0, -27)
	_wave_pips.draw_line(at + Vector2(0, 3), top, gold, 2, true)
	_wave_pips.draw_circle(top, 2.5, gold)
	var points := PackedVector2Array([
		top + Vector2(-1, 4), top + Vector2(-19, 3), top + Vector2(-16, 9),
		top + Vector2(-19, 15), top + Vector2(-1, 16)
	])
	_wave_pips.draw_colored_polygon(points, silk)
	points.append(points[0])
	_wave_pips.draw_polyline(points, gold, 1.0, true)
	_wave_pips.draw_line(top + Vector2(-13, 7), top + Vector2(-6, 8), gold, 1, true)
	_wave_pips.draw_line(top + Vector2(-13, 11), top + Vector2(-6, 12), gold, 1, true)


# ── 刷新 ────────────────────────────────────────────────────────────────────
func _draw_endless_status(sim: Sim) -> void:
	var resting: bool = sim.time < sim.endless_rest_until
	var to_boss := 4 if resting else posmod(-sim.endless_wave, 4)
	var caption := "整阵备战 · %d 秒" % ceili(sim.endless_rest_until - sim.time) if resting else (
		"恶首临阵" if to_boss == 0 else "距恶首还剩 %d 波" % to_boss)
	var font := Ui.medium_font()
	var font_px := 19 if game.mobile else Ui.font_size(16)
	_wave_pips.draw_string(font, Vector2(8, 18), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Ui.GOLD_BRIGHT)
	if not game.mobile and int(sim.endless_shop.counts.get("paper_decoy", 0)) > 0:
		var decoys := "纸符 %d 张" % int(sim.endless_shop.paper_decoys)
		_wave_pips.draw_string(font, Vector2(8, 18), decoys, HORIZONTAL_ALIGNMENT_RIGHT,
			_wave_pips.size.x - 16.0, Ui.font_size(15), Ui.TEXT_DIM)
	var pressure := sim.endless_pressure()
	var multiplier := "%.2f" % pressure if pressure < 100000.0 else EndlessUI.compact(pressure)
	var metrics := "压迫 %s×   纪录 %d 波" % [multiplier, sim.endless_record_best]
	_wave_pips.draw_string(font, Vector2(8, 45), metrics, HORIZONTAL_ALIGNMENT_LEFT, -1,
		Ui.fit_font(font, metrics, _wave_pips.size.x - 16, font_px), Ui.JADE_LIGHT)


func _build_endless_preview(left: VBoxContainer) -> void:
	_endless_preview = PanelContainer.new()
	_endless_preview.name = "EndlessNextWave"
	_endless_preview.custom_minimum_size.x = 258
	_endless_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_endless_preview.add_theme_stylebox_override("panel", Art.surface("panel", "normal", Vector2(12, 8)))
	left.add_child(_endless_preview)
	var box := Ui.vbox(4)
	_endless_preview.add_child(box)
	box.add_child(Ui.strong("下一波的基础倍率", 16, Ui.GOLD_BRIGHT))
	var metrics := Ui.hbox(8)
	box.add_child(metrics)
	for metric in [["hp", "气血"], ["count", "数量"], ["speed", "移速"]]:
		var column := Ui.vbox(0)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		metrics.add_child(column)
		var caption := Ui.label(String(metric[1]), 14, Ui.TEXT_DIM)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(caption)
		var value := Ui.strong("", 16, Ui.JADE_LIGHT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.clip_text = true
		column.add_child(value)
		_endless_preview_values[String(metric[0])] = value
	_endless_preview.hide()


func _refresh_endless_preview(sim: Sim) -> void:
	if _endless_preview == null:
		return
	_endless_preview.visible = sim.endless_active and sim.time < sim.endless_rest_until
	if not _endless_preview.visible:
		return
	var wave := sim.endless_wave + 1
	if wave == _endless_preview_wave:
		return
	_endless_preview_wave = wave
	var scaling := Content.endless_scaling(sim.level, wave)
	for key in _endless_preview_values:
		var value := float(scaling[key])
		var number := "%.2f" % value if value < 1000.0 else String.num_scientific(value)
		_endless_preview_values[key].text = "×" + number


func _card_width(count: int) -> int:
	return 63 if count >= 14 else (68 if count == 13 else 74)


func _card_spacing(count: int) -> int:
	return 4 if count > 12 else 5


func refresh_cards() -> void:
	if _card_tray == null or game.sim == null:
		return
	var cards: Array = game.sim.cards
	var unchanged := _card_nodes.size() == cards.size()
	if unchanged:
		for i in cards.size():
			if _card_nodes[i].card_id != String(cards[i].id):
				unchanged = false
				break
	if unchanged:
		return
	if card_selected >= 0 and (card_selected >= cards.size() or card_selected >= _card_nodes.size() \
			or _card_nodes[card_selected].card_id != String(cards[card_selected].id)):
		card_selected = -1
		transplant_source = null
	_hover_card = -1
	for old in _card_nodes:
		_card_tray.remove_child(old)
		old.queue_free()
	_card_nodes.clear()
	_placement_signature = Vector4i(-1, -1, -1, -1)
	_card_tray.add_theme_constant_override("separation", _card_spacing(cards.size()))
	for index in cards.size():
		var card := CardButton.new()
		card.index = index
		card.card_id = String(cards[index].id)
		card.hud = self
		card.custom_minimum_size = Vector2(_card_width(cards.size()), 116)
		_card_tray.add_child(card)
		_card_nodes.append(card)
	if _hud_furniture != null:
		_hud_furniture.queue_redraw()


func refresh_endless_shop() -> void:
	if game == null or game.mobile or result_mode or pause_mode_ui:
		return
	var sim: Sim = game.sim
	var opened := sim != null and sim.endless_shop_open()
	if opened and not is_instance_valid(_endless_shop_view):
		card_selected = -1
		transplant_source = null
		set_shovel_mode(false)
		close_fan()
		_endless_shop_view = preload("res://ui/endless_shop_view.gd").new()
		_endless_shop_view.game = game
		add_child(_endless_shop_view)
	elif not opened and is_instance_valid(_endless_shop_view):
		_endless_shop_view.hide()
		_endless_shop_view.queue_free()
		_endless_shop_view = null


func refresh() -> void:
	var sim: Sim = game.sim
	if sim == null or result_mode:
		return
	if not game.mobile and sim.endless_active:
		refresh_cards()
		refresh_endless_shop()
	_refresh_endless_preview(sim)
	_refresh_lantern_status(sim)
	if _factor_label!=null:
		_refresh_nightmare_limits(sim)
	if _sun_label != null:
		_sun_label.text = str(sim.sun)
		var font_size := Ui.fit_font(Ui.medium_font(), _sun_label.text, 68, Ui.font_size(26))
		if _sun_label.get_theme_font_size("font_size") != font_size:
			_sun_label.add_theme_font_size_override("font_size", font_size)
	var total = int(sim.level.get("waves", []).size())
	if _wave_label != null:
		var caption: String
		if sim.endless_active:
			caption = "无尽 · 第 %d 波" % maxi(1, sim.endless_wave)
		elif sim.boss!=null:
			caption = "第 %d 大波 · 恶首战" % Content.current_major_wave(sim.level, sim.displayed_wave_count())
		elif bool(sim.level.get("special",false)):
			caption = "第 %d / %d 大波" % [Content.current_major_wave(sim.level, sim.displayed_wave_count()), Content.wave_groups(sim.level)]
			if sim.special_opening():
				caption += " · 布阵"
		elif sim.training:
			caption = "训练场 · 手动召唤"
		elif total == 0:
			caption = "教学关"
		else:
			var groups = Content.wave_groups(sim.level)
			var group_now = Content.current_major_wave(sim.level,sim.displayed_wave_count())
			caption = "第 %d / %d 大波 · 第 %d 拨" % [group_now, groups,
				Content.wave_sub(maxi(0,sim.wave_index-1))]
		_wave_label.text = caption if game.mobile else caption.replace(" · ", "\n")
	if _danger!=null:
		_danger.values=[Content.checkpoint_threat(sim.level, sim.special_bosses_completed)] if bool(sim.level.get("special",false)) else [float(sim.level.get("threat",0))]
		_danger.queue_redraw()
	if _wave_pips != null:
		_wave_pips.queue_redraw()
	if _tool_wave != null and sim.endless_active:
		_tool_wave.disabled = not sim.endless_can_summon()
	_refresh_speed_pills()
	var placement := Vector4i(sim.wave_index, sim.plants.size(), sim.tiles.hash(), int(_has_shell_target(sim)))
	if placement != _placement_signature:
		_placement_signature = placement
		_refresh_card_placement(sim)
	for card in _card_nodes:
		var tip := String(_placement_warnings.get(card.card_id, Almanac.plant_pitch(card.card_id)))
		if not game.mobile:
			var shortcut: String = card._key_caption()
			if not shortcut.is_empty():
				tip = "快捷键 %s\n%s" % [shortcut, tip]
		var state := _card_state(card.index)
		if card.state != state or card.tooltip_text != tip or state.taught:
			card.tooltip_text = tip
			card.state = state
			card.queue_redraw()
	if _tool_shovel != null and _tool_shovel.get_meta("active", not shovel_mode) != shovel_mode:
		Ui.set_button_active(_tool_shovel, shovel_mode)
	if _hint_label != null:
		if sim.endless_active and sim.time < sim.endless_record_notice_until:
			_hint_label.text = "刷新本关无尽纪录！"
		else:
			_hint_label.text = "" if game.tutorial_active or not bool(game.settings.get("show_text_hints", true)) else _hint_text()
		_hint_label.get_parent().visible = not _hint_label.text.is_empty()
	if _banner_label != null:
		var ultimate := String(sim.banner.get("style", "")) == "ultimate"
		var banner_shift := (70.0 if sim.boss != null else 0.0) + (18.0 if ultimate else 0.0)
		_banner_band.offset_top = 128.0 + banner_shift
		_banner_band.offset_bottom = 268.0 + banner_shift
		_banner_sub.offset_top = 226.0 + banner_shift
		_banner_label.offset_top = 145.0 + banner_shift
		if not sim.banner.is_empty():
			var big = String(sim.banner["text"]) == "一大波恶客正在靠近"
			var ceremony := bool(sim.banner.get("ceremony", false))
			_banner_label.text = String(sim.banner["text"])
			_banner_label.add_theme_font_size_override("font_size", Ui.font_size(58 if ultimate else (64 if big else 46)))
			var span = 0.9 if big else 0.8
			var a = clampf(float(sim.banner["t"]) / span, 0.0, 1.0)
			_banner_label.modulate.a = a
			_banner_sub.text = "第 %d 大波 / 共 %d 大波" % [int(sim.banner.get("group", 1)),
				int(sim.banner.get("groups", 4))] if big else ""
			if not String(sim.banner.get("subtitle", "")).is_empty():
				_banner_sub.text = String(sim.banner.subtitle)
			_banner_sub.modulate.a = a
			_banner_band.visible = big or ceremony or not game.mobile
			if not game.mobile and not big and not ceremony and _banner_sub.text.is_empty():
				_banner_band.offset_bottom = 214.0 + banner_shift
			var band_color := Color(0.02, 0.03, 0.04, 0.80) if game.mobile else Ui.NOTICE_PLATE
			_banner_band.color = Color.TRANSPARENT if ultimate else band_color
			_banner_band.modulate.a = a * 0.85 if game.mobile and not ultimate else a
			if ultimate:
				_banner_band.queue_redraw()
		else:
			_banner_label.modulate.a = 0.0
			_banner_sub.modulate.a = 0.0
			_banner_band.visible = false
	if game.tutorial_active:
		_refresh_tutorial()
	if focus_plant != null and (focus_plant.dead or not sim.plants.has(focus_plant)):
		close_fan()
	elif _fan != null:
		_fan.refresh_ultimate(game.active_skill_panel_enabled())
		# 只有面板内容真的变了才重建：每帧重建会让按钮在按下与松开之间被释放，点不动。
		var signature = _fan_signature()
		if signature != _fan_sig:
			_sync_fan()
	if _shell_panel != null and is_instance_valid(_shell_panel):
		if _shell_host == null or _shell_host.dead or _shell_host.shell <= 0:
			close_fan()
		else:
			_shell_value.text = "耐久 %d / %d" % [ceili(_shell_host.shell), ceili(_shell_host.shell_max)]


func _draw_ultimate_banner() -> void:
	if game.sim == null:
		return
	var banner: Dictionary = game.sim.banner
	if String(banner.get("style", "")) == "ultimate":
		var stage := 1.0 - float(banner.t) / maxf(.01, float(banner["max"]))
		SimingVisuals.banner(_banner_band, _banner_band.size, stage)


func _refresh_lantern_status(sim: Sim) -> void:
	if _lantern_status == null:
		return
	var tier := sim.lantern_realm_tier
	_lantern_status.visible = tier > 0
	if tier == 0:
		return
	var low := maxf(sim.lantern_below_2_t, sim.lantern_below_3_t)
	if low > 0.0:
		var remaining := maxf(0.0, 8.0 - low)
		var target := "一境" if sim.lantern_below_2_t >= sim.lantern_below_3_t else "二境"
		_lantern_status_line.text = "还剩 %.1f 秒降到%s" % [remaining, target]
		_lantern_status_progress.value = remaining / 8.0
	elif tier < 3:
		var threshold := 2000 if tier == 1 else 5000
		var target := "二境" if tier == 1 else "三境"
		_lantern_status_line.text = "还差 %d 香火升到%s" % [maxi(0, threshold - int(sim.sun)), target]
		_lantern_status_progress.value = clampf(float(sim.sun) / threshold, 0.0, 1.0)
	else:
		_lantern_status_line.text = "不夜灯尊已升到三境"
		_lantern_status_progress.value = 1.0


## 失败建议要对着这一夜真实发生过的事说。按"最该先改的那一件"排：
## 整夜没人守的行 → 香火花不完 → 前排一直倒 → 已被突口 → 兜底一句。
func _refresh_nightmare_limits(sim: Sim) -> void:
	var info: Array[String] = ["噩梦 · 因子 %d" % sim.factor_points()]
	var alerts: Array[String] = []
	var entered := false
	for id in ["dim", "seeds", "loss"]:
		var tier := sim.factor(id)
		if tier == 0: continue
		var amount := 0
		var limit := 0
		var threshold := 0
		var title := ""
		var consequence := ""
		match id:
			"dim":
				amount = sim.incense_received(); limit = [0,1000,750][tier]; threshold = ceili(limit*.8)
				title = "近十秒香火"; consequence = "超额不入账"
			"seeds":
				amount = sim.plant_population(); limit = [0,30,25,20][tier]; threshold = limit-3
				title = "场上草木"; consequence = "满额后不能再种"
			"loss":
				amount = sim.nightmare_losses; limit = [0,30,20][tier]; threshold = limit-5
				title = "草木损失"; consequence = "达到上限即失守"
		var label := "%s %d / %d" % [title, amount, limit]
		info.append(label)
		var severity := 2 if amount >= limit-(1 if id=="loss" else 0) else (1 if amount >= threshold else 0)
		var previous := int(_factor_alert_levels.get(id, 0))
		if severity > previous: entered = true
		if severity > 0:
			alerts.append("%s\n%s" % [label, consequence])
		_factor_alert_levels[id] = severity if amount < threshold-(25 if id=="dim" else 1) else maxi(previous, severity)
	if sim.time < sim.curfew_until: info.append("宵禁还剩 %d 秒" % ceili(sim.curfew_until-sim.time))
	_factor_label.text = "\n".join(info)
	if entered: _factor_alert_until = sim.time + 5.0
	_factor_alert_body.text = "\n".join(alerts)
	_factor_alert.visible = not alerts.is_empty() and sim.time < _factor_alert_until


func _loss_advice(summary: Dictionary, breach: Dictionary) -> String:
	var empty_rows: Array = summary.get("empty_rows", [])
	if not empty_rows.is_empty():
		return "第 %s 行整夜没人守。先把每一行都铺上一个，再谈升阶。" % [
			"、".join(empty_rows.map(func(x): return str(int(x))))]
	if int(summary.get("left_sun", 0)) >= 300:
		return "手里还剩 %d 香火。攒钱守不住摊子，差哪行就补哪行。" % int(summary.get("left_sun", 0))
	if int(summary.get("plants_lost", 0)) >= 4:
		return "这一夜倒了 %d 株。前排补不上时，先种石磨挡一口，别硬堆输出。" % int(
			summary.get("plants_lost", 0))
	if not breach.is_empty():
		return "可以给失守的那一行补一株石磨，或把挡在前面的草木往前挪一格。"
	return "再试时，可以先给每一行布防，再逐步补足火力。"


func _format_speed(value: float) -> String:
	if is_equal_approx(value, round(value)):
		return str(int(round(value)))
	return "%s" % String.num(value, 1)


func _hint_text() -> String:
	var sim: Sim = game.sim
	if sim.endless_active:
		return "点击「唤波」可提前开战。" if sim.time < sim.endless_rest_until else ""
	if sim.boss!=null:
		if sim.boss.id == "magistrate-bound":
			return "守住恶首所在的两行。鬼官受限时只会点名，无法发动重判或号令。"
		return "守住恶首所在的两行。施法槽快满时，留意地上的落点预警。"
	if sim.training:
		return "训练场里可以随时召来恶客，试试不同的布阵。"
	if not sim.banner.is_empty() or _banner_t > 0.0:
		return ""
	if sim.wave_index <= 1:
		return "先铺产能，再补输出，每行都留一份火力。"
	if sim.wave_index <= 4:
		return "斗笠先扣护具：石磨挡住，再交给破甲的。"
	if sim.wave_index <= 7:
		return "哭声会催快恶客——青色波纹一起就补缺路。"
	return "最后几波：门神只有一次，别让它白费。"


func _has_shell_target(sim: Sim) -> bool:
	return sim.plants.any(func(plant): return not plant.dead and not plant.is_lily and plant.shell <= 0.0)


func _refresh_card_placement(sim: Sim) -> void:
	_placement_warnings.clear()
	for card in sim.cards:
		var type := String(card.id)
		var def: Dictionary = card.def
		if bool(def.get("attach", false)):
			if not _has_shell_target(sim):
				_placement_warnings[type] = "需要一株还没罩龟甲的草木"
			continue
		var available := false
		for row in sim.rows:
			for col in Geo.COLS:
				if bool(sim.can_place_at(type, col, row).ok):
					available = true
					break
			if available:
				break
		if not available:
			var aquatic := bool(def.get("lily", false)) or bool(def.get("water_only", false))
			_placement_warnings[type] = "暂时没有空水格可放" if aquatic else "暂时没有可种植的空位"


func _card_state(index: int) -> Dictionary:
	var sim: Sim = game.sim
	var card: Dictionary = sim.cards[index]
	var def: Dictionary = card["def"]
	var cooldown = float(card["cd"])
	var price: int=sim.card_cost(index)
	var affordable = sim.sun >= price
	return {
		"cooldown": cooldown,
		"price":price,
		"dawn":sim.is_dawn_active(),
		"discount":int(card.get("discount",0)),
		"cooldown_max": maxf(0.1, float(def["cooldown"])),
		"affordable": affordable,
		"selected": card_selected == index,
		"ready": cooldown <= 0.001 or sim.no_cooldown,
		"taught": _card_is_taught(String(card["id"])),
		"no_placement": _placement_warnings.has(card.id),
	}


## 教程当前这一步要点哪张牌。牌在顶部卡栏，别再对玩家说"右下角"。
func _card_is_taught(card_id: String) -> bool:
	if not game.tutorial_active or game.sim == null:
		return false
	var lesson := int(game.sim.tutorial.get("lesson", 1))
	var step = game.sim.tutorial_step()
	if lesson == 2:
		# 第二课每一步只认一株，正好拿来给卡牌描边。
		return card_id == step
	match step:
		"plant":
			return card_id == "shooter"
		"wall":
			return card_id == "wall"
	return false


const TUTORIAL_PLANT_TEXT := {
	"lantern": ["红灯笼能产香火", "点击亮起的红灯笼卡，再点棋盘上的金框。红灯笼产出香火后，点一下那团香火就能收下。"],
	"wall": ["石磨能挡住恶客", "把石磨种在金框里。等恶客走到石磨面前，看看它会停在哪里。"],
	"shooter": ["签筒能向前发射竹签", "把签筒种在石磨后面的金框里。先看竹签怎样飞过石磨，再看它碰到持牌鬼的盾牌会怎样。"],
	"lobber": ["汤圆仔能把汤圆抛过盾牌", "持牌鬼的盾牌挡住了竹签。把汤圆仔种在金框里，看看汤圆能打中持牌鬼的什么地方。"],
	"censer": ["香炉能同时伤到几个恶客", "把香炉种在金框里。等恶客走近后，看看哪几名恶客会被香雾打中。"],
	"umbrella": ["纸伞能收走靠近的普通恶客", "把纸伞种在金框里。等普通恶客走到纸伞面前，看看纸伞怎样收妖。"],
	"bomb": ["爆竹能炸退聚在一起的恶客", "三名恶客在金框旁原地踏步。把爆竹种在金框里，等它炸开，看看三名恶客会怎样。"],
	"cat": ["狐尾灯的火灵能追到另一行", "把狐尾灯种在金框里。留意恶客在哪一行，再看火灵会飞到哪一行。"],
	"torch": ["炭火盆能点着经过的竹签", "把炭火盆种在签筒前面的金框里。对照竹签经过火盆前后的样子。"],
	"done": ["第 2 课完成", "先看恶客从哪里来、有哪种护具，再决定选什么草木、把它种在哪一格。"],
}

const TUTORIAL_DEMO_TEXT := {
	"lantern": ["红灯笼产出了香火", "红灯笼每隔一段时间就会产出香火。收下这些香火，就能请来更多草木。"],
	"wall": ["石磨拦住了恶客", "恶客停下来咬石磨，石磨的耐久会慢慢减少。趁恶客停下，可以让后排草木出手。"],
	"shooter": ["竹签飞过石磨，打中了盾牌", "竹签能穿过己方的石磨。碰到持牌鬼时，竹签先打盾牌，持牌鬼的身体还没有受伤。"],
	"lobber": ["汤圆越过盾牌，打中了持牌鬼", "汤圆从上方落下，所以持牌鬼的身体受了伤，盾牌仍然在它手里。"],
	"censer": ["同一片香雾打中了几名恶客", "香炉附近的恶客会同时受伤。站在相邻一行的恶客离香炉够近时，也会被香雾打中。"],
	"umbrella": ["纸伞正在收妖", "普通恶客走到纸伞跟前，就会被收进伞里。大型恶客体型太大，纸伞只能咬伤它。"],
	"bomb": ["爆竹炸开了", "爆竹只炸一次，炸完就会退场。恶客靠得很近时，用爆竹可以一起攻击它们。"],
	"cat": ["火灵拐弯追上了恶客", "狐尾灯选中了另一行的恶客。它放出的火灵会转弯，追到那名恶客身边。"],
	"torch": ["炭火盆点着了竹签", "竹签穿过炭火盆后带上了火。让签筒站在火盆后面，竹签就能经过火盆。"],
}


func _refresh_tutorial() -> void:
	var sim: Sim = game.sim
	if sim.tutorial == null:
		return
	var lesson := int(sim.tutorial.get("lesson", 1))
	var step = String(sim.tutorial["step"])
	var cost = Upgrades.tier_cost("shooter", 1, 1)
	var wall_cost = int(Content.PLANTS["wall"]["cost"])
	var copy := {}
	if lesson == 1:
		copy = {
			"collect": ["第一步 · 先把这团香火收下",
				"点击棋盘上那团发亮的香火，把它收下来。这一课里，这团香火会一直等你来收。"],
			"plant": ["第二步 · 种一株签筒",
				"点击顶部亮起的签筒卡，再点棋盘左侧的空格。签筒会用竹签攻击同一行、站在它右边的恶客。"],
			"upgrade": ["第三步 · 给签筒升一阶",
				"点击刚种下的签筒，再点进化扇上的「连发」。这次升阶要花 %d 香火。一株草木最多选两条进化路线，其中只有一条能升到三阶。" % cost],
			"wall": ["第四步 · 让石磨挡在前面",
				"点击亮起的石磨卡，把石磨种在签筒右边紧挨着的一格。这一步要花 %d 香火。恶客会先停下来咬石磨，后面的签筒仍能发射竹签。" % wall_cost],
			"battle": ["第五步 · 看石磨和签筒怎样配合",
				"恶客正从右边走来。留意它在哪一格停下，再看签筒能否从石磨后面打中它。草木会自己行动，你可以先观察。"],
			"finishing": ["草木守住了这一行",
				"下一课会演示其他草木的本事，以及它们适合站在哪一格。"],
			"done": ["第 1 课完成",
				"你已经学会收香火、种草木、给草木升阶，还摆出了一组能互相配合的草木。"],
		}
	elif lesson == 2:
		copy = TUTORIAL_PLANT_TEXT if step != "show" else {"show": TUTORIAL_DEMO_TEXT.get(String(sim.tutorial.demo), [])}
	elif lesson == 4:
		copy = {
			"wish": ["第一步 · 看红灯笼攒愿力", "三株红灯笼各有一条三阶路线。中央这株已有 99 点愿力。它下次产香时就能攒到 100 点，请点击收下那团香火。"],
			"evolve": ["第二步 · 让中央的红灯笼终极进化", "点击中央的红灯笼，再点原来三阶扇叶上的「终极进化」。确认前看清提示。两旁的红灯笼会献祭，中央的红灯笼会变成不夜灯尊。"],
			"skill": ["第三步 · 试试点亮天明", "点中不夜灯尊，再点状态栏里发亮的技能图标「点亮天明」。战场会被灯光照亮，场上的恶客会受到灼烧。"],
			"finishing": ["不夜灯尊照亮了战场", "你完成了献祭和进化，也用出了主动技能。开战后，还可以在图鉴的门道考里查看愿力和愿能的详细规则。"],
		}
	else:
		copy = {
			"tasks": ["第三课 · 去哪里找玩法",
				"图鉴能查草木和恶客的本事。想换难度，可以在开战前回到封面，打开设置再选。" if game.mobile else
				"打开图鉴里的「门道考」，可以了解地图规则、伤害算法和进化方法。请在本课试一遍下面的三项操作。今后想换难度，请在开战前从封面打开设置。"],
			"done": ["这一课成了",
				"想再看草木和恶客的本事，可以从封面或暂停菜单打开图鉴。" if game.mobile else
				"以后遇到新规则，可以从封面或暂停菜单打开图鉴，翻到门道考。"],
		}
	var entry: Array = copy.get(step, ["", ""])
	if _tutorial_label != null:
		_tutorial_label.text = "%s\n%s" % [entry[0], entry[1]]
	if _tutorial_almanac != null:
		_tutorial_almanac.visible = lesson == 3 and step == "tasks"
	if _tutorial_help != null:
		_tutorial_help.visible = lesson == 3 and step == "tasks"
	if _tutorial_next != null:
		_tutorial_next.visible = lesson == 2 and step == "show"
	if _tutorial_panel != null:
		_tutorial_panel.offset_top = -326.0 if lesson == 3 else -186.0
	_refresh_tutorial_tasks(sim, lesson)
	if _tutorial_dots != null:
		_tutorial_dots.queue_redraw()


## 只有任务状态变化才重建清单。
func _refresh_tutorial_tasks(sim: Sim, lesson: int) -> void:
	if _tutorial_tasks_box == null:
		return
	_tutorial_tasks_box.visible = lesson == 3
	if lesson != 3:
		return
	var tasks: Dictionary = sim.tutorial["tasks"]
	var sig := "%s|%s|%s" % [bool(tasks["almanac"]), bool(tasks["cheat"]), bool(tasks["speed"])]
	if sig == _tutorial_task_sig:
		return
	_tutorial_task_sig = sig
	for child in _tutorial_tasks_box.get_children():
		child.free()
	var items := [
		["almanac", "打开图鉴，翻一翻草木和恶客" if game.mobile else "打开图鉴的「门道考」"],
		["cheat", "打开作弊菜单，看看能调什么"],
		["speed", "把战斗速度切到 2 倍"],
	]
	for item in items:
		var done := bool(tasks.get(String(item[0]), false))
		var line := Ui.label(("已经会了：" if done else "还没试：") + String(item[1]), 17,
			Ui.JADE_LIGHT if done else Ui.TEXT_DIM)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 620
		_tutorial_tasks_box.add_child(line)


# ── 点击与选择 ──────────────────────────────────────────────────────────────
func _on_card(index: int) -> void:
	var sim: Sim = game.sim
	if sim == null:
		return
	if game.tutorial_active and sim.tutorial_lesson == 2 and not _card_is_taught(String(sim.cards[index].id)):
		var lesson_step := String(sim.tutorial_step())
		if lesson_step == "show":
			sim.deny("请先看完眼前的演示。下一张卡亮起后，就可以继续。", _mouse())
		elif Content.PLANTS.has(lesson_step):
			sim.deny("这一步请先选「%s」，再点棋盘上的金框。" % Content.PLANTS[lesson_step].name, _mouse())
		return
	if game.tutorial_active and int(sim.tutorial.get("lesson", 1)) == 1:
		var step = sim.tutorial_step()
		if step == "collect":
			sim.deny("先把那团香火收下", _mouse())
			return
		var picked = String(sim.cards[index]["id"])
		if step == "plant" and picked != "shooter":
			sim.deny("这一课先请签筒出摊", _mouse())
			return
		if step == "upgrade":
			sim.deny("先点一下那株签筒，给它升一阶", _mouse())
			return
		if step == "wall" and picked != "wall":
			sim.deny("这一步请石磨出摊", _mouse())
			return
	card_selected = -1 if card_selected == index else index
	transplant_source=null
	if card_selected>=0 and String(sim.cards[card_selected].id)=="root-palanquin":
		sim.banner={"text":"迁根轿候着 · 先点要搬迁的草木，再点新位置","t":4.0,"max":4.0}
	set_shovel_mode(false)
	close_fan()
	game.play_sfx("click")
	refresh()


func _on_shovel() -> void:
	transplant_source=null
	set_shovel_mode(not shovel_mode)
	card_selected = -1
	close_fan()
	game.play_sfx("click")
	refresh()


func set_shovel_mode(enabled: bool) -> void:
	if shovel_mode == enabled:
		return
	shovel_mode = enabled
	if _shovel_cursor != null:
		Input.set_custom_mouse_cursor(_shovel_cursor if enabled else null, Input.CURSOR_ARROW, Vector2(2, 2) if enabled else Vector2.ZERO)


func _exit_tree() -> void:
	set_shovel_mode(false)


func _on_quick_wave() -> void:
	var sim: Sim = game.sim
	if sim == null:
		return
	if not sim.summon_next_wave() and not sim.endless_active:
		sim.deny("已无后续波次", _mouse())
	refresh()


func cancel_selection() -> void:
	transplant_source=null
	card_selected = -1
	set_shovel_mode(false)
	close_fan()
	refresh()


func try_open_menu(plant, at: Vector2) -> void:
	var sim: Sim = game.sim
	if plant == null:
		return
	if game.tutorial_active:
		var step = sim.tutorial_step()
		# 教学的香火只够这一课的份，花在别处会把课卡死，所以只放开该点的那一处
		if step == "upgrade":
			if plant != sim.tutorial["shooter"]:
				sim.deny("先给签筒升阶", at)
				return
		elif step in ["collect", "plant", "wall"]:
			sim.deny("这一课先跟着走，升阶等出了教程再试", at)
			return
	if plant.is_lily and sim.main_plant_at(plant.col, plant.row) != null:
		plant = sim.main_plant_at(plant.col, plant.row)
	if game.mobile and plant.is_lily:
		sim.deny("夜莲只是浮台，不能升阶；点上面的草木", at)
		return
	if game.mobile and String(plant.type) == "bomb":
		sim.deny("爆竹是一次性的，无法升阶", at)
		return
	if game.mobile and String(plant.type) == "kelp":
		sim.deny("缠魂藻一次即沉，无法升阶", at)
		return
	if game.mobile and not plant.is_ultimate and Upgrades.paths_for(String(plant.type)).is_empty():
		sim.deny("此物无法升阶", at)
		focus_plant = plant
		_build_fan(plant, at)
		return
	focus_plant = plant
	_build_fan(plant, at)
	game.play_sfx("click")


func close_fan() -> void:
	if is_instance_valid(_confirmation) and not pause_mode_ui:
		_confirmation.hide()
		_confirmation.queue_free()
		_confirmation = null
	if _shell_panel != null and is_instance_valid(_shell_panel):
		_shell_panel.hide()
		_shell_panel.queue_free()
	_shell_panel = null
	_shell_host = null
	focus_plant = null
	if _fan != null and is_instance_valid(_fan):
		_fan.hide()
		_fan.queue_free()
	_fan = null
	_fan_rows.clear()

func show_shell(plant) -> void:
	close_fan()
	_shell_host = plant
	_shell_panel = Ui.panel()
	_shell_panel.name = "ShellDetails"
	_shell_panel.z_index = 2
	_shell_panel.size = Vector2(270, 180)
	var at: Vector2 = preload("res://scripts/plant_regions.gd").shell_rect(plant, game.sim.rows).end
	_shell_panel.position = Vector2(clampf(at.x + 12, 12, size.x - 282), clampf(at.y - 180, 160, size.y - 192))
	add_child(_shell_panel)
	preload("res://ui/click_away.gd").attach(self, _shell_panel, close_fan)
	var box := Ui.vbox(8)
	_shell_panel.add_child(box)
	box.add_child(Ui.strong("龟甲罩", 23, Ui.GOLD_BRIGHT))
	_shell_value = Ui.label("耐久 %d / %d" % [ceili(plant.shell), ceili(plant.shell_max)], 17)
	box.add_child(_shell_value)
	box.add_child(Ui.label("点草木上部可查看本体进化", 14, Ui.TEXT_DIM))
	var row := Ui.hbox(8)
	box.add_child(row)
	var remove := Ui.button("拆下龟甲罩", 16, 150, 36)
	remove.pressed.connect(func(): game.sim.remove_shell(plant); close_fan(); refresh())
	row.add_child(remove)
	var close := Ui.button("收起", 15, 70, 36)
	close.pressed.connect(close_fan)
	row.add_child(close)


func _build_fan(plant, at: Vector2) -> void:
	close_fan()
	focus_plant = plant
	_fan = UpgradeFan.new()
	_fan.plant = plant
	_fan.sim = game.sim
	_fan.picked.connect(_on_fan_pick)
	_fan.skill_picked.connect(_on_active_skill)
	_fan.ultimate_picked.connect(_confirm_ultimate)
	_fan.dismissed.connect(close_fan)
	add_child(_fan)
	_sync_fan()


## 把三路的当前状态喂给扇形菜单（级数、费用、能不能点）
func _sync_fan() -> void:
	if _fan == null or not is_instance_valid(_fan):
		return
	var plant = focus_plant
	if plant == null:
		return
	var sim: Sim = game.sim
	var entries: Array = []
	var skill := sim.active_skill_status(plant)
	for path in Upgrades.paths_for(String(plant.type)):
		var status = sim.upgrade_status(plant,int(path["id"]))
		var cost = int(status["cost"]) if bool(status["ok"]) else 0
		var tiers: Array = path["tiers"]
		var tier_now = int(status["tier"])
		var next_desc = ""
		var next_name = ""
		if tier_now >= tiers.size():
			next_name = String(tiers.back()["name"])
			next_desc = String(tiers.back()["desc"])
		elif tier_now < tiers.size():
			next_name = String(tiers[tier_now]["name"])
			next_desc = String(tiers[tier_now]["desc"])
		entries.append({
			"id": int(path["id"]),
			"name": String(path["name"]),
			"color": Color(String(path["color"])),
			"tier": tier_now,
			"ok": bool(status["ok"]),
			"cost": cost,
			"reason": String(status["reason"]),
			"kind": String(status["kind"]),
			"affordable": sim.sun >= cost,
			"next_name": next_name,
			"next_desc": next_desc,
			"has_skill": bool(skill.unlocked) and int(skill.path) == int(path.id),
			"panel_enabled": game.active_skill_panel_enabled(),
		})
	_fan.entries = entries
	_fan.refresh_ultimate(game.active_skill_panel_enabled())
	_fan.queue_redraw()
	_fan_sig = _fan_signature()


func _fan_signature() -> String:
	var sim: Sim = game.sim
	var plant = focus_plant
	if sim == null or plant == null:
		return ""
	var parts: Array = []
	for path in Upgrades.paths_for(String(plant.type)):
		var status = sim.upgrade_status(plant,int(path["id"]))
		var cost = int(status["cost"]) if bool(status["ok"]) else -1
		var affordable = sim.sun >= cost if cost >= 0 else false
		parts.append("%d:%d:%s:%d:%s" % [int(path["id"]), int(status["tier"]),
			str(bool(status["ok"])), cost, str(affordable)])
	var skill := sim.active_skill_status(plant)
	parts.append(str(skill.unlocked))
	parts.append(str(skill.path))
	parts.append(str(game.settings.get("active_skill_mode","both")))
	parts.append(str(sim.is_dawn_active()))
	return "|".join(parts)


func _on_fan_pick(path_id: int) -> void:
	_on_upgrade(focus_plant, path_id)


func _confirm_ultimate() -> void:
	var sim: Sim = game.sim
	var plant = focus_plant
	var status := sim.ultimate_status(plant)
	if not bool(status.get("ready", false)) or is_instance_valid(_confirmation):
		return
	var description := ("你选中的%s会留在原地完成进化。其余所有同种草木都会献祭，共 %d 株。\n\n" +
		"本次花费 %d 香火，预计获得 %d 愿能。龟甲罩和脚下的夜莲会保留。") % [
		plant.def.name, status.sacrifice_count, status.cost, status.power]
	if not game.mobile and plant.type in sim.endless_shop.unlocked_twin_ultimates:
		description += " 场上已进化的同宗草木也会保留。"
	var modal := _ask("终极进化 · %s" % Ultimates.DEFINITIONS[plant.type].name, description, "确认进化")
	modal.accepted.connect(func():
		_confirmation = null
		var outcome := sim.evolve_ultimate(plant)
		if bool(outcome.get("ok", false)):
			close_fan()
		else:
			sim.deny(String(outcome.get("reason", "进化条件已变化")), plant.pos)
		refresh())


func _ask(heading: String, description: String, action: String) -> MarketConfirmation:
	var modal := MarketConfirmation.new()
	modal.heading = heading
	modal.description = description
	modal.action = action
	modal.mobile = game.mobile
	_confirmation = modal
	modal.dismissed.connect(func(): _confirmation = null)
	add_child(modal)
	return modal


func confirm_cash_out() -> void:
	if is_instance_valid(_confirmation):
		return
	if is_instance_valid(_pause_click_away):
		_pause_click_away.set_process_input(false)
	var modal := _ask("收摊结账", "结束本次无尽守夜，按当前已清波数记入战绩。", "确认收摊")
	modal.dismissed.connect(func():
		if is_instance_valid(_pause_click_away):
			_pause_click_away.set_process_input(true))
	modal.accepted.connect(func(): game.finish_endless_run())


func _on_upgrade(plant, path_id: int) -> void:
	var sim: Sim = game.sim
	if sim == null:
		return
	var outcome = sim.try_upgrade(plant, path_id, _mouse())
	if bool(outcome["ok"]):
		if game.tutorial_active and sim.tutorial_step() == "battle":
			close_fan()
		_sync_fan()
	refresh()


func _mouse() -> Vector2:
	return get_viewport().get_mouse_position()


# ── 作弊 ────────────────────────────────────────────────────────────────────
func blocks_simulation() -> bool:
	return cheat_open or is_instance_valid(_confirmation) or is_instance_valid(_endless_shop_view)


func set_cheats_enabled(enabled: bool) -> void:
	if _tool_cheat != null:
		_tool_cheat.visible = enabled or (game.sim != null and game.sim.training)
	if not enabled and cheat_open and (game.sim == null or not game.sim.training):
		_toggle_cheat()


func _toggle_cheat() -> void:
	cheat_open = not cheat_open
	if cheat_open:
		close_fan()
		_build_cheat()
		if game.tutorial_active and game.sim != null:
			game.sim.tutorial_task("cheat")
	elif _cheat_panel != null:
		_cheat_panel.queue_free()
		_cheat_panel = null
	refresh()


func _build_cheat() -> void:
	if _cheat_panel != null and is_instance_valid(_cheat_panel):
		_cheat_panel.queue_free()
	_cheat_panel = Ui.panel(0.96)
	_cheat_panel.set_anchors_preset(Control.PRESET_CENTER)
	_cheat_panel.anchor_left = 0.5
	_cheat_panel.anchor_right = 0.5
	_cheat_panel.offset_left = -320.0
	_cheat_panel.offset_right = 320.0
	var modal_height:=minf(680 if cheat_tab=="spawn" else 640,get_viewport_rect().size.y-128)
	_cheat_panel.offset_top=-modal_height*.5;_cheat_panel.offset_bottom=modal_height*.5
	_cheat_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_cheat_panel.z_index = 100
	add_child(_cheat_panel)
	preload("res://ui/click_away.gd").attach(self, _cheat_panel, _toggle_cheat)
	var box = Ui.vbox(8)
	_cheat_panel.add_child(box)
	var head = Ui.hbox(8)
	box.add_child(head)
	head.add_child(Ui.title("局内调整", 30, Ui.GOLD_BRIGHT))
	var sim: Sim = game.sim
	if sim.training:
		var tabs = Ui.hbox(6)
		box.add_child(tabs)
		for pair in [["misc", "功能"], ["spawn", "召唤"]]:
			var tab = Ui.button(String(pair[1]), 17, 90, 34)
			tab.pressed.connect(func():
				cheat_tab = String(pair[0])
				_build_cheat())
			if cheat_tab == String(pair[0]):
				Ui.set_button_active(tab, true)
			tabs.add_child(tab)
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;box.add_child(scroll)
	var body:=Ui.vbox(10);body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(body)
	if sim.training and cheat_tab == "spawn":_build_spawn_tab(body)
	else:_build_misc_tab(body)
	for child in body.get_children():
		if child is Button:child.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		elif child is HBoxContainer:
			for button in child.get_children():
				if button is Button:button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.custom_minimum_size.x=0
	for tab in box.get_children():
		if tab is HBoxContainer:
			for button in tab.get_children():
				if button is Button:button.size_flags_horizontal=Control.SIZE_EXPAND_FILL


func _set_spawn_type(type: String) -> void:
	spawn_type = type
	_build_cheat()


func _set_spawn_count(value: int) -> void:
	spawn_count = value
	_build_cheat()


func _set_spawn_lane(lane: int) -> void:
	spawn_lane = lane
	_build_cheat()


func _build_misc_tab(box: VBoxContainer) -> void:
	var sim: Sim = game.sim
	var rows = [
		["香火 +2000", func():
			sim.sun += 2000
			sim.float_text(Vector2(800, 300), "+2000 香火", Ui.GOLD_BRIGHT, 20)],
		["秒杀全场恶客", func():
			sim.kill_all_zombies()
			sim.shake = 8.0],
		["门神归位", func():
			sim.restore_mowers()
			sim.float_text(Vector2(800, 300), "门神归位", Ui.GOLD_BRIGHT, 18)],
	]
	if game.tutorial_active:
		rows.resize(1)
		var tip := Ui.label("试着补一次香火，再关闭菜单。正式守夜时，建议卡关再打开。", 17, Ui.TEXT_DIM)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(tip)
	if sim.training:
		rows.append(["所有草木愿力+100", sim.grant_training_wish])
		rows.append(["无冷却 %s" % ("已开" if sim.no_cooldown else "已关"), func():
			sim.no_cooldown = not sim.no_cooldown
			game.training["cooldown_locked"] = not sim.no_cooldown
			_build_cheat()])
		rows.append(["主动技能无冷却 %s" % ("已开" if sim.no_skill_cooldown else "已关"), func():
			sim.no_skill_cooldown=not sim.no_skill_cooldown
			game.training["skill_cooldown_unlocked"]=sim.no_skill_cooldown
			_build_cheat()])
		rows.append(["清空草木", func():
			sim.clear_plants()
			_toggle_cheat()])
		rows.append(["切换地图", func(): game.show_training_menu()])
		rows.append(["退回选草", func():
			game.show_prep(Content.level_id_for(int(game.training.get("day", 1))), true,
				int(game.training.get("day", 1)))])
	elif not game.tutorial_active and not sim.endless_active:
		rows.append(["直接结算为胜", func():
			game.finish_run(true)])
	for row in rows:
		var button = Ui.button(String(row[0]), 18, 360, 40)
		button.pressed.connect(_cheat(row[1]))
		box.add_child(button)
	var close = Ui.button("关闭", 17, 360, 36)
	close.pressed.connect(_toggle_cheat)
	box.add_child(close)


## 正式局里动一次调整面板，这一夜就另册记录；训练场本来不写纪录，不必标。
func _cheat(action: Callable) -> Callable:
	return func():
		if game.sim != null and not game.sim.training:
			game.sim.cheated = true
		action.call()
		if game.sim != null and is_instance_valid(self):
			refresh()


func _build_spawn_tab(box: VBoxContainer) -> void:
	var sim: Sim = game.sim
	box.add_child(Ui.label("按等阶选择恶客",16,Ui.TEXT_DIM))
	var tiers:=Ui.hbox(8);box.add_child(tiers)
	for pair in [["l","低阶"],["m","中阶"],["h","高阶"]]:
		var tab:=Ui.button(pair[1],17,0,40);Ui.set_button_active(tab,spawn_tier==pair[0])
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func():spawn_tier=pair[0];_build_cheat());tiers.add_child(tab)
	var available:Array=Content.ZOMBIE_ORDER.filter(func(type):
		var info:Dictionary=Content.ZOMBIES[type]
		return info.tier==spawn_tier and not bool(info.get("sedan_only",false)) and (not bool(info.get("water_only",false)) or not sim.level.get("water_rows",[]).is_empty()))
	if not available.has(spawn_type) and not available.is_empty():spawn_type=available[0]
	var grid:=Ui.vbox(8);box.add_child(grid)
	var columns:=3 if available.size()%3==0 else 4
	var line:HBoxContainer
	for index in available.size():
		var type:String=available[index]
		if index%columns==0:line=Ui.hbox(8);grid.add_child(line)
		var button:=Ui.button(Content.ZOMBIES[type].name,16,0,40)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.set_meta("guest_id",type)
		Ui.set_button_active(button,type==spawn_type);button.pressed.connect(_set_spawn_type.bind(type));line.add_child(button)
	box.add_child(Ui.label("数量", 16, Ui.TEXT_DIM))
	var counts = Ui.hbox(6)
	box.add_child(counts)
	for value in [1, 3, 5, 10]:
		var button = Ui.button(str(value), 16, 60, 32)
		if spawn_count == value:
			Ui.set_button_active(button, true)
		button.pressed.connect(_set_spawn_count.bind(value))
		counts.add_child(button)
	box.add_child(Ui.label("分路", 16, Ui.TEXT_DIM))
	var lanes = Ui.hbox(4)
	box.add_child(lanes)
	var labels = ["随机"]
	for row in sim.rows:
		labels.append("第 %d 行" % (row + 1))
	for i in labels.size():
		var lane = i - 1
		var button = Ui.button(String(labels[i]), 15, 66, 32)
		if spawn_lane == lane:
			Ui.set_button_active(button, true)
		button.pressed.connect(_set_spawn_lane.bind(lane))
		lanes.add_child(button)
	var summon = Ui.button("召来", 18, 360, 42)
	summon.pressed.connect(func():
		sim.summon_training(spawn_type, spawn_count, spawn_lane)
		_toggle_cheat())
	box.add_child(summon)
	var close = Ui.button("关闭", 17, 360, 34)
	close.pressed.connect(_toggle_cheat)
	box.add_child(close)


# ── 暂停 ────────────────────────────────────────────────────────────────────
func _build_pause() -> void:
	var shade = ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.06, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var panel = Ui.panel(0.96)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -300.0
	panel.offset_right = 300.0
	panel.offset_top = -215.0
	panel.offset_bottom = 215.0
	add_child(panel)
	_pause_click_away = preload("res://ui/click_away.gd").attach(self, panel, resume)
	var box = Ui.vbox(12)
	panel.add_child(box)
	var head = Ui.hbox(10)
	box.add_child(head)
	head.add_child(Ui.seal("停"))
	head.add_child(Ui.title("暂停", 40, Ui.GOLD_BRIGHT))
	box.add_child(Ui.label("这一夜还长，喘口气再守。", 17, Ui.TEXT_DIM))
	box.add_child(Ui.hline(Ui.GOLD_DIM, 1.0))
	var resume_button = Ui.button("重返游戏", 28, 536, 72, true)
	resume_button.pressed.connect(resume)
	box.add_child(resume_button)
	var tools = Ui.hbox(12)
	box.add_child(tools)
	var almanac = Ui.button("查看图鉴", 19, 262, 49)
	almanac.pressed.connect(func(): game.open_almanac("plant", 0))
	tools.add_child(almanac)
	var settings = Ui.button("设置", 19, 262, 49)
	settings.pressed.connect(func(): game.open_settings())
	tools.add_child(settings)
	for button in [almanac,settings]:button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var endless: bool = game.sim != null and game.sim.endless_active
	var restart = Ui.button("收摊结账" if endless else "重新开始这一夜", 17, 300, 42)
	restart.pressed.connect(confirm_cash_out if endless else game.restart_run)
	box.add_child(restart)
	var footer = Ui.hbox(10)
	box.add_child(footer)
	var mute = Ui.button("静音切换", 17, 0, 44)
	mute.pressed.connect(func():
		game.set_setting("sound", not bool(game.settings["sound"])))
	footer.add_child(mute)
	var can_save: bool = not game.mobile and game.sim != null and not game.sim.training and not game.tutorial_active
	var back = Ui.button("保存并返回封面" if can_save else "回到封面", 17, 0, 44,true)
	back.pressed.connect(func(): game.back_to_menu())
	footer.add_child(back)
	for button in [mute,back]:button.size_flags_horizontal=Control.SIZE_EXPAND_FILL


func resume() -> void:
	game.close_pause()


# ── 结算 ────────────────────────────────────────────────────────────────────
static func breach_result_text(record: Dictionary) -> String:
	var breach: Dictionary = record.get("breach", {})
	if breach.is_empty():
		return ""
	var wave := ("无尽第 %d 波" if record.has("endless") else "第 %d 大波") % int(breach.wave)
	return "%s，%s冲破了第 %d 行防线。" % [wave, String(breach.guest), int(breach.row)]


func _add_breach_result(box: VBoxContainer) -> void:
	var text := breach_result_text(result)
	if not text.is_empty():
		box.add_child(Ui.strong(text, 21, Ui.BAD))


func _build_result() -> void:
	var shade = ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.06, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var panel = Ui.panel(0.96)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -410.0
	panel.offset_right = 410.0
	panel.offset_top = -325.0
	panel.offset_bottom = 325.0
	add_child(panel)
	var box = Ui.vbox(10)
	panel.add_child(box)
	Art.enter(panel, 0.32)
	if result.has("endless"):
		_build_endless_result(box)
		return
	var head = Ui.hbox(14)
	box.add_child(head)
	var emblem = Control.new()
	emblem.custom_minimum_size = Vector2(88, 88)
	emblem.draw.connect(func():
		var color = Ui.GOLD_BRIGHT if won else Ui.BAD
		Art.diamond(emblem, Vector2(44, 44), 39, color)
		Art.diamond(emblem, Vector2(44, 44), 32, Color(color, 0.35))
		Art.icon(emblem, "lantern" if won else "boss", Vector2(44, 44), 23, color))
	head.add_child(emblem)
	var titles = Ui.vbox(0)
	head.add_child(titles)
	titles.add_child(Ui.title("守至天亮" if won else "此夜失守", 48,
		Ui.GOLD_BRIGHT if won else Ui.BAD))
	var level = Content.get_level(int(result.get("level_id", 1)))
	var subtitle = "%s·%s · %s" % [level["day_name"], level["day_sub"], level["name"]]
	if bool(result.get("tutorial", false)):
		subtitle = "新手教程 · 第 %d 课" % int(result.get("tutorial_lesson", 1))
	elif bool(result.get("training", false)):
		subtitle = "训练场"
	titles.add_child(Ui.label(subtitle, 18, Ui.TEXT_DIM))
	_add_breach_result(box)
	box.add_child(Ui.hline(Ui.GOLD_DIM, 1.0))

	var detail_scroll = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(detail_scroll)
	var detail_box = Ui.vbox(10)
	detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(detail_box)
	var stats = GridContainer.new()
	stats.columns = 2
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("h_separation", 24)
	stats.add_theme_constant_override("v_separation", 10)
	detail_box.add_child(stats)
	var seconds = float(result.get("time", 0.0))
	var main_stats = [
		["用时", "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]],
		["击退", str(int(result.get("kills", 0)))],
		["余香", str(int(result.get("sun", 0)))],
	]
	var highlights = Ui.hbox(14)
	detail_box.add_child(highlights)
	detail_box.move_child(highlights, 0)
	for metric in main_stats:
		var tile = PanelContainer.new()
		tile.add_theme_stylebox_override("panel", Art.surface("card", "normal", Vector2(18, 12)))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(224, 94)
		highlights.add_child(tile)
		var value_box = Ui.vbox(2)
		tile.add_child(value_box)
		var caption = Ui.label(String(metric[0]), 15, Ui.TEXT_DIM)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value_box.add_child(caption)
		var value = Ui.strong(String(metric[1]), 31, Ui.GOLD_BRIGHT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value_box.add_child(value)
	var stat_rows: Array = []
	var summary: Dictionary = result.get("summary", {})
	var breached_rows: Array = summary.get("breached_rows", [])
	var mowers_used = int(summary.get("mowers_used", 0))
	var plain = bool(result.get("tutorial", false)) or bool(result.get("training", false))
	var played: Dictionary = Content.get_level(int(result.get("level_id", 1)))
	if not summary.is_empty():
		var stars = clampi(int(summary.get("stars", 0)), 0, 3)
		if not plain:
			# 失败不发通关星：星只属于守住天亮的那一夜，失败改说门神用了几次
			if won:
				stat_rows.append(["守夜评级",
					"★★★".substr(0, stars) + "☆☆☆".substr(0, 3 - stars)])
				if stars < 3:
					stat_rows.append(["三星条件", "一夜不动用门神"])
			else:
				stat_rows.append(["这一夜", "没守住 · 门神用了 %d 次" % mowers_used])
		var top_type = String(summary.get("top_type", ""))
		if top_type != "" and Content.PLANTS.has(top_type):
			stat_rows.append(["主力输出", "%s 合计 %d 伤害" % [
				String(Content.PLANTS[top_type]["name"]), int(summary.get("top_damage", 0))]])
		if summary.has("riskiest_wave"):
			stat_rows.append(["最险时刻", "%s · 场上 %d 只" % [
				Content.wave_text(played, maxi(0,int(summary.get("riskiest_wave",0))-1)),
				int(summary.get("risk_peak", 0))]])
		var gates_reached := "没有"
		if not breached_rows.is_empty():
			gates_reached = "第 %s 行" % "、".join(breached_rows.map(func(x): return str(int(x))))
		stat_rows.append(["恶客到过门前", gates_reached])
	for row in stat_rows:
		var key = Ui.label(String(row[0]), 17, Ui.TEXT_DIM)
		key.custom_minimum_size = Vector2(96, 0)
		stats.add_child(key)
		if String(row[0])=="守夜评级" and summary.has("star_flags"):
			var rating=load("res://ui/star_rating.gd").new()
			rating.flags=Array(summary.star_flags);rating.factor_count=int(summary.get("factor_points",0)) if not game.sim.cheated else 0
			stats.add_child(rating)
			continue
		var value = Ui.strong(String(row[1]), 21, Ui.GOLD_BRIGHT)
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.custom_minimum_size.x = 480
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(value)
	detail_box.add_child(Ui.spacer(6))
	var comment = ""
	if bool(result.get("tutorial", false)):
		match int(result.get("tutorial_lesson", 1)):
			2:
				comment = "你已经见过九种草木的本事。下一课会教你查规则和使用训练工具。"
			3:
				comment = "你已经会查规则和使用训练工具。" if game.mobile else "下一课会带你亲手完成一次终极进化。"
			4:
				comment = "你学会了让草木终极进化，也用出了不夜灯尊的技能。现在可以挑一夜试试。"
			_:
				comment = "灯、签、磨都齐了。下一课看看草木还有哪些别的本事。"
	elif won:
		comment = "灯还亮着，今夜收摊。"
		if game.sim.difficulty=="nightmare":
			comment="本夜使用了调整，红星与因子徽章未记入。" if game.sim.cheated else ("噩梦已破 · 收下红星与 %d 因子朱印。" % game.sim.factor_points() if game.sim.factor_points()>0 else "噩梦已破 · 第四颗红星已点亮。")
	else:
		comment = _loss_advice(summary, result.get("breach", {}))
	var comment_label = Ui.label(comment, 18, Ui.TEXT)
	comment_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_box.add_child(comment_label)
	detail_box.add_child(Ui.spacer(8))

	var row1 = Ui.hbox(12)
	row1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(row1)
	if bool(result.get("tutorial", false)):
		var lesson := int(result.get("tutorial_lesson", 1))
		if lesson < (3 if game.mobile else 4):
			var next = Ui.button("开始下一关教程", 23, 268, 56, true)
			next.set_meta("primary", true)
			next.pressed.connect(func(): game.start_tutorial(lesson + 1))
			row1.add_child(next)
		var again = Ui.button("再练一次", 17, 164, 44)
		again.pressed.connect(func(): game.start_tutorial(lesson))
		row1.add_child(again)
		var leave = Ui.button("退出教程", 17, 164, 44)
		leave.pressed.connect(func(): game.back_to_menu())
		row1.add_child(leave)
	else:
		var can_continue: bool = game.can_start_endless()
		if can_continue:
			var endless_button := Ui.button("再守无尽", 23, 188, 56, true)
			endless_button.set_meta("primary", true)
			endless_button.pressed.connect(game.start_endless)
			row1.add_child(endless_button)
		var retry = Ui.button("再来一次", 18 if won else 23, 132 if won else 230, 44 if won else 56, not won)
		retry.pressed.connect(func(): game.restart_run())
		row1.add_child(retry)
		if won:
			var next_level = Content.next_story_level(int(result.get("level_id",1)))
			var next = Ui.button("下一夜", 21, 155, 56, not can_continue)
			next.disabled = next_level<=0
			next.pressed.connect(func(): game.show_prep(next_level))
			row1.add_child(next)
		var select = Ui.button("换一夜", 17, 132, 44)
		select.pressed.connect(func(): game.show_levels())
		row1.add_child(select)
	var row2 = Ui.hbox(12)
	for action in row1.get_children():
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.size_flags_stretch_ratio = 1.3 if action.get_meta("primary", false) else 1.0
	row2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(row2)
	if not game.mobile:
		preload("res://ui/run_recap.gd").add_button(row2, self, result)
	var almanac = Ui.button("图鉴", 17, 0, 38)
	almanac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac.pressed.connect(func(): game.open_almanac("plant", 0))
	row2.add_child(almanac)
	var menu = Ui.button("回到封面", 17, 0, 38)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.pressed.connect(func(): game.back_to_menu())
	row2.add_child(menu)


func _build_endless_result(box: VBoxContainer) -> void:
	var report: Dictionary = result.endless
	box.add_child(Ui.title("无尽结算", 44, Ui.GOLD_BRIGHT))
	box.add_child(Ui.strong(EndlessUI.result_heading(report), 24, Ui.JADE_LIGHT))
	_add_breach_result(box)
	if bool(report.get("new_record", false)):
		box.add_child(Ui.strong("新纪录", 23, Ui.GOLD_BRIGHT))
	box.add_child(Ui.hline(Ui.GOLD_DIM))
	for text in EndlessUI.result_lines(report):
		if not text.is_empty():
			var label := Ui.label(text, 23)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(label)
	var spring := Control.new()
	spring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spring)
	var actions := Ui.hbox(12)
	box.add_child(actions)
	if not game.mobile:
		preload("res://ui/run_recap.gd").add_button(actions, self, result)
	for action in [["再来一次", game.restart_run], ["换一夜", game.show_levels], ["回到封面", game.back_to_menu]]:
		var button := Ui.button(action[0], 21, 0, 54, action[0] == "再来一次")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(action[1])
		actions.add_child(button)


# ── 卡槽控件 ────────────────────────────────────────────────────────────────
class CardButton extends Control:
	var hud = null
	var index = 0
	var card_id = ""
	var state: Dictionary = {}
	var hovered = false
	var icon: Texture2D
	var _binding_physical = -1
	var _binding_caption = ""

	func _key_caption() -> String:
		var physical = hud.game.bound_key("card_%d" % (index + 1))
		if physical <= 0:
			return ""
		if physical != _binding_physical:
			_binding_physical = physical
			var code = physical if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(physical)
			_binding_caption = String({KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_MINUS: "-", KEY_EQUAL: "="}.get(code, OS.get_keycode_string(code)))
		return _binding_caption

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		icon = Ui.sprite(card_id)
		tooltip_text = Almanac.plant_pitch(card_id)
		mouse_entered.connect(func(): hovered = true; queue_redraw())
		mouse_exited.connect(func(): hovered = false; queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		resized.connect(queue_redraw)
		theme_changed.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			accept_event()
			hud._on_card(index)

	func _draw() -> void:
		var rect = Rect2(Vector2.ZERO, size)
		var def: Dictionary = Content.PLANTS[card_id]
		var dawn: bool = state.get("dawn", false)
		if hud.game.mobile:
			Ui.draw_plate(self, rect, Color("#11222b"), Ui.GOLD if state.get("selected", false) else Ui.GOLD_DIM, 14, 2)
			Ui.draw_plant_icon(self, card_id, Rect2(6, 4, size.x - 12, 78), Color.WHITE if state.get("affordable", true) else Color(0.55, 0.55, 0.55))
			draw_string(Ui.body_font(), Vector2(0, size.y - 9), str(int(state.get("price",def.cost))), HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, Ui.GOLD_BRIGHT)
			var cooldown = float(state.get("cooldown", 0.0))
			if cooldown > 0:
				Ui.draw_plate(self, Rect2(0, 0, size.x, size.y * clampf(cooldown / float(state.get("cooldown_max", 1.0)), 0, 1)), Color(0, 0, 0, 0.6), Color.TRANSPARENT, 14, 0)
			if state.get("no_placement", false): draw_string(Ui.body_font(), Vector2(0, 32), "无落点", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Ui.WARN)
			if dawn:
				_dawn_badge(true)
			return
		draw_style_box(MarketArt.surface("card", "hover" if hovered else "normal", Vector2.ZERO), rect)
		var selected = bool(state.get("selected", false))
		if selected:
			Ui.draw_plate(self, rect.grow(-2), Color(Ui.JADE, 0.13), Ui.JADE_LIGHT, 2, 2)
		if has_focus(): MarketArt.corners(self, rect.grow(-2), Ui.GOLD_BRIGHT, 10)
		if bool(state.get("taught", false)):
			var beat = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
			Ui.draw_plate(self, rect.grow(2), Color.TRANSPARENT, Color(1, 0.85, 0.42, 0.45 + beat * 0.5), 3, 3)
		var affordable = bool(state.get("affordable", true))
		Ui.draw_plant_icon(self, card_id, Rect2(7, 13, size.x - 14, size.y - 53), Color.WHITE if affordable else Color(1, 1, 1, 0.44))
		var name_text = String(def.name)
		var name_size = mini(Ui.font_size(14), int((size.x - 8) / maxi(1, name_text.length())))
		draw_string(Ui.body_font(), Vector2(0, size.y - 27), name_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, name_size, Ui.TEXT)
		draw_line(Vector2(10, size.y - 21), Vector2(size.x - 10, size.y - 21), Color(Ui.GOLD_DIM, 0.35), 1, true)
		draw_string(Ui.medium_font(), Vector2(0, size.y - 7), str(int(state.get("price",def.cost))), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color("#ffe4a6") if dawn else (Ui.JADE_LIGHT if int(state.get("discount",0))>0 else (Ui.GOLD_BRIGHT if affordable else Ui.BAD)))
		var key_text = _key_caption()
		var key_width = Ui.body_font().get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var key_size = mini(10, floori(10 * minf(1.0, (size.x - 14) / maxf(1, key_width))))
		draw_string(Ui.body_font(), Vector2(7, 14), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, key_size, Ui.TEXT_DIM)
		var cooldown = float(state.get("cooldown", 0.0))
		if cooldown > 0.05:
			var ratio = clampf(cooldown / float(state.get("cooldown_max", 1.0)), 0, 1)
			draw_rect(Rect2(4, 4, size.x - 8, (size.y - 26) * ratio), Color(0.015, 0.035, 0.04, 0.7))
			draw_string(Ui.medium_font(), Vector2(0, size.y * 0.5), str(ceili(cooldown)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, Ui.GOLD_BRIGHT)
		if bool(state.get("no_placement", false)):
			Ui.draw_plate(self, Rect2(4, 4, size.x - 8, 20), Color("#3c251c"), Ui.GOLD_DIM, 2, 1)
			draw_string(Ui.body_font(), Vector2(0, 19), "暂无落点", HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Ui.WARN)
		elif dawn:
			_dawn_badge(false)

	func _dawn_badge(mobile: bool) -> void:
		var width := 48.0 if mobile else 27.0
		var area := Rect2(size.x - width - 5, 5, width, 22.0 if mobile else 15.0)
		Ui.draw_plate(self, area, Color("#46291b"), Color("#e3ae60"), 3, 1)
		draw_string(Ui.medium_font(), area.position + Vector2(0, area.size.y - 3), "八折",
			HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 18 if mobile else 11, Ui.GOLD_BRIGHT)

func _on_active_skill() -> void:
	if focus_plant==null:return
	if not game.active_skill_panel_enabled():game.sim.deny("当前仅开启右键图标施放",focus_plant.pos);return
	var ultimate: bool = focus_plant.is_ultimate
	var activated := trigger_active_skill(focus_plant)
	if activated and ultimate and game.mobile:
		close_fan()
	_sync_fan()
	refresh()


func trigger_active_skill(plant) -> bool:
	var sim: Sim = game.sim
	if not game.mobile and int(sim.active_skill_status(plant).get("rush_cost", 0)) > 0:
		return sim.rush_active_skill(plant)
	return sim.activate_skill(plant)
