extends SceneTree

const Rules = preload("res://data/ultimates.gd")
const Skills = preload("res://data/active_skills.gd")
const EndlessCases = preload("res://tools/qa_endless_cases.gd")

var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
		print("PASS ", description)
	else:
		failed += 1
		printerr("FAIL ", description)


func make(week: int = 1, night: int = 0) -> Sim:
	var sim := Sim.new()
	sim.setup(Content.get_level(Content.level_id_for(week, night)), ["root-palanquin", "shooter"], "normal", 719)
	sim.sun = 20000
	return sim


func run() -> void:
	_check_names()
	_check_wish()
	_check_evolution()
	_check_ultimate_status_details()
	_check_repeating_attack()
	_check_penetration()
	_check_skill()
	EndlessCases.run(check)
	print("TOTAL %d FAILURES %d" % [passed + failed, failed])
	quit(int(failed > 0))


func _check_names() -> void:
	check(Content.PLANTS["vow-toad"].name == "金契金蟾", "金契金蟾保留草木标识")
	var skill := Skills.definition("vow-toad")
	check(skill.id == "toad-pact" and skill.name == "金契换形" and "百契" in skill.summary, "金契换形保留技能标识")
	var toad_paths := Upgrades.paths_for("vow-toad")
	check(toad_paths[0].tiers[2].name == "千钧契" and toad_paths[2].name == "百契"
		and toad_paths[2].tiers[0].name == "掷钱" and toad_paths[2].tiers[2].name == "金火长明", "金蟾升阶命名")
	var umbrella_paths := Upgrades.paths_for("umbrella")
	check(umbrella_paths[1].name == "伞盾" and umbrella_paths[1].tiers[2].name == "满盾", "纸伞护盾命名")
	var cfg := str([Content.PLANTS["vow-toad"], skill, toad_paths, umbrella_paths])
	for old_name in ["愿力", "百愿", "愿盾", "愿契"]:
		check(not old_name in cfg, "旧草木文案已去重 · %s" % old_name)
	check(not "ultimate-shooter" in Content.PLANT_ORDER, "万应司命不入选卡池")


