extends SceneTree

const Game = preload("res://scripts/game.gd")
const Book = preload("res://data/mechanics_book.gd")
const GuideView = preload("res://ui/mechanics_book_view.gd")
const FormulaText = preload("res://ui/formula_text.gd")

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
	var formula_count := 0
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
			var font := paragraph.get_theme_font("font")
			var fontsize := paragraph.get_theme_font_size("font_size")
			_check(paragraph.get_line_count() == paragraph.get_visible_line_count() and paragraph.get_line_count() > 0,
				"all lines fit the article: " + paragraph.text.left(12))
			_check(paragraph.justification_flags == 0 and paragraph.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and not font is FontVariation,
				"paragraph uses regular spacing and native column wrapping: " + paragraph.text.left(12))
			_check(float(fontsize) * root.get_stretch_transform().get_scale().y >= 17.99,
				"font size meets the window minimum: " + paragraph.text.left(12))
			_check(Array(paragraph.text.split("")).all(func(glyph): return font.has_char(glyph.unicode_at(0))),
				"body font covers every character: " + paragraph.text.left(12))
		for expression: Label in game.screen_node.find_children("MechanicsFormula*", "Label", true, false):
			formula_count += 1
			var font := expression.get_theme_font("font")
			_check(expression.get_line_count() == expression.get_visible_line_count() and Array(expression.text.split("")).all(func(glyph): return font.has_char(glyph.unicode_at(0))), "formula renders completely: " + expression.text.left(12))
		if chapter == 3 and not mobile:
			_check(game.screen_node.find_children("MechanicsFormula*", "Control", true, false).is_empty(),
				"natural combat descriptions read as prose without a duplicate calculation block")
		if Book.CHAPTERS[chapter][0] == "难度与噩梦因子":
			for factor in Book.NightmareRules.FACTORS:
				observed_factors[factor.id] = _has_label(game.screen_node, String(factor.name))
		if chapter in [0, 3, 5, 6, 8]: await _capture("topic-%d" % chapter)
	_check(paragraphs >= 80, "player mechanics, all eight maps and challenge rules are present")
	_check(formula_count >= 40, "rigorous progression, endless scaling and black-market formulas remain available as plain text")
	_check(observed_factors.size() == 21 and observed_factors.values().all(func(found): return found), "all nightmare factors have their own entry")
	if not mobile:
		await _formula_mode()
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
	var next_demo := _button(game.hud, "下一步")
	_check(next_demo != null and not next_demo.visible, "next button is hidden before the demonstration")
	_check(game.sim.tutorial_planting_cell() == Vector2i(1, 0), "lesson two starts with a fixed golden planting square")
	await _capture("lesson-two-planting")
	for id in ["lantern", "wall", "shooter", "lobber", "censer", "umbrella"]:
		var index: int = game.tutorial_cards(2).find(id)
		var cell: Vector2i = game.sim.tutorial_planting_cell()
		_check(game.sim.try_place_card(index, cell.x, cell.y, Geo.screen_cell_center(cell.x, cell.y, game.sim.rows)), "lesson two enters " + String(id))
		if id == "shooter":
			game.hud.refresh()
			await _capture("lesson-two-shield")
		if id == "wall" and next_demo != null:
			game.hud.refresh()
			_check(next_demo.is_visible_in_tree(), "lesson two displays the next button during a demonstration")
			next_demo.pressed.emit()
			_check(game.sim.tutorial_step() == "shooter" and not next_demo.visible, "next button finishes only the current demonstration")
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


func _formula_mode() -> void:
	var toggle := game.screen_node.find_child("AlmanacDescriptionStyle", true, false) as Button
	_check(toggle != null and not game.settings.get("almanac_formula_mode", false), "the almanac starts in natural language")
	if toggle == null:
		return
	toggle.pressed.emit()
	await _settle()
	_check(bool(game.settings.get("almanac_formula_mode", false)), "formula preference is stored by the almanac")
	var colored_formulas := 0
	for chapter in Book.CHAPTERS.size():
		var topic := _button(game.screen_node, String(Book.CHAPTERS[chapter][0]))
		if topic != null:
			topic.pressed.emit()
		await _settle()
		var expected: Array = []
		for entry in Book.entries(chapter):
			expected.append_array(Book.formulas(String(entry[0])))
		var formulas := game.screen_node.find_children("MechanicsFormula*", "RichTextLabel", true, false)
		_check(formulas.size() == expected.size(), "all formula lines are in the colored mode on topic %d" % chapter)
		for i in mini(formulas.size(), expected.size()):
			var formula: RichTextLabel = formulas[i]
			_check(formula is FormulaText.FormulaLabel and formula.get_parsed_text() == String(expected[i]),
				"formula highlighting preserves the displayed equation: " + String(expected[i]).left(12))
			var font := formula.get_theme_font("normal_font")
			_check(formula.get_line_count() == formula.get_visible_line_count() and formula.get_line_count() > 0
				and formula.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and formula.justification_flags == 0
				and not font is FontVariation and formula.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART
				and float(formula.get_theme_font_size("normal_font_size")) * root.get_stretch_transform().get_scale().y >= 17.99,
				"colored formula fits with regular native spacing: " + String(expected[i]).left(12))
			_check(Array(String(expected[i]).split("")).all(func(glyph): return font.has_char(glyph.unicode_at(0))),
				"colored formula glyphs are available: " + String(expected[i]).left(12))
			colored_formulas += 1
		if chapter in [3, 5, 10]:
			await _capture("formula-topic-%d" % chapter)
	_check(colored_formulas >= 55, "both combat and all previously explicit formulas are available in formula mode")
	_check(FormulaText.TERMS.reduction.has("减伤") and FormulaText.TERMS.bonus.has("增伤")
		and FormulaText.TERMS.wish_power.has("愿能")
		and FormulaText.PALETTE.reduction != FormulaText.PALETTE.bonus
		and FormulaText.PALETTE.wish_power != FormulaText.PALETTE.bonus,
		"damage boosts, mitigation and wish power have separate semantic colors")
	toggle.pressed.emit()
	await _settle()
	_check(not bool(game.settings.get("almanac_formula_mode", true))
		and game.screen_node.find_children("MechanicsFormula*", "RichTextLabel", true, false).is_empty(),
		"toggling back reapplies natural language immediately")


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
