## 备战：左边是十八种草木名册，右边是上场卡组、今夜恶客与开战。
##
## 与 v0.2.4 的差异：名册与卡组分栏，不再与提示文字共用一块区域（旧版训练备战
## 的文字交叠正是这么来的）；卡组上限十二张，超出时给出明确提示。
extends Control
const Art = preload("res://ui/market_art.gd")
const Nightmare = preload("res://data/nightmare.gd")

var game = null
var _picked: Array = []
var _roster_nodes: Array = []
var _slot_nodes: Array = []
var _warning: Label = null
var _inactive_factors: Label = null
var _recommendation: Label = null
var _count_label: Label = null
var _fix_row: HBoxContainer = null
var _producer_warning: ConfirmationDialog = null
var _filter = "全部"
var _query = ""
var _filter_buttons: Dictionary = {}
var _empty_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picked = Array(game.prep.get("selected", [])).duplicate()
	if _picked.is_empty():
		_picked = game.loadout.duplicate()
	_backdrop()
	_header()
	_roster()
	_slots()
	game.play_music_scene("menu")
	# 进入备战先放镜头：镜头期间整页隐形、不抢点击
	_play_cinema()


## v0.2.4 的备战镜头：推镜 → 报幕 → 恶客列队 → 淡入备战页。
func _play_cinema() -> void:
	if Art.reduced_motion:
		return
	var level: Dictionary = _level()
	var cinema := PrepCinema.new()
	cinema.level = level
	cinema.zombie_types = Content.plants_in_level(level)
	for child in get_children():
		if child == cinema:
			continue
		child.visible = false
	add_child(cinema)
	cinema.finished.connect(func(): _reveal_after_cinema())


## QA 截图不等开场镜头
func skip_cinema() -> void:
	for child in get_children():
		if child is PrepCinema:
			child.queue_free()
	_reveal_after_cinema()


func _reveal_after_cinema() -> void:
	for child in get_children():
		if child is PrepCinema:
			continue
		child.visible = true
		child.modulate.a = 0.0
		if game._qa: child.modulate.a = 1.0
		else: create_tween().tween_property(child, "modulate:a", 1.0, 0.24)


func _capacity() -> int:
	if String(game.settings.difficulty)!="nightmare" or bool(game.prep.get("training",false)):return Sim.MAX_LOADOUT
	return Nightmare.loadout_limit(Dictionary(game.settings.get("nightmare_factors", {})))

func _level() -> Dictionary:
	return game.prep.get("level", Content.get_level(1))


func _backdrop() -> void:
	Art.backdrop(self, Content.map_picture(_level(), true), 0.58)
	Art.vignette(self, 0.45, 0.2)


func _header() -> void:
	var level = _level()
	var training = bool(game.prep.get("training", false))
	var back = Ui.button("← 返回", 18, 120, 40)
	back.position = Vector2(48, 34)
	back.pressed.connect(func():
		if training:
			game.show_training_menu()
		else:
			game.show_levels())
	add_child(back)
	var title = Ui.title("备战 · %s" % String(level["name"]), 44, Ui.GOLD_BRIGHT)
	title.position = Vector2(84, 88)
	add_child(title)
	var detail = "%s·%s · %s · %d 大波 · 三星：一夜不动用门神" % [
		level["day_name"],level["day_sub"],level["tag"],Content.wave_groups(level)]
	if bool(level.get("special",false)):
		detail="三十二大波 · 八位恶首 · 每四波转入下一段 · 阵容与香火保留"
	var danger_label=Ui.label("今夜凶险",16,Ui.TEXT_DIM)
	danger_label.position=Vector2(1070,103);add_child(danger_label)
	var danger=preload("res://ui/threat_meter.gd").new()
	danger.position=Vector2(1180,108);danger.size=Vector2(330,16)
	danger.values=Content.SPECIAL_THREATS if bool(level.get("special",false)) else [float(level.threat)]
	add_child(danger)
	if training:
		detail = "训练场 · %s·%s · 不刷波次、不判负、起手 1000 香火" % [
			level["day_name"], level["day_sub"]]
	var sub = Ui.label(detail, 18, Ui.TEXT_DIM)
	sub.position = Vector2(88, 151)
	add_child(sub)
	# 三夜样板：这一夜只练一件事，写在右上角的暗底题签上
	var theme := String(level.get("theme", ""))
	if theme != "":
		var plate := PanelContainer.new()
		plate.position = Vector2(510, 32)
		plate.custom_minimum_size = Vector2(1042, 0)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_theme_stylebox_override("panel", Ui.flat(
			Color(0.05, 0.06, 0.08, 0.8), Color(Ui.VERMILION.r, Ui.VERMILION.g,
				Ui.VERMILION.b, 0.55), 8, 1))
		var row := Ui.hbox(10)
		plate.add_child(row)
		row.add_child(Ui.seal("题", 30.0))
		var line := Ui.strong(theme, 17, Color(0.96, 0.9, 0.78))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(950, 0)
		row.add_child(line)
		add_child(plate)
	var rule = ColorRect.new()
	rule.color = Color(Ui.GOLD_DIM.r, Ui.GOLD_DIM.g, Ui.GOLD_DIM.b, 0.6)
	rule.position = Vector2(100, 182)
	rule.size = Vector2(1400, 1)
	add_child(rule)


