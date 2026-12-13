extends RefCounted

const Terrain = preload("res://scripts/endless_shop_terrain.gd")


static func run(check: Callable) -> void:
	_fireline(check)
	_charter(check)
	_stele(check)
	_island(check)
	_cavern(check)
	_sky(check)
	_theatre(check)
	_lamps(check)


static func fresh(week: int, night := 0) -> Sim:
	var sim := Sim.new()
	sim.setup(Content.get_level(Content.level_id_for(week, night)), ["shooter", "lily", "wall"], "normal", 101)
	sim.endless_active = true
	sim.endless_wave = 8
	sim.endless_cleared_waves = 8
	sim.endless_boss_kills = 2
	sim.endless_shop.k = 2
	sim.time = 20.0
	return sim


static func restore(sim: Sim) -> Sim:
	var copy := Sim.new()
	copy.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
	return copy


static func _fireline(check: Callable) -> void:
	var sim := fresh(1)
	sim.endless_wave = 7
	check.call("地图奇货在第八波前不入池", not Terrain.eligible(sim, "street_fireline"))
	sim.endless_wave = 8
	check.call("第八波后只出现本地图奇货", Terrain.eligible(sim, "street_fireline") and not Terrain.eligible(sim, "market_charter"))
	Terrain.apply(sim, "street_fireline", {})
	check.call("火栏随后四波有效，生效中不重复出售",
		int(sim.endless_shop.until.street_fireline) == 12 and not Terrain.eligible(sim, "street_fireline"))
	sim.endless_wave = 9
	var guest := sim.spawn_zombie("ghost", 0, {"x": Terrain.FIRELINE_X + 10.0})
	guest.max_hp = 20000.0
	sim.update_zombies(.01)
	guest.pos.x = Terrain.FIRELINE_X - 1.0
	sim.update_zombies(.01)
	check.call("恶客越过火栏后获得四秒灼烧和独立易伤", guest.burn_dps == 220.0 and guest.burn_t > 3.9
		and is_equal_approx(guest.vuln, .15) and guest.shop_fireline_state == 2)
	var saved := restore(sim)
	check.call("火栏与已触发状态可读档", Terrain.active(saved, "street_fireline")
		and saved.zombies[0].shop_fireline_state == 2)
	saved.endless_wave = 13
	saved.endless_cleared_waves = 12
	check.call("四波后到期，可重新购买", not Terrain.active(saved, "street_fireline")
		and Terrain.eligible(saved, "street_fireline"))
	var special := Sim.new()
	special.setup(Content.get_level(Content.SPECIAL_ID), ["shooter"], "normal", 101)
	special.endless_active = true
	special.endless_wave = 8
	check.call("鬼市深处采用夜市街货池", Terrain.eligible(special, "street_fireline"))


static func _charter(check: Callable) -> void:
	var sim := fresh(2)
	Terrain.apply(sim, "market_charter", {})
	check.call("包船立即搬走现存货垛", not sim.shore.state.cargo.is_empty()
		and sim.shore.state.cargo.all(func(cargo): return cargo.removed and sim.tile_at(cargo.col, cargo.row).kind == "land"))
	sim.endless_wave = 9
	sim.shore.state.next_cargo = true
	sim.shore.on_batch(39)
	var boat: Dictionary = sim.shore.state.boats[0]
	var guest := sim.spawn_zombie("ghost", int(boat.row), {"x": Geo.BOARD_X + 7.1 * Geo.CELL_W})
	var before_x: float = guest.pos.x
	var before_sun: float = sim.sun
	for i in 3:
		sim.time = float(boat.until) if i != 1 else sim.time + .02
		sim.shore.tick()
	check.call("满香船即使泊位附近有恶客也卸香并撞退一名恶客",
		not bool(boat.cargo) and int(boat.reward) == 800 and sim.sun == before_sun + 800.0
			and is_equal_approx(guest.pos.x - before_x, 1.2 * Geo.CELL_W))


