## 初次开战和备战查阅共用同一张地图说明。
extends Control
signal acknowledged
const Art = preload("res://ui/market_art.gd")
const NOTES = [
	["守住这条街", "恶客都从右边过来，五条街各走各的。先请红灯笼攒香火，再给每一行安排能出手的草木。", "前排留给石磨，能打的草木放在它后面。香火够了记得升阶；每条街尽头的门神只替你挡一次，用掉就没了。"],
	["船来之前，先清一清码头", "靠右的货垛不能种。香船和货船会轮流挑一个泊位靠岸，附近两格有恶客时，船就在河上等着，最多等八秒。", "提前把泊位清出来：香船卸下三百香火，货船会拖走一个货垛。留一手抛射，别让货垛挡住布阵。"],
	["听水声，看浮标", "第二行和第四行是水路，草木不能直接种在水面上。顺流来的恶客走得快，逆流的慢。", "先铺夜莲当底座；每条渠还有一张浮席，拖着它换到别的空泊位，或者直接点空泊位，浮席上的草木靠稳了照样出手。"],
	["潮来潮退，留意水线", "涨潮会淹没最右两列。没垫夜莲的草木泡在水里时，每秒失去100点气血。给泡水的草木补上夜莲，它就能继续出手。", "涨潮、退潮前都有文字提醒。退潮后，外缘的水还没有完全退干净。"],
	["石闸可借，断桥能补", "点右侧石闸，能把还没过闸的客人拦在闸前五秒。石闸每三十秒能用一次，留给最挤的那一波。", "旧木桥会在后半夜塌。遇见旗帜波里的衔木客，打退它就能拾木补桥；点一下断口就行。"],
	["铜铃响，云台换", "两座云台会轮番升降：开局两台都在上面，七十秒后先落下一台，此后每四十秒换一次；每三十秒，两台还会前后各错开两格。", "右侧三列石台始终稳。草木跟着台走，落进云里也能种、能铲、能升阶；产能草木在云里照常干活，其余的要等台升起来才出手。"],
	["听锣，留意借道", "第七列和第八列是戏班通道，不能种草木。挥袖引路时，三组斜巷会同时把恶客换到相邻的行。", "借道途中仍能打中，但只吃一半伤害。催场锣一响，通道里的脚步快五成，用石磨接住，或者用铜铃缓一缓。"],
	["灯亮处，客将来", "开市前三盏市灯里会先亮一盏，哪一盏亮由灯自己决定；随后一半客人会涌向它照着的两条街。", "灯只报信，不帮着打。六行都得留底子，再用余下的香火支援亮灯那两路；客潮散了，就准备下一次转灯。"],
]
const GAUNTLET_NOTE := [
	"鬼市深处的守夜规则",
	"这里在夜市街的五行摊位上迎战三十二大波恶客。每四大波会来一位恶首，共有八位。恶客越来越强，八段之间可以保留场上的草木和手中的香火。",
	"鬼市深处没有暗河水路或孤灯屿潮汐。击退第八位恶首后，可以继续挑战无尽模式。",
]
var week := 1
var game = null
var preview := false
var special := false
var _done := false

func _ready() -> void:
	name = "ChapterGuide"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 200
	var shade := ColorRect.new()
	shade.color = Color(.015,.035,.045,.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel = Ui.panel()
	panel.custom_minimum_size = Vector2(730,0)
	center.add_child(panel)
	var box = Ui.vbox(17)
	panel.add_child(box)
	var chapter := clampi(week - 1, 0, NOTES.size() - 1)
	var data: Array = GAUNTLET_NOTE if special else NOTES[chapter]
	var map_title := "鬼市深处" if special else String(Content.DAYS[chapter].sub)
	box.add_child(Ui.label("%s · 地图规则" % map_title if preview else "初到%s · 守夜小记" % map_title, 17, Ui.TEXT_DIM))
	box.add_child(Ui.title(data[0],36))
	box.add_child(Ui.hline(Color(Ui.GOLD_DIM,.5)))
	for index in [1,2]:
		var line = Ui.label(data[index], 21) if game != null and game.mobile else Ui.explanation(data[index], 21)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 680
		box.add_child(line)
	if preview:
		var close_button := Ui.button("关闭", 21, 0, 54, true)
		box.add_child(close_button)
		close_button.pressed.connect(_acknowledge)
		close_button.grab_focus()
		Art.enter(panel)
		return
	var note = Ui.label("看完再开张，这会儿街上的时间是停着的。",16,Ui.TEXT_DIM)
	box.add_child(note)
	var row = Ui.hbox(10)
	box.add_child(row)
	# 不想直接开打的人，可以先去训练场把这张图跑一遍，熟悉了再回来。
	var practice = Ui.button("先去训练场试试", 17, 0, 58)
	practice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	practice.pressed.connect(func():
		_acknowledge()
		if game != null: game.show_training_menu())
	row.add_child(practice)
	var go = Ui.button("记下了 · 点灯开张",23,0,58,true)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(_acknowledge)
	row.add_child(go)
	go.grab_focus()
	Art.enter(panel)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_F11: return
		if not event.echo and (event.keycode in [KEY_ENTER, KEY_KP_ENTER] or (preview and event.keycode == KEY_ESCAPE)):
			_acknowledge()
		get_viewport().set_input_as_handled()

func _acknowledge() -> void:
	if _done: return
	_done = true
	if not preview:
		acknowledged.emit()
	queue_free()
