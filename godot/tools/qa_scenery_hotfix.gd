extends SceneTree
const Numbers=preload("res://scripts/combat_numbers.gd")
const ShorePaint=preload("res://scripts/shore_scenery.gd")
const ShoreRules=preload("res://scripts/shore_dynamics.gd")
const Chapter=preload("res://scripts/chapter_dynamics.gd")
const ChapterPaint=preload("res://scripts/chapter_scenery_view.gd")
var checks:Array=[]
var failures:=0
func check(label:String,ok:bool):
	checks.append({"name":label,"ok":ok})
	if not ok:failures+=1;printerr("FAIL ",label)
func fresh(week:int)->Sim:
	var s:=Sim.new();s.setup(Content.get_level(Content.level_id_for(week)),Content.PLANT_ORDER.duplicate(),"easy",7070);s.sun=99999;return s
func _initialize():run.call_deferred()
func run():
	var s:=fresh(7)
	for row in 6:
		check("第%d行7/8禁种9可种" % row,not s.can_place_at("shooter",6,row).ok and not s.can_place_at("shooter",7,row).ok and s.can_place_at("shooter",8,row).ok)
	for up in [true,false]:
		s=fresh(7);s.time=10;s.chapter.event_start=4;s.chapter.event_mode="guide";s.chapter.guide_up=up
		for row in 6:
			var z=s.spawn_zombie("ghost",row,{"x":Geo.BOARD_X+8*Geo.CELL_W})
			s.chapter.try_route(z)
			check("三组同时借道%s路%d" % [up,row],z.scene_route_active==((row%2==1)==up))
			if not z.scene_route_active:continue
			var from:int=z.row;var hp:float=z.hp;s.damage_zombie(z,20,true)
			check("借道半伤",is_equal_approx(hp-z.hp,10))
			z.pos.x-=Geo.CELL_W;s.chapter.step_route(z)
			check("两列中点连续且与绘制路径同坐标",is_equal_approx(z.pos.y,(s.row_y(from)+s.row_y(from^1))*.5))
			var saved:=Sim.new();saved.restore(JSON.parse_string(JSON.stringify(s.serialize())))
			var copy=saved.guest_uid(z.uid)
			check("中途保存不跳帧且方向不变",copy.pos.is_equal_approx(z.pos) and copy.scene_route_left==z.scene_route_left and saved.chapter.guide_up==up)
			z.pos.x=Geo.BOARD_X+6*Geo.CELL_W;s.chapter.step_route(z)
			check("走完两列才换行结束",not z.scene_route_active and z.row==(from^1))
	# More than the former cap of 4/6 must be affected.
	s=fresh(7);s.time=10;s.chapter.event_start=4;s.chapter.event_mode="guide";s.chapter.guide_up=true
	for i in 18:
		var z=s.spawn_zombie("ghost",1+(i%3)*2,{"x":Geo.BOARD_X+8*Geo.CELL_W});s.chapter.try_route(z)
	check("十八名恶客均引路，无四人上限",s.zombies.all(func(z):return z.scene_route_active))
	s=fresh(7);s.time=10;s.chapter.event_start=4;s.chapter.event_mode="haste"
	for i in 18:
		var z=s.spawn_zombie("ghost",i%6,{"x":Geo.BOARD_X+7.5*Geo.CELL_W});var x:float=z.pos.x
		s.update_zombies(.1)
		check("通道内第%d名全员加速" % i,is_equal_approx(x-z.pos.x,z.speed*.1*1.5))
		z.pos.x=Geo.BOARD_X+5.9*Geo.CELL_W
		check("离开通道不再加速",not s.chapter.haste_applies(z))
	var flier=s.spawn_zombie("sky-wick",4,{"x":Geo.BOARD_X+7.8*Geo.CELL_W})
	s.chapter.event_mode="guide";var flight_base:float=s.guest_attribute_factor(flier,"speed");s.chapter.event_mode="haste"
	check("飞行恶客属性移动也加速",is_equal_approx(s.guest_attribute_factor(flier,"speed"),flight_base*1.5))
	var large=s.spawn_zombie("mountain",2,{"x":Geo.BOARD_X+7*Geo.CELL_W})
	check("大型恶客也受催场影响",s.chapter.haste_applies(large))
	var old=s.spawn_zombie("ghost",1,{"x":Geo.BOARD_X+6.5*Geo.CELL_W});old.scene_route_active=true;old.scene_route_from=1;old.scene_route_to=0
	s.chapter.step_route(old);check("旧版单列中途存档仍沿原路径",is_equal_approx(old.pos.y,(s.row_y(0)+s.row_y(1))*.5))
	s=fresh(8);s.chapter.market_pair=1;s.chapter.event_start=10
	for item in [[10.0,"warning"],[17.3,"ignite"],[18.0,"lit"],[30.1,"extinguish"],[31.0,"dark"]]:
		s.time=item[0];check("市灯连续阶段"+item[1],s.chapter.lamp_pose(1).clip==item[1] and s.chapter.lamp_pose(0).clip=="dark")
	s.time=22;s.chapter.begin_market(2)
	check("新灯报信时旧灯独立熄灭",s.chapter.lamp_pose(1).clip=="extinguish" and s.chapter.lamp_pose(2).clip=="warning")
	var restored:=Sim.new();restored.restore(JSON.parse_string(JSON.stringify(s.serialize())))
	check("市灯熄灭中途读档连续",restored.chapter.lamp_pose(1).clip==s.chapter.lamp_pose(1).clip and is_equal_approx(restored.chapter.lamp_pose(1).key,s.chapter.lamp_pose(1).key) and is_equal_approx(restored.chapter.lamp_pose(1).light,s.chapter.lamp_pose(1).light))
	s.time=32;s.chapter.begin_market(2)
	check("同一盏重新报信也先自然熄灭",s.chapter.lamp_pose(2).clip=="extinguish")
	s.time=33;check("同灯熄灭后接续报信",s.chapter.lamp_pose(2).clip=="warning")
	_check_map_repairs()
	var n:=Numbers.new()
	check("伤害治疗皆无正负号",Numbers.text(140,false)=="140" and Numbers.text(140,true)=="140" and Numbers.text(.5,false)=="0.5")
	check("伤害与字号严格递增且有上限",Numbers.point_size(10,23,false)<Numbers.point_size(140,23,false) and Numbers.point_size(140,23,false)<Numbers.point_size(1000,23,false) and Numbers.point_size(999999,30,false)<=62)
	n.record("z1",Vector2(800,400),75,false,true);n.record("z1",Vector2(800,400),75,false,true);n.update(.21)
	check("连续伤害按实际累计，数值未变",n.entries.size()==1 and n.entries[0].amount==150)
	for i in 10:n.defeated(Vector2(800+i*2,400))
	n.update(.01);check("十名同时击退只有一个强反馈",n.finishes.size()==1 and n.finishes[0].count==10 and n.finishes[0].tier==3)
	n.mode="off";n.update(.01);check("关闭数字清理全部额外反馈",n.entries.is_empty() and n.finishes.is_empty() and not n.punch_requested)
	var initial := fresh(7)
	for row in 6:
		initial.place_free("shooter", 4, row)
		initial.spawn_zombie("ghost", row, {"x": Geo.BOARD_X + 7 * Geo.CELL_W})
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(initial.serialize()))
	var off := Sim.new()
	var on := Sim.new()
	off.restore(snapshot.duplicate(true))
	on.restore(snapshot.duplicate(true))
	off.vital_numbers.mode = "off"
	on.vital_numbers.mode = "large"
	for frame in 300:
		off.tick(.05);on.tick(.05)
	check("数字与群体反馈不改变战斗存档或随机数",JSON.stringify(off.serialize())==JSON.stringify(on.serialize()))
	var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/actor_motion.json"))
	for key in ["troupe","cloud-lamp","pact-lamp","lotus-lamp","impact-ink"]:
		var actor:Dictionary=catalog["scenery-"+key]
		for clip in actor.clips:check(key+"/"+clip+"独立32帧",actor.clips[clip].size()==32)
	var out:=FileAccess.open("res://qa/v070-scenery-mechanics.json",FileAccess.WRITE);out.store_string(JSON.stringify({"total":checks.size(),"failures":failures,"checks":checks},"  "))
	print("SCENERY TOTAL ",checks.size()," FAILURES ",failures);quit(0 if failures==0 else 1)


