## 焚夜九尾 mechanics. Called by qa_ultimate_duo.gd.
extends RefCounted

const Rules = preload("res://data/ultimates.gd")


static func make() -> Sim:
	var sim := Sim.new()
	sim.setup(Content.get_level(1), ["cat", "shooter", "wall"], "normal", 4719)
	return sim


static func place_fox(sim: Sim, power: int = 100) -> Sim.Plant:
	var plant := sim.place_free("ultimate-cat", 1, 2)
	plant.ultimate_power = power
	sim._init_fox_spirits(plant)
	return plant


static func enemy(sim: Sim, type: String, row: int, x: float, hp: float = 3000.0) -> Sim.Zombie:
	var guest := sim.spawn_zombie(type, row, {"x": x})
	guest.hp = hp
	guest.max_hp = hp
	return guest


static func mark(sim: Sim, guest: Sim.Zombie) -> void:
	for _i in 3:
		sim.fox.add_link_stack(guest)


static func run(check: Callable) -> void:
	_check_spirits(check)
	_check_network(check)
	_check_array(check)


static func _check_spirits(check: Callable) -> void:
	var evolve := make()
	evolve.sun = 20000
	var origin := evolve.place_free("cat", 1, 2)
	origin.upgrades[1] = 3
	origin.wish_a1 = 100
	evolve.place_free("cat", 0, 0).upgrades[2] = 3
	evolve.place_free("cat", 0, 4).upgrades[3] = 3
	var completed := evolve.evolve_ultimate(origin)
	check.call(completed.ok and origin.type == "ultimate-cat" and origin.fox_spirits.size() == 5,
		"实战终极进化入口将狐尾灯变为焚夜九尾并生成火灵")

	var sim := make()
	var p := place_fox(sim)
	for i in 5:
		var power := 40 + i * 15
		p.ultimate_power = power
		sim._init_fox_spirits(p)
		check.call(p.fox_spirits.size() == 5 + i and Rules.fox_slash_damage(power) == 40 + i * 10,
			"焚夜九尾愿能%d对应正确尾数和单尾斩击" % power)
	check.call(p.hp == 1600 and p.is_ultimate and p.ultimate_origin == "cat"
		and not Content.PLANT_ORDER.has(p.type) and sim.plant_can_attack(p) and not sim.plant_projectile(p),
		"焚夜九尾配置独立、受通用攻击增益且不占卡池")
	var low := enemy(sim, "ghost", 0, 680)
	var big := enemy(sim, "mountain", 3, 750)
	var priority := enemy(sim, "artisan", 4, 890)
	sim.fox.step_plant(p, .016)
	var picked: Array = p.fox_spirits.map(func(tail):return tail.target_uid)
	check.call(picked.slice(0,3) == [priority.uid,priority.uid,priority.uid],
		"火灵优先锁定高威胁纸扎匠")
	check.call(picked.count(low.uid) == 3 and picked.count(big.uid) == 3 and picked.count(priority.uid) == 3,
		"普通与大型恶客各最多3条火灵")
	p.sleep_until = sim.time + 5.0
	var pause_before: Array = p.fox_spirits.map(func(tail):return tail.slash_cd)
	sim.fox.step_plant(p, .25)
	check.call(p.fox_spirits.all(func(tail):return tail.target_uid == "") and
		p.fox_spirits.map(func(tail):return tail.slash_cd) == pause_before, "灯身沉睡，火灵回撤且暂停斩击计时")

	sim = make()
	p = place_fox(sim)
	sim.begin_boss("earth")
	sim.time = 6.0
	var bodies: Array = sim.boss.body_targets
	sim.fox.step_plant(p, .016)
	picked = p.fox_spirits.map(func(tail):return tail.target_uid)
	check.call(picked.count(bodies[0].uid) == 5 and picked.count("") == 4,
		"双行恶首共用5条火灵的锁定额度，其他火灵守护")
	sim.fox.add_link_stack(bodies[0])
	sim.fox.add_link_stack(bodies[1])
	sim.fox.add_link_stack(bodies[1])
	check.call(bodies[0].fox_linked and bodies[1].fox_linked and sim.fox.targets(true).size() == 1
		and is_equal_approx(sim.guest_vulnerability(bodies[1]), 1.40), "恶首双行共用狐契与40%易伤")

	sim = make()
	p = place_fox(sim, 40)
	var flier := enemy(sim, "sky-wick", 2, p.pos.x + 200)
	flier.armor = 1000
	for frame in range(1,100):
		sim.time = frame * .016
		sim.update_plants(.016)
	check.call(flier.armor < 1000 and sim.shots.is_empty() and p.fox_spirits.all(func(tail):return tail.trail.size() <= 8),
		"实体火灵全图扑向空中目标并真视斩击，近期尾迹最多8点")


