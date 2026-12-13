extends RefCounted

# Each pair provides equivalent emphasis on parchment and on dark panels.
const PALETTE := {
	"damage": [Color("#952f28"), Color("#ff917e")],
	"bonus": [Color("#963f16"), Color("#ffb079")],
	"reduction": [Color("#235b83"), Color("#86cafa")],
	"vulnerability": [Color("#8c365f"), Color("#ffa4c9")],
	"wish_power": [Color("#664299"), Color("#ceafff")],
	"wish_points": [Color("#1c654f"), Color("#8bdcc0")],
	"health": [Color("#406728"), Color("#bcdd94")],
	"speed": [Color("#145c67"), Color("#87cfdb")],
	"armor": [Color("#51477a"), Color("#bcc1fa")],
	"incense": [Color("#775015"), Color("#f4cc77")],
	"timing": [Color("#694f38"), Color("#dfbd9b")],
	"variable": [Color("#465d7e"), Color("#9bbde9")],
}
const TERMS := {
	"damage": ["基础伤害", "最终伤害", "实际伤害", "输出伤害", "受到伤害", "固定伤害", "直接伤害", "持续伤害",
		"身体伤害", "原伤害", "伤害", "啃咬"],
	"bonus": ["伤害加成", "攻速加成", "攻击速度加成", "生产速度加成", "增伤", "加成", "增益"],
	"reduction": ["减伤", "输出削弱", "削弱", "攻速减益", "减益", "减速", "受到的伤害降低",
		"生产间隔缩短", "攻击间隔缩短", "保护"],
	"vulnerability": ["护具易伤", "身体易伤", "易伤", "承伤", "牵魂", "倒戈"],
	"wish_power": ["愿能", "火灵", "尾数"],
	"wish_points": ["实战愿力", "守夜愿力", "愿力折扣", "愿力"],
	"health": ["最大气血", "气血", "血量", "治疗", "回复"],
	"speed": ["进场速度", "行进速度", "攻击速度", "生产速度", "游水速度", "移速", "攻速", "加速"],
	"armor": ["护具", "护甲", "护盾", "耐久", "龟甲罩", "护身牌"],
	"incense": ["产出香火", "产香", "香火", "产量", "造价折扣", "升阶花费", "进化费用", "花费", "费用", "折扣"],
	"timing": ["攻击间隔", "生产间隔", "冷却", "持续时间", "间隔", "秒数"],
}

static var _token_roles: Dictionary = {}
static var _tokens: RegEx


class FormulaLabel extends RichTextLabel:
	var base_size := 20

	func _ready() -> void:
		get_viewport().size_changed.connect(_refresh_size)
		_refresh_size()

	func _refresh_size() -> void:
		add_theme_font_size_override("normal_font_size", Ui.explanation_size(self, Ui.font_size(base_size)))


static func label(text: String, size: int = 20, ink: Color = Ui.TEXT) -> RichTextLabel:
	var node := FormulaLabel.new()
	node.base_size = size
	node.fit_content = true
	node.scroll_active = false
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.justification_flags = 0
	node.add_theme_font_override("normal_font", Ui.body_font())
	node.add_theme_font_size_override("normal_font_size", Ui.font_size(size))
	node.add_theme_color_override("default_color", ink)
	node.add_theme_constant_override("line_separation", 7)
	node.accessibility_name = text

	if _tokens == null:
		_prepare_tokens()
	var on_dark_background := ink.r * .213 + ink.g * .715 + ink.b * .072 > .56
	var cursor := 0
	for match_token in _tokens.search_all(text):
		var start := match_token.get_start()
		if start > cursor:
			node.add_text(text.substr(cursor, start - cursor))
		var token := match_token.get_string()
		var role: String = _token_roles.get(token, "variable")
		node.push_color(PALETTE[role][int(on_dark_background)])
		node.add_text(token)
		node.pop()
		cursor = match_token.get_end()
	if cursor < text.length():
		node.add_text(text.substr(cursor))
	return node


static func _prepare_tokens() -> void:
	for role in TERMS:
		for token in TERMS[role]:
			_token_roles[token] = role
	var words := _token_roles.keys()
	words.sort_custom(func(a, b): return a.length() > b.length())
	var pattern := "|".join(words) + "|(?<![A-Za-z0-9_])[DKLMNRTUWef](?![A-Za-z0-9_])"
	_tokens = RegEx.create_from_string(pattern)
