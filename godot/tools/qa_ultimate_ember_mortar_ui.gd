extends "res://tools/qa_ultimate_endless_ui.gd"

const Paint := preload("res://scripts/battle_projectile_view.gd")


func _suite() -> String:
	return "ultimate-ember-mortar"


func _check_assets() -> void:
	var manifest := "actor_motion_mobile.json" if g.mobile else "actor_motion.json"
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + manifest))
	var expected := {
		"ultimate-ember": ["idle", "action", "skill", "reload"],
		"ultimate-mortar": ["idle", "action", "skill"],
	}
	for form in expected:
		_check(Ui.sprite(form) is Texture2D, form + " portrait loads")
		var entry: Dictionary = catalog.get(form, {})
		_check(not entry.is_empty(), form + " has motion atlas")
		if entry.is_empty():
			continue
		var skill_info := preload("res://data/active_skills.gd").definition(form)
		_check(not String(skill_info.get("icon", "")).is_empty(), form + " has SVG icon path")
		_check(load(String(skill_info.icon)) is Texture2D, form + " SVG loads")
		for clip in expected[form]:
			var clip_frames: Array = entry.clips.get(clip, [])
			_check(clip_frames.size() == 32, form + " " + clip + " has 32 frames")
			if clip_frames.is_empty():
				continue
			var texture: Texture2D = load("res://" + String(entry.get("clip_files", {}).get(clip, entry.file)))
			_check(texture is Texture2D, form + " " + clip + " atlas loads")
			var atlas := texture.get_image()
			var frames := {}
			for frame in clip_frames:
				var bounds: Array = frame.rect
				var rectangle := Rect2i(int(bounds[0]), int(bounds[1]), int(bounds[2]), int(bounds[3]))
				frames[hash(atlas.get_region(rectangle).get_data())] = true
			_check(frames.size() == 32, form + " " + clip + " 32 distinct frames")
	_check(Paint.WIDTHS.size() == 37, "projectile WIDTHS padded to index 36")
	for model_id in ["ember-ult", "mortar-ult", "mortar-ult-heavy", "mortar-ult-mega", "mortar-ult-frag"]:
		_check(int(Paint.LOOK.get(model_id, -1)) >= 32, model_id + " mapped at index >= 32")
	var proj_tex := load("res://assets/sprites/animation/battle-projectiles.webp") as Texture2D
	_check(proj_tex is Texture2D and proj_tex.get_height() >= 400, "battle-projectiles atlas expanded to 5 rows")
	var news: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/news_v081.json"))
	_check(news is Dictionary and news.has("sections") and news.sections.size() >= 2, "news_v081.json valid")


