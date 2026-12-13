## Deterministic campaign observation tool. It plays only through normal battle inputs.
## godot --headless --path godot --script res://tools/qa_campaign_medium.gd -- --levels=1,17 --seeds=101,118,135
extends "res://tools/qa_review_playtest.gd"

const RESERVE := 75


func run() -> void:
	var levels: Array = []
	for week in range(1, 9):
		levels.append_array([Content.level_id_for(week, 0), Content.level_id_for(week, 4)])
	var seeds: Array = [101, 118, 135]
	var difficulties: Array = ["easy", "normal", "hard", "nightmare"]
	var ceiling := 1050.0
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--levels="):
			levels.assign(argument.trim_prefix("--levels=").split(","))
		elif argument.begins_with("--seeds="):
			seeds.assign(argument.trim_prefix("--seeds=").split(","))
		elif argument.begins_with("--difficulties="):
			difficulties.assign(argument.trim_prefix("--difficulties=").split(","))
		elif argument.begins_with("--ceiling="):
			ceiling = float(argument.trim_prefix("--ceiling="))
	var matches := 0
	var failures := 0
	for level_id in levels:
		for difficulty in difficulties:
			for seed_value in seeds:
				var round_result := _play_medium(int(level_id), String(difficulty), int(seed_value), ceiling)
				print("RESULT ", JSON.stringify(round_result))
				matches += 1
				if round_result.cheated or round_result.invalid_inputs > 0 or round_result.plantings < 2 or round_result.orb_clicks < 1:
					failures += 1
	print("MEDIUM CAMPAIGN ", matches, " RUNS FAILURES ", failures)
	quit(1 if failures > 0 else 0)


func _play_medium(level_id: int, difficulty: String, seed_value: int, ceiling: float) -> Dictionary:
	var level := Content.get_level(level_id)
	var cards := Content.night_loadout_tips(level).slice(0, Sim.MAX_LOADOUT)
	if not cards.any(func(type): return _is_attack(type) and _cost(type) <= 100):
		cards[cards.size() - 2] = "shooter"
	if level.map in ["water", "island", "cavern"] and "lily" not in cards:
		cards[cards.size() - 1] = "lily"
	var sim := Sim.new()
	sim.setup(level, cards, difficulty, seed_value)
	sim.auto_collect = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var finish := [""]
	sim.on_win = func(): finish[0] = "won"
	sim.on_lose = func(_guest): finish[0] = "lost"
	var metrics := {"plantings": 0, "upgrades": 0, "orb_clicks": 0, "incense_collected": 0,
		"lilies": 0, "delays": 0, "weaker_choices": 0, "invalid_inputs": 0, "peak_plants": 0,
		"first_attack": -1.0, "first_guardian": -1.0, "first_breach": -1.0}
	var plants_used := {}
	var upgraded := {}
	var next_input := rng.randf_range(0.5, 1.5)
	var next_collect := 1.5
	var dt := 1.0 / 30.0
	while sim.time < ceiling and String(finish[0]).is_empty():
		sim.tick(dt)
		sim.sounds.clear()
		sim.sound_detail.clear()
		if metrics.first_guardian < 0.0 and sim.used_guardians() > 0:
			metrics.first_guardian = snappedf(sim.time, 0.1)
		if metrics.first_breach < 0.0 and sim.lane_breaches.any(func(count): return int(count) > 0):
			metrics.first_breach = snappedf(sim.time, 0.1)
		if sim.time >= next_collect:
			next_collect = sim.time + rng.randf_range(0.6, 1.2)
			_collect_medium(sim, metrics)
		if sim.time >= next_input:
			next_input = sim.time + rng.randf_range(0.8, 1.5)
			if rng.randf() < 0.11:
				metrics.delays += 1
				next_input += rng.randf_range(1.0, 3.3)
				continue
			_build_medium(sim, rng, metrics, plants_used, upgraded)
			metrics.peak_plants = maxi(metrics.peak_plants, sim.plant_population())
	metrics.merge({"level": level_id, "map": level.map, "difficulty": difficulty, "seed": seed_value,
		"outcome": "timeout" if String(finish[0]).is_empty() else finish[0], "time": snappedf(sim.time, 0.1),
		"cards": cards, "plants_used": plants_used, "upgraded": upgraded, "guards_used": sim.used_guardians(),
		"losses": sim.plants_lost, "kills": sim.kills, "wave": sim.wave_index, "waves_total": sim.level.waves.size(),
		"incense_left": int(sim.sun), "cheated": sim.cheated})
	return metrics


