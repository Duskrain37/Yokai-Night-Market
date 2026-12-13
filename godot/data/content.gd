## 内容表：《妖怪夜市》全部草木、恶客、三天地图与十五夜。
##
## 数值来源：v0.2.4 的 www/src/content.js（草木/恶客/天数/关卡/波次），2026-11-01
## 起以 reviews/2026-11-01/妖怪夜市v0.3.0_数值表_修订v2.docx 的进化表为准
## （升阶树在 data/upgrades.gd，白板与本表第 0 档必须一致，rules_check 会盯）。
## 图鉴文案由数据推导，避免手抄数值走样。
class_name Content
extends RefCounted

const COLS = 9

const PLANT_ORDER: Array[String] = [
	"lantern", "shooter", "wall", "bomb", "bell", "censer", "umbrella", "lion",
	"mushroom", "cat", "shell", "lobber", "torch", "star", "needle", "judge",
	"lily", "kelp", "gust", "firework", "squash", "dragon",
	"ruin-cap", "sky-kite", "wish-till", "cash-pod", "ember-cicada", "herb-gourd", "reed-chime", "soul-casket", "year-banyan", "sky-mortar",
	"root-palanquin", "watch-bloom", "vow-toad", "five-brew", "blank-orchid",
]

const ZOMBIE_ORDER: Array[String] = [
	"ghost", "tongue", "straw", "paper", "stonehat", "bucket",
	"vault", "mourner", "sedan", "artisan", "ironjudge", "mountain", "bride",
	"returner", "matchmaker", "phaseguard", "tamer", "shieldguard", "reedboat", "dreambell",
	"flinch", "wave-herald", "formless", "reed-shot", "sky-wick", "shield-envoy", "oar-barge",
	"incense-thief", "sky-ferry", "mist-hat", "cloud-porter", "gong-imp", "curtain-effigy", "wick-pilgrim", "lantern-judge",
	"freight-yokel", "river-fisher", "reef-haunter", "timber-bearer",
]

const TIERS = {
	"l": {"label": "低阶", "short": "低", "color": "#7f9d7a"},
	"m": {"label": "中阶", "short": "中", "color": "#c99a4a"},
	"h": {"label": "高阶", "short": "高", "color": "#b5493e"},
}

# ── 草木 ────────────────────────────────────────────────────────────────────
# cost 香火 / cooldown 冷却秒 / hp 耐久 / sprite_h 立绘高度基准（像素，1600×900 画布）
const PLANTS = {
	"ultimate-cat": {
		"name": "焚夜九尾",
		"role": "终极追魂",
		"cost": 2000,
		"cooldown": 0,
		"hp": 1600,
		"sprite_h": 128,
		"no_upgrade": true,
		"is_ultimate": true,
		"ultimate_origin": "cat",
		"tint": "#ff733d",
	},
	"five-brew":{"name":"五味酿","role":"特殊","cost":175,"cooldown":15,"hp":300,"sprite_h":93,"tint":"#bd854e","five_brew":true},
	"blank-orchid":{"name":"留白兰","role":"射弹","cost":200,"cooldown":16,"hp":300,"sprite_h":93,"tint":"#9ab7a0","blank_orchid":true},
	"root-palanquin": {"name":"迁根轿","role":"灰烬","cost":75,"cooldown":35,"hp":1,"sprite_h":92,"ash":true,"no_upgrade":true,"transplant":true,"tint":"#8b9d68"},
	"watch-bloom": {"name":"更筹花","role":"辅助","cost":175,"cooldown":20,"hp":300,"sprite_h":96,"watch_bloom":true,"tint":"#c0a56e"},
	"vow-toad": {"name":"金契金蟾","role":"射弹","cost":200,"cooldown":12,"hp":300,"sprite_h":92,"vow_toad":true,"tint":"#b19b59"},
	"ultimate-shooter": {
		"name": "万应司命",
		"role": "终极射弹",
		"cost": 2000,
		"cooldown": 0,
		"hp": 1500,
		"sprite_h": 128,
		"no_upgrade": true,
		"is_ultimate": true,
		"ultimate_origin": "shooter",
		"shot": {"interval": 0.7, "damage": 25.0, "speed": 1040.0},
		"tint": "#d95b38",
	},
	"ultimate-lantern": {
		"name": "不夜灯尊", "role": "终极产能", "cost": 2000, "cooldown": 0,
		"hp": 2200, "sprite_h": 132, "no_upgrade": true, "is_ultimate": true,
		"ultimate_origin": "lantern", "produce": {"interval": 5.0, "first": 5.0, "value": 400},
		"tint": "#ffae42",
	},
	"ultimate-ember": {
		"name": "曜夜金蝉",
		"role": "终极追魂",
		"cost": 2000,
		"cooldown": 0,
		"hp": 1550,
		"sprite_h": 128,
		"no_upgrade": true,
		"is_ultimate": true,
		"ultimate_origin": "ember-cicada",
		"tint": "#ff8a3d",
	},
	"ultimate-mortar": {
		"name": "鸣霄神炮",
		"role": "终极群攻",
		"cost": 2000,
		"cooldown": 0,
		"hp": 1800,
		"sprite_h": 134,
		"no_upgrade": true,
		"is_ultimate": true,
		"ultimate_origin": "sky-mortar",
		"tint": "#d98448",
	},
	"year-banyan": {
		"name": "岁灯榕",
		"role": "产能",
		"cost": 125,
		"cooldown": 9,
		"hp": 300,
		"sprite_h": 88,
		"growth_tree": true,
		"produce": {
			"interval": 10.0,
			"first": 3.0,
			"value": 50
		},
		"tint": "#b9a05f"
	},
	"sky-mortar": {
		"name": "镇霄炮",
		"role": "群攻",
		"cost": 350,
		"cooldown": 18,
		"hp": 400,
		"sprite_h": 110,
		"sky_mortar": true,
		"tint": "#ae7951"
	},
	"reed-chime": {
		"name": "篁音簇",
		"role": "群攻",
		"cost": 175,
		"cooldown": 10,
		"hp": 320,
		"sprite_h": 104,
		"reed_chime": true,
		"tint": "#9a9b62"
	},
	"soul-casket": {
		"name": "五窍灵枢",
		"role": "辅助",
		"cost": 125,
		"cooldown": 12,
		"hp": 400,
		"sprite_h": 92,
		"collector": true,
		"tint": "#b59457"
	},
	"lantern": {
		"name": "红灯笼",
		"role": "产能",
		"cost": 50,
		"cooldown": 5,
		"hp": 300,
		"sprite_h": 92,
		"produce": {
			"interval": 8.0,
			"first": 5.0,
			"value": 25
		},
		"tint": "#e8563a"
	},
	"shooter": {
		"name": "签筒",
		"role": "射弹",
		"cost": 100,
		"cooldown": 5,
		"hp": 300,
		"sprite_h": 106,
		"shot": {
			"interval": 1.4,
			"damage": 20.0,
			"speed": 520.0
		},
		"tint": "#d8b06a"
	},
	"wall": {
		"name": "石磨",
		"role": "防御",
		"cost": 50,
		"cooldown": 18,
		"hp": 3000,
		"sprite_h": 108,
		"tint": "#a8a294"
	},
	"bomb": {
		"name": "爆竹",
		"role": "灰烬",
		"cost": 150,
		"cooldown": 30,
		"hp": 300,
		"sprite_h": 86,
		"bomb": {
			"fuse": 1.2,
			"radius": 150.0,
			"damage": 1800.0
		},
		"tint": "#e04832"
	},
	"bell": {
		"name": "铜铃",
		"role": "辅助",
		"cost": 125,
		"cooldown": 12,
		"hp": 300,
		"sprite_h": 96,
		"pulse": {
			"interval": 2.5,
			"slow": 0.25,
			"slow_duration": 1.5
		},
		"tint": "#d8ab4c"
	},
	"censer": {
		"name": "香炉",
		"role": "群攻",
		"cost": 150,
		"cooldown": 8,
		"hp": 340,
		"sprite_h": 90,
		"censer": {
			"interval": 2.5,
			"radius": 156.0,
			"damage": 50.0
		},
		"tint": "#a4845c"
	},
	"umbrella": {
		"name": "纸伞",
		"role": "近战",
		"cost": 150,
		"cooldown": 12,
		"hp": 900,
		"sprite_h": 112,
		"chomp": {
			"reach": 74.0,
			"chew": 6.0,
			"chew_speed": 0.0,
			"large_damage": 40.0,
			"large_interval": 2.0
		},
		"tint": "#cc5a4c"
	},
	"lion": {
		"name": "醒狮",
		"role": "近战",
		"cost": 200,
		"cooldown": 10,
		"hp": 1200,
		"sprite_h": 104,
		"melee": {
			"reach": 110.0,
			"interval": 1.5,
			"damage": 50.0,
			"knock_cells": 0.2
		},
		"tint": "#e0553a"
	},
	"mushroom": {
		"name": "坟头菇",
		"role": "灰烬",
		"cost": 25,
		"cooldown": 20,
		"hp": 300,
		"sprite_h": 86,
		"mine": {
			"arm": 14.0,
			"damage": 1800.0
		},
		"tint": "#93a468"
	},
	"cat": {
		"name": "狐尾灯",
		"role": "追魂",
		"cost": 250,
		"cooldown": 8,
		"hp": 300,
		"sprite_h": 100,
		"homing": {
			"interval": 1.6,
			"damage": 24.0,
			"speed": 300.0,
			"count": 1
		},
		"tint": "#e8a24e"
	},
	"shell": {
		"name": "龟甲罩",
		"role": "防御",
		"cost": 100,
		"cooldown": 18,
		"hp": 1400,
		"sprite_h": 104,
		"attach": true,
		"tint": "#86966f"
	},
	"lobber": {
		"name": "汤圆仔",
		"role": "抛弹",
		"cost": 100,
		"cooldown": 7,
		"hp": 300,
		"sprite_h": 94,
		"lob": {
			"interval": 2.3,
			"damage": 40.0,
			"flight": 0.9
		},
		"tint": "#e8d6ac"
	},
	"torch": {
		"name": "炭火盆",
		"role": "辅助",
		"cost": 150,
		"cooldown": 12,
		"hp": 300,
		"sprite_h": 86,
		"torch": {
			"buff": 0.5
		},
		"tint": "#e87440"
	},
	"star": {
		"name": "五路巡灯",
		"role": "射弹",
		"cost": 175,
		"cooldown": 9,
		"hp": 300,
		"sprite_h": 100,
		"star": {
			"interval": 1.4,
			"damage": 28.0,
			"dirs": 5
		},
		"tint": "#e8c25c"
	},
	"needle": {
		"name": "透骨针",
		"role": "射弹",
		"cost": 125,
		"cooldown": 8,
		"hp": 300,
		"sprite_h": 92,
		"needle": {
			"interval": 1.6,
			"damage": 24,
			"speed": 720.0
		},
		"tint": "#e4dcc4"
	},
	"judge": {
		"name": "钟馗像",
		"role": "辅助",
		"cost": 125,
		"cooldown": 10,
		"hp": 900,
		"sprite_h": 106,
		"judge": {
			"interval": 1.6,
			"damage": 38.0,
			"speed": 530.0
		},
		"tint": "#c4503a"
	},
	"gust": {
		"name": "归风扇",
		"role": "灰烬",
		"cost": 175,
		"cooldown": 46,
		"hp": 320,
		"sprite_h": 94,
		"ash": true,
		"no_upgrade": true,
		"gust": {
			"fuse": 0.6
		},
		"tint": "#649f99"
	},
	"firework": {
		"name": "烟花童",
		"role": "抛弹",
		"cost": 275,
		"cooldown": 10,
		"hp": 320,
		"sprite_h": 100,
		"firework": true,
		"tint": "#c77941"
	},
	"squash": {
		"name": "镇煞瓜",
		"role": "灰烬",
		"cost": 75,
		"cooldown": 30,
		"hp": 300,
		"sprite_h": 88,
		"ash": true,
		"no_upgrade": true,
		"squash": true,
		"tint": "#91a46b"
	},
	"dragon": {
		"name": "龙首铳",
		"role": "群攻",
		"cost": 350,
		"cooldown": 10,
		"hp": 450,
		"sprite_h": 102,
		"dragon": true,
		"tint": "#b08d54"
	},
	"lily": {
		"name": "夜莲",
		"role": "辅助",
		"cost": 25,
		"cooldown": 5,
		"hp": 260,
		"sprite_h": 56,
		"lily": true,
		"water_only": true,
		"no_upgrade": true,
		"tint": "#5fa08c"
	},
	"herb-gourd": {
		"name": "回春葫",
		"role": "辅助",
		"cost": 175,
		"cooldown": 22,
		"hp": 300,
		"sprite_h": 100,
		"healer": true,
		"tint": "#719e85"
	},
	"ruin-cap": {
		"name": "劫火芝",
		"role": "灰烬",
		"cost": 275,
		"cooldown": 56,
		"hp": 300,
		"sprite_h": 108,
		"ash": true,
		"no_upgrade": true,
		"ruin": {
			"fuse": 1.1,
			"reach": 2,
			"damage": 1800
		},
		"tint": "#8b638c"
	},
	"sky-kite": {
		"name": "逐云鸢",
		"role": "抛弹",
		"cost": 225,
		"cooldown": 8,
		"hp": 300,
		"sprite_h": 105,
		"kite": {
			"interval": 1.3
		},
		"tint": "#60958c"
	},
	"wish-till": {
		"name": "清账匣",
		"role": "产能",
		"cost": 75,
		"cooldown": 16,
		"hp": 300,
		"sprite_h": 92,
		"till": true,
		"tint": "#a18452"
	},
	"cash-pod": {
		"name": "铜钱荚",
		"role": "产能",
		"cost": 0,
		"cooldown": 26,
		"hp": 400,
		"sprite_h": 78,
		"ash": true,
		"no_upgrade": true,
		"cash_pod": true,
		"tint": "#a35336"
	},
	"ember-cicada": {
		"name": "烬翼蝉",
		"role": "追魂",
		"cost": 275,
		"cooldown": 10,
		"hp": 320,
		"sprite_h": 105,
		"ember": true,
		"tint": "#b9673e"
	},
	"kelp": {
		"name": "缠魂藻",
		"role": "灰烬",
		"cost": 50,
		"cooldown": 20,
		"hp": 300,
		"sprite_h": 104,
		"water_only": true,
		"no_upgrade": true,
		"ash": true,
		"tangle": {
			"range": 120.0
		},
		"tint": "#4d8570"
	}
}