static func _stele(check: Callable) -> void:
	var sim := fresh(3)
	sim.shore.state.flow = -1
	Terrain.apply(sim, "water_stele", {})
	sim.endless_wave = 9
	sim.shore.on_batch(40)
	check.call("镇水玄碑关闭换流", float(sim.shore.state.flow_at) < 0 and int(sim.shore.state.flow) == 0)
	var col := -1
	for candidate in Geo.COLS:
		if sim.can_place_at("lily", candidate, 1).ok:
			col = candidate
			break
	var lily := sim.place_free("lily", col, 1)
	var plant := sim.place_free("wall", col, 1)
	var guest := sim.spawn_zombie("oar-barge", 1, {"x": plant.pos.x + 20.0})
	guest.water_entered = true
	var hp: float = plant.hp
	check.call("暗河水路恶客统一减速四分之一", is_equal_approx(sim.shore.speed(guest), .75))
	sim._step_barge(guest, .03)
	check.call("阴舟第一次撞击被击沉，夜莲与主体无损", guest.dying and guest.split_done and is_equal_approx(plant.hp, hp)
		and lily.hp == lily.max_hp)
	check.call("同一朵夜莲同波只挡一次", not Terrain.barge_protected(sim, plant))
	sim.endless_wave = 10
	check.call("下一波重新获得夜莲防撞", Terrain.barge_protected(sim, plant))
	sim.endless_wave = 13
	sim.shore.tick()
	check.call("玄碑到期后恢复原有水流方向", int(sim.shore.state.flow) == -1 and not sim.shore.state.has("stele_previous_flow"))


static func _island(check: Callable) -> void:
	var sim := fresh(4)
	Terrain.apply(sim, "island_tide_ward", {})
	var cleared: Dictionary = sim.endless_shop.terrain.cleared_rocks
	check.call("平滩令清除全部落石且永久登记", not cleared.is_empty()
		and cleared.keys().all(func(key): var cell := Terrain.decode_cell(key); return sim.tile_at(cell.x, cell.y).kind == "land"))
	sim.endless_wave = 9
	sim.shore.state.wet = false
	var plant := sim.place_free("wall", 7, 2)
	sim.shore.state.wet = true
	var hp: float = plant.hp
	sim.update_plants(.5)
	check.call("涨潮时未铺夜莲的草木照常行动，且保留泡水画面",
		sim.plant_on_stage(plant) and sim.plant_water_depth(plant) > .9 and plant.hp == hp)
	var loaded := restore(sim)
	var flooded_plant := loaded.main_plant_at(7, 2)
	check.call("孤灯屿读档仍保留改地形与潮水保护", flooded_plant != null and loaded.plant_on_stage(flooded_plant)
		and cleared.keys().all(func(key): var cell := Terrain.decode_cell(key); return loaded.tile_at(cell.x, cell.y).kind == "land"))
	loaded.endless_wave = 13
	loaded.update_plants(.5)
	check.call("到期恢复每秒一百点泡水伤害", hp - flooded_plant.hp == 50.0)


static func _cavern(check: Callable) -> void:
	var sim := fresh(5)
	var bridge: Dictionary = sim.shore.state.bridges[0]
	bridge.intact = false
	sim.shore.sync_tiles()
	var key := Terrain.encode_cell(int(bridge.col), int(bridge.row))
	check.call("玄石可选已塌桥与坑洞", Terrain.choices(sim, "cavern_fill_pit").any(func(choice): return choice.key == key))
	Terrain.apply(sim, "cavern_fill_pit", {"target": key})
	sim._create_crater(int(bridge.col), int(bridge.row))
	var loaded := restore(sim)
	check.call("填满后可种，禁止重塌，读档也不会还原为断桥",
		loaded.can_place_at("wall", int(bridge.col), int(bridge.row)).ok
			and not loaded.shore.state.bridges.any(func(other): return other.col == bridge.col and other.row == bridge.row))
	Terrain.apply(sim, "cavern_heavy_gate", {})
	sim.endless_wave = 9
	check.call("重闸仍需玩家点击", sim.shore.click(Vector2i(8, 0)))
	var guest := sim.spawn_zombie("ghost", 0, {"x": Geo.BOARD_X + 7.0 * Geo.CELL_W})
	var previous_x: float = guest.pos.x
	check.call("石闸冷却十五秒，落闸十秒", sim.shore.state.gate_ready == sim.time + 15.0
		and sim.shore.state.gate_until == sim.time + 10.0)
	sim.time += 10.0
	sim.shore.tick()
	check.call("抬闸瞬间震退并减速三秒", is_equal_approx(guest.pos.x - previous_x, .8 * Geo.CELL_W)
		and is_equal_approx(guest.slow_amount, .35) and is_equal_approx(guest.slow_t, 3.0))


