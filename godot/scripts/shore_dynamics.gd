extends RefCounted
## 河埠到冥判窟的地图事件。时钟走战斗时间；独立随机流不扰动现有出怪抽签。
const Geo = preload("res://scripts/geo.gd")
const Content = preload("res://data/content.gd")
const ShopTerrain = preload("res://scripts/endless_shop_terrain.gd")
const DOCK_ROWS := [1, 4]
const CHANNEL_ROWS := [1, 3]
const ALL_LANES := [0, 1, 2, 3, 4, 5]
const BRIDGE_COLS := [[4, 6, 7], [6, 7]]
const CAVE_GATE_X := Geo.BOARD_X + 8.0 * Geo.CELL_W + 9.0
const FIRST_WATER := [7, 8, 9, 9, 8, 7]
const TIMBER_GUEST := "timber-bearer"

var owner: WeakRef
var rng := RandomNumberGenerator.new()
var state: Dictionary = {}

func _init(sim) -> void:
	owner = weakref(sim)

func setup() -> void:
	var s = owner.get_ref()
	rng.seed = hash("shore:%d:%d" % [s.level_id, int(s.level.get("fixed_seed", 0))])
	state = {"cargo": [], "boats": [], "next_cargo": false, "mats": [], "flow": 0,
		"flow_at": -1.0, "flow_next": 1, "wet": true, "tide_previous_stayed": false,
		"tide_at": -1.0, "tide_next": true, "tide_anim": -10.0, "tide_text": "", "tide_text_until": -1.0,
		"gate_row": -1, "gate_start": -10.0, "gate_until": -10.0,
		"gate_ready": 0.0, "bridges": [], "wood": 0, "timber_dropped": [], "group": -1}
	match map_key():
		"island":
			state.wet = false
		"market":
			var slots: Array = []
			for row in s.rows:
				for col in range(5, 9):
					if s.tiles[row][col].kind == "blocked":
						state.cargo.append({"col": col, "row": row, "removed": false})
					else: slots.append(Vector2i(col, row))
			for i in mini(slots.size(), 2):
				var cell: Vector2i = slots.pop_at(rng.randi_range(0, slots.size() - 1))
				state.cargo.append({"col": cell.x, "row": cell.y, "removed": false})
			sync_tiles()
		"water":
			for row in CHANNEL_ROWS:
				var ends: Array = []
				for cols in [range(1, 4), range(7, 4, -1)]:
					for col in cols:
						if s.tiles[row][col].kind == "water":
							ends.append(col)
							break
				if ends.size() == 2:
					state.mats.append({"row": row, "ends": ends, "current": 0, "to": 0, "start": -2.0, "end": -1.0, "uid": ""})
		"cavern":
			for row in BRIDGE_COLS.size():
				for col in BRIDGE_COLS[row]:
					if s.tiles[row][col].kind == "pit":
						state.bridges.append({"col": col, "row": row, "intact": true, "at": -10.0})
			sync_tiles()

func map_key() -> String:
	return String(owner.get_ref().level.get("map", ""))

func sync_tiles() -> void:
	var s = owner.get_ref()
	match map_key():
		"market":
			for c in state.cargo:
				s.tiles[int(c.row)][int(c.col)] = {"kind": "land" if c.removed else "blocked", "obj": 0, "water": ""}
		"cavern":
			for b in state.bridges:
				s.tiles[int(b.row)][int(b.col)] = {"kind": "bridge" if b.intact else "pit", "obj": 0, "water": ""}

func save() -> Dictionary:
	return {"state": state, "rng": str(rng.state)}

func restore(data: Dictionary, _wave_count: int) -> void:
	if data.has("state"):
		state.merge(Dictionary(data.state).duplicate(true), true)
		for key in state.keys():
			if String(key).begins_with("fog_"):
				state.erase(key)
		rng.state = int(data.get("rng", str(rng.state)))
	else:
		# Old mid-battle saves keep their original terrain until the next run.
		state["legacy"] = true
		state.cargo.clear(); state.mats.clear(); state.bridges.clear()
		var s = owner.get_ref()
		s.tiles = s._make_tiles()
	sync_tiles()

func enabled() -> bool:
	return not bool(state.get("legacy", false)) and map_key() in ["market", "water", "island", "cavern"]

func boss_group(group: int) -> bool:
	var s = owner.get_ref()
	if s.training or s.tutorial != null: return false
	return (String(s.level.get("boss_id", "")) != "" and group == int(s.level.get("wave_groups", 0)) - 1) or (String(s.level.get("mid_boss", "")) != "" and group == 3)

