extends RefCounted

const NightmareRules = preload("res://data/nightmare.gd")
const TerrainItems = preload("res://scripts/endless_shop_terrain.gd")
const CombatItems = preload("res://scripts/endless_shop_buffs.gd")
const RARITIES := ["common_spirit", "rare_oddity", "epic_relic", "forbidden_pact"]
const RARITY_NAMES := ["灵品", "奇货", "秘宝", "禁契"]
const RARITY_COLORS := [Color("#75caae"), Color("#e6bd72"), Color("#ef8c77"), Color("#e3cdad")]
const RARITY_WEIGHTS := [[55, 35, 10, 0], [35, 40, 20, 5], [20, 38, 30, 12], [12, 33, 35, 20]]
const SHELF_SIZE := 3
const ITEMS := {
	"armor_reforge": {"tier": 0, "name": "香甲重锻", "price": [1000, 300, 400],
		"copy": "回满场上草木的气血和已有龟甲罩的耐久。再随机给最多六株还没有龟甲罩的草木加罩。夜莲和灰烬草木不参与抽选。"},
	"wish_candles": {"tier": 0, "name": "引愿香烛", "price": [1200, 0, 400],
		"copy": "场上每株已经开始累积愿力的草木立刻获得 80 点实战愿力。"},
	"urgent_incense": {"tier": 1, "name": "万灵急催符", "price": [2000, 500, 800],
		"copy": "立刻清除场上草木的主动技能冷却和手里卡牌的冷却。下一大波开打后的 10 秒内，主动技能冷却按平时两倍的速度计算。"},
	"paper_decoy": {"tier": 1, "name": "替身纸符", "price": [2500, 600, 700],
		"copy": "补两张纸符，最多存四张。草木挨到致命一击时，纸符会在伞盾、龟甲罩之后出手。它会挡下伤害、解除沉睡和封禁，使这株草木恢复到至少一半气血，并保护它 2.5 秒。夜莲和灰烬草木用不了纸符。"},
	"restore_guardian": {"tier": 1, "name": "请神复归", "price": [2500, 0, 0], "selection": "target",
		"copy": "选一行，召回已经离开的门神。门神回到原位，可以再替这行挡一次。"},
	"frenzy_array": {"tier": 2, "name": "焚香狂飙阵", "price": [3500, 800, 0],
		"copy": "接下来四大波，法阵生效时每秒消耗 200 香火。能攻击的草木造成的伤害提高 25%，攻击速度提高 35%。五窍灵枢只提高伤害。香火少于 2800 时停阵，达到 3000 才重新开阵。"},
	"cd_rush_pact": {"tier": 3, "name": "燃香催阵契", "price": [10000, 1500, 0], "limit": 1,
		"copy": "这一局可花香火，结束一株草木正在等待的主动技能冷却。剩余时间越长，花费越高。同一大波每用一次，下一次的花费倍率就翻倍，最高 32 倍。新一大波开始或击退恶首后，次数归零。"},
	"swap_card": {"tier": 1, "name": "易阵换帖", "price": [2200, 0, 600], "selection": "swap",
		"copy": "选一张手里的卡，再选一张允许携带的新卡换进去。已经种下的草木留在场上，新卡可以立刻使用。"},
	"extra_slot": {"tier": 2, "name": "破格招贤帖", "price": [5500, 0, 5500], "limit": 2, "selection": "target",
		"copy": "给本局永久增添一个卡位，再选一张允许携带的新卡放进去。每局最多买两次，行囊缄缚生效时也可以增加卡位。"},
	"dual_capstone": {"tier": 2, "name": "破例双修契", "price": [6500, 0, 2500], "selection": "target",
		"copy": "选一株已有一条路升到三阶的普通草木。此后照常付香火逐阶学习，就能让它的另一条路也升到三阶。"},
	"taiji_cauldron": {"tier": 3, "name": "太极愿鼎", "price": [11000, 0, 3000], "limit": 3, "selection": "target",
		"copy": "选中一株终极草木，给它增加 15 点愿能，最高可到 115。每株只能用一次，每局最多买三次。"},
	"twin_ultimate": {"tier": 3, "name": "同宗并圣契", "price": [16000, 0, 4000], "limit": 3, "selection": "target",
		"copy": "在拥有终极形态的草木中选一种你已携带的草木。这一局它的终极形态最多可有两株。进化仍要凑齐三路、支付香火并献祭同种草木。"},
	"street_fireline": {"tier": 1, "map": "street", "name": "长明火栏", "price": [2500, 500, 0],
		"copy": "接下来四大波，在第八列与第九列之间点起火线。普通和大型恶客越过时会灼烧 4 秒，期间受到的伤害提高 15%。灼烧每秒的基础伤害为它最大气血的 1.5%，最多 220 点。"},
	"market_charter": {"tier": 1, "map": "market", "name": "满香包船", "price": [2600, 600, 0],
		"copy": "立刻清走余下的货垛。接下来四大波，靠岸的船都会送来香火，并把所在行最右边的普通恶客推回 1.2 格。"},
	"water_stele": {"tier": 1, "map": "water", "name": "镇水玄碑", "price": [2600, 600, 0],
		"copy": "接下来四大波，第二行和第四行的水流不再换向，水上的恶客移速降低 25%。每片夜莲每波能挡下一次五桨阴舟的冲撞，还会击沉它，护住自己和上方的草木。"},
	"island_tide_ward": {"tier": 1, "map": "island", "name": "破礁平滩令", "price": [2800, 500, 0],
		"copy": "第一次购买会永久清掉岛上的落石。每次购买后，接下来四大波里泡在潮水里的草木可以继续出手，也不会因泡水每秒损失 100 气血。"},
	"cavern_fill_pit": {"tier": 1, "map": "cavern", "name": "玄石填渊", "price": [3000, 0, 1200], "selection": "target",
		"copy": "选一处坑洞，永久填成可种草木的石台。原来有断桥的格子填好后，石台也会保留。"},
	"cavern_heavy_gate": {"tier": 0, "map": "cavern", "name": "重闸锁幽", "price": [1600, 400, 0],
		"copy": "接下来四大波，石闸每 15 秒可用一次，落下后能拦住恶客 10 秒。抬闸会击退这一行的普通恶客 0.8 格，并让它们慢 35%，持续 3 秒。"},
	"sky_cloud_cable": {"tier": 0, "map": "sky", "name": "定云金索", "price": [2000, 500, 0],
		"copy": "接下来四大波，浮台落下后，云里的草木仍能以一半攻击速度出手。不夜灯尊达到二境时，云里的草木可以全速出手。"},
	"sky_skywalk": {"tier": 2, "map": "sky", "name": "悬石连廊", "price": [6000, 0, 4000], "limit": 2, "selection": "target",
		"copy": "在左侧六列选两处空通道，把它们永久改成可种草木的石台。石台不会跟着云台升降或左右移动。"},
	"theatre_charter": {"tier": 1, "map": "theatre", "name": "包场点戏", "price": [2600, 600, 0],
		"copy": "接下来四大波，催场锣不再让恶客在斜巷里加速。恶客跟着戏班换行时，也不会再受到引路的减伤保护。"},
	"theatre_balcony": {"tier": 2, "map": "theatre", "name": "戏台雅座", "price": [6500, 0, 4500], "limit": 2, "selection": "target",
		"copy": "从第七列或第八列选一格，永久改成可以种草木的包厢。恶客仍能沿原来的斜巷借道。"},
	"market_pick_lamps": {"tier": 1, "map": "ghostmarket", "name": "掌灯易市", "price": [2800, 600, 0], "selection": "target",
		"copy": "选一盏市灯。接下来四大波，每次开市都只亮这一盏，让约一半的普通来客走灯下两行。三灯赶市在这四大波内也只亮这一盏。"},
}


