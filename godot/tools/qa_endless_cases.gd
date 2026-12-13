extends RefCounted

const Records = preload("res://scripts/endless_records.gd")


static func run(check: Callable) -> void:
	_entry_and_growth(check)
	_encounters(check)
	_terrain_and_schedule(check)
	_empty_batch_delays(check)
	_queue_and_records(check)
	_best_formation(check)


static func _cleared(id: int, difficulty := "easy", factors := {}) -> Sim:
	var sim := Sim.new()
	var level := Content.get_level(id).duplicate(true)
	level.nightmare_factors = factors
	sim.setup(level, ["shooter", "lantern"], difficulty, 942)
	sim.time = 500.0
	sim.wave_index = level.waves.size()
	sim.special_bosses_completed = Array(level.get("boss_checkpoints", [])).size()
	return sim


static func _restore(sim: Sim) -> Sim:
	var copy := Sim.new()
	copy.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
	return copy


static func _entry_and_growth(check: Callable) -> void:
	var regular_bosses := {
		"street": "earth", "market": "paper", "water": "river", "island": "island",
		"cavern": "magistrate-full", "sky": "wind-warden", "theatre": "mask-master",
		"ghostmarket": "market-lamplord",
	}
	for level in Content.LEVELS:
		var sim := _cleared(int(level.id))
		check.call(sim.is_cleared() and sim.enter_endless() and not sim.is_cleared(),
			"关卡 %d 胜利可续守且无尽不触发主线结算" % int(level.id))
		check.call(Content.endless_boss(level, 1) == String(regular_bosses[level.map]),
			"关卡 %d 对应地图恶首" % int(level.id))
		var group := Content.build_endless_wave_group(level, 24, sim.rng)
		var legal := group.size() == 3 and bool(group[2].flag) and float(group[2].t) == 36.0
		for wave in group:
			for guest in wave.groups:
				var def: Dictionary = Content.ZOMBIES[String(guest[0])]
				legal = legal and (not bool(def.get("water_only", false)) or level.map in ["water", "island", "cavern"])
		check.call(legal, "关卡 %d 按需生成三拨且客种符合水陆条件" % int(level.id))
	var special := Content.get_level(Content.SPECIAL_ID)
	for i in Content.SPECIAL_BOSSES.size():
		check.call(Content.endless_boss(special, i + 1) == Content.SPECIAL_BOSSES[i]
			and Content.endless_boss(special, i + 9) == Content.SPECIAL_BOSSES[i],
			"鬼市深处第 %d 位恶首循环" % (i + 1))
	var sky := Content.get_level(Content.level_id_for(6, 4))
	check.call(is_equal_approx(Content.endless_terrain_factor(sky), 54.0 / 29.28),
		"云灯渡采用浮台稳态地形系数")
	for level in [Content.get_level(1), sky, special]:
		var threat := 5.0 if bool(level.get("special", false)) else float(level.threat)
		var base := sqrt(maxf(0.1, threat / Content.endless_terrain_factor(level)))
		for wave in [1, 4, 8, 12, 16, 20, 24]:
			var pressure := float({1: 1.05, 4: 1.35, 8: 2.07, 12: 2.07 * pow(1.13, 4),
				16: 2.07 * pow(1.13, 8), 20: 5.50 * pow(1.18, 4), 24: 5.50 * pow(1.18, 8)}[wave])
			var crowd := 1.0 + 1.4 * (1.0 - exp(-0.12 * wave))
			var catchup := lerpf(1.0, 1.8 / maxf(0.4, threat), minf(1.0, wave / 8.0)) if threat < 1.8 else 1.0
			var sim := _cleared(int(level.id))
			sim.enter_endless()
			sim.endless_wave = wave - 1
			sim._start_endless_wave()
			check.call(is_equal_approx(float(sim.count_mul), base * crowd)
				and is_equal_approx(float(sim.hp_mul), base * pressure * catchup / crowd)
				and is_equal_approx(sim.endless_pressure(), pressure),
				"关卡 %d 第 %d 波独立校对数量、耐久与总压力" % [int(level.id), wave])
	var sim := _cleared(1)
	var plant := sim.place_free("shooter", 1, 1)
	plant.upgrades[1] = 3
	plant.wish_a1 = 83
	plant.wish_a2 = 27
	plant.hp = 210
	plant.shell = 590
	sim.sun = 7251
	sim.kills = 230
	sim.cards[0].cd = 5.2
	sim.mowers[0].ready = false
	sim.enter_endless()
	check.call(sim.endless_wave == 0 and sim.endless_rest_until == 510.0 and sim.sun == 7251
		and sim.kills == 230 and sim.cards[0].cd == 5.2 and not sim.mowers[0].ready
		and sim.main_plant_at(1, 1) == plant and plant.tier(1) == 3 and plant.wish_total() == 110
		and plant.hp == 210 and plant.shell == 590, "初始十秒整备原样继承战场")
	var rested := _restore(sim)
	check.call(rested.endless_active and rested.endless_rest_until == 510.0
		and rested.main_plant_at(1, 1).wish_total() == 110 and not rested.mowers[0].ready,
		"初始整备读档延续愿力、香火与门神")
	check.call(sim.summon_next_wave() and sim.endless_wave == 1 and sim.endless_next_batch == 1
		and sim.endless_batch_at == 518.0, "唤波跳过整备并立即排入首拨")
	sim.summon_next_wave()
	sim.time = 501.0
	sim.summon_next_wave()
	sim.spawn_queue.clear()
	sim.update_waves()
	check.call(sim.endless_wave == 1, "清场时保留续拨的零点二秒")
	sim.time += Sim.EMPTY_BATCH_DELAY
	sim.update_waves()
	check.call(sim.endless_cleared_waves == 1 and sim.endless_wave == 2 and sim.endless_record_broken,
		"三拨放出后清场零点二秒推进，首次超过战绩时提醒")
	var old := _restore(_cleared(1))
	check.call(not old.endless_active and old.endless_wave == 0 and old.endless_current_waves.is_empty(),
		"缺少无尽字段的主线快照沿用旧状态")