func on_batch(index: int) -> void:
	if not enabled(): return
	var s = owner.get_ref()
	var group: int = index / 3
	var sub := index % 3
	state.group = group
	match map_key():
		"market":
			if sub == 0 and not boss_group(group):
				var row: int = DOCK_ROWS[rng.randi_range(0, 1)]
				var charter_reward: int = int(s.endless_shop.terrain.get("charter_reward", 0)) if ShopTerrain.active(s, "market_charter") else 0
				var boat := {"row": row, "cargo": bool(state.next_cargo) and charter_reward == 0, "phase": "in", "at": s.time,
					"until": s.time + 3.0, "haul": {}, "reward": 0}
				if charter_reward > 0:
					boat["charter_reward"] = charter_reward
				state.boats.append(boat)
				state.next_cargo = not bool(state.next_cargo)
		"water":
			var cycle: int = int(state.flow_next)
			if index + 1 >= ceili(4.5 * cycle):
				state.flow_next = cycle + 1
				if not ShopTerrain.active(s, "water_stele"):
					state.flow_at = s.time + 6.0
					s.sfx("wave")
		"island":
			if sub == 1:
				var wet := bool(state.wet)
				var next := wet if group == 0 else (not wet if group == 1 or bool(state.tide_previous_stayed) else bool(rng.randi_range(0, 1)))
				state.tide_previous_stayed = next == wet
				if next != wet:
					state.tide_at = s.time + 8.0
					state.tide_next = next
					state.tide_text = "涨潮将至" if next else "退潮将至"
					state.tide_text_until = state.tide_at
					s.sfx("wave")
		"cavern":
			var bridge_break: bool = group % 3 == 2 if s.endless_active else group in [2, 5]
			var timber_arrival: bool = group % 3 == 0 if s.endless_active else (
				group in [3, 6] and int(s.level.get("wave_groups", 0)) > group + 1)
			if sub == 0 and bridge_break:
				var standing: Array = state.bridges.filter(func(b): return bool(b.intact))
				if not standing.is_empty():
					var b: Dictionary = standing[rng.randi_range(0, standing.size() - 1)]
					b.intact = false; b.at = s.time
					sync_tiles()
					s.sfx("armor_break")
			if sub == 2 and timber_arrival:
				var row: int = rng.randi_range(0, 1)
				s.spawn_queue.append({"type": TIMBER_GUEST, "row": row, "wave_no": index, "t": s.time + .75, "boss_wave": false, "shore_timber": true})

## 首次回流挑同一批来客在两条渠入场，保留本批总耐久预算。
func pair_first_current(entries: Array, index: int) -> void:
	if index != 4 or not enabled() or map_key() != "water" or float(state.flow_at) < 0: return
	var swimmers := entries.filter(func(entry):
		var guest: Dictionary = Content.ZOMBIES.get(String(entry.type), {})
		return guest.get("tier", "h") != "h" and not guest.get("land_only", false) and not guest.get("large", false))
	if swimmers.is_empty(): return
	if swimmers.size() == 1:
		var twin: Dictionary = swimmers[0].duplicate()
		twin.mass_scale = float(twin.get("mass_scale", 1.0)) * .5
		swimmers[0].mass_scale = twin.mass_scale
		swimmers.append(twin); entries.append(twin)
	var when := maxf(float(state.flow_at), maxf(float(swimmers[0].t), float(swimmers[1].t)))
	for i in CHANNEL_ROWS.size():
		swimmers[i].row = CHANNEL_ROWS[i]
		swimmers[i].t = when + i * .12

func tick() -> void:
	if not enabled(): return
	var s = owner.get_ref()
	match map_key():
		"market": _step_boats(s)
		"water":
			if state.has("stele_previous_flow") and not ShopTerrain.active(s, "water_stele"):
				state.flow = int(state.stele_previous_flow)
				state.erase("stele_previous_flow")
			if float(state.flow_at) >= 0 and s.time >= float(state.flow_at):
				state.flow_at = -1.0
				state.flow = -1 if int(state.flow) > 0 else 1
			for mat in state.mats: _step_mat(s, mat)
		"island":
			if float(state.tide_at) >= 0 and s.time >= float(state.tide_at):
				state.tide_at = -1.0
				state.wet = bool(state.tide_next)
				state.tide_anim = s.time
				state.tide_text = "涨潮了" if state.wet else "退潮了"
				state.tide_text_until = s.time + 3.6
				s.sfx("splash")
		"cavern":
			if bool(state.get("gate_shock", false)) and s.time >= float(state.gate_until):
				state.erase("gate_shock")
				ShopTerrain.gate_release(s, int(state.gate_row))

