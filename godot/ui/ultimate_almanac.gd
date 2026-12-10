extends RefCounted

const Ultimates = preload("res://data/ultimates.gd")
const ActiveSkills = preload("res://data/active_skills.gd")
const SkillArt = preload("res://ui/skill_art.gd")


static func section(origin: String, mobile: bool) -> Control:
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
	portrait.texture = Ui.sprite(form)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(275, 300) if mobile else Vector2(210, 222)
	layout.add_child(portrait)
	var detail := Ui.vbox(10)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(detail)
	detail.add_child(Ui.strong("耐久 %d" % int(Content.PLANTS[form].hp),
		26 if mobile else 18, Ui.GOLD_BRIGHT))
	_paragraph(detail, Almanac.plant_ability(form), mobile)
	var action := Ui.hbox(10)
	detail.add_child(action)
	var icon := TextureRect.new()
	icon.texture = SkillArt.texture(String(skill.icon))
	icon.custom_minimum_size = Vector2.ONE * (52 if mobile else 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	action.add_child(icon)
	action.add_child(Ui.strong(String(skill.name), 31 if mobile else 21, Ui.GOLD_BRIGHT))
	_paragraph(detail, String(skill.summary), mobile)
	box.add_child(Ui.hline(Ui.GOLD_DIM))
	for row in Almanac.plant_rows(form):
		if String(row.label) in ["进化香火", "耐久", "愿力", "献祭", "愿能"]:
			continue
		box.add_child(Ui.strong(String(row.label), 27 if mobile else 18, Ui.GOLD_BRIGHT))
		_paragraph(box, String(row.value), mobile)
	return panel


static func _paragraph(box: Control, text: String, mobile: bool) -> void:
	var label := Ui.label(text, 26 if mobile else 17)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
