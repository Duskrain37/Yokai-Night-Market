## 独立试玩 harness（2026-12-02 评阅用，qa 专用，不进导出包）。
## 与 QaBot 的区别：QaBot 是「按推荐最优解打」的固定夹具，本脚本模拟三种人类玩家原型，
## 记录经济窒息时长、决策频率、破门时刻、实际撑到第几波，用来判断难度曲线与劝退结构。
## 用法：godot --headless --path godot --script res://tools/qa_review_playtest.gd -- --levels=1,2 --arch=novice
extends SceneTree

const G = preload("res://scripts/geo.gd")

const ATTACK_ROLES := ["射弹", "抛射", "追魂", "破甲", "五向", "射线", "群攻"]
const BLOCK_ROLES := ["防御", "近战", "近攻", "收妖"]
const ASH_ROLES := ["灰烬"]

var out: Array = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var only := ""
	var seed_n := 3
	var archs: Array = ["novice", "casual", "competent"]
	var ceiling := 1200.0
	for a in args:
		if a.begins_with("--levels="):
			only = a.substr(9)
		elif a.begins_with("--seeds="):
			seed_n = int(a.substr(8))
		elif a.begins_with("--arch="):
			archs = a.substr(7).split(",")
		elif a.begins_with("--ceiling="):
			ceiling = float(a.substr(10))
	var ids: Array = []
	if only.is_empty():
		for w in range(1, 9):
			for n in range(5):
				ids.append(Content.level_id_for(w, n))
		ids.append(Content.SPECIAL_ID)
	else:
		for part in only.split(","):
			ids.append(int(part))
	for id in ids:
		for arch in archs:
			for s in range(seed_n):
				var r := _play(int(id), String(arch), 101 + s * 17, ceiling)
				out.append(r)
				print("RESULT ", JSON.stringify(r))
	print("DONE ", out.size())
	quit()


func _cfg(arch: String) -> Dictionary:
	match arch:
		"novice":
			# 第一次玩：反应慢、只种最便宜的东西、不升级、不会用一次性卡、不懂水路
			return {"think": 1.5, "producers": 2, "attackers": 3, "blockers": 1,
				"upgrade": false, "upgrade_delay": 999.0, "ash": false, "water": false,
				"pick": "cheap", "reserve": 0}
		"casual":
			# 玩过塔防：正常节奏，会用灰烬卡，升一路
			return {"think": 1.0, "producers": 2, "attackers": 3, "blockers": 1,
				"upgrade": true, "upgrade_delay": 60.0, "ash": true, "water": true,
				"pick": "tip", "reserve": 60}
		_:
			# 熟练：经济优先、按压力排序、路线升级、主动用卡
			return {"think": 0.5, "producers": 3, "attackers": 3, "blockers": 1,
				"upgrade": true, "upgrade_delay": 30.0, "ash": true, "water": true,
				"pick": "tip", "reserve": 80}


func _role(type: String) -> String:
	return String(Content.PLANTS[type].role)


func _cost(type: String) -> int:
	return int(Content.PLANTS[type].cost)


func _is_attack(type: String) -> bool:
	return _role(type) in ATTACK_ROLES


func _is_block(type: String) -> bool:
	return _role(type) in BLOCK_ROLES


func _card_index(sim: Sim, type: String) -> int:
	for i in sim.cards.size():
		if String(sim.cards[i].id) == type:
			return i
	return -1


## 把卡组按角色分桶，按原顺序（=推荐顺序）保留
func _buckets(cards: Array) -> Dictionary:
	var prod: Array = []
	var atk: Array = []
	var blk: Array = []
	var ash: Array = []
	var other: Array = []
	for c in cards:
		var t := String(c)
		if not Content.PLANTS.has(t):
			continue
		var role := _role(t)
		if role == "产能":
			prod.append(t)
		elif _is_attack(t):
			atk.append(t)
		elif _is_block(t):
			blk.append(t)
		elif role in ASH_ROLES:
			ash.append(t)
		else:
			other.append(t)
	return {"prod": prod, "atk": atk, "blk": blk, "ash": ash, "other": other}


func _sorted(list: Array, mode: String) -> Array:
	var copy := list.duplicate()
	if mode == "cheap":
		copy.sort_custom(func(a, b): return _cost(String(a)) < _cost(String(b)))
	return copy


