## Shared skill metadata for the simulation, battlefield, evolution panel and almanac.
extends RefCounted
const ORCHID := {
	2:{"id":"orchid-court","name":"兰庭同息","path":2,"cooldown":70.0,"unique":false,"icon":"res://assets/ui/skills/orchid-court.svg","summary":"场上草木一同参与共生，每株获得相当于自身贡献两倍的共生层数。效果持续 8 秒，技能冷却 70 秒。"},
	3:{"id":"orchid-rain","name":"天降甘霖","path":3,"cooldown":60.0,"unique":false,"icon":"res://assets/ui/skills/orchid-rain.svg","summary":"让场上草木各接到一滴能强化自身的雨露。技能冷却 60 秒。"}
}
const DEFINITIONS := {
	"judge": {"id":"judge-sanctuary", "name":"神威护境", "path":2, "cooldown":50.0, "unique":true, "icon":"res://assets/ui/skills/judge-sanctuary.svg", "summary":"清除草木的伤害与攻速减益，解除沉睡和封印。随后 8 秒内，全场草木获得钟馗庇护，攻击速度提高 40%；全场恶客进入沉默状态，移动速度降低 40%。技能冷却 50 秒。"},
	"ultimate-lantern": {"id":"lantern-dawn", "name":"点亮天明", "path":0, "base":true, "cooldown":65.0, "unique":false, "icon":"res://assets/ui/skills/lantern-dawn.svg", "summary":"晨光照亮战场后，自动来客和恶首援军暂缓出场，在场恶客受到灼烧并陷入沉默。施放时，所有种植卡立即结束冷却。晨光期间，种植和常规升阶只需原价的八成。"},
	"shooter": {"id":"shooter-rain", "name":"万签骤雨", "path":3, "cooldown":45.0, "unique":false, "icon":"res://assets/ui/skills/shooter-rain.svg", "summary":"签筒每隔 0.02 秒向本行发射一枚竹签，共发射 130 枚。每枚造成当前普通攻击的单发伤害。技能冷却 45 秒。"},
	"ultimate-shooter": {"id":"siming-volley", "name":"掌万签", "path":0, "base":true, "cooldown":40.0, "unique":false, "icon":"res://assets/ui/skills/siming-volley.svg", "summary":"万应司命连续发射 110 轮重弹。每轮在右上 75° 至右下 75° 的 11 个方向中抽取 5 个不同的方向，各发一枚。重弹的基础伤害是普通签弹的两倍，每枚可以穿透两次。愿能越高，冷却越短。"},
	"ultimate-cat": {"id":"fox-charm-array", "name":"九尾魅阵", "path":0, "base":true, "cooldown":48.0, "unique":false, "icon":"res://assets/ui/skills/fox-charm-array.svg", "summary":"焚夜九尾可让普通陆行恶客倒戈 6 秒。愿能决定倒戈上限，最低为 4 名，最高为 10 名。阵中的大型恶客与恶首攻击速度减半，受到的伤害增加 30%。阵法结束时，业火焚魂会引爆牵魂印。场上带印的恶客越多，爆破伤害越高。"},
	"sky-mortar": {"id":"mortar-peace", "name":"霄炮镇平安", "path":3, "cooldown":55.0, "unique":false, "icon":"res://assets/ui/skills/mortar-peace.svg", "summary":"镇霄炮每隔 0.25 秒发射一枚重炮弹，共发射 7 枚。每枚基础伤害为 300，镇霄炮每升一阶再增加 50 点。炮弹在落地前 0.25 秒锁定恶客最密集的位置。技能冷却 55 秒。"},
	"ember-cicada": {"id":"ember-flare","name":"烬照长夜","path":3,"cooldown":55.0,"unique":false,"icon":"res://assets/ui/skills/ember-flare.svg","summary":"照明弹在 1 秒后爆开，使全场恶客眩晕 1.8 秒，大型恶客的眩晕时间减半。被眩晕的恶客会受到持续 6 秒的看破效果。技能冷却 55 秒。"},
	"watch-bloom": {"id":"bloom-watch","name":"百更齐回","path":3,"cooldown":90.0,"unique":true,"icon":"res://assets/ui/skills/bloom-watch.svg","summary":"所有种植卡立即结束冷却，其他主动技能的剩余冷却时间缩短 10 秒。场上最先升到这一阶的更筹花可以施放。技能冷却 90 秒。"},
	"vow-toad": {"id":"toad-pact","name":"金契换形","path":0,"base":true,"cooldown":10.0,"unique":false,"icon":"res://assets/ui/skills/toad-pact.svg","summary":"让金契金蟾在蓄香和开火两种状态之间切换。百契升到三阶后，可以随时切换，并能开启超频。每隔 60 秒最多超频 12 秒。"},
	"ultimate-ember": {"id":"ember-daybreak","name":"曜照长夜","path":0,"base":true,"cooldown":48.0,"unique":false,"icon":"res://assets/ui/skills/ember-daybreak.svg","summary":"曜夜金蝉立即回满弹药并解除自身控制，1 秒后照破全场，使在场恶客眩晕并沉默、永久带印并受到高额看破轰击。随后 6 秒内不消耗弹药、攻速提升且改为三发齐射。愿能越高，伤害越高、冷却越短。"},
	"ultimate-mortar": {"id":"mortar-thunder","name":"九霄鸣雷","path":0,"base":true,"cooldown":52.0,"unique":false,"icon":"res://assets/ui/skills/mortar-thunder.svg","summary":"鸣霄神炮先以 0.15 秒间隔连续轰出多枚双倍伤害重炮并迸射 16 枚强化碎弹，随后压轴落下镇世鸣霄弹造成大范围重创、短暂定身、击退与持久雷域。愿能越高，重炮枚数越多、伤害越高、冷却越短。"}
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
