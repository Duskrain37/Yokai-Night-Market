extends RefCounted

const Rules = preload("res://data/ultimates.gd")


static func run(check: Callable) -> void:
	_production(check)
	_realms(check)
	_ground_speed(check)
	_map_exceptions(check)
	_oil_save(check)
	_dawn(check)


static func _make(week := 1, difficulty := "normal", factors := {}) -> Sim:
	var sim := Sim.new()
	var level := Content.get_level(Content.level_id_for(week, 4)).duplicate(true)
	level.nightmare_factors = factors
	sim.setup(level, ["shooter", "lantern", "lily"], difficulty, 445)
	return sim


static func _copy(sim: Sim) -> Sim:
	var copy := Sim.new()
	copy.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
	return copy


static func _lantern(sim: Sim, col := 0, row := 2, power := 100) -> Sim.Plant:
	var plant := sim.place_free("ultimate-lantern", col, row)
	plant.ultimate_power = power
	return plant


static func _production(check: Callable) -> void:
	for pair in [[40, 400], [70, 550], [100, 700]]:
		var sim := _make()
		sim.auto_collect = false
		var plant := _lantern(sim, 0, 2, pair[0])
		var start: int = sim.sun
		sim.update_plants(4.75)
		check.call(sim.orbs.is_empty(), "不夜灯尊愿能%d 未满五秒不产香" % int(pair[0]))
		sim.update_plants(0.25)
		check.call(plant.max_hp == 2200.0 and sim.orbs.size() == 1 and int(sim.orbs[0].value) == int(pair[1])
			and sim.shots.is_empty() and not sim.plant_can_attack(plant) and not sim.plant_projectile(plant),
			"不夜灯尊愿能%d 每五秒产%d香火且无弹幕" % pair)
		sim.update_orbs(0.25)
		var loaded := _copy(sim)
		loaded.update_orbs(0.25)
		check.call(loaded.sun == start + int(pair[1]), "神火香珠进度读档，手动收集模式仍自动收取")
		var blazing := sim.place_free("torch", 1, 2)
		blazing.upgrades[2] = 3
		sim.refresh_plant_buffs()
		check.call(plant.production_haste > 0.0 and sim.lantern_interval(plant) < 5.0
			and sim.lantern_value(plant) > int(pair[1]), "灯尊继承通用生产加速和产量增益")
		var candle := sim.place_free("lantern", 2, 2)
		candle.upgrades[3] = 3
		sim.refresh_plant_buffs()
		check.call(plant.buff_damage == 0.0, "普通红灯笼的同排光环不影响灯尊")
	check.call(not "ultimate-lantern" in Content.PLANT_ORDER, "不夜灯尊只从终极进化获得")
	for expected in [[40, 65, 7, 500, 12], [55, 62, 8, 450, 11], [70, 58, 9, 375, 9], [85, 54, 10, 325, 8], [100, 50, 11, 250, 6]]:
		var power := int(expected[0])
		check.call(Rules.lantern_dawn_cooldown(power) == expected[1] and Rules.lantern_dawn_duration(power) == expected[2]
			and Rules.lantern_save_cost(power) == expected[3] and Rules.lantern_save_cooldown(power) == expected[4],
			"愿能%d 的主动冷却、日照时长与买命费用和冷却按阶梯取整" % power)