func _check_wish() -> void:
	var sim := make()
	var p := sim.place_free("shooter", 1, 0)
	p.upgrades[1] = 2
	var target := sim.spawn_zombie("ghost", 0)
	target.hp = 1600.0
	sim.vital_numbers.mode = "off"
	sim.damage_zombie(target, 600.0, false, false, p.type, "", false, "pea", p.uid)
	sim.update_plants(10.0)
	check(p.wish_total() == 0 and p.wish_dmg_carry == 0, "三级前无伤害、守夜愿力")
	p.upgrades[1] = 3
	target.armor = 300.0
	sim.damage_zombie(target, 499.0, false, false, p.type, "", false, "pea", p.uid)
	check(p.wish_a1 == 0 and is_equal_approx(p.wish_dmg_carry, 499.0), "关闭伤害数字时累计实际伤害")
	sim.damage_zombie(target, 1.0, false, false, p.type, "", false, "pea", p.uid)
	check(p.wish_a1 == 1 and p.wish_dmg_carry == 0.0, "500 点伤害含护具得 1 点")
	var left: float = target.hp
	sim.damage_zombie(target, 8000.0, false, false, p.type, "", false, "pea", p.uid)
	check(p.wish_a1 == 1 + floori(left / 500.0) and is_equal_approx(p.wish_dmg_carry, fmod(left, 500.0)), "不计溢出伤害")

	var lantern := sim.place_free("lantern", 2, 1)
	lantern.upgrades[1] = 2
	sim._update_producer(lantern, 10.0)
	check(lantern.wish_a1 == 0 and lantern.wish_incense_carry == 0.0, "三级前无产出愿力")
	lantern.upgrades[1] = 3
	var produced := sim.lantern_value(lantern)
	var incense_before: int = sim.sun
	sim._update_producer(lantern, 10.0)
	check(lantern.wish_a1 == floori(produced / 50.0) and lantern.wish_incense_carry == float(produced % 50)
		and sim.sun == incense_before, "香火球出产即计愿力")
	var till := sim.place_free("wish-till", 2, 2)
	till.upgrades[1] = 3
	sim._till_income(till, 50)
	check(till.wish_total() == 0 and is_zero_approx(till.wish_incense_carry), "无终极形态的清账匣不计算愿力")
	var banyan := sim.place_free("year-banyan", 2, 3)
	banyan.upgrades[1] = 3
	sim._banyan_income(banyan)
	check(banyan.wish_total() == 0 and is_zero_approx(banyan.wish_incense_carry), "岁灯榕产香不计算愿力")
	var umbrella := sim.place_free("umbrella", 2, 4)
	umbrella.upgrades[2] = 3
	sim._umbrella_finish(umbrella, Upgrades.EFFECTS.umbrella, false)
	check(umbrella.wish_total() == 0 and is_zero_approx(umbrella.wish_incense_carry), "纸伞产香不计算愿力")
	var toad := sim.place_free("vow-toad", 3, 1)
	toad.upgrades[3] = 3
	sim.additions.update_toad(toad, 7.0)
	check(toad.wish_total() == 0 and is_zero_approx(toad.wish_incense_carry), "金蟾蓄香球不计算愿力")

	sim.update_plants(9.9)
	check(p.wish_a2 == 0, "不追溯升到三级前的存活")
	sim.update_plants(0.1)
	check(p.wish_a2 == 1 and is_zero_approx(p.wish_survive_t), "存活每10秒计1点")
	for state in ["sleep_until", "sealed_until", "transplant_until"]:
		p.set(state, sim.time + 1.0)
		sim.update_plants(0.5)
		check(is_zero_approx(p.wish_survive_t), "守夜暂停 · %s" % state)
		p.set(state, 0.0)
	sim.update_plants(0.4)
	var prior := [p.wish_a1, p.wish_a2, p.wish_dmg_carry, p.wish_incense_carry, p.wish_survive_t]
	var uid := String(p.uid)
	check(sim.additions.transplant(0, p, 3, 0, p.pos), "迁根轿移动签筒")
	sim.update_plants(0.3)
	check(p.uid == uid and sim.main_plant_at(3, 0) == p
		and prior == [p.wish_a1, p.wish_a2, p.wish_dmg_carry, p.wish_incense_carry, p.wish_survive_t], "迁根保留愿力与三个余数")
	var resumed := Sim.new()
	resumed.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
	var saved := resumed.main_plant_at(3, 0)
	check(saved != null and saved.uid == uid
		and prior == [saved.wish_a1, saved.wish_a2, saved.wish_dmg_carry, saved.wish_incense_carry, saved.wish_survive_t], "普通株愿力与余数往返存档")
	var unready := sim.place_free("cat", 0, 1)
	unready.upgrades[1] = 2
	var wish_before := p.wish_total()
	sim.grant_training_wish()
	check(p.wish_total() == wish_before, "正式关卡不能调用训练愿力补给")
	sim.training = true
	var lantern_before := lantern.wish_total()
	sim.grant_training_wish()
	check(p.wish_total() == wish_before + 100 and lantern.wish_total() == lantern_before + 100, "训练场为每株符合条件的草木补100愿力")
	check(unready.wish_total() == 0 and banyan.wish_total() == 0, "训练愿力不发给二阶或没有终极形态的草木")
	banyan.production_reduction = 0.15
	p.production_reduction = 0.15
	check(not "生产间隔" in "".join(sim.plant_effect_lines(p)) and "生产间隔" in "".join(sim.plant_effect_lines(banyan)),
		"同样的状态只为真正受益的草木列出生产间隔缩短")
	unready.upgrades[1] = 3
	check(unready.wish_unlocked(), "三级狐尾灯可以开始累积愿力")

	var cloud := make(6)
	var offstage := cloud.place_free("shooter", 0, 0)
	var offstage_producer := cloud.place_free("lantern", 1, 0)
	offstage.upgrades[1] = 3
	offstage_producer.upgrades[1] = 3
	cloud.time = 73.0
	cloud.update_plants(0.1)
	check(not cloud.plant_on_stage(offstage) and offstage.wish_survive_t == 0.0
		and offstage_producer.wish_survive_t == 0.0, "云台降下时守夜愿力暂停")
	cloud.time = 113.0
	cloud.update_plants(0.1)
	check(is_equal_approx(offstage.wish_survive_t, 0.1), "云台归位后继续守夜")

	var boss_test := make(1, 4)
	p = boss_test.place_free("shooter", 1, 0)
	p.upgrades[2] = 3
	boss_test.begin_boss(String(boss_test.level.boss_id))
	boss_test.update_plants(0.1)
	check(p.wish_a2 == 0 and p.wish_survive_t == 0.0, "恶首入场过场暂停守夜")
	var proxies: Array = boss_test.boss.body_targets
	boss_test.boss.damage_token = "shot:qa-wish"
	var damage := boss_test.damage_zombie(proxies[0], 501.0, false, false, p.type, "", false, "pea", p.uid)
	boss_test.damage_zombie(proxies[1], 501.0, false, false, p.type, "", false, "pea", p.uid)
	check(p.wish_a1 == 1 and is_equal_approx(p.wish_a1 * 500.0 + p.wish_dmg_carry, damage), "恶首实际伤害计愿力，双行共血只记一次")


