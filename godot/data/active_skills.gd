## Shared skill metadata for the simulation, battlefield, evolution panel and almanac.
extends RefCounted
const ORCHID := {
	2:{"id":"orchid-court","name":"兰庭同息","path":2,"cooldown":70.0,"unique":false,"icon":"res://assets/ui/skills/orchid-court.svg","summary":"全场草木贡献共生，各自获得其贡献层数的双倍共生，持续8秒，冷却70秒"},
	3:{"id":"orchid-rain","name":"天降甘霖","path":3,"cooldown":60.0,"unique":false,"icon":"res://assets/ui/skills/orchid-rain.svg","summary":"全场草木各获得一滴带有强化效果的雨露，冷却60秒"}
}
const DEFINITIONS := {
	"judge": {"id":"judge-sanctuary", "name":"神威护境", "path":2, "cooldown":50.0, "unique":true, "icon":"res://assets/ui/skills/judge-sanctuary.svg", "summary":"清除所有草木的负面状态，将钟馗庇护扩至全场，沉默所有恶客；使恶客移动速度降低40%、草木攻击速度提升40%，持续8秒，冷却50秒"},
	"ultimate-lantern": {"id":"lantern-dawn", "name":"点亮天明", "path":0, "base":true, "cooldown":65.0, "unique":false, "icon":"res://assets/ui/skills/lantern-dawn.svg", "summary":"暂停自动来客与恶首援军，沉默并灼烧在场恶客。立即清空种植卡冷却，晨光期间种植与常规升阶享八折。"},
	"shooter": {"id":"shooter-rain", "name":"万签骤雨", "path":3, "cooldown":45.0, "unique":false, "icon":"res://assets/ui/skills/shooter-rain.svg", "summary":"向本行连续发射130枚竹签，每发间隔0.02秒，每枚使用当前单发伤害；冷却45秒"},
	"ultimate-shooter": {"id":"siming-volley", "name":"掌万签", "path":0, "base":true, "cooldown":40.0, "unique":false, "icon":"res://assets/ui/skills/siming-volley.svg", "summary":"从右上75°到右下75°的11个方向中，每次随机选5个不同方向，各发射1枚双倍伤害的重弹。每枚可穿透两次，共发射110轮，冷却随愿能缩短。"},
	"ultimate-cat": {"id":"fox-charm-array", "name":"九尾魅阵", "path":0, "base":true, "cooldown":48.0, "unique":false, "icon":"res://assets/ui/skills/fox-charm-array.svg", "summary":"使4–10名普通陆行恶客倒戈6秒，大型恶客与恶首受迷幻。阵法结束时，每名带牵魂印的恶客都受到一次业火爆破，连网人数越多，爆破越强。"},
	"sky-mortar": {"id":"mortar-peace", "name":"霄炮镇平安", "path":3, "cooldown":55.0, "unique":false, "icon":"res://assets/ui/skills/mortar-peace.svg", "summary":"连续发射7枚重炮，每枚基础伤害300加本株进化总次数×50、间隔0.25秒；落地前0.25秒锁定密集区，冷却55秒"},
	"ember-cicada": {"id":"ember-flare","name":"烬照长夜","path":3,"cooldown":55.0,"unique":false,"icon":"res://assets/ui/skills/ember-flare.svg","summary":"照明弹在1秒后爆开，眩晕全场恶客1.8秒，大型减半；受眩晕者看破6秒，冷却55秒"},
	"watch-bloom": {"id":"bloom-watch","name":"百更齐回","path":3,"cooldown":90.0,"unique":true,"icon":"res://assets/ui/skills/bloom-watch.svg","summary":"恢复所有种植卡的冷却，其他主动技能剩余冷却减少10秒；同名只由最先升至此阶的在场更筹花持有，冷却90秒"},
	"vow-toad": {"id":"toad-pact","name":"金契换形","path":0,"base":true,"cooldown":10.0,"unique":false,"icon":"res://assets/ui/skills/toad-pact.svg","summary":"在蓄香与开火之间切换；百契三阶后无切换冷却，并可进入每60秒最多12秒的超频"}
}
static func definition(type: String, path: int=0) -> Dictionary:
	if type=="blank-orchid":return ORCHID.get(path,{})
	return DEFINITIONS.get(type, {})
static func unlocked(plant) -> bool:
	var data := for_plant(plant)
	return not data.is_empty() and (bool(data.get("base",false)) or plant.tier(int(data.path)) >= 3)

static func for_plant(plant) -> Dictionary:
	if plant.type=="blank-orchid":
		for path in ORCHID:
			if plant.tier(path)>=3:return ORCHID[path]
	return definition(plant.type)
