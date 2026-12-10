## 标定用：用项目自带 QaBot（推荐最优解固定夹具）跑同一批关卡，判断「打不过」是游戏难度还是我的玩家模型太弱。
extends SceneTree

const Bot = preload("res://tools/qa_bot.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var levels: Array = []
	var diff := "normal"
	for a in args:
		if a.begins_with("--levels="):
			for p in a.substr(9).split(","):
				levels.append(int(p))
		elif a.begins_with("--diff="):
			diff = a.substr(7)
	if levels.is_empty():
		for w in range(1, 9):
			for n in range(5):
				levels.append(Content.level_id_for(w, n))
	for id in levels:
		var r: Dictionary = Bot.play(int(id), 7, diff)
		print("BOT ", JSON.stringify({
			"level": id, "diff": diff, "outcome": r["outcome"],
			"time": snappedf(float(r["sim"].time), 0.1),
			"kills": int(r["sim"].kills), "lost": int(r["sim"].plants_lost),
			"sun": int(r["sim"].sun),
		}))
	print("DONE")
	quit()