static func _encounters(check: Callable) -> void:
	var sim := _cleared(1)
	sim.enter_endless()
	sim.endless_wave = 3
	var plant := sim.place_free("shooter", 1, 1)
	sim.summon_next_wave()
	sim.summon_next_wave()
	sim.summon_next_wave()
	sim.spawn_queue.clear()
	sim.spawn_zombie("ghost", 0)
	sim.update_waves()
	check.call(sim.endless_boss_waiting and sim.boss == null and not sim.endless_can_summon()
		and sim.endless_cleared_waves == 0, "第 4 波三拨放完进入恶首等待，暂时禁用唤波")
	var loaded_wait := _restore(sim)
	loaded_wait.time += 14.99
	loaded_wait.update_waves()
	check.call(loaded_wait.endless_boss_waiting and loaded_wait.boss == null,
		"恶首等待读档保留十五秒时钟")
	sim.time += 15.0
	sim.update_waves()
	check.call(sim.boss != null and sim.boss.id == "earth" and not sim.endless_boss_waiting
		and is_equal_approx(sim.boss.endless_hp_mul, 0.65), "十五秒后第一夜召唤弱关首轮地脉獾王")
	sim.time = sim.boss.combat_at
	var hp = plant.hp
	sim.boss._hurt_cell({"c": 6, "r": 1, "host_uid": plant.uid}, 99999.0)
	check.call(plant.hp == hp, "转移后的后排草木仍受一、二列保护")
	sim.mowers[0].ready = false
	sim.sun = 7000
	plant.skill_ready_at = sim.time + 20.0
	sim.boss._die()
	sim.update_waves()
	check.call(sim.endless_boss_kills == 1 and sim.endless_cleared_waves == 4 and sim.boss == null
		and sim.endless_rest_until == sim.time + 8.0 and sim.sun == 7750 and not sim.mowers[0].ready
		and plant.skill_ready_at == sim.time + 10.0, "击退恶首奖励礼香与冷却减半，整备八秒")
	var night := _cleared(Content.level_id_for(6, 4), "nightmare", {"twins": 1, "boss_power": 1})
	night.enter_endless()
	night.endless_wave = 15
	night._start_endless_wave()
	night.begin_boss("wind-warden", night.wave_index, true, true, 4)
	check.call(night.active_bosses().size() == 2, "噩梦双影无尽战保留两位恶首")
	for encounter in night.active_bosses():
		var relative_hp := 1.6 * pow(1.65, 2)
		var expected := float(encounter.config.max_hp) * 0.85 * 2.1 * float(night.difficulty_mult()["hp"]) * 1.5 * relative_hp
		check.call(is_equal_approx(encounter.max_hp, expected) and is_equal_approx(encounter.rate_scale, 1.5 * 1.24)
			and is_equal_approx(encounter.endless_dmg_mul, 1.3) and int(encounter.config.destruction_budget) == 8
			and encounter.config.protected_columns == [1, 2],
			"双影 %d 独立叠乘血量、出招频率、伤害与拆除预算" % int(encounter.encounter_slot))
	night.active_bosses()[0]._send_reinforcements()
	check.call(not night.spawn_queue.is_empty(), "恶首援军使用本大波客种排程")
	var restored := _restore(night)
	check.call(restored.endless_wave == 16 and restored.endless_current_waves.size() == 3
		and restored.active_bosses().size() == 2 and restored.boss.endless_round == 4
		and is_equal_approx(restored.boss.endless_rate_mul, 1.24)
		and restored.spawn_queue.size() == night.spawn_queue.size()
		and restored.rng.state == night.rng.state, "双影战中读档保留当前波次、援军、恶首倍率和随机状态")