func _check_evolution() -> void:
	var sim := make(3)
	var first_lily := sim.place_free("lily", 3, 1)
	var second_lily := sim.place_free("lily", 4, 1)
	var selected := sim.place_free("shooter", 3, 1)
	var two := sim.place_free("shooter", 4, 1)
	var three := sim.place_free("shooter", 2, 0)
	var freshman := sim.place_free("shooter", 3, 0)
	var ash := sim.place_free("shooter", 4, 0)
	ash.ash = true
	ash.wish_a1 = 999
	selected.upgrades = {1: 3, 2: 2, 3: 0}
	two.upgrades[2] = 3
	selected.wish_a1 = 99
	check(not sim.ultimate_status(selected).ready, "单株不足100愿力时拒绝")
	selected.wish_a2 = 1
	check(not sim.ultimate_status(selected).ready, "三路未齐时拒绝")
	three.upgrades[3] = 3
	var status := sim.ultimate_status(selected)
	check(status.ready and status.count == 4 and status.sacrifice_count == 3, "全部普通同种计入，灰烬排除")
	check(status.cost == 13800 and status.power == 40, "小额陪练折扣和愿能保底")
	sim.curfew_until = sim.time + 5.0
	check(not sim.ultimate_status(selected).ready, "宵禁阻止进化")
	sim.curfew_until = 0.0
	for state in ["sleep_until", "sealed_until", "transplant_until", "skill_shots_left"]:
		selected.set(state, 1)
		check(not sim.ultimate_status(selected).ready, "状态阻止进化 · %s" % state)
		selected.set(state, 0)
	sim.sun = 100
	check(not sim.evolve_ultimate(selected).ok and sim.sun == 100 and not two.dead, "香火不足无扣款献祭")
	sim.sun = 20000
	selected.paid_incense = 2500
	two.paid_incense = 2500
	three.paid_incense = 2500
	freshman.paid_incense = 500
	selected.wish_a1 = 250
	selected.wish_a2 = 30
	two.wish_a1 = 100
	two.wish_a2 = 20
	three.wish_a1 = 100
	sim.attach_shell(selected)
	sim.attach_shell(two)
	var shield: float = selected.shell
	var shield_max: float = selected.shell_max
	var losses: int = sim.plants_lost
	var nightmare_losses := sim.nightmare_losses
	var uid: String = selected.uid
	var status_again := sim.ultimate_status(selected)
	check(status_again.discount_a == 10000 and status_again.discount_b == 4000 and status_again.power_a1 == 25.0
		and status_again.power_a2 == 15.0 and status_again.cost == 2000 and status_again.power == 100, "双折扣封顶，愿能满额")
	selected.wish_a1 = 100
	selected.wish_a2 = 5
	three.wish_a1 = 300
	var split := sim.ultimate_status(selected)
	check(split.power_a1 == 10.0 and split.power_a2 == 2.5 and split.power == 73, "实战、守夜分项只取选中株")
	selected.wish_a1 = 250
	selected.wish_a2 = 30
	var done := sim.evolve_ultimate(selected)
	check(done.ok and sim.sun == 18000 and selected.is_ultimate and selected.ultimate_origin == "shooter"
		and selected.uid == uid and selected.hp == 1500.0 and selected.max_hp == 1500.0, "原地进化扣款，耐久1500")
	check(selected.wish_total() == 0 and not selected.wish_unlocked() and selected.ultimate_power == 100
		and not sim.upgrade_status(selected, 1).ok, "终极保留锁定愿能，清空愿力与普通进化")
	check(two.dead and three.dead and freshman.dead and not ash.dead and sim.main_plant_at(4, 1) == null, "献祭除选中株外全部普通同种")
	check(sim.plants_lost == losses and sim.nightmare_losses == nightmare_losses, "献祭不计一般战损或噩梦战损")
	check(first_lily != null and second_lily != null and sim.lily_at(3, 1) == first_lily and sim.lily_at(4, 1) == second_lily
		and selected.shell == shield and selected.shell_max == shield_max, "保留献祭格及选中格夜莲，保留选中龟甲罩")
	var replacement := sim.place_free("shooter", 4, 1)
	replacement.upgrades[1] = 3
	replacement.wish_a1 = 120
	sim.place_free("shooter", 5, 0).upgrades[2] = 3
	sim.place_free("shooter", 6, 0).upgrades[3] = 3
	check(not sim.ultimate_status(replacement).ready and "场上已有万应司命" in sim.ultimate_status(replacement).missing, "同种终极唯一")
	var saved := Sim.new()
	sim.curfew_until = sim.time + 3.0
	saved.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
	var saved_ultimate := saved.main_plant_at(3, 1)
	check(saved_ultimate != null and saved_ultimate.is_ultimate and saved_ultimate.ultimate_power == 100
		and saved_ultimate.shell == shield and saved_ultimate.hp == 1500.0, "终极形态愿能及护具随对局档持久化")
	check(saved.lily_at(3, 1) != null and saved.lily_at(4, 1) != null and saved.curfew_until == sim.curfew_until
		and not saved.can_place_at("shooter", 0, 0).ok, "宵禁存档保留阵容与夜莲，读档后仍限制新种植")
	sim.curfew_until = 0.0
	sim.kill_plant(selected)
	check(sim.ultimate_status(replacement).ready, "已失去万应司命时可再次进化")