func _roster() -> void:
	var panel = Ui.panel()
	panel.position = Vector2(48, 206)
	panel.size = Vector2(986, 654)
	Ui.extend_to_bottom(panel)
	add_child(panel)
	var box = Ui.vbox(10)
	panel.add_child(box)
	var head = Ui.hbox(14)
	box.add_child(head)
	head.add_child(Art.icon_control("book", 28, Ui.GOLD))
	var title = Ui.strong("草木名册", 23, Ui.GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var search = LineEdit.new()
	search.name = "RosterSearch"
	search.placeholder_text = "查找草木或本事…"
	search.custom_minimum_size = Vector2(242, 36)
	search.add_theme_font_size_override("font_size", 16)
	search.text_changed.connect(func(value): _query = value.strip_edges(); _apply_filter())
	head.add_child(search)
	var filters = Ui.hbox(8)
	box.add_child(filters)
	for category in ["全部", "产能", "输出", "功能"]:
		var button = Ui.button(category, 15, 76, 32)
		button.pressed.connect(func(): _filter = category; _apply_filter(); game.play_sfx("click"))
		filters.add_child(button)
		_filter_buttons[category] = button
	var note = Ui.label("左键入组 · 右键翻阅图鉴", 14, Ui.TEXT_DIM)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	filters.add_child(note)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	_roster_nodes.clear()
	for type in Content.PLANT_ORDER:
		var card = PlantPickCard.new()
		card.plant_id = String(type)
		card.screen = self
		card.custom_minimum_size = Vector2(144, 174)
		grid.add_child(card)
		_roster_nodes.append(card)
	_empty_label = Ui.label("没有找到相应草木。试试名字或本事，也可以切回“全部”。", 18, Ui.TEXT_DIM)
	_empty_label.custom_minimum_size = Vector2(880, 80)
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grid.add_child(_empty_label)
	_apply_filter()

func _category(type: String) -> String:
	var def:Dictionary=Content.PLANTS[type]
	if String(def.role)=="产能":return "产能"
	if type=="ruin-cap":return "输出"
	if String(def.role) in ["防御","辅助","灰烬"]:return "功能"
	return "输出"

func _allowed(type: String) -> bool:
	return bool(game.prep.get("training", false)) or String(game.settings.difficulty) != "nightmare" \
		or Nightmare.allows_plant(type, Dictionary(game.settings.get("nightmare_factors", {})))

func _restriction(type: String) -> String:
	return "" if _allowed(type) else "「灰契封炉」禁止携带灰烬草木。"

func _forbidden() -> Array:
	return _picked.filter(func(type):return not _allowed(type))

func _forbidden_warning(cards: Array) -> String:
	var names := PackedStringArray()
	for type in cards:
		names.append(String(Content.PLANTS[type].name))
	return "「灰契封炉」禁止携带灰烬类草木。请取下%s，再开战。" % "、".join(names)

func _apply_filter() -> void:
	for key in _filter_buttons: Ui.set_button_active(_filter_buttons[key], key == _filter)
	for card in _roster_nodes:
		var def: Dictionary = Content.PLANTS[card.plant_id]
		var matches = _query.is_empty() or (String(def.name) + String(def.role) + Almanac.plant_pitch(card.plant_id)).contains(_query)
		card.visible = matches and (_filter == "全部" or _category(card.plant_id) == _filter)
	if _empty_label != null:
		_empty_label.visible = _roster_nodes.all(func(card): return not card.visible)


func _slots() -> void:
	var panel = Ui.panel(0.9)
	panel.position = Vector2(1054, 206)
	panel.custom_minimum_size = Vector2(498, 654)
	Ui.extend_to_bottom(panel)
	add_child(panel)
	var box = Ui.vbox(8)
	panel.add_child(box)
	var head = Ui.hbox(10)
	box.add_child(head)
	head.add_child(Ui.strong("上场卡组", 22, Ui.GOLD))
	_count_label = Ui.label("", 16, Ui.TEXT_DIM)
	head.add_child(_count_label)
	var grid = GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	_slot_nodes.clear()
	for i in Sim.MAX_LOADOUT:
		var slot = SlotCard.new()
		slot.index = i
		slot.screen = self
		slot.custom_minimum_size = Vector2(68, 90)
		grid.add_child(slot)
		_slot_nodes.append(slot)
	# Keep the launch controls inside the viewport even with all enemy types + water warning.
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(0,140)
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_RESERVE
	box.add_child(scroll)
	var details=Ui.vbox(6)
	details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(details)
	_warning = Ui.label("", 16, Ui.WARN)
	_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning.custom_minimum_size = Vector2(0, 40)
	details.add_child(_warning)
	_inactive_factors = Ui.label("", 15, Ui.WARN)
	_inactive_factors.name = "InactiveNightmareFactors"
	_inactive_factors.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(_inactive_factors)
	_recommendation = Ui.explanation("", 17, Ui.JADE_LIGHT)
	_recommendation.name = "Recommendation"
	details.add_child(_recommendation)
	# 水路忘带夜莲时的补救：一行按钮，只在真的缺的时候露出来
	_fix_row = Ui.hbox(8)
	details.add_child(_fix_row)
	var fix = Ui.button("把夜莲换进来", 16, 0, 38)
	fix.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fix.pressed.connect(_swap_in_lily)
	_fix_row.add_child(fix)
	details.add_child(Ui.hline(Ui.GOLD_DIM, 1.0))
	# 开战前把这张图的脾气说清楚：三句话，先看见什么、该怎么应对、最容易忘的一点。
	var special := bool(_level().get("special", false))
	var tips: Array = Content.week_tips(1 if special else int(_level().get("day", 1)))
	details.add_child(Ui.strong("地图特色", 17, Ui.GOLD))
	for tip in tips:
		var tip_line = Ui.label("· " + String(tip), 15, Ui.TEXT)
		tip_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_line.custom_minimum_size.x = 450
		details.add_child(tip_line)
	details.add_child(Ui.hline(Color(Ui.GOLD_DIM, 0.6)))
	details.add_child(Ui.strong("今夜恶客 · 点选查看对策", 17, Ui.GOLD))
	var enemies = Ui.vbox(2)
	details.add_child(enemies)
	var seen = Content.plants_in_level(_level())
	var level = _level()
	var bosses: Array = level.get("boss_checkpoints", [])
	if String(level.get("boss_id", "")) != "":
		bosses = [level["boss_id"]]
		if String(level.get("mid_boss", "")) != "":
			bosses.push_front(level["mid_boss"])
	seen = bosses.map(func(id): return "boss-" + String(id)) + seen
	var debut_prefix = "%s·%s" % [String(level["day_name"]), String(level["name"])]
	var strip = FlowContainer.new()
	strip.add_theme_constant_override("h_separation", 6)
	strip.add_theme_constant_override("v_separation", 6)
	strip.custom_minimum_size = Vector2(0, 0)
	strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	enemies.add_child(strip)
	for type in seen:
		var chip = EnemyChip.new()
		chip.zombie_id = String(type)
		chip.fresh = String(Content.first_appearance(String(type))) \
			.begins_with(debut_prefix)
		chip.screen = self
		strip.add_child(chip)
	if seen.is_empty():
		enemies.add_child(Ui.label("今夜没有新客", 15, Ui.TEXT_DIM))
	details.add_child(Ui.spacer(4))
	# 三枚小键等宽铺满一行；开战钉在面板底部，中间留白由弹性空隙吃掉
	var actions = Ui.hbox(10)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(actions)
	var auto = Ui.button("按今夜推荐配卡", 16, 0, 40)
	auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto.pressed.connect(func(): _auto_pick())
	actions.add_child(auto)
	var clear = Ui.button("清空", 16, 0, 40)
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.pressed.connect(func():
		_picked.clear()
		_refresh())
	actions.add_child(clear)
	var almanac = Ui.button("图鉴", 16, 0, 40)
	almanac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac.pressed.connect(func(): game.open_almanac("plant", 0))
	actions.add_child(almanac)
	_prep_tools(box)
	if String(game.settings.difficulty)=="nightmare" and not bool(game.prep.get("training",false)):
		var factors:=Ui.button("",18,0,52,true)
		factors.name="NightmareFactors"
		factors.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var update:=func():
			var raw := Dictionary(game.settings.get("nightmare_factors", {}))
			factors.text="噩梦因子 · %d 分  ›" % Nightmare.points(Nightmare.sanitize(raw, _level()))
		update.call()
		factors.pressed.connect(func():
			var dialog=load("res://ui/nightmare_panel.gd").new()
			dialog.game=game;dialog.level=_level();dialog.on_changed=func():update.call();_refresh()
			add_child(dialog);dialog.popup_centered()
			dialog.confirmed.connect(dialog.queue_free);dialog.canceled.connect(dialog.queue_free))
		box.add_child(factors)
	var start = Ui.button("开战" if not bool(game.prep.get("training", false)) else "进训练场",
		22, 0, 58, true)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func(): _start())
	box.add_child(start)
	_refresh()