static func _check_network(check: Callable) -> void:
	var sim := make()
	var p := place_fox(sim)
	var origin := enemy(sim, "ghost", 2, 600)
	var neighborhood: Array[Sim.Zombie] = []
	for offset in [30,70,90,170]:
		neighborhood.append(enemy(sim, "ghost", 2, 600 + offset))
	mark(sim, origin)
	for guest in neighborhood:
		mark(sim, guest)
	check.call(origin.fox_linked and is_equal_approx(origin.stun_t,.8) and is_equal_approx(sim.guest_vulnerability(origin),1.25),
		"普通恶客3层狐契定身0.8秒并永久承伤增加25%")
	origin.stun_t = 0.0
	origin.cc_immune = 0.0
	sim.time = 4.99
	mark(sim, origin)
	check.call(origin.stun_t == 0.0 and origin.fox_linked, "同一目标5秒内不会再次狐契定身")
	sim.time = 5.02
	mark(sim, origin)
	check.call(is_equal_approx(origin.stun_t,.8), "5秒后可再次狐契定身")
	var big := enemy(sim, "mountain", 4, 1140)
	mark(sim, big)
	check.call(is_equal_approx(big.stun_t,.4) and is_equal_approx(sim.guest_vulnerability(big),1.40),
		"大型3层狐契定身0.4秒并承伤增加40%")
	var shooter := sim.place_free("shooter", 0, 2)
	sim.damage_zombie(origin,80,false,false,"shooter","",false,"pea",shooter.uid)
	var raw := 100.0 * Rules.fox_link_rate(p.ultimate_power) * 1.25
	check.call(origin.hp == origin.max_hp-100 and sim.fox_link_pulses.size() == 3
		and neighborhood.slice(0,3).all(func(guest):return absf(guest.max_hp-guest.hp-raw)<1.1)
		and neighborhood[3].hp == neighborhood[3].max_hp and big.hp == big.max_hp,
		"按有效伤害22%仅传最近3目标，独立易伤照算且无递归")
	var old: float = neighborhood[0].hp
	origin.hp = 13.0
	sim.damage_zombie(origin,2000,false,false,"shooter","",false,"pea",shooter.uid)
	check.call(absf(old-neighborhood[0].hp-13.0*.22*1.25) < 1.1 and sim.fox_link_pulses.size() == 6,
		"致死击仍传导且溢出伤害不传导")
	sim.fox_link_pulses.clear()
	sim.damage_zombie(neighborhood[0], 40, true, false, p.type, "fox_link", false, "homing", p.uid, true)
	check.call(sim.fox_link_pulses.is_empty() and is_equal_approx(Rules.fox_link_rate(40),.12),
		"狐链标记是明确的终止键，最低愿能传导12%")

	sim = make()
	p = place_fox(sim)
	origin = enemy(sim, "ghost", 0, 810)
	sim.begin_boss("earth")
	var proxies: Array = sim.boss.body_targets
	mark(sim, proxies[1])
	mark(sim, origin)
	var old_boss_hp: float = sim.boss.hp
	sim.damage_zombie(origin, 120, false, false, "shooter")
	check.call(sim.fox_link_pulses.size() == 1 and sim.boss.hp < old_boss_hp,
		"红线只对同一恶首的双行代理结算一次")