func _check_ultimate_status_details() -> void:
	var sim := make()
	var ordinary := sim.place_free("shooter", 0, 2)
	var ultimate := sim.place_free("ultimate-shooter", 1, 2)
	for plant in [ordinary, ultimate]:
		sim.plant_bonus_sources[plant.uid] = {"红灯笼": Vector2(0.25, 0.15)}
		plant.penalties["test"] = {"source": "弱火", "kind": "damage", "amount": 0.2, "until": 2.0}
		plant.shell = 340.0
		plant.wish = 170.0
		plant.sleep_until = 3.0
	var regular_lines := sim.plant_effect_lines(ordinary)
	var ultimate_lines := sim.plant_effect_lines(ultimate, true)
	check(ultimate_lines == regular_lines and "提升 25%" in ultimate_lines[0] and "提升 15%" in ultimate_lines[0],
		"终极草木和普通草木的外部增益、减益及护盾余量相同")
	ultimate.skill_shots_left = 24
	check("24" in sim.plant_effect_lines(ultimate, true)[-1] and sim.plant_effect_lines(ultimate) == regular_lines,
		"PC 终极状态单列掌万签还剩几轮")


func _check_repeating_attack() -> void:
	var sim := make()
	var p := sim.place_free("ultimate-shooter", 0, 2)
	p.ultimate_power = 100
	p.timer = 0.0
	var first := sim.spawn_zombie("ghost", 0, {"x": p.pos.x + 500.0})
	var second := sim.spawn_zombie("ghost", 4, {"x": p.pos.x + 520.0})
	sim.time = 0.699
	sim._update_ultimate_shooter(p, 0.699)
	check(sim.shots.is_empty(), "0.7秒前不开火")
	sim.time = 0.7
	sim._update_ultimate_shooter(p, 0.001)
	check(sim.shots.size() == 5 and sim.lane_target(p) == null, "跨行目标触发第一轮五向弹")
	var restored := Sim.new()
	restored.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
	var copied := restored.main_plant_at(0, 2)
	for step in range(71, 281):
		sim.time = step * 0.01
		sim._update_ultimate_shooter(p, 0.01)
		restored.time = sim.time
		restored._update_ultimate_shooter(copied, 0.01)
	var regular_count := 3 * 80 + 5
	check(p.ult_attack_count == 4 and sim.shots.size() == regular_count + 36, "每0.7秒开始连发16轮，每轮五向")
	var legal := true
	for burst in 4:
		var first_index := burst * 80
		var directions: Array[int] = []
		for i in range(1, 5):
			var degrees := roundi(rad_to_deg(sim.shots[first_index + i].dir.angle()))
			legal = legal and degrees in [-45, -30, -15, -10, 10, 15, 30, 45] and degrees not in directions
			directions.append(degrees)
		for salvo in (16 if burst < 3 else 1):
			var position := first_index + salvo * 5
			legal = legal and sim.shots[position].dir.is_equal_approx(Vector2.RIGHT)
			for i in range(1, 5):
				legal = legal and is_equal_approx(rad_to_deg(sim.shots[position + i].dir.angle()), float(directions[i - 1]))
	check(legal, "每次连发使用四个不同的合法斜向与正前方")
	var matching := restored.shots.size() == sim.shots.size()
	for i in mini(restored.shots.size(), sim.shots.size()):
		matching = matching and restored.shots[i].dir.is_equal_approx(sim.shots[i].dir)
	check(matching and restored.rng.state == sim.rng.state, "连发中存档保留已抽方向和下一轮抽签状态")
	var normal := sim.shots.slice(0, regular_count)
	check(normal.all(func(s): return s.speed == 1040.0 and s.pierce_left == 2 and s.damage == 55.0), "常规弹速度、伤害与穿透")
	var homing := sim.shots.slice(regular_count)
	check(homing.all(func(s): return (s.kind == "homing" and s.retarget == 2 and s.hits_left == 1
		and s.damage == 55.0 and s.pierce_left == 0)), "第4轮追魂弹伤害与改锁次数")
	var distributed := true
	for i in homing.size():
		distributed = distributed and homing[i].target == (first if i % 2 == 0 else second) and is_equal_approx(homing[i].delay, i * 0.012)
	check(distributed, "追魂弹依次分散锁定并错峰出膛")
	var ordinary := sim.place_free("shooter", 1, 1)
	ordinary.upgrades[1] = 3
	sim.refresh_plant_buffs()
	check(sim._shooter_team_bonus() == 1 and sim.shots[0].damage == 55.0, "司命不影响普通签筒团队额外签数")
	var torch := sim.place_free("torch", 3, 1)
	var oblique: Sim.Shot = sim.shots[1]
	oblique.pos = torch.pos + Vector2(8, -24)
	sim._apply_torch_pass(oblique, torch.pos + Vector2(-8, -10))
	check(oblique.torch_buff > 0 and oblique.pierce_left == 2 and oblique.row != torch.row, "斜弹过相邻行炭火盆，获得增伤且保留原生穿透")
	var frequency := {}
	for i in 4096:
		var degrees: int = sim._pick_siming_directions()[0]
		frequency[degrees] = int(frequency.get(degrees, 0)) + 1
	var weighted := frequency.size() == 8
	for index in 8:
		var first_draw_rate := float(frequency.get(Sim.SIMING_DIRECTIONS[index], 0)) / 4096.0
		weighted = weighted and absf(first_draw_rate - Sim.SIMING_DIRECTION_WEIGHTS[index] / 100.0) < 0.015
	check(weighted, "首次抽取的八个斜向符合指定权重")

	var older := make()
	var legacy := older.place_free("ultimate-shooter", 0, 2)
	legacy.burst = {"next_in": 0.025, "step_time": 0.025, "angle": deg_to_rad(22.5)}
	legacy.ult_burst_step = 15
	var migrated := Sim.new()
	migrated.restore(JSON.parse_string(JSON.stringify(older.serialize())))
	var pending := migrated.main_plant_at(0, 2)
	migrated._update_ultimate_shooter(pending, 0.025)
	check(pending.burst.is_empty() and migrated.shots.size() == 3
		and is_equal_approx(rad_to_deg(migrated.shots[1].dir.angle()), -22.5)
		and is_equal_approx(rad_to_deg(migrated.shots[2].dir.angle()), 22.5), "旧存档中开始的连发可沿旧角度正常结束")
	migrated.spawn_zombie("ghost", 0, {"x": pending.pos.x + 500.0})
	migrated._update_ultimate_shooter(pending, 0.7)
	check(migrated.shots.size() == 8 and pending.burst.directions.size() == 4, "旧档读入后新一轮开始使用四个斜向")