func _prep_tools(box: VBoxContainer) -> void:
	var tools_row := Ui.hbox(10)
	box.add_child(tools_row)
	var guide_button := Ui.button("地图规则", 16, 0, 38)
	guide_button.name = "MapRules"
	guide_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_button.pressed.connect(_show_map_rules)
	tools_row.add_child(guide_button)
	var template_button := Ui.button("卡组模板", 16, 0, 38)
	template_button.name = "LoadoutTemplates"
	template_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	template_button.pressed.connect(_show_templates)
	tools_row.add_child(template_button)


func _show_map_rules() -> void:
	var guide = preload("res://ui/chapter_guide.gd").new()
	guide.game = game
	guide.week = int(_level().get("day", 1))
	guide.special = bool(_level().get("special", false))
	guide.preview = true
	add_child(guide)


func _show_templates() -> void:
	var dialog = preload("res://ui/loadout_templates_panel.gd").new()
	dialog.game = game
	dialog.cards = _picked.duplicate()
	dialog.applied.connect(_apply_template)
	add_child(dialog)
	dialog.popup_centered(dialog.min_size)


func _apply_template(cards: Array) -> void:
	_picked = cards.duplicate()
	_refresh()
	game.play_sfx("click")


func _auto_pick() -> void:
	_picked = _recommended_cards()
	_refresh()
	game.play_sfx("click")