func _collect_medium(sim: Sim, metrics: Dictionary) -> void:
	for orb in sim.orbs:
		if orb.dead or not orb.landed or orb.get("lantern_bead", false) or float(orb.life) > 8.6:
			continue
		var screen := G.to_screen(Vector2(orb.x, orb.y), sim.rows)
		var picked := sim.pick_orb(screen)
		if picked.is_empty():
			continue
		var before: float = sim.sun
		sim.collect_orb(picked)
		if bool(picked.dead):
			metrics.orb_clicks += 1
			metrics.incense_collected += roundi(sim.sun - before)
		return


func _build_medium(sim: Sim, rng: RandomNumberGenerator, metrics: Dictionary, plants_used: Dictionary, upgraded: Dictionary) -> void:
	var front: Array[float] = []
	var pressure: Array[float] = []
	var attackers: Array[int] = []
	var blockers: Array[int] = []
	var row_types: Array[Dictionary] = []
	var producers := 0
	front.resize(sim.rows)
	front.fill(INF)
	pressure.resize(sim.rows)
	attackers.resize(sim.rows)
	blockers.resize(sim.rows)
	for row in sim.rows:
		row_types.append({})
	for guest in sim.zombies:
		if not guest.alive() or guest.boss_role == "prop":
			continue
		front[guest.row] = minf(front[guest.row], guest.pos.x)
		pressure[guest.row] += 400.0 / maxf(30.0, guest.pos.x - G.BREACH_X)
	for plant in sim.plants:
		if plant.dead or plant.is_lily:
			continue
		var role := _role(plant.type)
		row_types[plant.row][plant.type] = int(row_types[plant.row].get(plant.type, 0)) + 1
		if role == "产能":
			producers += 1
		elif _is_attack(plant.type) and sim.plant_on_stage(plant):
			attackers[plant.row] += 1
		elif _is_block(plant.type):
			blockers[plant.row] += 1

	var picks: Array[Dictionary] = []
	var lily_index := _card_index(sim, "lily")
	var lily_ready := _ready_card(sim, lily_index)
	var map := String(sim.level.map)
	var economy_goal := 2 if sim.time < 30.0 else 4
	var attack_goal := 1 if sim.time < 55.0 else (2 if sim.time < 155.0 else 3)
	var upgrade_due: bool = sim.time >= 58.0 + metrics.upgrades * 34.0 and attackers.count(0) <= 2
	if upgrade_due and _upgrade_medium(sim, pressure, rng, metrics, upgraded):
		return
	for index in sim.cards.size():
		if not _ready_card(sim, index) or index == lily_index:
			continue
		var type := String(sim.cards[index].id)
		if sim.cards[index].def.get("transplant", false) or sim.cards[index].def.get("attach", false):
			continue
		var role := _role(type)
		var cost := sim.card_cost(index)
		for row in sim.rows:
			var danger := minf(36.0, pressure[row] * 6.0)
			var wanted := _planting_priority(role, type, sim.time, producers, economy_goal,
				attackers[row], attack_goal, blockers[row], danger)
			if wanted < 0.0:
				continue
			if upgrade_due and danger < 20.0 and attackers[row] > 0 and role != "产能":
				continue
			for col in G.COLS:
				var position := sim.cell_pos(col, row)
				if position.x >= front[row] - 21.0 and role != "灰烬":
					continue
				if role == "灰烬" and absf(position.x - front[row]) > 1.5 * G.CELL_W:
					continue
				if map == "island" and col >= 7 and sim.lily_at(col, row) == null and role != "灰烬":
					continue
				if map == "sky" and role != "产能" and sim.chapter.elevation(col, row) < 0.9:
					continue
				var use_index := index
				var score := wanted - float(cost) * (0.11 if sim.time < 80.0 else 0.065)
				if _is_attack(type):
					score -= float(row_types[row].get(type, 0)) * 12.0
				var target_col := 1 if role == "产能" else (5 if _is_block(type) or role == "灰烬" else 3)
				score -= absf(col - target_col) * 3.0
				if role == "灰烬":
					score -= absf(position.x - front[row]) / G.CELL_W * 8.0
				if not bool(sim.can_place_at(type, col, row).ok):
					if not lily_ready or sim.sun < cost + sim.card_cost(lily_index) or role == "灰烬":
						continue
					if not sim.can_place_at("lily", col, row).ok or sim.main_plant_at(col, row) != null:
						continue
					use_index = lily_index
					score -= 9.0
				picks.append({"card": use_index, "col": col, "row": row, "score": score})

	if picks.is_empty():
		return
	picks.sort_custom(func(a, b): return a.score > b.score)
	var selected := 0
	if picks.size() > 1 and rng.randf() < 0.16:
		for candidate in range(1, mini(12, picks.size())):
			if float(picks[0].score) - float(picks[candidate].score) >= 3.0:
				selected = candidate
				metrics.weaker_choices += 1
				break
	var pick := picks[selected]
	var placed := String(sim.cards[pick.card].id)
	if not sim.try_place_card(int(pick.card), int(pick.col), int(pick.row), sim.cell_pos(int(pick.col), int(pick.row))):
		metrics.invalid_inputs += 1
		return
	metrics.plantings += 1
	plants_used[placed] = int(plants_used.get(placed, 0)) + 1
	if placed == "lily":
		metrics.lilies += 1
	elif metrics.first_attack < 0.0 and _is_attack(placed):
		metrics.first_attack = snappedf(sim.time, 0.1)


