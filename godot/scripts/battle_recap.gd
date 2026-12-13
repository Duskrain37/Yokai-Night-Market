extends RefCounted

var plants: Dictionary = {}
var intercepts: Array = []
var complete := true


func reset(rows: int) -> void:
	plants.clear()
	intercepts.resize(rows)
	intercepts.fill(0)
	complete = true


func register(plant) -> void:
	if not plants.has(plant.uid):
		plants[plant.uid] = {"uid": plant.uid, "type": plant.type, "name": String(plant.def.name),
			"row": plant.row + 1, "column": plant.col + 1, "damage": 0.0, "incense": 0, "repelled": 0}


func evolved(plant) -> void:
	if plants.has(plant.uid):
		plants[plant.uid].type = plant.type
		plants[plant.uid].name = String(plant.def.name)


func damage(uid: String, amount: float) -> void:
	if amount > 0.0 and plants.has(uid):
		plants[uid].damage += amount


func incense(uid: String, amount: int) -> void:
	if amount > 0 and plants.has(uid):
		plants[uid].incense += amount


func repel(uid: String) -> void:
	if plants.has(uid):
		plants[uid].repelled += 1


func save() -> Dictionary:
	return {"plants": plants.duplicate(true), "intercepts": intercepts.duplicate(), "complete": complete}


func restore(data: Dictionary, lane_breaches: Array) -> void:
	if data.is_empty():
		complete = false
		# An ongoing old run only counts crossings handled by a guardian.
		for row in mini(intercepts.size(), lane_breaches.size()):
			intercepts[row] = int(lane_breaches[row])
		return
	plants = Dictionary(data.get("plants", {})).duplicate(true)
	complete = bool(data.get("complete", true))
	var saved: Array = data.get("intercepts", [])
	for row in mini(intercepts.size(), saved.size()):
		intercepts[row] = int(saved[row])


func report(final_row: int, bosses: int) -> Dictionary:
	var lanes: Array = []
	for row in intercepts.size():
		lanes.append({"row": row + 1, "intercepts": int(intercepts[row]), "breach": final_row == row + 1})
	var result := {"rows": lanes, "plants": plants.values().duplicate(true), "damage": 0.0,
		"incense": 0, "repelled": 0, "bosses": bosses, "complete": complete}
	for plant in result.plants:
		result.damage += float(plant.damage)
		result.incense += int(plant.incense)
		result.repelled += int(plant.repelled)
	return result