const ZOMBIES = {
	"freight-yokel":{"name":"挑担客","kind":"低阶 · 抄货垛","tier":"l","min_week":2,"hp":215,"speed":22,"dps":48,"sprite_h":102,"death":"ghost"},
	"river-fisher":{"name":"牵葫客","kind":"中阶 · 水路","tier":"m","min_week":3,"hp":510,"speed":24,"dps":55,"sprite_h":106,"water_only":true,"death":"ghost"},
	"reef-haunter":{"name":"背罟鬼","kind":"高阶 · 水陆","tier":"h","min_week":4,"hp":1210,"speed":19,"dps":86,"sprite_h":124,"death":"ghost"},
	"timber-bearer":{"name":"衔木客","kind":"低阶 · 携木","tier":"l","min_week":5,"hp":265,"speed":18,"dps":42,"sprite_h":112,"death":"ghost"},
	"mist-hat":{"name":"蓑雾客","kind":"初阶 · 防灼","tier":"l","home_week":6,"hp":230,"speed":21,"dps":45,"sprite_h":93,"death":"ghost"},
	"cloud-porter":{"name":"踏云役","kind":"中阶 · 借升台","tier":"m","home_week":6,"hp":525,"speed":20,"dps":60,"sprite_h":108,"death":"ghost"},
	"gong-imp":{"name":"碎锣童","kind":"初阶 · 催步","tier":"l","home_week":7,"hp":200,"speed":23,"dps":48,"sprite_h":83,"death":"ghost"},
	"curtain-effigy":{"name":"提幕傀","kind":"高阶 · 追引路","tier":"h","home_week":7,"hp":1050,"speed":19,"dps":80,"sprite_h":124,"death":"ghost"},
	"wick-pilgrim":{"name":"循灯纸客","kind":"中阶 · 借灯火","tier":"m","home_week":8,"hp":510,"speed":22,"dps":62,"sprite_h":103,"death":"ghost"},
	"lantern-judge":{"name":"裂灯判客","kind":"高阶 · 一次挡重击","tier":"h","home_week":8,"hp":970,"speed":19,"dps":86,"sprite_h":122,"death":"ghost"},
	"incense-thief":{"name":"盗烬客","kind":"窃香","tier":"m","hp":380,"armor":0,"speed":13,"dps":55,"sprite_h":111,"death":"ghost","incense_thief":true},
	"sky-ferry":{"name":"浮灯轿夫","kind":"空运","tier":"h","hp":480,"armor":1500,"armor_type":"sky-basket","armor_name":"浮灯轿架","speed":23,"armor_speed":1.5,"dps":70,"sprite_h":128,"death":"ghost","flying_tool":true,"air_ferry":true},
	"sky-wick":{"name":"纸鸢鬼","kind":"飞行","tier":"m","hp":280,"armor":260,"armor_type":"kite-wing","armor_name":"纸鸢翼","speed":20,"armor_speed":1.5,"dps":60,"sprite_h":116,"death":"ghost","flying_tool":true},
	"shield-envoy":{"name":"授牌使","kind":"授盾","tier":"h","hp":820,"armor":0,"speed":13,"dps":75,"sprite_h":120,"death":"mourner","special_period":11.0},
	"oar-barge":{"name":"五桨阴舟","kind":"撞舟","tier":"h","hp":450,"armor":1600,"armor_type":"barge","armor_name":"阴木舟","water_only":true,"large":true,"speed":18,"dps":0,"reach":62,"sprite_h":110,"death":"ghost","barge":true},
	"flinch": {"name": "惊巷鬼", "kind": "惊走", "tier": "l", "hp": 110, "armor": 0, "speed": 12, "dps": 38, "sprite_h": 107, "death": "ghost", "hurt_speed": 27},
	"wave-herald": {"name": "执幡客", "kind": "报浪", "tier": "l", "hp": 90, "armor": 0, "speed": 20, "dps": 35, "sprite_h": 116, "death": "ghost", "flag_only": true},
	"formless": {"name": "泥影", "kind": "无形", "tier": "m", "hp": 170, "armor": 0, "speed": 16, "dps": 47, "sprite_h": 97, "death": "ghost", "miss_chance": 0.5},
	"reed-shot": {"name": "芦管客", "kind": "远射", "tier": "m", "hp": 270, "armor": 0, "speed": 18, "dps": 47, "sprite_h": 109, "death": "ghost", "reed_shot": {"steps": 1.5, "interval": 1.2, "damage": 40}},
	"ghost": {
		"name": "饿鬼", "kind": "小僵尸", "tier": "l",
		"hp": 90.0, "armor": 0.0, "speed": 21.0, "dps": 35.0,
		"scale": 1.0, "sprite_h": 104, "death": "ghost",
	},
	"paper": {
		"name": "纸人", "kind": "特殊", "tier": "m",
		"hp": 420.0, "armor": 250.0, "armor_type": "paper", "armor_name": "纸壳",
		"speed": 19.0, "dps": 80.0, "scale": 1.05, "sprite_h": 106, "death": "paper",
	},
	"mountain": {
		"name": "山魈", "kind": "重型", "tier": "h", "large": true,
		"hp": 1800.0, "armor": 0.0, "speed": 16.0, "dps": 180.0,
		"scale": 1.28, "sprite_h": 128, "death": "mountain",
	},
	"tongue": {
		"name": "长舌鬼", "kind": "超小", "tier": "l",
		"hp": 80.0, "armor": 0.0, "speed": 30.0, "dps": 45.0, "reach": 62.0,
		"scale": 0.98, "sprite_h": 100, "death": "tongue",
	},
	"mourner": {
		"name": "哭丧鬼", "kind": "特殊", "tier": "m",
		"hp": 620.0, "armor": 0.0, "speed": 16.0, "dps": 75.0,
		"scale": 1.06, "sprite_h": 112, "death": "mourner",
		"aura": {"radius": 150.0, "interval": 4.5, "haste": 1.35, "duration": 2.6},
	},
	"sedan": {
		"name": "抬轿鬼", "kind": "重型", "tier": "h", "large": true,
		"hp": 520.0, "armor": 950.0, "armor_type": "sedan", "armor_name": "轿壳",
		"speed": 14.0, "dps": 120.0, "scale": 1.0, "sprite_h": 118, "death": "sedan",
		"split": {"type": "ghost", "count": 2, "hp": 0.6},
	},
	"returner": {
		"name": "回灯鬼", "kind": "复生", "tier": "m", "hp": 250.0, "armor": 0.0,
		"speed": 17.0, "dps": 60.0, "scale": 0.98, "sprite_h": 109, "death": "ghost",
	},
	"matchmaker": {
		"name": "红绳媒", "kind": "召唤", "tier": "h", "hp": 580.0, "armor": 0.0,
		"speed": 11.5, "dps": 65.0, "scale": 1.0, "sprite_h": 118, "death": "mourner",
		"special_period": 11.0,
	},
	"phaseguard": {
		"name": "双相傀", "kind": "变相", "tier": "m", "hp": 420.0, "armor": 0.0,
		"speed": 17.0, "dps": 70.0, "scale": 1.0, "sprite_h": 104, "death": "paper",
	},
	"tamer": {
		"name": "巡相师", "kind": "召唤", "tier": "h", "hp": 750.0, "armor": 0.0,
		"speed": 12.5, "dps": 75.0, "scale": 1.02, "sprite_h": 124, "death": "paper",
		"special_period": 9.0,
	},
	"shieldguard": {
		"name": "持牌鬼", "kind": "盾牌", "tier": "m", "hp": 340.0, "armor": 1080.0,
		"armor_type": "shield", "armor_name": "护身牌", "projectile_shield": true,
		"speed": 16.0, "dps": 70.0, "scale": 1.0, "sprite_h": 114, "death": "stonehat",
	},
	"reedboat": {
		"name": "蒲舟客", "kind": "水路", "tier": "m", "hp": 320.0, "armor": 380.0,
		"armor_type": "raft", "armor_name": "蒲舟", "water_only": true, "armor_speed": 1.9,
		"speed": 16.0, "dps": 60.0, "scale": 1.0, "sprite_h": 104, "death": "ghost",
	},
	"dreambell": {
		"name": "梦铃婆", "kind": "催眠", "tier": "h", "hp": 1050.0, "armor": 0.0,
		"speed": 13.5, "dps": 90.0, "scale": 1.0, "sprite_h": 118, "death": "mourner",
		"special_period": 11.0,
	},
	"bride": {
		"name": "鬼新娘", "kind": "轿中客", "tier": "m",
		"hp": 460.0, "armor": 0.0, "speed": 19.0, "dps": 75.0,
		"scale": 1.03, "sprite_h": 108, "death": "ghost", "ash_immune": true,
		"sedan_only": true,
	},
	"straw": {
		"name": "斗笠鬼", "kind": "小僵尸", "tier": "l",
		"hp": 90.0, "armor": 90.0, "armor_type": "straw", "armor_name": "斗笠",
		"speed": 22.0, "dps": 35.0, "scale": 0.95, "sprite_h": 100, "death": "straw",
	},
	"stonehat": {
		"name": "石帽鬼", "kind": "护甲", "tier": "m",
		"hp": 240.0, "armor": 320.0, "armor_type": "stonehat", "armor_name": "石帽",
		"speed": 18.0, "dps": 75.0, "scale": 1.02, "sprite_h": 110, "death": "stonehat",
	},
	"bucket": {
		"name": "瓮头鬼", "kind": "重甲", "tier": "m",
		"hp": 300.0, "armor": 620.0, "armor_type": "urn", "armor_name": "陶瓮",
		"speed": 15.0, "dps": 90.0, "scale": 1.06, "sprite_h": 112, "death": "bucket",
	},
	"vault": {
		"name": "跳幡鬼", "kind": "特殊", "tier": "m",
		"hp": 280.0, "armor": 0.0, "speed": 30.0, "dps": 60.0,
		"scale": 1.0, "sprite_h": 114, "death": "vault",
		"vault": {"speed_after": 18.0, "duration": 0.55, "distance": 0.9},
	},
	"artisan": {
		"name": "纸扎匠", "kind": "辅助", "tier": "h", "large": true,
		"hp": 1100.0, "armor": 0.0, "speed": 14.0, "dps": 90.0,
		"scale": 1.04, "sprite_h": 120, "death": "artisan",
		"support": {"interval": 7.5, "radius": 240.0, "armor": 200.0, "targets": 2,
			"name": "纸甲"},
	},
	"ironjudge": {
		"name": "铁面判官", "kind": "重甲", "tier": "h", "large": true,
		"hp": 1000.0, "armor": 800.0, "armor_type": "mask", "armor_name": "铁面",
		"speed": 12.0, "dps": 150.0, "scale": 1.12, "sprite_h": 126, "death": "ironjudge",
	},
}