func _check_penetration() -> void:
	for kind in ["pea", "drift"]:
		var sim := make()
		var p := sim.place_free("ultimate-shooter", 0, 2)
		var angle := 0.0 if kind == "pea" else deg_to_rad(-22.5)
		var shot := sim._siming_shot(p, kind, angle, 25.0, 2)
		var targets: Array[Sim.Zombie] = []
		for i in 4:
			var point: Vector2 = shot.pos + shot.dir * (70.0 + 78.0 * i)
			var z := sim.spawn_zombie("ghost", 2, {"x": point.x})
			z.pos.y = point.y + 24.0
			z.hp = 200.0
			targets.append(z)
		for step in 100:
			sim.time = step * 0.01
			sim.update_shots(0.01)
		check(shot.dead and shot.hit_ids.size() == 3 and targets[0].hp == 175.0 and targets[1].hp == 175.0
			and targets[2].hp == 175.0 and targets[3].hp == 200.0, "三次全额命中后消失 · %s" % kind)


func _check_skill() -> void:
	var sim := make()
	var p := sim.place_free("ultimate-shooter", 0, 2)
	p.ultimate_power = 100
	p.timer = 0.69
	var skill := sim.active_skill_status(p)
	check(skill.ready and skill.id == "siming-volley" and skill.cooldown == 30.0
		and sim.zombies.is_empty() and sim.activate_skill(p), "愿能100的掌万签可提前施放，冷却30秒")
	sim.spawn_zombie("ghost", 0, {"x": p.pos.x + 420.0})
	var restored := Sim.new()
	var copied: Sim.Plant
	for step in range(1, 220):
		sim.time = step * 0.01
		sim._update_ultimate_shooter(p, 0.01)
		if step == 110:
			restored.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
			copied = restored.main_plant_at(0, 2)
			check(copied != null and copied.skill_shots_left == p.skill_shots_left
				and copied.ultimate_power == 100 and copied.skill_ready_at == p.skill_ready_at, "施法途中读档保留剩余弹组与冷却")
		elif step > 110:
			restored.time = sim.time
			restored._update_ultimate_shooter(copied, 0.01)
	check(p.timer == 0.0 and p.ult_attack_count == 0 and sim.shots.size() == 550,
		"2.2秒施法暂停普攻，110轮共550发重弹")
	var legal := true
	var same_directions := restored.shots.size() == sim.shots.size()
	for round_index in 110:
		var directions: Dictionary = {}
		for i in 5:
			var shot: Sim.Shot = sim.shots[round_index * 5 + i]
			if same_directions:
				same_directions = shot.dir.is_equal_approx(restored.shots[round_index * 5 + i].dir)
			var degrees := roundi(rad_to_deg(shot.dir.angle()))
			legal = legal and shot.kind == "drift" and shot.look == "siming-heavy" and shot.damage == 110.0 \
				and shot.pierce_left == 2 and degrees >= -75 and degrees <= 75 and degrees % 15 == 0 and not directions.has(degrees)
			directions[degrees] = true
	check(legal, "每轮从11个合法方向无放回取5个，重弹伤害110")
	check(same_directions, "装填状态与随机数随档恢复，后续射击方向一致")
	check(p.skill_ready_at == 30.0 and Rules.cooldown(40) == 40 and Rules.heavy_damage(40) == 50 and Rules.homing_count(40) == 16,
		"愿能40与100的衍生数值边界")
	sim.additions.reduce_skill(p, 3.0)
	check(p.skill_ready_at == 27.0, "更筹花仍能缩减掌万签冷却")
