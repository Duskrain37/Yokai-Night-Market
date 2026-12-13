extends "res://tools/qa_ultimate_endless_ui.gd"


func _suite() -> String:
	return "v081-pc"


func _check_assets() -> void:
	pass


func _walk_game() -> void:
	g.show_training_menu()
	await _settle()
	_check(_has_label(g.screen_node, "第 4 课 · 愿力与终极进化"), "training menu lists lesson four")
	await _shot("training-four-lessons")
	g.start_tutorial(4)
	await _settle()
	var sim := g.sim
	_check(sim != null and sim.tutorial_lesson == 4, "fourth lesson starts normally")
	if sim == null or sim.tutorial_lesson != 4:
		return
	for tick in 164:
		sim.tick(1.0 / 60.0)
	g.hud.refresh()
	await _shot("lesson-four-wish")
	var orb: Dictionary = sim.tutorial.orb
	_check(not orb.is_empty(), "the lantern produced the lesson orb")
	if orb.is_empty():
		return
	_click(Vector2(orb.x, orb.y))
	await _settle()
	_check(sim.tutorial_step() == "evolve", "clicking the incense teaches the next step")
	var lantern := sim.main_plant_at(2, 2)
	await _open_plant(lantern)
	await _click_button(g.hud, "终极进化")
	await _shot("lesson-four-confirm")
	await _click_button(g.hud, "返回")
	_check(not lantern.is_ultimate, "cancelling keeps the three lanterns")
	await _click_button(g.hud, "终极进化")
	await _click_button(g.hud, "确认进化")
	_check(lantern.is_ultimate and sim.tutorial_step() == "skill", "actual sacrifice gives the player Lantern Venerable")
	await _open_plant(lantern)
	await _click_button(g.hud, "点亮天明")
	_check(sim.is_dawn_active(), "ordinary skill control lights the battlefield")
	await _shot("lesson-four-dawn")
	for tick in 250:
		sim.tick(1.0 / 60.0)
	_check(sim.tutorial_step() == "done", "skill demonstration completes the lesson")
	await _check_resume()
	await _check_scroll()
	await _check_description_styles()


func _check_resume() -> void:
	for id: int in [Content.level_id_for(4, 3), Content.SPECIAL_ID]:
		g._start_battle_now(id, ["shooter", "wall", "lantern", "lily"], "normal", false)
		var sim := g.sim
		sim.time = 331.75
		sim.sun = 736
		sim.wave_index = 11
		var plant := _plant_on_open_land(sim, "shooter")
		var producer := _plant_on_open_land(sim, "lantern")
		_check(plant != null and producer != null, "resume fixture plants are valid on this map's actual terrain")
		if plant == null or producer == null:
			continue
		var launch_cell := Vector2i(plant.col, plant.row)
		var production_cell := Vector2i(producer.col, producer.row)
		plant.hp -= 123.0
		var guest := sim.spawn_zombie("shieldguard", 0, {"x": 1180.0})
		guest.armor -= 31.0
		producer.timer = 1.73
		var expected := [sim.time, sim.sun, sim.wave_index, plant.hp, guest.hp, guest.armor, guest.pos.x, producer.timer, sim.rng.state]
		g.show_pause()
		await _click_button(g.screen_node, "保存并返回封面")
		_check(g.screen == "menu" and g.has_save(), "paused round writes the latest saved snapshot")
		await _click_button(g.screen_node, "守夜存档 · 1")
		_check(_has_label(g.screen_node, "第 4 大波 · 第 2 拨"), "saved slot identifies current wave and batch")
		if id == Content.SPECIAL_ID:
			_check(_has_label(g.screen_node, "特殊关 · 鬼市深处"), "gauntlet slot has a distinct location")
		else:
			_check(_has_label(g.screen_node, "第四周 · 第 4 夜 · 孤灯屿"), "campaign slot shows the correct map, week and night")
		await _shot("slot-progress-%d" % id)
		await _click_button(g.screen_node, "续守此卷")
		var loaded := g.sim
		_check(g.screen == "battle" and loaded != sim and loaded.level_id == id, "slot resumes the original battle")
		if not is_instance_valid(loaded) or loaded == sim:
			continue
		var restored_plant := loaded.main_plant_at(launch_cell.x, launch_cell.y)
		var restored_guest := loaded.zombies.front() as Sim.Zombie
		var restored_lantern := loaded.main_plant_at(production_cell.x, production_cell.y)
		_check(restored_plant != null and restored_guest != null and restored_lantern != null, "all test units survive the resume")
		if restored_plant != null and restored_guest != null and restored_lantern != null:
			_check(expected == [loaded.time, loaded.sun, loaded.wave_index, restored_plant.hp,
				restored_guest.hp, restored_guest.armor, restored_guest.pos.x, restored_lantern.timer, loaded.rng.state], "time, RNG, HP, armor, cards and enemy position agree with exact saved battle")


func _plant_on_open_land(sim: Sim, type: String) -> Sim.Plant:
	for row in sim.rows:
		for col in Geo.COLS:
			if bool(sim.can_place_at(type, col, row).ok):
				return sim.place_free(type, col, row)
	return null


func _check_scroll() -> void:
	g.show_levels()
	await _settle()
	var week: ScrollContainer = g.screen_node._week_scroll
	var bar := week.get_h_scroll_bar()
	bar.value = 0.0
	_check(bar.size.y >= 16.0, "week scrollbar is sixteen design pixels high")
	var position := week.get_global_rect().get_center()
	for index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
		var before := bar.value
		var event := InputEventMouseButton.new()
		event.button_index = index
		event.pressed = true
		event.factor = 1.0
		event.position = root.get_stretch_transform() * position
		Input.parse_input_event(event)
		await _settle()
		_check(absf(bar.value - before - 94.0) < 2.0, "week strip scrolls half a step with mouse wheel")


func _check_description_styles() -> void:
	g.open_almanac("plant", Content.PLANT_ORDER.find("shooter"))
	await _settle()
	var book = g.screen_node
	_check(_find_button(book, "描述风格 · 自然语言") != null and not bool(g.settings.almanac_formula_mode), "natural-language description style is the default")
	var natural := _has_label(book, "25-55") and _has_label(book, "1 点")
	_check(natural, "natural text explains how often the single-shot damage rises")
	await _click_button(book, "描述风格 · 自然语言")
	_check(bool(g.settings.almanac_formula_mode) and _find_button(book, "描述风格 · 公式") != null, "catalogue button switches to formula mode")
	var labels: Array[Node] = book.find_children("*", "RichTextLabel", true, false)
	_check(labels.any(func(label): return "愿能" in label.get_parsed_text() and "40" in label.get_parsed_text()), "ultimate catalogue includes a power-dependent formula")
	var scroll: ScrollContainer = book._scroll
	if not labels.is_empty():
		scroll.ensure_control_visible(labels.front())
	await _shot("almanac-ultimate-formula")
	await _click_button(book, "门道考")
	await _click_button(book, "伤害和速度怎么算")
	_check(not book.find_children("*", "RichTextLabel", true, false).is_empty(), "mechanics book follows the formula setting")
	await _shot("almanac-combat-formula")
	var saved: Dictionary = g._read_json(g.SETTINGS_PATH)
	_check(bool(saved.get("almanac_formula_mode", false)), "description style persists in local settings")
	await _click_button(book, "描述风格 · 公式")
	_check(book.find_children("*", "RichTextLabel", true, false).is_empty(), "switching back restores plain combat descriptions")
	await _shot("almanac-combat-natural")
