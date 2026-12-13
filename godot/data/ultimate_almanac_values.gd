extends RefCounted

const Rules = preload("res://data/ultimates.gd")


static func rows(form: String, formula: bool) -> Array:
	match form:
		"ultimate-shooter":
			return [
				_row("普攻", "万应司命每隔 0.7 秒开始一次连发。每次先抽取 4 个不同的斜向，再连发 16 轮。每轮分别向正前方和这 4 个方向各射一枚签弹。每枚可穿透两次。", [
					_metric("签弹单发基础伤害", "点", Rules.base_damage, 2, 1, formula),
				]),
				_row("斜向抽取", "以正前方为准，右上和右下各有 45°、30°、15°、10° 四个方向。每侧四个方向的初始抽取权重依次为 5%、10%、15%、20%。抽中一个方向后，只从余下的方向继续抽。"),
				_row("追魂", "每发动 4 次普通攻击，万应司命就会额外发出一批追魂弹，分头追踪场上的恶客。每枚的基础伤害与普通签弹相同。", [
					_metric("每批追魂弹的数量", "枚", Rules.homing_count, 3, 1, formula),
				]),
				_row("掌万签", "施放时暂停普通攻击。每隔 0.02 秒从右上 75° 到右下 75° 的 11 个方向中抽取 5 个不同方向，各发一枚重弹，共发 110 轮。每枚可穿透两次，基础伤害是普通签弹的两倍。", [
					_metric("重弹单发基础伤害", "点", Rules.heavy_damage, 2, 2, formula),
					_metric("技能冷却", "秒", Rules.cooldown, 6, -1, formula),
				]),
			]
		"ultimate-cat":
			return [
				_row("九尾巡猎", "每条尾巴会召出一位火灵。火灵优先追猎威胁较高的恶客，基础斩击间隔为 0.3 秒，还能打到空中。普通或大型恶客最多同时受到 3 位火灵追击，同一位恶首最多受到 5 位追击。", [
					_metric("尾巴的数量", "条", Rules.fox_spirit_count, 15, 1, formula),
					_metric("斩击的基础伤害", "点", Rules.fox_slash_damage, 3, 2, formula),
				]),
				_row("红线牵魂", "火灵每对同一名恶客造成 3 次斩击伤害，就会给它留下牵魂印，并尝试定住它。同一名恶客两次因此被定住，至少相隔 5 秒。恶客受到的伤害增加 25%，若为大型恶客或恶首，受到的伤害增加至 40%。带印的恶客挨打后，距离最近的其他带印恶客也会受到部分伤害，最多传给 3 名。", [
					_metric("传给每名恶客的伤害比例", "%", Rules.fox_link_rate, 6, 1, formula),
				]),
				_row("九尾魅阵", "让一部分走在陆地上的普通恶客倒戈 6 秒。此时大型恶客和恶首的攻击速度减半，受到的伤害增加 30%。阵法结束时，业火焚魂会引爆场上所有牵魂印。", [
					_metric("倒戈人数上限", "名", Rules.fox_charm_count, 10, 1, formula),
					_metric("技能冷却", "秒", Rules.fox_cooldown, 5, -1, formula),
				]),
				_row("业火焚魂", "每名带牵魂印的恶客承受一次爆破。场上每有一名带印恶客，爆破伤害便额外增加基础伤害的 15%，最多达到基础伤害的 2.5 倍。", [
					_metric("每次爆破的基础伤害", "点", Rules.fox_detonation_base_damage, 1, 20, formula),
					"每次爆破伤害 = 基础伤害 × 较小值（2.5，1 + 0.15 × 带牵魂印的恶客数）。" if formula else "例如场上有 2 名带印恶客，它们各受到基础伤害的 1.3 倍。",
				]),
			]
		"ultimate-lantern":
			return [
				_row("神火香珠", "不夜灯尊每 5 秒产出一颗自动拾取的香珠。生产速度和产量会分别受对应的生产加成影响。", [
					_metric("每颗香珠的基础产量", "香火", Rules.lantern_incense, 2, 10, formula),
				]),
				_row("华灯初上", "不夜灯尊在场时就会开启一境，让全场能攻击的友方草木打得更疼。", [
					_metric("友方草木的伤害加成", "%", Rules.lantern_damage_bonus, 4, 1, formula),
				]),
				_row("夜市如昼", "香火达到 2000 时开启二境。全场友方草木每秒恢复 15 点气血。遇到云中绝香时，云里的产能草木也能产香。万灯鬼市亮灯行的草木攻击速度提高 30%。"),
				_row("不夜天城", "香火达到 5000 时开启三境。恶客的移动速度降低 20%，能攻击的友方草木出手更快。香火连续低于所处境界的门槛满 8 秒才会降境。两株灯尊在场时，境界加成只生效一份。", [
					_metric("友方草木的攻击速度加成", "%", Rules.lantern_haste_bonus, 6, 1, formula),
				]),
				_row("添油续命", "灯尊会花香火救下一株即将倒下的草木，使它恢复到至少半血，并保护它 2.5 秒。同一大波里，每救过一株，下次的花费倍率就翻倍，最高是 64 倍。换大波或击退无尽恶首后，从初始价重新计算。", [
					_metric("第一次续命的花费", "香火", Rules.lantern_save_cost, 6, -25, formula),
					_metric("续命冷却", "秒", Rules.lantern_save_cooldown, 10, -1, formula),
					"续命花费 = 第一次续命的花费 × 2^N。N 是这一大波内已经续命的次数，最高按 6 算。" if formula else "",
				]),
				_row("点亮天明", "晨光会延缓普通来客和恶首援军自动进场，使在场的恶客陷入沉默，并降低普通恶客的移速。每半秒灼烧一次，基础伤害为目标最大气血的 0.5%，最多 200 点。施放时种植卡立刻结束冷却，晨光期间的种植和常规升阶只需原价八成。", [
					_metric("晨光持续时间", "秒", Rules.lantern_dawn_duration, 15, 1, formula),
					_metric("技能冷却", "秒", Rules.lantern_dawn_cooldown, 4, -1, formula),
				]),
			]
		"ultimate-ember":
			return [
				_row("双翼曜弹", "每次齐发 2 枚追魂曜弹，必中显形、兼顾空中，命中后溅伤周围 0.85 格，并带来持续 4 秒的余烬灼烧。目标若已在灼烧，直击额外多伤 20%。", [
					_metric("弹匣容量", "轮", Rules.ember_ammo_cap, 15, 1, formula),
					_metric("单枚直击基础伤害", "点", Rules.ember_hit_damage, 2, 3, formula),
					_metric("余烬每秒灼烧伤害", "点", Rules.ember_burn_dps, 2, 2, formula),
				]),
				_row("连翅永动 · 合翅金蜕", "击退恶客（含灼烧击退）或击碎护具时会立刻返还 1 轮弹药；若处于合翅蓄火态则提前破壳而出，下次出手只需 0.25 秒。弹药用尽进入 2 秒金蜕，承伤减半并免疫沉睡与封印；进壳与出翅各轰出一次范围 1.6 格的火蜕爆破。", [
					_metric("火蜕爆破基础伤害", "点", Rules.ember_molt_damage, 2, 8, formula),
				]),
				_row("曜魂永印 · 碎甲爆", "受击恶客永久带曜魂印，破除闪避与灰烬免疫；该印记覆盖普通烬翼蝉，并与焚夜九尾等其他来源叠乘。带印护具破碎时向周围 1 格炸开至多 900 点真视伤害（受本体增伤加成）。", [
					_metric("本体受到伤害加深", "%", Rules.ember_body_vuln, 12, 2, formula),
					_metric("护具受到伤害加深", "%", Rules.ember_armor_vuln, 6, 4, formula),
					"碎甲爆基础伤害 = 较小值（900，200 + 0.25 × 护具最大耐久）。" if formula else "护具最大耐久越厚，碎甲爆伤害越高，基础上限 900 点。",
				]),
				_row("曜照长夜", "立即回满弹药并净身，1 秒后照破全场：全场恶客眩晕并沉默 5 秒，永久带印并承受穿盾重创。随后 6 秒内不耗弹药、出手缩至 0.3 秒且改为三发齐射。", [
					_metric("全场轰击基础伤害", "点", Rules.ember_flare_damage, 1, 15, formula),
					_metric("技能冷却", "秒", Rules.ember_cooldown, 5, -1, formula),
				]),
			]
		"ultimate-mortar":
			return [
				_row("三响连霄", "每 3.6 秒连射 3 枚鸣霄重炮，间隔 0.3 秒、飞行 1.15 秒，落地前 0.25 秒动态锁定。优先照应第 1 至 3 列贴门区并自动为低血集群同轮分流。本体与护具同步全额结算，击退 0.25 格。", [
					_metric("每发主炮基础伤害", "点", Rules.mortar_shell_damage, 2, 12, formula),
					"主炮若仅命中至多 2 名恶客，伤害再乘 1.45。" if formula else "主炮击中至多 2 名恶客时，触发聚煞重创，伤害再提高 45%。",
				]),
				_row("鸣霄碎弹", "主炮落地时向四周激射 12 枚真视穿透碎弹（可穿 1 次）；飞越炭火盆时一并享有火焰增伤与溅射。", [
					_metric("每枚碎弹基础伤害", "点", Rules.mortar_frag_damage, 3, 4, formula),
				]),
				_row("雷火焦土", "主炮轰击留下 2.5 秒、半径 1.3 格的焦土；同源位置连续落弹仅续寿不叠伤害。范围内地面与水中恶客移速降低 30%，攻速降低 25%。", [
					_metric("焦土每半秒基础灼烧", "点", Rules.mortar_zone_tick_damage, 2, 2, formula),
				]),
				_row("九霄鸣雷", "每隔 0.15 秒连发重炮并迸射 16 枚可穿 2 次的强化碎弹，末尾 0.35 秒压轴落下覆及 2.5 格的镇世鸣霄弹，定身 1 秒、击退 0.45 格并留下 6 秒、2.2 格范围的双倍强度九霄雷域。", [
					_metric("重炮连发数量", "枚", Rules.mortar_heavy_count, 15, 1, formula),
					_metric("重炮基础伤害", "点", Rules.mortar_heavy_damage, 2, 24, formula),
					_metric("镇世鸣霄弹基础伤害", "点", Rules.mortar_mega_damage, 2, 48, formula),
					_metric("技能冷却", "秒", Rules.mortar_cooldown, 4, -1, formula),
				]),
			]
	return []