static func _terrain_and_schedule(check: Callable) -> void:
	var first := _cleared(1, "nightmare", {"rush": 1, "early": 2})
	first.enter_endless()
	first.summon_next_wave()
	check.call(first.endless_batch_at == 513.5 and float(first.endless_current_waves[0].early_mass_scale) < 1.0,
		"长夜催魂缩短拨次间隔，阴客抢更提前阵容并保留预计耐久")
	first.time = 513.49
	first.update_waves()
	check.call(first.endless_next_batch == 1, "未到时刻不提前排入次拨")
	first.time = 513.5
	first.update_waves()
	var saved := _restore(first)
	check.call(saved.endless_next_batch == 2 and saved.endless_batch_at == 527.0
		and saved.endless_current_waves.size() == 3, "普通无尽波读档保留下一拨排程")
	saved.time = 527.0
	saved.update_waves()
	check.call(saved.endless_next_batch == 3 and saved.endless_wave == 1,
		"第三拨自动放出，等待实际放完后再开启下一波")
	saved.time = 540.5
	saved.update_waves()
	check.call(saved.endless_cleared_waves == 1 and saved.endless_wave == 2,
		"全组放完后按下一组时刻顺延，即使仍有普通恶客")
	for week in [7, 8]:
		var sim := _cleared(Content.level_id_for(week, 0))
		sim.enter_endless()
		sim.summon_next_wave()
		sim.chapter.tick(0.0)
		check.call(sim.chapter.event_group < sim.last_group, "第 %d 周未到旗帜拨时保持原场景" % week)
		sim.summon_next_wave()
		sim.summon_next_wave()
		sim.chapter.tick(0.0)
		check.call(sim.chapter.event_group == sim.last_group, "第 %d 周旗帜拨触发地图事件" % week)
	var cavern := _cleared(Content.level_id_for(5, 0))
	cavern.enter_endless()
	var groups := Content.wave_groups(cavern.level)
	for group in range(groups, groups + 4):
		for sub in Content.WAVES_PER_GROUP:
			cavern.shore.on_batch(group * Content.WAVES_PER_GROUP + sub)
	var fallen: Array = cavern.shore.state.bridges.filter(func(bridge): return not bool(bridge.intact))
	var timber: Array = cavern.spawn_queue.filter(func(entry): return bool(entry.get("shore_timber", false)))
	check.call(fallen.size() == 1 and timber.size() == 1, "五周无尽继续循环塌桥和旗帜拨送木")


