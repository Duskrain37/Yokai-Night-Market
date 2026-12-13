extends SceneTree

const Game = preload("res://scripts/game.gd")
const Records = preload("res://scripts/endless_records.gd")
const Regions = preload("res://scripts/plant_regions.gd")

class IsolatedGame extends Game:
	var test_output := ""
	func _data_path(path: String) -> String:
		return test_output.path_join(path.get_file())

var g: IsolatedGame
var dimensions := Vector2i(1600, 900)
var output_directory := ""
var failures := 0
var checks := 0
var captures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", description)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			dimensions = Vector2i(int(arg), int(arg) * 9 / 16)
	var mobile := "--mobile" in OS.get_cmdline_user_args()
	output_directory = ProjectSettings.globalize_path("res://../tmp/%s/screens/%s-%d" % [
		_suite(), "mobile" if mobile else "desktop", dimensions.x])
	DirAccess.make_dir_recursive_absolute(output_directory)
	var profile := output_directory.path_join("profile-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(profile)
	root.mode = Window.MODE_WINDOWED
	root.size = dimensions
	g = IsolatedGame.new()
	g.test_output = profile
	root.add_child(g)
	await _settle()
	g.set_process(false)
	root.mode = Window.MODE_WINDOWED
	root.size = dimensions
	_check_assets()
	await _walk_game()
	print(_suite().to_upper(), " UI ", checks, " checks, ", captures, " captures, FAILURES ", failures)
	g.free()
	quit(1 if failures > 0 else 0)


func _suite() -> String:
	return "ultimate-endless"


func _check_assets() -> void:
	_check(load("res://assets/ui/skills/siming-volley.svg") is Texture2D, "SVG icon loads")
	_check(Ui.sprite("ultimate-shooter") is Texture2D, "standalone portrait loads")
	var manifest := "actor_motion_mobile.json" if g.mobile else "actor_motion.json"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + manifest))
	var entry: Dictionary = data["ultimate-shooter"]
	for clip in ["idle", "action", "skill"]:
		var texture: Texture2D = load("res://" + String(entry.get("clip_files", {}).get(clip, entry.file)))
		var atlas := texture.get_image()
		var hashes := {}
		for frame in entry.clips[clip]:
			var r: Array = frame.rect
			var region := Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
			hashes[hash(atlas.get_region(region).get_data())] = true
		_check(entry.clips[clip].size() == 32 and hashes.size() == 32, clip + " 32 distinct frames")