static func _row(label: String, text: String, values: Array = []) -> Dictionary:
	return {"label": label, "value": text, "values": values}


static func _metric(label: String, unit: String, calculate: Callable, step: int, change: int, formula: bool) -> String:
	var scale := 100.0 if unit == "%" else 1.0
	var base := roundi(float(calculate.call(Rules.MIN_POWER)) * scale)
	var limit := roundi(float(calculate.call(Rules.MAX_POWER)) * scale)
	var suffix := unit if unit == "%" or unit.is_empty() else " " + unit
	var sign_word := "增加" if change > 0 else "减少"
	if formula:
		var amount := "（愿能 − 40）" if step == 1 else "向下取整（（愿能 − 40）÷ %d）" % step
		if step == 2:
			amount = "向下取整（（愿能 − 40）× 0.5）"
		if absi(change) != 1:
			amount = "%d × %s" % [absi(change), amount]
		return "%s = （%d %s %s）%s。" % [label, base, "+" if change > 0 else "−", amount, suffix]
	var upper_endless := roundi(float(calculate.call(Rules.MAX_ENDLESS_POWER)) * scale)
	var step_unit := " 个百分点" if unit == "%" else suffix
	var lower := mini(base, limit)
	var upper := maxi(base, limit)
	var range_text := "%d%%-%d%%" % [lower, upper] if unit == "%" else "%d-%d%s" % [lower, upper, suffix]
	var line := "%s为 %s（超过 40 的愿能每满 %d 点，%s %d%s）。" % [label,
		range_text, step, sign_word, absi(change), step_unit]
	return line if upper_endless == limit else line + "无尽愿能达到 115 时为 %d%s。" % [upper_endless, suffix]