static func _realms(check: Callable) -> void:
	var sim := _make()
	sim.sun = 1999
	var plant := _lantern(sim)
	var ally := sim.place_free("shooter", 1, 1)
	sim.refresh_plant_buffs()
	check.call(sim.lantern_realm_tier == 1 and is_equal_approx(ally.buff_damage, 0.35)
		and "不夜灯尊" in sim.plant_bonus_sources[ally.uid], "一境全图伤害加成来自独立来源")
	sim.sun = 2000
	sim.update_lantern_realm(0.0)
	ally.hp = 100.0
	sim.update_lantern_realm(0.49)
	check.call(sim.lantern_realm_tier == 2 and ally.hp == 100.0, "满2000香立升二境，半秒前未回血")
	sim.update_lantern_realm(0.51)
	check.call(ally.hp == 115.0, "二境每半秒回复7.5，全图每秒回复15")
	sim.time = 3.0
	sim.sun = 5000
	sim.update_lantern_realm(0.0)
	sim.refresh_plant_buffs()
	var rear := sim.spawn_zombie("mountain", 0, {"x": 400.0})
	var far := sim.spawn_zombie("mountain", 4, {"x": 1250.0})
	check.call(sim.lantern_realm_tier == 3 and sim.lantern_realm_changed_at == 3.0
		and is_equal_approx(ally.haste, 0.30), "满5000香立升三境，加成和境变时间正确")
	check.call(is_equal_approx(sim.guest_attribute_factor(rear, "speed"), 0.8)
		and is_equal_approx(sim.guest_attribute_factor(far, "speed"), 0.8), "三境压制不受列数和行数限制")
	sim.sun = 4900
	sim.update_lantern_realm(7.9)
	check.call(sim.lantern_realm_tier == 3 and is_equal_approx(sim.lantern_below_3_t, 7.9),
		"低于5000香7.9秒仍留在三境")
	sim.sun = 5000
	sim.update_lantern_realm(0.0)
	check.call(sim.lantern_realm_tier == 3 and sim.lantern_below_3_t == 0.0
		and sim.lantern_realm_changed_at == 3.0, "补气达门槛清空宽限，境界特效时间不闪")
	sim.sun = 4900
	sim.update_lantern_realm(8.05)
	check.call(sim.lantern_realm_tier == 2 and sim.lantern_below_3_t == 0.0, "连续低于5000香满八秒降到二境")
	sim.sun = 5000
	sim.update_lantern_realm(0.0)
	sim.sun = 100
	sim.update_lantern_realm(8.05)
	check.call(sim.lantern_realm_tier == 1, "同时低于两道门槛满八秒直接降到一境")
	sim.sun = 5000
	sim.update_lantern_realm(0.0)
	sim.sun = 4900
	sim.update_lantern_realm(5.0)
	sim.sun = 100
	sim.update_lantern_realm(3.05)
	check.call(sim.lantern_realm_tier == 2 and is_equal_approx(sim.lantern_below_2_t, 3.05),
		"分别跌破门槛时先降二境并保留下一级计时")
	var loaded := _copy(sim)
	loaded.update_lantern_realm(4.9)
	check.call(loaded.lantern_realm_tier == 2, "降境宽限读档后不中断")
	loaded.update_lantern_realm(0.06)
	check.call(loaded.lantern_realm_tier == 1, "二境宽限累计满八秒继续降一境")
	sim.kill_plant(plant)
	check.call(sim.lantern_realm_tier == 0 and sim.lantern_below_2_t == 0.0 and sim.lantern_below_3_t == 0.0,
		"灯尊阵亡立即撤去全图境界")


static func _ground_speed(check: Callable) -> void:
	for trial in [[500, false, 1.0], [6000, false, .8], [500, true, .65], [6000, true, .52]]:
		var sim := _make()
		var lantern := _lantern(sim)
		sim.sun = int(trial[0])
		sim.update_lantern_realm(0.0)
		if trial[1]:
			sim._cast_lantern_dawn(lantern)
		var guest := sim.spawn_zombie("straw", 2, {"x": 900.0})
		var origin := guest.pos.x
		for _i in range(60):
			sim.tick(1.0 / 60.0)
		var expected := float(trial[2])
		check.call(is_equal_approx(sim.guest_attribute_factor(guest, "speed"), expected)
			and absf(origin - guest.pos.x - guest.speed * expected) < .008,
			"地面恶客实际走速为原速的%d%%，与状态倍率一致" % roundi(expected * 100.0))


