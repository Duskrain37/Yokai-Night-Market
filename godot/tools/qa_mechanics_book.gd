extends SceneTree

const Game = preload("res://scripts/game.gd")
const Book = preload("res://data/mechanics_book.gd")
const GuideView = preload("res://ui/mechanics_book_view.gd")

class TestGame extends Game:
	var profile := ""
	func _data_path(path: String) -> String:
		return profile.path_join(path.get_file())

var game: TestGame
var captures := 0
var checks := 0
var failures := 0
var folder := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", description)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mobile := "--mobile" in args
	var width := 1600
	for arg in args:
		if arg.is_valid_int(): width = int(arg)
	folder = ProjectSettings.globalize_path("res://../tmp/tutorial-guide/%s-%d" % ["mobile" if mobile else "desktop", width])
	DirAccess.make_dir_recursive_absolute(folder)
	game = TestGame.new()
	game.profile = folder.path_join("profile-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(game.profile)
	root.add_child(game)
	await _settle()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(width, roundi(float(width) * 9 / 16))
	game.set_process(false)
	game.open_almanac()
	await _settle()
	var tab := _button(game.screen_node, "门道考")
	_check(tab != null and tab.is_visible_in_tree(), "mechanics tab is part of the normal almanac")
	if tab == null:
		quit(1)
		return
	tab.pressed.emit()
	await _settle()
	_check(game.screen_node.tab == "guide", "mechanics tab opens from Plant Almanac")
	var paragraphs := 0
	var observed_factors := {}
	for chapter in Book.CHAPTERS.size():
		if mobile:
			var picker := _option_picker(game.screen_node)
			_check(picker != null, "touchable topic picker is present")
			if picker != null: picker.item_selected.emit(chapter)
		else:
			var topic := _button(game.screen_node, String(Book.CHAPTERS[chapter][0]))
			if topic != null: topic.pressed.emit()
		await _settle()
		_check(game.screen_node.index == chapter, "topic navigation selects page %d" % chapter)
		var lines := _paragraphs(game.screen_node)
		_check(lines.size() == Book.entries(chapter).size(), "every topic entry is rendered for page %d" % chapter)
		for paragraph: GuideView.Paragraph in lines:
			paragraphs += 1
			var widths := Array(paragraph._widths)
			_check(not widths.is_empty() and widths.max() < paragraph.size.x and widths.min() > 0.0,
				"explanation is typeset inside available column: " + paragraph.text.left(12))
			_check(widths.size() == 1 or widths.max() / widths.min() < 1.25,
				"explanation wraps with balanced line lengths: " + paragraph.text.left(12))
			_check(Array(paragraph.text.split("")).all(func(glyph): return paragraph.font.has_char(glyph.unicode_at(0))),
				"body font covers every character: " + paragraph.text.left(12))
		if Book.CHAPTERS[chapter][0] == "难度与噩梦因子":
			for factor in Book.NightmareRules.FACTORS:
				observed_factors[factor.id] = _has_label(game.screen_node, String(factor.name))
		if chapter in [0, 3, 5, 6, 8]: await _capture("topic-%d" % chapter)
	_check(paragraphs >= 80, "player mechanics, all eight maps and challenge rules are present")
	_check(observed_factors.size() == 21 and observed_factors.values().all(func(found): return found), "all nightmare factors have their own entry")
	game.close_overlay()
	game.open_almanac("plant", Content.PLANT_ORDER.find("shooter"))
	await _settle()
	var pages := _label_texts(game.screen_node)
	var normal := _first_label_containing(pages, "连发")
	var ultimate := pages.find("终极进化 · 万应司命")
	_check(normal >= 0 and normal < ultimate, "ultimate form appears after ordinary progression")
	_check(_first_label_containing(pages, "实战愿力") < 0, "plant entry omits shared ultimate formulas")
	game.close_overlay()
	game.start_tutorial(2)
	await _settle()
	_check(game.sim.tutorial_planting_cell() == Vector2i(1, 0), "lesson two starts with a fixed golden planting square")
	await _capture("lesson-two-planting")
	for id in ["lantern", "wall", "shooter", "lobber", "censer", "umbrella"]:
		var index: int = game.tutorial_cards(2).find(id)
		var cell: Vector2i = game.sim.tutorial_planting_cell()
		_check(game.sim.try_place_card(index, cell.x, cell.y, Geo.screen_cell_center(cell.x, cell.y, game.sim.rows)), "lesson two enters " + String(id))
		if id == "shooter":
			game.hud.refresh()
			await _capture("lesson-two-shield")
		for step in 80:
			if game.sim.tutorial_step() != "show": break
			game.sim.tick(0.1)
	game.hud.refresh()
	_check(game.sim.tutorial_step() == "bomb" and game.sim.tutorial.demo_guests.size() == 3, "bomb visitors arrive before the instruction")
	await _capture("lesson-two-bomb")
	game.start_tutorial(3)
	await _settle()
	var shortcut := _button(game.hud, "翻开门道考")
	_check(shortcut != null, "lesson three has a mechanics shortcut")
	await _capture("lesson-three")
	if shortcut != null:
		shortcut.pressed.emit()
		await _settle()
		_check(game.screen_node.tab == "guide" and game.sim.tutorial.tasks.almanac, "lesson shortcut opens the mechanism book and records the task")
	game.free()
	print("MECHANICS BOOK ", checks, " CHECKS, ", captures, " CAPTURES, ", paragraphs, " ENTRIES, FAILURES ", failures)
	quit(int(failures != 0))


func _button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption: return node
	for child in node.get_children():
		var match_button := _button(child, caption)
		if match_button != null: return match_button
	return null


func _option_picker(node: Node) -> OptionButton:
	if node is OptionButton: return node
	for child in node.get_children():
		var picker := _option_picker(child)
		if picker != null: return picker
	return null


func _paragraphs(node: Node) -> Array[GuideView.Paragraph]:
	var found: Array[GuideView.Paragraph] = []
	if node is GuideView.Paragraph: found.append(node)
	for child in node.get_children(): found.append_array(_paragraphs(child))
	return found


func _label_texts(node: Node) -> Array[String]:
	var lines: Array[String] = []
	if node is Label: lines.append(node.text)
	for child in node.get_children(): lines.append_array(_label_texts(child))
	return lines


func _has_label(node: Node, caption: String) -> bool:
	return _label_texts(node).has(caption)


func _first_label_containing(lines: Array[String], prefix: String) -> int:
	for i in lines.size():
		if lines[i].contains(prefix): return i
	return -1


func _settle() -> void:
	for frame in 4: await process_frame


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await _settle()
	await RenderingServer.frame_post_draw
	var code := root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	_check(code == OK, "saved " + name)
	if code == OK: captures += 1
