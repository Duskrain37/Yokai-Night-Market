extends RefCounted

const Geo = preload("res://scripts/geo.gd")
const MAPS := {
	"street_fireline": "street", "market_charter": "market", "water_stele": "water",
	"island_tide_ward": "island", "cavern_fill_pit": "cavern", "cavern_heavy_gate": "cavern",
	"sky_cloud_cable": "sky", "sky_skywalk": "sky", "theatre_charter": "theatre",
	"theatre_balcony": "theatre", "market_pick_lamps": "ghostmarket",
}
const TIMED := [
	"street_fireline", "market_charter", "water_stele", "island_tide_ward",
	"cavern_heavy_gate", "sky_cloud_cable", "theatre_charter", "market_pick_lamps",
]
const CHOSEN := ["cavern_fill_pit", "sky_skywalk", "theatre_balcony", "market_pick_lamps"]
const FIRELINE_X := Geo.BOARD_X + 8.0 * Geo.CELL_W
const CELL_TERRAINS := ["filled_pits", "cleared_rocks", "skywalk", "balconies"]
static var _desktop := not OS.has_feature("android") and not "--mobile" in OS.get_cmdline_user_args()


static func map_key(sim) -> String:
	return "street" if bool(sim.level.get("special", false)) else String(sim.level.get("map", ""))


static func eligible(sim, id: String) -> bool:
	if not _desktop or not sim.endless_active or sim.endless_wave < 8 or MAPS.get(id, "") != map_key(sim):
		return false
	var until := int(sim.endless_shop.get("until", {}).get(id, 0))
	if id in TIMED and until > sim.endless_cleared_waves:
		return false
	if id in ["sky_skywalk", "theatre_balcony"] and int(sim.endless_shop.get("counts", {}).get(id, 0)) >= 2:
		return false
	return id not in CHOSEN or not choices(sim, id).is_empty()


static func active(sim, id: String) -> bool:
	return _desktop and sim.endless_active and sim.endless_wave > 0 and sim.endless_wave <= int(sim.endless_shop.get("until", {}).get(id, 0))


static func encode_cell(col: int, row: int) -> String:
	return "%d:%d" % [row, col]


static func decode_cell(key: String) -> Vector2i:
	var parts := key.split(":")
	return Vector2i(int(parts[1]), int(parts[0])) if parts.size() == 2 else Vector2i(-1, -1)


static func has_cell(sim, terrain: String, col: int, row: int) -> bool:
	if not _desktop or not sim.endless_active:
		return false
	var cells: Dictionary = sim.endless_shop.get("terrain", {}).get(terrain, {})
	return not cells.is_empty() and cells.has(encode_cell(col, row))


static func choices(sim, id: String) -> Array:
	if not _desktop or not sim.endless_active or MAPS.get(id, "") != map_key(sim):
		return []
	if id == "market_pick_lamps":
		return [{"key": 0, "label": "第一、二行的市灯"}, {"key": 1, "label": "第三、四行的市灯"}, {"key": 2, "label": "第五、六行的市灯"}]
	if id not in ["cavern_fill_pit", "sky_skywalk", "theatre_balcony"]:
		return []
	var cells: Array = []
	for row in sim.rows:
		for col in Geo.COLS:
			var kind := String(sim.tile_at(col, row).kind)
			var available := false
			match id:
				"cavern_fill_pit":
					available = kind == "pit"
				"sky_skywalk":
					available = col < 6 and kind == "walkway" and _sky_anchor_open(sim, col, row)
				"theatre_balcony":
					available = col in [6, 7] and kind == "walkway" and not has_cell(sim, "balconies", col, row)
			if available:
				cells.append({"key": encode_cell(col, row), "label": "第 %d 行第 %d 列" % [row + 1, col + 1]})
	if id != "sky_skywalk":
		return cells
	var pairs: Array = []
	for i in cells.size():
		for j in range(i + 1, cells.size()):
			pairs.append({"key": cells[i].key + "|" + cells[j].key, "label": "%s、%s" % [cells[i].label, cells[j].label]})
	return pairs


static func _sky_anchor_open(sim, col: int, row: int) -> bool:
	if sim.main_plant_at(col, row) != null or sim.lily_at(col, row) != null:
		return false
	for plant in sim.plants:
		if (not plant.dead and plant.row == row and plant.cloud_group >= 0
				and col >= plant.cloud_cell and col <= plant.cloud_cell + 2):
			return false
	return true


static func _mark_cell(terrain: Dictionary, tag: String, key: String) -> void:
	if not terrain.has(tag):
		terrain[tag] = {}
	terrain[tag][key] = true


