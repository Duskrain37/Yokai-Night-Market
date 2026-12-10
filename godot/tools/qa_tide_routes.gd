extends SceneTree

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", detail)


func stage(week: int) -> Sim:
	var sim := Sim.new()
	sim.setup(Content.get_level(Content.level_id_for(week, 4)), ["shooter", "lily"], "normal", 883)
	return sim


func run() -> void:
	_check_weighted_routes()
	_check_release_rosters()
	_check_tide_and_legacy()
	print("TIDE ROUTES ", checks, " FAILURES ", failures)
	quit(int(failures > 0))


func _check_weighted_routes() -> void:
	for week in [3, 4, 5]:
		var sim := stage(week)
		var water: Array = sim.level.water_rows
		if week == 4:
			sim.shore.state.wet = false
			water = sim.shore.arrival_water_rows()
		for type in ["mountain", "sedan", "reef-haunter", "sky-ferry"]:
			var counts: Array[int] = []
			counts.resize(sim.rows)
			counts.fill(0)
			for i in 10000:
				counts[sim.choose_spawn_row(type)] += 1
			var wet := 0
			for row in water:
				wet += counts[row]
			var expected := water.size() / float(water.size() + 2 * (sim.rows - water.size()))
			check(absf(float(wet) / 10000.0 - expected) < 0.022 and counts.min() > 500,
				"week %d %s uses both terrains and 2:1 mean lane weights" % [week, type])
		check(water.has(sim.choose_spawn_row("oar-barge")), "oar barge keeps water-only trait")
	var island := stage(4)
	island.shore.state.wet = true
	var visited := {}
	for i in 1800:
		visited[island.choose_spawn_row("reef-haunter")] = true
	check(visited.size() == 6 and island.shore.arrival_water_rows().size() == 6,
		"all island lanes accept high-tier guests at high tide")


func _check_release_rosters() -> void:
	for week in [3, 4, 5]:
		var sim := stage(week)
		for endless in [false, true]:
			sim.endless_active = endless
			sim.spawn_queue.clear()
			sim.zombies.clear()
			if week == 4:
				sim.shore.state.wet = true
			sim.queue_roster({"groups": [["mountain", 48]]}, 12)
			# The tide may change after planning the roster. Island lane selection occurs at release.
			if week == 4:
				sim.shore.state.wet = false
			sim.time += 120.0
			sim._release_queued_zombies()
			var water: Array = sim.shore.arrival_water_rows() if week == 4 else sim.level.water_rows
			check(sim.spawn_queue.is_empty() and sim.zombies.all(func(guest): return guest.type == "mountain"),
				"week %d spawning preserves high-tier type in both modes" % week)
			check(sim.zombies.any(func(guest): return water.has(guest.row)) and sim.zombies.any(func(guest): return not water.has(guest.row)),
				"week %d actual wave releases high-tier guests in land and water lanes" % week)
			for guest in sim.zombies:
				guest.pos.x = sim.cell_pos(8, guest.row).x
				sim._update_water_pose(guest, 0.016)
			check(sim.zombies.any(func(guest): return guest.water_entered), "week %d high-tier guests enter the swimming pose" % week)
	var island := stage(4)
	island.shore.state.wet = true
	island.queue_roster({"groups": [["reef-haunter", 50], ["ghost", 20]]}, 12)
	island.time = 120.0
	island._release_queued_zombies()
	check(island.zombies.any(func(guest): return guest.type == "reef-haunter")
		and island.zombies.any(func(guest): return guest.type == "ghost")
		and island.zombies.all(func(guest): return guest.type in ["reef-haunter", "ghost"]),
		"high tide never substitutes a scheduled guest")