func _recommended_cards() -> Array:
	var tips: Array = Content.night_loadout_tips(_level())
	if String(_level().get("map", "")) == "island" and not tips.has("lily"):
		tips.push_front("lily")
	var chosen: Array = []
	for type in tips + Content.PLANT_ORDER:
		if chosen.size() >= _capacity():
			break
		if Content.PLANTS.has(type) and _allowed(type) and not chosen.has(type):
			chosen.append(type)
	return chosen


func _recommendation_copy() -> String:
	var level := _level()
	var map := String(level.get("map", ""))
	var guests := Content.plants_in_level(level)
	var chosen := _recommended_cards()
	var reasons := PackedStringArray()
	if chosen.has("lily") and (map == "island" or not level.get("water_rows", []).is_empty()):
		reasons.append("涨潮会淹到一部分草木，夜莲能保护它们。" if map == "island" else "这夜有水路，夜莲能给草木垫出落脚处。")
	if chosen.has("lobber") and guests.has("shieldguard"):
		reasons.append("持牌鬼会举盾挡住竹签，汤圆仔能从盾牌上方打中它。")
	if reasons.size() < 2 and chosen.has("cat"):
		if map == "theatre":
			reasons.append("戏班会把恶客引到相邻一行，狐尾灯的火灵能转弯追过去。")
		elif map == "ghostmarket":
			reasons.append("市灯可能把来客引到不同的两行，狐尾灯能支援相邻的行。")
	if reasons.is_empty() and chosen.has("lantern") and chosen.has("wall"):
		reasons.append("红灯笼先为你攒香火，石磨把恶客拦在离后排草木较远的地方。")
	return " ".join(reasons)