func _planting_priority(role: String, type: String, time: float, producers: int, economy_goal: int,
		row_attackers: int, attack_goal: int, row_blockers: int, danger: float) -> float:
	if role == "产能":
		return 100.0 - producers * 14.0 - danger * 0.8 if producers < economy_goal else -1.0
	if _is_attack(type):
		return 79.0 - row_attackers * 22.0 + danger if row_attackers < attack_goal else -1.0
	if _is_block(type):
		return 46.0 + danger if row_blockers == 0 and (danger > 14.0 or time > 55.0) else -1.0
	if role == "灰烬":
		return 37.0 + danger if danger > 19.0 else -1.0
	return -1.0


func _is_attack(type: String) -> bool:
	return _role(type) in ATTACK_ROLES or _role(type) == "范围"


func _ready_card(sim: Sim, index: int) -> bool:
	return index >= 0 and float(sim.cards[index].cd) <= 0.0 and sim.sun >= sim.card_cost(index)


func _upgrade_medium(sim: Sim, pressure: Array[float], rng: RandomNumberGenerator, metrics: Dictionary, upgraded: Dictionary) -> bool:
	var plants := sim.plants.filter(func(plant): return not plant.dead and not plant.is_lily and _is_attack(plant.type))
	plants.sort_custom(func(a, b): return float(pressure[a.row]) > float(pressure[b.row]))
	for plant in plants:
		var route := int(plant.upgrades.keys()[0]) if not plant.upgrades.is_empty() else (2 if rng.randf() < 0.25 else 1)
		var status := sim.upgrade_status(plant, route)
		if not bool(status.ok) or sim.sun < int(status.cost) + RESERVE:
			continue
		if not bool(sim.try_upgrade(plant, route, plant.pos).ok):
			metrics.invalid_inputs += 1
			return false
		metrics.upgrades += 1
		upgraded[plant.type] = int(upgraded.get(plant.type, 0)) + 1
		return true
	return false
