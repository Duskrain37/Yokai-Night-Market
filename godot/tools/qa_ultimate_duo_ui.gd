extends "res://tools/qa_ultimate_endless_ui.gd"


func _suite() -> String:
	return "ultimate-duo"


func _check_assets() -> void:
	var manifest := "actor_motion_mobile.json" if g.mobile else "actor_motion.json"
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + manifest))
	for form in ["ultimate-cat", "ultimate-lantern"]:
		_check(Ui.sprite(form) is Texture2D, form + " portrait loads")
		var entry: Dictionary = catalog.get(form, {})
		_check(not entry.is_empty(), form + " has motion atlas")
		if entry.is_empty():
			continue
		var skill_info := preload("res://data/active_skills.gd").definition(form)
		_check(load(String(skill_info.icon)) is Texture2D, form + " SVG loads")
		for clip in ["idle", "action", "skill"]:
			var texture: Texture2D = load("res://" + String(entry.get("clip_files", {}).get(clip, entry.file)))
			var atlas := texture.get_image()
			var frames := {}
			for frame in entry.clips[clip]:
				var bounds: Array = frame.rect
				var rectangle := Rect2i(int(bounds[0]), int(bounds[1]), int(bounds[2]), int(bounds[3]))
				frames[hash(atlas.get_region(rectangle).get_data())] = true
			_check(frames.size() == 32, form + " " + clip + " 32 distinct frames")


func _walk_game() -> void:
	var cards := ["cat", "lantern", "shooter", "wall", "lily", "torch"]
	g.loadout = cards
	g._start_battle_now(Content.level_id_for(1, 0), cards, "normal", false)
	await _settle()
	var sim: Sim = g.sim
	var fox := _candidate("cat", 2)
	sim.sun = 2600
	await _evolve_through_ui(fox, "焚夜九尾", "fox")
	if not fox.is_ultimate:
		return
	var kinds := ["mountain", "dreambell", "ghost", "artisan", "straw", "matchmaker", "paper", "straw"]
	for i in kinds.size():
		var enemy: Sim.Zombie = sim.spawn_zombie(kinds[i], i % sim.rows,
			{"x": Geo.BOARD_X + Geo.CELL_W * (5.4 + float(i % 3))})
		enemy.hp = 11000
		enemy.max_hp = enemy.hp
	for i in 150:
		sim.tick(1.0 / 60.0)
	_check(fox.fox_spirits.size() == 9, "high-power fox has nine persistent spirits")
	var linked: Array = sim.zombies.filter(func(enemy): return enemy.fox_linked)
	_check(linked.size() >= 2, "spirits formed a live damage network")
	if not linked.is_empty():
		sim.damage_zombie(linked.front(), 110.0, false, false, "shooter")
	await _shot("fox-spirits-and-links")
	await _open_plant(fox)
	await _shot("fox-power-seal")
	await _click_button(g.hud, "九尾魅阵")
	_check(fox.fox_array_end_at > sim.time, "touch/desktop fox skill button activates")
	await _shot("fox-charm-array")
	g.hud.close_fan()
	await _book("cat", "焚夜九尾", "fox-almanac")

	var lantern := _candidate("lantern", 1)
	sim.sun = 2200
	await _evolve_through_ui(lantern, "不夜灯尊", "lantern")
	if not lantern.is_ultimate:
		return
	for tier in [1, 2, 3]:
		sim.sun = [0, 1400, 2300, 5100][tier]
		sim.update_lantern_realm(0.0)
		_check(sim.lantern_realm_tier == tier, "initial street lantern reaches realm %d" % tier)
		await _shot("realm-%d-edge" % tier)
	sim.sun = 4800
	for i in 6:
		sim.time += 1.0
		sim.update_lantern_realm(1.0)
	_check(sim.lantern_realm_tier == 3 and sim.lantern_below_3_t >= 5.0, "third realm keeps grace and warns")
	await _shot("realm-grace-warning")
	sim.sun = 5500
	sim.update_lantern_realm(0.0)
	await _open_plant(lantern)
	await _shot("lantern-power-seal")
	await _click_button(g.hud, "点亮天明")
	_check(sim.is_dawn_active() and int(g.hud._card_state(2).price) == ceili(float(Content.PLANTS.shooter.cost) * .8),
		"touch/desktop dawn skill updates HUD card price")
	await _shot("lantern-dawn")
	g.hud.close_fan()
	await _book("lantern", "不夜灯尊", "lantern-almanac")

	for week in range(1, 9):
		g._start_battle_now(Content.level_id_for(week, 1), cards, "normal", false)
		await _settle()
		sim = g.sim
		lantern = _candidate("lantern", 0)
		sim.sun = 2400
		var outcome := sim.evolve_ultimate(lantern)
		_check(bool(outcome.ok), "map %d supports lantern evolution" % week)
		if not bool(outcome.ok):
			continue
		sim.time = 77.0
		if week == 8:
			sim.chapter.market_pair = 1
			sim.chapter.event_start = sim.time - 9.0
		if week == 4:
			sim.shore.state.wet = false
		for tier in [1, 2, 3]:
			sim.sun = [0, 1000, 2200, 5300][tier]
			sim.update_lantern_realm(0.0)
			_check(sim.lantern_realm_tier == tier, "map %d lighting tier %d" % [week, tier])
			sim.time += .42
			await _shot("map-%d-realm-%d" % [week, tier])