## 水路没带夜莲：把它换进来，满了就顶掉这张地图最不该带的那张
func _swap_in_lily() -> void:
	if _picked.has("lily"):
		return
	var map := String(_level()["map"])
	if _picked.size() >= _capacity():
		var worst := 0
		for i in _picked.size():
			if String(_picked[i]) == "lily":
				continue
			if Content.tip_rank(map, String(_picked[i])) \
					> Content.tip_rank(map, String(_picked[worst])):
				worst = i
		_picked.remove_at(worst)
	_picked.insert(0, "lily")
	_refresh()
	game.play_sfx("click")


## 备战页点恶客头像 → 直接翻到它那一页图鉴。
func open_zombie_almanac(id: String) -> void:
	var boss_index := Almanac.BOSS_ORDER.find(id.trim_prefix("boss-")) if id.begins_with("boss-") else -1
	if boss_index >= 0:
		game.open_almanac("boss", boss_index)
		return
	var index = Content.ZOMBIE_ORDER.find(id)
	if index >= 0 and game != null:
		game.open_almanac("zombie", index)


func toggle_plant(type: String) -> void:
	if not Content.PLANTS.has(type):return
	if _picked.has(type):
		_picked.erase(type)
	elif not _allowed(type):
		_warning.text = _restriction(type) + "取消这项因子后，就可以选这张牌。"
		game.play_sfx("deny");return
	elif _picked.size() >= _capacity():
		_warning.text = "卡组已满%d张，先取下一张再选。" % _capacity()
		game.play_sfx("deny")
		_refresh()
		return
	else:
		_picked.append(type)
	game.play_sfx("click")
	_refresh()