static func _check_array(check: Callable) -> void:
	var sim := make()
	var p := place_fox(sim,40)
	sim.time = 10.0
	var ally := enemy(sim, "ghost", 1, Geo.BREACH_X-16.0)
	var foe := enemy(sim, "mountain", 1, Geo.BOARD_X+95.0)
	var flier := enemy(sim, "sky-wick", 1, Geo.BOARD_X+110.0)
	flier.armor = 600
	check.call(sim.active_skill_status(p).cooldown == 48 and sim.activate_skill(p)
		and ally.charmed_until == 16.0 and foe.charmed_until < 10 and flier.charmed_until < 10,
		"九尾魅阵倒戈普通陆行而不选大型与飞行，低愿能冷却48秒")
	check.call(is_equal_approx(sim.guest_vulnerability(foe), 1.30)
		and is_equal_approx(sim.guest_attribute_factor(foe,"haste"), .50), "大型恶客6秒迷幻并额外易伤")
	var hp: float = ally.hp
	var guard: bool = sim.mowers[1].ready
	var x: float = ally.pos.x
	var shooter := sim.place_free("shooter", 0, 1)
	sim.damage_zombie(ally,90,false,false,"shooter","",false,"pea",shooter.uid)
	sim.update_zombies(.16)
	check.call(ally.pos.x > x and ally.hp == hp and sim.mowers[1].ready == guard and sim.eat_target(ally)==null,
		"魅惑客向右通过左边界，不触门神，免受友方伤害且不啃自己草木")
	ally.pos.x = foe.pos.x - 30.0
	var foe_hp: float = foe.hp
	sim.update_zombies(.25)
	check.call(foe.hp < foe_hp and ally.hp < hp and sim.damage_by_type.get("ultimate-cat",0.0) > 0.0,
		"同路近距倒戈互咬，主攻伤害归属焚夜九尾")
	var shot := sim.new_shot()
	shot.row = ally.row
	shot.pos = ally.pos
	shot.speed = 50.0
	shot.damage = 100.0
	shot.src = "shooter"
	foe.pos.x = ally.pos.x + 100.0
	sim._update_straight(shot,.01)
	check.call(shot.hit_ids.is_empty() and sim.lane_target(shooter) != ally and sim.nearest_zombies(ally.pos,1)[0] != ally,
		"魅惑客不挡友方直弹且不进入通用直线与追踪索敌")

	var restored := Sim.new()
	mark(sim,foe)
	sim.fox.step_plant(p,.05)
	restored.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
	var saved := restored.main_plant_at(p.col,p.row)
	var charm := restored.guest_uid(ally.uid)
	var marked := restored.guest_uid(foe.uid)
	check.call(saved != null and saved.fox_spirits.size() == 5 and saved.fox_array_end_at == 16.0
		and charm != null and charm.charmed_until == 16.0 and marked != null and marked.fox_linked
		and saved.fox_spirits[0].trail[0] is Vector2,
		"对局档还原火灵、尾迹、连网状态与魅惑剩余时间")
	restored.time = 16.0
	var recovered_x: float = charm.pos.x
	restored.kill_plant(restored.main_plant_at(0,1))
	restored.update_zombies(.18)
	check.call(restored.enemy_target(charm) and charm.pos.x < recovered_x and charm.charmed_owner_uid.is_empty(),
		"6秒结束后存活恶客恢复向左行动并重新成为敌方目标")

	sim = make()
	p = place_fox(sim)
	var lesser: Array[Sim.Zombie] = []
	for i in 12:
		var guest := enemy(sim, "ghost", i % 5, 480+i)
		guest.def = guest.def.duplicate()
		guest.def.dps = 20 + i
		lesser.append(guest)
	lesser[0].def.tier = "h"
	sim.activate_skill(p)
	check.call(lesser.filter(func(guest):return guest.charmed_until > sim.time).size() == 10
		and lesser[0].charmed_until > sim.time and lesser[1].charmed_until <= sim.time and lesser[2].charmed_until <= sim.time,
		"满愿能倒戈10名，先高阶再高啃伤")

	sim = make()
	p = place_fox(sim)
	sim.begin_boss("earth")
	sim.time = 10.0
	sim.boss.state = "idle"
	sim.boss.small_at = 10.8
	sim.boss.adds_at = 60.0
	sim.activate_skill(p)
	var body: Sim.Zombie = sim.boss.body_targets[1]
	sim.time = 10.8
	sim.boss.tick(.8)
	check.call(is_equal_approx(sim.boss.small_at,11.2) and sim.boss.state == "idle"
		and is_equal_approx(sim.guest_vulnerability(body),1.30),
		"双行恶首共用6秒迷幻，真实施法时钟减速并增加承伤")

	sim = make()
	p = place_fox(sim,100)
	check.call(sim.active_skill_status(p).cooldown == 36 and sim.activate_skill(p),
		"满愿能冷却36秒且可空场开启阵法")
	var members: Array[Sim.Zombie] = []
	for i in 10:
		var guest := enemy(sim,"ghost",i%5,730+i*8,10000)
		mark(sim,guest)
		members.append(guest)
	p.sleep_until = 20.0
	sim.time = 5.99
	sim.fox.step_plant(p,.01)
	check.call(members.all(func(guest):return guest.hp == 10000), "未满6秒不结算业火总爆")
	sim.time = 6.0
	sim.fox.step_plant(p,.01)
	check.call(members.all(func(guest):return is_equal_approx(guest.hp,3750.0))
		and sim.fox_link_pulses.is_empty() and p.fox_array_end_at <= sim.time,
		"第6秒引爆10个节点，基础爆破封顶5000并受独立易伤，不触发红线二传")