static func initial_state() -> Dictionary:
	return {"open": false, "shelves": [], "sold": [], "k": 0, "r": 0, "rng_state": "",
		"counts": {}, "until": {}, "targets": {}, "terrain": {}, "extra_slots": 0,
		"paper_decoys": 0, "rush_wave_uses": 0, "unlocked_twin_ultimates": []}


static func refresh_cost(k: int, r: int) -> int:
	return (300 + 150 * k) * (1 << clampi(r, 0, 4))


static func price(id: String, k: int, n: int) -> int:
	if id == "restore_guardian":
		return 2500 * (1 << clampi(n, 0, 4))
	if id == "island_tide_ward" and n == 0:
		return 3500
	var costs: Array = ITEMS[id].price
	return int(costs[0]) + k * int(costs[1]) + n * int(costs[2])


static func effect_source(id: String):
	return TerrainItems if ITEMS[id].has("map") else CombatItems


static func eligible(sim, id: String) -> bool:
	if not sim.endless_active:
		return false
	var item: Dictionary = ITEMS[id]
	if item.has("limit") and int(sim.endless_shop.counts.get(id, 0)) >= int(item.limit):
		return false
	if item.has("map"):
		var map := "street" if bool(sim.level.get("special", false)) else String(sim.level.get("map", ""))
		if int(sim.endless_wave) < 8 or item.map != map:
			return false
	if id in ["swap_card", "extra_slot"]:
		return not available_cards(sim).is_empty() and (id != "swap_card" or not sim.cards.is_empty())
	return effect_source(id).eligible(sim, id)


