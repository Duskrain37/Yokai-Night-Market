extends RefCounted

const Rules = preload("res://data/ultimates.gd")
const ACTIVE_SECONDS := 10.0


static func eligible(sim, id: String) -> bool:
	var state: Dictionary = sim.endless_shop
	var bought := int(state.get("counts", {}).get(id, 0))
	match id:
		"armor_reforge", "urgent_incense":
			return true
		"wish_candles":
			return sim.plants.any(func(plant): return not plant.dead and plant.wish_unlocked())
		"paper_decoy":
			return int(state.get("paper_decoys", 0)) < 4
		"frenzy_array":
			return int(state.get("until", {}).get(id, 0)) <= sim.endless_wave
		"cd_rush_pact":
			return bought == 0
		"taiji_cauldron":
			return bought < 3 and not choices(sim, id).is_empty()
		"restore_guardian", "dual_capstone", "twin_ultimate":
			return not choices(sim, id).is_empty()
	return false


static func choices(sim, id: String) -> Array:
	var options: Array = []
	match id:
		"restore_guardian":
			if sim.factor("unguarded") > 0:
				return options
			for row in sim.mowers.size():
				var guardian: Dictionary = sim.mowers[row]
				if not guardian.ready and not guardian.get("absent", false):
					options.append({"key": row, "label": "第 %d 行门神" % (row + 1)})
		"dual_capstone":
			if sim.factor("one_path") > 0 or sim.factor("no_capstone") > 0:
				return options
			for plant in sim.plants:
				if not plant.dead and not plant.is_ultimate and not plant.dual_capstone \
						and Upgrades.capstone(plant.upgrades) > 0 and Upgrades.paths_for(plant.type).size() > 1:
					options.append(_plant_option(plant))
		"taiji_cauldron":
			for plant in sim.plants:
				if not plant.dead and plant.is_ultimate and not plant.ult_overlimit_used:
					options.append(_plant_option(plant))
		"twin_ultimate":
			var unlocked: Array = sim.endless_shop.get("unlocked_twin_ultimates", [])
			for card in sim.cards:
				var origin := String(card.id)
				if Rules.has_ultimate(origin) and not origin in unlocked:
					options.append({"key": origin, "label": String(Rules.DEFINITIONS[origin].name)})
	return options


static func _plant_option(plant) -> Dictionary:
	return {"key": plant.uid, "label": "%s（第 %d 行第 %d 列）" % [plant.def.name, plant.row + 1, plant.col + 1]}


static func apply(sim, id: String, payload: Dictionary) -> void:
	var state: Dictionary = sim.endless_shop
	var key = payload.get("target")
	match id:
		"armor_reforge":
			_reforge(sim)
		"wish_candles":
			for plant in sim.plants:
				if not plant.dead and plant.wish_unlocked():
					plant.wish_a1 += 80
		"urgent_incense":
			for card in sim.cards:
				card.cd = 0.0
			for plant in sim.plants:
				if not plant.dead:
					plant.skill_ready_at = sim.time
					plant.mortar_active_ready_at = sim.time
					plant.toad_overclock_ready_at = sim.time
			sim.unique_skill_ready_at = sim.time
			sim.additions.bloom_skill_ready_at = sim.time
			_expire_in(state, id, sim.endless_wave + 1)
		"paper_decoy":
			state.paper_decoys = mini(4, int(state.get("paper_decoys", 0)) + 2)
		"restore_guardian":
			var options := choices(sim, id)
			var row := int(key) if key != null else int(options[0].key) if options.size() == 1 else -1
			if row >= 0 and options.any(func(option): return int(option.key) == row):
				var guardian: Dictionary = sim.mowers[row]
				guardian.merge({"ready": true, "active": false, "triggered": false, "x": Geo.MOWER_X}, true)
		"frenzy_array":
			state.frenzy_from_wave = sim.endless_wave + 1
			state.frenzy_elapsed = 0.0
			_expire_in(state, id, sim.endless_wave + 4)
		"dual_capstone", "taiji_cauldron":
			for plant in sim.plants:
				if plant.dead or plant.uid != key:
					continue
				if id == "dual_capstone":
					plant.dual_capstone = true
				else:
					plant.ult_overlimit_used = true
					plant.ultimate_power = mini(Rules.MAX_ENDLESS_POWER, plant.ultimate_power + 15)
					if plant.type == "ultimate-cat":
						sim.fox.init_spirits(plant)
					elif plant.type == "ultimate-ember" and plant.ember_ready_at < 0.0:
						plant.ember_ammo = mini(Rules.ember_ammo_cap(plant.ultimate_power), plant.ember_ammo + 1)
					sim.refresh_plant_buffs()
				break
		"twin_ultimate":
			var unlocked: Array = state.get("unlocked_twin_ultimates", [])
			if not key in unlocked:
				unlocked.append(key)
			state.unlocked_twin_ultimates = unlocked


