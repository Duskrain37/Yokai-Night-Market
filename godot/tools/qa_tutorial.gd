## 三课教程的无窗口检查：卡组、起手香火、每一步推进、任务清单与下课条件。
##
## 运行：Godot --headless --path . --script tools/qa_tutorial.gd
extends SceneTree

var failures := 0
var total := 0


func _init() -> void:
	_lesson_one()
	_lesson_two()
	_lesson_three()
	if not "--mobile" in OS.get_cmdline_user_args():
		_lesson_four()
	print("TUTORIAL TOTAL %d  FAILURES %d" % [total, failures])
	quit(0 if failures == 0 else 1)


func check(name: String, ok: bool, detail: String = "") -> void:
	total += 1
	if not ok:
		failures += 1
		printerr("FAIL %s %s" % [name, detail])
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])


func tick(sim: Sim, seconds: float, dt: float = 1.0 / 60.0) -> void:
	for i in int(seconds / dt):
		sim.tick(dt)


func card_index(sim: Sim, id: String) -> int:
	for i in sim.cards.size():
		if String(sim.cards[i]["id"]) == id:
			return i
	return -1


func plant_card(sim: Sim, id: String, col: int, row: int) -> bool:
	var index := card_index(sim, id)
	if index < 0:
		return false
	sim.cards[index]["cd"] = 0.0
	return sim.try_place_card(index, col, row, Vector2.ZERO)


func _lesson_one() -> void:
	var sim = Sim.new()
	sim.start_tutorial(1)
	check("第1课 课号记在 sim 上", sim.tutorial_lesson == 1 and int(sim.tutorial["lesson"]) == 1)
	check("第1课 卡组是签筒与石磨", sim.cards.size() == 2
		and String(sim.cards[0]["id"]) == "shooter" and String(sim.cards[1]["id"]) == "wall")
	check("第1课 起手香火 300", sim.sun == 300, "sun=%d" % sim.sun)
	check("第1课 预置红灯笼在 (0,2)", sim.main_plant_at(0, 2) != null)
	check("第1课 第一步收香火", sim.tutorial_step() == "collect")
	var orb: Dictionary = sim.orbs[0]
	var center := Geo.to_screen(Vector2(orb.x, orb.y))
	check("第1课 光团外缘可点击", sim.pick_orb(center + Vector2(72, 34)) == orb)
	check("第1课 不会误收百像素外的光团", sim.pick_orb(center + Vector2(110, 0)).is_empty())
	sim.collect_orb(sim.pick_orb(center + Vector2(72, 34)))
	check("第1课 收下后进入种植", sim.tutorial_step() == "plant")
	check("第1课 能种下签筒", plant_card(sim, "shooter", 2, 2) and sim.tutorial_step() == "upgrade")
	var shooter: Sim.Plant = sim.main_plant_at(2, 2)
	var outcome = sim.try_upgrade(shooter, 1, Vector2.ZERO)
	check("第1课 升阶后进入挡怪", bool(outcome["ok"]) and sim.tutorial_step() == "wall")
	check("第1课 能种下石磨", plant_card(sim, "wall", 3, 2) and sim.tutorial_step() == "battle")
	tick(sim, 2.0)
	check("第1课 实战步放出教学恶客", sim.zombies.size() == 1, "zombies=%d" % sim.zombies.size())
	if sim.zombies.size() == 1:
		sim.kill_zombie(sim.zombies[0])
		check("第1课 击退后进入收尾", sim.tutorial_step() == "finishing")
		tick(sim, 1.2)
		check("第1课 收尾后直接下课", sim.tutorial_step() == "done", sim.tutorial_step())