func _refresh() -> void:
	game.prep["selected"] = _picked.duplicate()
	for card in _roster_nodes:
		card.chosen = _picked.has(card.plant_id)
		card.set_restriction(_restriction(card.plant_id))
		card.queue_redraw()
	for slot in _slot_nodes:
		slot.visible=slot.index<_capacity() or slot.index<_picked.size()
		slot.set_plant(String(_picked[slot.index]) if slot.index < _picked.size() else "")
	if _count_label != null:
		_count_label.text = "%d / %d" % [_picked.size(),_capacity()]
	if _inactive_factors != null:
		_inactive_factors.text = "" if bool(game.prep.get("training", false)) else Nightmare.inactive_copy(
			Dictionary(game.settings.get("nightmare_factors", {})), _level(), String(game.settings.difficulty))
		_inactive_factors.visible = not _inactive_factors.text.is_empty()
	if _recommendation != null:
		_recommendation.text = _recommendation_copy()
		_recommendation.visible = not _recommendation.text.is_empty()
	if _warning != null:
		var forbidden := _forbidden()
		if not forbidden.is_empty():
			_warning.text = _forbidden_warning(forbidden)
			if _picked.size() > _capacity():
				_warning.text += "\n当前卡组有 %d 张牌，行囊缄缚最多允许带 %d 张。" % [_picked.size(), _capacity()]
		elif _picked.size() > _capacity():
			_warning.text = "当前卡组有 %d 张牌，行囊缄缚最多允许带 %d 张。请取下多余草木。" % [_picked.size(), _capacity()]
		elif _picked.is_empty():
			_warning.text = "空手上阵会被恶客直接推平；至少带一株能产香火的草木。"
		elif not _has_producer():
			_warning.text = "没有产能草木，香火只靠天上掉的，会很难撑住。"
		elif _needs_lily():
			_warning.text = ("夜莲能保护涨潮时泡水的草木。" if String(_level().get("map", "")) == "island" else "水面要先放夜莲。") \
				+ "\n当前卡组没有夜莲，可用下方按钮换入。"
		else:
			_warning.text = ""
		if _level().get("water_rows", []).is_empty():
			var tidal := String(_level().get("map", "")) == "island"
			var dry := PackedStringArray()
			for type in _picked:
				var def: Dictionary = Content.PLANTS[type]
				if (bool(def.get("lily", false)) and not tidal) or bool(def.get("water_only", false)):
					dry.append(String(def.name))
			if not dry.is_empty():
				var dry_note := "%s要种在常驻水格。" if tidal else "今夜没有水格，%s无处可种。"
				_warning.text = (_warning.text + "\n" if not _warning.text.is_empty() else "") \
					+ dry_note % "、".join(dry)
		if _level().get("map", "") == "cavern":
			_warning.text = (_warning.text + "\n" if not _warning.text.is_empty() else "") \
				+ "断台上的坑洞留不住草木。开战后可在卡槽查看哪些牌暂无落点。"
	if _fix_row != null:
		_fix_row.visible = _needs_lily()


func _needs_lily() -> bool:
	var level := _level()
	return (not level.get("water_rows", []).is_empty() or String(level.get("map", "")) == "island") and not _picked.has("lily")


func _has_producer() -> bool:
	for type in _picked:
		if Content.PLANTS[type].has("produce") or Content.PLANTS[type].has("till"):
			return true
	return false


func _start() -> void:
	var forbidden := _forbidden()
	if not forbidden.is_empty():
		_warning.text = _forbidden_warning(forbidden)
		game.play_sfx("deny");return
	if _picked.size()>_capacity():
		_warning.text="行囊装不下了，请先取下多余草木。"
		game.play_sfx("deny");return
	if _picked.is_empty():
		_warning.text = "先选至少一株草木。"
		game.play_sfx("deny")
		return
	if not _has_producer():
		if _producer_warning == null:
			_producer_warning = ConfirmationDialog.new()
			_producer_warning.title = "缺少香火草木"
			_producer_warning.dialog_text = "这套草木没有能产香火的，开战后只能等天上掉落。确定仍要开战吗？"
			_producer_warning.ok_button_text = "仍要开战"
			_producer_warning.cancel_button_text = "回去选草"
			_producer_warning.confirmed.connect(_launch)
			add_child(_producer_warning)
		_producer_warning.popup_centered(Vector2i(480, 180))
		game.play_sfx("deny")
		return
	_launch()


func _launch() -> void:
	game.loadout = _picked.duplicate()
	game.save_progress()
	var level_id = int(_level()["id"])
	if bool(game.prep.get("training", false)):
		game.training = {
			"day": int(game.prep.get("training_day", 1)),
			"cooldown_locked": false,
		}
		game.start_battle(level_id, _picked, "training")
	else:
		game.start_battle(level_id, _picked, "normal")