func _walk_game() -> void:
	var id := Content.level_id_for(1, 0)
	var report := {"waves": 24, "wave": 25, "boss_kills": 6, "kills": 1420, "time": 1245.6,
		"loadout": ["lantern", "shooter", "torch"], "ultimates": [{"type": "ultimate-shooter", "power": 94}],
		"nightmare_points": 0, "cheated": false}
	Records.write(g.records, id, "easy", report)
	Records.write(g.records, Content.SPECIAL_ID, "easy", report)
	g.show_levels()
	g.screen_node.switch_to_level(id)
	await _shot("level-badge")
	g.screen_node.switch_to_level(Content.SPECIAL_ID)
	await _shot("special-badge")
	g.show_menu()
	await _settle()
	await _click_button(g.screen_node, "翻阅守夜手札" if g.mobile else "翻阅")
	await _click_button(g.screen_node, "无尽战绩")
	_check(_has_label(g.screen_node, "全图最高守到第 24 波"), "records tab displays seeded result")
	_check(g.screen_node.find_child("BestFormation", true, false) == null, "legacy records still show the textual lineup")
	await _shot("record-book")

	g.loadout = ["shooter", "lantern", "torch"]
	g._start_battle_now(id, g.loadout, "normal", false)
	var sim: Sim = g.sim
	sim.time = 528.0
	var plant: Sim.Plant = sim.place_free("shooter", 3, 2)
	plant.upgrades = {1: 3}
	plant.wish_a1 = 68
	plant.wish_a2 = 20
	var second: Sim.Plant = sim.place_free("shooter", 3, 1)
	var third: Sim.Plant = sim.place_free("shooter", 3, 3)
	await _settle()
	await _open_plant(plant)
	var upgrade := _find_button(g.hud, "终极进化")
	var wish_reason := upgrade.tooltip_text if g.mobile and upgrade != null else String(g.hud._fan._wish_status.get("reason", ""))
	_check(upgrade != null and upgrade.disabled and "愿力" in wish_reason and "第 2 路" in wish_reason,
		"disabled gate displays individual missing requirements")
	if upgrade != null and not g.mobile:
		_move_mouse(upgrade.get_global_rect().get_center())
		await create_timer(0.9).timeout
	await _shot("wish-locked")
	plant.wish_a1 = 250
	plant.wish_a2 = 30
	second.upgrades = {2: 3}
	third.upgrades = {3: 3}
	second.wish_a1 = 250
	plant.paid_incense = 3000
	second.paid_incense = 3000
	third.paid_incense = 3000
	sim.sun = 16000
	g.hud.refresh()
	await _click_button(g.hud, "终极进化")
	_check(is_instance_valid(g.hud._confirmation), "evolve click opens second confirmation")
	_check(_has_label(g.hud._confirmation, "所有同种草木") and not _has_label(g.hud._confirmation, "造价"),
		"confirmation names the full sacrifice without showing wish composition")
	await _shot("evolve-confirm")
	await _click_button(g.hud, "返回")
	_check(not plant.is_ultimate and sim.sun == 16000, "cancel preserves plants and incense")
	await _click_button(g.hud, "终极进化")
	await _click_button(g.hud, "确认进化")
	_check(plant.is_ultimate and plant.ultimate_power == 100 and sim.sun == 14000, "confirmation evolves in place")
	_check(sim.banner.get("style", "") == "ultimate", "evolution ceremony banner")
	sim.update_particles(0.26)
	await _shot("siming-arrives")
	sim.banner.clear()
	g.hud.refresh()
	await _open_plant(plant)
	_check(g.hud._fan != null and g.hud._fan.entries.is_empty(), "ultimate has no ordinary routes")
	if not g.mobile:
		_check(_find_button(g.hud, "掌万签") != null and not _has_label(g.hud._fan, "单发"), "PC ultimate panel keeps the skill icon without computed damage")
	await _shot("power-seal")
	sim.spawn_zombie("ghost", 2, {"x": plant.pos.x + 270.0})
	await _click_button(g.hud, "掌万签")
	_check(plant.skill_shots_left == 109 and sim.shots.size() == 5, "skill control activates palm volley")
	await _shot("volley-activation")
	g.hud.close_fan()
	g.open_almanac("plant", Content.PLANT_ORDER.find("shooter"))
	await _settle()
	_check(_has_label(g.screen_node, "终极进化 · 万应司命"), "shooter almanac includes ultimate module")
	g.close_overlay()

	g.finish_run(true)
	_check(g.can_start_endless() and id in g.progress.cleared and g.save_data.has("settled"), "mainline paid out before endless")
	await _settle_transition()
	await _shot("mainline-settlement")
	var previous := sim
	await _click_button(g.screen_node, "再守无尽")
	_check(g.sim == previous and sim.endless_active and plant.is_ultimate and sim.sun == 14000,
		"endless reuses live battlefield")
	_check(sim.endless_rest_until == sim.time + 10.0 and sim.endless_record_best == 24, "rest and recorded best appear")
	await _click_button(g.hud, "唤波")
	_check(sim.endless_wave == 1, "summon skips initial rest")
	await _shot("endless-hud")
	g.save_run()
	g.show_menu()
	g.continue_run()
	await _settle()
	sim = g.sim
	_check(sim.endless_active and sim.endless_wave == 1 and sim.main_plant_at(3, 2).ultimate_power == 100,
		"active slot reloads wave and wish power")
	sim.endless_wave = 26
	sim._complete_endless_wave()
	_check(sim.endless_record_broken and sim.endless_record_notice_until > sim.time, "record-breaking hint fires once")
	sim.endless_boss_kills = 6
	sim.kills = 1680
	sim.time += 1500.0
	g.show_pause()
	await _click_button(g.screen_node, "收摊结账")
	_check(is_instance_valid(g.screen_node._confirmation), "cash out asks for confirmation")
	await _click_button(g.screen_node, "确认收摊")
	var entry := Records.entry(g.records, id, "easy")
	_check(g.screen == "result" and g.result.has("endless") and not g.has_save() and int(entry.get("best_waves", 0)) == 26,
		"cash out writes best result and clears active slot")
	_check(_has_label(g.screen_node, "新纪录"), "new record is shown on endless settlement")
	await _settle_transition()
	await _shot("endless-settlement")
	if not g.mobile:
		var positions: Array = entry.best_formation.plants
		_check(positions.any(func(row): return row[0] == 3 and row[1] == 2 and row[2] == "ultimate-shooter"),
			"cash out records the real cell of the surviving ultimate plant")
		g.show_menu()
		await _settle()
		await _click_button(g.screen_node, "翻阅")
		await _click_button(g.screen_node, "无尽战绩")
		var preview := g.screen_node.find_child("BestFormation", true, false)
		_check(preview != null and preview._get_tooltip(Vector2(128, 74)) == "万应司命",
			"record shows the saved position and hover name")
		await _shot("record-formation")
		await _training_wish()


