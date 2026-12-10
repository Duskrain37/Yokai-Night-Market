extends SceneTree

const FoxCases = preload("res://tools/qa_fox_cases.gd")
const LanternCases = preload("res://tools/qa_lantern_ultimate_cases.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check("ultimate-cat" not in Content.PLANT_ORDER and "ultimate-lantern" not in Content.PLANT_ORDER,
		"终极形态仅通过终极进化获得")
	_check(int(Content.PLANTS["ultimate-cat"].hp) == 1600 and int(Content.PLANTS["ultimate-lantern"].hp) == 2200,
		"焚夜九尾与不夜灯尊耐久")
	FoxCases.run(_check)
	LanternCases.run(_check)
	print("ULTIMATE DUO TOTAL ", passed + failed, " FAILURES ", failed)
	quit(1 if failed else 0)


func _check(condition: bool, caption: String) -> void:
	if condition:
		passed += 1
		print("PASS ", caption)
	else:
		failed += 1
		printerr("FAIL ", caption)
