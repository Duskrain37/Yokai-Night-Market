extends VBoxContainer

signal evolve_requested
signal skill_requested

const Ultimates = preload("res://data/ultimates.gd")
const SkillArt = preload("res://ui/skill_art.gd")
const Art = preload("res://ui/market_art.gd")

var sim: Sim
var plant
var mobile := false
var allow_skill := true
var _button: Button
var _meter: Control
var _badge: Control
var _note: Label
var _numbers: Label
var _skill := {}
var _clock := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 7)
	if plant.is_ultimate:
		_build_ascended()
	else:
		_build_wish()
	refresh()


func _build_wish() -> void:
	var row := Ui.hbox(10)
	add_child(row)
	_meter = Control.new()
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.custom_minimum_size = Vector2(240, 46)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.draw.connect(_paint_wish)
	row.add_child(_meter)
	_button = Ui.button("终极进化", 28, 222, 56, true)
	_button.name = "UltimateEvolve"
	_button.pressed.connect(func(): evolve_requested.emit())
	row.add_child(_button)
	_note = Ui.label("", 22, Ui.TEXT_DIM)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)


func _build_ascended() -> void:
	var row := Ui.hbox(12)
	add_child(row)
	_meter = Control.new()
	_meter.name = "UltimatePowerSeal"
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.custom_minimum_size = Vector2(172, 102 if mobile else 76)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.draw.connect(_paint_seal)
	row.add_child(_meter)
	_button = Ui.button("", 28, 340, 102, true) if mobile else Ui.button("", 18, 64, 64, true)
	_button.name = "SimingVolley" if mobile else "UltimateSkill"
	if mobile:
		_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_button.pressed.connect(func(): skill_requested.emit())
	row.add_child(_button)
	_badge = Control.new()
	if mobile:
		_badge.position = Vector2(12, 13)
		_badge.size = Vector2(76, 76)
	else:
		_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE)
		_badge.offset_left = 9
		_badge.offset_top = 9
		_badge.offset_right = -9
		_badge.offset_bottom = -9
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.draw.connect(func(): SkillArt.draw(_badge, Rect2(Vector2.ZERO, _badge.size), _skill, _clock))
	_button.add_child(_badge)
	if mobile:
		_numbers = Ui.label("", 25, Ui.GOLD_BRIGHT)
		_numbers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(_numbers)


func refresh() -> void:
	if plant == null or plant.dead:
		hide()
		return
	visible = plant.is_ultimate or plant.wish_unlocked()
	if not visible:
		return
	if not plant.is_ultimate:
		var status := sim.ultimate_status(plant)
		var missing: Array = status.get("missing", [])
		_button.disabled = not bool(status.get("ready", false))
		_button.tooltip_text = "\n".join(missing) if _button.disabled else "预计消耗 %d 香火 · 愿能 %d" % [status.cost, status.power]
		_note.text = " · ".join(missing) if _button.disabled else _button.tooltip_text
		_meter.queue_redraw()
		return
	_skill = sim.active_skill_status(plant)
	_button.disabled = not allow_skill or (not bool(_skill.get("ready", false)) if mobile else not SkillArt.actionable(_skill))
	var skill_name := String(_skill.get("name", Ultimates.DEFINITIONS[plant.ultimate_origin].skill_name))
	_button.set_meta("skill_name", skill_name)
	_button.tooltip_text = skill_name if allow_skill else skill_name + "\n当前使用右键施放"
	var rush := SkillArt.rush_copy(_skill)
	if not mobile and not rush.is_empty():
		_button.tooltip_text += "\n" + rush
	if mobile:
		var left := float(_skill.get("left", 0))
		_button.text = "%s\n%.1f 秒" % [skill_name, left] if left > 0 else skill_name
		_button.tooltip_text = String(_skill.get("summary", ""))
		if not allow_skill:
			_button.tooltip_text = "当前仅开启右键图标施放\n" + _button.tooltip_text
		_numbers.text = _mobile_readout(int(plant.ultimate_power))
	_meter.queue_redraw()
	if _badge != null:
		_badge.queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	if is_visible_in_tree() and plant.is_ultimate:
		_meter.queue_redraw()
		_badge.queue_redraw()