func _step_boats(s) -> void:
	var active: Array = []
	for b in state.boats:
		var row := int(b.row)
		match String(b.phase):
			"in":
				if s.time >= float(b.until): b.phase = "wait"; b.at = s.time; b.until = s.time + 8.0
			"wait":
				var occupied: bool = s.zombies.any(func(z): return z.alive() and z.row == row and z.pos.x >= Geo.BOARD_X + Geo.CELL_W * 7 and z.pos.x <= Geo.BOARD_X + Geo.BOARD_W + 15)
				if (not occupied or b.has("charter_reward")) and s.time <= float(b.until):
					b.phase = "dock"; b.at = s.time; b.until = s.time + 1.0
				elif s.time >= float(b.until):
					b["leave_from_wait"] = true
					b.phase = "leave"; b.at = s.time; b.until = s.time + 2.4
			"dock":
				if s.time >= float(b.until):
					if bool(b.cargo):
						var cargo: Array = state.cargo.filter(func(c): return not c.removed and not c.has("hauled_at"))
						if not cargo.is_empty():
							var item: Dictionary = cargo[rng.randi_range(0, cargo.size() - 1)]
							item.hauled_at = s.time
							b.haul = {"col": item.col, "row": item.row}
					else:
						b.reward = s.gain_incense(int(b.get("charter_reward", 300)))
						if b.has("charter_reward"):
							ShopTerrain.push_rightmost(s, row)
						s.float_text(Vector2(Geo.BOARD_X + Geo.BOARD_W - 34, s.row_y(row) - 55), "香船送来 %d 香火" % int(b.reward), Color("#f4c87d"), 19, 1.5)
					b.phase = "unload"; b.at = s.time; b.until = s.time + 1.25
			"unload":
				if s.time >= float(b.until):
					if not b.haul.is_empty():
						for item in state.cargo:
							if item.col == b.haul.col and item.row == b.haul.row: item.removed = true
						sync_tiles()
					b.phase = "leave"; b.at = s.time; b.until = s.time + 2.4
			"leave":
				if s.time >= float(b.until): continue
		active.append(b)
	state.boats = active

func mat_on(col: int, row: int) -> Dictionary:
	if not enabled() or map_key() != "water": return {}
	for m in state.mats:
		if int(m.row) == row and int(m.ends[int(m.current)]) == col: return m
	return {}

func transit(plant) -> bool:
	if not enabled() or map_key() != "water": return false
	var s = owner.get_ref()
	return state.mats.any(func(m): return m.uid == plant.uid and float(m.end) > s.time)

func _step_mat(s, m: Dictionary) -> void:
	if float(m.end) < 0.0: return
	var row := int(m.row)
	var current := int(m.ends[int(m.current)])
	var dest := int(m.ends[int(m.to)])
	var plant = s.main_plant_at(current, row)
	if plant == null or plant.uid != m.uid or plant.dead: plant = null
	var f := smoothstep(0.0, 1.0, (s.time - float(m.start)) / maxf(.001, float(m.end) - float(m.start)))
	if plant != null: plant.pos = s.cell_pos(current, row).lerp(s.cell_pos(dest, row), f)
	if s.time >= float(m.end):
		if s.main_plant_at(dest, row) == null and s.lily_at(dest, row) == null:
			m.current = m.to
			if plant != null:
				s.cells[row][current] = null; s.cells[row][dest] = plant
				plant.col = dest; plant.pos = s.cell_pos(dest, row)
		elif plant != null: plant.pos = s.cell_pos(current, row)
		m.end = -1.0; m.uid = ""

func moving_target(col: int, row: int) -> bool:
	if not enabled() or map_key() != "water": return false
	for m in state.mats:
		if int(m.row) == row and float(m.end) >= 0 and int(m.ends[int(m.to)]) == col: return true
	return false