func _training_wish() -> void:
	g._start_battle_now(Content.level_id_for(1), ["shooter", "wall"], "training", false)
	await _settle()
	var eligible := g.sim.place_free("shooter", 1, 1)
	var other := g.sim.place_free("wall", 2, 1)
	eligible.upgrades[1] = 3
	other.upgrades[1] = 3
	await _click_button(g.hud, "作弊")
	await _click_button(g.hud, "所有草木愿力+100")
	_check(eligible.wish_total() == 100 and other.wish_total() == 0, "training menu grants each eligible plant 100 wish")
	await _shot("training-wish-action")


func _open_plant(plant: Sim.Plant) -> void:
	var at := Regions.foot(plant, g.sim.rows) - Vector2(0, 24)
	if g.mobile:
		at = g._mobile_world_transform() * at
	_click(at)
	await _settle()
	_check(g.hud.focus_plant == plant, "click opens the selected plant")


func _has_label(node: Node, text: String) -> bool:
	if node is Label and text in node.text:
		return true
	for child in node.get_children():
		if _has_label(child, text):
			return true
	return false


func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.is_visible_in_tree() and (node.text == text or node.get_meta("skill_name", "") == text):
		return node
	for child in node.get_children():
		var button := _find_button(child, text)
		if button != null:
			return button
	return null


func _click_button(node: Node, text: String) -> void:
	await _settle()
	var button := _find_button(node, text)
	_check(button != null, "visible button " + text)
	if button == null:
		return
	var center := button.get_global_rect().get_center()
	# Scrollable mobile pages place some actions below the visible area.
	var ancestor := button.get_parent()
	while ancestor != null and not ancestor is ScrollContainer:
		ancestor = ancestor.get_parent()
	if ancestor is ScrollContainer and not ancestor.get_global_rect().has_point(center):
		ancestor.ensure_control_visible(button)
		await _settle()
		center = button.get_global_rect().get_center()
	_click(center)
	await _settle()


func _move_mouse(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_stretch_transform() * at
	event.global_position = event.position
	Input.parse_input_event(event)


func _click(at: Vector2) -> void:
	_move_mouse(at)
	var event := InputEventMouseButton.new()
	event.position = root.get_stretch_transform() * at
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	Input.parse_input_event(release)


func _settle() -> void:
	for i in 6:
		await process_frame


func _settle_transition() -> void:
	if DisplayServer.get_name() != "headless":
		await create_timer(0.42).timeout


func _shot(name: String) -> void:
	await _settle()
	if DisplayServer.get_name() == "headless":
		return
	for item in [g.hud, g.board, g.units]:
		if is_instance_valid(item):
			item.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == dimensions, name + " native resolution")
	_check(image.save_png(output_directory.path_join(name + ".png")) == OK, name + " snapshot written")
	captures += 1