# ── 控件 ────────────────────────────────────────────────────────────────────
class PlantPickCard extends Control:
	var plant_id = ""
	var screen = null
	var chosen = false
	var restriction := ""
	var hovered = false
	var icon: Texture2D
	var lift = 0.0:
		set(value):
			lift = value
			queue_redraw()
	var hover_tween: Tween

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		icon = Ui.sprite(plant_id)
		tooltip_text = Almanac.plant_pitch(plant_id)
		mouse_entered.connect(func(): _hover(true))
		mouse_exited.connect(func(): _hover(false))
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func set_restriction(reason: String) -> void:
		restriction = reason
		var unavailable := not reason.is_empty()
		tooltip_text = reason + ("点这张牌可以取下。" if chosen else "") if unavailable else Almanac.plant_pitch(plant_id)
		mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if unavailable and not chosen else Control.CURSOR_POINTING_HAND

	func _hover(value: bool) -> void:
		hovered = value
		if MarketArt.reduced_motion:
			queue_redraw()
			return
		if hover_tween != null: hover_tween.kill()
		hover_tween = create_tween()
		hover_tween.tween_property(self, "lift", 4.0 if value else 0.0, 0.13)

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept"):
			accept_event()
			screen.toggle_plant(plant_id)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				accept_event()
				screen.toggle_plant(plant_id)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				accept_event()
				screen.game.open_almanac("plant", Content.PLANT_ORDER.find(plant_id))

	func _draw() -> void:
		var def: Dictionary = Content.PLANTS[plant_id]
		var rect = Rect2(Vector2.ZERO, size)
		draw_style_box(MarketArt.surface("card", "hover" if hovered else "normal"), rect)
		if chosen:
			Ui.draw_plate(self, rect.grow(-3), Color(Ui.JADE, 0.10), Ui.JADE_LIGHT, 2, 2)
			draw_circle(Vector2(size.x - 17, 17), 10, Ui.JADE)
			draw_string(Ui.medium_font(), Vector2(size.x - 23, 22), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Ui.INK)
		if has_focus(): MarketArt.corners(self, rect.grow(-2), Ui.GOLD_BRIGHT)
		Ui.draw_plant_icon(self, plant_id, Rect2(12, 10 - lift, size.x - 24, size.y - 84))
		var name_size = mini(Ui.font_size(18), int((size.x - 16) / maxi(1, String(def.name).length())))
		draw_string(Ui.medium_font(), Vector2(0, size.y - 49), String(def.name), HORIZONTAL_ALIGNMENT_CENTER, size.x, name_size, Ui.TEXT)
		draw_string(Ui.body_font(), Vector2(0, size.y - 29), String(def.role), HORIZONTAL_ALIGNMENT_CENTER, size.x, Ui.font_size(13), Ui.TEXT_DIM)
		draw_line(Vector2(12, size.y - 23), Vector2(size.x - 12, size.y - 23), Color(Ui.GOLD_DIM, 0.3), 1, true)
		draw_string(Ui.medium_font(), Vector2(12, size.y - 8), "%d 香火" % int(def.cost), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.font_size(14), Ui.GOLD_BRIGHT)
		var cooldown = "%d 秒" % int(def.cooldown)
		var width = Ui.body_font().get_string_size(cooldown, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.font_size(12)).x
		draw_string(Ui.body_font(), Vector2(size.x - 12 - width, size.y - 8), cooldown, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.font_size(12), Ui.TEXT_DIM)
		if not restriction.is_empty():
			draw_rect(rect.grow(-4), Color(0.20, 0.22, 0.23, 0.68))
			var notice := "点此取下" if chosen else "灰契封炉"
			draw_string(Ui.medium_font(), Vector2(0, 40), notice, HORIZONTAL_ALIGNMENT_CENTER,
				size.x, Ui.font_size(15), Ui.TEXT)

