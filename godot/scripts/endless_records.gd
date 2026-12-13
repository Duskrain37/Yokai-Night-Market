extends RefCounted


static func entry(records: Dictionary, level_id: int, difficulty: String, cheated := false) -> Dictionary:
	var levels: Dictionary = records.get("endless_cheated" if cheated else "endless", {})
	var modes: Dictionary = levels.get(str(level_id), {})
	return modes.get(difficulty, {})


static func result(sim) -> Dictionary:
	var ultimates: Array = []
	for type in sim.endless_ultimates:
		ultimates.append({"type": String(type), "power": int(sim.endless_ultimates[type])})
	return {
		"waves": sim.endless_cleared_waves, "wave": sim.endless_wave,
		"boss_kills": sim.endless_boss_kills, "kills": sim.kills,
		"endless_kills": maxi(0, sim.kills - sim.endless_kills_at_entry),
		"time": maxf(0.0, sim.time - sim.endless_start_time), "total_time": sim.time,
		"loadout": sim.cards.map(func(card): return String(card.id)),
		"ultimates": ultimates, "nightmare_points": sim.factor_points(), "cheated": sim.cheated,
	}


static func write(records: Dictionary, level_id: int, difficulty: String, report: Dictionary, formation_sim: Sim = null) -> bool:
	var cheated := bool(report.get("cheated", false))
	var bucket := "endless_cheated" if cheated else "endless"
	var levels: Dictionary = records.get(bucket, {})
	var modes: Dictionary = levels.get(str(level_id), {})
	var row: Dictionary = modes.get(difficulty, {})
	var improved := row.is_empty() or _is_better(report, row)
	var waves := int(report.waves)
	var bosses := int(report.boss_kills)
	row["runs"] = int(row.get("runs", 0)) + 1
	if improved:
		row.merge({
			"best_waves": waves, "best_boss_kills": bosses,
			"best_kills": int(report.kills), "best_time": float(report.time),
			"best_loadout": report.loadout.duplicate(),
			"best_ultimates": report.ultimates.duplicate(true),
			"best_nightmare_points": int(report.nightmare_points),
			"updated_at": int(Time.get_unix_time_from_system()),
		}, true)
		if formation_sim != null:
			row["best_formation"] = _formation(formation_sim)
		else:
			row.erase("best_formation")
	modes[difficulty] = row
	levels[str(level_id)] = modes
	records[bucket] = levels
	if not cheated:
		_write_summary(records, level_id, difficulty, report)
	return improved


static func _formation(sim: Sim) -> Dictionary:
	var plants: Array = []
	for plant in sim.plants:
		if plant.dead or plant.hp <= 0.0:
			continue
		var capstone := 0
		for path in plant.upgrades:
			if plant.tier(int(path)) == 3:
				capstone = int(path)
				break
		plants.append([int(plant.col), int(plant.row), String(plant.type), capstone, plant.shell > 0.0])
	return {"rows": sim.rows, "plants": plants}


static func _is_better(report: Dictionary, row: Dictionary) -> bool:
	for pair in [["waves", "best_waves"], ["boss_kills", "best_boss_kills"], ["kills", "best_kills"]]:
		var score := int(report[pair[0]])
		var best := int(row.get(pair[1], 0))
		if score != best:
			return score > best
	return false


static func _write_summary(records: Dictionary, level_id: int, difficulty: String, report: Dictionary) -> void:
	var summary: Dictionary = records.get("endless_summary", {})
	var mode: Dictionary = summary.get(difficulty, {})
	var represented := entry(records, int(mode.get("best_level_id", -1)), difficulty)
	if mode.is_empty() or _is_better(report, represented) or int(mode.get("best_level_id", -1)) == level_id:
		var best := entry(records, level_id, difficulty)
		mode["best_level_id"] = level_id
		mode["best_waves"] = int(best.best_waves)
		mode["best_boss_kills"] = int(best.best_boss_kills)
	mode["total_boss_kills"] = int(mode.get("total_boss_kills", 0)) + int(report.boss_kills)
	mode["runs"] = int(mode.get("runs", 0)) + 1
	summary[difficulty] = mode
	records["endless_summary"] = summary