static func _empty_batch_delays(check: Callable) -> void:
	var stage := Content.get_level(1)
	var sim := Sim.new()
	sim.setup(stage, ["shooter", "lantern"], "normal", 942)
	var step := 1.0 / 60.0
	sim.tick(step)
	check.call(sim.wave_index == 0 and sim._empty_batch_due_at < 0.0,
		"主线开局仍按关卡时刻放首拨")

	sim.wave_index = 1
	sim.time = 5.0
	var guest := sim.spawn_zombie("ghost", 2, {"x": 850.0})
	guest.burn_dps = 500000.0
	guest.burn_t = 1.0
	sim.tick(step)
	check.call(sim.active_zombies() == 0 and is_equal_approx(sim._empty_batch_due_at, sim.time + .2),
		"最后一位恶客在本帧被击退后开始计时")
	for _i in range(11):
		sim.tick(step)
	check.call(sim.wave_index == 1, "主线清场还差一帧满零点二秒时，下一拨未出场")
	var loaded := _restore(sim)
	loaded.tick(step)
	sim.tick(step)
	check.call(loaded.wave_index == 2 and sim.wave_index == 2
		and is_equal_approx(loaded.wave_time_offset, sim.wave_time_offset),
		"主线清场满零点二秒放出下拨，读档保留续拨时钟")

	sim = Sim.new()
	sim.setup(stage, ["shooter"], "normal", 942)
	sim.wave_index = 10
	guest = sim.spawn_zombie("ghost", 2, {"x": 850.0})
	sim.update_waves()
	check.call(sim.wave_index == 10 and sim._empty_batch_due_at < 0.0,
		"场上还有一位恶客时，不把未到排程的拨次提前")
	guest.dying = true
	guest.revive_at = sim.time + 3.0
	sim.time += 0.4
	sim.update_waves()
	check.call(sim.wave_index == 10 and sim._empty_batch_due_at < 0.0,
		"待复活的恶客仍计入场上余客")
	guest.revive_at = -1.0
	sim.spawn_queue.append({"t": sim.time + 3.0, "type": "ghost", "row": 2})
	sim.update_waves()
	check.call(sim.wave_index == 10 and sim._empty_batch_due_at < 0.0,
		"已排队的恶客还没出场时，续拨不开始计时")
	sim.spawn_queue.clear()
	sim.update_waves()
	sim.dawn_until = sim.time + 0.4
	sim.time += 0.4
	sim._advance_lantern_dawn(0.4)
	sim.update_waves()
	check.call(sim.wave_index == 10 and is_equal_approx(sim._empty_batch_due_at, sim.time + 0.2),
		"点亮天明结束后接着走完原有续拨计时")
	check.call(sim.summon_next_wave() and sim.wave_index == 11 and sim._empty_batch_due_at < 0.0,
		"玩家可以唤波，提前结束清场后的等待")

	sim = _cleared(1)
	sim.enter_endless()
	sim.summon_next_wave()
	sim.spawn_queue.clear()
	sim.update_waves()
	sim.time += .19
	sim.update_waves()
	check.call(sim.endless_wave == 1 and sim.endless_next_batch == 1,
		"无尽同一波内的两拨也遵守零点二秒的清场等待")
	sim.time += .01
	sim.update_waves()
	check.call(sim.endless_wave == 1 and sim.endless_next_batch == 2,
		"无尽同一波内清场计时满零点二秒后，提前排入下一拨")