# ── 三天 ────────────────────────────────────────────────────────────────────
const DAYS = [
	{"id": 1, "name": "第一周", "sub": "夜市街", "map": "street", "rows": 5,
		"blurb": "旧夜市铺着青石板，五行摊位依次排开。"},
	{"id": 2, "name": "第二周", "sub": "河埠口", "map": "market", "rows": 6,
		"blurb": "河边有六条木栈道，右侧四列的部分摊位被杂物占住。"},
	{"id": 3, "name": "第三周", "sub": "暗河", "map": "water", "rows": 5,
		"blurb": "暗河的第二行和第四行是水路。要在水上种草木，得先放一片夜莲。"},
	{"id": 4, "name": "第四周", "sub": "孤灯屿", "map": "island", "rows": 6,
		"blurb": "潮退后，海岛夜市的岸边会露出可种植的摊位。最外两行的摊位较少，落石位置每局都会变。"},
	{"id": 5, "name": "第五周", "sub": "冥判窟", "map": "cavern", "rows": 6,
		"blurb": "水道从地下府衙门前的石台之间穿过。有几处石台已经断开。"},
	{"id": 6, "name": "第六周", "sub": "云灯渡", "map": "sky", "rows": 6,
		"blurb": "两座云台轮流升降，有时还会前后错开。右侧三列石台始终稳固。"},
	{"id": 7, "name": "第七周", "sub": "回声巷", "map": "theatre", "rows": 6,
		"blurb": "旧戏台后巷还听得见锣声。戏班会领着恶客换到邻行，催场锣还会让它们加快脚步。"},
	{"id": 8, "name": "第八周", "sub": "万灯鬼市", "map": "ghostmarket", "rows": 6,
		"blurb": "每次开市都会点亮一盏市灯，较多恶客会走它照亮的两行。"},
]

const WATER_ROWS = [1, 3]
const WATER_OBJECTS = [[1, 2], [1, 5], [1, 7], [3, 3], [3, 6]]
const SPECIAL_ID := 16 # Keep existing save identifiers stable.
const CAVERN_WATER_ROWS = [4, 5]
const CAVERN_WATER_CELLS = [[1], [1, 2], [1, 2, 3], [2, 3], [0, 2, 3, 4, 5, 6, 7, 8], [0, 2, 3, 4, 5, 6, 7, 8]]
const CAVERN_PITS = [[4, 6, 7], [6, 7], [6], [], [], []]
const ISLAND_EDGE = [[0, 1, 7, 8], [0, 8], [], [], [0, 8], [0, 1, 7, 8]]
const SPECIAL_THREATS = [2.5, 2.86, 3.21, 3.57, 3.93, 4.29, 4.64, 5.0]
const SPECIAL_BOSSES = ["earth","paper","river","island","magistrate-full","wind-warden","mask-master","market-lamplord"]


static func level_id_for(week: int, night: int = 0) -> int:
	return (week - 1) * 5 + night + 1 + int(week >= 4)


static func map_key(level: Dictionary) -> String:
	return String({"street": "day1", "market": "day2", "water": "day3", "island": "day4", "cavern": "day5", "sky": "day6", "theatre": "day7", "ghostmarket": "day8"}.get(level.get("map", "street"), "day1"))


static func map_picture(level: Dictionary, overview := false) -> String:
	if overview and bool(level.get("special",false)):return "res://assets/bg/map-deep-overview.png"
	var key := map_key(level)
	if overview and key in ["day6","day7","day8"]:return "res://assets/bg/map-%s-overview.png" % key
	return "res://assets/bg/map-%s.%s" % [key, "jpg" if overview else "png"]

# 五种地图均为全部草木提供明确的推荐顺序。
const LOADOUT_TIPS = {
	"street": ["lantern", "shooter", "wall", "wish-till", "cash-pod", "bell", "censer", "torch", "mushroom", "bomb", "cat", "year-banyan", "needle", "herb-gourd", "judge", "umbrella", "lion", "sky-mortar", "lobber", "star", "firework", "dragon", "squash", "gust", "shell", "sky-kite", "ember-cicada", "ruin-cap", "reed-chime", "soul-casket", "lily", "kelp"],
	"market": ["lantern", "shooter", "wall", "sky-kite", "lobber", "ember-cicada", "cat", "star", "bell", "herb-gourd", "bomb", "year-banyan", "judge", "censer", "torch", "needle", "wish-till", "sky-mortar", "umbrella", "lion", "mushroom", "firework", "dragon", "squash", "gust", "shell", "cash-pod", "ruin-cap", "reed-chime", "soul-casket", "lily", "kelp"],
	"water": ["lily", "lantern", "shooter", "wall", "kelp", "cat", "sky-kite", "wish-till", "lobber", "herb-gourd", "bell", "year-banyan", "firework", "censer", "torch", "needle", "judge", "sky-mortar", "star", "umbrella", "lion", "mushroom", "dragon", "squash", "bomb", "gust", "shell", "ember-cicada", "cash-pod", "reed-chime", "soul-casket", "ruin-cap"],
	"island": ["lantern", "shooter", "wall", "sky-kite", "ember-cicada", "year-banyan", "star", "cash-pod", "sky-mortar", "firework", "ruin-cap", "herb-gourd", "gust", "lobber", "cat", "bomb", "judge", "censer", "wish-till", "bell", "torch", "shell", "needle", "mushroom", "squash", "dragon", "lion", "umbrella", "reed-chime", "soul-casket", "lily", "kelp"],
	"cavern": ["lily", "lantern", "shooter", "wall", "kelp", "year-banyan", "sky-kite", "ember-cicada", "sky-mortar", "wish-till", "firework", "herb-gourd", "ruin-cap", "cat", "dragon", "star", "shell", "cash-pod", "lobber", "gust", "judge", "bell", "bomb", "torch", "censer", "needle", "umbrella", "lion", "mushroom", "reed-chime", "soul-casket", "squash"],
}