static func _map_exceptions(check: Callable) -> void:
	var sky := _make(6, "nightmare", {"cloud_silence": 1})
	sky.sun = 1500
	_lantern(sky, 7, 0)
	var banyan := sky.place_free("year-banyan", 0, 0)
	banyan.upgrades[2] = 3
	var shooter := sky.place_free("shooter", 1, 0)
	shooter.upgrades[3] = 3
	sky.spawn_zombie("ghost", 0)
	sky.time = 75.0
	shooter.skill_ready_at = 79.0
	sky.update_plants(1.0)
	check.call(not sky.chapter.deck_exposed(banyan) and not sky.plant_on_stage(banyan) and banyan.timer == 0.0,
		"云下静息下，一境不开启云下生产")
	sky.sun = 2000
	sky.update_lantern_realm(0.0)
	sky.time += 1.0
	sky.update_plants(1.0)
	check.call(sky.plant_on_stage(banyan) and banyan.timer > 0.0 and sky.shots.is_empty()
		and int(sky.active_skill_status(shooter).left) == 3 and not sky.active_skill_status(shooter).ready,
		"二境云下继续产香、技能剩余时间递减，下层仍不能出手")
	var hp: float = banyan.hp
	sky.damage_plant(banyan, 1000.0)
	check.call(banyan.hp == hp, "二境云下生产不改变云台防受击约束")
	var ghostmarket := _make(8)
	ghostmarket.sun = 2000
	_lantern(ghostmarket, 1, 0)
	var lit := ghostmarket.place_free("shooter", 2, 2)
	var unlit := ghostmarket.place_free("shooter", 2, 4)
	ghostmarket.chapter.begin_market(1)
	ghostmarket.time = 8.0
	ghostmarket.chapter.event_start = 0.0
	ghostmarket.refresh_plant_buffs()
	check.call(is_equal_approx(lit.haste, 0.30) and unlit.haste == 0.0
		and "夜市如昼 · 亮灯" in ghostmarket.plant_bonus_sources[lit.uid], "二境只给第八周亮灯行加30%攻速")
	ghostmarket.chapter.market_all = true
	ghostmarket.refresh_plant_buffs()
	check.call(is_equal_approx(unlit.haste, 0.30), "噩梦三灯齐照时所有行享受亮灯增益")


static func _oil_save(check: Callable) -> void:
	var sim := _make()
	sim.sun = 3000
	var lantern := _lantern(sim)
	var ally := sim.place_free("shooter", 1, 2)
	ally.hp = 10.0
	sim.damage_plant(ally, 1200.0)
	check.call(not ally.dead and ally.hp == ally.max_hp * 0.5 and ally.lantern_invuln_until == 2.5
		and sim.sun == 2750 and sim.lantern_wave_saves == 1 and sim.lantern_save_ready_at == 6.0,
		"满愿能买命首付250香，回半血、金罩2.5秒、基础冷却6秒")
	var loaded := _copy(sim)
	var saved_ally := loaded.main_plant_at(1, 2)
	loaded.damage_plant(saved_ally, 2300.0)
	check.call(saved_ally.hp == ally.hp and saved_ally.lantern_invuln_until == 2.5
		and loaded.lantern_wave_saves == 1 and loaded.lantern_save_ready_at == 6.0,
		"金罩无敌与买命冷却读档后继续生效")
	sim.time = 6.0
	ally.hp = 10.0
	sim.damage_plant(ally, 1200.0)
	check.call(sim.sun == 2250 and sim.lantern_wave_saves == 2, "同一大波第二次买命费用翻一倍")
	sim.queue_wave(sim.level.waves[3], 3)
	check.call(sim.lantern_wave_saves == 0 and sim.lantern_save_ready_at == 12.0,
		"新大波重置费用阶梯并保留全场冷却")
	sim.time = 12.0
	ally.hp = 10.0
	ally.wish = 40.0
	ally.wish_t = 5.0
	sim.damage_plant(ally, 30.0)
	check.call(ally.hp == 10.0 and sim.sun == 2250, "伞盾足以挡下时无需花香买命")
	lantern.sleep_until = 20.0
	sim.damage_plant(ally, 1200.0)
	check.call(ally.dead and sim.sun == 2250, "睡着的灯尊不能替别株买命")