func _candidate(origin: String, preferred_row: int) -> Sim.Plant:
	var sim: Sim = g.sim
	var eligible: Array[Vector2i] = []
	for row_offset in sim.rows:
		var row: int = (preferred_row + row_offset) % sim.rows
		for col in [3, 2, 4, 1, 5, 0, 6, 7, 8]:
			if sim.can_place_at(origin, col, row).ok:
				eligible.append(Vector2i(col, row))
	var anchor: Sim.Plant
	for i in range(mini(eligible.size(), 3)):
		var slot := eligible[i]
		var plant := sim.place_free(origin, slot.x, slot.y)
		plant.upgrades[i + 1] = 3
		plant.wish_a1 = 250
		plant.wish_a2 = 30
		plant.paid_incense = 3100
		if i == 0:
			anchor = plant
	return anchor


func _evolve_through_ui(plant: Sim.Plant, name: String, stem: String) -> void:
	_check(plant != null, name + " origin is available on the map")
	if plant == null:
		return
	await _open_plant(plant)
	await _click_button(g.hud, "终极进化")
	_check(is_instance_valid(g.hud._confirmation) and _has_label(g.hud._confirmation, name),
		name + " correctly named confirmation")
	await _shot(stem + "-confirmation")
	await _click_button(g.hud, "确认进化")
	_check(plant.is_ultimate and plant.def.name == name and plant.ultimate_power == 100, name + " evolves via UI")
	await _shot(stem + "-arrival")
	g.sim.banner.clear()
	g.hud.refresh()


func _book(origin: String, name: String, filename: String) -> void:
	g.open_almanac("plant", Content.PLANT_ORDER.find(origin))
	await _settle()
	_check(_has_label(g.screen_node, "终极进化 · " + name), name + " almanac module")
	if not g.mobile:
		var search: Label
		for label in g.screen_node.find_children("*", "Label", true, false):
			if label.text == "终极进化 · " + name:
				search = label
				break
		if search != null:
			var parent := search.get_parent()
			while parent != null and not parent is ScrollContainer:
				parent = parent.get_parent()
			if parent is ScrollContainer:
				parent.ensure_control_visible(search)
				parent.scroll_vertical += roundi(parent.size.y * .43)
			_check(search.get_theme_color("font_color") == Ui.GOLD_BRIGHT, name + " almanac has light ink on dark card")
	await _shot(filename)
	g.close_overlay()
	await _settle()