static func _queue_and_records(check: Callable) -> void:
	var sim := _cleared(1)
	sim.enter_endless()
	sim.endless_wave = 23
	sim._start_endless_wave()
	for i in 90:
		sim.spawn_zombie("ghost", i % sim.rows)
	sim.spawn_queue = [{"t": sim.time, "type": "ghost", "row": 0}]
	sim._release_queued_zombies()
	check.call(sim.endless_spawn_paused and sim.spawn_queue.size() == 1 and sim._endless_live_guests() == 90,
		"九十恶客触发同屏软闸，保留未出场条目")
	for i in 4:
		sim.zombies[i].dead = true
	sim._release_queued_zombies()
	check.call(sim.spawn_queue.size() == 1 and sim._endless_live_guests() == 86, "软闸 86 名时仍保持排队")
	sim.zombies[4].dead = true
	var loaded := _restore(sim)
	loaded._release_queued_zombies()
	var guest: Sim.Zombie = loaded.zombies.back()
	check.call(loaded.spawn_queue.is_empty() and loaded._endless_live_guests() == 86
		and is_equal_approx(guest.endless_speed_mul, 1.15) and is_equal_approx(guest.endless_dps_mul, 1.30)
		and is_equal_approx(guest.max_hp, roundf(90.0 * float(loaded.hp_mul) * float(loaded.difficulty_mult().hp))),
		"低于闸值后读档依序放行，后期来客叠加血量、移动和啃食")
	for i in 312:
		sim.add_particle({"i": i})
	check.call(sim.particles.size() == 300 and int(sim.particles[0].i) == 12, "粒子硬上限保留最新三百条")
	var records: Dictionary = {"by_diff": {"easy": {"wins": 2}}, "cheated": {"": {"wins": 5}}}
	sim.endless_cleared_waves = 18
	sim.endless_boss_kills = 4
	sim.endless_ultimates["ultimate-shooter"] = 94
	sim.kills = 1420
	var report := Records.result(sim)
	check.call(Records.write(records, 1, "easy", report), "首场正式无尽进入对应关与难度")
	report.kills = 1000
	check.call(not Records.write(records, 1, "easy", report) and Records.write(records, 2, "easy", report)
		and int(records.endless_summary.easy.best_level_id) == 1, "波数、退散数相同时比较总击退，同关跑数仍累计")
	report.cheated = true
	report.waves = 50
	Records.write(records, 1, "easy", report)
	var loaded_records: Dictionary = JSON.parse_string(JSON.stringify(records))
	var normal := Records.entry(loaded_records, 1, "easy")
	var cheated := Records.entry(loaded_records, 1, "easy", true)
	check.call(int(normal.best_waves) == 18 and int(cheated.best_waves) == 50
		and int(normal.runs) == 2 and int(normal.best_kills) == 1420
		and int(normal.best_ultimates[0].power) == 94 and int(loaded_records.endless_summary.easy.total_boss_kills) == 12
		and int(loaded_records.by_diff.easy.wins) == 2 and int(loaded_records.cheated[""].wins) == 5,
		"正式无尽、作弊无尽及旧战绩可共同保存并读回")


static func _best_formation(check: Callable) -> void:
	var sim := _cleared(Content.level_id_for(3))
	var water_cell := Vector2i(-1, 1)
	for col in Geo.COLS:
		if sim.can_place_at("lily", col, water_cell.y).ok:
			water_cell.x = col
			break
	var lily := sim.place_free("lily", water_cell.x, water_cell.y)
	var host := sim.place_free("shooter", water_cell.x, water_cell.y)
	check.call(lily != null and host != null, "测试阵形含叠放的夜莲和草木")
	if lily == null or host == null:
		return
	host.upgrades[2] = 3
	sim.attach_shell(host)
	var records := {}
	var report := Records.result(sim)
	Records.write(records, sim.level_id, sim.difficulty, report, sim)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(records))
	var entry := Records.entry(restored, sim.level_id, sim.difficulty)
	var formation: Dictionary = entry.best_formation
	var plants: Array = formation.plants
	check.call(int(formation.rows) == sim.rows and plants.size() == 2
		and String(plants[0][2]) == "lily" and String(plants[1][2]) == "shooter"
		and int(plants[0][0]) == water_cell.x and int(plants[1][1]) == water_cell.y
		and int(plants[1][3]) == 2 and bool(plants[1][4]),
		"最佳阵形保存实际格子、夜莲、第三阶路线和龟甲罩")
	host.dead = true
	check.call(not Records.write(restored, sim.level_id, sim.difficulty, report, sim)
		and entry.best_formation == formation, "追平成绩不覆盖阵形")
	report.kills += 1
	check.call(Records.write(restored, sim.level_id, sim.difficulty, report, sim)
		and entry.best_formation.plants.size() == 1 and entry.best_formation.plants[0][2] == "lily",
		"刷新最佳成绩时只保存结算时存活的草木")