static func loadout_tips(map: String) -> Array:
	var result: Array
	if map in ["sky", "theatre", "ghostmarket"]:
		var first: Array = {
			"sky": ["lantern","cat","sky-kite","wall","cash-pod","star","firework","year-banyan","sky-mortar","gust"],
			"theatre": ["lantern","shooter","wall","cat","star","bell","lobber","sky-kite","bomb","gust"],
			"ghostmarket": ["lantern","shooter","wall","year-banyan","star","cash-pod","sky-mortar","firework","herb-gourd","gust"]}[map].duplicate()
		for type in LOADOUT_TIPS.street:
			if type not in first: first.append(type)
		result=first
	else:result=LOADOUT_TIPS.get(map,LOADOUT_TIPS.street).duplicate()
	for type in ["watch-bloom","vow-toad","root-palanquin","five-brew","blank-orchid"]:
		result.erase(type)
		var position: int = {"watch-bloom":8,"vow-toad":11,"root-palanquin":18,"five-brew":12,"blank-orchid":15}[type]
		if map not in ["sky","theatre","ghostmarket"] and type=="watch-bloom":position=14
		if map=="sky" and type=="root-palanquin":position=7
		if map=="ghostmarket" and type=="vow-toad":position=7
		result.insert(mini(position,result.size()),type)
	return result


## 前四夜的推荐会把这一夜练习所需的草木带到卡组前面。
static func night_loadout_tips(level: Dictionary) -> Array:
	var picks := loadout_tips(String(level["map"])).duplicate()
	var drills := {
		"street": ["shooter","wall","needle","cat","cat"],
		"island": ["wall", "sky-kite", "ember-cicada", "reed-chime", "ruin-cap"],
		"cavern": ["lily", "wall", "kelp", "soul-casket", "firework"],
		"sky": ["cat", "cash-pod", "sky-kite", "gust", "star"],
		"theatre": ["wall", "cat", "bell", "star", "firework"],
		"ghostmarket": ["shooter", "star", "cash-pod", "sky-mortar", "ruin-cap"],
	}
	var map := String(level["map"])
	if not drills.has(map) or bool(level.get("special", false)):
		return picks
	var card: String = drills[map][clampi(int(level.get("night", 0)), 0, 4)]
	if picks.find(card) >= 5:
		picks.erase(card)
		picks.insert(5, card)
	return picks


static func tip_rank(map: String, type: String) -> int:
	var rank := loadout_tips(map).find(type)
	return 999 if rank < 0 else rank

# 每关 12 波。三套主档（early/mid/late）+ 三套混编过渡档（early_mid/mid_soft/mid_late）：
# 过渡档只把下一档的中高阶减半引入，以独立扫描监测单夜需求 DPS 环比；上限统一为 +130%
# 不用旧版本的环比数字代替当前实测。
# 新一周第一夜的普通波压力应低于上周关底；不把旧版第3~4夜区间当作现行约束。
# 「开局喘口气」是用户定的规则，qa_sweep.gd 每次扫描都会核对这条。
const WAVE_PLANS = {
	"early": [
		{"l": 1}, {"l": 2}, {"l": 2, "flag": true}, {"l": 3}, {"l": 3}, {"l": 4, "flag": true},
		{"l": 4, "m": 1}, {"l": 4, "m": 1}, {"l": 5, "m": 1, "flag": true},
		{"l": 6, "m": 2}, {"l": 6, "m": 2}, {"l": 7, "m": 3, "flag": true},
	],
	"early_mid": [
		{"l": 1}, {"l": 2}, {"l": 2, "flag": true}, {"l": 3}, {"l": 3, "m": 1},
		{"l": 4, "m": 1, "flag": true}, {"l": 4, "m": 2}, {"l": 4, "m": 2},
		{"l": 5, "m": 2, "flag": true}, {"l": 5, "m": 3}, {"l": 6, "m": 3},
		{"l": 6, "m": 4, "flag": true},
	],
	# 新一周第一夜用：比 early_mid 重、比 mid 轻，让「开局喘一口气」落在上周第 3~4 夜之间
	"mid_soft": [
		{"l": 2}, {"l": 2}, {"l": 2, "flag": true}, {"l": 4}, {"l": 4, "m": 2},
		{"l": 4, "m": 2, "flag": true}, {"l": 4, "m": 2}, {"l": 5, "m": 3},
		{"l": 5, "m": 2, "flag": true}, {"l": 6, "m": 4}, {"l": 6, "m": 4, "h": 1},
		{"l": 7, "m": 5, "h": 2, "flag": true},
	],
	"mid": [
		{"l": 2}, {"l": 3}, {"l": 3, "flag": true}, {"l": 4}, {"l": 4, "m": 2},
		{"l": 5, "m": 3, "flag": true}, {"l": 5, "m": 3}, {"l": 6, "m": 4},
		{"l": 5, "m": 3, "h": 1, "flag": true}, {"l": 6, "m": 4, "h": 1},
		{"l": 7, "m": 5, "h": 2}, {"l": 8, "m": 6, "h": 3, "flag": true},
	],
	"mid_late": [
		{"l": 2}, {"l": 3}, {"l": 3, "flag": true}, {"l": 4, "m": 1}, {"l": 4, "m": 2},
		{"l": 5, "m": 2, "flag": true}, {"l": 5, "m": 3}, {"l": 6, "m": 3},
		{"l": 5, "m": 3, "h": 1, "flag": true}, {"l": 5, "m": 4, "h": 1},
		{"l": 5, "m": 4, "h": 2}, {"l": 6, "m": 5, "h": 2, "flag": true},
	],
	"late": [
		{"l": 2, "m": 1}, {"l": 2, "m": 1}, {"l": 3, "m": 1, "flag": true},
		{"l": 3, "m": 2}, {"l": 3, "m": 2, "h": 1}, {"l": 4, "m": 3, "flag": true},
		{"l": 4, "m": 3, "h": 2}, {"l": 5, "m": 4, "h": 2}, {"m": 3, "h": 2, "flag": true},
		{"m": 4, "h": 2}, {"m": 4, "h": 3}, {"m": 5, "h": 3, "flag": true},
	],
}

## 一大波 = 原来三小波，12 小波合成 4 大波。出怪的种类与数量完全不变，
## 只是把"旗帜波"每三小波放一面（第 3/6/9/12 小波），报幕只在旗帜波上放。
const WAVES_PER_GROUP = 3


static func wave_groups(level: Dictionary) -> int:
	return int(ceil(Array(level["waves"]).size() / float(WAVES_PER_GROUP)))


static func wave_group_of(level: Dictionary, wave_index: int) -> int:
	return int(floor(float(wave_index) / WAVES_PER_GROUP))


static func current_major_wave(level: Dictionary,released: int) -> int:
	return mini(wave_group_of(level,maxi(0,released-1))+1,wave_groups(level))


static func visible_wave_groups(level: Dictionary,released: int) -> Array:
	var start=int((current_major_wave(level,released)-1)/4)*4
	return range(start,mini(start+4,wave_groups(level)))


## 玩家语言只有一套：一夜 = 几大波，一大波里 = 三小拨。
## 内部仍按 12 小波排波（wave_index），所有界面都走这两个函数换算。
static func wave_mass_ratio(level: Dictionary, wave_index: int) -> float:
	if not level.has("night"):
		return 0.60 if int(level.get("day", 0)) == 3 and not bool(level.get("special", false)) and wave_index in range(6) else 1.0
	if wave_index < 0 or level.get("waves", []).is_empty():
		return 1.0
	var group := int(wave_index / WAVES_PER_GROUP)
	var count := wave_groups(level)
	var phase := mini(2, int(float(group) * 3.0 / count))
	return [0.56, 0.9, 1.26][phase] * (0.60 if group < 2 else 1.0)


static func wave_low_only(level: Dictionary, wave_index: int) -> bool:
	return wave_index in [0, 1] and (level.has("night") or (int(level.get("day", 0)) == 3 and not bool(level.get("special", false))))


static func allows_high_tier(wave_index: int) -> bool:
	return wave_index < 0 or wave_index >= 3 * WAVES_PER_GROUP


static func wave_guest_type(guest: String, wave_index: int) -> String:
	if not allows_high_tier(wave_index) and ZOMBIES.get(guest, {}).get("tier", "") == "h":
		return "paper"
	return guest


static func checkpoint_threat(level: Dictionary, checkpoint: int) -> float:
	var waves: Array = level.get("waves", [])
	var index := clampi(checkpoint * 4 * WAVES_PER_GROUP, 0, maxi(0, waves.size() - 1))
	return float(waves[index].get("threat", level.get("threat", 1.0))) if not waves.is_empty() else 1.0