static func _sky(check: Callable) -> void:
	var sim := fresh(6)
	sim.chapter.sync_platforms()
	var choice: Dictionary = Terrain.choices(sim, "sky_skywalk")[0]
	Terrain.apply(sim, "sky_skywalk", {"target": choice.key})
	var cell := Terrain.decode_cell(String(choice.key).get_slice("|", 0))
	var fixed := sim.place_free("wall", cell.x, cell.y)
	var original := fixed.pos
	sim.time = 74.0
	sim.chapter.sync_platforms()
	var picked := sim.chapter.pick_cell(Geo.screen_cell_center(cell.x, cell.y, sim.rows))
	check.call("悬石格不移动、不下沉，仍可点击和读档种植",
		fixed.cloud_group < 0 and fixed.pos == original and picked == cell
			and restore(sim).main_plant_at(cell.x, cell.y) != null)
	sim = fresh(6)
	var plant := sim.place_free("shooter", 2, 0)
	Terrain.apply(sim, "sky_cloud_cable", {})
	sim.endless_wave = 9
	sim.time = 75.0
	sim.chapter.sync_platforms()
	sim.update_plants(.01)
	check.call("云下草木恢复出手，攻速减半", sim.plant_on_stage(plant) and not sim.chapter.deck_exposed(plant)
		and is_equal_approx(plant.attack_rate(), .5))
	sim.lantern_realm_tier = 2
	sim.update_plants(.01)
	check.call("灯尊二境下云索草木恢复全速", is_equal_approx(plant.shop_cloud_attack_scale, 1.0))


static func _theatre(check: Callable) -> void:
	var sim := fresh(7)
	var choice: Dictionary = Terrain.choices(sim, "theatre_balcony")[0]
	var cell := Terrain.decode_cell(choice.key)
	check.call("默认斜巷禁止种植", not sim.can_place_at("wall", cell.x, cell.y).ok)
	Terrain.apply(sim, "theatre_balcony", {"target": choice.key})
	check.call("雅座只解锁选中格，读档后路权保持", restore(sim).can_place_at("wall", cell.x, cell.y).ok
		and not sim.can_place_at("wall", 13 - cell.x, cell.y).ok)
	var balcony := sim.place_free("wall", cell.x, cell.y)
	var passer := sim.spawn_zombie("ghost", cell.y, {"x": balcony.pos.x + 20.0})
	passer.scene_route_active = true
	check.call("正在借道的恶客经过雅座时不被草木拦住", sim.eat_target(passer) == null)
	Terrain.apply(sim, "theatre_charter", {})
	sim.endless_wave = 9
	sim.chapter.event_mode = "haste"
	sim.chapter.event_start = sim.time - 8.0
	var guest := sim.spawn_zombie("ghost", 0, {"x": Geo.BOARD_X + 7.0 * Geo.CELL_W})
	check.call("包场取消加速和引路减伤", not sim.chapter.haste_applies(guest)
		and sim.chapter.haste_multiplier(guest) == 1.0 and sim.chapter.route_damage_multiplier() == 1.0)


static func _lamps(check: Callable) -> void:
	var sim := fresh(8, 4)
	sim.difficulty = "nightmare"
	sim.nightmare_factors["lamp_crowd"] = 1
	sim.chapter.market_count = 2
	Terrain.apply(sim, "market_pick_lamps", {"target": 2})
	sim.endless_wave = 9
	sim.chapter.begin_market(0)
	check.call("掌灯选定行组覆盖随机灯组", sim.chapter.market_pair == 2 and not sim.chapter.market_all
		and int(restore(sim).endless_shop.targets.market_pick_lamps) == 2)
	sim.endless_wave = 13
	sim.chapter.market_count = 5
	sim.chapter.begin_market(1)
	check.call("掌灯到期后恢复三灯赶市因子的开市规则", sim.chapter.market_pair == 1 and sim.chapter.market_all)