func _walk_game() -> void:
	for _wait in 1800:
		if not g._loading_busy and is_instance_valid(g.screen_node):
			break
		await process_frame
	await _settle()
	var cards := ["ember-cicada", "sky-mortar", "lantern", "wall", "lily", "torch"]
	g.loadout = cards
	g._start_battle_now(Content.level_id_for(1, 0), cards, "normal", false)
	await _settle()
	var sim: Sim = g.sim

	var ember := _candidate("ember-cicada", 1)
	sim.sun = 2800
	await _evolve_through_ui(ember, "曜夜金蝉", "ember")
	if not ember.is_ultimate:
		return

	var mortar := _candidate("sky-mortar", 3)
	sim.sun = 2800
	await _evolve_through_ui(mortar, "鸣霄神炮", "mortar")
	if not mortar.is_ultimate:
		return

	var kinds := ["mountain", "straw", "stonehat", "artisan", "dreambell", "paper", "formless", "bucket"]
	for i in kinds.size():
		var enemy: Sim.Zombie = sim.spawn_zombie(kinds[i], i % sim.rows,
			{"x": Geo.BOARD_X + Geo.CELL_W * (5.2 + float(i % 4) * 0.75)})
		enemy.hp = 14000
		enemy.max_hp = enemy.hp
	var bride := sim.spawn_zombie("bride", 2, {"x": Geo.BOARD_X + Geo.CELL_W * 5.8, "sedan_split": true})
	bride.hp = 14000; bride.max_hp = 14000
	mortar.timer = 4.0
	for i in 130:
		sim.tick(1.0 / 60.0)
	_check(sim.grounds.any(func(gr): return String(gr.get("kind", "")) == "mortar_scorch"), "mortar creates visible scorch craters")
	_check(sim.zombies.any(func(z): return z.revealed_tier >= 4), "ember marks targets with tier-4曜魂印")
	await _shot("ember-mortar-battle")

	await _open_plant(ember)
	await _shot("ember-power-seal")
	await _click_button(g.hud, "曜照长夜")
	_check(ember.ember_flare_at >= 0.0 or ember.ember_overdrive_until > sim.time, "ember active skill activates via UI")
	for i in 75:
		sim.tick(1.0 / 60.0)
	await _shot("ember-daybreak-overdrive")

	# Drain ammo cleanly post-overdrive to capture合翅金蜕 protective shell
	g.hud.close_fan()
	await _settle()
	ember.ember_overdrive_until = -10.0
	ember.ember_ammo = 1
	ember.timer = 1.0
	sim.tick(1.0 / 60.0)
	_check(ember.ember_ready_at >= 0.0, "ember enters folded-wing shell on ammo depletion")
	await _open_plant(ember)
	await _shot("ember-molt-shell")
	g.hud.close_fan()

	await _open_plant(mortar)
	await _shot("mortar-power-seal")
	await _click_button(g.hud, "九霄鸣雷")
	_check(mortar.mortar_salvo_left > 0 or mortar.mortar_mega_at >= 0.0, "mortar active skill activates via UI")
	mortar.mortar_salvo_heavy = mortar.mortar_salvo_heavy
	for i in 130:
		sim.tick(1.0 / 60.0)
	await _shot("mortar-thunder-salvo")
	for i in 80:
		sim.tick(1.0 / 60.0)
	await _shot("mortar-mega-scorch")
	g.hud.close_fan()

	await _book("ember-cicada", "曜夜金蝉", "ember-almanac")
	await _book("sky-mortar", "鸣霄神炮", "mortar-almanac")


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


func _evolve_through_ui(plant: Sim.Plant, title: String, stem: String) -> void:
	_check(plant != null, title + " origin is available on the map")
	if plant == null:
		return
	await _open_plant(plant)
	await _click_button(g.hud, "终极进化")
	_check(is_instance_valid(g.hud._confirmation) and _has_label(g.hud._confirmation, title),
		title + " correctly named confirmation")
	await _shot(stem + "-confirmation")
	await _click_button(g.hud, "确认进化")
	_check(plant.is_ultimate and plant.def.name == title and plant.ultimate_power == 100, title + " evolves via UI")
	await _shot(stem + "-arrival")
	g.sim.banner.clear()
	g.hud.refresh()


func _book(origin: String, title: String, filename: String) -> void:
	g.open_almanac("plant", Content.PLANT_ORDER.find(origin))
	await _settle()
	_check(_has_label(g.screen_node, "终极进化 · " + title), title + " almanac module")
	if not g.mobile:
		var search: Label
		for label in g.screen_node.find_children("*", "Label", true, false):
			if label.text == "终极进化 · " + title:
				search = label
				break
		if search != null:
			var parent := search.get_parent()
			while parent != null and not parent is ScrollContainer:
				parent = parent.get_parent()
			if parent is ScrollContainer:
				parent.ensure_control_visible(search)
				parent.scroll_vertical += roundi(parent.size.y * .43)
			_check(search.get_theme_color("font_color") == Ui.GOLD_BRIGHT, title + " almanac has light ink on dark card")
	await _shot(filename)
	if not g.mobile:
		var formula_btn := _find_button(g.screen_node, "描述风格 · 自然语言")
		_check(formula_btn != null, title + " almanac formula toggle present")
		if formula_btn != null:
			await _click_button(g.screen_node, "描述风格 · 自然语言")
			await _shot(filename + "-formula")
			var back_btn := _find_button(g.screen_node, "描述风格 · 公式")
			if back_btn != null:
				await _click_button(g.screen_node, "描述风格 · 公式")
	g.close_overlay()
	await _settle()