func _mobile_readout(power: int) -> String:
	match plant.type:
		"ultimate-cat":
			return "%d 尾火灵 · 单尾斩击 %d · 牵魂传导 %d%%\n九尾魅阵倒戈 %d 位 · 冷却 %d 秒" % [
				Ultimates.fox_spirit_count(power), Ultimates.fox_slash_damage(power),
				roundi(Ultimates.fox_link_rate(power) * 100), Ultimates.fox_charm_count(power), Ultimates.fox_cooldown(power)]
		"ultimate-lantern":
			var realm: int = sim.lantern_realm_tier
			return "香珠 %d 香火 · 一境增伤 %d%% · 三境攻速 +%d%%\n当前 %s · 续命基础 %d 香火 · 天明 %d 秒 / 冷却 %d 秒" % [
				Ultimates.lantern_incense(power), roundi(Ultimates.lantern_damage_bonus(power) * 100),
				roundi(Ultimates.lantern_haste_bonus(power) * 100), ["未开境", "一境", "二境", "三境"][clampi(realm, 0, 3)],
				Ultimates.lantern_save_cost(power), Ultimates.lantern_dawn_duration(power), Ultimates.lantern_dawn_cooldown(power)]
		"ultimate-ember":
			return "弹匣 %d 轮 · 曜弹 %d · 火蜕 %d · 灼烧 %d/秒\n本体易伤 +%d%% · 护具易伤 +%d%% · 曜照长夜 %d（冷却 %d 秒）" % [
				Ultimates.ember_ammo_cap(power), Ultimates.ember_hit_damage(power),
				Ultimates.ember_molt_damage(power), Ultimates.ember_burn_dps(power),
				roundi(Ultimates.ember_body_vuln(power) * 100), roundi(Ultimates.ember_armor_vuln(power) * 100),
				Ultimates.ember_flare_damage(power), Ultimates.ember_cooldown(power)]
		"ultimate-mortar":
			return "主炮 %d · 碎弹 %d · 焦土 %d/半秒\n九霄鸣雷 %d 枚重炮（%d）· 镇世弹 %d · 冷却 %d 秒" % [
				Ultimates.mortar_shell_damage(power), Ultimates.mortar_frag_damage(power),
				Ultimates.mortar_zone_tick_damage(power), Ultimates.mortar_heavy_count(power),
				Ultimates.mortar_heavy_damage(power), Ultimates.mortar_mega_damage(power),
				Ultimates.mortar_cooldown(power)]
		_:
			return "单发 %d · 每4击追魂 %d 发 · 重弹 %d · 掌万签冷却 %d 秒" % [
				Ultimates.base_damage(power), Ultimates.homing_count(power), Ultimates.heavy_damage(power), Ultimates.cooldown(power)]


func _paint_wish() -> void:
	var width := _meter.size.x
	var font := Ui.medium_font()
	var caption := "愿力 %d · 实战 %d + 守夜 %d" % [plant.wish_total(), plant.wish_a1, plant.wish_a2]
	var font_px := Ui.fit_font(font, caption, width - 14, 26)
	_meter.draw_string(font, Vector2(7, font_px + 1), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Ui.GOLD_BRIGHT)
	Ui.draw_gauge(_meter, Rect2(7, font_px + 8, width - 14, 7),
		clampf(plant.wish_total() / float(Ultimates.MIN_PLANT_WISH), 0.0, 1.0), Ui.JADE)


func _paint_seal() -> void:
	var area := Rect2(Vector2.ZERO, _meter.size)
	var full: bool = plant.ultimate_power >= 100
	var accent := Color(Ultimates.DEFINITIONS[plant.ultimate_origin].accent)
	Ui.draw_plate(_meter, area, Color("#1a1515"), accent.lightened(.32) if full else accent.darkened(.12), 11, 2)
	Ui.draw_plate(_meter, area.grow(-5), Color("#241417"), Color("#b14d42"), 7, 1)
	var front := area.grow(-10)
	if not Art.reduced_motion:
		var range_px := front.size.x - 39.0
		var offset := fposmod(_clock * 86.0, range_px)
		var x := front.position.x + offset
		var alpha := clampf(minf(offset, range_px - offset) / 18.0, 0.0, 1.0)
		var glow := Color(1.0, 0.76, 0.37, alpha * (0.18 if full else 0.11))
		var light := PackedVector2Array([Vector2(x + 25, front.position.y),
			Vector2(x + 39, front.position.y), Vector2(x + 14, front.end.y), Vector2(x, front.end.y)])
		_meter.draw_colored_polygon(light, glow)
	for i in 10:
		var alpha := 0.5 if Art.reduced_motion else 0.31 + 0.25 * sin(_clock * 2.8 + i * 1.9)
		var point := Vector2(12.0 + i * (area.size.x - 24.0) / 9.0, 10.0 if i % 2 == 0 else area.size.y - 10.0)
		Art.diamond(_meter, point, 2.5 if full else 1.8, Color(1.0, 0.73, 0.36, alpha), true)
	var font := Ui.display_font()
	var font_px := Ui.font_size(42 if mobile else 29)
	var baseline := (area.size.y + font.get_ascent(font_px) - font.get_descent(font_px)) * 0.5
	_meter.draw_string(font, Vector2(0, baseline + 2), "愿能  %d" % plant.ultimate_power,
		HORIZONTAL_ALIGNMENT_CENTER, area.size.x, font_px, Color("#6d3024"))
	_meter.draw_string(font, Vector2(0, baseline), "愿能  %d" % plant.ultimate_power,
		HORIZONTAL_ALIGNMENT_CENTER, area.size.x, font_px, Ui.GOLD_BRIGHT)
