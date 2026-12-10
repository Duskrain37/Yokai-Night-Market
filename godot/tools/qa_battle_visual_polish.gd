extends SceneTree

const Game = preload("res://scripts/game.gd")
const Feedback = preload("res://scripts/combat_feedback_view.gd")
const Ledger = preload("res://scripts/combat_numbers.gd")
const Art = preload("res://scripts/battle_projectile_view.gd")
const Fox = preload("res://scripts/ultimate_duo_visuals.gd")

class IsolatedGame extends Game:
	var qa_dir := ""
	func _data_path(path: String) -> String:
		return qa_dir.path_join(path.get_file())

var _game: IsolatedGame
var _output := ""
var _checks := 0
var _failures := 0
var _captures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			_output = arg.trim_prefix("--output=")
	_check_layout()
	_check_models()
	_check_real_wall_shot()
	_check_siming_edges()
	if DisplayServer.get_name() != "headless":
		await _check_native()
	print("BATTLE VISUAL TOTAL ", _checks, " CAPTURES ", _captures, " FAILURES ", _failures)
	quit(int(_failures > 0))


func _check_layout() -> void:
	var ledger := Ledger.new()
	var location := Vector2(1255, 282)
	for i in range(4):
		ledger.record("same-guest", location, 108)
		ledger.update(.045)
	_check(ledger.entries.size() == 1 and ledger.entries.front().amount == 432, "rapid hits on one guest keep their exact total")
	ledger.record("second-guest", location, 108)
	_check(ledger.entries.size() == 2, "different guests keep separate hit numbers")
	for i in range(4):
		ledger.defeated(location + Vector2(i * 8, 0))
	ledger.update(.005)
	_check(ledger.finishes.size() == 1 and ledger.finishes.front().count == 4,
		"four nearby defeats trigger one combo")
	_check(ledger.finishes.front().at.distance_to(location) <= 24, "combo anchor belongs to the defeated group")
	for viewport in [Vector2(1280, 720), Vector2(1600, 900), Vector2(1920, 1080), Vector2(2560, 1600)]:
		var safe := Feedback.play_area(viewport)
		var layout := Feedback.NumberLayout.new(safe)
		var requested := Vector2(safe.end.x - 21, safe.position.y - 23)
		var accepted := 0
		for i in range(12):
			var width := 41.0
			var height := 44.0
			var position := layout.reserve(requested, width, height, 8, Vector2(52, 40))
			if position == Vector2.INF:
				continue
			accepted += 1
			var rectangle := Rect2(position - Vector2(width, height), Vector2(width * 2.0, height + 8))
			_check(safe.encloses(rectangle), "stacked feedback avoids the HUD on %s" % [viewport])
			_check(absf(position.x - requested.x) <= 76.0, "damage stays near the original target")
		_check(accepted in range(1, 8), "crowding never creates a stack that crosses the screen")


func _check_models() -> void:
	var atlas := Art.SHEET.get_image()
	var variants := {}
	for idx in range(32):
		var frame := atlas.get_region(Rect2i(Art.region(idx)))
		_check(frame.get_used_rect().size.x > 60, "painted atlas cell %d is present" % idx)
		variants[hash(frame.get_data())] = true
	_check(variants.size() == 32, "32 independently painted atlas cells")
	var used := {}
	for source in Art.SOURCE:
		used[Art.model_index(source, "", "pea")] = true
	_check(used.size() == Art.SOURCE.size(), "every projectile plant has a distinct default model")
	_check(load(Fox.TAIL_PATH) is Texture2D, "distinct tail painting loads")
	for count in range(5, 10):
		var prior := Fox.fan_angle(0, count, 8.0, 1.0)
		for i in range(1, count):
			var angle := Fox.fan_angle(i, count, 8.0, 1.0)
			_check(angle - prior > .19, "%d-tail layout keeps visible angular separation" % count)
			prior = angle


func _check_real_wall_shot() -> void:
	var sim := Sim.new()
	sim.setup(Content.get_level(1), ["shooter", "wall"], "normal", 472)
	var wall := sim.place_free("wall", 2, 2)
	wall.upgrades[3] = 3
	sim.spawn_zombie("ghost", 2, {"x": Geo.SPAWN_X - 22})
	sim._update_wall(wall, 6.0)
	_check(sim.shots.size() == 1 and String(sim.shots.front().src) == "wall", "the normal third-route attack creates a millstone shot")
	if not sim.shots.is_empty():
		var shot: Sim.Shot = sim.shots.front()
		_check(Art.model_index(shot.src, shot.look, shot.kind) == 1, "millstone never uses the fortune-slip model")