func _lesson_two() -> void:
	var sim = Sim.new()
	sim.start_tutorial(2)
	check("第2课 九种常规草木类型各一株", sim.cards.size() == 9)
	check("第2课 起手香火 1400", sim.sun == 1400, "sun=%d" % sim.sun)
	check("第2课 第一步产香", sim.tutorial_step() == "lantern")
	check("第2课 指定类型和指定格缺一不可", not plant_card(sim, "torch", 1, 0)
		and not plant_card(sim, "lantern", 0, 0) and sim.sun == 1400)
	var shield: Sim.Zombie
	var bomb_targets: Array = []
	for id in Sim.TUTORIAL_PLANT_CELLS:
		var cell: Vector2i = Sim.TUTORIAL_PLANT_CELLS[id]
		check("第2课 %s 亮框格正确" % id, sim.tutorial_planting_cell() == cell)
		if id == "bomb":
			bomb_targets = sim.tutorial.demo_guests.duplicate()
			check("第2课 引导摆爆竹以前已有三位原地踏步恶客", bomb_targets.size() == 3
				and bomb_targets.all(func(z): return z.alive() and z.speed == 0.0 and z.row == cell.y))
			var old_x: Array = bomb_targets.map(func(z): return z.pos.x)
			tick(sim, 2.0)
			check("第2课 玩家等待时爆竹目标仍在原地", old_x == bomb_targets.map(func(z): return z.pos.x))
		var placed := plant_card(sim, id, cell.x, cell.y)
		check("第2课 %s 种入指定格便开始演示" % id, placed and sim.tutorial_step() == "show")
		if not placed:
			return
		if id == "shooter": shield = sim.tutorial.demo_guests.front()
		var wait := float(sim.tutorial.show_t)
		tick(sim, wait - 0.1)
		match id:
			"lantern":
				check("第2课 红灯笼实际产香", not sim.orbs.is_empty())
			"wall":
				var mill: Sim.Plant = sim.main_plant_at(cell.x, cell.y)
				check("第2课 恶客实际啃咬石磨", mill.hp < mill.max_hp)
			"shooter":
				check("第2课 签弹穿过石磨只打持牌鬼的盾牌", shield.type == "shieldguard" and shield.hp == shield.max_hp and shield.armor < shield.max_armor)
			"lobber":
				check("第2课 汤圆越过完好的盾牌命中同一恶客", shield.armor > 0.0 and shield.hp < shield.max_hp)
			"censer":
				check("第2课 香炉一次覆盖同行和邻行三位恶客", sim.tutorial.demo_guests.size() == 3
					and sim.tutorial.demo_guests.all(func(z): return z.hp < z.max_hp or z.armor < z.max_armor))
			"umbrella":
				var umbrella: Sim.Plant = sim.main_plant_at(cell.x, cell.y)
				check("第2课 纸伞实际收妖", umbrella.chew_t > 0.0)
			"bomb":
				check("第2课 爆竹炸退三客并退场", bomb_targets.all(func(z): return not z.alive()) and sim.main_plant_at(cell.x, cell.y) == null)
			"cat":
				var target: Sim.Zombie = sim.tutorial.demo_guests.front()
				check("第2课 追魂跨行命中", target.hp < target.max_hp and target.row != cell.y)
			"torch":
				check("第2课 竹签飞过炭火盆后被点着", sim.shots.any(func(shot): return shot.src == "shooter" and shot.torch_buff > 0.0))
		tick(sim, 0.15)
	check("第2课 所有演示结束后下课", sim.tutorial_step() == "done", sim.tutorial_step())


func _lesson_three() -> void:
	var sim = Sim.new()
	sim.start_tutorial(3)
	check("第3课 进入任务步", sim.tutorial_step() == "tasks")
	check("第3课 三项任务都在，调整难度非通关条件", Dictionary(sim.tutorial["tasks"]).size() == 3 and not sim.tutorial.tasks.has("difficulty"))
	check("第3课 起手给一株签筒", sim.main_plant_at(0, 2) != null)
	check("第3课 场上两只慢客", sim.zombies.size() == 2, "zombies=%d" % sim.zombies.size())
	# 前两课里点图鉴不该被记成第三课的任务
	var first = Sim.new()
	first.start_tutorial(1)
	first.tutorial_task("almanac")
	check("第1课 不记第三课的任务", not bool(first.tutorial["tasks"]["almanac"]))
	for id in ["almanac", "cheat", "speed"]:
		sim.tutorial_task(id)
		check("第3课 记下任务 %s" % id, bool(sim.tutorial["tasks"][id]))
	tick(sim, 1.4)
	check("第3课 不改难度也能下课", sim.tutorial_step() == "done", sim.tutorial_step())


func _lesson_four() -> void:
	var sim := Sim.new()
	sim.start_tutorial(4)
	var lantern := sim.main_plant_at(2, 2)
	check("第4课 三路已准备好，中央红灯笼有 99 愿力", lantern != null and lantern.wish_total() == 99 and sim.tutorial_step() == "wish" and not sim.ultimate_status(lantern).ready)
	check("第4课 教学用草木不能被误铲", not sim.shovel_at(2, 2).ok)
	tick(sim, 2.7)
	check("第4课 红灯笼真实产香后攒够愿力", lantern.wish_total() == 100 and sim.tutorial_step() == "wish" and not sim.tutorial.orb.is_empty())
	var orb: Dictionary = sim.tutorial.orb
	if orb.is_empty():
		return
	sim.collect_orb(orb)
	check("第4课 玩家收下香火后进入进化", sim.tutorial_step() == "evolve" and sim.ultimate_status(lantern).ready)
	check("第4课 真实终极进化献祭另外两株", sim.evolve_ultimate(lantern).ok and sim.main_plant_at(2, 1) == null and sim.main_plant_at(2, 3) == null and sim.tutorial_step() == "skill")
	check("第4课 场上有三名演示用恶客", sim.tutorial.demo_guests.size() == 3)
	check("第4课 可以施放点亮天明", sim.activate_skill(lantern) and sim.is_dawn_active())
	tick(sim, 1.0)
	check("第4课 恶客确实受到灼烧", sim.tutorial.demo_guests.all(func(guest): return guest.hp < guest.max_hp))
	tick(sim, 3.2)
	check("第4课 播放完技能演示下课", sim.tutorial_step() == "done")