## Convert weighted terrain loss to combat pressure. Water remains usable after planting a float.
static func terrain_factor(level: Dictionary) -> float:
	var map := String(level.get("map", ""))
	# Capacity-time pressure, paired-lane diversion and concentrated arrivals are
	# paid from the same encounter budget, rather than added on top of week five.
	if map == "sky":
		# Both decks are initially up for 70s; thereafter 18 fixed + one 12-cell
		# deck, accounting for 2.4s changeover per 40s. In-cloud planting stays open.
		var duration: float = wave_groups(level)*54.0+16.0
		var opening_share := minf(1.0,70.0/duration)
		return 54.0/lerpf(18.0+12.0*(1.0-2.4/40.0),42.0,opening_share)
	if map == "theatre": return 54.0 / 42.0 * 1.10 # twelve transit-only cells; three simultaneous diversions.
	if map == "ghostmarket": return 1.15 # one pair receives half of an unchanged roster.
	if map not in ["island", "cavern"]:
		return 1.0
	var weights: Array = level["lane_weights"]
	var burden := 0.0
	for row in 6:
		var denied := float(ISLAND_EDGE[row].size()) if map == "island" else float(CAVERN_PITS[row].size())
		var extra: float = (1.25 if row in [1, 2, 3, 4] else 0.0) if map == "island" else CAVERN_WATER_CELLS[row].size() * 0.40
		burden += float(weights[row]) * (denied + extra)
	return 1.0 + burden / 900.0


static func wave_sub(wave_index: int) -> int:
	return int(wave_index % WAVES_PER_GROUP) + 1


static func endless_terrain_factor(level: Dictionary) -> float:
	if String(level.get("map", "")) == "sky":
		return 54.0 / (18.0 + 12.0 * (1.0 - 2.4 / 40.0))
	return terrain_factor(level)


static func endless_threat(level: Dictionary) -> float:
	return 5.0 if bool(level.get("special", false)) else float(level.get("threat", 1.0))


static func endless_pressure(wave: int) -> float:
	wave = maxi(1, wave)
	if wave <= 4:
		return 0.95 + 0.10 * wave
	if wave <= 8:
		return 1.35 + 0.18 * (wave - 4)
	if wave <= 16:
		return 2.07 * pow(1.13, wave - 8)
	return 5.50 * pow(1.18, wave - 16)


static func endless_scaling(level: Dictionary, wave: int) -> Dictionary:
	var threat := endless_threat(level)
	var base := sqrt(maxf(0.1, threat / endless_terrain_factor(level)))
	var catchup := lerpf(1.0, 1.8 / maxf(0.4, threat), minf(1.0, wave / 8.0)) if threat < 1.8 else 1.0
	var crowd := 1.0 + 1.4 * (1.0 - exp(-0.12 * wave))
	return {
		"count": base * crowd,
		"hp": base * endless_pressure(wave) * catchup / crowd,
		"speed": minf(1.35, 1.0 + 0.05 * floorf((wave - 9) / 4.0)) if wave >= 13 else 1.0,
		"dps": 1.0 + 0.15 * floorf((wave - 13) / 4.0) if wave >= 17 else 1.0,
	}


static func endless_boss(level: Dictionary, round_no: int) -> String:
	if bool(level.get("special", false)):
		return SPECIAL_BOSSES[posmod(round_no - 1, SPECIAL_BOSSES.size())]
	var map := String(level.get("map", "street"))
	for i in DAYS.size():
		if String(DAYS[i].map) == map:
			return SPECIAL_BOSSES[i]
	return SPECIAL_BOSSES[0]


static func _endless_tier_ratios(level: Dictionary, wave: int) -> Array[int]:
	if endless_threat(level) < 1.0 and wave <= 2:
		return [45, 45, 10]
	if wave <= 4:
		return [30, 45, 25]
	if wave <= 8:
		return [22, 43, 35]
	if wave <= 12:
		return [15, 40, 45]
	if wave <= 16:
		return [10, 35, 55]
	return [5, 30, 65]