static func _expire_in(state: Dictionary, id: String, end_wave: int) -> void:
	var until: Dictionary = state.get("until", {})
	until[id] = end_wave
	state.until = until


static func _reforge(sim) -> void:
	var candidates: Array = []
	for plant in sim.plants:
		if plant.dead:
			continue
		plant.hp = plant.max_hp
		if plant.shell > 0.0:
			plant.shell = plant.shell_max
		elif not plant.is_lily and not plant.ash and not bool(plant.def.get("ash", false)):
			candidates.append(plant)
	for i in mini(6, candidates.size()):
		var pick: int = sim.rng.randi_range(i, candidates.size() - 1)
		var plant = candidates[pick]
		candidates[pick] = candidates[i]
		sim.attach_shell(plant)


static func rescue(sim, plant) -> bool:
	var state: Dictionary = sim.endless_shop
	var left := int(state.get("paper_decoys", 0))
	if left <= 0 or plant.dead or plant.is_lily or plant.ash or bool(plant.def.get("ash", false)):
		return false
	state.paper_decoys = left - 1
	plant.hp = maxf(plant.hp, plant.max_hp * 0.5)
	plant.ward_until = sim.time + 2.5
	plant.sleep_until = sim.time
	plant.sealed_until = sim.time
	sim.float_text(plant.pos + Vector2(0, -55), "替身纸符挡劫", Color("#ffe2a2"), 20, 1.6)
	sim.ring(plant.pos + Vector2(0, -20), Color("#ffe2a2"), 44.0, 0.62)
	sim.sfx("shell")
	return true


static func on_wave_started(sim) -> void:
	var state: Dictionary = sim.endless_shop
	state.rush_wave_uses = 0
	if int(state.get("until", {}).get("urgent_incense", 0)) == sim.endless_wave:
		state.urgent_start_time = sim.time
		state.urgent_until_time = sim.time + ACTIVE_SECONDS


static func tick(sim, dt: float) -> void:
	var state: Dictionary = sim.endless_shop
	var hurry_until := float(state.get("urgent_until_time", 0.0))
	if hurry_until > sim.time - dt:
		var start := float(state.get("urgent_start_time", 0.0))
		var overlap := minf(sim.time, hurry_until) - maxf(sim.time - dt, start)
		if overlap > 0.0:
			_accelerate_cooldowns(sim, overlap)
	var was_burning := bool(state.get("frenzy_active", false))
	var burning := was_burning
	var start := int(state.get("frenzy_from_wave", 0))
	if start == 0 or sim.endless_wave < start or sim.endless_wave > int(state.get("until", {}).get("frenzy_array", 0)):
		burning = false
	elif sim.sun < 2800:
		burning = false
	elif sim.sun >= 3000:
		burning = true
	if burning and sim.time >= sim.endless_rest_until:
		var seconds := float(state.get("frenzy_elapsed", 0.0)) + dt
		while seconds >= 1.0 and sim.sun >= 2800:
			seconds -= 1.0
			sim.sun -= 200
			if sim.lantern_realm_tier > 0:
				sim.update_lantern_realm(0.0)
		burning = sim.sun >= 2800
		state.frenzy_elapsed = seconds
	if was_burning != burning:
		state.frenzy_active = burning
		sim.refresh_plant_buffs()


static func _accelerate_cooldowns(sim, seconds: float) -> void:
	for plant in sim.plants:
		if plant.dead:
			continue
		if plant.skill_ready_at > sim.time:
			plant.skill_ready_at = maxf(sim.time, plant.skill_ready_at - seconds)
		if plant.mortar_active_ready_at > sim.time:
			plant.mortar_active_ready_at = maxf(sim.time, plant.mortar_active_ready_at - seconds)
		if plant.toad_overclock_ready_at > sim.time:
			plant.toad_overclock_ready_at = maxf(sim.time, plant.toad_overclock_ready_at - seconds)
	if sim.unique_skill_ready_at > sim.time:
		sim.unique_skill_ready_at = maxf(sim.time, sim.unique_skill_ready_at - seconds)
	if sim.additions.bloom_skill_ready_at > sim.time:
		sim.additions.bloom_skill_ready_at = maxf(sim.time, sim.additions.bloom_skill_ready_at - seconds)
