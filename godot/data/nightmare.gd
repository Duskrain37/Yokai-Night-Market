## Nightmare factors are immutable per run. Levels are sanitized against stage eligibility.
extends RefCounted
const FACTORS = [
	{
		"id": "light_pack",
		"name": "行囊缄缚",
		"descriptions": [
			"本局最多携带 10 种草木。",
			"本局最多携带 8 种草木。"
		],
		"points": [
			1,
			3
		]
	},
	{
		"id": "price",
		"name": "香价腾烟",
		"descriptions": [
			"草木升阶所需的香火增加 50%。",
			"草木升阶所需的香火增加 100%。"
		],
		"points": [
			1,
			2
		]
	},
	{
		"id": "curfew",
		"name": "夜禁封市",
		"descriptions": [
			"从一大波恶客的提示出现起，5 秒内不能种植草木或给草木升阶。"
		],
		"points": [
			1
		]
	},
	{
		"id": "swarm",
		"name": "百鬼叩市",
		"descriptions": [
			"恶客数量和气血在当前难度的基础上各增加 10%。",
			"恶客数量和气血在当前难度的基础上各增加 20%。",
			"恶客数量和气血在当前难度的基础上各增加 40%。"
		],
		"points": [
			1,
			2,
			3
		]
	},
	{
		"id": "early",
		"name": "阴客抢更",
		"descriptions": [
			"包含中阶和高阶恶客的阵容提前 1 大波出现。",
			"包含中阶和高阶恶客的阵容提前 2 大波出现。"
		],
		"points": [
			1,
			2
		]
	},
	{
		"id": "dim",
		"name": "残灯锁香",
		"descriptions": [
			"每次获得香火时，过去 10 秒内计入的香火总量最多为 1000。超出的部分会消失。",
			"每次获得香火时，过去 10 秒内计入的香火总量最多为 750。超出的部分会消失。"
		],
		"points": [
			1,
			2
		]
	},
	{
		"id": "loss",
		"name": "草木薄命",
		"descriptions": [
			"守到天亮前，累计损失 30 株草木便立即失守。无尽模式中只统计损失。",
			"守到天亮前，累计损失 20 株草木便立即失守。无尽模式中只统计损失。"
		],
		"points": [
			1,
			3
		]
	},
	{
		"id": "seeds",
		"name": "一席难求",
		"descriptions": [
			"场上最多同时有 30 株草木。每片夜莲、每个龟甲罩都算一株。",
			"场上最多同时有 25 株草木。每片夜莲、每个龟甲罩都算一株。",
			"场上最多同时有 20 株草木。每片夜莲、每个龟甲罩都算一株。"
		],
		"points": [
			1,
			2,
			3
		]
	},
	{
		"id": "unguarded",
		"name": "神龛蒙尘",
		"descriptions": [
			"第一位门神显灵后会照常赶走撞门的恶客。其余门神会随即退场。",
			"开战时，每一行都没有门神守护。"
		],
		"points": [
			1,
			2
		]
	},
	{
		"id": "no_capstone",
		"name": "天门闭锁",
		"descriptions": [
			"所有草木的进化路线都只能升到二阶。"
		],
		"points": [
			3
		]
	},
	{
		"id": "one_path",
		"name": "独修一途",
		"descriptions": [
			"每株草木一旦选定进化路线，便只能沿这条路线继续升阶。"
		],
		"points": [
			2
		]
	},
	{
		"id": "boss_power",
		"name": "凶首开煞",
		"descriptions": [
			"恶首的最大气血和小招施放频率各提高 50%。",
			"恶首的最大气血和小招施放频率各提高 100%。"
		],
		"points": [
			1,
			2
		],
		"boss_only": true
	},
	{
		"id": "twins",
		"name": "双煞同临",
		"descriptions": [
			"最后一大波同时迎来两位同种恶首。在鬼市深处，每次恶首战都适用。"
		],
		"points": [
			2
		],
		"boss_only": true
	},
	{
		"id": "rush",
		"name": "长夜催魂",
		"descriptions": [
			"每拨普通攻势和恶首援军按计划到来的间隔缩短 25%。"
		],
		"points": [
			1
		]
	},
	{
		"id": "no_ash",
		"name": "灰契封炉",
		"descriptions": [
			"本局不能携带「灰烬」草木。若已选中，请在开战前取下。"
		],
		"points": [
			1
		]
	},
	{"id":"cloud_silence","name":"云中绝香","map":"sky","descriptions":["浮台没入云中时，台上的产能草木也会暂停行动。不夜灯尊点亮二境后可以恢复它们的产能。"],"points":[1]},
	{"id":"cloud_immediate","name":"云渡抢更","map":"sky","descriptions":["浮台在开战时便开始升降，原有的 70 秒准备时间随之取消。"],"points":[1]},
	{"id":"troupe_fervor","name":"红绫催客","map":"theatre","descriptions":["恶客在引路途中受到的伤害减少 75%。催场时，斜巷里的普通恶客以两倍速度前进。"],"points":[1]},
	{"id":"troupe_encore","name":"急锣连场","map":"theatre","descriptions":["戏班会在两次常规出场之间再发动一次能力，原定间隔缩短 50%。"],"points":[1]},
	{"id":"lamp_ward","name":"灯下藏煞","map":"ghostmarket","descriptions":["每盏亮起的市灯都会护住对应的两行，使这两行的普通恶客受到的伤害减少 20%。"],"points":[1]},
	{"id":"lamp_crowd","name":"三灯赶市","map":"ghostmarket","descriptions":["每三次开市中的最后一次，三盏市灯会一起亮起。亮灯时，参与分流的恶客每来两名就多一名，数量约为原来的 1.5 倍。它们轮流从六行进场，每行约分到原有客流的 25%。"],"points":[2]}
]
const INFO = """初月 · 月色尚浅。恶客数量和气血都是常夜的 0.8 倍，适合初到夜市的守夜人。

常夜 · 恶客按各夜原定的阵容和气血来袭。

沉夜 · 夜色渐浓。恶客数量和气血都是常夜的 1.1 倍。

噩梦 · 百鬼叩门。恶客数量和气血都是常夜的 1.2 倍，备战时还可以添加噩梦因子。

红星与金星
通关得到第一颗金星。本局通关且最多惊动一次门神，再得一颗。本局通关且从未惊动门神，就能拿满三颗金星。在噩梦难度下通关，还能另得第四颗红星。惊动门神也可以获得红星。游戏会分别保存每颗已获得的星。

噩梦因子
每项因子都标有分值。有多个等级的因子，按选中的等级计分。带因子通关后，红星旁会留下朱印并显示最高因子总分，本次挑战的因子组合也会记入徽章。因子在开战时锁定。

残灯锁香。每次增加香火时，都会先算过去 10 秒内已经增加了多少，超出上限的部分会消失。
夜禁封市。从一大波恶客的提示出现起，5 秒内不能种植草木或给草木升阶。
草木薄命。草木被摧毁、被铲除或耗尽后退场，都计入损失。夜莲和龟甲罩也各算一株。龟甲罩被拆除、被击碎或随罩住的草木一起退场时，也算一次损失。
独修一途。每株草木各自选择一条进化路线，选定后沿该路线升阶。
香价腾烟。只有普通升阶的香火费用会增加。
神龛蒙尘。因子撤去的门神不计入显灵次数。
行囊缄缚。按所选等级，最多携带 10 种或 8 种草木。请在开战前取下超出的牌。

训练、教学和使用作弊的战斗无法获得噩梦红星或挑战徽章。"""
static func loadout_limit(raw: Dictionary) -> int:
	return [12,10,8][clampi(int(raw.get("light_pack",0)),0,2)]

