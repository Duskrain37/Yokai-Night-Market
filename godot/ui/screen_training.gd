extends Control
const Art = preload("res://ui/market_art.gd")
var game = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Art.backdrop(self, Art.ROOT + "menu-ensemble.png", 0.78)
	_build()
	Art.enter(self)

func _start_lesson(lesson: int) -> void:
	game.start_tutorial(lesson)


func _start_training_day(day: int) -> void:
	game.prep = {"training_day": day}
	game.show_prep(Content.level_id_for(day), true, day)

func _build() -> void:
	var back = Ui.button("← 回封面", 17, 142, 42)
	back.position = Vector2(48, 36)
	back.pressed.connect(game.show_menu)
	add_child(back)
	var title = Ui.title("训练与教程", 46)
	title.position = Vector2(78, 104)
	add_child(title)
	var note = Ui.label("先跟街坊学会守夜，再到训练场试一试自己的搭配。", 18, Ui.TEXT_DIM)
	note.position = Vector2(84, 169)
	add_child(note)
	var tutorial = Ui.panel()
	tutorial.position = Vector2(48, 226)
	tutorial.size = Vector2(520, 628)
	Ui.extend_to_bottom(tutorial,46)
	add_child(tutorial)
	var box = Ui.vbox(12)
	tutorial.add_child(box)
	box.add_child(Ui.title("初来夜市", 34))
	var note2 = Ui.label("四课可以分开练习。", 17, Ui.TEXT_DIM)
	note2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note2.custom_minimum_size.x = 450
	box.add_child(note2)
	box.add_child(Ui.hline(Color(Ui.GOLD_DIM, 0.5)))
	var done: Array = game.progress.get("tutorial_lessons", [])
	var lessons = [
		[1, "摆摊守夜", "收香火，给签筒升阶，再用石磨挡住恶客。", "约 3 分钟"],
		[2, "草木怎样配合", "把九种草木种在指定的位置，看它们怎样对付恶客。", "约 4 分钟"],
		[3, "查规则和练习", "打开门道考，试试训练场的作弊菜单和战斗速度。", "约 3 分钟"],
		[4, "愿力与终极进化", "让红灯笼攒够愿力，亲手完成献祭，再施放「点亮天明」。", "约 2 分钟"],
	]
	for item in lessons:
		var card = Ui.panel(0.55)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(card)
		var row = Ui.hbox(10)
		card.add_child(row)
		var text = Ui.vbox(2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var learned := int(item[0]) in done
		text.add_child(Ui.strong("第 %d 课 · %s%s" % [item[0], item[1], "（已学）" if learned else ""],
			20, Ui.GOLD_BRIGHT if learned else Ui.GOLD))
		var desc = Ui.label(String(item[2]), 15, Ui.TEXT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size.x = 320
		text.add_child(desc)
		text.add_child(Ui.label(String(item[3]), 14, Ui.TEXT_DIM))
		var go = Ui.button("开始这一课", 16, 118, 40, true)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		go.pressed.connect(_start_lesson.bind(int(item[0])))
		row.add_child(go)
	var space = Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(space)
	var hint = Ui.label("跳过某一课也没关系，随时可以回来补。", 15, Ui.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	var sandbox = Ui.panel()
	sandbox.position = Vector2(588, 226)
	sandbox.size = Vector2(964, 628)
	Ui.extend_to_bottom(sandbox,46)
	add_child(sandbox)
	var content = Ui.vbox(14)
	sandbox.add_child(content)
	content.add_child(Ui.title("自由训练场", 34))
	var info = Ui.explanation("开局有 1000 香火，你可以自选卡组并手动召来恶客。训练场可以反复练习，成绩只在当局查看。", 17, Ui.TEXT_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(info)
	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 16)
	content.add_child(grid)
	for i in Content.DAYS.size():
		var card = Ui.vbox(0)
		card.custom_minimum_size = Vector2(216, 202)
		grid.add_child(card)
		var picture = TextureRect.new()
		picture.texture = load(Content.map_picture(Content.DAYS[i], true))
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.custom_minimum_size = Vector2(216, 148)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(picture)
		var button = Ui.button("%s·%s" % [Content.DAYS[i].name, Content.DAYS[i].sub], 17, 216, 48)
		button.pressed.connect(_start_training_day.bind(i + 1))
		card.add_child(button)