static func _dawn(check: Callable) -> void:
	var sim := _make()
	sim.sun = 5000
	var lantern := _lantern(sim)
	var ally := sim.place_free("shooter", 1, 2)
	var price: int = sim.upgrade_status(ally, 1).cost
	var normal_price: int = sim.card_cost(0)
	var ultimate_price := int(sim.ultimate_status(ally).cost)
	sim.cards[0].cd = 7.0
	sim.spawn_queue.append({"t": 0.15, "row": 4, "type": "ghost", "wave_no": 8})
	var target := sim.spawn_zombie("bucket", 0, {"x": 1250.0})
	target.max_hp = 100000.0
	target.hp = 100000.0
	sim.apply_vulnerable(target, 10.0, 0.80, "灯尊专项")
	check.call(sim.activate_skill(lantern) and sim.dawn_until == 11.0 and lantern.skill_ready_at == 50.0
		and sim.cards[0].cd == 0.0 and sim.global_silence_until == 11.0 and target.silence_until == 11.0,
		"天明可无同行恶客施放，立即清卡冷却并全图沉默")
	check.call(sim.card_cost(0) == ceili(normal_price * 0.8)
		and int(sim.upgrade_status(ally, 1).cost) == ceili(price * 0.8)
		and int(sim.ultimate_status(ally).cost) == ultimate_price, "天明打折适用于种植与升阶，终极进化费用不变")
	var before_place: int = sim.sun
	check.call(sim.try_place_card(0, 2, 2, sim.cell_pos(2, 2))
		and sim.sun == before_place - ceili(normal_price * 0.8), "正常种植入口实际扣八折香火")
	var incense_before: int = sim.sun
	check.call(sim.try_upgrade(ally, 1, ally.pos).ok and sim.sun == incense_before - ceili(price * 0.8),
		"正常升阶入口实际扣八折香火")
	sim.tick(0.5)
	check.call(is_equal_approx(sim.wave_time_offset, 0.5) and sim.spawn_queue.size() == 1
		and is_equal_approx(float(sim.spawn_queue[0].t), 0.65), "天明冻结主线排程和已经排队的客人")
	check.call(is_equal_approx(target.hp, 99800.0) and target.armor == target.max_armor
		and is_equal_approx(sim.guest_attribute_factor(target, "speed"), 0.8 * 0.65),
		"半秒灼烧最多200且绕过护甲，晨光减速与三境相乘")
	check.call(sim.summon_next_wave(), "天明期间允许手动唤波")
	sim.tick(0.5)
	check.call(sim.zombies.size() > 1 and sim.spawn_queue.any(func(entry): return int(entry.wave_no) == 8),
		"手动新波正常出场，自动排队的旧波继续停住")
	var loaded := _copy(sim)
	check.call(is_equal_approx(loaded.dawn_until, 11.0) and is_equal_approx(loaded.dawn_burn_at, 1.5)
		and is_equal_approx(loaded.global_silence_until, 11.0) and is_equal_approx(loaded.wave_time_offset, 1.0),
		"天明持续、灼烧进度、沉默及波次补偿读档还原")
	loaded.time = loaded.dawn_until - 0.25
	loaded.tick(0.25)
	check.call(not loaded.is_dawn_active() and loaded.card_cost(0) == normal_price
		and is_equal_approx(loaded.wave_time_offset, 1.25), "天明到点恢复原价，最后一个时间步精确顺延")
	var endless := _make(1, "nightmare", {"twins": 1})
	endless.wave_index = endless.level.waves.size()
	endless.time = 500.0
	endless.enter_endless()
	endless.sun = 5000
	var source := _lantern(endless)
	endless.endless_wave = 4
	endless.endless_boss_waiting = true
	endless.endless_boss_wait_since = 496.0
	endless.endless_batch_at = 510.0
	endless.activate_skill(source)
	endless.tick(0.5)
	check.call(is_equal_approx(endless.endless_batch_at, 510.5) and is_equal_approx(endless.endless_boss_wait_since, 496.5),
		"天明同时冻结无尽小拨和恶首等待保底倒计时")
	endless.endless_boss_waiting = false
	endless.begin_boss("earth", endless.wave_index, true, true, 1)
	var members: Array = endless.active_bosses()
	var original_adds: float = members[0].adds_at
	var original_hp: float = members[0].hp
	for member in members:
		member.state = "idle"
	endless.tick(0.5)
	check.call(members.size() == 2 and members.all(func(member): return is_equal_approx(member.adds_at, original_adds + 0.5)),
		"双恶首的援军计时各停半秒，旧全局沉默不重复叠加停表")
	check.call(members.all(func(member): return is_equal_approx(member.hp, original_hp - minf(200.0, original_hp * 0.005))),
		"每轮每位恶首共享双行气血只结算一次晨光灼烧")
	members[0]._die()
	endless.lantern_wave_saves = 2
	members[1]._die()
	check.call(endless.lantern_wave_saves == 0, "击退双恶首后重置买命费用")
