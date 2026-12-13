extends RefCounted

const Book = preload("res://data/mechanics_book.gd")
const FormulaText = preload("res://ui/formula_text.gd")
const INK := Color("#3b3027")
const HEADING := Color("#743d2c")
const COMBAT_FORMULA_INTROS := {
	"一次攻击打多少": "先算草木打出的伤害，命中后再算恶客掉多少耐久。",
	"减伤要分次算": "每个减伤效果都从上一层剩下的伤害里扣除。",
	"恶客为什么挨得更疼": "易伤会让恶客在被击中时多受伤害。身体和护具分别计算。",
	"多久出手一次": "攻击和产香各有自己的计时，分别使用对应的加成。",
	"恶客一秒走多远": "下面是普通恶客能够正常行进时使用的移速。",
	"走路速度的例子": "这名恶客平时每秒走 1 格，现在有两种加速和两种减速。",
	"查看身体和护具的状态": "先计算护具扣掉多少耐久，再算还剩多少伤害会打到身体。",
}


class Paragraph extends Ui.Explanation:
	func _ready() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		justification_flags = 0
		add_theme_constant_override("line_spacing", 7)
		add_theme_font_override("font", Ui.body_font())
		add_theme_color_override("font_color", INK)
		super._ready()


static func page(parent: Control, chapter: int, mobile: bool, formula_mode := false) -> void:
	var heading := Ui.title(String(Book.CHAPTERS[chapter][0]), 32, HEADING)
	heading.name = "MechanicsTopic"
	parent.add_child(heading)
	var column := Ui.vbox(19)
	parent.add_child(column)
	for entry: Array in Book.entries(chapter):
		var subject := String(entry[0])
		var article := Ui.vbox(6)
		column.add_child(article)
		article.add_child(Ui.hline(Color("#d0b38e"), 1.0))
		var title := Ui.hbox(14)
		article.add_child(title)
		var label := Ui.strong(subject, 22, HEADING)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_child(label)
		if entry.size() > 2:
			title.add_child(Ui.label(String(entry[2]), 16, HEADING))
		var paragraph := Paragraph.new()
		paragraph.name = "MechanicsExplanation"
		paragraph.base_size = 21
		paragraph.text = String(COMBAT_FORMULA_INTROS.get(subject, entry[1])) if formula_mode else String(entry[1])
		paragraph.accessibility_name = paragraph.text
		article.add_child(paragraph)
		if not mobile and not formula_mode and COMBAT_FORMULA_INTROS.has(subject):
			continue
		var equations := Book.formulas(subject)
		if equations.is_empty():
			continue
		var formula_box := PanelContainer.new()
		var background := Ui.flat(Color("#e9d7bb"), Color("#c7a982"), 4, 1)
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			background.set_content_margin(side, 10)
		formula_box.add_theme_stylebox_override("panel", background)
		article.add_child(formula_box)
		var formula_lines := Ui.vbox(4)
		formula_box.add_child(formula_lines)
		for equation: String in equations:
			var expression: Control = FormulaText.label(equation, 20, INK) if formula_mode else Ui.explanation(equation, 20, INK)
			expression.name = "MechanicsFormula%d" % formula_lines.get_child_count()
			formula_lines.add_child(expression)