func _play(level_id: int, arch: String, seed_value: int, ceiling: float) -> Dictionary:
	var lvl: Dictionary = Content.get_level(level_id)
	var cards: Array = Content.night_loadout_tips(lvl)
	var sim := Sim.new()
	sim.setup(lvl, cards, "normal", seed_value)
	var cfg := _cfg(arch)
	var won := [false]
	var lost := [false]
	var lose_row := [-1]
	sim.on_win = func(): won[0] = true
	sim.on_lose = func(z): lost[0] = true; lose_row[0] = int(z.row) if z != null else -1
	var b := _buckets(cards)
	var prod_list := _sorted(b.prod, cfg.pick)
	var atk_list := _sorted(b.atk, cfg.pick)
	var blk_list := _sorted(b.blk, cfg.pick)
	var other_list := _sorted(b.other, cfg.pick)
	var ash_list: Array = b.ash.duplicate()

	var dt := 1.0 / 30.0
	var next_think := 0.0
	var decisions := 0
	var starve := 0.0
	var idle := 0.0
	var sun_curve: Array = []
	var next_sample := 30.0
	var first_plant_at := -1.0
	var first_attack_at := -1.0
	var first_ash_at := -1.0
	var upgrades := 0
	var peak := 0
	var breach_t := -1.0
	var breach_row := -1
	var last_breach := 0
	var max_wave := 0
	var seen := {}
	var wave_times: Array = []
	var last_wave := -1
	var t0 := Time.get_ticks_msec()
	var cheap_defense := _cheapest_defense(atk_list, blk_list)

	while sim.time < ceiling and not won[0] and not lost[0]:
		sim.tick(dt)
		sim.sounds.clear()
		sim.sound_detail.clear()
		peak = maxi(peak, sim.active_zombies())
		for z in sim.zombies:
			if z.alive():
				seen[String(z.type)] = true
		var live := sim.active_zombies()
		if live > 0 and sim.sun < cheap_defense:
			starve += dt
		if live == 0:
			idle += dt
		if sim.wave_index != last_wave:
			last_wave = sim.wave_index
			max_wave = maxi(max_wave, sim.wave_index)
			wave_times.append(snappedf(sim.time, 0.1))
		var breach_sum := 0
		for n in sim.lane_breaches:
			breach_sum += int(n)
		if breach_sum > last_breach and breach_t < 0.0:
			breach_t = sim.time
			for r in sim.lane_breaches.size():
				if int(sim.lane_breaches[r]) > 0:
					breach_row = r
					break
		last_breach = breach_sum
		if sim.time >= next_sample:
			sun_curve.append([snappedf(sim.time, 1.0), int(sim.sun), live])
			next_sample += 30.0
		if sim.time >= next_think:
			next_think = sim.time + float(cfg.think)
			var acted := _think(sim, cfg, prod_list, atk_list, blk_list, other_list, ash_list)
			decisions += acted
			if acted > 0 and first_plant_at < 0.0:
				first_plant_at = sim.time
			if acted > 0 and first_attack_at < 0.0:
				for p in sim.plants:
					if not p.dead and _is_attack(String(p.type)):
						first_attack_at = sim.time
						break
			if acted > 0 and first_ash_at < 0.0 and cfg.ash:
				pass

	var elapsed := Time.get_ticks_msec() - t0
	var outcome := "won" if won[0] else ("lost" if lost[0] else "timeout")
	var waves_total := Array(lvl.get("waves", [])).size()
	return {
		"level": level_id, "week": int(lvl.get("day", 0)), "night": int(lvl.get("night", 0)) + 1,
		"map": String(lvl.get("map", "")), "name": String(lvl.get("name", "")),
		"special": bool(lvl.get("special", false)),
		"threat": float(lvl.get("threat", 0.0)),
		"terrain": snappedf(Content.terrain_factor(lvl), 0.001),
		"scale": snappedf(sqrt(maxf(0.1, Sim.effective_threat(lvl) / Content.terrain_factor(lvl))), 0.001),
		"waves_total": waves_total,
		"arch": arch, "seed": seed_value, "outcome": outcome,
		"time": snappedf(sim.time, 0.1),
		"wave_reached": max_wave, "kills": sim.kills, "plants_lost": sim.plants_lost,
		"breach_t": snappedf(breach_t, 0.1), "breach_row": breach_row, "lose_row": lose_row[0],
		"sun_end": int(sim.sun), "peak": peak,
		"first_plant_t": snappedf(first_plant_at, 0.1),
		"first_attack_t": snappedf(first_attack_at, 0.1),
		"starve_s": snappedf(starve, 0.1), "idle_s": snappedf(idle, 0.1),
		"decisions": decisions, "apm": snappedf(float(decisions) / maxf(1.0, sim.time) * 60.0, 0.1),
		"upgrades": upgrades,
		"planted": sim.plants.size(),
		"guests": seen.size(),
		"sun_curve": sun_curve,
		"ms": elapsed,
	}


func _cheapest_defense(atk: Array, blk: Array) -> int:
	var best := 99999
	for t in atk + blk:
		best = mini(best, _cost(String(t)))
	return best if best < 99999 else 100