## One group at a time. Use the completed night's last three batch sizes as the fixed headcount budget.
static func build_endless_wave_group(level: Dictionary, wave: int, rng: RandomNumberGenerator, advance := 0) -> Array:
	var story_waves: Array = level.get("waves", [])
	var sizes: Array[int] = [8, 10, 12]
	var final_batches := story_waves.slice(maxi(0, story_waves.size() - WAVES_PER_GROUP))
	for i in final_batches.size():
		var batch: Dictionary = final_batches[i]
		var count := 0
		for group in batch.get("budget_groups", batch.get("groups", [])):
			count += int(group[1])
		sizes[i] = maxi(1, count)
	var special := bool(level.get("special", false))
	var week := int(level.get("day", 1))
	var map := String(level.get("map", "street"))
	var reference := level if special else get_level(level_id_for(week, 4))
	var pools := {"l": ["ghost"], "m": ["paper"], "h": ["mountain"]}
	for kind in plants_in_level(reference):
		var def: Dictionary = ZOMBIES[kind]
		if bool(def.get("flag_only", false)) or bool(def.get("sedan_only", false)):
			continue
		if kind == "timber-bearer" or (bool(def.get("water_only", false)) and map not in ["water", "island", "cavern"]):
			continue
		var pool: Array = pools[def.tier]
		if not pool.has(kind):
			pool.append(kind)
	if map == "island" and not pools.m.has("reedboat"):
		pools.m.append("reedboat")
	var ordinary_ratios := _endless_tier_ratios(level, wave)
	var ratios := _endless_tier_ratios(level, wave + advance)
	var composition_scale := 1.0
	if ratios != ordinary_ratios:
		var ordinary_mass := 0.0
		var advanced_mass := 0.0
		for i in ratios.size():
			var pool: Array = pools[["l", "m", "h"][i]]
			var mass := 0.0
			for kind in pool:
				mass += float(ZOMBIES[kind].hp) + float(ZOMBIES[kind].get("armor", 0.0))
			mass /= pool.size()
			ordinary_mass += mass * ordinary_ratios[i]
			advanced_mass += mass * ratios[i]
		composition_scale = ordinary_mass / advanced_mass
	var total := sizes[0] + sizes[1] + sizes[2]
	var tier_counts: Array[int] = []
	var remainders: Array[float] = []
	var reserved := 0
	for ratio in ratios:
		var share := float(total * ratio) / 100.0
		tier_counts.append(floori(share))
		remainders.append(fposmod(share, 1.0))
		reserved += floori(share)
	for i in total - reserved:
		var pick := remainders.find(remainders.max())
		tier_counts[pick] += 1
		remainders[pick] = -1.0
	var roster: Array[String] = []
	for i in tier_counts.size():
		var pool: Array = pools[["l", "m", "h"][i]]
		for j in tier_counts[i]:
			roster.append(String(pool[rng.randi_range(0, pool.size() - 1)]))
	for i in range(roster.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kind := roster[i]
		roster[i] = roster[j]
		roster[j] = kind
	var waves: Array = []
	var used := 0
	for i in WAVES_PER_GROUP:
		var counts := {}
		for kind in roster.slice(used, used + sizes[i]):
			counts[kind] = int(counts.get(kind, 0)) + 1
		var groups: Array = []
		for kind in counts:
			groups.append([kind, counts[kind]])
		waves.append({"t": i * 18.0, "flag": i == WAVES_PER_GROUP - 1, "groups": groups,
			"early_mass_scale": composition_scale})
		used += sizes[i]
	return waves


static func is_flag_batch(wave_index: int) -> bool:
	return wave_index >= 0 and wave_sub(wave_index) == WAVES_PER_GROUP


static func wave_text(level: Dictionary, wave_index: int) -> String:
	var group = mini(wave_group_of(level, wave_index) + 1, wave_groups(level))
	return "第 %d 大波 · 第 %d 拨" % [group, wave_sub(wave_index)]


## 每周五夜在本周威胁区间内等距取点。
const DAY_THREAT_RANGE = [
	[0.4, 1.2],
	[0.6, 1.6],
	[0.8, 2.1],
	[1.0, 3.0],
	[1.4, 3.6],
	[1.4, 3.6],
	[1.4, 3.6],
	[1.4, 3.6],
]

const DAY_LEVELS = [
	[
		{"name": "第一夜", "tag": "开张", "band": "early"},
		{"name": "第二夜", "tag": "熟客", "band": "early"},
		{"name": "第三夜", "tag": "起风", "band": "early_mid"},
		{"name": "第四夜", "tag": "灯多", "band": "early_mid"},
		{"name": "第五夜", "tag": "山雨", "band": "early_mid",
			"theme_zombie": "vault",
			"theme": "跳幡鬼会直接跳过最前面那一株。这一夜只练一件事：拿便宜的石磨去接它，把输出留在后面。"},
	],
	[
		{"name": "第一夜", "tag": "河埠", "band": "mid_soft"},
		{"name": "第二夜", "tag": "潮声", "band": "mid_soft"},
		{"name": "第三夜", "tag": "木栈", "band": "mid"},
		{"name": "第四夜", "tag": "客舟", "band": "mid_late",
			"theme_zombie": "artisan",
			"theme": "纸扎匠一路给身边的恶客补护具。这一夜只练一件事：先把它请下场，再跟护具算账。"},
		{"name": "第五夜", "tag": "不眠", "band": "late"},
	],
	[
		{"name": "第一夜", "tag": "暗河", "band": "late",
			"theme_zombie": "",
			"theme": "两条水路把五行切成三段，一行守不住邻行。这一夜只练一件事：留出能跨行支援的草木。"},
		{"name": "第二夜", "tag": "臭水", "band": "late"},
		{"name": "第三夜", "tag": "浮桥", "band": "late"},
		{"name": "第四夜", "tag": "水鬼", "band": "late"},
		{"name": "第五夜", "tag": "天亮前", "band": "late"},
	],
	[
		{"name": "第一夜", "tag": "靠岸", "band": "mid_soft"},
		{"name": "第二夜", "tag": "潮痕", "band": "mid"},
		{"name": "第三夜", "tag": "碎石", "band": "mid"},
		{"name": "第四夜", "tag": "潮祠", "band": "mid_late"},
		{"name": "第五夜", "tag": "潮灯", "band": "late"},
	],
	[
		{"name": "第一夜", "tag": "入窟", "band": "mid"},
		{"name": "第二夜", "tag": "断桥", "band": "mid_late"},
		{"name": "第三夜", "tag": "渡影", "band": "late"},
		{"name": "第四夜", "tag": "听审", "band": "late"},
		{"name": "第五夜", "tag": "鬼官", "band": "late"},
	],
]

const NIGHT_LESSONS = [
	[
		["先攒香火，再给五行各布置一株能攻击恶客的草木。", ""],
		["斗笠和石帽会替恶客挡下伤害。可以在同一行多种一株草木，一起打掉护具。", "stonehat"],
		["跳幡鬼会跃过它遇到的第一株草木。在落点后方再放一块石磨，让后排草木继续攻击。", "vault"],
		["纸鸢鬼飞在空中，普通竹签和香雾够不着它。用抛弹或追魂弹打坏它的纸翼。", "sky-wick"],
		["今夜的来客种类更多。留些香火，在恶首换行或带来援军时补种草木。", ""],
	],
	[
		["木栈和岸边的道路隔得较远。先看清每行恶客从哪里进场，再布置草木。", ""],
		["盗烬客停下时会偷香火，再把偷到的香火炼化。尽早击退它，就能取回尚未炼化的香火。", "incense-thief"],
		["普通射弹只会打到持牌鬼的盾牌。汤圆能从盾牌上方飞过，直接打到持牌鬼本体。", "shieldguard"],
		["授牌使会给低阶恶客发护身牌。优先击退授牌使，再用汤圆越过盾牌，或用爆竹同时伤到盾牌和恶客。", "shield-envoy"],
		["今夜每一行都会有恶客进场。缚愿纸官还会叫来援军，看到它出现时留意附近几行。", ""],
	],
	[
		["水路也会来恶客。先在水面放夜莲，再种上能守住水路的草木。", ""],
		["蒲舟客只走水路，坐着蒲舟时游得更快。先在水路设防，打掉蒲舟就能让它慢下来。", "reedboat"],
		["双相傀会换相，两种身相分别擅长抵挡射弹和抛弹。同一行备好这两种草木，换相后也能继续攻击。", "phaseguard"],
		["五桨阴舟划桨时会冲过来撞草木。缠魂藻能把它拖沉。用其他草木打沉船壳时，要再拦住落水的饿鬼。", "oar-barge"],
		["水路和陆路都会来恶客。暗河傩主现身后会占住两行，记得给这两行添些草木。", ""],
	],
	[["中间两行的摊位最多，最外两行的边角不能种草木。可以先从中间两行布阵。", ""],
	 ["落石和碎木会占住摊位，恶客仍能越过它们。可以把逐云鸢种在障碍后，让抛弹越过障碍打到恶客。", "stonehat"],
	 ["浮灯轿夫能载着恶客飞过前排草木。先用追魂弹或抛弹打掉轿架，再拦住落地的乘客。", "sky-ferry"],
	 ["巡相师会唤来双相傀。把逐云鸢升到缄音第三阶，抛弹打中巡相师时就能暂时阻止它召唤。", "tamer"],
	 ["潮灯夜叉会换行，还会引潮冲击摊位。给每行都备好草木，留些香火补上被冲开的缺口。", ""]],
	[["青色的水面上得先放夜莲，黑色的坑洞里不能种草木。先看清水道转向哪里，再选摊位。", ""],
	 ["恶客会跨过断开的石台。在它们落地的地方摆石磨，再把能攻击的草木种到石磨后面。", "vault"],
	 ["蒲舟客只从最下两条水路来。打沉蒲舟后，蒲舟客还会继续游。缠魂藻能直接拖沉一名水中的恶客。", "reedboat"],
	 ["梦铃婆会催眠同一行的一株草木。把能攻击的草木分开放在同一行，一株睡着时，另一株还能继续守。", "dreambell"],
	 ["第四大波会来被锁印束缚的鬼官。击退它以后还有四大波。留些香火补种草木，第八大波要迎战鬼官真身。", ""]],
]

const NIGHT_INTRODUCTIONS = [
	[["ghost", "tongue", "paper"], ["straw", "stonehat", "flinch"], ["vault", "bucket", "formless"], ["returner", "mourner", "reed-shot", "sky-wick"]],
	[["ghost", "tongue", "straw", "paper", "mountain"], ["mourner", "stonehat", "bucket", "flinch", "incense-thief"],
		["shieldguard", "vault", "returner", "formless"], ["artisan", "sedan", "ironjudge", "reed-shot", "shield-envoy"]],
	[["ghost", "tongue", "straw", "paper", "mountain"], ["reedboat", "stonehat", "bucket"],
		["phaseguard", "returner", "vault", "shieldguard", "tamer"], ["dreambell", "mourner", "sedan", "matchmaker", "oar-barge"]],
	[["ghost", "tongue", "straw", "paper", "mountain"], ["stonehat", "bucket", "vault", "incense-thief"],
		["returner", "phaseguard", "mourner", "sky-ferry"], ["tamer", "shieldguard", "artisan", "sky-wick", "shield-envoy"]],
	[["ghost", "tongue", "straw", "paper", "mountain"], ["vault", "stonehat", "bucket"],
		["reedboat", "returner", "phaseguard", "shieldguard", "incense-thief"], ["dreambell", "tamer", "artisan", "sedan", "oar-barge", "shield-envoy", "sky-ferry"]],
]


static var LEVELS: Array = []


static func _static_init() -> void:
	LEVELS = _build_levels()


const NEW_NIGHTS = [
	["观云", "候风", "接舷", "连灯", "云上更"],
	["听锣", "借巷", "催场", "合班", "压轴"],
	["点市", "引客", "守市", "易市", "万灯"],
]
const NEW_LESSONS = [
	["可以先在右侧三列的石台上布置草木。铜铃响起时，留意两座云台的升降预告。", "能攻击的草木可以先种在固定石台上。云台降下去时，产香火的草木通常还能继续工作。", "哪一行的草木暂时沉进云中，可以用还能出手的追魂草木支援它，也可以用抛弹守住有落脚点的地方。", "云台回到原位后，沉进云中的草木会继续出手。预先留好能应付紧急情况的草木。", "听风巡使会掀起风带、拉动云索。留心预警，六行都要准备能攻击的草木。"],
	["第七列和第八列是戏班通道，不能种草木。第九列可以种草木，可以在通道两边都设防。", "戏班挥袖时，三组斜巷同时把恶客引到相邻的行。恶客在斜巷里仍能被打中，只受到一半伤害。", "催场锣会让通道里的所有恶客走快五成。可以用石磨拦住它们，也可以用铜铃让它们走慢一些。", "在相邻两行都种上能攻击的草木，恶客走完斜巷时还有草木能拦住它们。", "百面班主登场后，留意幕布和锣声的预警。留些能救急的草木，应对它的招式。"],
	["先看清三盏市灯的位置。每次开市会随机亮起一盏，有更多恶客从它照亮的两行进场。", "亮灯的两行会来更多恶客。其他四行也会来客，每行都要留草木防守。", "开市时，部分恶客会改走亮灯的两行。先把草木分散种在各行，再留些香火支援来客最多的两行。", "哪盏市灯开始摇晃，就表示它快要亮了。趁这段时间，给它照着的两行补种草木。", "鬼市掌灯人会封住灯并招来更多恶客。留意它占住的两行，另外四行也要继续守好。"],
]
const NEW_INTRODUCTIONS = [
	[["ghost","tongue","straw","paper","mountain","mist-hat"],["stonehat","bucket","incense-thief","cloud-porter"],["vault","sky-wick","mourner","returner"],["sky-ferry","artisan","shield-envoy","tamer"]],
	[["ghost","tongue","straw","paper","mountain","gong-imp"],["vault","stonehat","returner"],["bucket","mourner","reed-shot","formless"],["sedan","dreambell","artisan","shield-envoy","curtain-effigy"]],
	[["ghost","tongue","straw","paper","mountain"],["stonehat","bucket","incense-thief","wick-pilgrim"],["vault","shieldguard","mourner","phaseguard"],["sedan","artisan","tamer","shield-envoy","sky-ferry","lantern-judge"]],
]


static func _build_levels() -> Array:
	var out: Array = []
	for day_index in DAYS.size():
		var day: Dictionary = DAYS[day_index]
		for night in 5:
			var info: Dictionary = DAY_LEVELS[day_index][night] if day_index < 5 else {"name": ["第一夜","第二夜","第三夜","第四夜","第五夜"][night], "tag": NEW_NIGHTS[day_index-5][night], "band": ["mid","mid_late","late","late","late"][night]}
			var id := level_id_for(day_index + 1, night)
			var span: Array = DAY_THREAT_RANGE[day_index]
			var threat := snappedf(lerpf(float(span[0]), float(span[1]), night / 4.0) + 0.000001, 0.01)
			out.append({
				"id": id,
				"day": day["id"],
				"night": night,
				"day_name": day["name"],
				"day_sub": day["sub"],
				"map": day["map"],
				"rows": day["rows"],
				"name": info["name"],
				"tag": info["tag"],
				"threat": threat,
				"band": info["band"],
				"theme": NIGHT_LESSONS[day_index][night][0] if day_index < 5 else NEW_LESSONS[day_index-5][night],
				"theme_zombie": NIGHT_LESSONS[day_index][night][1] if day_index < 5 else "",
				"water_rows": CAVERN_WATER_ROWS if day_index == 4 else (WATER_ROWS if day_index == 2 else []),
				"lane_weights": [10, 16, 24, 24, 16, 10] if day_index == 3 else ([10, 20, 20, 20, 15, 15] if day_index == 4 else []),
				"object_cells": WATER_OBJECTS if day["map"] == "water" else [],
				"start_sun": 100,
				"wave_groups": [4, 4, 6, 6, 8][night],
				"boss_id": ["earth", "paper", "river", "island", "magistrate-full", "wind-warden", "mask-master", "market-lamplord"][day_index] if night == 4 else "",
				"mid_boss": "magistrate-bound" if day_index == 4 and night == 4 else "",
				"waves": _night_roster(_with_guest_variants(build_waves(info["band"], [4, 4, 6, 6, 8][night]),
					day_index + 1, night), day_index, night),
			})
	# 八个四波段落沿用各周压轴的来客组合；第一周街道不投放水路专属客人。
	var special_waves: Array=[]
	var special_cast := ["ghost","tongue","straw","flinch","paper","stonehat","bucket","shieldguard","phaseguard","mountain","artisan","ironjudge","sky-ferry","reef-haunter"]
	for section in SPECIAL_THREATS.size():
		var chunk := _night_roster(_with_guest_variants(build_waves("late", 4), section+1, 4), section, 4)
		for wave in chunk:
			wave.t=float(wave.t)+section*216.0
			wave.threat=SPECIAL_THREATS[section]
			wave.theme_week=section+1
			for picks in wave.guest_slots:
				for i in picks.size():
					if not picks[i] in special_cast or int(ZOMBIES[picks[i]].get("min_week",1)) > section+1:
						picks[i]={"l":"ghost","m":"paper","h":"mountain"}[ZOMBIES[picks[i]].tier]
			var counts := {}
			for picks in wave.guest_slots:
				for guest in picks:
					var legal := wave_guest_type(guest,special_waves.size())
					counts[legal]=int(counts.get(legal,0))+1
			wave.groups=[]
			for guest in counts:wave.groups.append([guest,counts[guest]])
			special_waves.append(wave)
	out.insert(SPECIAL_ID - 1, {"id":SPECIAL_ID,"special":true,"day":5,"night":0,"day_name":"特殊关","day_sub":"鬼市深处",
		"map":"street","rows":DAYS[0].rows,"name":"鬼市深处","tag":"终极守夜","threat":SPECIAL_THREATS[0],"band":"late",
		"water_rows":[],"lane_weights":[],"object_cells":[],"start_sun":100,"wave_groups":32,"boss_id":"",
		"boss_checkpoints":SPECIAL_BOSSES,"waves":special_waves,
		"theme":"鬼市深处一共有三十二大波，每四大波会来一位恶首。击退这位恶首后，你可以带着场上的草木和剩余香火继续守夜。",
		"theme_zombie":""})
	return out


## Keep the exact scheduled count, timing, and original durability budget. Only substitute roles.
static func _featured_guests(week: int, night: int) -> Array:
	match week:
		1: return ["freight-yokel"] if night >= 1 else []
		2: return ["river-fisher", "reedboat"] if night >= 1 else []
		3: return (["reef-haunter", "reedboat"] if night >= 3 else ["reedboat"])
		4: return ["reedboat"]
		5: return ["freight-yokel", "reef-haunter"] if night >= 2 else []
		6: return ["timber-bearer", "reef-haunter"] if night >= 2 else []
		7: return ["timber-bearer", "freight-yokel"] if night >= 2 else []
	return []


static func _budget_guest_types(candidates: Array, week: int, night: int) -> Array:
	var order := _featured_guests(week, night)
	if week < 5 and not String(NIGHT_LESSONS[week][night][1]).is_empty():
		order.push_front(NIGHT_LESSONS[week][night][1])
	if night != 4:
		# Keep the current night's introduction ahead of the leftovers from earlier nights.
		order.append_array(NIGHT_INTRODUCTIONS[week][night] if week < 5 else NEW_INTRODUCTIONS[week-5][night])
	else:
		# Give each map a recognizable cast. Reserve generalists to substitute early high ranks.
		order.append_array({0:["vault","formless","returner","sky-wick"],1:["incense-thief","shieldguard","shield-envoy"],2:["reedboat","river-fisher","oar-barge","phaseguard"],3:["sky-ferry","tamer","reef-haunter","stonehat"],4:["dreambell","reedboat","river-fisher","vault"],5:["mist-hat","cloud-porter","sky-wick"],6:["gong-imp","curtain-effigy","tamer"],7:["wick-pilgrim","lantern-judge","shield-envoy"]}.get(week, []))
	order.append_array(candidates)
	var tiers := {"l":["ghost"], "m":["paper"], "h":["mountain"]}
	var cap := 5 if night == 4 else 4
	# The wave herald uses one low-rank slot. Cavern nights with repair logs reserve another.
	var low_cap := cap - 1 - (1 if week == 4 and night >= 2 else 0)
	for id in order:
		var d: Dictionary = ZOMBIES.get(id,{})
		if d.is_empty() or bool(d.get("flag_only",false)) or bool(d.get("sedan_only",false)) or int(d.get("min_week",1)) > week + 1:
			continue
		if id == "timber-bearer" and week == 4: continue
		if bool(d.get("water_only",false)) and week not in [2,3,4]: continue
		if week == 3 and bool(d.get("water_only",false)) and id != "reedboat": continue
		var bucket: Array = tiers[d.tier]
		var bucket_cap: int = low_cap if d.tier == "l" else cap
		if not bucket.has(id) and bucket.size() < bucket_cap:
			bucket.append(id)
	var result: Array = tiers.l + tiers.m + tiers.h
	# Carrier/summon variants also must fit the visible roster cap.
	var reserved := 1 + (1 if week == 4 and night >= 2 else 0)
	if result.has("sedan") or result.has("matchmaker"): reserved += 1
	if result.has("matchmaker") and not result.has("sedan"): reserved += 1
	if result.has("tamer") and not result.has("phaseguard"): reserved += 1
	for id in ["ironjudge", "artisan", "returner", "straw", "tongue", "stonehat", "bucket"]:
		if result.size() + reserved <= cap * 3: break
		result.erase(id)
	return result


static func _night_roster(waves: Array, week: int, night: int) -> Array:
	var allowed: Array = []
	if night == 4:
		for type in ZOMBIE_ORDER:
			if type == "incense-thief" and week < 1: continue
			if type == "sky-ferry" and week < 3: continue
			if int(ZOMBIES[type].get("home_week",week+1))!=week+1:continue
			if not bool(ZOMBIES[type].get("sedan_only", false)) and not bool(ZOMBIES[type].get("flag_only", false)) and (week in [2, 4] or not bool(ZOMBIES[type].get("water_only", false))):
				allowed.append(type)
	else:
		for i in range(night + 1):
			allowed.append_array(NIGHT_INTRODUCTIONS[week][i] if week < 5 else NEW_INTRODUCTIONS[week-5][i])
	allowed = _budget_guest_types(allowed, week, night)
	var substitutes := {"l": "ghost", "m": "paper", "h": "mountain"}
	var previous := {}
	var slots: Array = []
	for index in waves.size():
		var wave: Dictionary = waves[index]
		wave["budget_groups"] = wave.get("budget_groups", wave["groups"])
		wave["guest_slots"] = []
		for group in wave["budget_groups"]:
			var original: String = group[0]
			var candidate: String = original if original in allowed else substitutes[ZOMBIES[original]["tier"]]
			var type := wave_guest_type(candidate, index)
			var replacements: Array = []
			for i in int(group[1]):
				replacements.append(candidate)
				if index >= 2 and index < waves.size() - (WAVES_PER_GROUP if night == 4 else 0):
					slots.append({"picks": replacements, "slot": i, "wave_index": index})
					previous[type] = int(previous.get(type, 0)) + 1
			wave["guest_slots"].append(replacements)
	# Ensure a first encounter with every newly eligible type before the boss takes over.
	for wanted in allowed:
		if previous.has(wanted):
			continue
		var tier: String = ZOMBIES[wanted]["tier"]
		var donor_tiers := [tier]
		# The first week's boss night has fewer high-tier slots than distinct high-tier guests.
		# Borrow a late middle-tier slot, with no increase to the original batch's budget.
		if night == 4 and tier == "h":
			donor_tiers.append("m")
		if night==4 and tier!="l":donor_tiers.append("l")
		for donor in donor_tiers:
			for i in range(slots.size() - 1, -1, -1):
				var slot: Dictionary = slots[i]
				if tier == "h" and not allows_high_tier(slot.wave_index):
					continue
				var incumbent := wave_guest_type(slot.picks[slot.slot], slot.wave_index)
				if ZOMBIES[incumbent]["tier"] != donor or int(previous[incumbent]) < 2:
					continue
				slot.picks[slot.slot] = wanted
				previous[incumbent] -= 1
				previous[wanted] = 1
				break
			if previous.has(wanted):
				break
	for index in waves.size():
		var wave: Dictionary = waves[index]
		var counts := {}
		for picks in wave["guest_slots"]:
			for guest in picks:
				var type := wave_guest_type(guest, index)
				counts[type] = int(counts.get(type, 0)) + 1
		wave["groups"] = []
		for type in counts:
			wave["groups"].append([type, counts[type]])
	return waves


## 某一天（1—3）的威胁区间，界面用它把当天的五夜排成一条自己的尺。
## 最新用户规则：这些是实际关卡系数，暗河不再另加码；玩家界面只画进度条。
## Replace slots within their original tier. The new guests change tactics without adding spawns.
static func _with_guest_variants(waves: Array, week: int, night: int) -> Array:
	if week == 1 and night >= 2:
		_replace_guest(waves, 8, "returner")
	elif week == 2:
		_replace_guest(waves, 6, "returner")
		_replace_guest(waves, 8, "phaseguard")
		if night >= 2:
			_replace_guest(waves, 10, "shieldguard")
		if night >= 3:
			_replace_guest(waves, 11, "dreambell")
	elif week == 3:
		_replace_guest(waves, 6, "reedboat")
		_replace_guest(waves, 7, "returner")
		_replace_guest(waves, 8, "phaseguard")
		_replace_guest(waves, 9, "shieldguard")
		_replace_guest(waves, 10, "dreambell")
		_replace_guest(waves, 11, "matchmaker")
		if night >= 2:
			_replace_guest(waves, 11, "tamer")
			_replace_guest(waves, 15, "reedboat")
	return waves


static func _replace_guest(waves: Array, index: int, guest: String) -> void:
	if index >= waves.size():
		return
	var groups: Array = waves[index]["groups"]
	var tier = ZOMBIES[guest]["tier"]
	for i in groups.size():
		var old = groups[i]
		if String(old[0]) in ["returner", "matchmaker", "phaseguard", "tamer", "shieldguard", "reedboat", "dreambell"]:
			continue
		if ZOMBIES[String(old[0])]["tier"] != tier:
			continue
		if int(old[1]) == 1:
			groups.remove_at(i)
		else:
			old[1] = int(old[1]) - 1
		groups.append([guest, 1])
		return


static func day_threat_range(day: int) -> Array:
	if day < 1 or day > DAY_THREAT_RANGE.size():
		return [0.8, 3.0]
	return DAY_THREAT_RANGE[day - 1]


## 把威胁值折算成「在当天区间里的位置」0—1。
static func threat_ratio(level: Dictionary) -> float:
	var span = day_threat_range(int(level.get("day", 1)))
	var low = float(span[0])
	var high = float(span[1])
	if high - low <= 0.0001:
		return 0.0
	return clampf((float(level["threat"]) - low) / (high - low), 0.0, 1.0)


static func get_level(id: int) -> Dictionary:
	for level in LEVELS:
		if level["id"] == id:
			return level
	return LEVELS[0]


static func build_waves(band: String, group_count: int = 4) -> Array:
	# 其后按第四组相对第三组的非负增量延续各阶数量，
	# 具体敌人仍交给同一套 _add_tier_group；不改变关卡 threat 或 sqrt 缩放。
	var base: Array = WAVE_PLANS.get(band, WAVE_PLANS["early"])
	var plan: Array = base.duplicate(true)
	for group_index in range(4, group_count):
		for sub in WAVES_PER_GROUP:
			var next: Dictionary = {"flag": sub == WAVES_PER_GROUP - 1}
			for tier in ["l", "m", "h"]:
				var last = int(base[9 + sub].get(tier, 0))
				var prior = int(base[6 + sub].get(tier, 0))
				next[tier] = last + (group_index - 3) * maxi(0, last - prior)
			plan.append(next)
	# 每个大波的最后一拨承接该组最多的各阶来客，组内各阶总数和时间表照旧。
	for first in range(0, plan.size(), WAVES_PER_GROUP):
		for tier in ["l", "m", "h"]:
			var counts: Array[int] = []
			for offset in WAVES_PER_GROUP:
				counts.append(int(plan[first + offset].get(tier, 0)))
			counts.sort()
			for offset in WAVES_PER_GROUP:
				plan[first + offset][tier] = counts[offset]
	var waves: Array = []
	for wi in plan.size():
		var wave: Dictionary = plan[wi]
		var groups: Array = []
		for tier in ["l", "m", "h"]:
			_add_tier_group(groups, tier, int(wave.get(tier, 0)), wi)
		waves.append({
			"t": (17.5 if wi == 0 else 16.0) + wi * 18.0,
			"flag": bool(wave.get("flag", false)),
			"groups": groups,
		})
	return waves


## 低/中/高三阶各自按波次展开成具体恶客（与 v0.2.4 的 addTierGroup 同规则）。
static func _add_tier_group(groups: Array, tier: String, count: int, wi: int) -> void:
	if count <= 0:
		return
	if tier == "l":
		if wi < 3:
			groups.append(["ghost", count])
			return
		var tongue = 0
		if count >= 2:
			tongue = mini(count, int(floor(count * 0.35)))
		elif wi % 4 == 3:
			tongue = 1
		var straw = 0
		if count - tongue >= 2:
			straw = mini(count - tongue, maxi(1, int(floor(count * 0.2))))
		elif wi % 5 == 4:
			straw = 1
		if count - tongue - straw > 0:
			groups.append(["ghost", count - tongue - straw])
		if tongue > 0:
			groups.append(["tongue", tongue])
		if straw > 0:
			groups.append(["straw", straw])
	elif tier == "m":
		var rest = count
		var mourner = 0
		var bucket = 0
		var vault = 0
		var stonehat = 0
		if wi >= 7 and rest >= 2:
			mourner = mini(rest - 1, maxi(1, int(floor(count * 0.2))))
			rest -= mourner
		if wi >= 6 and rest >= 2:
			bucket = mini(rest - 1, maxi(1, int(floor(count * 0.25))))
			rest -= bucket
		if wi >= 5 and rest >= 2:
			vault = mini(rest - 1, maxi(1, int(floor(count * 0.25))))
			rest -= vault
		if wi >= 3 and rest >= 1:
			stonehat = mini(rest, maxi(1, int(floor(count * 0.3))))
			rest -= stonehat
		if rest > 0:
			groups.append(["paper", rest])
		if stonehat > 0:
			groups.append(["stonehat", stonehat])
		if bucket > 0:
			groups.append(["bucket", bucket])
		if vault > 0:
			groups.append(["vault", vault])
		if mourner > 0:
			groups.append(["mourner", mourner])
	else:
		var rest = count
		var pool: Array = []
		if wi >= 6:
			pool.append("sedan")
		if wi >= 8:
			pool.append("artisan")
		if wi >= 9:
			pool.append("ironjudge")
		var special_count = mini(maxi(0, count - 1), pool.size())
		var start = wi % pool.size() if pool.size() > 0 else 0
		var specials: Array = []
		for i in special_count:
			specials.append(pool[(start + i) % pool.size()])
		rest -= special_count
		for type in specials:
			groups.append([type, 1])
		if rest > 0:
			groups.append(["mountain", rest])


## 关卡里第一次出现某种恶客的夜与波（图鉴「初遇」栏用）。
static func first_appearance(zombie_type: String) -> String:
	if zombie_type == "timber-bearer":
		return "第五周·第三夜 第4大波"
	if zombie_type == "wave-herald":
		return "第一周·第一夜 第1大波"
	if zombie_type == "bride":
		zombie_type = "sedan"
	for level in LEVELS:
		var waves: Array = level["waves"]
		for i in waves.size():
			for group in waves[i]["groups"]:
				if group[0] == zombie_type and int(group[1]) > 0:
					return "%s·%s 第%d大波" % [level["day_name"], level["name"],
						int(i / WAVES_PER_GROUP) + 1]
	return ""


static func tier_label(tier: String) -> String:
	return TIERS.get(tier, {}).get("label", "")


static func plants_in_level(level: Dictionary) -> Array:
	"""该关可能出现的恶客种类（备战页展示用，按首次出现顺序）。"""
	var seen: Array = ["wave-herald"]
	if String(level.get("map", "")) == "island": seen.append("reedboat")
	if String(level.get("map", "")) == "cavern" and int(level.get("wave_groups", 0)) > 4: seen.append("timber-bearer")
	for wave in level["waves"]:
		for group in wave["groups"]:
			if not seen.has(group[0]):
				seen.append(group[0])
	var ordered: Array = []
	for type in ZOMBIE_ORDER:
		if seen.has(type) or (type == "phaseguard" and seen.has("tamer")) or (type == "sedan" and seen.has("matchmaker")) or (type == "bride" and (seen.has("sedan") or seen.has("matchmaker"))):
			ordered.append(type)
	return ordered


static func next_story_level(id: int) -> int:
	var ids: Array[int]=[]
	for week in range(1,DAYS.size()+1):
		for night in 5:ids.append(level_id_for(week,night))
	var at:=ids.find(id)
	return ids[at+1] if at>=0 and at+1<ids.size() else 0


## 八周各自的特色，选关页和备战页都用这三句：
## 先看见什么、该怎么应对、最容易忘的一点。写给第一次进这张图的玩家看。
const WEEK_TIPS = [
	["恶客从右边的五行进场，沿各自的街道走来。",
		"先种红灯笼攒香火，再用石磨在前排挡住恶客，让后面的草木安心攻击。",
		"每行左端的门神只会出手一次。它击退撞到门口的恶客后就会离开。"],
	["靠右的货垛占着种植格。香船和货船会轮流选一个泊位靠岸。",
		"提前清出泊位，方便船只靠岸。香船会卸下 300 香火，货船会拖走一个货垛。",
		"船靠岸前会在河上等 8 秒。看到它时，你还有时间清出泊位。"],
	["第二行和第四行是水路。除了能直接种在水面的草木，其他草木需要夜莲才能落脚。",
		"在水面放夜莲后，就可以在上面种草木。每条渠还有一张浮席，可以载着草木换一个泊位。",
		"顺着水流前进的恶客走得更快，逆着水流走的恶客比较慢。水势改变时，记得留意两行恶客的位置。"],
	["涨潮时，水会淹到最右两列。退潮后，靠岸的部分格子仍留在水里。",
		"草木泡在水里、脚下没有夜莲时，每秒失去 100 点气血。趁它还在场，可以在脚下补一片夜莲。",
		"涨潮或退潮前，屏幕上都会出现文字提醒。看清水线会移到哪里，再决定把草木种在哪儿。"],
	["点右侧石闸可以让它落下，拦住还没过闸的恶客，持续 5 秒。",
		"石闸每 30 秒可以用一次，等闸前的恶客多起来再落闸。",
		"旧木桥会在后半夜坍塌。击退举幡恶客带来的衔木客，就可以拾取木材补桥。"],
	["两座云台轮流升降，每隔 30 秒还会前后错开两格。",
		"右侧三列石台一直稳固，可以把主要的攻击草木种在那儿。云台上的攻击草木要等台子升起来才能出手。",
		"云台升降前 8 秒，铜铃会响。平时产香火的草木在云台沉入云中后仍能继续产出。"],
	["第七列和第八列是戏班通道。你可以在通道前后的空地种草木。",
		"戏班挥袖引路时，三组斜巷会同时把恶客引向相邻的一行。恶客在斜巷中仍能被打中，只受到一半伤害。",
		"催场锣响起时，通道里的恶客会走快五成。可以用石磨拦住它们，或用铜铃减缓它们的脚步。"],
	["开市时，三盏市灯中的一盏会先亮起，接下来一半的恶客会走它照亮的两行。",
		"市灯会告诉你恶客可能从哪里来。六行都要留草木防守，再用剩下的香火支援亮灯的两行。",
		"来客走散后，留些香火给下一次开市。换一盏市灯亮起时，来客较多的两行也会变。"],
]


static func week_tips(day: int) -> Array:
	return WEEK_TIPS[clampi(day - 1, 0, WEEK_TIPS.size() - 1)]