func _check_siming_edges() -> void:
	var sim := Sim.new()
	sim.setup(Content.get_level(1), ["shooter"], "normal", 472)
	sim.training = true
	sim.time = 10.0
	var master := _make_master(sim, 2, 2)
	sim.spawn_zombie("ghost", 2, {"x": Geo.SPAWN_X - 60})
	master.timer = 2.0
	sim._update_ultimate_shooter(master, 0.0)
	master.burst.clear()
	master.timer = 2.0
	sim._update_ultimate_shooter(master, 0.0)
	var signs: Array[Sim.Shot] = []
	for shot in sim.shots:
		if shot.kind == "drift":
			signs.append(shot)
	_check(signs.size() == 4, "both real regular fans produce two diagonal projectiles")
	sim.shots.clear()
	_check(sim.activate_skill(master), "real Palm of Myriad Slips creates the heavy fan")
	sim.time += .25
	sim._update_siming_volley(master)
	var up := false
	var down := false
	var heavy: Array[Sim.Shot] = []
	var seen := {}
	for shot in sim.shots:
		if shot.look != "siming-heavy" or absf(shot.dir.y) < .01:
			continue
		up = up or shot.dir.y < 0.0
		down = down or shot.dir.y > 0.0
		var angle := roundi(rad_to_deg(shot.dir.angle()))
		if not seen.has(angle):
			seen[angle] = true
			heavy.append(shot)
	_check(up and down and heavy.size() >= 8, "real heavy attacks sample upward and downward trajectories")
	signs.append_array(heavy)
	var homing := sim._siming_shot(master, "homing", deg_to_rad(-65.0), 1.0, 0)
	homing.look = "siming-homing"
	signs.append(homing)
	sim.zombies.clear()
	var initial_canvas := Geo.canvas_size
	for stage in ["day1", "day3", "day5", "day8"]:
		Geo.canvas_size = Vector2(1920, 1080) if stage == "day8" else Vector2(1600, 900)
		Geo.set_stage(stage)
		for shot in signs:
			_verify_siming_tangent(shot, stage)
	Geo.canvas_size = initial_canvas
	Geo.set_stage("day1")
	for shot in signs:
		if shot.kind != "drift":
			continue
		var direction: Vector2 = shot.dir
		var edge_x := Geo.BOARD_X + Geo.CELL_W * 3.0
		var edge_y := Geo.BOARD_Y if direction.y < 0 else Geo.BOARD_Y + Geo.BOARD_H
		shot.pos = Vector2(edge_x, edge_y) - direction * 9.0
		var before: Vector2 = shot.pos
		var step := 24.0 / (float(shot.speed) * Sim.PROJECTILE_SPEED_SCALE)
		var visual_before := Art.screen_position(shot)
		sim._update_drifting(shot, step)
		var visual_after := Art.screen_position(shot)
		_check(shot.dir == direction and shot.pos.distance_to(before + direction * 24.0) < .01 and not shot.dead,
			"crossing the display edge preserves the live combat direction and speed")
		_check(signf(visual_after.y - visual_before.y) == signf(direction.y), "the real simulation step crosses the display rim")
	var unrelated := sim.new_shot()
	unrelated.src = "needle"
	unrelated.kind = "drift"
	unrelated.pos = Vector2(720, 120)
	unrelated.dir = Vector2(1, -1).normalized()
	_check(Art.screen_position(unrelated) == Geo.to_screen(unrelated.pos), "other plants retain their established projection")


func _verify_siming_tangent(shot: Sim.Shot, stage: String) -> void:
	var direction: Vector2 = shot.dir
	var edge := Vector2(Geo.BOARD_X + Geo.CELL_W * 3.4,
		Geo.BOARD_Y if direction.y < 0.0 else Geo.BOARD_Y + Geo.BOARD_H)
	shot.pos = edge - direction * .5
	var inner := Art.screen_position(shot)
	_check(inner.distance_to(Geo.to_screen(shot.pos)) < .001, stage + " inside displacement retains collision alignment")
	shot.pos = edge
	var border := Art.screen_position(shot)
	shot.pos = edge + direction * .5
	var near := Art.screen_position(shot)
	shot.pos = edge + direction * 82.0
	var far := Art.screen_position(shot)
	_check(signf(far.y - border.y) == signf(direction.y) and absf(far.y - border.y) > 17.0,
		stage + " projected shot keeps traveling above or below the rim")
	_check((near - border).distance_to(border - inner) < .012,
		stage + " projection reaches the rim without a gap or direction change")
	_check(far.distance_to(border + (near - border) * 164.0) < .047,
		stage + " the same tangent carries the shot past the edge")


func _make_master(sim: Sim, col: int, row: int) -> Sim.Plant:
	var master := sim.place_free("ultimate-shooter", col, row)
	master.is_ultimate = true
	master.ultimate_power = 100
	return master