func click(cell: Vector2i, point: Vector2 = Vector2.INF) -> bool:
	if not enabled() or cell.x < 0: return false
	var s = owner.get_ref()
	var col := cell.x; var row := cell.y
	if map_key() == "water":
		for m in state.mats:
			if int(m.row) != row or col != int(m.ends[1 - int(m.current)]): continue
			if float(m.end) >= 0 or s.main_plant_at(col, row) != null or s.lily_at(col, row) != null:
				var reason := "浮席正在移动" if float(m.end) >= 0 else "这个泊位已有草木"
				s.deny(reason, s.cell_pos(col, row)); return true
			var plant = s.main_plant_at(int(m.ends[int(m.current)]), row)
			m.uid = "" if plant == null else plant.uid
			m.to = 1 - int(m.current); m.start = s.time; m.end = s.time + 1.55
			s.sfx("splash")
			return true
	elif map_key() == "cavern":
		for b in state.bridges:
			if int(b.col) != col or int(b.row) != row or b.intact: continue
			if point != Vector2.INF and absf(point.x-Geo.screen_cell_center(col,row,s.rows).x)>45: continue
			if int(state.wood) == 0:
				s.deny("还需要 1 份木材才能补桥", s.cell_pos(col,row)); return true
			state.wood = int(state.wood) - 1; b.intact = true; b.at = s.time
			sync_tiles(); s.sfx("upgrade")
			return true
		var foot := Geo.to_screen(Vector2(Geo.BOARD_X+8.0*Geo.CELL_W+9.0,s.row_y(row)),s.rows)
		if row < 4 and col in [7,8] and (point == Vector2.INF or (absf(point.x-foot.x)<34 and point.y<foot.y+23 and point.y>foot.y-63)):
			if s.boss != null and s.boss.alive():
				s.deny("恶首在场时不能放下石闸", s.cell_pos(col, row)); return true
			if s.time < float(state.gate_ready):
				s.deny("石闸还要等 %d 秒" % ceili(float(state.gate_ready) - s.time), s.cell_pos(col, row)); return true
			var heavy := ShopTerrain.active(s, "cavern_heavy_gate")
			state.gate_row = row; state.gate_start = s.time
			state.gate_until = s.time + (10.0 if heavy else 5.0)
			state.gate_ready = s.time + (15.0 if heavy else 30.0)
			if heavy:
				state["gate_shock"] = true
			else:
				state.erase("gate_shock")
			s.sfx("armor_break")
			return true
	return false

func bridge_wood(z) -> void:
	if not enabled() or map_key() != "cavern" or z.type != TIMBER_GUEST or not z.shore_timber: return
	var s = owner.get_ref()
	if z.wave_no in state.timber_dropped: return
	if s.endless_active:
		z.shore_timber = false
	else:
		state.timber_dropped.append(z.wave_no)
	state.wood = int(state.wood) + 1
	s.float_text(z.pos + Vector2(0, -35), "获得 1 份补桥木材", Color("#ddbf90"), 19, 1.6)

const TIDE_TURN_TIME := 2.1

func water_column(row: int) -> int:
	return mini(7, FIRST_WATER[row]) if bool(state.get("wet", true)) else FIRST_WATER[row]

func flooded(col: int, row: int) -> bool:
	if not enabled() or map_key() != "island" or row < 0 or row >= ALL_LANES.size():
		return false
	var edge := waterline(row)
	return edge < Geo.COLS and float(col) + 0.5 >= edge

func waterline(row: int) -> float:
	var boundary := float(water_column(row))
	if float(state.tide_at) >= 0:
		var s = owner.get_ref()
		var age: float = s.time - (float(state.tide_at) - TIDE_TURN_TIME)
		var next: int = mini(7, FIRST_WATER[row]) if bool(state.tide_next) else FIRST_WATER[row]
		boundary = lerpf(boundary,float(next),smoothstep(0.0, TIDE_TURN_TIME, age))
	return boundary

func over_water(z, _col: int) -> bool:
	if not enabled() or map_key() != "island" or z.boss_role != "" or z.row < 0 or z.row >= ALL_LANES.size():
		return false
	var boundary := waterline(z.row)
	return boundary < Geo.COLS - .001 and z.pos.x >= Geo.BOARD_X + boundary * Geo.CELL_W

func arrival_water_rows() -> Array:
	return ALL_LANES.filter(func(lane): return waterline(int(lane)) < Geo.COLS - 0.001)

func speed(z) -> float:
	if not enabled() or z.boss_role != "" or z.type == "wave-herald": return 1.0
	if z.type == "freight-yokel" and map_key() == "market":
		var s = owner.get_ref()
		var next := floori((z.pos.x - Geo.BOARD_X) / Geo.CELL_W) - 1
		if next >= 0 and next < 9 and s.tiles[z.row][next].kind == "blocked": return 1.35
	if map_key() == "water" and z.row in CHANNEL_ROWS and z.water_entered and not owner.get_ref()._guest_airborne(z):
		if ShopTerrain.active(owner.get_ref(), "water_stele"):
			return 0.75
		return 1.2 if int(state.flow) * (1 if z.row == 1 else -1) > 0 else (.7 if int(state.flow) != 0 else 1.0)
	return 1.0

func stop_position(z, next_x: float) -> float:
	if not enabled() or map_key() != "cavern" or z.row != int(state.gate_row) or z.water_entered or z.boss_role != "": return next_x
	var s = owner.get_ref()
	if s.time >= float(state.gate_until) or s._guest_airborne(z): return next_x
	return maxf(next_x, CAVE_GATE_X) if z.pos.x >= CAVE_GATE_X else next_x