static func available_cards(sim) -> Array:
	var carried: Array = sim.cards.map(func(card): return card.id)
	return Content.PLANT_ORDER.filter(func(id):
		return not carried.has(id) and not Content.PLANTS[id].get("is_ultimate", false) and (
			NightmareRules.allows_plant(id, sim.nightmare_factors)))


static func choices(sim, id: String, payload: Dictionary) -> Array:
	if id == "swap_card" and not payload.has("remove"):
		return sim.cards.map(func(card): return {"key": card.id, "label": str(card.def.name)})
	if id in ["swap_card", "extra_slot"]:
		return available_cards(sim).map(func(type): return {"key": type, "label": str(Content.PLANTS[type].name)})
	if not ITEMS[id].has("selection"):
		return []
	return effect_source(id).choices(sim, id)


static func draw_shelf(sim, generator: RandomNumberGenerator) -> Array:
	var weights: Array = RARITY_WEIGHTS[clampi(int(sim.endless_shop.k) - 1, 0, 3)]
	var pools := [[], [], [], []]
	for id: String in ITEMS:
		var tier: int = ITEMS[id].tier
		if weights[tier] > 0 and eligible(sim, id):
			pools[tier].append(id)
	var shelf: Array = []
	for index in SHELF_SIZE:
		var tier := _roll_tier(pools, weights, generator)
		if tier < 0:
			shelf.append("")
			continue
		var entries: Array = pools[tier]
		var item_weights := PackedFloat32Array()
		for id in entries:
			item_weights.append(2.5 if id == "restore_guardian" else (1.6 if ITEMS[id].has("map") else 1.0))
		var choice := generator.rand_weighted(item_weights)
		shelf.append(entries.pop_at(choice))
	return shelf


static func _roll_tier(pools: Array, weights: Array, generator: RandomNumberGenerator) -> int:
	var ideal := generator.rand_weighted(PackedFloat32Array(weights))
	for distance in pools.size():
		var nearby := PackedFloat32Array()
		for tier in pools.size():
			nearby.append(float(weights[tier]) if abs(tier - ideal) == distance and not pools[tier].is_empty() else 0.0)
		if nearby.count(0.0) != pools.size():
			return generator.rand_weighted(nearby)
	return -1