func _check_map_repairs() -> void:
	Geo.set_stage("day5")
	var cavern := fresh(5)
	var gate_x := ShoreRules.CAVE_GATE_X
	var guest := cavern.spawn_zombie("ghost", 1, {"x": gate_x + 25.0})
	cavern.shore.state.gate_row = 1
	cavern.shore.state.gate_start = 10.0
	cavern.shore.state.gate_until = 15.0
	cavern.time = 10.4
	check("冥判窟石闸绘制与阻拦共用同一落点", cavern.shore.stop_position(guest, gate_x-12.0) == gate_x)
	check("石闸降到实位并于解闸后抬起",
		is_zero_approx(ShorePaint.cave_gate_lowering(10.0,10.0,15.0))
		and is_equal_approx(ShorePaint.cave_gate_lowering(10.4,10.0,15.0),1.0)
		and is_zero_approx(ShorePaint.cave_gate_lowering(15.5,10.0,15.0)))
	check("石闸和木桥末帧钳制", ShorePaint.local_prop_frame(1.0)==31 and ShorePaint.local_prop_frame(1.5)==31)
	var frames := {"cave-gate-motion":Vector2i(208,320), "cave-gate-impact":Vector2i(256,128),
		"cave-bridge-break":Vector2i(208,152), "cave-bridge-repair":Vector2i(208,152)}
	for prop in frames:
		var size: Vector2i = frames[prop]
		var image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/scenery/shore/%s.webp" % prop))
		var unique: Dictionary = {}
		if image != null and image.get_size() == size * Vector2i(8,4):
			for frame in 32:
				var corner := Vector2i(frame%8, floori(frame/8.0))*size
				unique[hash(image.get_region(Rect2i(corner,size)).get_data())] = true
		check("%s含32幅独立道具帧" % prop, unique.size()==32)

	var painter := ChapterPaint.new()
	Geo.set_stage("day7")
	for row in 6:
		for col: float in [ChapterPaint.THEATRE_WEST, ChapterPaint.THEATRE_EAST]:
			var endpoint := Vector2(Geo.BOARD_X + col*Geo.CELL_W, Geo.row_y(row,6))
			check("戏台开口位于行%d与边界%d的实投影" % [row+1,col+1],
				painter.theatre_door(col,row).is_equal_approx(Geo.to_screen(endpoint,6)))
	Geo.set_stage("day8")
	for pair in 3:
		var lamp := painter.market_lamp_foot(pair)
		var between := (painter.point(9.50,pair*2+.5)+painter.point(9.50,pair*2+1.5))*.5
		check("第%d盏灯锚在对应两行中间" % (pair+1),lamp.is_equal_approx(between))
	check("市灯点灭都采到第32帧并钳制",Chapter.lamp_transition_key(.98)==3.875 and Chapter.lamp_transition_key(1.5)==3.875)