static func apply(sim, id: String, payload: Dictionary) -> void:
	var state: Dictionary = sim.endless_shop
	var terrain: Dictionary = state.get_or_add("terrain", {})
	var changed := ""
	if id in TIMED:
		state.get_or_add("until", {})[id] = sim.endless_wave + 4
	if payload.has("target"):
		state.get_or_add("targets", {})[id] = payload.target
	match id:
		"market_charter":
			terrain["charter_reward"] = 600 + 100 * int(state.get("k", sim.endless_boss_kills))
			for cargo in sim.shore.state.cargo:
				cargo.removed = true
			sim.shore.sync_tiles()
		"water_stele":
			terrain["stele_protected"] = {}
			sim.shore.state.get_or_add("stele_previous_flow", int(sim.shore.state.flow))
			sim.shore.state.flow = 0
			sim.shore.state.flow_at = -1.0
		"island_tide_ward":
			if not terrain.has("cleared_rocks"):
				changed = "cleared_rocks"
				terrain["cleared_rocks"] = {}
				for row in sim.rows:
					for col in Geo.COLS:
						if sim.tile_at(col, row).kind == "obstacle":
							_mark_cell(terrain, "cleared_rocks", encode_cell(col, row))
		"cavern_fill_pit":
			changed = "filled_pits"
			_mark_cell(terrain, "filled_pits", String(payload.target))
		"sky_skywalk":
			changed = "skywalk"
			for key in String(payload.target).split("|"):
				_mark_cell(terrain, "skywalk", key)
		"theatre_balcony":
			changed = "balconies"
			_mark_cell(terrain, "balconies", String(payload.target))
	if not changed.is_empty():
		sync_permanent(sim, changed)


static func sync_permanent(sim, changed := "") -> void:
	if not _desktop or not sim.endless_active:
		return
	var terrain: Dictionary = sim.endless_shop.get("terrain", {})
	for tag in CELL_TERRAINS:
		if not changed.is_empty() and tag != changed:
			continue
		for key in terrain.get(tag, {}):
			var cell := decode_cell(String(key))
			if cell.x < 0 or cell.x >= Geo.COLS or cell.y < 0 or cell.y >= sim.rows:
				continue
			sim.tiles[cell.y][cell.x] = {"kind": "land", "obj": 0, "water": ""}
	if terrain.has("filled_pits") and changed in ["", "filled_pits"]:
		sim.shore.state.bridges = sim.shore.state.bridges.filter(func(bridge):
			return not has_cell(sim, "filled_pits", int(bridge.col), int(bridge.row)))
		sim.ruin_craters = sim.ruin_craters.filter(func(crater):
			return not has_cell(sim, "filled_pits", int(crater.c), int(crater.r)))


static func mark_fireline(sim, guest) -> void:
	if guest.pos.x >= FIRELINE_X:
		if guest.shop_fireline_state == 0:
			guest.shop_fireline_state = 1
		return
	if guest.shop_fireline_state != 1:
		return
	guest.shop_fireline_state = 2
	sim.apply_burn(guest, 4.0, minf(float(guest.max_hp) * .015, 220.0), "长明火栏")
	sim.apply_vulnerable(guest, 4.0, .15, "长明火栏")
	sim.ring(guest.pos + Vector2(0, 13), Color("#ef8e55"), 32.0, .4)


static func barge_protected(sim, plant) -> bool:
	if plant.row not in [1, 3] or not active(sim, "water_stele"):
		return false
	var lily = sim.lily_at(plant.col, plant.row)
	if lily == null:
		return false
	var uses: Dictionary = sim.endless_shop.terrain.get_or_add("stele_protected", {})
	if int(uses.get(lily.uid, -1)) == sim.endless_wave:
		return false
	uses[lily.uid] = sim.endless_wave
	return true


static func push_rightmost(sim, row: int) -> void:
	var rightmost = null
	for guest in sim.zombies:
		if (guest.alive() and guest.boss_role.is_empty() and not guest.is_large() and guest.row == row
				and (rightmost == null or guest.pos.x > rightmost.pos.x)):
			rightmost = guest
	if rightmost != null:
		sim.move_zombie(rightmost, 1.2, false)


static func gate_release(sim, row: int) -> void:
	for guest in sim.zombies:
		if guest.alive() and guest.row == row and guest.boss_role.is_empty() and not guest.is_large():
			sim.move_zombie(guest, .8, false)
			sim.apply_slow(guest, 3.0, .35, "重闸锁幽")