static func has_boss(level: Dictionary) -> bool:
	return String(level.get("boss_id",""))!="" or not Array(level.get("boss_checkpoints",[])).is_empty()
static func eligible(factor: Dictionary, level: Dictionary) -> bool:
	return (not factor.get("boss_only",false) or has_boss(level)) and (not factor.has("map") or factor.map == level.get("map",""))

static func selected_names(raw: Dictionary) -> PackedStringArray:
	var names := PackedStringArray()
	for factor in FACTORS:
		if int(raw.get(factor.id, 0)) > 0:
			names.append("「%s」" % factor.name)
	return names

static func ineligibility_reason(factor: Dictionary, level: Dictionary) -> String:
	if bool(factor.get("boss_only", false)) and not has_boss(level):
		return "这一夜没有关底恶首。"
	if factor.has("map") and factor.map != level.get("map", ""):
		for day in Content.DAYS:
			if day.map == factor.map:
				return "仅在%s生效。" % day.sub
	return ""

static func inactive_copy(raw: Dictionary, level: Dictionary, difficulty: String) -> String:
	if difficulty != "nightmare":
		var names := selected_names(raw)
		if names.is_empty():
			return ""
		return "噩梦因子只在噩梦难度生效。%s已保留，切回噩梦后可继续使用适用的因子。" % "、".join(names)
	var lines := PackedStringArray()
	for factor in FACTORS:
		if int(raw.get(factor.id, 0)) > 0 and not eligible(factor, level):
			lines.append("「%s」未启用。%s" % [factor.name, ineligibility_reason(factor, level)])
	if lines.is_empty():
		return ""
	lines.append("这些选择已保留，回到适用的关卡时会再次生效。")
	return "\n".join(lines)