func _check_native() -> void:
	if _output.is_empty():
		_output = ProjectSettings.globalize_path("res://../tmp/v080-battle-assets/visual")
	var profile := _output.path_join("profile-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(profile)
	_game = IsolatedGame.new()
	_game.qa_dir = profile
	root.add_child(_game)
	await process_frame
	_game.set_process(false)
	var loadout := ["shooter", "wall", "lantern", "cat", "needle", "lobber"]
	_game._start_battle_now(1, loadout, "normal", false)
	_game.units.health_bars = "barText"
	var sim: Sim = _game.sim
	sim.training = true
	sim.time = 9.0
	var high := sim.place_free("ultimate-cat", 5, 3)
	var low := sim.place_free("ultimate-cat", 3, 2)
	for index in range(2):
		var plant: Sim.Plant = [low, high][index]
		plant.is_ultimate = true
		plant.ultimate_power = [40, 100][index]
		sim.fox.init_spirits(plant)
	_check(low.fox_spirits.size() == 5 and high.fox_spirits.size() == 9, "native frame samples the real five- and nine-tail states")
	await _capture("fox-five-nine")
	var sources := Art.SOURCE.keys()
	for i in sources.size():
		var shot := sim.new_shot()
		shot.src = sources[i]
		shot.pos = sim.cell_pos(i % 8, i / 8) + Vector2(20, -25)
		sim.shots.append(shot)
	for i in range(4):
		var hit := sim.spawn_zombie("ghost", 1, {"x": Geo.SPAWN_X - i * 14 - 30})
		for step in range(4):
			sim.vital_numbers.record(hit.uid, hit.pos, 108)
			sim.vital_numbers.update(.036)
		sim.vital_numbers.defeated(hit.pos)
	sim.vital_numbers.update(.06)
	await _capture("projectile-models-and-crowded-feedback")
	_check(_game.units._projectiles.multimesh.visible_instance_count == sources.size(), "native projectile batch submits every visible test shot")
	sim.shots.clear()
	for _step in range(18):
		sim.tick(1.0 / 60.0)
	_check(low.fox_spirits.size() == 5 and high.fox_spirits.size() == 9, "launching keeps both real spirit counts")
	await _capture("fox-released-tails")
	_game._start_battle_now(1, loadout, "normal", false)
	sim = _game.sim
	sim.training = true
	sim.time = 10
	var master := _make_master(sim, 2, 2)
	_check(sim.activate_skill(master), "native fixture fires the regular 万应司命 active skill")
	for _step in range(32):
		sim.tick(1.0 / 60.0)
	_check(sim.shots.any(func(shot): return shot.src == "ultimate-shooter" and shot.look == "siming-heavy"),
		"the regular active skill selects the heavy seal model")
	await _capture("siming-seal-volley")
	_verify_batch_edge_positions("heavy active volley")
	_game._start_battle_now(1, loadout, "normal", false)
	sim = _game.sim
	sim.training = true
	sim.time = 11.0
	for row in [0, sim.rows - 1]:
		var archer := _make_master(sim, 2, row)
		archer.timer = 2.0
	sim.spawn_zombie("ghost", 2, {"x": Geo.SPAWN_X - 80})
	for _step in range(17):
		sim.tick(1.0 / 60.0)
	await _capture("siming-regular-both-edges")
	_verify_batch_edge_positions("regular triple fire")
	_game.free()


func _verify_batch_edge_positions(label: String) -> void:
	var edge_top := false
	var edge_bottom := false
	var instance := 0
	var matches := true
	var viewport := Rect2(Vector2.ZERO, Geo.canvas_size).grow(76.0)
	var batch: MultiMesh = _game.units._projectiles.multimesh
	for shot in _game.sim.shots:
		if shot.dead or shot.delay > 0.0:
			continue
		var at := Art.screen_position(shot)
		if not viewport.has_point(at):
			continue
		matches = matches and instance < batch.visible_instance_count \
			and batch.get_instance_transform_2d(instance).origin.distance_to(at) < .02
		if shot.src == "ultimate-shooter":
			edge_top = edge_top or at.y < Geo.STAGE_FAR_Y - 1.0
			edge_bottom = edge_bottom or at.y > Geo.STAGE_NEAR_Y + 1.0
		instance += 1
	_check(matches and instance == batch.visible_instance_count, label + " uses exact projected positions in the actual batch")
	_check(edge_top and edge_bottom, label + " draws real projectiles beyond both edges")


func _capture(name: String) -> void:
	for i in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var target := _output.path_join(name + ".png")
	var image := root.get_texture().get_image()
	var result := image.save_png(target)
	_check(result == OK, "native screenshot saved: " + name)
	if result == OK:
		_captures += 1