## 返回本次思考实际做出的操作数
func _think(sim: Sim, cfg: Dictionary, prod: Array, atk: Array, blk: Array, other: Array, ash: Array) -> int:
	var acted := 0
	var upgrades := 0
	var order := range(sim.rows)
	if cfg.pick == "tip":
		order.sort_custom(func(a, b): return _pressure(sim, a) > _pressure(sim, b))
	# 1) 产能先铺满
	var prod_need := mini(int(cfg.producers), prod.size())
	var prod_have := _count_role(sim, "产能")
	if prod_have < prod_need and not prod.is_empty():
		for col in [0, 1, 2]:
			if col >= prod_need:
				break
			if sim.main_plant_at(col, 0) != null:
				continue
			for row in order:
				if _place(sim, String(prod[col % prod.size()]), col, row, cfg):
					acted += 1
					break
	# 2) 每行一个攻击位（第 3—5 列）
	for row in order:
		if _row_attackers(sim, row) >= int(cfg.attackers):
			continue
		for col in [3, 4, 5]:
			if sim.main_plant_at(col, row) != null:
				continue
			if not atk.is_empty() and _place(sim, String(atk[_row_attackers(sim, row) % atk.size()]), col, row, cfg):
				acted += 1
				break
	# 3) 阻挡位（第 6 列）
	if not blk.is_empty():
		for row in order:
			if sim.main_plant_at(6, row) != null:
				continue
			if _place(sim, String(blk[0]), 6, row, cfg):
				acted += 1
	# 4) 辅助/群攻补到第 2 列
	if cfg.pick == "tip" and not other.is_empty():
		for row in order:
			if sim.main_plant_at(2, row) != null:
				continue
			if _place(sim, String(other[0]), 2, row, cfg):
				acted += 1
				break
	# 5) 灰烬/一次性卡：只打已经进到第 3 列的恶客
	if bool(cfg.ash) and not ash.is_empty():
		for z in sim.zombies:
			if not z.alive() or String(z.boss_role) != "":
				continue
			if z.pos.x > G.BOARD_X + G.CELL_W * 4.0:
				continue
			var col := clampi(floori((z.pos.x - G.BOARD_X) / G.CELL_W), 0, G.COLS - 1)
			for t in ash:
				if _place(sim, String(t), col, int(z.row), cfg):
					acted += 1
					break
	# 6) 升级：一路走到底
	if bool(cfg.upgrade) and sim.time >= float(cfg.upgrade_delay):
		var quota := 1 if String(cfg.pick) == "tip" and sim.time < 120.0 else 3
		for p in sim.plants:
			if p.dead or quota <= 0:
				continue
			if not _is_attack(String(p.type)):
				continue
			for route in [1, 2, 3]:
				var st := sim.upgrade_status(p, route)
				if bool(st.get("ok", false)) and sim.sun >= int(st.get("cost", 9999)) + int(cfg.reserve):
					var res := sim.try_upgrade(p, route, p.pos)
					if bool(res.get("ok", false)):
						upgrades += 1
						acted += 1
						quota -= 1
					break
	return acted


func _count_role(sim: Sim, role: String) -> int:
	var n := 0
	for p in sim.plants:
		if not p.dead and _role(String(p.type)) == role:
			n += 1
	return n


func _row_attackers(sim: Sim, row: int) -> int:
	var n := 0
	for p in sim.plants:
		if not p.dead and int(p.row) == row and _is_attack(String(p.type)):
			n += 1
	return n


func _pressure(sim: Sim, row: int) -> float:
	var v := 0.0
	for z in sim.zombies:
		if z.alive() and int(z.row) == row:
			v += 1000.0 / maxf(10.0, z.pos.x - G.BREACH_X)
	return v


func _place(sim: Sim, type: String, col: int, row: int, cfg: Dictionary) -> bool:
	if col < 0 or col >= G.COLS or row < 0 or row >= sim.rows:
		return false
	var idx := _card_index(sim, type)
	if idx < 0 or float(sim.cards[idx].cd) > 0.0:
		return false
	if sim.sun < _cost(type) + int(cfg.reserve):
		return false
	if sim.main_plant_at(col, row) != null:
		return false
	var tile := sim.tile_at(col, row)
	if String(tile.get("kind", "")) == "water" and type != "lily":
		if not bool(cfg.water):
			return false
		if sim.lily_at(col, row) == null:
			# 先铺浮台：本次操作算作铺台，不做递归，避免栈溢出
			var lidx := _card_index(sim, "lily")
			if lidx < 0 or sim.sun < _cost("lily") or float(sim.cards[lidx].cd) > 0.0:
				return false
			if not bool(sim.can_place_at("lily", col, row).get("ok", false)):
				return false
			return sim.try_place_card(lidx, col, row, Vector2.ZERO)
	if not bool(sim.can_place_at(type, col, row).get("ok", false)):
		return false
	return sim.try_place_card(idx, col, row, Vector2.ZERO)
