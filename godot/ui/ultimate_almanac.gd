extends RefCounted

const Ultimates = preload("res://data/ultimates.gd")
const ActiveSkills = preload("res://data/active_skills.gd")
const SkillArt = preload("res://ui/skill_art.gd")


static func section(origin: String, mobile: bool, formula_mode := false) -> Control:
	var form: String = Ultimates.DEFINITIONS[origin].ultimate_type
	var skill := ActiveSkills.definition(form)
	var panel := Ui.panel(0.96, Color("#b37b50"), 12, 1)
	panel.set_meta("paper_dark", true)
	var box := Ui.vbox(13)
	panel.add_child(box)
	box.add_child(Ui.title("终极进化 · %s" % Content.PLANTS[form].name, 38 if mobile else 28, Ui.GOLD_BRIGHT))
	var layout := Ui.hbox(18)
	box.add_child(layout)
	var portrait := TextureRect.new()
	portrait.texture = Ui.sprite("ultimate-cat-portrait" if form == "ultimate-cat" and not mobile else form)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(275, 300) if mobile else Vector2(210, 222)
	layout.add_child(portrait)
	var detail := Ui.vbox(10)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(detail)
	detail.add_child(Ui.strong("耐久 %d" % int(Content.PLANTS[form].hp),
		26 if mobile else 18, Ui.GOLD_BRIGHT))
	var description := Almanac.plant_ability(form)
	if form == "ultimate-shooter" and not mobile:
		description = "签筒的终极形态。进化时的愿能决定签弹伤害、追魂弹数量和掌万签的冷却时间。"
	_paragraph(detail, description, mobile)
	var action := Ui.hbox(10)
	detail.add_child(action)
	var icon := TextureRect.new()
	icon.texture = SkillArt.texture(String(skill.icon))
	icon.custom_minimum_size = Vector2.ONE * (52 if mobile else 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	action.add_child(icon)
	action.add_child(Ui.strong(String(skill.name), 31 if mobile else 21, Ui.GOLD_BRIGHT))
	if mobile:
		_paragraph(detail, String(skill.summary), true)
	else:
		var note := "以下公式中的愿能最低按 40、最高按 115 代入。终极进化时的初始愿能最高为 100，无尽中可用太极愿鼎提高。" if formula_mode else \
			"每条数值都先列出愿能 40 至 100 的范围，再列出无尽用太极愿鼎升到 115 时的数值。"
		_paragraph(detail, note, false)
	box.add_child(Ui.hline(Ui.GOLD_DIM))
	for row in Almanac.ultimate_rows(form, mobile, formula_mode):
		if String(row.label) in ["进化香火", "耐久", "愿力", "献祭", "愿能"]:
			continue
		box.add_child(Ui.strong(String(row.label), 27 if mobile else 18, Ui.GOLD_BRIGHT))
		_paragraph(box, String(row.value), mobile)
		for value: String in row.get("values", []):
			if value.is_empty():
				continue
			if formula_mode:
				box.add_child(preload("res://ui/formula_text.gd").label(value, 17, Ui.TEXT))
			else:
				_paragraph(box, value, false)
	return panel


static func _paragraph(box: Control, text: String, mobile: bool) -> void:
	var label := Ui.label(text, 26) if mobile else Ui.explanation(text, 17)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
