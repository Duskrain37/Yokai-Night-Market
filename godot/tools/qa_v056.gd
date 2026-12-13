extends SceneTree
var checks=[]
var failures=0
func check(label: String,ok: bool):
	checks.append({"name":label,"ok":ok})
	if not ok:failures+=1;printerr("FAIL ",label)
func same(a,b) -> bool:
	return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func map_rules(day: Dictionary) -> Dictionary:
	var rules := day.duplicate()
	rules.erase("blurb")
	return rules
func _init():run.call_deferred()
func run():
	var old=JSON.parse_string(FileAccess.get_file_as_string("res://tools/fixtures/v055-balance.json"))
	if not old is Dictionary or not old.has_all(["plants", "trees", "effects", "zombies", "days", "recommendations"]):
		printerr("FAIL 无法读取 v0.5.5 平衡基线")
		quit(1)
		return
	var rewritten={"shooter":[0,2],"lion":[1,2],"torch":[0,1,2],"judge":[0,1,2],"year-banyan":[1],"soul-casket":[1]}
	var roles={"cash-pod":"产能","shooter":"射弹","censer":"群攻","umbrella":"近战","cat":"追魂","shell":"防御","lobber":"抛弹","torch":"辅助","star":"射弹","needle":"射弹","judge":"辅助","lily":"辅助","firework":"抛弹","dragon":"群攻","sky-kite":"抛弹","ember-cicada":"追魂","herb-gourd":"辅助","reed-chime":"群攻","soul-casket":"辅助"}
	check("v0.5.5 基线草木全部保留在选卡池", old.plants.keys().all(func(id): return Content.PLANTS.has(id) and id in Content.PLANT_ORDER))
	for type in old.plants:
		# 镇霄炮的后续重做由 v0.6.1 专项覆盖。只比较冻结基线中的草木。
		if type == "sky-mortar" or not Content.PLANTS.has(type):
			continue
		var now=Content.PLANTS[type].duplicate(true);var before=old.plants[type].duplicate(true)
		match type:
			"year-banyan":before.cost=125
			"dragon":before.cost=350;before.hp=450
			"sky-kite":before.cost=225
			"star":before.star.damage=28.0;before.star.interval=1.4
			"censer":before.censer.damage=50.0;before.censer.radius=156.0
		if roles.has(type):before.role=roles[type]
		check(type+"本体仅改变获批数字与类型",same(now,before))
		var paths=Upgrades.paths_for(type);var previous=old.trees.get(type,[])
		check(type+"进化路数保持",paths.size()==previous.size())
		for i in mini(paths.size(), previous.size()):
			if i in rewritten.get(type,[]):continue # 数值与实际机制由qa_v061逐项覆盖
			var a=paths[i].duplicate(true);var b=previous[i].duplicate(true)
			if type == "umbrella" and i == 1:
				# 终极进化复用「愿力」一词，原路线仅改显示名。
				b.name = "伞盾"
				b.tiers[2].name = "满盾"
			# 说明文案可审校。费用、名称和其他机制字段仍逐项比较。
			for tier in a.tiers:
				tier.erase("desc")
			for tier in b.tiers:
				tier.erase("desc")
			check(type+"路线%d费用与机制保持"%i,same(a,b))
		var effects=Upgrades.EFFECTS.get(type,{}).duplicate(true);var prev=old.effects.get(type,{}).duplicate(true)
		if type in ["star","censer"]:
			for key in (["damage","interval"] if type=="star" else ["radius","interval"]):prev[key]=effects[key]
		elif type in ["reed-chime","soul-casket"]:prev=effects
		if type not in ["shooter","lion","torch","judge","soul-casket","wish-till","ember-cicada","herb-gourd"]:
			check(type+"效果表无越权变更",same(effects,prev))
	# 后续新增客种以及孤灯屿潮汐仍由地图专项覆盖。冻结客种必须逐个保留。
	check("v0.5.5 基线恶客保持", old.zombies.keys().all(func(id):
		return Content.ZOMBIES.has(id) and same(Content.ZOMBIES[id], old.zombies[id])))
	var weeks := Content.DAYS.slice(0, old.days.size())
	check("前五周地图配置与原推荐保持", same(weeks.map(map_rules), old.days.map(map_rules))
		and same(Content.LOADOUT_TIPS, old.recommendations)
		and weeks.all(func(day): return not String(day.get("blurb", "")).strip_edges().is_empty()))
	var s=Sim.new();s.setup(Content.get_level(1),Content.PLANT_ORDER.duplicate(),"easy",560)
	var reed=s.place_free("reed-chime",2,2);reed.timer=10
	for offset in [60,100,140]:
		var z=s.spawn_zombie("ghost",2,{"x":reed.pos.x+offset});z.hp=10000;z.max_hp=10000
	s._update_reed_chime(reed,0)
	check("篁音仍穿过束内全部三客",s.zombies.all(func(z):return z.hp==9958))
	check("篁音三阶数值",Upgrades.EFFECTS["reed-chime"]=={"damage":[42,49,56,70],"interval":[1.6,1.5,1.35,1.2],"slow":[0,.15,.25,.45]})
	check("灵枢增伤与复制率",Upgrades.EFFECTS["soul-casket"]=={"bonus":[.2,.35,.5,.5],"copy_chance":1.0})
	check("禁止非法双毕业搭配",not Upgrades.path_status("star",{1:3,2:2,3:0},2).ok)
	check("图鉴与实际基础一致",Almanac.plant_rows("reed-chime").any(func(row):return row.value=="42"))
	var news=JSON.parse_string(FileAccess.get_file_as_string("res://data/news_v056.json"))
	check("公告版本与获批七株齐备",news.version=="0.5.6" and news.sections[2].items.size()==7)
	var f=FileAccess.open("res://qa/v056-balance-tests.json",FileAccess.WRITE);f.store_string(JSON.stringify({"total":checks.size(),"failures":failures,"checks":checks},"  "));f.close()
	print("V056 TOTAL ",checks.size()," FAILURES ",failures);quit(0 if failures==0 else 1)