func _check_tide_and_legacy() -> void:
	var sim := stage(4)
	var tide: Dictionary = sim.shore.state
	check(not tide.wet and sim.shore.ALL_LANES.map(sim.shore.water_column) == [7, 8, 9, 9, 8, 7],
		"new battles start in the authored six-lane ebb geometry")
	var vulnerable := sim.place_free("shooter", 8, 2)
	var protected := sim.place_free("shooter", 8, 3)
	check(vulnerable != null and protected != null and sim.plant_water_depth(vulnerable) == 0.0,
		"central exposed tiles accept ordinary plants at ebb")
	vulnerable.upgrades[3] = 3
	vulnerable.shell = 900.0
	vulnerable.wish = 300.0
	vulnerable.wish_t = 40.0
	vulnerable.guard = 0.8
	vulnerable.guard_t = 40.0
	vulnerable.ward_until = 200.0
	sim.shore.on_batch(4)
	check(tide.tide_text == "涨潮将至" and tide.tide_text_until == tide.tide_at, "rising tide text appears immediately")
	sim.time = float(tide.tide_at) - 1.4
	check(sim.plant_water_depth(vulnerable) > 0.0 and sim.plant_water_depth(vulnerable) < 1.0,
		"water depth is continuous while the tide line moves across the plant")
	sim.time = float(tide.tide_at)
	sim.shore.tick()
	check(tide.tide_text == "涨潮了" and sim.plant_water_depth(vulnerable) == 1.0 and not sim.plant_on_stage(vulnerable),
		"unprotected plant enters flood state with high tide arrival text")
	check(tide.wet and sim.shore.ALL_LANES.all(func(row): return sim.shore.water_column(row) == 7),
		"unchanged six-lane high tide geometry")
	var skill := sim.active_skill_status(vulnerable)
	check(not skill.ready and "泡在水中" in skill.reason and String(sim.plant_effect_lines(vulnerable)[0]).contains("每秒失去100点气血"),
		"plant and skill panels identify flooding instead of a raised-platform status")
	var leaf := sim.place_free("lily", 8, 3)
	var hp: float = vulnerable.hp
	sim.update_plants(0.25)
	check(is_equal_approx(vulnerable.hp, hp - 25.0), "quarter-second tide damage is smooth")
	sim.update_plants(0.75)
	check(is_equal_approx(vulnerable.hp, hp - 100.0) and vulnerable.shell == 900.0 and vulnerable.wish == 300.0,
		"tide bypasses temporary ward, shields, and damage reductions at exact 100 HP/s")
	check(leaf != null and protected.on_lily and sim.plant_on_stage(protected) and sim.plant_water_depth(protected) == 0.0
		and protected.hp == protected.max_hp, "a lily installed under a submerged plant protects it immediately")
	check(not sim.can_place_at("shooter", 7, 2).ok, "unprotected new plants cannot be placed in flooded cells")
	var save: Dictionary = JSON.parse_string(JSON.stringify(sim.serialize()))
	save.shore_dynamics.state["fog_at"] = sim.time
	save.shore_dynamics.state["fog_until"] = sim.time + 100.0
	save.shore_dynamics.state["fog_col"] = 5
	var restored := Sim.new()
	restored.restore(save)
	var pond := restored.main_plant_at(8, 2)
	var raft := restored.main_plant_at(8, 3)
	check(pond != null and is_equal_approx(pond.hp, hp - 100.0) and restored.plant_water_depth(pond) == 1.0,
		"an unprotected submerged plant stays loaded with saved health")
	check(raft != null and restored.lily_at(8, 3) != null and restored.plant_on_stage(raft),
		"a protected submerged plant restores with its lily")
	check(not restored.shore.state.keys().any(func(key): return String(key).begins_with("fog_")),
		"old saves discard removed fog data")
	var guest := restored.spawn_zombie("reef-haunter", 2)
	var before: float = guest.hp
	for i in 20:
		restored.damage_zombie(guest, 1.0, true, false, "shooter", "", false, "pea")
	check(guest.hp == before - 20.0 and restored.shore.speed(guest) == 1.0,
		"legacy fog grants no avoidance or speed bonus")
	var restored_tide: Dictionary = restored.shore.state
	restored_tide.tide_previous_stayed = true
	restored.shore.on_batch(7)
	check(restored_tide.tide_text == "退潮将至" and restored_tide.tide_text_until == restored_tide.tide_at,
		"falling tide text appears immediately")
	restored.time = float(restored_tide.tide_at)
	restored.shore.tick()
	check(restored_tide.tide_text == "退潮了" and restored.shore.ALL_LANES.map(restored.shore.water_column) == [7, 8, 9, 9, 8, 7],
		"ebb reveals the original six-lane geometry and arrival text")
	restored.update_plants(1.0)
	check(pond.hp == hp - 100.0 and restored.plant_on_stage(pond), "ebb stops water damage")
	var reloaded := Sim.new()
	reloaded.restore(JSON.parse_string(JSON.stringify(restored.serialize())))
	check(reloaded.lily_at(8, 3) != null and reloaded.main_plant_at(8, 3).on_lily,
		"lily protection persists when the cell is dry during save")
