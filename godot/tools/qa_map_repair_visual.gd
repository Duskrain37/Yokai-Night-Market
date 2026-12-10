## Capture map state transitions using the live source renderer.
extends SceneTree

const Game = preload("res://scripts/game.gd")

class IsolatedGame extends Game:
	var profile := ""
	func _data_path(path: String) -> String:
		return profile.path_join(path.get_file())

var game: IsolatedGame
var size_px := Vector2i(1600, 900)
var output := ""
var failures := 0
var captures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			size_px = Vector2i(int(arg), roundi(int(arg) * 9.0 / 16.0))
		elif arg.begins_with("--qa-size="):
			var dimensions := arg.trim_prefix("--qa-size=").split("x")
			if dimensions.size() == 2:
				size_px = Vector2i(int(dimensions[0]), int(dimensions[1]))
	output = ProjectSettings.globalize_path("res://../tmp/map-redo/screens/%s-%dx%d" % [
		"mobile" if "--mobile" in OS.get_cmdline_user_args() else "desktop", size_px.x, size_px.y])
	DirAccess.make_dir_recursive_absolute(output)
	game = IsolatedGame.new()
	game.profile = output.path_join("profile-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(game.profile)
	root.mode = Window.MODE_WINDOWED
	root.size = size_px
	root.add_child(game)
	await _settle()
	game.set_process(false)
	root.size = size_px
	for week in range(1, 9):
		var cards := ["shooter", "wall", "lantern", "lily", "torch"]
		game._start_battle_now(Content.level_id_for(week, 2), cards, "normal", false)
		var sim: Sim = game.sim
		game.board.show_grid = false
		sim.time = 40.0
		await _shot("day%d-ambient-a" % week)
		sim.time += 0.94
		game.board._time += .94
		await _shot("day%d-ambient-b" % week)
		match week:
			2:
				sim.shore.on_batch(0)
				if not sim.shore.state.boats.is_empty():
					var boat: Dictionary = sim.shore.state.boats.back()
					boat.phase = "dock"
					boat.row = 1
					boat.at = sim.time - .95
					boat.until = sim.time + .05
				await _shot("day2-dock")
			3:
				for flow in [-1, 1]:
					sim.shore.state.flow = flow
					await _settle()
					game.board._time += 0.46
					await _shot("day3-flow-%d" % flow)
			4:
				await _island(sim)
			5:
				sim.shore.state.gate_row = 1
				sim.shore.state.gate_start = sim.time
				sim.shore.state.gate_until = sim.time + 5.0
				sim.time += .24
				await _shot("day5-gate-closing")
				sim.time += .14
				await _shot("day5-gate-impact")
				sim.time += .66
				await _shot("day5-gate-closed")
				sim.time = float(sim.shore.state.gate_until) + .24
				await _shot("day5-gate-raising")
				var bridge: Dictionary = sim.shore.state.bridges[0]
				bridge.intact = false
				bridge.at = sim.time - .27
				sim.shore.sync_tiles()
				await _shot("day5-bridge-break")
				bridge.intact = true
				bridge.at = sim.time - .46
				sim.shore.sync_tiles()
				await _shot("day5-bridge-repair")
			6:
				for clock in [20.0, 71.2, 77.0, 111.2, 117.0]:
					sim.time = clock
					sim.chapter.tick(0.0)
					sim.zombies.clear()
					for row in [1, 4]:
						sim.spawn_zombie("cloud-porter", row, {"x": Geo.BOARD_X + Geo.CELL_W * 4.7})
					await _shot("day6-platforms-%d" % int(clock))
			7:
				sim.chapter._begin_theatre(0)
				sim.time += 8.15
				await _shot("day7-theatre")
				for up in [true,false]:
					sim.zombies.clear()
					sim.chapter.guide_up = up
					for pair in 3:
						var z := sim.spawn_zombie("ghost", pair * 2 + int(up), {"x": Geo.BOARD_X + 8 * Geo.CELL_W})
						sim.chapter.try_route(z)
						z.pos.x -= Geo.CELL_W * (pair + 1) * .48
						sim.chapter.step_route(z)
					await _shot("day7-guide-%s" % ("up" if up else "down"))
			8:
				for pair in 3:
					sim.chapter.market_pair = pair
					for phase in [[1.95,"warning"],[7.99,"ignite"],[9.5,"lit"],[20.88,"extinguish"]]:
						sim.chapter.event_start = sim.time - float(phase[0])
						var label := "day8-lamp-%d" % pair if phase[1] == "lit" else "day8-lamp-%d-%s" % [pair,phase[1]]
						await _shot(label)
	print("MAP REVIEW VISUAL ", captures, " CAPTURES, FAILURES ", failures)
	game.free()
	quit(1 if failures else 0)


func _island(sim: Sim) -> void:
	var clock: float = sim.time
	if sim.shore.state.wet or sim.shore.flooded(8, 2):
		failures += 1
		printerr("FAIL island should open at ebb tide")
		return
	sim.shore.state.tide_at = -1.0
	var plant: Sim.Plant = null
	for slot in [Vector2i(7, 2), Vector2i(8, 2), Vector2i(7, 3), Vector2i(8, 3), Vector2i(7, 1), Vector2i(7, 4)]:
		if sim.can_place_at("shooter", slot.x, slot.y).ok:
			plant = sim.place_free("shooter", slot.x, slot.y)
			break
	if plant == null:
		failures += 1
		printerr("FAIL low tide plant placement")
		return
	plant.upgrades[2] = 3
	for row in 6:
		var guest := sim.spawn_zombie("mountain" if row % 2 == 0 else "ironjudge", row,
			{"x": Geo.BOARD_X + Geo.CELL_W * 7.65})
		sim._update_water_pose(guest, .016)
	await _shot("day4-ebb")
	sim.shore.state.tide_next = true
	sim.shore.state.tide_at = clock + 2.1
	sim.shore.state.tide_text = "即将涨潮"
	sim.shore.state.tide_text_until = clock + 2.1
	sim.time = clock + .58
	await _shot("day4-rising-start")
	sim.time = clock + 1.55
	if not is_instance_valid(game._guest_status) or game._guest_status._tide_notice().is_empty():
		failures += 1
		printerr("FAIL rising tide warning")
	for guest in sim.zombies:
		sim._update_water_pose(guest, .30)
	await _shot("day4-rising")
	sim.time = clock + 2.15
	sim.shore.tick()
	for guest in sim.zombies:
		sim._update_water_pose(guest, .75)
	if sim.plant_water_depth(plant) < .99 or sim.zombies.any(func(guest): return not guest.water_entered):
		failures += 1
		printerr("FAIL flood pose state")
	await _shot("day4-flood")
	sim.shore.state.tide_next = false
	sim.shore.state.tide_at = sim.time + 2.1
	sim.time += 1.0
	sim.shore.state.tide_text = "即将退潮"
	sim.shore.state.tide_text_until = sim.time + 1.1
	for guest in sim.zombies:
		sim._update_water_pose(guest, .45)
	await _shot("day4-receding")
	sim.time = float(sim.shore.state.tide_at) + .1
	sim.shore.tick()
	for guest in sim.zombies:
		sim._update_water_pose(guest, .45)
	await _shot("day4-ebb-again")


func _settle() -> void:
	for i in 8:
		await process_frame


func _shot(name: String) -> void:
	game.hud.refresh()
	for draw_node in [game.board, game.units, game.boss_view]:
		draw_node.queue_redraw()
	await _settle()
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != size_px or image.save_png(output.path_join(name + ".png")) != OK:
		failures += 1
		printerr("FAIL capture ", name)
	captures += 1