static func sanitize(raw: Dictionary, level: Dictionary) -> Dictionary:
	var result := {}
	for f in FACTORS:
		if not eligible(f,level):continue
		var tier := clampi(int(raw.get(f.id,0)),0,f.points.size())
		if tier>0:result[f.id]=tier
	return result
static func points(raw: Dictionary) -> int:
	var total := 0
	for f in FACTORS:
		var tier := clampi(int(raw.get(f.id,0)),0,f.points.size())
		if tier>0:total+=int(f.points[tier-1])
	return total
static func flags(progress: Dictionary, id: int) -> Array:
	var raw: Array = Dictionary(progress.get("star_flags",{})).get(str(id),[])
	if raw.size()==4:return raw.duplicate()
	var legacy := clampi(int(Dictionary(progress.get("stars",{})).get(str(id),0)),0,3)
	return [legacy>=1,legacy>=2,legacy>=3,false]
static func record(progress: Dictionary,id: int,earned: Array,factors: Dictionary) -> void:
	var saved := flags(progress,id)
	for i in 4:saved[i]=bool(saved[i]) or bool(earned[i])
	var all_flags: Dictionary=progress.get("star_flags",{})
	all_flags[str(id)]=saved;progress.star_flags=all_flags
	var legacy: Dictionary=progress.get("stars",{})
	legacy[str(id)]=int(saved[0])+int(saved[1])+int(saved[2]);progress.stars=legacy
	if earned[3] and points(factors)>0:
		var badges: Dictionary=progress.get("nightmare_badges",{})
		var entry: Dictionary=badges.get(str(id),{"best":0,"builds":[]})
		entry.best=maxi(int(entry.best),points(factors))
		var signature := JSON.stringify(factors, "",true)
		if not entry.builds.has(signature):entry.builds.append(signature)
		badges[str(id)]=entry;progress.nightmare_badges=badges

static func allows_plant(type: String, raw: Dictionary) -> bool:
	return int(raw.get("no_ash",0))<=0 or String(Content.PLANTS.get(type,{}).get("role",""))!="灰烬"

static func danger_band(points_count: int) -> int:
	return 3 if points_count>=15 else 2 if points_count>=10 else 1 if points_count>=5 else 0
