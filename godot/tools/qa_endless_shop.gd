extends SceneTree

const Shop = preload("res://data/endless_shop.gd")
const CombatItemsQA = preload("res://tools/endless_shop_buffs_checks.gd")
const TerrainItemsQA = preload("res://tools/endless_shop_terrain_checks.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _game(cards: Array, factors: Dictionary = {}) -> Sim:
	var level := Content.get_level(5).duplicate(true)
	level.nightmare_factors = factors
	var sim := Sim.new()
	sim.setup(level, cards, "normal" if factors.is_empty() else "nightmare", 1642)
	sim.sun = 250000
	return sim


func _settle_boss(sim: Sim, wave: int) -> void:
	sim.endless_wave = wave
	sim._finish_endless_boss()


func _stock(sim: Sim, ids: Array) -> void:
	sim.endless_shop.shelves = ids.duplicate()
	sim.endless_shop.sold = [false, false, false]


func _run() -> void:
	_check_rounds()
	_check_rolls()
	_check_cards()
	CombatItemsQA.run(check)
	TerrainItemsQA.run(check)
	print("ENDLESS SHOP %d CHECKS, %d FAILURES" % [checks, failures])
	quit(int(failures != 0))


func _check_rounds() -> void:
	var sim := _game(["shooter", "lantern", "cat"])
	check("常规关卡没有黑市或黑市存档", not sim.open_endless_shop() and not sim.serialize().has("endless_shop"))
	check("主线存档可以读回正常卡组", _load_sim(sim).cards.size() == 3 and not _load_sim(sim).endless_shop_open())
	check("进入无尽时只有开局备战", sim.enter_endless(true) and not sim.endless_shop_open())
	sim.endless_wave = 3
	check("第三大波没有黑市", not sim.open_endless_shop())
	var clock := sim.time
	var budget: float = sim.sun
	var plant := sim.place_free("shooter", 2, 2)
	plant.skill_ready_at = clock + 30.0
	_settle_boss(sim, 4)
	check("第 4 大波击退恶首后开启黑市", sim.endless_shop_open() and int(sim.endless_shop.k) == 1)
	check("礼香和技能冷却减半先结算", is_equal_approx(sim.sun, budget + 750.0) and is_equal_approx(plant.skill_ready_at, clock + 15.0))
	var shelf: Array = sim.endless_shop.shelves.duplicate()
	for step in 600:
		sim.tick(DT)
	check("浏览十秒时战斗和待购货架保持原样", sim.time == clock and sim.endless_shop.shelves == shelf and not sim.summon_next_wave())
	for cost in [450, 900, 1800, 3600, 7200, 7200]:
		var previous: float = sim.sun
		check("刷新费用 %d 正确扣减" % cost, sim.endless_shop_refresh_cost() == cost and sim.roll_endless_shop() and sim.sun == previous - cost)
	var same := _load_sim(sim)
	check("店内存档还原三格待购货与次数", same.endless_shop_open() and same.endless_shop.shelves == sim.endless_shop.shelves and int(same.endless_shop.r) == 6)
	check("读档不会改下一批货", same.roll_endless_shop() and sim.roll_endless_shop() and same.endless_shop.shelves == sim.endless_shop.shelves)
	sim.sun = 0
	check("无香火时不能换货但仍能闭市", not sim.roll_endless_shop() and sim.close_endless_shop())
	check("闭市才得到完整的 8 秒整备", is_equal_approx(sim.endless_rest_until - sim.time, 8.0) and sim.endless_can_summon())
	for step in 479:
		sim.tick(DT)
	check("倒计时未走完不自动推进", sim.endless_wave == 4)
	for step in 3:
		sim.tick(DT)
	check("倒计时归零后进入第 5 大波", sim.endless_wave == 5)
	_settle_boss(sim, 8)
	check("第 8 大波开市会把刷新次数重置", sim.endless_shop_open() and int(sim.endless_shop.r) == 0 and sim.endless_shop_refresh_cost() == 600)


func _check_rolls() -> void:
	var sim := _game(["shooter", "lantern", "cat"])
	sim.enter_endless(true)
	_settle_boss(sim, 4)
	var generator := RandomNumberGenerator.new()
	generator.seed = 183217
	var legal := true
	for draw in 200:
		var result := Shop.draw_shelf(sim, generator)
		legal = legal and result.size() == 3 and not result.has("") and result.size() == _unique_count(result)
		for id in result:
			legal = legal and int(Shop.ITEMS[id].tier) < 3 and not Shop.ITEMS[id].has("map")
	check("第一轮 200 批，3 格不重样且禁契不会提前出现", legal)
	var nightmare := _game(["shooter", "cat", "lantern"], {"unguarded": 2, "one_path": 1, "no_ash": 1})
	nightmare.enter_endless(true)
	_settle_boss(nightmare, 8)
	var tiered := nightmare.place_free("shooter", 0, 1)
	tiered.upgrades[1] = 3
	check("地图与因子禁项退池", not Shop.eligible(nightmare, "cavern_fill_pit") and not Shop.eligible(nightmare, "restore_guardian") and not Shop.eligible(nightmare, "dual_capstone"))
	check("夜市街第 8 波起可抽长明火栏", Shop.eligible(nightmare, "street_fireline"))
	var limited := _game(["shooter"])
	limited.enter_endless(true)
	_settle_boss(limited, 16)
	limited.endless_shop.counts.cd_rush_pact = 1
	limited.endless_shop.counts.extra_slot = 2
	limited.endless_shop.paper_decoys = 4
	check("买断、卡位上限和纸符持有上限退池", not Shop.eligible(limited, "cd_rush_pact") and not Shop.eligible(limited, "extra_slot") and not Shop.eligible(limited, "paper_decoy"))


func _check_cards() -> void:
	var sim := _game(Content.PLANT_ORDER.slice(0, 12))
	sim.enter_endless(true)
	_settle_boss(sim, 8)
	sim.sun = 250000
	var prior := sim.place_free(String(sim.cards[0].id), 0, 0)
	var original := String(sim.cards[0].id)
	_stock(sim, ["swap_card", "extra_slot", "armor_reforge"])
	var first_choice = sim.endless_shop_choices(0, {"remove": original})[0].key
	check("取消或无效目标时不扣香火", not sim.buy_endless_item(0) and not sim.buy_endless_item(0, {"remove": "?", "target": first_choice}) and sim.sun == 250000.0)
	check("换牌时旧草木留场，新牌立即可用", sim.buy_endless_item(0, {"remove": original, "target": first_choice}) and sim.main_plant_at(0, 0) == prior and sim.cards[0].id == first_choice and sim.cards[0].cd == 0.0)
	var option = sim.endless_shop_choices(1)[0].key
	check("同批继续购买至 13 卡并保留售罄格", sim.buy_endless_item(1, {"target": option}) and sim.cards.size() == 13 and sim.endless_shop.sold == [true, true, false])
	check("同一货位不能再次扣款", not sim.buy_endless_item(1, {"target": option}))
	check("第三件也可买下", sim.buy_endless_item(2) and sim.endless_shop.sold == [true, true, true])
	_stock(sim, ["extra_slot", "", ""])
	option = sim.endless_shop_choices(0)[0].key
	check("第二个额外卡位可扩到 14 卡", sim.buy_endless_item(0, {"target": option}) and sim.cards.size() == 14)
	sim.cards.back().cd = 3.25
	var same := _load_sim(sim)
	check("读档还原 14 卡、最后一张冷却、已售罄和额外卡位", same.cards.size() == 14 and same.cards.back().id == option and same.cards.back().cd == 3.25 and same.endless_shop.sold[0] and int(same.endless_shop.extra_slots) == 2)
	var strict := _game(Content.PLANT_ORDER.slice(0, 12), {"light_pack": 2, "no_ash": 1})
	strict.enter_endless(true)
	_settle_boss(strict, 8)
	_stock(strict, ["extra_slot", "", ""])
	strict.sun = 100000
	check("行囊缄缚从 8 扩为 9，仍禁用灰烬卡", strict.cards.size() == 8 and not strict.buy_endless_item(0, {"target": "bomb"}) and strict.buy_endless_item(0, {"target": strict.endless_shop_choices(0)[0].key}) and strict.cards.size() == 9)


func _load_sim(sim: Sim) -> Sim:
	var snapshot = JSON.parse_string(JSON.stringify(sim.serialize()))
	var restored := Sim.new()
	restored.restore(snapshot)
	return restored


func _unique_count(items: Array) -> int:
	var unique := {}
	for item in items:
		unique[item] = true
	return unique.size()