class SlotCard extends Control:
	var index = 0
	var plant_id = ""
	var screen = null
	var icon: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func set_plant(id: String) -> void:
		if id != plant_id and id != "" and not MarketArt.reduced_motion:
			modulate = Color(1.16, 1.13, 0.95)
			create_tween().tween_property(self, "modulate", Color.WHITE, 0.18)
		plant_id = id
		icon = Ui.sprite(id) if id != "" else null
		tooltip_text = "位置 %d · %s" % [index + 1, "等待草木入组" if id == "" else Content.PLANTS[id].name]
		if id != "" and not screen._allowed(id):
			tooltip_text += "\n" + screen._restriction(id) + "点此取下。"
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if plant_id == "": return
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			accept_event()
			screen.toggle_plant(plant_id)

	func _draw() -> void:
		var rect = Rect2(Vector2.ZERO, size)
		draw_style_box(MarketArt.surface("card", "normal", Vector2.ZERO), rect)
		if has_focus(): MarketArt.corners(self, rect.grow(-2), Ui.GOLD_BRIGHT, 10)
		if plant_id == "":
			draw_string(Ui.body_font(), Vector2(0, size.y * 0.58), "%02d" % (index + 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(Ui.GOLD_DIM, 0.6))
			return
		Ui.draw_plant_icon(self, plant_id, Rect2(7, 7, size.x - 14, size.y - 30))
		var text = String(Content.PLANTS[plant_id].name)
		var text_size = mini(13, int((size.x - 10) / maxi(1, text.length())))
		draw_string(Ui.body_font(), Vector2(0, size.y - 10), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, text_size, Ui.TEXT)
		if not screen._allowed(plant_id):
			draw_rect(rect.grow(-4), Color(0.20, 0.22, 0.23, 0.68))
			draw_string(Ui.medium_font(), Vector2(0, size.y * 0.56), "点此取下", HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Ui.TEXT)


## 今夜恶客的一枚头像牌：立绘、名字、阶级色点；首遇的挂「新」，点开进图鉴。
class EnemyChip:
	extends Control
	var zombie_id := ""
	var fresh := false
	var screen = null
	var _hovered := false

	func _ready() -> void:
		custom_minimum_size = Vector2(126 if zombie_id.begins_with("boss-magistrate-") else 62, 54)
		size = custom_minimum_size
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var now_hovered := get_rect().has_point(event.position)
			if now_hovered != _hovered:
				_hovered = now_hovered
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed 				and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if screen != null:
				screen.open_zombie_almanac(zombie_id)

	func _draw() -> void:
		var boss := zombie_id.begins_with("boss-")
		var boss_id := zombie_id.trim_prefix("boss-")
		var def: Dictionary = Content.ZOMBIES.get(zombie_id, {})
		var rect := Rect2(Vector2.ZERO, size)
		var fill := Color(0.23, 0.12, 0.09, 0.92) if boss else Color(0.09, 0.11, 0.13, 0.86)
		var edge := Ui.GOLD if boss else Color(0.34, 0.30, 0.22, 0.9)
		Ui.draw_plate(self, rect, fill, Ui.GOLD_BRIGHT if _hovered else edge, 12, 1)
		var icon := Rect2((size.x - 44) * 0.5, 3, 44, 32)
		var texture := Almanac.boss_portrait(boss_id) if boss else Ui.sprite(zombie_id)
		if texture != null:
			var tex_size := texture.get_size()
			var scale := minf(icon.size.x / tex_size.x, icon.size.y / tex_size.y)
			var drawn := tex_size * scale
			draw_texture_rect(texture, Rect2(icon.position + (icon.size - drawn) * 0.5,
				drawn), false)
		var font = Ui.body_font()
		var label = Almanac.boss_name(boss_id) if boss else String(def["name"])
		var width = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2((size.x - width) * 0.5, size.y - 6.0), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ui.TEXT if _hovered else Ui.TEXT_DIM)
		var tier: Dictionary = Content.TIERS.get(String(def.get("tier", "l")), {})
		var color := Ui.VERMILION if boss else Color(String(tier.get("color", "#7f9d7a")))
		if not boss and screen != null and bool(screen.game.settings.get("tier_shapes", false)):
			Ui.draw_tier_shape(self, String(def.get("tier", "l")), Vector2(size.x - 9.0, 9.0), color)
		else:
			draw_circle(Vector2(size.x - 9.0, 9.0), 4.0, color)
		if fresh:
			Ui.draw_plate(self, Rect2(2, 2, 17, 14), Color(0.72, 0.24, 0.18, 0.95), Color.TRANSPARENT, 7, 0)
			draw_string(font, Vector2(4.5, 13.5), "新", HORIZONTAL_ALIGNMENT_LEFT, -1,
				11, Color(1, 0.96, 0.88))
