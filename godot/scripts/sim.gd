## 对局模拟：与绘制、界面完全解耦的纯逻辑层。
##
## 数值与规则移植自 v0.2.4 的 www/src/game/game.js（18 草木 / 12 恶客 / 三天地图 /
## 十二波 / 三路升阶 / 训练场 / 教学关）。渲染与 UI 只读这里的状态，测试也可以在
## 无窗口模式下直接跑这一层。
##
## 必须守住的设计不变量：
##  1. 增益异源相加、减益异源相乘；同来源更强覆盖、等强续时，较弱不延长较强效果。
##  2. 普通命中按护具顺序；穿透射弹、范围伤害对外置护具与本体分别结算。
##  3. 每座最多开两路，每路逐级，只有一路能到三级（见 Upgrades.path_status）。
##  4. 尸体在死亡动画期间仍然挡射弹，但不啃食。
##  5. 训练场不刷波次、不判负、不写存档；教学关不写存档。
class_name Sim
extends RefCounted
const Attr=preload("res://data/attribute_rules.gd")
const Skills=preload("res://data/active_skills.gd")
const UltimateRules = preload("res://data/ultimates.gd")
const EndlessShopBuffs = preload("res://scripts/endless_shop_buffs.gd")
const BattleRecap = preload("res://scripts/battle_recap.gd")
var recap := BattleRecap.new()
const SIMING_DIRECTIONS := [-45, -30, -15, -10, 10, 15, 30, 45]
const SIMING_DIRECTION_WEIGHTS := [5.0, 10.0, 15.0, 20.0, 20.0, 15.0, 10.0, 5.0]
const FoxUltimate = preload("res://scripts/fox_ultimate.gd")
var fox = FoxUltimate.new(self)
var fox_link_pulses: Array = []
const ChapterDynamics = preload("res://scripts/chapter_dynamics.gd")
var chapter = ChapterDynamics.new(self)
const ShoreDynamics = preload("res://scripts/shore_dynamics.gd")
var shore = ShoreDynamics.new(self)
const ShopTerrain = preload("res://scripts/endless_shop_terrain.gd")
const PlantAdditions = preload("res://scripts/plant_additions_v070.gd")
var additions = PlantAdditions.new(self)
const V072 = preload("res://scripts/plant_additions_v072.gd")
var v072 = V072.new(self)
const EXTERNAL_ARMOR := ["shield","raft","barge","sedan","sky-basket","sky-lantern"]
var _moving_existing := false
var _restoring_cloud_units := false
var skill_serial := 0
var unique_skill_ready_at := 0.0
var global_silence_until := 0.0

class Plant:
	var dual_capstone := false
	var ult_overlimit_used := false
	var seed_priority := ""
	var toad_mode := "hoard"
	var toad_shots := 0
	var toad_income_timer := 0.0
	var toad_starved := false
	var toad_changed_at := -10.0
	var toad_overclock_until := 0.0
	var toad_overclock_ready_at := 0.0
	var transplant_started := -10.0
	var transplant_until := 0.0
	var transplant_from := Vector2.ZERO
	var transplant_from_drop := 0.0
	var transplant_progress := 1.0
	var cloud_group := -1
	var cloud_cell := 0
	var cloud_drop := 0.0
	var cloud_scale := 1.0
	var shop_cloud_attack_scale := 1.0
	var uid := ""
	var paid_incense = 0
	var sealed_until = 0.0
	var sleep_until = 0.0
	var boss_recycled = false
	var type := ""
	var def: Dictionary = {}
	var row := 0
	var col := 0
	var pos := Vector2.ZERO
	var hp := 0.0
	var max_hp := 0.0
	var timer = 0.0
	var phase = 0.0
	var action_at = -10.0
	var recoil = 0.0
	var pulse = 0.0
	var charge = 0.0
	var bite_t = 0.0
	var eaten_until := 0.0
	var dead := false
	var growth_steps := 0
	var growth_next := -1.0
	var growth_at := -10.0
	var growth_extra_at := -1.0
	var tree_bonus_next := -1.0
	var tree_shot_timer := 0.0
	var skill_ready_at := 0.0
	var lantern_invuln_until := 0.0
	var skill_order := 0
	var skill_cast_at := -10.0
	var skill_effect_until := 0.0
	var skill_shots_left := 0
	var skill_next_shot_at := 0.0
	var shooter_quick_at := 0.0
	var shooter_quick_pending := false
	var ward_ready_at := 0.0
	var mortar_active_ready_at := 0.0
	var mortar_burst_left := 0
	var mortar_burst_at := 0.0
	var mortar_burst_aim := Vector2.ZERO
	var mortar_followup_at := -1.0
	var mortar_followup_aim := Vector2.ZERO
	var production_reduction := 0.0
	var sees_rear := false
	var sees_air := false
	var star_speed_stacks := 0
	var star_speed_until := 0.0
	var reed_quick := false
	var collector_store: Array=[]
	var collector_total := 0
	var collector_ready_at := 0.0
	var collector_area_seen: Dictionary={}
	var loss_recorded := false
	var buff_damage = 0.0
	var haste = 0.0
	var herbal_haste := 0.0
	var herbal_damage := 0.0
	var soup_bonus := 0.0
	var soup_until := 0.0
	var soup_gifts: Dictionary = {}
	var production_bonus := 0.0
	var production_haste := 0.0
	var herbal_until := 0.0
	var damage_carry: Dictionary = {}
	var damage_penalty := 0.0
	var haste_penalty := 0.0
	var penalties: Dictionary = {}
	var upgrades: Dictionary = {}
	var shell = 0.0
	var shell_max = 0.0
	var shell_pulse = 0.0
	var is_lily = false
	var on_lily = false
	var chew_t = 0.0
	var chew_max = 0.0
	var chew_prey = ""
	var echoes: Array = []               # 铜铃余音：[{t, duration, radius, final}]
	var ash = false                      # 香灰堆：被拆后的香炉，仍占格
	var secondary: Dictionary = {}         # 半开：副收妖槽 {busy, t, max}
	var tertiary: Dictionary = {}          # 双开：第二个副收妖槽
	var busy_flag = false                  # 本拍是否已经用掉主槽
	var pull_until = 0.0
	var bone_until = 0.0
	var income_until = 0.0
	var reflect_paid = 0.0                 # 本拍已经付出去的整伞反伤额度
	var save_used = 0                      # 不破：已经用掉的免死层数
	var save_until = 0.0
	var chew_armor = 0.0
	var wish = 0.0                         # 伞盾：替这一株挡在伤害前面的点数
	var wish_t = 0.0
	var wish_guard = 0.0
	var umbrella_shield_unlocked = false
	var is_ultimate := false
	var ultimate_origin := ""
	var ultimate_power := 0
	var wish_a1 := 0
	var wish_a2 := 0
	var wish_dmg_carry := 0.0
	var wish_incense_carry := 0.0
	var wish_survive_t := 0.0
	var ult_attack_count := 0
	var ult_diag_flip := false
	var ult_burst_step := 0
	var fox_spirits: Array = []
	var fox_array_end_at := -10.0
	var lob_heat_stacks = 0
	var lob_heat_until = 0.0
	var lob_followup_at = -1.0
	var lob_followup_aim = Vector2.ZERO
	var censer_followup_at = -1.0
	var censer_followup_ready = 0.0
	var lion_throw_until = 0.0
	var dragon_mode = "near"
	var dragon_from = "near"
	var dragon_switch_at = -10.0
	var dragon_switch_until = 0.0
	var dragon_near_at = -10.0
	var dragon_far_at = -10.0
	var dragon_near_timer = 0.0
	var dragon_far_timer = 0.0
	var dragon_volley_left = 0
	var dragon_volley_at = 0.0
	var dragon_aim = Vector2.ZERO
	var squash_at = -1.0
	var squash_aim = Vector2.ZERO
	var squash_target: Zombie = null
	var lion_charge = 0.0                  # 吞煞：狮头里存着的煞
	var brace_t = 0.0                      # 踩街：蹲桩剩余时长
	var brace_until = 0.0
	var large_strip_until = 0.0
	var dance_t = 0.0                      # 最后一舞：延迟退场剩余秒数
	var danced = false
	var cheer = 0                          # 喝彩层数
	var cheer_t = 0.0
	var cheer_value = 0.0
	var spark_window = 0.0                 # 掉星：每盆每秒的火星预算
	var oil_until = 0.0                    # 泼油：同一盆的触发冷却
	var no_bite_t = 0.0                    # 火墙：脱离啃食的计时
	var needle_shots = 0                   # 无影：这株针已经放过几轮
	var volley_count = 0                   # 三更：这株汤圆已经抛过几轮
	var star_round = 0                     # 灯轮：重灯转到第几道
	var judge_named: Zombie = null         # 点名：上一轮点的是谁
	var arm_t = 0.0
	var armed = false
	var pull_t = 0.0
	var burst: Dictionary = {}
	var adj_flip = 0
	var tutorial_idle = false
	var death_t = -1.0
	var heal_t = 0.0
	var guard = 0.0
	var guard_t = 0.0
	var halve_next = false
	var ten_flames_ready_at = 0.0
	var lion_wave_t = 0.0
	var lion_wave_end = 0.0
	var bell_hits: Dictionary = {}
	var ward_spent = false
	var ward_until = 0.0
	var firework_extra_at = -1.0
	var firework_extra_aim = Vector2.ZERO
	var firework_seek_timer = 0.0
	var star_guardian_until = 0.0
	var star_morale_stacks = 0
	var star_morale_until = 0.0
	var income_shot_at = 0.0
	var lane_pull_at = 0.0
	var damage_earnings = 0.0
	var ember_ammo = 4
	var ember_quick_pending := false
	var ember_reload_at = -1.0
	var ember_ready_at = -1.0
	var ember_reloaded_at = -10.0
	var ember_overdrive_until := -10.0
	var ember_flare_at := -1.0
	var ember_reclaim_cd_at := -1.0
	var mortar_salvo_left := 0
	var mortar_salvo_at := -1.0
	var mortar_salvo_heavy := false
	var mortar_mega_at := -1.0

	func damage_multiplier(self_bonus: float = 0.0) -> float:
		return (1.0 + buff_damage + self_bonus) * (1.0 - damage_penalty)


	func attack_rate(self_bonus: float = 0.0) -> float:
		return (1.0 + haste + self_bonus) * (1.0 - haste_penalty) * shop_cloud_attack_scale


	func tier(path_id: int) -> int:
		return int(upgrades.get(path_id, 0))

	func wish_total() -> int:
		return wish_a1 + wish_a2

	func wish_unlocked() -> bool:
		return not dead and not is_ultimate and not ash and UltimateRules.has_ultimate(type) and Upgrades.capstone(upgrades) > 0


class Zombie:
	var fox_link_stacks := 0
	var fox_linked := false
	var fox_link_cc_at := -10.0
	var charmed_until := -10.0
	var charmed_owner_uid := ""
	var shore_short := false
	var shore_timber := false
	var flare_reveal_until := 0.0
	var scene_route_event := -1000.0
	var scene_route_left := 0.0
	var scene_route_right := 0.0
	var scene_route_curved := false
	var scene_route_done := false
	var scene_route_active := false
	var scene_route_from := 0
	var scene_route_to := 0
	var scene_haste_until := 0.0
	var scene_walk_distance := 0.0
	var flight_landing_at := -1.0
	var flight_water := false
	var flight_broken := false
	var barge_clock := 0.0
	var barge_hit := false
	var shop_fireline_state := 0
	var uid := ""
	var boss_role := ""
	var boss_meta: Dictionary = {}
	var type := ""
	var def: Dictionary = {}
	var row := 0
	var pos := Vector2.ZERO
	var hp := 0.0
	var max_hp := 0.0
	var armor := 0.0
	var max_armor := 0.0
	var revealed_tier := 0
	var revealed_power := 0
	var revealed_owner_uid := ""
	var ember_shattered := false
	var damage_carry: Dictionary = {}
	var armor_type = ""
	var armor_name = ""
	var speed := 0.0
	var endless_speed_mul := 1.0
	var endless_dps_mul := 1.0
	var managed_slows := false
	var managed_vulnerability := false
	var attribute_penalties: Dictionary = {}
	var attribute_bonuses: Dictionary = {}
	var vulnerability_sources: Dictionary = {}
	var slow_t = 0.0
	var slow_amount = 0.0
	var vuln_t = 0.0
	var armor_vuln_until = 0.0
	var armor_vuln_amount := 0.4
	var gust_left = 0.0
	var gust_speed = 0.0
	var vuln = 0.0
	var burn_t = 0.0
	var burn_dps = 0.0
	var burn_src = ""
	var burn_owner_uid = ""
	var silence_until = 0.0
	var pull_started = -1.0
	var pull_origin = Vector2.ZERO
	var pull_row = -1
	var reed_stop_x = 0.0
	var reed_fire_at = 0.0
	var reed_stationary = false
	var rage_t = 0.0
	var rage_mult = 1.0
	var stun_t = 0.0
	var cc_log: Array = []               # 共享控制账本：[时间, 秒数]
	var cc_immune = 0.0                  # 再控免疫：刚被控完的一小段内不再吃新硬控
	var mv_log: Array = []               # 位移账本：[时间, 格数]（绝对值，正负不抵销）
	var reverse_t = 0.0                  # 回头：移动方向暂时反转（引客 3-1）
	var reverse_icd = 0.0                # 同一名敌人的"回头"内置冷却
	var bleed_t = 0.0
	var bleed_dps = 0.0
	var bleed_owner_uid := ""
	var marks: Dictionary = {}             # 香印／狐记／死印／针穴：kind -> {stacks, t}
	var punish_until = 0.0                 # 处决类效果的每敌冷却
	var nail_walk = 0.0                    # 钉住：挨钉之后往前挪了多少（击退与拖回不记账）
	var collide_until = 0.0                # 带人／相撞：同一名的碰撞冷却
	var wall_until = 0.0                   # 巡街：撞进场边界的定身冷却
	var execute_until = 0.0                # 死印：同一名的处决结算冷却
	var spread_until = 0.0                 # 连坐：同一名的分印冷却
	var strip_until = 0.0                  # 判死：同一名的剥甲冷却
	var suppress_t = 0.0                   # 显灵：增益被按住的剩余秒数
	var suppress_until = 0.0              # 显灵：同一名的封益冷却
	var attach_until = 0.0                # 贴馅：同一名的附着冷却
	var debris_until = 0.0                # 砸飞：同一名的残片冷却
	var heavy_until = 0.0                 # 灯轮：重灯推人的每敌冷却
	var bomb_t = 0.0                      # 贴馅：身上那颗还要几秒炸
	var bomb_damage = 0.0
	var bomb_owner_uid := ""
	var ignite_until = 0.0                 # 点火：同一目标的引爆冷却
	var lock_until = 0.0                   # 锁魂：同一目标的三层结算冷却
	var throw_until = 0.0                # 同一名敌人吃重摔的冷却
	var step_until = 0.0                 # 同一名敌人被拉近的冷却
	var step_hit_until = 0.0             # 前探踩伤的一轮去重
	var eating := false
	var chomp = 0.0
	var eat_bite = 0.0
	var eat_snd_t = 0.0
	var anim = 0.0
	var phase = 0.0
	var hurt = 0.0
	var armor_pulse = 0.0
	var aura_t = 0.0
	var aura_pulse = 0.0
	var support_t = 0.0
	var support_pulse = 0.0
	var wail_t = 0.0
	var dying := false
	var dead := false
	var death_t = 0.0
	var death_dur = 0.5
	var breached = false
	var wave_no = -1
	var water_entered = false
	var water_entry_t = 0.0
	var water_exit_t = 0.0
	var raft_sink_t = 0.0
	var terrain_hop_from = 0.0
	var terrain_hop_to = 0.0
	var vaulted = false
	var vault_t = 0.0
	var vault_from = 0.0
	var vault_to = 0.0
	var vault_arc = 0.0
	var last_object = ""
	var object_hop = 0.0
	var split_done = false
	var sedan_has_bride = false
	var guest_action_at = -10.0
	var guest_special_at = 0.0
	var stolen_incense := 0
	var theft_count := 0
	var theft_ready_at := 0.0
	var carrier_uid := ""
	var passenger_uid := ""
	var pickup_used := false
	var revive_at = -1.0
	var revived = false
	var phase_form = 0
	var phase_switched = false

	func alive() -> bool:
		return not dead and not dying

	func is_large() -> bool:
		return bool(def.get("large", false))


class Shot:
	var drift_from_homing := false
	var torch_pierce_tier := 0
	var torch_natural_pierce := false
	var torch_checked_pierce := false
	var torch_hit_count := 0
	var relay_original := ""
	var relay_bonus := 0.0
	var relay_multiplier := 1.0
	var relay_visits: Array=[]
	var uid := ""
	var kind := "pea"       # pea / homing / lob / star
	var src := ""            # 开火草木的类型，结算页按它归因
	var look := ""           # 只影响画法：巡灯的折返弹仍是一团灯焰
	var pos := Vector2.ZERO
	var row := 0
	var speed := 0.0
	var damage = 0.0
	var base_damage = 0.0
	var lantern_buff = 0.0
	var torch_buff = 0.0
	var firework_radius = 0.0
	var firework_splash = 0.5
	var armor_vulnerability = 0.0
	var pierce_all = false
	var torch_splash_ratio = 0.0
	var torch_splash_radius = 0.0
	var owner_uid := ""
	var dead := false
	var big = false
	var pierce_armor = false
	var vuln = 0.0
	var vuln_duration = 2.0
	var burn = 0.0
	var burn_duration = 2.0
	var slow = 0.0
	var slow_duration = 1.5
	var knock = 0.0
	var root_chance = 0.0
	var root_duration = 0.0
	var blast = 0.0
	var armor_double = false
	var speed_boosted = false
	var fire = false
	var fire_t = 0.0
	# homing
	var target: Zombie = null
	var hit_ids: Array = []
	var hits_left = 1
	var delay := 0.0                 # 排队发射：一串／连抛
	var orbit = 0.0                 # 绕：绕目标转半圈的半径（px）
	var orbit_done = 0.0
	var graze = 0.0                 # 擦伤一下多少
	var volley: Dictionary = {}     # 同一轮共享：{grazed: [], marked: [], graze_cap: n}
	var mark = 0.0                  # 狐记：留下多少易伤
	var mark_duration = 0.0
	var ignite = 0.0                # 点火：第二层炸一下多少
	var ignite_radius = 0.0
	var ignite_targets = 0
	var ignite_icd = 0.0
	var lock_root = 0.0             # 锁魂：第三层定身
	var lock_large_root = 0.0
	var lock_vuln = 0.0
	var lock_vuln_duration = 0.0
	var lock_icd = 0.0
	var retarget = 0                # 回魂：目标中途死亡时允许改追几次
	# 直弹的穿堂与补针（透骨针）
	var pierce_left = 0             # 这根针还能再穿几名
	var pierce_factors: Array = []  # 每一档吃多少比例的主伤
	var armor_strip = 0.0           # 排针：穿过去时另削的护具
	var pin = 0.0                   # 无影：钉一下多少秒
	var pin_large = 0.0
	var nail = 0.0                  # 钉住：拔针受多少本体伤害
	var nail_cap = 0
	var nail_life = 0.0
	var move_threshold = 0.0        # 往前挪多少格拔一根（0 = 不留针）
	var share_radius = 0.0          # 同穴：记号分享给身边多远的
	var share_targets = 0
	var split_factor = 0.0          # 三向：补针是主针的几成
	var split_radius = 0.0
	var split_targets = 0
	var glow = 0.0                # 余光：穿过灯焰余辉后另加的一档增幅
	var counted = false           # 聚照：这一束有没有在目标身上记过名
	var heavy = false             # 灯轮：这一束是不是重灯
	var heavy_knock = 0.0
	var heavy_knock_icd = 0.0
	var focus = 1.0               # 侧照：这一道主束的基础倍率
	var converge = 0.0            # 聚照：第二道起每道加几成
	# lob
	var start = Vector2.ZERO
	var tx = 0.0
	var ty = 0.0
	var t = 0.0
	var flight = 0.9
	var crowd = 0.0               # 数馅：这一颗落地上涨几成，只放大直接命中
	var big_soup = false          # 三更：这一颗是大汤
	var splash_radius = 0.0
	var splash_ratio = 0.0
	var splash_targets = 0
	var payload: Dictionary = {}  # 落点要办的事：砸甲／残片／贴馅／一摊汤
	# star
	var dir := Vector2.ZERO
	var life = 5.0
	var seek = false
	var seek_factor = 1.0


const DIFFICULTY = {
	"easy": {"count": 0.8, "hp": 0.8},
	"normal": {"count": 1.0, "hp": 1.0},
	"hard": {"count": 1.1, "hp": 1.1},
	"nightmare": {"count": 1.2, "hp": 1.2},
}

const MAX_LOADOUT = 12

var level: Dictionary = {}
var level_id = 1
var rows := 5
var tiles: Array = []                 # rows × COLS，元素 {kind, obj, water}
var island_seed := 0
var cells: Array = []                 # rows × COLS，主植物或 null
var lilies: Dictionary = {}           # "r:c" -> Plant
var plants: Array = []
var zombies: Array = []
var shots: Array = []
var orbs: Array = []
var particles: Array = []
var floaters: Array = []
var vital_numbers = preload("res://scripts/combat_numbers.gd").new()
var mowers: Array = []
var cards: Array = []                 # [{id, def, cd}]
var sun = 100
var time := 0.0
var wave_index := 0
var last_group = -1
var plant_bonus_sources: Dictionary = {}
var last_guest_damage_at := 0.0
var _rear_check_at := 0.0
var _rear_notices: Dictionary = {}
var _stalemate_notice_at := -1000.0
var spawn_queue: Array = []
var pending_spawns: Array = []
var kills = 0
var plants_lost = 0
var lane_breaches: Array = []           # 每行被突破几次（门神动过）
var damage_by_type: Dictionary = {}     # 各草木造成的总伤害，结算页用它评「主力」
var wave_peak: Dictionary = {}          # 每一波的战况记录，用来找「最险一波」
var rows_planted: Dictionary = {}
var bell_death_until = 0.0              # 满街铃：同名全图事件共享冷却       # 哪些行至少守过一次（复盘用它找"整夜没人守的行"）
var natural_timer := 3.0
var ruin_craters: Array = []
var battle_hot := false
var shake = 0.0
var hit_stop_requested := 0.0


func request_hit_stop(seconds: float) -> void:
	hit_stop_requested = maxf(hit_stop_requested, clampf(seconds, 0.06, 0.10))


static func armor_stage(amount: float, capacity: float) -> int:
	if amount <= 0.0 or capacity <= 0.0:
		return 0
	var ratio := amount / capacity
	return 3 if ratio > 0.66 else (2 if ratio > 0.33 else 1)


func _armor_hit_stop(z: Zombie, before: float) -> void:
	var remaining := armor_stage(z.armor, z.max_armor)
	if remaining > 0 and remaining < armor_stage(before, z.max_armor):
		request_hit_stop(0.065 if remaining == 2 else 0.075)

var result: Dictionary = {}
var boss = null
var special_bosses_completed = 0
var wave_time_offset = 0.0
var special_rest_until = 0.0
var boss_history: Array=[]
const EMPTY_BATCH_DELAY := 0.2
static var _desktop_rules := not OS.has_feature("android") and not "--mobile" in OS.get_cmdline_user_args()
var _empty_batch_due_at := -1.0

const LANTERN_FIELDS := [
	"lantern_realm_tier", "lantern_below_2_t", "lantern_below_3_t", "lantern_realm_changed_at",
	"lantern_heal_t", "lantern_save_ready_at", "lantern_wave_saves", "lantern_wave_group",
	"dawn_until", "dawn_burn_at", "dawn_owner_uid",
]
var lantern_realm_tier := 0
var lantern_below_2_t := 0.0
var lantern_below_3_t := 0.0
var lantern_realm_changed_at := -10.0
var lantern_heal_t := 0.0
var lantern_save_ready_at := 0.0
var lantern_wave_saves := 0
var lantern_wave_group := -1
var dawn_until := -10.0
var dawn_burn_at := 0.0
var dawn_owner_uid := ""
var dawn_frame_pause := 0.0

const ENDLESS_FIELDS := [
	"endless_active", "endless_wave", "endless_cleared_waves", "endless_boss_kills",
	"endless_start_time", "endless_rest_until", "endless_boss_waiting", "endless_boss_wait_since",
	"endless_record_broken", "endless_record_best", "endless_current_waves", "endless_next_batch",
	"endless_batch_at", "endless_spawn_paused", "endless_speed_mul", "endless_dps_mul",
	"endless_kills_at_entry", "endless_ultimates",
]
const EndlessShopRules = preload("res://data/endless_shop.gd")
var endless_shop: Dictionary = EndlessShopRules.initial_state()
var endless_active := false
var endless_wave := 0
var endless_cleared_waves := 0
var endless_boss_kills := 0
var endless_start_time := 0.0
var endless_rest_until := 0.0
var endless_boss_waiting := false
var endless_boss_wait_since := 0.0
var endless_record_broken := false
var endless_record_best := 0
var endless_record_notice_until := 0.0
var endless_current_waves := []
var endless_next_batch := 0
var endless_batch_at := 0.0
var endless_spawn_paused := false
var endless_speed_mul := 1.0
var endless_dps_mul := 1.0
var endless_kills_at_entry := 0
var endless_ultimates := {}

const Nightmare = preload("res://data/nightmare.gd")
var _collector_cache_at := -1.0
var _collector_candidates: Array=[]
var nightmare_factors: Dictionary = {}
var incense_window: Array = []
var nightmare_losses := 0
var nightmare_failed := false
var curfew_until := 0.0
var difficulty := "easy"
var count_mul = 1.0
var hp_mul = 1.0
var training = false
var tutorial: Variant = null
var tutorial_lesson := 1
var no_cooldown = false
var no_skill_cooldown := false
var cheated = false                     # 这一夜动过作弊面板：纪录另册，不进难度最好成绩
var auto_collect = true
var collect_delay = 0.0

var sounds: Array = []                # 本帧要播的音效名（含可选的品种）
var sound_detail: Array = []
var banner: Dictionary = {}
var rng := RandomNumberGenerator.new()

# 回调用：由 game.gd 接管胜负与存档
var on_win = Callable()
var on_lose = Callable()
var on_banner = Callable()


## User's revised ranges are the actual stage coefficients; no hidden water surcharge.
const WATER_THREAT_BONUS = 0.0


static func effective_threat(p_level: Dictionary) -> float:
	var value = float(p_level.get("threat", 1.0))
	if bool(p_level.get("special",false)):return value
	if String(p_level.get("map", "")) == "water":
		value += WATER_THREAT_BONUS
	return value


func setup(p_level: Dictionary, loadout: Array, p_difficulty: String = "easy", fixed_seed: int = -1) -> void:
	fox.reset()
	fox_link_pulses.clear()
	skill_serial=0;unique_skill_ready_at=0;global_silence_until=0
	level = p_level
	level_id = int(p_level.get("id", 1))
	rows = clampi(int(p_level.get("rows", 5)), 5, 6)
	difficulty = p_difficulty if DIFFICULTY.has(p_difficulty) else "easy"
	var scale = sqrt(maxf(0.1, effective_threat(p_level) / Content.terrain_factor(p_level)))
	count_mul = scale
	hp_mul = scale
	training = false
	tutorial = null
	no_cooldown = false
	no_skill_cooldown = false
	cheated = false
	rng.seed = fixed_seed if fixed_seed>=0 else hash("%d:%s" % [level_id, difficulty])
	level=level.duplicate(true)
	if fixed_seed>=0:level["fixed_seed"]=fixed_seed
	nightmare_factors = Nightmare.sanitize(Dictionary(level.get("nightmare_factors",{})),level) if difficulty=="nightmare" else {}
	if factor("rush")>0:
		var first: float=float(level.waves[0].t) if not level.get("waves",[]).is_empty() else 0.0
		for wave in level.get("waves",[]):wave.t=first+(float(wave.t)-first)*0.75
	_reset(loadout)


func _reset(loadout: Array) -> void:
	v072.clear()
	chapter = ChapterDynamics.new(self)
	additions = PlantAdditions.new(self)
	time = 0.0
	island_seed = int(level.get("fixed_seed",Time.get_ticks_usec())) if String(level.get("map", "")) == "island" else 0
	tiles = _make_tiles()
	shore.setup()
	lilies.clear()
	cells = []
	for r in rows:
		var line: Array = []
		line.resize(Geo.COLS)
		line.fill(null)
		cells.append(line)
	plants.clear()
	_banyan_cache_at=-1;_banyan_sources.clear()
	_collector_cache_at=-1;_collector_candidates.clear()
	zombies.clear()
	shots.clear()
	grounds.clear()
	orbs.clear()
	particles.clear()
	floaters.clear()
	vital_numbers.clear()
	spawn_queue.clear()
	pending_spawns.clear()
	mowers = []
	for r in rows:
		mowers.append({"row": r, "ready": true, "active": false, "x": Geo.MOWER_X})
	incense_window.clear();nightmare_losses=0;nightmare_failed=false;curfew_until=0.0
	if factor("unguarded")>=2:
		for mower in mowers:mower.ready=false;mower["absent"]=true
	rows_planted = {}
	lane_breaches = []
	for r in rows:
		lane_breaches.append(0)
	if _desktop_rules:
		recap.reset(rows)
	damage_by_type = {}
	wave_peak = {}
	rows_planted = {}
	cards = []
	for id in loadout:
		if Content.PLANTS.has(id) and not Content.PLANTS[id].get("is_ultimate", false) and Nightmare.allows_plant(id,nightmare_factors) and cards.size()<Nightmare.loadout_limit(nightmare_factors) and not cards.any(func(c):return c.id==id):
			cards.append({"id": id, "def": Content.PLANTS[id], "cd": 0.0})
	sun = int(level.get("start_sun", 100))
	time = 0.0
	last_guest_damage_at=0.0;_rear_check_at=0.0;_rear_notices.clear();_stalemate_notice_at=-1000.0
	wave_index = 0
	last_group = -1
	kills = 0
	plants_lost = 0
	plants_lost = 0
	natural_timer = 3.0
	shake = 0.0
	ruin_craters.clear()
	battle_hot = false
	banner = {"text": "灯火已燃 · 今夜开张", "t": 3.0, "max": 3.0, "ceremony": true}
	result = {}
	boss = null
	special_bosses_completed=0;wave_time_offset=0.0;special_rest_until=0.0;boss_history.clear()
	_empty_batch_due_at = -1.0
	_reset_endless()
	_reset_lantern_realm()
	banner = {}


func _make_tiles() -> Array:
	var grid: Array = []
	for r in rows:
		var line: Array = []
		for c in Geo.COLS:
			line.append({"kind": "land", "obj": 0, "water": ""})
		grid.append(line)
	var map = String(level.get("map", "street"))
	if map == "sky":
		for row in rows:
			for col in 6:
				grid[row][col]["kind"] = "cloud-platform" if chapter.platform_group(col,row) >= 0 else "walkway"
	elif map == "theatre":
		for row in rows:
			for col in [6,7]: grid[row][col]["kind"] = "walkway"
	elif map == "cavern":
		for row in rows:
			for col in Content.CAVERN_WATER_CELLS[row]:
				grid[row][col] = {"kind": "water", "obj": -1, "water": "cavern"}
			for col in Content.CAVERN_PITS[row]:
				grid[row][col]["kind"] = "pit"
	elif map == "island":
		for row in rows:
			for col in Content.ISLAND_EDGE[row]:
				grid[row][col]["kind"] = "edge"
		var pool: Array[Vector2i] = []
		for row in range(1, rows - 1):
			for col in range(1, Geo.COLS - 1):
				pool.append(Vector2i(col, row))
		var local := RandomNumberGenerator.new()
		local.seed = island_seed
		for i in 5:
			var cell: Vector2i = pool.pop_at(local.randi_range(0, pool.size() - 1))
			grid[cell.y][cell.x] = {"kind": "obstacle", "obj": i % 3, "water": ""}
	elif map == "water":
		for r in level.get("water_rows", []):
			if r < 0 or r >= rows:
				continue
			for c in Geo.COLS:
				grid[r][c] = {"kind": "water", "obj": -1,
					"water": "river" if r == 1 else "ditch"}
		for pair in level.get("object_cells", []):
			var r: int = pair[0]
			var c: int = pair[1]
			if r >= 0 and r < rows and c >= 0 and c < Geo.COLS:
				grid[r][c] = {"kind": "object", "obj": (r + c) % 3,
					"water": "river" if r == 1 else "ditch"}
	elif map == "market":
		# 靠右四列随机 5 个障碍格；种子由关卡 id 固定，存档读回后位置不变。
		var local = RandomNumberGenerator.new()
		local.seed = hash("market-blocks:%d" % level_id)
		var pool: Array = []
		for c in range(Geo.COLS - 4, Geo.COLS):
			for r in rows:
				pool.append(Vector2i(c, r))
		for i in range(pool.size() - 1, 0, -1):
			var j = local.randi_range(0, i)
			var tmp = pool[i]
			pool[i] = pool[j]
			pool[j] = tmp
		for i in mini(5, pool.size()):
			var p: Vector2i = pool[i]
			grid[p.y][p.x] = {"kind": "blocked", "obj": i % 3, "water": ""}
	return grid


# ── 坐标与小工具 ────────────────────────────────────────────────────────────
func row_y(row: int) -> float:
	return Geo.row_y(row, rows)


func cell_pos(col: int, row: int) -> Vector2:
	return Geo.cell_center(col, row, rows)


func plant_on_stage(plant: Plant) -> bool:
	return chapter.present(plant) and not _unprotected_in_tide(plant)


func _unprotected_in_tide(plant: Plant) -> bool:
	return (not plant.is_lily and shore.flooded(plant.col, plant.row) and lily_at(plant.col, plant.row) == null
		and not ShopTerrain.active(self, "island_tide_ward"))


func plant_water_depth(plant: Plant) -> float:
	if plant.is_lily or not shore.enabled() or shore.map_key() != "island" or lily_at(plant.col, plant.row) != null:
		return 0.0
	return smoothstep(-0.10, 0.35, float(plant.col) + 0.5 - shore.waterline(plant.row))

func new_shot() -> Shot:
	return Shot.new()

func card_cost(index: int) -> int:
	if index<0 or index>=cards.size():return 0
	var cost := maxi(0,int(cards[index].def.cost)-int(cards[index].get("discount",0)))
	return ceili(float(cost) * 0.8) if is_dawn_active() else cost


func _pause_cloud_plant(plant: Plant, dt: float) -> void:
	# Relative timers stay untouched; only pending attack/production deadlines move.
	# Skill cooldowns and temporary blessings keep their ordinary battle-clock expiry.
	for key in ["growth_next", "growth_extra_at", "tree_bonus_next", "skill_next_shot_at",
		"mortar_burst_at", "mortar_followup_at", "shooter_quick_at", "lob_followup_at",
		"censer_followup_at", "income_shot_at", "firework_extra_at", "collector_ready_at",
		"squash_at", "ember_ready_at", "ember_reload_at", "ember_flare_at",
		"mortar_salvo_at", "mortar_mega_at"]:
		if float(plant.get(key)) >= 0.0: plant.set(key, float(plant.get(key)) + dt)
	plant.action_at = -10.0


func tile_at(col: int, row: int) -> Dictionary:
	if row < 0 or row >= rows or col < 0 or col >= Geo.COLS:
		return {"kind": "land", "obj": 0, "water": ""}
	return tiles[row][col]


func cell_at_screen(point: Vector2) -> Vector2i:
	return chapter.pick_cell(point)


func main_plant_at(col: int, row: int) -> Plant:
	if row < 0 or row >= rows or col < 0 or col >= Geo.COLS:
		return null
	return cells[row][col]


func lily_at(col: int, row: int) -> Plant:
	return lilies.get("%d:%d" % [row, col], null)


func unit_scale() -> float:
	return Geo.unit_scale(rows)


func factor(id: String) -> int:
	return int(nightmare_factors.get(id,0)) if difficulty=="nightmare" else 0

func factor_points() -> int:
	return Nightmare.points(nightmare_factors)

func difficulty_mult() -> Dictionary:
	var result: Dictionary=DIFFICULTY.get(difficulty,DIFFICULTY.easy).duplicate()
	var extra: float=[1.0,1.1,1.2,1.4][factor("swarm")]
	result.count*=extra;result.hp*=extra
	return result

func plant_population() -> int:
	var count := 0
	for p in plants:
		if not p.dead:count+=1+int(p.shell>0)
	return count

func incense_received() -> int:
	incense_window=incense_window.filter(func(e):return float(e[0])>time-10.0)
	var total := 0
	for e in incense_window:total+=int(e[1])
	return total

func gain_incense(amount: int) -> int:
	var received := maxi(0,amount)
	if factor("dim")>0:received=mini(received,maxi(0,int([0,1000,750][factor("dim")])-incense_received()))
	if received>0:
		sun+=received
		if factor("dim")>0:incense_window.append([time,received])
		if lantern_realm_tier > 0:
			update_lantern_realm(0.0)
	return received

func upgrade_status(plant: Plant,path_id: int) -> Dictionary:
	var dual := _desktop_rules and endless_active and plant.dual_capstone and factor("one_path") == 0 and factor("no_capstone") == 0
	var status := Upgrades.path_status(plant.type, plant.upgrades, path_id, dual)
	if not status.ok:return status
	status.cost=ceili(float(status.cost)*float([1.0,1.5,2.0][factor("price")]))
	status.cost=ceili(float(status.cost)*v072.discount(plant))
	if is_dawn_active():
		status.cost = ceili(float(status.cost) * 0.8)
	if time<curfew_until:
		status.ok=false;status.reason="宵禁中，%d 秒后可升阶" % ceili(curfew_until-time)
	if factor("no_capstone")>0 and int(status.next_tier)>=3:
		status.ok=false;status.reason="噩梦因子：三级进化已封锁"
	if factor("one_path")>0:
		for path in plant.upgrades:
			if int(path)!=path_id and int(plant.upgrades[path])>0:
				status.ok=false;status.reason="噩梦因子：这一株只能修习一个方向"
	return status

func ultimate_status(plant: Plant) -> Dictionary:
	var supported := plant != null and not plant.is_ultimate and UltimateRules.has_ultimate(plant.type)
	var status := {"supported": supported, "ready": false, "ok": false, "reason": "当前草木无法终极进化"}
	if not supported or plant.dead or plant.ash or not plants.has(plant):
		return status
	var candidates: Array[Plant] = []
	var routes := [false, false, false]
	var same_form := 0
	var all_wish := 0
	var all_cost := 0
	for other in plants:
		if other.dead:
			continue
		if other.is_ultimate and other.ultimate_origin == plant.type:
			same_form += 1
		if other.type != plant.type or other.ash or other.is_ultimate:
			continue
		candidates.append(other)
		all_wish += other.wish_total()
		all_cost += other.paid_incense
		for i in routes.size():
			routes[i] = routes[i] or other.tier(i + 1) >= 3
	var discount_a := mini(UltimateRules.MAX_A_DISCOUNT, all_wish * 20)
	var discount_b := mini(UltimateRules.MAX_B_DISCOUNT, floori(all_cost * 0.5))
	var cost := maxi(UltimateRules.MIN_COST, UltimateRules.BASE_COST - discount_a - discount_b)
	var power_a := minf(40.0, 0.004 * discount_a)
	var power_a1 := minf(25.0, 0.1 * plant.wish_a1)
	var power_a2 := minf(15.0, 0.5 * plant.wish_a2)
	var power_b := minf(20.0, 0.005 * discount_b)
	var power := clampi(roundi(power_a + power_a1 + power_a2 + power_b), UltimateRules.MIN_POWER, UltimateRules.MAX_POWER)
	var missing: Array[String] = []
	if plant.wish_total() < UltimateRules.MIN_PLANT_WISH:
		missing.append("本株还缺 %d 点愿力" % (UltimateRules.MIN_PLANT_WISH - plant.wish_total()))
	elif tutorial != null and tutorial_lesson == 4 and tutorial_step() == "wish":
		missing.append("请先收下中央红灯笼产出的香火")
	for i in routes.size():
		if not routes[i]:
			missing.append("场上缺少第 %d 路三级%s" % [i + 1, plant.def.name])
	var can_twin: bool = _desktop_rules and endless_active and plant.type in endless_shop.get("unlocked_twin_ultimates", [])
	if same_form >= (2 if can_twin else 1):
		var form_name := String(UltimateRules.DEFINITIONS[plant.type].name)
		missing.append("场上已有两株%s" % form_name if can_twin else "场上已有%s" % form_name)
	if sun < cost:
		missing.append("还缺 %d 香火" % (cost - sun))
	if time < curfew_until:
		missing.append("宵禁中，%d 秒后可进化" % ceili(curfew_until - time))
	if plant.transplant_until > time or shore.transit(plant):
		missing.append("搬运中")
	if plant.sleep_until > time:
		missing.append("沉睡中")
	if plant.sealed_until > time:
		missing.append("封印中")
	if plant.skill_shots_left > 0 or plant.mortar_burst_left > 0:
		missing.append("技能正在连发")
	status.merge({
		"ready": missing.is_empty(), "reason": "；".join(missing), "missing": missing,
		"cost": cost, "power": power, "count": candidates.size(), "sacrifice_count": candidates.size() - 1,
		"all_wish": all_wish, "all_cost": all_cost, "discount_a": discount_a, "discount_b": discount_b,
		"power_a": power_a, "power_a1": power_a1, "power_a2": power_a2, "power_b": power_b,
		"routes": routes, "candidates": candidates,
	}, true)
	return status


func evolve_ultimate(plant: Plant) -> Dictionary:
	var status := ultimate_status(plant)
	if not status.ready:
		return status
	var origin := String(plant.type)
	var definition: Dictionary = UltimateRules.DEFINITIONS[origin]
	sun -= int(status.cost)
	for offering in status.candidates:
		if offering == plant:
			continue
		magic_effect(String(definition.sacrifice_fx), offering.pos, 110.0, 0.72, {"target": plant.pos})
		if cells[offering.row][offering.col] == offering:
			cells[offering.row][offering.col] = null
		offering.dead = true
	plant.type = definition.ultimate_type
	plant.def = Content.PLANTS[plant.type]
	if _desktop_rules:
		recap.evolved(plant)
	plant.is_ultimate = true
	plant.ultimate_origin = origin
	plant.ultimate_power = int(status.power)
	plant.upgrades = Upgrades.init_upgrades()
	plant.max_hp = float(plant.def.hp)
	plant.hp = plant.max_hp
	plant.paid_incense = int(status.cost)
	plant.wish_a1 = 0
	plant.wish_a2 = 0
	plant.wish_dmg_carry = 0.0
	plant.wish_incense_carry = 0.0
	plant.wish_survive_t = 0.0
	plant.burst.clear()
	plant.timer = 0.0
	plant.skill_ready_at = 0.0
	plant.skill_cast_at = -10.0
	plant.skill_shots_left = 0
	plant.skill_next_shot_at = 0.0
	plant.shooter_quick_at = 0.0
	plant.shooter_quick_pending = false
	plant.ult_attack_count = 0
	plant.ult_diag_flip = false
	plant.ult_burst_step = 0
	plant.ember_ready_at = -1.0
	plant.ember_reload_at = -1.0
	plant.ember_reloaded_at = -10.0
	plant.ember_quick_pending = false
	plant.ember_overdrive_until = -10.0
	plant.ember_flare_at = -1.0
	plant.ember_reclaim_cd_at = -1.0
	plant.mortar_burst_left = 0
	plant.mortar_followup_at = -1.0
	plant.mortar_active_ready_at = 0.0
	plant.mortar_salvo_left = 0
	plant.mortar_salvo_at = -1.0
	plant.mortar_salvo_heavy = false
	plant.mortar_mega_at = -1.0
	refresh_plant_buffs()
	match plant.type:
		"ultimate-cat": _init_fox_spirits(plant)
		"ultimate-lantern": update_lantern_realm(0.0)
		"ultimate-ember": plant.ember_ammo = UltimateRules.ember_ammo_cap(plant.ultimate_power)
	note_endless_ultimate(plant)
	magic_effect(String(definition.arrival_fx), plant.pos, 520.0, 1.28)
	sfx("capstone")
	hit_stop_requested = maxf(hit_stop_requested, 0.12)
	banner = {"text": definition.banner_title, "subtitle": "终极进化达成 · 愿能 %d" % status.power,
		"t": 4.2, "max": 4.2, "style": "ultimate", "ceremony": true, "accent": definition.accent,
		"ultimate_type": plant.type}
	if tutorial != null and tutorial_lesson == 4:
		tutorial.step = "skill"
		for row in [1, 2, 3]:
			_tutorial_guest("ghost", row, cell_pos(6, row).x, 2100.0)
	status.ok = true
	return status


func record_wish_damage(owner_uid: String, actual_damage: float) -> void:
	if owner_uid.is_empty() or actual_damage <= 0.0:
		return
	for plant in plants:
		if plant.uid != owner_uid:
			continue
		if plant.wish_unlocked():
			plant.wish_dmg_carry += actual_damage
			var points := floori(plant.wish_dmg_carry / UltimateRules.DAMAGE_PER_WISH)
			plant.wish_a1 += points
			plant.wish_dmg_carry -= points * UltimateRules.DAMAGE_PER_WISH
		return


func record_wish_incense(plant: Plant, amount: float) -> void:
	if _desktop_rules:
		recap.incense(plant.uid, roundi(amount))
	if not plant.wish_unlocked() or amount <= 0.0:
		return
	plant.wish_incense_carry += amount
	var points := floori(plant.wish_incense_carry / UltimateRules.INCENSE_PER_WISH)
	plant.wish_a1 += points
	plant.wish_incense_carry -= points * UltimateRules.INCENSE_PER_WISH


func active_bosses() -> Array:
	if boss==null:return []
	if boss.has_method("members"):return boss.members()
	return [boss]

func begin_boss(id: String,last_batch: int=-1,preserve_queue:=false,allow_twins:=true,endless_round:=0) -> void:
	if factor("twins")>0 and allow_twins:
		boss=preload("res://scripts/boss_group.gd").new()
	else:boss=preload("res://scripts/boss_encounter.gd").new()
	boss.begin(self,id,last_batch,preserve_queue,endless_round)



# ── 音效与特效队列 ──────────────────────────────────────────────────────────
func sfx(name: String, detail: Dictionary = {}) -> void:
	sounds.append(name)
	sound_detail.append(detail)


func add_particle(data: Dictionary) -> void:
	if particles.size() >= 300:
		particles.pop_front()
	particles.append(data)


func spark(pos: Vector2, color: Color, count: int, power: float = 1.0) -> void:
	for i in count:
		var a = rng.randf() * TAU
		var sp = (40.0 + rng.randf() * 90.0) * power
		add_particle({
			"x": pos.x, "y": pos.y,
			"vx": cos(a) * sp, "vy": sin(a) * sp - 30.0 * power,
			"life": 0.3 + rng.randf() * 0.25, "max": 0.55,
			"size": 1.6 + rng.randf() * 2.2, "color": color, "kind": "circle",
		})


func ring(pos: Vector2, color: Color, radius: float, life: float = 0.5) -> void:
	add_particle({
		"x": pos.x, "y": pos.y, "vx": 0.0, "vy": 0.0,
		"life": life, "max": life, "size": radius, "color": color, "kind": "ring",
	})


func float_text(pos: Vector2, text: String, color: Color = Color(1, 0.88, 0.63),
		size: int = 18, life: float = 1.2) -> void:
	floaters.append({
		"x": pos.x, "y": pos.y, "text": text, "color": color,
		"life": life, "max": life, "size": size,
	})


func deny(text: String, at: Vector2) -> void:
	float_text(at, text, Color("#ff9d7a"), 17, 1.15)
	sfx("deny")


# ── 种植 ────────────────────────────────────────────────────────────────────
func can_place_at(type: String, col: int, row: int) -> Dictionary:
	if not Nightmare.allows_plant(type,nightmare_factors):return {"ok":false,"reason":"灰契封炉：本局不能携带或种植灰烬类草木"}
	if time<curfew_until and not _restoring_cloud_units:return {"ok":false,"reason":"宵禁中，%d 秒后可种植" % ceili(curfew_until-time)}
	if col < 0 or col >= Geo.COLS or row < 0 or row >= rows:
		return {"ok": false, "reason": "这里不能种"}
	var terrain_reason: String = chapter.placement(col,row)
	if not terrain_reason.is_empty() and not _restoring_cloud_units: return {"ok":false, "reason":terrain_reason}
	if not _moving_existing and factor("seeds")>0 and plant_population()>=int([0,30,25,20][factor("seeds")]):
		return {"ok":false,"reason":"噩梦因子：场上草木已达上限"}
	if shore.moving_target(col,row) and not _restoring_cloud_units: return {"ok":false,"reason":"浮席正在靠泊"}
	var def: Dictionary = Content.PLANTS.get(type, {})
	if def.is_empty() or bool(def.get("attach", false)):
		return {"ok": false, "reason": "这里不能种"}
	var tile = tile_at(col, row)
	var main = main_plant_at(col, row)
	var lily = lily_at(col, row)
	var tide_water := shore.flooded(col, row)
	if tile["kind"] == "blocked":
		return {"ok": false, "reason": "障碍挡住了，不能种"}
	if tile["kind"] in ["edge", "pit", "obstacle"]:
		return {"ok": false, "reason": {"edge": "这是摊面的外缘", "pit": "这里是坑洞", "obstacle": "这里有障碍"}[tile["kind"]]}
	if tile["kind"] in ["object", "bridge"]:
		return {"ok": false, "reason": "这里有物件，不能种"}
	if not shore.mat_on(col,row).is_empty():
		if main != null or bool(def.get("lily", false)) or bool(def.get("water_only", false)) or bool(def.get("ash", false)):
			return {"ok":false, "reason":"浮席只容一株普通草木"}
		return {"ok":true,"reason":""}
	if bool(def.get("lily", false)):
		var saved_tidal_lily: bool = _restoring_cloud_units and shore.map_key() == "island" and col >= 7
		if tile["kind"] != "water" and not tide_water and not saved_tidal_lily:
			return {"ok": false, "reason": "夜莲只能放在水面"}
		if (main != null and not tide_water) or lily != null:
			return {"ok": false, "reason": "这里已经摆了东西"}
		return {"ok": true, "reason": ""}
	if bool(def.get("water_only", false)):
		if tile["kind"] != "water":
			return {"ok": false, "reason": "缠魂藻只能种在水面"}
		if main != null or lily != null:
			return {"ok": false, "reason": "这里已经摆了东西"}
		return {"ok": true, "reason": ""}
	if tile["kind"] == "water" or (tide_water and not _restoring_cloud_units):
		if lily == null:
			return {"ok": false, "reason": "水面要先放夜莲"}
		if main != null:
			return {"ok": false, "reason": "这里已经摆了东西"}
		return {"ok": true, "reason": ""}
	if main != null:
		return {"ok": false, "reason": "这里已经摆了东西"}
	return {"ok": true, "reason": ""}


func place_free(type: String, col: int, row: int) -> Plant:
	if bool(Content.PLANTS.get(type,{}).get("transplant",false)):return null
	var check = can_place_at(type, col, row)
	if not bool(check["ok"]):
		return null
	var def: Dictionary = Content.PLANTS[type]
	var plant = Plant.new()
	plant.uid="p%d" % plant.get_instance_id()
	if _desktop_rules and not _restoring_cloud_units:
		while recap.plants.has(plant.uid):
			plant.uid += "p"
	plant.type = type
	plant.paid_incense = int(def.get("cost", 0))
	plant.def = def
	plant.is_ultimate = bool(def.get("is_ultimate", false))
	plant.ultimate_origin = String(def.get("ultimate_origin", ""))
	if plant.is_ultimate:
		plant.ultimate_power = UltimateRules.MIN_POWER
		if type == "ultimate-ember":
			plant.ember_ammo = UltimateRules.ember_ammo_cap(plant.ultimate_power)
	plant.row = row
	plant.col = col
	plant.pos = cell_pos(col, row)
	chapter.attach(plant)
	plant.hp = float(def.get("hp", 300))
	plant.max_hp = plant.hp
	plant.phase = rng.randf() * TAU
	plant.upgrades = Upgrades.init_upgrades()
	if type=="year-banyan":
		plant.timer=0;plant.growth_next=time+30
	elif def.has("produce"):
		plant.timer = float(def["produce"]["interval"]) - float(def["produce"]["first"])
	elif def.has("shot"):
		plant.timer = float(def["shot"]["interval"])
	if bool(def.get("lily", false)):
		plant.is_lily = true
		lilies["%d:%d" % [row, col]] = plant
		var host := main_plant_at(col, row)
		if host != null:
			host.on_lily = true
	else:
		cells[row][col] = plant
		if lily_at(col, row) != null:
			plant.on_lily = true
	plants.append(plant)
	if _desktop_rules and not _restoring_cloud_units:
		recap.register(plant)
	if type == "ultimate-lantern" and not _restoring_cloud_units:
		update_lantern_realm(0.0)
	if type=="year-banyan":_banyan_cache_at=-1
	if type=="soul-casket":_collector_cache_at=-1
	rows_planted[row] = true
	refresh_plant_buffs()
	if type == "squash":
		_update_squash(plant)
	return plant


func try_place_card(index: int, col: int, row: int, at: Vector2) -> bool:
	if tutorial != null and tutorial_lesson == 4:
		deny("这一课已经摆好草木，请点击中央的红灯笼。", at)
		return false
	if time<curfew_until:
		deny("宵禁中，暂不能种植",at);return false
	if index < 0 or index >= cards.size():
		return false
	var card: Dictionary = cards[index]
	var def: Dictionary = card["def"]
	if tutorial_lesson == 2 and tutorial != null:
		var cell := tutorial_planting_cell()
		if String(card.id) != tutorial_step() or Vector2i(col, row) != cell:
			deny("跟着亮框，把这株草木摆到指定格" if cell.x >= 0 else "先看草木这一次怎么出手", at)
			return false
	if bool(def.get("transplant",false)):
		deny("先选一株要搬迁的草木，再点它的新位置",at);return false
	if float(card["cd"]) > 0.0 and not no_cooldown:
		deny("还没缓过手来", at)
		return false
	var planting_cost := card_cost(index)
	if sun < planting_cost:
		deny("香火不够", at)
		return false
	if bool(def.get("attach", false)):
		if factor("seeds")>0 and plant_population()>=int([0,30,25,20][factor("seeds")]):
			deny("噩梦因子：场上草木已达上限",at);return false
		var host = main_plant_at(col, row)
		if host == null:
			deny("先种一株草木，再罩龟甲", at)
			return false
		if host.shell > 0.0:
			deny("这里已经罩了龟甲", at)
			return false
		sun -= planting_cost
		card["discount"]=0
		card["cd"] = 0.0 if no_cooldown else float(def["cooldown"])
		attach_shell(host)
		sfx("place")
		return true
	var check = can_place_at(card["id"], col, row)
	if not bool(check["ok"]):
		deny(String(check["reason"]), at)
		return false
	sun -= planting_cost
	card["discount"]=0
	card["cd"] = 0.0 if no_cooldown else float(def["cooldown"])
	var plant = place_free(card["id"], col, row)
	if plant == null:
		return false
	ring(plant.pos + Vector2(0, 8), Color(1, 0.78, 0.42, 0.55), 46.0, 0.4)
	spark(plant.pos, Color(0.93, 0.76, 0.4), 9)
	sfx("place")
	if tutorial != null:
		var step = String(tutorial["step"])
		var lesson = int(tutorial.get("lesson", 1))
		if lesson == 2:
			_show_tutorial_plant(plant)
		elif lesson == 1:
			if step == "plant" and card["id"] == "shooter":
				tutorial["shooter"] = plant
				tutorial["row"] = plant.row
				tutorial["step"] = "upgrade"
			elif step == "wall" and card["id"] == "wall":
				# 第四课：请石磨挡在签筒前面，然后恶客上门
				tutorial["wall"] = plant
				tutorial["step"] = "battle"
				tutorial["battle_t"] = 1.6
	return true


func attach_shell(host: Plant) -> void:
	var hp = float(Upgrades.EFFECTS["shell"]["hp"])
	host.shell = hp
	host.shell_max = hp
	host.shell_pulse = 0.6
	float_text(host.pos + Vector2(0, -60), "龟甲罩上了", Color("#cfe0b0"), 16)
	spark(host.pos + Vector2(0, -20), Color("#c8d6a4"), 10)


func remove_shell(host: Plant) -> void:
	if host == null or host.shell <= 0.0:
		return
	host.shell = 0.0
	_nightmare_loss()
	float_text(host.pos + Vector2(0, -52), "拆下龟甲罩", Color("#dce7c4"), 15)
	spark(host.pos + Vector2(0, -16), Color("#bfd0a0"), 8)
	sfx("shell")


func damage_plant(plant: Plant, amount: float, from: Zombie = null) -> void:
	if plant==null or vital_numbers.mode=="off":_damage_plant_impl(plant,amount,from);return
	var before:float=maxf(0,plant.hp)+maxf(0,plant.shell)+maxf(0,plant.wish)
	_damage_plant_impl(plant,amount,from)
	var actual:float=before-maxf(0,plant.hp)-maxf(0,plant.shell)-maxf(0,plant.wish)
	vital_numbers.record(plant.uid,plant.pos,absf(actual),actual<0,from!=null,float(plant.def.get("sprite_h",100)))

func _damage_plant_impl(plant: Plant, amount: float, from: Zombie = null) -> void:
	if not chapter.deck_exposed(plant) or amount <= 0.0:
		return
	if bool(plant.ash) or time < plant.ward_until or time < plant.lantern_invuln_until:
		return
	if from != null:amount *= guest_attribute_factor(from,"damage")
	if plant.type == "ultimate-ember" and plant.ember_ready_at >= 0.0:
		amount *= 0.5
	amount *= 1.0 - plant_guard(plant)
	amount = quantized_damage(plant.damage_carry, "bite" if from != null else "impact", amount, from != null)
	if from != null and from.eating:plant.eaten_until=time+0.2
	if from != null:
		plant.bite_t = maxf(plant.bite_t, 0.2)
	if plant.wish_t > 0.0 and plant.wish > 0.0:
		var eaten = minf(plant.wish, amount)
		plant.wish -= eaten
		amount -= eaten
		if plant.wish <= 0.001:
			plant.wish = 0.0
			plant.wish_t = 0.0
			plant.wish_guard = 0.0
			float_text(plant.pos + Vector2(0, -66), "伞盾碎了", Color("#ffe1a1"), 15, 1.0)
		if amount <= 0.0:
			return
	if plant.hp - amount <= 0.0 and _umbrella_death_save(plant, amount, from):
		return
	if plant.shell > 0.0:
		plant.shell -= amount
		plant.shell_pulse = 0.25
		if plant.shell <= 0.0:
			plant.shell = 0.0
			_nightmare_loss()
			sfx("shell")
			float_text(plant.pos + Vector2(0, -54), "龟甲碎了", Color("#e8d6a8"), 15)
			for i in 10:
				add_particle({
					"x": plant.pos.x + rng.randf_range(-15, 15),
					"y": plant.pos.y - 8.0 - rng.randf() * 26.0,
					"vx": rng.randf_range(-65, 65), "vy": -40.0 - rng.randf() * 100.0,
					"life": 0.5 + rng.randf() * 0.4, "max": 0.9,
					"size": 3.0 + rng.randf() * 4.0,
					"color": Color("#d8cfae") if i % 2 else Color("#9e9a78"),
					"kind": "shard",
				})
		return
	if plant.guard_t > 0.0:
		amount *= 1.0 - plant.guard
	if plant.hp <= amount and _desktop_rules and endless_active and EndlessShopBuffs.rescue(self, plant):
		return
	if plant.hp <= amount and _try_lantern_save(plant):
		return
	if plant.hp <= amount and time >= plant.ward_ready_at and not bool(plant.def.get("ash",false)):
		for source in plants:
			if source.type == "judge" and source.tier(1) >= 3 and _judge_covers(source, plant):
				plant.ward_spent = true
				plant.ward_ready_at = time + 60.0
				plant.ward_until = time + 3.0
				plant.hp = 1.0
				ring(plant.pos + Vector2(0, -20), Color("#ffe2a2"), 34.0, 0.6)
				sfx("shell")
				return
	if plant.type == "cash-pod":
		plant.damage_earnings += minf(plant.hp, amount)
		while plant.damage_earnings >= 100.0:
			plant.damage_earnings -= 100.0
			_direct_incense(plant, 25)
	plant.hp -= amount
	plant.bite_t = maxf(plant.bite_t, 0.2)
	_torch_oil(plant, from)
	if plant.hp <= 0.0:
		kill_plant(plant)


func _damage_plant_from_tide(plant: Plant, dt: float) -> void:
	var damage := minf(plant.hp, 100.0 * dt)
	plant.hp -= damage
	vital_numbers.record(plant.uid, plant.pos, damage, false, true, float(plant.def.get("sprite_h", 100)))
	if plant.hp <= 0.0:
		kill_plant(plant)


func _record_plant_loss(plant: Plant) -> void:
	if plant.loss_recorded:return
	plant.loss_recorded=true
	_nightmare_loss(1+int(plant.shell>0))

func _nightmare_loss(count: int=1) -> void:
	nightmare_losses+=count
	if not endless_active and factor("loss")>0 and nightmare_losses>=int([0,30,20][factor("loss")]) and not nightmare_failed:
		nightmare_failed=true
		banner={"text":"草木凋尽 · 今夜失守","t":4.0,"max":4.0}
		if on_lose.is_valid():on_lose.call(null)

func kill_plant(plant: Plant, silent: bool = false) -> void:
	if plant == null or plant.dead:
		return
	plant.dead = true
	if plant.type == "ultimate-lantern":
		update_lantern_realm(0.0)
	if plant.type=="soul-casket":_collector_cache_at=-1
	_record_plant_loss(plant)
	plant.shell = 0.0
	if plant.is_lily:
		lilies.erase("%d:%d" % [plant.row, plant.col])
		var host := main_plant_at(plant.col, plant.row)
		if host != null:
			host.on_lily = false
	else:
		if cells[plant.row][plant.col] == plant:
			cells[plant.row][plant.col] = null
		if not silent:
			plants_lost += 1
	if not silent:
		if plant.type == "cash-pod":
			_direct_incense(plant, 25)
		sfx("plant_down")
		if String(plant.type) == "bell":
			bell_death_ring(plant)
	for i in 8:
		add_particle({
			"x": plant.pos.x + rng.randf_range(-12, 12), "y": plant.pos.y - 8.0,
			"vx": rng.randf_range(-60, 60), "vy": -40.0 - rng.randf() * 100.0,
			"life": 0.5, "max": 0.5, "size": 3.0 + rng.randf() * 3.0,
			"color": Color("#c9a15c"), "kind": "shard",
		})
	if not silent and plant.type == "wall":
		wall_blast(plant)
	refresh_plant_buffs()


func shovel_at(col: int, row: int) -> Dictionary:
	"""返回被铲掉的东西：{ok, text, shell}。龟甲罩与浮台可单独拆。"""
	if tutorial != null and tutorial_lesson == 4:
		return {"ok": false, "text": "请留下这三株红灯笼，完成终极进化。", "shell": false}
	var main = main_plant_at(col, row)
	var lily = lily_at(col, row)
	if tutorial != null:
		# 教学道具铲掉就没了这一课，直接不让铲（评测实测：误铲会把教程卡死）
		for key in ["shooter", "wall"]:
			var lesson: Plant = tutorial[key]
			if lesson != null and not lesson.dead and lesson.col == col and lesson.row == row:
				return {"ok": false, "text": "这一株还要用来上课，先别铲"}
	if main != null and main.shell > 0.0:
		shovel_effect(main, true)
		remove_shell(main)
		return {"ok": true, "text": "拆下龟甲罩"}
	if main != null:
		shovel_effect(main)
		kill_plant(main, true)
		return {"ok": true, "text": "已铲除"}
	if lily != null:
		if main_plant_at(col, row) != null:
			return {"ok": false, "text": "先移除上面的草木"}
		shovel_effect(lily)
		kill_plant(lily, true)
		return {"ok": true, "text": "已拆下夜莲"}
	return {"ok": false, "text": "这里没有东西"}


func shovel_effect(plant: Plant, shell_only: bool = false) -> void:
	add_particle({"x": plant.pos.x, "y": plant.pos.y, "plant": plant,
		"life": 0.52, "max": 0.52, "color": Color("#ba8c5e"), "kind": "shovel_lift", "shell_only": shell_only})
	sfx("shovel")


# ── 升阶 ────────────────────────────────────────────────────────────────────
func try_upgrade(plant: Plant, path_id: int, at: Vector2) -> Dictionary:
	if plant == null or plant.dead:
		return {"ok": false, "reason": "草木已经不在了"}
	var status = upgrade_status(plant, path_id)
	if not bool(status["ok"]):
		var reason = String(status["reason"])
		deny(reason, at)
		return {"ok": false, "reason": reason}
	var cost = int(status["cost"])
	if sun < cost:
		deny("香火不够", at)
		return {"ok": false, "reason": "香火不够"}
	sun -= cost
	var next_tier = int(status["next_tier"])
	plant.upgrades[path_id] = next_tier
	if Skills.unlocked(plant) and plant.skill_order==0:
		skill_serial+=1;plant.skill_order=skill_serial
	if plant.type=="year-banyan" and next_tier==3 and plant.growth_steps>=2:
		plant.growth_next=maxf(time+30,plant.growth_next)
		if path_id==1:plant.tree_bonus_next=plant.growth_next+1.0
	plant.paid_incense += cost
	apply_hp_scale(plant)
	if plant.type == "ember-cicada" and path_id == 2 and next_tier == 3 and plant.ember_ready_at < 0.0:
		plant.ember_ammo += 2
	# 满阶是一次投资兑现：字更大、光罩更宽、震屏更重，让 225 香火花得有声响
	var capstone = next_tier == 3
	magic_effect("ascend" if capstone else "evolve", plant.pos, 160.0 if capstone else 100.0, 1.0 if capstone else 0.7)
	var path_color = Color(String(status["path"]["color"]))
	for i in range(floaters.size() - 1, -1, -1):
		if floaters[i].get("upgrade_plant") == plant.uid:
			floaters.remove_at(i)
	float_text(plant.pos + Vector2(0, -66),
		"%s·%s" % [String(status["path"]["name"]), String(status["name"])] if capstone
		else "%d-%d %s" % [path_id, next_tier, String(status["name"])],
		Color("#ffe1a1"), 21 if capstone else 18, 1.6 if capstone else 1.4)
	floaters.back()["upgrade_plant"] = plant.uid
	spark(plant.pos + Vector2(0, -18), path_color, 22 if capstone else 12)
	if capstone:
		add_particle({"x": plant.pos.x, "y": plant.pos.y, "life": 1.08, "max": 1.08,
			"color": path_color, "kind": "capstone_seal"})
	shake = maxf(shake, 2.0 if capstone else 3.0)
	plant.pulse = 0.5
	refresh_plant_buffs()
	sfx("capstone" if capstone else "upgrade")
	if tutorial != null and String(tutorial["step"]) == "upgrade" \
			and tutorial["shooter"] == plant:
		tutorial["step"] = "wall"
	return {"ok": true, "tier": int(status["next_tier"]), "cost": cost}


## 草木减益同一属性只取最强的，等强才续时。强度传入正百分比。
func apply_plant_penalty(plant: Plant, kind: String, reduction: float, duration: float, source: String) -> void:
	if plant == null or plant.dead or kind not in ["damage", "haste"]: return
	Attr.put(plant.penalties,kind,source,clampf(reduction,0,.95),duration,time)
	_refresh_plant_penalties(plant)


func _refresh_plant_penalties(plant: Plant) -> void:
	# Migrate pre-v061 single-property records without dropping their remaining time.
	for key in plant.penalties.keys():
		var effect: Dictionary=plant.penalties[key]
		if not effect.has("kind"): effect.kind=String(key)
		var canonical:String=String(effect.get("source","legacy"))+":"+String(effect.kind)
		if String(key)!=canonical:
			Attr.put(plant.penalties,String(effect.kind),String(effect.get("source","legacy")),float(effect.amount),float(effect.until)-time,time)
			plant.penalties.erase(key)
	Attr.prune(plant.penalties,time)
	plant.damage_penalty=1.0-Attr.penalty(plant.penalties,"damage",time)
	plant.haste_penalty=1.0-Attr.penalty(plant.penalties,"haste",time)


func plant_effect_lines(plant: Plant, show_ultimate_states: bool = false) -> PackedStringArray:
	var lines := PackedStringArray()
	var uses_production := _uses_production_interval(plant)
	var uses_damage: bool = plant_can_attack(plant) and plant.type != "kelp"
	var uses_attack_rate: bool = uses_damage and plant.type not in ["bomb", "mushroom", "ruin-cap", "squash", "soul-casket", "lantern"]
	if _unprotected_in_tide(plant):lines.append("泡水 · 每秒失去100点气血，放入夜莲可恢复行动")
	elif not chapter.present(plant):lines.append("云台暂歇 · 升回后继续出手，仍可种植和升阶")
	elif not chapter.deck_exposed(plant):lines.append("云间产能 · 浮台未升起，产能草木仍可运作")
	if plant.type=="vow-toad":
		lines.append("金契 · %s · 至少留150香火" % {"hoard":"蓄香","fire":"开火","overclock":"超频"}.get(plant.toad_mode,"蓄香"))
		if plant.toad_overclock_ready_at>time:lines.append("超频 · %d秒后可再次唤起" % ceili(plant.toad_overclock_ready_at-time))
	if plant.type=="watch-bloom":lines.append("更筹 · 同名只合用一套计时，不叠加周转速度")
	for source in plant_bonus_sources.get(plant.uid, {}):
		var bonus: Vector2 = plant_bonus_sources[plant.uid][source]
		var effects := PackedStringArray()
		if source == "钟馗像" and bonus == Vector2.ZERO:
			effects.append("庇护")
		if source == "岁灯榕" and bonus == Vector2.ZERO and (plant.sees_rear or plant.sees_air):
			effects.append("年轮守护")
		if bonus.x > 0.0 and uses_damage:
			effects.append("造成的伤害提升 %d%%" % roundi(bonus.x * 100.0))
		if bonus.y > 0.0 and uses_attack_rate:
			effects.append("攻击速度提升 %d%%" % roundi(bonus.y * 100.0))
		if not effects.is_empty():
			lines.append("%s · %s" % [source, "、".join(effects)])
	if plant.production_bonus > 0.0 and (uses_production or plant.type == "cash-pod"):
		lines.append("炭火盆 · 香火产出增加%d%%" % roundi(plant.production_bonus * 100))
	if plant.production_haste > 0.0 and uses_production:
		lines.append("炭火盆 · 生产速度增加%d%%" % roundi(plant.production_haste * 100))
	if plant.production_reduction > 0.0 and uses_production:
		lines.append("岁灯榕 · 生产间隔缩短%d%%" % roundi(plant.production_reduction*100))
	if plant.type=="year-banyan":lines.append("年轮 · 已成长%d次，下次香火%d" % [plant.growth_steps,50+15*plant.growth_steps])
	if plant.type=="star" and plant.star_speed_stacks>0 and time<plant.star_speed_until:lines.append("巡灯激励 · 攻击速度提升%d%%" % (5*plant.star_speed_stacks))
	if plant.type == "star" and plant.tier(1) > 0:
		var damage := 0.0
		if time < plant.star_morale_until:
			damage += 0.1 * plant.star_morale_stacks
		lines.append("灯焰 · 每道基础伤害%d，激励增加%d%%" % [int(Upgrades.EFFECTS.star.damage[plant.tier(1)]),roundi(damage * 100.0)])
	if plant.type == "star" and time < plant.star_guardian_until:
		lines.append("急巡 · 攻击速度提升400%，造成的伤害提升200%")
	if plant.type == "lobber" and time < plant.lob_heat_until and plant.lob_heat_stacks > 0:
		lines.append("滚烫 · 造成的伤害提升 %d%%" % (plant.lob_heat_stacks * 10))
	if plant.type == "lion" and plant.dance_t > 0.0:
		lines.append("最后一舞 · 造成的伤害和攻击速度各提升100%")
	if v072.nourished(plant):
		lines.append("留白兰 · 滋润中，受到的伤害降低30%" if v072.blessed(plant) else "留白兰 · 滋润中")
	for effect in plant.penalties.values():
		var kind: String = String(effect.get("kind","damage"))
		if float(effect.get("until", 0.0)) > time and (uses_damage if kind == "damage" else uses_attack_rate):
			var label := "造成的伤害" if kind == "damage" else "攻击速度"
			lines.append("%s · %s降低 %d%%（%.1f 秒）" % [effect.source, label,
				roundi(float(effect.amount) * 100.0), float(effect.until) - time])
	if plant.sleep_until > time:
		lines.append("沉睡 · %.1f 秒内无法行动" % (plant.sleep_until - time))
	if plant.sealed_until > time:
		lines.append("封印 · %.1f 秒内无法行动" % (plant.sealed_until - time))
	if plant.shell > 0.0:
		lines.append("龟甲罩 · 剩余 %d 点" % ceili(plant.shell))
	if plant.wish > 0.0:
		lines.append("伞盾 · 剩余 %d 点" % ceili(plant.wish))
	if plant.lantern_invuln_until > time:
		lines.append("添油续命 · 金罩尚余%.1f秒" % (plant.lantern_invuln_until - time))
	if plant.type == "ultimate-ember" and plant.ember_ready_at >= 0.0:
		_guard_ember_shell(plant)
	if show_ultimate_states and plant.is_ultimate:
		if plant.type == "ultimate-lantern" and lantern_realm_tier > 0:
			var realm_name: String = ["", "华灯初上", "夜市如昼", "不夜天城"][lantern_realm_tier]
			lines.append("%s · 当前处于第 %d 境" % [realm_name, lantern_realm_tier])
		elif plant.type == "ultimate-ember":
			if plant.ember_ready_at >= 0.0:
				lines.append("合翅金蜕 · %.1f 秒后破壳出翅" % maxf(0.0, plant.ember_ready_at - time))
			elif plant.ember_flare_at >= 0.0:
				lines.append("曜照长夜 · 即将照破全场")
			else:
				if time < plant.ember_overdrive_until:
					lines.append("永昼狂鸣 · 不耗弹药还剩 %.1f 秒" % (plant.ember_overdrive_until - time))
				lines.append("余烬翅匣 · 剩余 %d / %d 轮" % [plant.ember_ammo, UltimateRules.ember_ammo_cap(plant.ultimate_power)])
		elif plant.type == "ultimate-mortar":
			if plant.mortar_mega_at >= 0.0:
				lines.append("镇世鸣霄弹 · 即将落下敌阵")
			elif plant.mortar_salvo_left > 0:
				var title := String(active_skill_status(plant).name) if plant.mortar_salvo_heavy else "三响连霄"
				lines.append("%s · 还将连轰 %d 枚" % [title, plant.mortar_salvo_left])
		if plant.type == "ultimate-shooter" and plant.skill_shots_left > 0:
			lines.append("%s · 还将连发 %d 轮" % [active_skill_status(plant).name, plant.skill_shots_left])
		elif plant.type != "ultimate-ember" and plant.type != "ultimate-mortar" and plant.skill_effect_until > time:
			var skill_name := String(active_skill_status(plant).get("name", ""))
			if not skill_name.is_empty():
				lines.append("%s · 效果还将持续 %.1f 秒" % [skill_name, plant.skill_effect_until - time])
	return lines


func _uses_production_interval(plant: Plant) -> bool:
	return plant.def.has("produce") or plant.type == "year-banyan" \
		or (plant.type == "wish-till" and plant.tier(1) == 3) \
		or (plant.type == "vow-toad" and plant.tier(3) >= 2 and plant.toad_mode == "hoard")


func plant_recap_lines(plant: Plant) -> PackedStringArray:
	var lines := PackedStringArray()
	if not _desktop_rules:
		return lines
	var stats: Dictionary = recap.plants.get(plant.uid, {})
	var damage := roundi(float(stats.get("damage", 0.0)))
	var incense := int(stats.get("incense", 0))
	var repelled := int(stats.get("repelled", 0))
	var produces := incense > 0 or _uses_production_interval(plant) or plant.type in ["cash-pod", "wish-till"] \
		or (plant.type == "umbrella" and plant.tier(2) > 0)
	var show_damage := not produces or damage > 0 or plant_can_attack(plant)
	var headline := "累计伤害 %d" % damage if show_damage else "产出香火 %d" % incense
	lines.append("%s　·　击退恶客 %d 名" % [headline, repelled])
	if produces and show_damage:
		lines.append("产出香火 %d" % incense)
	return lines


func plant_can_attack(plant: Plant) -> bool:
	match plant.type:
		"watch-bloom","root-palanquin","ultimate-lantern":return false
		"vow-toad":return plant.toad_mode!="hoard"
		"lantern":return plant.tier(2)>=3
		"year-banyan":return plant.tier(2)>0
		"wish-till":return plant.tier(2)>=3
		"wall":return plant.tier(3)>0
		"judge":return false
		"torch":return false
		"herb-gourd","cash-pod","lily","shell":return false
	return true


func enemy_target(guest: Zombie) -> bool:
	return guest != null and guest.alive() and guest.charmed_until <= time


func _init_fox_spirits(plant: Plant) -> void:
	fox.init_spirits(plant)

func plant_projectile(plant: Plant) -> bool:
	if plant.type=="vow-toad":return true
	return plant.type in ["shooter","ultimate-shooter","needle","lobber","firework","sky-kite","cat","ember-cicada","ultimate-ember","star","sky-mortar","ultimate-mortar","soul-casket","blank-orchid"] or (plant.type=="year-banyan" and plant.tier(2)>0) or (plant.type=="wall" and plant.tier(3)>0) or (plant.type=="lantern" and plant.tier(2)>=3) or (plant.type=="wish-till" and plant.tier(2)>=3) or (plant.type=="dragon" and plant.tier(3)>0)

func _tree_covers(source: Plant,target: Plant) -> bool:
	if source.type != "year-banyan" or source.tier(3) < 1 or source.sleep_until > time or source.sealed_until > time:
		return false
	if not plant_on_stage(source) or not plant_on_stage(target):
		return false
	var reach:=2 if source.tier(3)>=3 and source.growth_steps>=4 else 1
	return absi(source.row-target.row)<=reach and absi(source.col-target.col)<=reach

var _banyan_cache_at: float=-1.0
var _banyan_sources: Array=[]
func _banyan_pool() -> Array:
	if _banyan_cache_at!=time:
		_banyan_cache_at=time
		_banyan_sources=plants.filter(func(p):return plant_on_stage(p) and p.type=="year-banyan")
	return _banyan_sources

func _guest_exposed(z: Zombie) -> bool:
	if z.flare_reveal_until>time:return true
	for source in _banyan_pool():
		if source.type!="year-banyan" or not plant_on_stage(source) or source.tier(3)<2 or source.growth_steps<2 or source.sleep_until>time or source.sealed_until>time:continue
		var reach:=2 if source.tier(3)>=3 and source.growth_steps>=4 else 1
		if absi(source.row-z.row)<=reach and absf(source.pos.x-z.pos.x)<=(reach+.5)*Geo.CELL_W:return true
	return false

func _owner_air(uid: String) -> bool:
	for plant in plants:
		if plant.uid == uid:
			return plant.sees_air or plant.type in ["ultimate-ember", "ultimate-mortar"]
	return false

func refresh_plant_buffs() -> void:
	plant_bonus_sources.clear()
	var frenzy := _desktop_rules and endless_active and bool(endless_shop.get("frenzy_active", false))
	var lantern_ultimate := lantern_source()
	var realm_damage := 0.0
	var realm_haste := 0.0
	var market_lamps := false
	if lantern_ultimate != null and lantern_realm_tier > 0:
		realm_damage = UltimateRules.lantern_damage_bonus(lantern_ultimate.ultimate_power)
		if lantern_realm_tier >= 3:
			realm_haste = UltimateRules.lantern_haste_bonus(lantern_ultimate.ultimate_power)
		market_lamps = lantern_realm_tier >= 2 and String(level.get("map", "")) == "ghostmarket" and chapter.event_active()
	var orchid_bonuses: Dictionary=v072.collect_bonuses()
	var lantern_damage := {}
	var judge_damage := {}
	var judge_haste := {}
	var judge_guard:Dictionary={}
	var bell_haste: Dictionary={}
	var tree_buff: Dictionary={}
	var till_haste: Array[float] = []
	till_haste.resize(rows)
	till_haste.fill(0.0)
	var lantern_fx: Dictionary = Upgrades.EFFECTS["lantern"]
	var judge_fx: Dictionary = Upgrades.EFFECTS["judge"]
	for source in plants:
		if not chapter.deck_exposed(source) or _unprotected_in_tide(source) or source.sleep_until > time or source.sealed_until > time:
			continue
		if source.type=="bell" and source.tier(3)>=2:
			for target in plants:
				if not target.dead and target.row==source.row:bell_haste[target]=.15
		if source.type=="year-banyan":
			for target in plants:
				if _tree_covers(source,target) and source.tier(3)>=3:tree_buff[target]=maxf(tree_buff.get(target,0.0),.08+.02*source.growth_steps)
		if source.type == "judge":
			var tier = source.tier(3)
			for target in plants:
				if _judge_covers(source, target):
					judge_guard[target]=true
					judge_damage[target] = maxf(judge_damage.get(target, 0.0), judge_fx.damage_buff[tier])
					judge_haste[target] = maxf(judge_haste.get(target, 0.0), (.40 if source.skill_effect_until > time else judge_fx.haste[source.tier(2)]))
		elif source.type == "lantern" and source.tier(3) > 0:
			var tier = source.tier(3)
			for target in plants:
				if target.dead or target == source or target.row != source.row:
					continue
				if tier < 3 and (target.col <= source.col or target.col - source.col > lantern_fx.buff_range[tier]):
					continue
				lantern_damage[target] = maxf(lantern_damage.get(target, 0.0), lantern_fx.buff_damage[tier])
		elif source.type == "wish-till":
			var haste: float = Upgrades.EFFECTS["wish-till"].haste[source.tier(2)]
			till_haste[source.row] = maxf(till_haste[source.row], haste)
	for plant in plants:
		if plant.dead:
			continue
		_refresh_plant_penalties(plant)
		var lamp := float(lantern_damage.get(plant, 0.0))
		var blessing_damage := float(judge_damage.get(plant, 0.0))
		var blessing_haste := float(judge_haste.get(plant, 0.0))
		var till := till_haste[plant.row]
		var cheer := float(plant.cheer) * float(plant.cheer_value) if plant.cheer_t > 0.0 else 0.0
		plant.soup_bonus = 0.0
		plant.soup_until = 0.0
		for giver in plant.soup_gifts.keys():
			var gift: Dictionary = plant.soup_gifts[giver]
			if float(gift.until) <= time:
				plant.soup_gifts.erase(giver)
			else:
				plant.soup_bonus = maxf(plant.soup_bonus,float(gift.amount))
				plant.soup_until = maxf(plant.soup_until,float(gift.until))
		var soup: float = plant.soup_bonus
		var banyan:=float(tree_buff.get(plant,0.0))
		var bell:=float(bell_haste.get(plant,0.0))
		var attacks:=plant_can_attack(plant)
		if not attacks:lamp=0;blessing_damage=0;soup=0;blessing_haste=0;till=0;cheer=0;bell=0
		var herbal_damage: float = plant.herbal_damage if plant.herbal_until > time else 0.0
		plant.buff_damage = (lamp + blessing_damage + soup + banyan + herbal_damage) if attacks else 0.0
		plant.production_reduction=banyan
		plant.sees_rear=false;plant.sees_air=false
		for source in _banyan_pool():
			if _tree_covers(source,plant) and source.tier(3)>=2:
				plant.sees_rear=plant_projectile(plant)
				if source.growth_steps>=2:plant.sees_air=plant_projectile(plant) or plant.type in ["censer","reed-chime","lion","dragon"]
		plant.production_bonus = 0.0
		plant.production_haste = 0.0
		if String(plant.def.get("role", "")) in ["产能", "终极产能"] or (plant.type=="vow-toad" and plant.tier(3)>=2 and plant.toad_mode=="hoard"):
			for source in plants:
				if not plant_on_stage(source) or source.type != "torch" or source.sleep_until > time or source.sealed_until > time: continue
				if maxi(absi(source.row-plant.row),absi(source.col-plant.col)) <= int(Upgrades.EFFECTS.torch.production_range[source.tier(2)]):
					plant.production_bonus = maxf(plant.production_bonus, float(Upgrades.EFFECTS.torch.production_bonus[source.tier(2)]))
					plant.production_haste = maxf(plant.production_haste, float(Upgrades.EFFECTS.torch.production_haste[source.tier(2)]))
		var herbal: float = plant.herbal_haste if plant.herbal_until > time else 0.0
		plant.haste = (blessing_haste + till + cheer + herbal + bell + banyan) if attacks and plant.type!="soul-casket" else 0.0
		if not attacks or plant.type=="soul-casket":blessing_haste=0;till=0;cheer=0;herbal=0;bell=0
		var sources := {}
		if attacks and frenzy:
			var frenzy_haste := 0.0 if plant.type == "soul-casket" else 0.35
			plant.buff_damage += 0.25
			plant.haste += frenzy_haste
			sources["焚香狂飙"] = Vector2(0.25, frenzy_haste)
		if attacks and realm_damage > 0.0:
			plant.buff_damage += realm_damage
			sources["不夜灯尊"] = Vector2(realm_damage, 0.0)
			if plant.type != "soul-casket":
				if realm_haste > 0.0:
					plant.haste += realm_haste
					sources["不夜天城"] = Vector2(0.0, realm_haste)
				if market_lamps and (chapter.market_all or int(plant.row / 2.0) == chapter.market_pair):
					plant.haste += 0.3
					sources["夜市如昼 · 亮灯"] = Vector2(0.0, 0.3)
		var orchid: Vector2=orchid_bonuses.get(plant.uid,Vector2.ZERO)
		if attacks and not orchid.is_zero_approx():
			plant.buff_damage+=orchid.x;plant.haste+=orchid.y
			sources["留白兰"]=orchid
		if attacks and v072.blessed(plant):
			plant.buff_damage+=.20;plant.haste+=.20
			sources["雨露"]=Vector2(.20,.20)
		if bell>0:sources["铜铃"]=Vector2(0,bell)
		if banyan>0 and attacks:sources["岁灯榕"]=Vector2(banyan,banyan if plant.type!="soul-casket" else 0.0)
		for source in _banyan_pool():
			if _tree_covers(source,plant) and not sources.has("岁灯榕"):sources["岁灯榕"]=Vector2.ZERO
		if soup > 0.0: sources["汤圆仔"] = Vector2(soup, 0)
		if lamp > 0.0:
			sources["红灯笼"] = Vector2(lamp, 0.0)
		if judge_guard.has(plant) or blessing_damage > 0.0 or blessing_haste > 0.0:
			sources["钟馗像"] = Vector2(blessing_damage, blessing_haste)
		if till > 0.0:
			sources["清账匣"] = Vector2(0.0, till)
		if cheer > 0.0:
			sources["喝彩"] = Vector2(0.0, cheer)
		if herbal > 0.0:
			sources["回春葫"] = Vector2(herbal_damage, herbal)
		if not sources.is_empty():
			plant_bonus_sources[plant.uid] = sources


func _reset_lantern_realm() -> void:
	lantern_realm_tier = 0
	lantern_below_2_t = 0.0
	lantern_below_3_t = 0.0
	lantern_realm_changed_at = -10.0
	lantern_heal_t = 0.0
	lantern_save_ready_at = 0.0
	lantern_wave_saves = 0
	lantern_wave_group = -1
	dawn_until = -10.0
	dawn_burn_at = 0.0
	dawn_owner_uid = ""
	dawn_frame_pause = 0.0


func lantern_source() -> Plant:
	var strongest: Plant = null
	var strongest_ready := false
	var choose: bool = _desktop_rules and endless_active and "lantern" in endless_shop.get("unlocked_twin_ultimates", [])
	for plant in plants:
		if plant.type == "ultimate-lantern" and not plant.dead and not plant.ash:
			if not choose:
				return plant
			var ready: bool = plant.sleep_until <= time and plant.sealed_until <= time
			if strongest == null or (ready and not strongest_ready) or (ready == strongest_ready and plant.ultimate_power > strongest.ultimate_power):
				strongest = plant
				strongest_ready = ready
	return strongest


func update_lantern_realm(dt: float) -> void:
	var previous := lantern_realm_tier
	if lantern_source() == null:
		lantern_realm_tier = 0
		lantern_below_2_t = 0.0
		lantern_below_3_t = 0.0
	else:
		var desired := 3 if sun >= 5000 else (2 if sun >= 2000 else 1)
		lantern_realm_tier = maxi(lantern_realm_tier, desired)
		lantern_below_2_t = lantern_below_2_t + dt if lantern_realm_tier >= 2 and desired < 2 else 0.0
		lantern_below_3_t = lantern_below_3_t + dt if lantern_realm_tier == 3 and desired < 3 else 0.0
		if lantern_below_2_t >= 8.0 - 0.000001:
			lantern_realm_tier = 1
			lantern_below_2_t = 0.0
			lantern_below_3_t = 0.0
		elif lantern_below_3_t >= 8.0 - 0.000001:
			lantern_realm_tier = 2
			lantern_below_3_t = 0.0
	if lantern_realm_tier != previous:
		lantern_realm_changed_at = time
	if lantern_realm_tier < 2:
		lantern_heal_t = 0.0
		return
	lantern_heal_t += dt
	while lantern_heal_t >= 0.5 - 0.000001:
		lantern_heal_t = maxf(0.0, lantern_heal_t - 0.5)
		for ally in plants:
			if not ally.dead and not ally.ash and not bool(ally.def.get("ash", false)):
				heal_plant(ally, 7.5, true, true)


func _try_lantern_save(plant: Plant) -> bool:
	if plant.is_lily or plant.ash or bool(plant.def.get("ash", false)) or time < lantern_save_ready_at:
		return false
	var source := lantern_source()
	if source == null or not plant_on_stage(source) or not chapter.deck_exposed(source) \
			or source.sleep_until > time or source.sealed_until > time or source.transplant_until > time or shore.transit(source):
		return false
	var cost := UltimateRules.lantern_save_cost(source.ultimate_power) * (1 << mini(lantern_wave_saves, 6))
	if sun < cost:
		return false
	sun -= cost
	plant.hp = maxf(plant.hp, plant.max_hp * 0.5)
	plant.lantern_invuln_until = time + 2.5
	lantern_save_ready_at = time + UltimateRules.lantern_save_cooldown(source.ultimate_power)
	lantern_wave_saves += 1
	update_lantern_realm(0.0)
	magic_effect("lantern-save", plant.pos, 115.0, 2.5, {"target_uid": plant.uid, "source": source.pos})
	float_text(plant.pos + Vector2(0.0, -57.0), "添油续命消耗了 %d 香火" % cost, Color("#ffde8b"), 20, 2.1)
	sfx("bell")
	return true


func _note_lantern_major_wave(wave_no: int) -> void:
	var group := Content.wave_group_of(level, wave_no)
	if group != lantern_wave_group:
		lantern_wave_group = group
		lantern_wave_saves = 0


func is_dawn_active() -> bool:
	return time < dawn_until


func _cast_lantern_dawn(plant: Plant) -> void:
	dawn_until = time + UltimateRules.lantern_dawn_duration(plant.ultimate_power)
	dawn_burn_at = time + 0.5
	dawn_owner_uid = plant.uid
	global_silence_until = maxf(global_silence_until, dawn_until)
	plant.skill_effect_until = dawn_until
	for guest in zombies:
		if guest.alive():
			guest.silence_until = maxf(guest.silence_until, dawn_until)
	for card in cards:
		card.cd = 0.0
	magic_effect("lantern-dawn", plant.pos, 450.0, 1.4)
	sfx("capstone")


func _advance_lantern_dawn(dt: float) -> void:
	dawn_frame_pause = clampf(dawn_until - (time - dt), 0.0, dt)
	if dawn_frame_pause <= 0.0:
		return
	wave_time_offset += dawn_frame_pause
	if _empty_batch_due_at >= 0.0:
		_empty_batch_due_at += dawn_frame_pause
	if special_rest_until > time - dt:
		special_rest_until += dawn_frame_pause
	if endless_active:
		endless_batch_at += dawn_frame_pause
		if endless_rest_until > time - dt:
			endless_rest_until += dawn_frame_pause
		if endless_boss_waiting:
			endless_boss_wait_since += dawn_frame_pause
	for encounter in active_bosses():
		if encounter.alive():
			encounter.adds_at += dawn_frame_pause
			if encounter.spawn_gate > time - dt:
				encounter.spawn_gate += dawn_frame_pause
	for entry in spawn_queue:
		if float(entry.get("dawn_manual_until", -1.0)) != dawn_until:
			entry.t = float(entry.t) + dawn_frame_pause
	while dawn_burn_at > 0.0 and dawn_burn_at <= minf(time, dawn_until) + 0.000001:
		_burn_lantern_dawn()
		dawn_burn_at += 0.5


func _burn_lantern_dawn() -> void:
	for guest in zombies:
		if guest.boss_role == "" and enemy_target(guest):
			damage_zombie(guest, minf(200.0, guest.max_hp * 0.005), true, true,
				"ultimate-lantern", "percent:dawn", false, "dawn", dawn_owner_uid, true)
	if boss == null:
		return
	var previous_token := String(boss.damage_token)
	boss.damage_token = "percent:dawn:%s" % str(dawn_burn_at)
	for encounter in active_bosses():
		if encounter.alive() and not encounter.body_targets.is_empty():
			var target: Zombie = encounter.body_targets[0]
			damage_zombie(target, minf(200.0, encounter.max_hp * 0.005), true, true,
				"ultimate-lantern", "percent:dawn", false, "dawn", dawn_owner_uid, true)
	boss.damage_token = previous_token


# ── 经济与波次 ──────────────────────────────────────────────────────────────
func update_economy(dt: float) -> void:
	if tutorial != null:
		return
	natural_timer -= dt
	if natural_timer <= 0.0:
		natural_timer = 8.0 + rng.randf() * 2.0
		orbs.append({
			"x": Geo.BOARD_X + 50.0 + rng.randf() * (Geo.BOARD_W - 100.0),
			"y": -24.0,
			"target_y": Geo.BOARD_Y + 70.0 + rng.randf() * (Geo.BOARD_H - 120.0),
			"landed": false, "life": 10.0, "value": 25,
			"phase": rng.randf() * TAU, "dead": false, "auto_t": 0.0,
		})


func _track_empty_batch() -> void:
	if not _desktop_rules:
		return
	if training or tutorial != null or boss != null or not spawn_queue.is_empty() or not pending_spawns.is_empty():
		_empty_batch_due_at = -1.0
		return
	if endless_active:
		# 整备期和每四波一次的恶首登场使用各自的时钟。
		if endless_next_batch == 0 or endless_rest_until > 0.0 or endless_boss_waiting \
				or (endless_next_batch >= Content.WAVES_PER_GROUP and endless_wave % 4 == 0):
			_empty_batch_due_at = -1.0
			return
	elif wave_index == 0 or wave_index >= level.get("waves", []).size() or checkpoint_waiting() or time < special_rest_until:
		_empty_batch_due_at = -1.0
		return
	elif special_rest_until > 0.0 and absf(float(level.waves[wave_index].t) + wave_time_offset - special_rest_until) < 0.000001:
		# 恶首退场后的第一拨按检查点设定的时刻接上。
		_empty_batch_due_at = -1.0
		return
	for guest: Zombie in zombies:
		if (guest.alive() or (not guest.dead and guest.revive_at >= 0.0)) and guest.boss_role not in ["body", "prop"]:
			_empty_batch_due_at = -1.0
			return
	if _empty_batch_due_at < 0.0 and not is_dawn_active():
		_empty_batch_due_at = time + EMPTY_BATCH_DELAY


func update_waves() -> void:
	if training:
		return
	_track_empty_batch()
	if endless_active:
		_update_endless_waves()
		return
	if boss != null:
		if boss.alive():
			_release_queued_zombies()
		elif boss.finished() and (bool(level.get("special", false)) or boss.id == String(level.get("mid_boss", ""))):
			_finish_checkpoint()
		return
	if is_dawn_active():
		_release_queued_zombies()
		return
	var waves: Array = level.get("waves", [])
	var schedule_time := time
	if _empty_batch_due_at >= 0.0:
		if time + 0.000001 < _empty_batch_due_at:
			return
		wave_time_offset = time - float(waves[wave_index].t)
		schedule_time += 0.000001
	elif not _desktop_rules and tutorial == null and wave_index >= 3 * Content.WAVES_PER_GROUP + 1 and wave_index < waves.size() and spawn_queue.is_empty() and pending_spawns.is_empty() and not checkpoint_waiting() and time >= special_rest_until and active_zombies() <= 2:
		var due: float = float(waves[wave_index].t) + wave_time_offset
		if time < due: wave_time_offset -= due - time
	while wave_index < waves.size() and schedule_time >= float(waves[wave_index]["t"])+wave_time_offset \
			and not checkpoint_waiting() and time>=special_rest_until:
		var wave: Dictionary = waves[wave_index]
		wave_index += 1
		var wave_no = wave_index - 1
		queue_wave(wave, wave_no)
	_release_queued_zombies()
	if checkpoint_waiting() and spawn_queue.is_empty() and pending_spawns.is_empty() and active_zombies()==0:
		begin_boss(String(level.boss_checkpoints[special_bosses_completed]))


func _release_queued_zombies() -> void:
	if spawn_queue.is_empty():
		return
	var live := _endless_live_guests() if endless_active else 0
	if endless_spawn_paused and live > 85:
		return
	endless_spawn_paused = false
	var keep: Array = []
	for entry in spawn_queue:
		if time < float(entry["t"]) or (is_dawn_active() and float(entry.get("dawn_manual_until", -1.0)) != dawn_until):
			keep.append(entry)
			continue
		var boss_wave = bool(entry.get("boss_wave", false))
		var wave_no := int(entry.get("wave_no", -1))
		var queued_type := String(entry["type"])
		var type := queued_type if endless_active else Content.wave_guest_type(queued_type, wave_no + (Content.WAVES_PER_GROUP*factor("early") if wave_no>=0 else 0))
		if endless_active and (endless_spawn_paused or live >= 90):
			endless_spawn_paused = true
			keep.append(entry)
			continue
		if endless_active and live == 89 and chapter.triple_market_active() and type != "wave-herald" \
				and not bool(Content.ZOMBIES[type].get("water_only", false)) and chapter.market_base_count % 2 == 1:
			keep.append(entry)
			continue
		var mass_scale := float(entry.get("mass_scale", 1.0))
		# 旧存档可能在前三大波已排队、尚未放出高阶恶客。
		if type != queued_type:
			mass_scale *= _enemy_mass(queued_type) / _enemy_mass(type)
		var arrival_row := int(entry["row"])
		var high_tier := String(Content.ZOMBIES.get(type, {}).get("tier", "")) == "h"
		if shore.enabled() and shore.map_key() == "island" and (arrival_row < 0 or high_tier):
			arrival_row = choose_spawn_row(type)
		var arrived := spawn_market_arrivals(type, arrival_row, {
			"wave_no": wave_no, "mass_scale": mass_scale, "boss_wave": boss_wave,
			"shore_short":bool(entry.get("shore_short",false)),"shore_timber":bool(entry.get("shore_timber",false)),
		})
		live += arrived
		if endless_active and live >= 90:
			endless_spawn_paused = true
		if boss_wave and boss != null:
			boss.add_count += arrived
	spawn_queue = keep


func _queue_wave_herald(wave_no: int) -> void:
	if tutorial != null or training or not Content.is_flag_batch(wave_no):
		return
	var pick: Dictionary = {}
	for entry in spawn_queue:
		if int(entry.get("wave_no", -1)) != wave_no:
			continue
		if pick.is_empty() or _enemy_mass(entry.type) < _enemy_mass(pick.type):
			pick = entry
	if not pick.is_empty():
		pick["mass_scale"] = float(pick.get("mass_scale", 1.0)) * _enemy_mass(pick.type) / _enemy_mass("wave-herald")
		pick["type"] = "wave-herald"
		pick["t"] = time
		return
	spawn_queue.push_front({"t": time, "type": "wave-herald",
		"row": choose_spawn_row("wave-herald"), "wave_no": wave_no, "boss_wave": boss != null})


func checkpoint_waiting() -> bool:
	return not endless_active and bool(level.get("special",false)) and special_bosses_completed < level.get("boss_checkpoints", []).size() \
		and wave_index>=(special_bosses_completed+1)*12


func _finish_checkpoint() -> void:
	boss_history.append({"id":boss.id,"combat_s":maxf(0,float(boss.died_at)-float(boss.combat_at)),
		"direct_losses":boss.destruction_used,"damage":boss.total_damage})
	var special := bool(level.get("special", false))
	if special:
		special_bosses_completed += 1
	special_rest_until = time
	if wave_index < Array(level.waves).size():
		wave_time_offset = time - float(level.waves[wave_index].t)
	boss=null
	# Preserve the actual surviving army, card timers and incense; no free field reset.
	if special and special_bosses_completed < level.get("boss_checkpoints", []).size():
		var threat := Content.checkpoint_threat(level, special_bosses_completed)
		count_mul=sqrt(threat / Content.terrain_factor(level));hp_mul=count_mul
		banner={"text":"恶首退散 · 继续深入鬼市", "t":4.0,"max":4.0}
	elif not special:
		banner = {"text": "鬼官暂退 · 整阵迎敌", "t": 4.0, "max": 4.0}


func queue_wave(wave: Dictionary, wave_no: int = -1) -> void:
	_empty_batch_due_at = -1.0
	if wave_no < 0:
		wave_no = maxi(0, wave_index - 1)
	_note_lantern_major_wave(wave_no)
	shore.on_batch(wave_no)
	var mid_id := String(level.get("mid_boss", ""))
	if not training and tutorial == null and mid_id != "" and wave_no == 4 * Content.WAVES_PER_GROUP - 1 and boss == null:
		begin_boss(mid_id, 4 * Content.WAVES_PER_GROUP, true, false)
		_queue_wave_herald(wave_no)
		_flag_banner(wave_no)
		return
	if not training and tutorial == null and String(level.get("boss_id", "")) != "" \
			and wave_no == Array(level["waves"]).size() - 1:
		if boss == null:
			begin_boss(String(level["boss_id"]), -1, true)
		_queue_wave_herald(wave_no)
		_flag_banner(wave_no)
		return
	# 12 小波仍按原节奏出怪；旗帜波每三小波一面，报幕只在旗帜波上放
	var group_now = Content.wave_group_of(level, wave_no)
	var new_group = Content.is_flag_batch(wave_no)
	last_group = group_now
	sfx("alert" if new_group else "wave")
	queue_roster(wave, wave_no, Content.wave_mass_ratio(level, wave_no), Content.wave_low_only(level, wave_no))
	if new_group:
		_queue_wave_herald(wave_no)
		_flag_banner(wave_no)


func _flag_banner(wave_no: int) -> void:
	if factor("curfew")>0:curfew_until=time+5.0
	var text := "一大波恶客正在靠近"
	var subtitle := ""
	if boss != null and boss.alive():
		text = "恶首现身 · " + String(boss.config.name)
		subtitle = "守住来路，留意出招"
	banner = {"text": text, "group": Content.wave_group_of(level, wave_no) + 1,
		"groups": Content.wave_groups(level), "t": 3.6, "max": 3.6,
		"ceremony": boss != null, "subtitle": subtitle}
	shake = maxf(shake, 7.0)
	if on_banner.is_valid():
		on_banner.call(banner.text)


## Adjust the sum of enemy HP and armor, including when a whole tier is excluded.
func queue_roster(wave: Dictionary, wave_no: int, mass_ratio: float = 1.0,
		low_only: bool = false, boss_wave: bool = false, delay: float = 0.0) -> void:
	if not endless_active and factor("early")>0 and wave_no>=0:
		var ahead: Dictionary=level.waves[mini(wave_no+Content.WAVES_PER_GROUP*factor("early"),level.waves.size()-1)]
		var current_mass:=0.0;var ahead_mass:=0.0
		for group in wave.get("budget_groups",wave.groups):current_mass+=_enemy_mass(String(group[0]))*int(group[1])
		for group in ahead.get("budget_groups",ahead.groups):ahead_mass+=_enemy_mass(String(group[0]))*int(group[1])
		wave=ahead.duplicate(true)
		# Advance composition, keeping this batch's original durability budget.
		wave["early_mass_scale"]=current_mass/maxf(1.0,ahead_mass)
		low_only=false
	var density = float(difficulty_mult()["count"])
	var spacing := 0.27 if Content.is_flag_batch(wave_no) else 0.38
	var original: Array = []
	var cavern: bool = String(level.get("map", "")) == "cavern" and not level.get("lane_weights", []).is_empty()
	var shore_arrival := shore.enabled() and shore.map_key() == "island"
	var mass = 0.0
	var early_scale: float=float(wave.get("early_mass_scale",1.0))
	var budget_groups: Array = wave.get("budget_groups", wave["groups"])
	var guest_slots: Array = wave.get("guest_slots", [])
	var actual_mass := 0.0
	for index in budget_groups.size():
		var group: Array = budget_groups[index]
		var expected = maxf(1.0, float(group[1]) * count_mul) * density
		var count = maxi(0, int(floor(expected)) + int(rng.randf() < fposmod(expected, 1.0)))
		var source = String(group[0])
		var picks: Array = guest_slots[index] if not guest_slots.is_empty() else [source]
		for i in count:
			var pick := String(picks[mini(picks.size() - 1, int(float(i) * picks.size() / count))])
			var type := pick if endless_active else Content.wave_guest_type(pick, wave_no + (Content.WAVES_PER_GROUP*factor("early") if wave_no>=0 else 0))
			original.append({
				"t": time + delay + original.size() * spacing + rng.randf() * 0.25,
				"type": type, "row": -1 if cavern or shore_arrival else choose_spawn_row(type), "wave_no": wave_no,
				"boss_wave": boss_wave,
			})
			actual_mass += _enemy_mass(type)
		mass += _enemy_mass(source) * count
	if mass_ratio >= 1.0:
		if actual_mass > 0.0 and not is_equal_approx(actual_mass, mass * mass_ratio):
			for entry in original:
				entry["mass_scale"] = mass * mass_ratio / actual_mass
		if not is_equal_approx(early_scale,1.0):
			for entry in original:entry.mass_scale=float(entry.get("mass_scale",1.0))*early_scale
		if cavern:
			_assign_cavern_rows(original)
		shore.pair_first_current(original, wave_no)
		spawn_queue.append_array(original)
		return
	var roster: Array[String] = []
	for entry in original:
		roster.append(String(entry["type"]))
	var durability = 1.0
	if mass_ratio < 1.0:
		var budget = mass * mass_ratio
		var kept: Array[String] = []
		var kept_mass = 0.0
		var pool: Array[String] = roster.duplicate()
		while not pool.is_empty():
			var type: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
			if low_only and String(Content.ZOMBIES[type]["tier"]) != "l":
				type = "ghost" if rng.randf() < 0.65 else "tongue"
			kept.append(type)
			kept_mass += _enemy_mass(type)
			if kept_mass >= budget:
				break
		while low_only and kept_mass < budget:
			var type = "ghost" if rng.randf() < 0.65 else "tongue"
			kept.append(type)
			kept_mass += _enemy_mass(type)
		roster = kept
		durability = budget / kept_mass if kept_mass > 0.0 else 1.0
	var entries: Array = []
	for i in roster.size():
		var type = roster[i]
		entries.append({
			"t": time + delay + i * spacing + rng.randf() * 0.25,
			"type": type, "row": -1 if cavern or shore_arrival else choose_spawn_row(type), "wave_no": wave_no,
			"mass_scale": durability*early_scale, "boss_wave": boss_wave,
		})
	if cavern:
		_assign_cavern_rows(entries)
	shore.pair_first_current(entries, wave_no)
	spawn_queue.append_array(entries)


## 先安排有专门权重的客种，再用普通客种补足两类来路的耐久权重。
func _assign_cavern_rows(entries: Array) -> void:
	var water: Array = level.get("water_rows", [])
	var weights: Array = level.get("lane_weights", [])
	var water_share := 0.0
	var weight_total := 0.0
	for row in weights.size():
		weight_total += float(weights[row])
		if water.has(row):
			water_share += float(weights[row])
	if weight_total > 0.0:
		water_share /= weight_total
	var forced_water := 0.0
	var flexible := 0.0
	var total := 0.0
	for entry in entries:
		var type := String(entry["type"])
		var guest: Dictionary = Content.ZOMBIES[type]
		var mass := _enemy_mass(type) * float(entry.get("mass_scale", 1.0))
		total += mass
		if bool(guest.get("water_only", false)) or bool(guest.get("land_only", false)) or guest.get("tier", "") == "h":
			entry.row = choose_spawn_row(type)
			if water.has(int(entry.row)):
				forced_water += mass
		else:
			flexible += mass
	var flexible_water := water_share
	if flexible > 0.0:
		flexible_water = clampf((water_share * total - forced_water) / flexible, 0.0, 1.0)
	for entry in entries:
		if int(entry.row) < 0:
			entry.row = choose_spawn_row(String(entry.type), flexible_water, water_share)


func _enemy_mass(type: String) -> float:
	var def: Dictionary = Content.ZOMBIES[type]
	return float(def["hp"]) + float(def.get("armor", 0.0))


func special_opening() -> bool:
	return not endless_active and bool(level.get("special", false)) and boss == null and special_bosses_completed > 0 \
		and special_bosses_completed < level.get("boss_checkpoints", []).size() \
		and wave_index == special_bosses_completed * 12


func displayed_wave_count() -> int:
	return wave_index + 1 if special_opening() else wave_index


func completed_major_waves() -> int:
	if endless_active:
		return endless_cleared_waves
	var first_uncleared = wave_index
	for entry in spawn_queue:
		var index = int(entry.get("wave_no", -1))
		if index >= 0:
			first_uncleared = mini(first_uncleared, index)
	for z in zombies:
		if (z.alive() or (not z.dead and z.revive_at >= 0.0)) and z.wave_no >= 0:
			first_uncleared = mini(first_uncleared, z.wave_no)
	if boss != null and boss.alive() and not bool(level.get("special", false)):
		first_uncleared = mini(first_uncleared, wave_index - Content.WAVES_PER_GROUP)
	return maxi(0, int(first_uncleared / Content.WAVES_PER_GROUP))


func summon_next_wave() -> bool:
	if not is_dawn_active():
		return _summon_next_wave()
	var already_waiting := spawn_queue.duplicate()
	var queued := _summon_next_wave()
	if queued:
		for entry in spawn_queue:
			if not already_waiting.any(func(previous): return is_same(previous, entry)):
				entry["dawn_manual_until"] = dawn_until
	return queued


func _summon_next_wave() -> bool:
	if endless_active:
		if not endless_can_summon():
			return false
		if endless_wave == 0 or endless_rest_until > 0.0:
			_start_endless_wave()
		_queue_endless_batch()
		return true
	if training or boss!=null or checkpoint_waiting() or time<special_rest_until:
		return false
	var waves: Array = level.get("waves", [])
	if wave_index >= waves.size():
		return false
	var wave: Dictionary = waves[wave_index]
	wave_index += 1
	var wave_no = wave_index - 1
	queue_wave(wave, wave_no)
	shake = maxf(shake, 4.0)
	return true


func _reset_endless() -> void:
	_empty_batch_due_at = -1.0
	endless_shop = EndlessShopRules.initial_state()
	endless_active = false
	endless_wave = 0
	endless_cleared_waves = 0
	endless_boss_kills = 0
	endless_start_time = 0.0
	endless_rest_until = 0.0
	endless_boss_waiting = false
	endless_boss_wait_since = 0.0
	endless_record_broken = false
	endless_record_best = 0
	endless_record_notice_until = 0.0
	endless_current_waves.clear()
	endless_next_batch = 0
	endless_batch_at = 0.0
	endless_spawn_paused = false
	endless_speed_mul = 1.0
	endless_dps_mul = 1.0
	endless_kills_at_entry = 0
	endless_ultimates.clear()


func enter_endless(already_settled := false) -> bool:
	if endless_active or training or tutorial != null or level_id < 1 or level_id > Content.LEVELS.size():
		return false
	if not already_settled and not is_cleared():
		return false
	_reset_endless()
	endless_active = true
	endless_start_time = time
	endless_rest_until = time + 10.0
	endless_kills_at_entry = kills
	boss = null
	result = {}
	nightmare_failed = false
	for guest in zombies:
		guest.dead = true
	zombies.clear()
	spawn_queue.clear()
	pending_spawns.clear()
	wave_index = Content.wave_groups(level) * Content.WAVES_PER_GROUP
	last_group = Content.wave_group_of(level, wave_index) - 1
	for plant in plants:
		note_endless_ultimate(plant)
	banner = {"text": "无尽夜幕 · 整阵备战", "t": 4.0, "max": 4.0}
	return true


func note_endless_ultimate(plant: Plant) -> void:
	if endless_active and plant.is_ultimate and not plant.dead:
		endless_ultimates[plant.type] = maxi(int(endless_ultimates.get(plant.type, 0)), plant.ultimate_power)


func endless_pressure() -> float:
	return Content.endless_pressure(endless_wave)


func endless_can_summon() -> bool:
	return endless_active and not endless_shop_open() and boss == null and not endless_boss_waiting \
		and (endless_wave == 0 or endless_rest_until > 0.0 or endless_next_batch < Content.WAVES_PER_GROUP)


func endless_shop_open() -> bool:
	return _desktop_rules and endless_active and bool(endless_shop.open)


func open_endless_shop() -> bool:
	if not _desktop_rules or not endless_active or endless_wave <= 0 or endless_wave % 4 != 0 \
			or endless_boss_kills <= int(endless_shop.k):
		return false
	endless_shop.open = true
	endless_shop.k = endless_boss_kills
	endless_shop.r = 0
	_draw_shop_shelf()
	return true


func _draw_shop_shelf() -> void:
	var generator := RandomNumberGenerator.new()
	var cursor := String(endless_shop.rng_state)
	if cursor.is_empty():
		generator.seed = hash([str(rng.seed), level_id, "nightmarket-endless-shop"])
	else:
		generator.state = int(cursor)
	endless_shop.shelves = EndlessShopRules.draw_shelf(self, generator)
	endless_shop.rng_state = str(generator.state)
	endless_shop.sold = [false, false, false]


func endless_shop_refresh_cost() -> int:
	return EndlessShopRules.refresh_cost(int(endless_shop.k), int(endless_shop.r))


func roll_endless_shop() -> bool:
	if not endless_shop_open():
		return false
	var cost := endless_shop_refresh_cost()
	if sun < cost:
		return false
	sun -= cost
	endless_shop.r = int(endless_shop.r) + 1
	_draw_shop_shelf()
	update_lantern_realm(0.0)
	return true


func endless_shop_offers() -> Array:
	var offers: Array = []
	for slot in endless_shop.shelves.size():
		var id := String(endless_shop.shelves[slot])
		if not EndlessShopRules.ITEMS.has(id):
			offers.append({"id": "", "sold": false, "eligible": false})
			continue
		var item: Dictionary = EndlessShopRules.ITEMS[id]
		var n := int(endless_shop.counts.get(id, 0))
		var tier := int(item.tier)
		var sold := bool(endless_shop.sold[slot])
		var description := String(item.copy)
		if id == "market_charter":
			description += " 每艘船送来 %d 香火。" % (600 + 100 * int(endless_shop.k))
		offers.append({"id": id, "name": item.name, "description": description, "rarity": EndlessShopRules.RARITIES[tier],
			"rarity_name": EndlessShopRules.RARITY_NAMES[tier], "color": EndlessShopRules.RARITY_COLORS[tier],
			"price": EndlessShopRules.price(id, int(endless_shop.k), n), "limit": int(item.get("limit", 0)),
			"bought": n, "sold": sold, "eligible": not sold and EndlessShopRules.eligible(self, id),
			"selection": String(item.get("selection", ""))})
	return offers


func _shop_item_at(slot: int) -> String:
	if not endless_shop_open() or slot < 0 or slot >= endless_shop.shelves.size() or bool(endless_shop.sold[slot]):
		return ""
	return String(endless_shop.shelves[slot])


func endless_shop_choices(slot: int, payload: Dictionary = {}) -> Array:
	var id := _shop_item_at(slot)
	if not EndlessShopRules.ITEMS.has(id) or not EndlessShopRules.eligible(self, id):
		return []
	return EndlessShopRules.choices(self, id, payload)


func buy_endless_item(slot: int, payload: Dictionary = {}) -> bool:
	var id := _shop_item_at(slot)
	if not EndlessShopRules.ITEMS.has(id) or not EndlessShopRules.eligible(self, id):
		return false
	var n := int(endless_shop.counts.get(id, 0))
	var cost := EndlessShopRules.price(id, int(endless_shop.k), n)
	if sun < cost:
		return false
	var selected := String(EndlessShopRules.ITEMS[id].get("selection", ""))
	if not selected.is_empty():
		var candidates := EndlessShopRules.choices(self, id, payload)
		if id == "restore_guardian" and not payload.has("target") and candidates.size() == 1:
			payload = {"target": candidates[0].key}
		var key: Variant = payload.get("target")
		if key == null or not candidates.any(func(choice): return choice.key == key):
			return false
	var removed_index := -1
	if id == "swap_card":
		removed_index = cards.find_custom(func(card): return card.id == payload.get("remove"))
		if removed_index < 0:
			return false
	sun -= cost
	if id == "swap_card":
		cards[removed_index] = _new_card(String(payload.target))
	elif id == "extra_slot":
		endless_shop.extra_slots = int(endless_shop.extra_slots) + 1
		cards.append(_new_card(String(payload.target)))
	else:
		EndlessShopRules.effect_source(id).apply(self, id, payload)
	endless_shop.counts[id] = n + 1
	endless_shop.sold[slot] = true
	update_lantern_realm(0.0)
	return true


func _new_card(type: String) -> Dictionary:
	return {"id": type, "def": Content.PLANTS[type], "cd": 0.0, "discount": 0}


func close_endless_shop() -> bool:
	if not endless_shop_open():
		return false
	endless_shop.open = false
	endless_rest_until = time + 8.0
	return true


func _start_endless_wave() -> void:
	if endless_rest_until > time:
		banner.clear()
	endless_rest_until = 0.0
	endless_wave += 1
	if _desktop_rules:
		EndlessShopBuffs.on_wave_started(self)
	endless_next_batch = 0
	endless_batch_at = time
	endless_current_waves = Content.build_endless_wave_group(level, endless_wave, rng, factor("early"))
	var scale := Content.endless_scaling(level, endless_wave)
	count_mul = float(scale.count)
	hp_mul = float(scale.hp)
	endless_speed_mul = float(scale.speed)
	endless_dps_mul = float(scale.dps)


func _queue_endless_batch() -> void:
	_empty_batch_due_at = -1.0
	var wave: Dictionary = endless_current_waves[endless_next_batch]
	var wave_no: int = wave_index
	_note_lantern_major_wave(wave_no)
	wave_index += 1
	last_group = Content.wave_group_of(level, wave_no)
	endless_next_batch += 1
	endless_batch_at = time + 18.0 * (0.75 if factor("rush") > 0 else 1.0)
	shore.on_batch(wave_no)
	queue_roster(wave, wave_no)
	var flag := bool(wave.flag)
	sfx("alert" if flag else "wave")
	if flag:
		_queue_wave_herald(wave_no)
		if factor("curfew") > 0:
			curfew_until = time + 5.0
		banner = {"text": "无尽第 %d 波 · 执幡客到" % endless_wave, "t": 3.6, "max": 3.6}
		shake = maxf(shake, 7.0)


func _endless_live_guests() -> int:
	var count := 0
	for guest in zombies:
		if guest.boss_role == "" and guest.alive():
			count += 1
	return count


func _complete_endless_wave() -> void:
	endless_cleared_waves = maxi(endless_cleared_waves, endless_wave)
	if not cheated and not endless_record_broken and endless_cleared_waves > endless_record_best:
		endless_record_broken = true
		endless_record_notice_until = time + 3.0


func _finish_endless_boss() -> void:
	endless_boss_kills += 1
	if _desktop_rules:
		endless_shop.rush_wave_uses = 0
	lantern_wave_saves = 0
	boss = null
	endless_rest_until = time + 8.0
	_complete_endless_wave()
	var bonus := 500 + 250 * int(endless_wave / 4.0)
	sun += bonus
	float_text(Vector2(Geo.BOARD_X + Geo.BOARD_W * 0.50, Geo.BOARD_Y + Geo.BOARD_H * 0.45),
		"退散恶首 · 礼香 +%d" % bonus, Color("#f8cc81"), 24, 2.2)
	banner = {"text": "恶首退散 · 整阵备战", "t": 3.6, "max": 3.6}
	for plant in plants:
		if not plant.dead:
			plant.skill_ready_at -= maxf(0.0, plant.skill_ready_at - time) * 0.5
			plant.mortar_active_ready_at -= maxf(0.0, plant.mortar_active_ready_at - time) * 0.5
	unique_skill_ready_at -= maxf(0.0, unique_skill_ready_at - time) * 0.5
	additions.bloom_skill_ready_at -= maxf(0.0, additions.bloom_skill_ready_at - time) * 0.5
	open_endless_shop()


func _update_endless_waves() -> void:
	if boss != null:
		if boss.finished():
			_finish_endless_boss()
		else:
			_release_queued_zombies()
		return
	if is_dawn_active():
		_release_queued_zombies()
		return
	if endless_wave == 0 or endless_rest_until > 0.0:
		if time < endless_rest_until:
			return
		_start_endless_wave()
	var batch_ready := time + 0.000001 >= _empty_batch_due_at if _empty_batch_due_at >= 0.0 else time >= endless_batch_at
	if endless_next_batch < Content.WAVES_PER_GROUP and batch_ready:
		_queue_endless_batch()
		batch_ready = false
	_release_queued_zombies()
	if endless_next_batch < Content.WAVES_PER_GROUP or not spawn_queue.is_empty() or not pending_spawns.is_empty():
		return
	var live := active_zombies()
	if endless_wave % 4 == 0:
		if not endless_boss_waiting:
			endless_boss_waiting = true
			endless_boss_wait_since = time
		if live == 0 or time >= endless_boss_wait_since + 15.0:
			endless_boss_waiting = false
			var round_no := int(endless_wave / 4.0)
			begin_boss(Content.endless_boss(level, round_no), wave_index, true, true, round_no)
	elif (not _desktop_rules and live <= 2) or batch_ready:
		_complete_endless_wave()
		_start_endless_wave()
		_queue_endless_batch()


const PROJECTILE_SPEED_SCALE = 0.6


## 在混合地形中，高阶普通恶客的陆路平均权重是水路的两倍。
func choose_spawn_row(type: String, flexible_water: float = -1.0, water_share: float = 0.0) -> int:
	var market_row: int = chapter.spawn_row()
	if market_row >= 0 and not bool(Content.ZOMBIES.get(type,{}).get("water_only",false)): return market_row
	var water: Array = level.get("water_rows", [])
	if shore.enabled() and shore.map_key() == "island":
		water = shore.arrival_water_rows()
	var def: Dictionary = Content.ZOMBIES.get(type, {})
	var water_only := bool(def.get("water_only", false))
	var land_only := bool(def.get("land_only", false))
	var high_tier := String(def.get("tier", "")) == "h"
	var weights: Array = level.get("lane_weights", [])
	if weights.is_empty() and water.is_empty():
		return -1 if water_only else rng.randi_range(0, rows - 1)
	var choices: Array = []
	var total = 0.0
	var high_mix := high_tier and not water_only and not land_only and not water.is_empty() and water.size() < rows
	var water_scale := 1.0
	var land_scale := 1.0
	if high_mix:
		var water_weight := 0.0
		var land_weight := 0.0
		for row in rows:
			var weight := float(weights[row]) if not weights.is_empty() else (2.0 / 3.0 if water.has(row) else 1.0)
			if water.has(row):
				water_weight += weight
			else:
				land_weight += weight
		water_scale = water.size() / maxf(0.001, water_weight)
		land_scale = 2.0 * (rows - water.size()) / maxf(0.001, land_weight)
	for row in rows:
		var wet := water.has(row)
		if (land_only and wet) or (water_only and not wet):
			continue
		var weight = float(weights[row]) if not weights.is_empty() else (2.0 / 3.0 if wet else 1.0)
		if high_mix:
			weight *= water_scale if wet else land_scale
		elif flexible_water >= 0.0 and not water_only and not high_tier and water_share > 0.0 and water_share < 1.0:
			var share := flexible_water / water_share if wet else (1.0 - flexible_water) / (1.0 - water_share)
			weight *= share
		if weight <= 0.0:
			continue
		total += weight
		choices.append([row, total])
	if choices.is_empty():
		return -1
	var draw = rng.randf() * total
	for choice in choices:
		if draw < float(choice[1]):
			return int(choice[0])
	return int(choices.back()[0])


func spawn_market_arrivals(type: String, row: int, opts: Dictionary = {}) -> int:
	var triple := chapter.triple_market_active() and type != "wave-herald" and not bool(Content.ZOMBIES.get(type, {}).get("water_only", false))
	var entry_row: int = chapter.market_lane_cursor % 6 if triple else row
	if spawn_zombie(type, entry_row, opts) == null: return 0
	if triple:
		chapter.next_market_lane()
		chapter.market_base_count += 1
		if chapter.market_base_count % 2 == 0 and spawn_zombie(type, chapter.market_lane_cursor % 6, opts) != null:
			chapter.next_market_lane()
			return 2
	return 1


func spawn_zombie(type: String, row: int, opts: Dictionary = {}) -> Zombie:
	if boss != null and boss.alive() and not bool(opts.get("sedan_split", false)) and not bool(opts.get("boss_wave", false)) \
			and not bool(opts.get("guest_summoned", false)) \
			and active_zombies() >= int(boss.config.adds.live_cap):
		return null
	var def: Dictionary = Content.ZOMBIES.get(type, {})
	if def.is_empty() or (bool(def.get("sedan_only", false)) and not bool(opts.get("sedan_split", false))):
		return null
	var hp_mult = hp_mul * float(difficulty_mult()["hp"]) * float(opts.get("mass_scale", 1.0))
	var hp_factor = float(opts.get("hp_factor", 1.0))
	var z = Zombie.new()
	z.uid="z%d" % z.get_instance_id()
	z.type = type
	z.def = def
	if endless_active:
		z.endless_speed_mul = endless_speed_mul
		z.endless_dps_mul = endless_dps_mul
	z.wave_no = int(opts.get("wave_no", -1))
	z.shore_short = bool(opts.get("shore_short",false))
	z.shore_timber = bool(opts.get("shore_timber",false))
	if type == "sedan":
		z.sedan_has_bride = bool(opts["sedan_bride"]) if opts.has("sedan_bride") else rng.randf() < 0.5
	z.row = clampi(row, 0, rows - 1)
	if bool(def.get("water_only", false)) and z.row not in level.get("water_rows", []) and not shore.flooded(Geo.COLS,z.row) and not bool(opts.get("restore_unit",false)):
		z.row = choose_spawn_row(type)
		if z.row < 0:
			return null
	z.pos = Vector2(float(opts.get("x", Geo.BOARD_X + Geo.BOARD_W + rng.randf() * Geo.SPAWN_BUFFER)),
		row_y(z.row) + 4.0)
	if def.has("reed_shot"):
		z.reed_stop_x = z.pos.x - Geo.CELL_W * float(def.reed_shot.steps)
	z.hp = maxf(1.0, round(float(def["hp"]) * hp_mult * hp_factor))
	z.max_hp = z.hp
	z.armor = maxf(0.0, round(float(def.get("armor", 0.0)) * hp_mult))
	z.max_armor = z.armor
	z.armor_type = String(def.get("armor_type", ""))
	z.armor_name = String(def.get("armor_name", ""))
	z.speed = float(def["speed"])
	if type == "incense-thief": z.theft_ready_at = time + 5.0
	if def.has("special_period"):
		z.guest_special_at = time + (5.0 if type=="shield-envoy" else 4.0)
	if type == "phaseguard":
		z.phase_form = int(opts["phase_form"]) if opts.has("phase_form") else rng.randi_range(0, 1)
	z.death_dur = 1.0 if bool(def.get("large", false)) else 0.5
	z.silence_until=maxf(z.silence_until,global_silence_until)
	z.anim = rng.randf() * TAU
	z.phase = rng.randf() * TAU
	z.aura_t = 0.8 + rng.randf() * float(def["aura"]["interval"]) if def.has("aura") else 0.0
	z.support_t = 1.5 + rng.randf() * float(def["support"]["interval"]) \
		if def.has("support") else 0.0
	zombies.append(z)
	if _updating_shots:
		_projectile_index_dirty = true
	if shore.enabled() and shore.map_key() == "island": _update_water_pose(z,0.0)
	return z


func make_boss_proxy(role: String, row: int, x: float, health: float, extra: Dictionary) -> Zombie:
	var z=Zombie.new()
	z.uid="z%d" % z.get_instance_id()
	z.type="boss_"+role
	z.boss_role=role
	z.boss_meta=extra
	z.row=clampi(row,0,rows-1)
	z.pos=Vector2(x,row_y(z.row)+4.0)
	z.hp=health;z.max_hp=health
	z.def={"name":"恶首本体" if role=="body" else "恶首机关","hp":health,"large":role=="body",
		"speed":0.0,"damage":0.0,"tier":"h" if role=="body" else "l","sprite_h":70}
	zombies.append(z)
	if _updating_shots:
		_projectile_index_dirty = true
	return z


func flush_pending_spawns() -> void:
	if pending_spawns.is_empty():
		return
	var list = pending_spawns
	pending_spawns = []
	for entry in list:
		var options = Dictionary(entry).duplicate()
		options["hp_factor"] = float(entry.get("hp_factor", 1.0))
		spawn_zombie(String(entry["type"]), int(entry["row"]), options)


# ── 状态（不叠加）────────────────────────────────────────────────────────────
func apply_slow(z: Zombie, duration: float, amount: float = 0.5, source: String = "legacy") -> void:
	if not enemy_target(z):return
	if not z.managed_slows and z.slow_t>0:Attr.put(z.attribute_penalties,"speed","legacy",z.slow_amount,z.slow_t,time)
	z.managed_slows=true
	Attr.put(z.attribute_penalties,"speed",source,clampf(amount,0,.9),duration,time)
	_refresh_guest_attributes(z)


func apply_vulnerable(z: Zombie, duration: float, amount: float, source: String = "legacy") -> void:
	if not enemy_target(z):return
	if not z.managed_vulnerability and z.vuln_t>0:Attr.put(z.vulnerability_sources,"body","legacy",z.vuln,z.vuln_t,time)
	z.managed_vulnerability=true
	Attr.put(z.vulnerability_sources,"body",source,amount,duration,time)
	_refresh_guest_attributes(z)


func apply_burn(z: Zombie, duration: float, dps: float, src: String = "", owner_uid: String = "") -> void:
	if not enemy_target(z) or duration <= 0.0 or dps <= 0.0:
		return
	if z.type=="mist-hat" and time>=z.silence_until:duration*=.5
	var current = z.burn_dps if z.burn_t > 0.0 else 0.0
	if dps > current + 0.0001 or (absf(dps - current) <= 0.0001 and duration > z.burn_t):
		z.burn_dps = dps
		z.burn_t = duration
		z.burn_src = src
		z.burn_owner_uid = owner_uid


## ── 共享控制账本（批复 §3：防止错峰永久控制）───────────────────────────────
## 新增的硬控制按受害者共享：滚动 4 秒内普通累计最多 1 秒、大型 0.5 秒；
## 已在控制中不刷新时长；控完普通 0.3 秒、大型 0.6 秒免疫再控；
## 剩余额度不足 0.1 秒直接拒绝事件——被拒的判死不能剥甲，也不排队补触发。
const CC_WINDOW = 4.0
const CC_BUDGET = [1.0, 0.5]            # [普通, 大型]
const CC_IMMUNE = [0.3, 0.6]
const CC_MIN = 0.1


func _ledger_prune(z: Zombie) -> void:
	var keep: Array = []
	for entry in z.cc_log:
		if float(entry[0]) + CC_WINDOW > time:
			keep.append(entry)
	z.cc_log = keep
	keep = []
	for entry in z.mv_log:
		if float(entry[0]) + MV_WINDOW > time:
			keep.append(entry)
	z.mv_log = keep


func try_hard_cc(z: Zombie, duration: float) -> bool:
	if not enemy_target(z) or duration <= 0.0:
		return false
	# 用 0.0001 而不是 0：逐帧减 dt 会留下 1e-17 的尾巴，免疫期就永远走不完
	if z.stun_t > 0.0001 or z.cc_immune > 0.0001:
		return false
	var large = 1 if z.is_large() else 0
	_ledger_prune(z)
	var used = 0.0
	for entry in z.cc_log:
		used += float(entry[1])
	var left = float(CC_BUDGET[large]) - used
	if duration < CC_MIN or left < CC_MIN:
		return false
	var granted = minf(duration, left)
	z.cc_log.append([time, granted])
	apply_stun(z, granted)
	z.cc_immune = float(CC_IMMUNE[large])
	return true


## 位移另记一本账：滚动 6 秒内普通 0.6 格、大型 0.2 格，超额截短、不累积到下一次。
## 拉近与反向行走都消耗绝对额度，不能正负抵销刷预算。
## 受保护的旧石磨击退传 truncate=false：只记消耗、不截短。
const MV_WINDOW = 6.0
const MV_BUDGET = [0.6, 0.2]


func move_zombie(z: Zombie, cells: float, truncate: bool = true) -> float:
	if not enemy_target(z) or absf(cells) <= 0.0001:
		return 0.0
	if z.boss_role != "":
		return 0.0
	var large = 1 if z.is_large() else 0
	var amount = absf(cells)
	_ledger_prune(z)
	if truncate:
		var used = 0.0
		for entry in z.mv_log:
			used += float(entry[1])
		amount = minf(amount, maxf(0.0, float(MV_BUDGET[large]) - used))
		if amount <= 0.0001:
			return 0.0
	z.mv_log.append([time, amount])
	var delta = amount if cells > 0.0 else -amount
	z.pos.x = clampf(z.pos.x + delta * Geo.CELL_W, Geo.BOARD_X, Geo.RETREAT_MAX_X)
	if _updating_shots:
		_projectile_index_dirty = true
	return amount


func apply_stun(z: Zombie, duration: float) -> void:
	if not enemy_target(z) or duration <= 0.0:
		return
	if z.boss_role == "body":
		if boss != null:
			boss.control(duration,z)
		return
	z.stun_t = maxf(z.stun_t, duration)
	z.eating = false
	for i in 4:
		add_particle({
			"x": z.pos.x + rng.randf_range(-11, 11),
			"y": z.pos.y - 54.0 + rng.randf_range(-6, 6),
			"vx": rng.randf_range(-25, 25), "vy": -20.0 - rng.randf() * 40.0,
			"life": 0.5, "max": 0.5, "size": 2.0 + rng.randf() * 2.0,
			"color": Color("#ffe09a"), "kind": "circle",
		})


func apply_shot_statuses(z: Zombie, shot: Shot) -> void:
	if not enemy_target(z):
		return
	if shot.vuln > 0.0:
		apply_vulnerable(z, shot.vuln_duration, shot.vuln, shot.src)
	if shot.burn > 0.0:
		apply_burn(z, shot.burn_duration, shot.burn, String(shot.src), shot.owner_uid)
	if shot.slow > 0.0:
		apply_slow(z, shot.slow_duration, shot.slow, shot.src)
	if shot.root_chance > 0.0 and rng.randf() < shot.root_chance:
		apply_stun(z, shot.root_duration)


## 燎原（炭火盆 2-3）：射弹命中后爆炸，把灼烧一类的状态溅给旁边的恶客。
func apply_shot_blast(shot: Shot, victim: Zombie) -> void:
	if shot.blast <= 0.0 and shot.torch_splash_ratio <= 0.0 and shot.firework_radius <= 0.0:
		return
	var touched = false
	var splash_sight := bool(shot.payload.get("sight", false)) or bool(shot.payload.get("true_sight", false))
	for z in zombies:
		if not enemy_target(z) or z == victim:
			continue
		var distance = z.pos.distance_to(victim.pos)
		if shot.firework_radius > 0.0 and distance <= shot.firework_radius:
			damage_zombie(z, shot.damage * shot.firework_splash, false, false, String(shot.src), "", false, "area", shot.owner_uid, splash_sight)
			touched = true
		if shot.torch_splash_ratio > 0.0 and distance <= shot.torch_splash_radius:
			damage_zombie(z, shot.damage * shot.torch_splash_ratio, false, false, String(shot.src), "", false, "area", shot.owner_uid, splash_sight)
			touched = true
		if shot.blast <= 0.0 or distance > shot.blast:
			continue
		apply_shot_statuses(z, shot)
		z.hurt = 0.14
		touched = true
	ring(shot.pos + Vector2(0, -6), Color(1.0, 0.66, 0.3, 0.5),
		maxf(shot.firework_radius, maxf(shot.blast, shot.torch_splash_radius)) * 0.9, 0.34)
	spark(shot.pos, Color("#ffab52"), 9 if touched else 5)


# ── 主循环 ──────────────────────────────────────────────────────────────────
func tick(dt: float) -> void:
	if endless_shop_open():
		return
	for card in cards:
		if no_cooldown:
			card["cd"] = 0.0
		else:
			card["cd"] = maxf(0.0, float(card["cd"]) - dt)
	if not banner.is_empty():
		banner["t"] = float(banner["t"]) - dt
		if float(banner["t"]) <= 0.0:
			banner = {}
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 34.0)
	if nightmare_failed:return
	time += dt
	update_lantern_realm(dt)
	_advance_lantern_dawn(dt)
	chapter.tick(dt)
	shore.tick()
	additions.tick(dt)
	v072.tick()
	update_rear_notices()
	_update_craters()
	update_economy(dt)
	update_waves()
	if endless_shop_open():
		return
	if _desktop_rules and endless_active:
		EndlessShopBuffs.tick(self, dt)
	update_plants(dt)
	update_zombies(dt)
	update_grounds(dt)
	update_shots(dt)
	# 先结算玩家伤害，再落 Boss 延迟伤害；同帧击败优先，杜绝死后拆卡。
	if boss != null:
		boss.tick(dt)
	update_mowers(dt)
	update_orbs(dt)
	update_particles(dt)
	vital_numbers.update(dt)
	if vital_numbers.punch_requested:
		request_hit_stop(.075); vital_numbers.punch_requested=false
	flush_pending_spawns()
	if not endless_active:
		note_wave_peak()
	_cleanup()
	# 这一帧的攻击和召唤都结算过后，从真正清场的时刻开始计时。
	if _empty_batch_due_at < 0.0:
		_track_empty_batch()
	if tutorial != null:
		update_tutorial(dt)
	elif is_cleared() and on_win.is_valid():
		on_win.call()


func _cleanup() -> void:
	var keep_plants: Array = []
	for p in plants:
		if not p.dead:
			keep_plants.append(p)
	plants = keep_plants
	var keep_zombies: Array = []
	for z in zombies:
		if not z.dead:
			keep_zombies.append(z)
	zombies = keep_zombies
	var keep_shots: Array = []
	for s in shots:
		if not s.dead:
			keep_shots.append(s)
	shots = keep_shots
	var keep_orbs: Array = []
	for o in orbs:
		if not bool(o["dead"]):
			keep_orbs.append(o)
	orbs = keep_orbs
	var keep_particles: Array = []
	for p in particles:
		if float(p["life"]) > 0.0:
			keep_particles.append(p)
	particles = keep_particles
	var keep_floaters: Array = []
	for f in floaters:
		if float(f["life"]) > 0.0:
			keep_floaters.append(f)
	floaters = keep_floaters


## 每一波记一笔战况：恶客峰值、最贴门的那个敌人、累计倒下的草木、门神出手次数。
func note_wave_peak() -> void:
	var row: Dictionary = {}
	var old = wave_peak.get(str(wave_index))
	if old is Dictionary:
		row = old
	var alive = active_zombies()
	var nearest = 1.0e9
	for z in zombies:
		if not z.dead:
			nearest = minf(nearest, z.pos.x)
	row["peak"] = maxi(int(row.get("peak", 0)), alive)
	if alive > 0:
		row["deep"] = minf(float(row.get("deep", 1.0e9)), nearest)
	if not row.has("lost_start"):row["lost_start"]=plants_lost
	row["lost"] = maxi(0,plants_lost-int(row.lost_start))
	var touched = used_guardians()
	if not row.has("mowers_start"):row["mowers_start"]=touched
	row["mowers"] = maxi(0,touched-int(row.mowers_start))
	wave_peak[str(wave_index)] = row


## 结算页的复盘数据：主力输出、最险一波、被突破的行、门神余量与星级。
func battle_summary() -> Dictionary:
	var top_type = ""
	var top_damage = 0.0
	var damage_totals := damage_by_type
	if _desktop_rules and recap.complete:
		damage_totals = {}
		for plant in recap.plants.values():
			damage_totals[plant.type] = float(damage_totals.get(plant.type, 0.0)) + float(plant.damage)
	for key in damage_totals:
		if float(damage_totals[key]) > top_damage:
			top_damage = float(damage_totals[key])
			top_type = String(key)
	# 「最险」不等于「最多」：一个贴到门神的高阶恶客，比十个远处的小鬼紧急。
	# 分数 = 数量 + 贴门程度 + 倒下的草木 + 门神出手，四项里谁响听谁的。
	var riskiest = 0
	var risk_peak = 0
	var best_score = -1.0
	var span = maxf(1.0, float(Geo.BOARD_W))
	for key in wave_peak:
		var row: Dictionary = wave_peak[key]
		var alive = int(row.get("peak", 0))
		var deep = 0.0
		if row.has("deep"):
			deep = clampf(1.0 - (float(row["deep"]) - float(Geo.BOARD_X)) / span, 0.0, 1.0)
		var score = float(alive) * 0.35 + deep * 26.0 			+ float(int(row.get("lost", 0))) * 2.0 + float(int(row.get("mowers", 0))) * 6.0
		if score > best_score:
			best_score = score
			riskiest = int(key)
			risk_peak = alive
	var breached_rows: Array = []
	for r in lane_breaches.size():
		if int(lane_breaches[r]) > 0:
			breached_rows.append(r + 1)
	var mowers_used = used_guardians()
	# 整夜一次都没种过草木的行：失败时最该说的一句话往往就是这个
	var empty_rows: Array = []
	for r in rows:
		if not rows_planted.has(r):
			empty_rows.append(r + 1)
	return {
		"top_type": top_type,
		"top_damage": roundi(top_damage),
		"riskiest_wave": riskiest,
		"risk_peak": risk_peak,
		"breached_rows": breached_rows,
		"mowers_used": mowers_used,
		"stars": 3 if mowers_used == 0 else (2 if mowers_used == 1 else 1),
		"star_flags":[true,mowers_used<=1,mowers_used==0,difficulty=="nightmare" and not cheated],
		"nightmare_factors":nightmare_factors.duplicate(),"factor_points":factor_points(),"nightmare_losses":nightmare_losses,
		"left_sun": int(sun),
		"plants_lost": plants_lost,
		"empty_rows": empty_rows,
		"bosses_defeated":boss_history.size() + int(boss != null and not boss.alive()),
		"boss_history":boss_history.duplicate(true),
	}


func battle_recap(final_row: int) -> Dictionary:
	var boss_encounters := boss_history.size() + endless_boss_kills + int(boss != null and not boss.alive())
	return recap.report(final_row, boss_encounters)


func active_zombies() -> int:
	var count = 0
	for z in zombies:
		if (z.alive() or (not z.dead and z.revive_at >= 0.0)) and z.boss_role not in ["body", "prop"]:
			count += 1
	return count


func is_cleared() -> bool:
	if endless_active or training or tutorial != null:
		return false
	if bool(level.get("special",false)) and special_bosses_completed < level.get("boss_checkpoints", []).size():return false
	if boss != null:
		return boss.id != String(level.get("mid_boss", "")) and boss.finished()
	var waves: Array = level.get("waves", [])
	return wave_index >= waves.size() and spawn_queue.is_empty() and zombies.is_empty()


# ── 草木行为 ────────────────────────────────────────────────────────────────
func update_plants(dt: float) -> void:
	refresh_plant_buffs()
	if not fox_link_pulses.is_empty():
		fox_link_pulses = fox_link_pulses.filter(func(pulse): return pulse.until > time)
	var wish_clock_running := not (endless_active and time < endless_rest_until)
	var cable_half_speed := ShopTerrain.active(self, "sky_cloud_cable") and lantern_realm_tier < 2
	for encounter in active_bosses():
		if encounter.state == "intro":
			wish_clock_running = false
			break
	for plant: Plant in plants:
		if plant.dead:
			continue
		plant.shop_cloud_attack_scale = .5 if cable_half_speed and not chapter.deck_exposed(plant) else 1.0
		if plant.type == "ultimate-cat":
			fox.step_plant(plant, dt)
		if _unprotected_in_tide(plant):
			_damage_plant_from_tide(plant, dt)
			if not plant.dead:
				_pause_cloud_plant(plant, dt)
			continue
		if not chapter.present(plant) or plant.transplant_until>time or shore.transit(plant):
			_pause_cloud_plant(plant, dt)
			continue
		if boss!=null:boss.damage_token="plant:%d:%.6f" % [plant.get_instance_id(),time]
		plant.recoil = maxf(0.0, plant.recoil - dt * 3.0)
		plant.lion_wave_t = maxf(0.0, plant.lion_wave_t - dt)
		plant.pulse = maxf(0.0, plant.pulse - dt)
		plant.bite_t = maxf(0.0, plant.bite_t - dt)
		plant.charge = 0.0
		plant.heal_t += dt
		if plant.cheer_t>0:
			plant.cheer_t=maxf(0,plant.cheer_t-dt)
			if plant.cheer_t<=0:plant.cheer=0
		if plant.type == "ultimate-ember" and plant.ember_ready_at >= 0.0:
			_guard_ember_shell(plant)
		if plant.sealed_until > time or plant.sleep_until > time:
			if plant.skill_shots_left>0:plant.skill_next_shot_at=time+.02
			if plant.mortar_burst_left>0:plant.mortar_burst_at=time+.25
			continue
		if wish_clock_running and plant.wish_unlocked() and chapter.deck_exposed(plant):
			plant.wish_survive_t += dt
			var points := floori((plant.wish_survive_t + 0.000001) / UltimateRules.SURVIVE_SECONDS_PER_WISH)
			plant.wish_a2 += points
			plant.wish_survive_t = maxf(0.0, plant.wish_survive_t - points * UltimateRules.SURVIVE_SECONDS_PER_WISH)
		if plant.guard_t > 0.0:
			plant.guard_t = maxf(0.0, plant.guard_t - dt)
		if plant.shell_pulse > 0.0:
			plant.shell_pulse = maxf(0.0, plant.shell_pulse - dt)
		var def := plant.def
		if def.has("five_brew"):
			v072.update_brew(plant,dt)
		elif def.has("blank_orchid"):
			v072.update_orchid(plant,dt)
		elif def.has("watch_bloom"):
			pass # one shared clock is updated once by PlantAdditions.tick.
		elif def.has("vow_toad"):
			additions.update_toad(plant,dt)
		elif def.has("growth_tree"):
			_update_banyan(plant,dt)
		elif def.has("sky_mortar"):
			_update_mortar(plant,dt)
		elif def.has("reed_chime"):
			_update_reed_chime(plant,dt)
		elif def.has("collector"):
			pass
		elif def.has("produce"):
			_update_producer(plant, dt)
		elif def.has("healer"):
			_update_healer(plant, dt)
		elif def.has("kite"):
			_update_sky_kite(plant, dt)
		elif def.has("till"):
			_update_wish_till(plant, dt)
		elif def.has("ember"):
			_update_ember(plant, dt)
		elif def.has("ruin"):
			_update_ruin_cap(plant, dt)
		elif plant.type == "ultimate-shooter":
			_update_ultimate_shooter(plant, dt)
		elif plant.type == "ultimate-ember":
			_update_ultimate_ember(plant, dt)
		elif plant.type == "ultimate-mortar":
			_update_ultimate_mortar(plant, dt)
		elif def.has("shot"):
			_update_shooter(plant, dt)
		elif def.has("pulse"):
			_update_bell(plant, dt)
		elif def.has("censer"):
			_update_censer(plant, dt)
		elif def.has("chomp"):
			_update_umbrella(plant, dt)
		elif def.has("melee"):
			_update_lion(plant, dt)
		elif def.has("mine"):
			_update_mine(plant, dt)
		elif def.has("tangle"):
			_update_kelp(plant)
		elif def.has("homing"):
			_update_cat(plant, dt)
		elif def.has("lob"):
			_update_lobber(plant, dt)
		elif def.has("star"):
			_update_star(plant, dt)
		elif def.has("needle"):
			_update_needle(plant, dt)
		elif def.has("gust"):
			_update_gust(plant, dt)
		elif def.has("firework"):
			_update_firework(plant, dt)
		elif def.has("squash"):
			_update_squash(plant)
		elif def.has("dragon"):
			_update_dragon(plant, dt)
		elif def.has("judge"):
			_update_judge(plant, dt)
		elif def.has("torch"):
			plant.pulse = 0.18 + sin((time + plant.phase) * 3.2) * 0.08
			var tfx: Dictionary = Upgrades.EFFECTS["torch"]
			# 掉星（1-2）：每盆一秒攒回两颗火星的预算，攒不满就不掉
			var cap = float(tfx["sparks_per_second_cap"][plant.tier(1)])
			if cap > 0.0:
				plant.spark_window = minf(cap, plant.spark_window + cap * dt)
		elif plant.type == "wall":
			_update_wall(plant, dt)
		elif def.has("bomb"):
			plant.timer += dt
			if plant.timer >= float(def["bomb"]["fuse"]):
				explode(plant)
	if boss!=null:boss.damage_token=""


func _update_ruin_cap(plant: Plant, dt: float) -> void:
	plant.timer += dt
	var spec: Dictionary = plant.def.ruin
	if plant.timer < float(spec.fuse):
		return
	var reach := int(spec.reach)
	request_hit_stop(0.09)
	plant_action_effect(plant)
	kill_plant(plant, true)
	_create_crater(plant.col, plant.row)
	for z in zombies:
		if enemy_target(z) and absi(z.row - plant.row) <= reach and absf(z.pos.x - plant.pos.x) < (reach + 0.5) * Geo.CELL_W:
			_damage_from_plant_for_recap(plant, z, float(spec.damage) * plant.damage_multiplier())
	for row in range(maxi(0, plant.row - reach), mini(rows, plant.row + reach + 1)):
		ring(Vector2(plant.pos.x, row_y(row)), Color("#d0a1cf"), (reach + 0.5) * Geo.CELL_W, 0.55)
	spark(plant.pos, Color("#b086bd"), 42, 2.1)
	shake = maxf(shake, 13.0)
	sfx("ruin_bloom")


func _update_sky_kite(plant: Plant, dt: float) -> void:
	var interval := float(plant.def.kite.interval) / plant.attack_rate()
	plant.timer = minf(interval, plant.timer + dt)
	if plant.timer < interval:
		return
	var candidates: Array[Zombie] = []
	for z in zombies:
		if enemy_target(z) and z.row == plant.row:
			candidates.append(z)
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a, b): return absf(a.pos.x - plant.pos.x) > absf(b.pos.x - plant.pos.x))
	var tier := plant.tier(1)
	var fx: Dictionary = Upgrades.EFFECTS[plant.type]
	var count := int(fx.targets[tier])
	if tier < 3:
		count = mini(count, candidates.size())
	var power := float(fx.damage[plant.tier(1)])
	for index in count:
		var target := candidates[index if index < candidates.size() else 0]
		var shot := Shot.new()
		shot.kind = "lob"
		shot.look = "kite"
		shot.row = plant.row
		shot.pos = plant.pos + Vector2(14, -36)
		shot.start = shot.pos
		shot.target = target
		shot.tx = target.pos.x
		shot.ty = target.pos.y - 14.0
		shot.flight = clampf(absf(target.pos.x - plant.pos.x) / 630.0, 0.3, 0.95)
		shot.payload["bounces"] = int(fx.bounces[plant.tier(2)])
		shot.payload["bounce_full_first"] = plant.tier(2) == 3
		shot.slow = float(fx.slow[plant.tier(3)])
		shot.slow_duration = 2.0
		shot.payload["silence"] = float(fx.silence[plant.tier(3)])
		_prepare_shot(shot, plant, power)
		shots.append(shot)
	plant.timer = 0.0
	plant.action_at = time
	sfx("kite_shot")


func _direct_incense(plant: Plant, value: int) -> void:
	value = roundi(float(value) * (1.0 + plant.production_bonus))
	value = gain_incense(value)
	record_wish_incense(plant, value)
	plant.action_at = time
	plant.pulse = 0.42
	float_text(plant.pos + Vector2(0, -42), "+%d" % value, Color("#ffd98a"), 17, 0.9)
	sfx("till_income" if plant.type=="wish-till" else "pod_income")


func _till_income(plant: Plant, value: int) -> void:
	_direct_incense(plant, value)
	if plant.tier(2) < 3 or time < plant.income_shot_at or not chapter.deck_exposed(plant):
		return
	plant.income_shot_at = time + 0.4
	var shot := Shot.new()
	shot.look = "coin"
	shot.row = plant.row
	shot.pos = plant.pos + Vector2(18, -20)
	shot.speed = 520.0
	_prepare_shot(shot, plant, 80.0)
	shots.append(shot)
	sfx("till_shot")


func _on_guest_defeated(row: int) -> void:
	for plant in plants:
		if plant.type == "wish-till" and plant.row == row and plant_on_stage(plant) and plant.sealed_until <= time and plant.sleep_until <= time:
			_till_income(plant, int(Upgrades.EFFECTS["wish-till"].income[plant.tier(1)]))


func _update_wish_till(plant: Plant, dt: float) -> void:
	if plant.tier(1) == 3:
		plant.timer += dt * (1.0 + plant.production_haste)/maxf(.1,1.0-plant.production_reduction)
		if plant.timer >= 6.0:
			plant.timer -= 6.0
			_till_income(plant, 50)
	if not chapter.deck_exposed(plant):return
	var tier := plant.tier(3)
	if tier < 2 or time < plant.lane_pull_at:
		return
	var target: Zombie = null
	var nearest := INF
	for z in zombies:
		if not _till_pull_legal(plant, z, tier):
			continue
		var distance := absf(z.pos.x - plant.pos.x)
		if distance < nearest:
			target = z
			nearest = distance
	if target != null:
		var pulled: Array[Zombie] = [target]
		if tier == 3:
			for guest in zombies:
				if guest != target and _till_pull_legal(plant, guest, tier) \
						and guest.pos.distance_to(target.pos) <= 0.5 * Geo.CELL_W:
					pulled.append(guest)
		for guest in pulled:
			guest.pull_started = time
			guest.pull_origin = guest.pos
			guest.pull_row = plant.row
		plant.lane_pull_at = time + float(Upgrades.EFFECTS["wish-till"].pull_interval[tier])
		plant.action_at = time
		ring(plant.pos, Color("#e0c282"), 36.0, 0.5)
		sfx("till_call")


func _till_pull_legal(plant: Plant, guest: Zombie, tier: int) -> bool:
	if not enemy_target(guest) or guest.boss_role != "" or absi(guest.row - plant.row) != 1 or guest.pull_row >= 0:
		return false
	if guest.vault_t > 0.0 or guest.object_hop > 0.0 or (tier < 3 and guest.is_large()):
		return false
	var col := floori((guest.pos.x - Geo.BOARD_X) / Geo.CELL_W)
	if col < 0 or col >= Geo.COLS:
		return false
	var tile := tile_at(col, plant.row)
	if String(tile.kind) in ["pit", "blocked", "edge", "object", "obstacle"]:
		return false
	var water := not String(tile.water).is_empty() or shore.flooded(col, plant.row)
	if (bool(guest.def.get("water_only", false)) and not water) or (bool(guest.def.get("land_only", false)) and water):
		return false
	return true


func _step_lane_pull(z: Zombie) -> void:
	var progress := clampf((time - z.pull_started) / 0.52, 0.0, 1.0)
	z.pos.y = lerpf(z.pull_origin.y, row_y(z.pull_row) + 4.0, smoothstep(0.0, 1.0, progress))
	if progress >= 0.5:
		z.row = z.pull_row
	if progress >= 1.0:
		z.pull_row = -1


const EMBER_TRANSITION := 0.32


func _update_ember(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS[plant.type]
	var tier2 := plant.tier(2)
	var interval := maxf(.15,float(fx.interval[tier2])-(.6 if plant.ember_quick_pending and tier2>=3 else 0.0)) / plant.attack_rate()
	if plant.ember_ready_at >= 0.0:
		if time < plant.ember_ready_at:
			return
		plant.ember_ready_at = -1.0
		plant.ember_ammo = int(fx.ammo[tier2])
		plant.timer = interval
		sfx("cicada_reload")
	plant.timer = minf(interval, plant.timer + dt)
	if plant.timer < interval:
		return
	var target := nearest_any(plant)
	if target == null:
		return
	var tier1 := plant.tier(1)
	var tier3 := plant.tier(3)
	var shot := Shot.new()
	shot.kind = "homing"
	shot.look = "ember"
	shot.owner_uid = plant.uid
	shot.target = target
	shot.row = target.row
	shot.pos = plant.pos + Vector2(20, -30)
	shot.speed = 410.0
	shot.firework_radius = float(fx.radius[tier1]) * Geo.CELL_W
	shot.firework_splash = float(fx.splash[tier1])
	shot.payload = {"revealed": tier3}
	_prepare_shot(shot, plant, float(fx.damage[tier1]))
	shots.append(shot)
	plant.action_at = time
	plant.timer = 0.0
	plant.ember_ammo -= 1
	plant.ember_quick_pending = false
	if plant.ember_ammo <= 0:
		plant.ember_reload_at = time
		plant.ember_ready_at = time + float(fx.reload[tier2])
	sfx("cicada_shot")


func _ember_reclaim(owner_uid: String) -> void:
	for plant in plants:
		if plant.uid != owner_uid or plant.dead:
			continue
		if plant.type == "ember-cicada" and plant.tier(2) >= 3:
			var fx: Dictionary = Upgrades.EFFECTS[plant.type]
			plant.ember_ammo = mini(int(fx.ammo[plant.tier(2)]), plant.ember_ammo + 1)
			if plant.ember_ready_at >= 0.0:
				plant.ember_ready_at = -1.0
				plant.ember_reloaded_at = time
			plant.ember_quick_pending = true
			return
		if plant.type == "ultimate-ember":
			if time < plant.ember_reclaim_cd_at:
				return
			plant.ember_reclaim_cd_at = time + 0.12
			var cap := UltimateRules.ember_ammo_cap(plant.ultimate_power)
			plant.ember_ammo = mini(cap, plant.ember_ammo + 1)
			if plant.ember_ready_at >= 0.0:
				var since_reload: float = time - float(plant.ember_reload_at)
				plant.ember_ready_at = -1.0
				plant.ember_reloaded_at = time
				_cleanse_ember_plant(plant)
				plant.ember_quick_pending = true
				if since_reload >= 0.2:
					_ember_molt_blast(plant)
				sfx("cicada_reload")
			return


func _guard_ember_shell(plant: Plant) -> void:
	plant.sleep_until = 0.0
	plant.sealed_until = 0.0


func _cleanse_ember_plant(plant: Plant) -> void:
	plant.penalties.clear()
	plant.damage_penalty = 0.0
	plant.haste_penalty = 0.0
	_guard_ember_shell(plant)


func _apply_ember_reveal(guest: Zombie, tier: int, power: int, owner_uid: String) -> void:
	if guest == null:
		return
	var group: Array = fox.matching_proxies(guest) if guest.boss_role == "body" else [guest]
	for item: Zombie in group:
		if item == null:
			continue
		item.revealed_tier = maxi(item.revealed_tier, tier)
		if tier >= 4:
			item.revealed_power = maxi(item.revealed_power, power)
			if not owner_uid.is_empty():
				item.revealed_owner_uid = owner_uid


func _pick_ember_targets(plant: Plant, count: int) -> Array[Zombie]:
	var scored: Array = []
	var seen_boss := {}
	for z in zombies:
		if not enemy_target(z):
			continue
		if z.boss_role == "body":
			var slot := int(z.boss_meta.get("encounter_slot", 0))
			var existing = seen_boss.get(slot)
			if existing != null and absf(z.pos.y - plant.pos.y) >= absf(existing.pos.y - plant.pos.y):
				continue
			seen_boss[slot] = z
	var candidates: Array[Zombie] = []
	for z in zombies:
		if not enemy_target(z):
			continue
		if z.boss_role == "body":
			var slot := int(z.boss_meta.get("encounter_slot", 0))
			if seen_boss.get(slot) != z:
				continue
		candidates.append(z)
	if candidates.is_empty():
		return []
	for z in candidates:
		var bucket := 0
		if z.boss_role != "body":
			var high_threat := z.armor > 0.0 or z.type in [
				"artisan", "dreambell", "shield-envoy", "incense-thief",
				"matchmaker", "tamer", "reed-shot", "curtain-effigy",
				"sky-ferry", "sky-wick", "lantern-judge",
			]
			bucket = 2 if high_threat else 1
		scored.append({"z": z, "bucket": bucket, "x": z.pos.x})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.bucket) != int(b.bucket):
			return int(a.bucket) > int(b.bucket)
		return float(a.x) < float(b.x)
	)
	var out: Array[Zombie] = []
	for i in count:
		out.append(scored[i % scored.size()].z)
	return out


func _ember_molt_blast(plant: Plant) -> void:
	var center_guest: Zombie = _mortar_aim_ultimate(plant, 1.6 * Geo.CELL_W)
	if center_guest == null:
		return
	var center := center_guest.pos
	var prev_token := ""
	if boss != null:
		prev_token = String(boss.damage_token)
		boss.damage_token = "ember-molt:%s:%.6f" % [plant.uid, time]
	var dmg := float(UltimateRules.ember_molt_damage(plant.ultimate_power)) * plant.damage_multiplier()
	var burn_dps := float(UltimateRules.ember_burn_dps(plant.ultimate_power))
	for z in zombies.duplicate():
		if not enemy_target(z) or z.pos.distance_to(center) > 1.6 * Geo.CELL_W:
			continue
		_apply_ember_reveal(z, 4, plant.ultimate_power, plant.uid)
		apply_slow(z, 2.5, 0.40, "ultimate-ember")
		apply_burn(z, 4.0, burn_dps, "ultimate-ember", plant.uid)
		damage_zombie(z, dmg, false, false, "ultimate-ember", "ash_ember_molt", false, "area", plant.uid, true)
	if boss != null:
		boss.damage_token = prev_token
	magic_effect("ember-molt", center, 210.0, 0.72)
	shake = maxf(shake, 4.0)
	sfx("firework")


func _resolve_ember_daybreak(plant: Plant) -> void:
	plant.ember_overdrive_until = time + 6.0
	plant.skill_effect_until = time + 6.0
	var dmg := float(UltimateRules.ember_flare_damage(plant.ultimate_power)) * plant.damage_multiplier()
	var burn_dps := float(UltimateRules.ember_burn_dps(plant.ultimate_power))
	var seen_boss_slots := {}
	for z in zombies.duplicate():
		if not enemy_target(z):
			continue
		var slot := int(z.boss_meta.get("encounter_slot", 0)) if z.boss_role == "body" else 0
		if slot > 0 and seen_boss_slots.has(slot):
			continue
		if slot > 0:
			seen_boss_slots[slot] = true
		_apply_ember_reveal(z, 4, plant.ultimate_power, plant.uid)
		apply_burn(z, 4.0, burn_dps, "ultimate-ember", plant.uid)
		z.silence_until = maxf(z.silence_until, time + 5.0)
		apply_stun(z, 1.25 if z.is_large() else 2.5)
		var prev_token := ""
		if z.boss_role == "body" and boss != null:
			prev_token = String(boss.damage_token)
			boss.damage_token = "ember-daybreak:%s:%d:%.6f" % [plant.uid, slot, time]
		damage_zombie(z, dmg, false, false, "ultimate-ember", "ash_ember_daybreak", true, "area", plant.uid, true)
		if z.boss_role == "body" and boss != null:
			boss.damage_token = prev_token
		magic_effect("ember-flare-stun", z.pos, 118.0, 1.4)
	magic_effect("ember-flare-burst", Vector2(800.0, 170.0), 620.0, 0.95)
	shake = maxf(shake, 9.0)
	sfx("capstone")


func _update_ultimate_ember(plant: Plant, dt: float) -> void:
	if plant.ember_flare_at >= 0.0 and time >= plant.ember_flare_at:
		plant.ember_flare_at = -1.0
		_resolve_ember_daybreak(plant)
	var overdrive := time < plant.ember_overdrive_until
	var base_int := 0.30 if overdrive else (0.25 if plant.ember_quick_pending else 0.45)
	var interval := maxf(0.15, base_int / maxf(0.01, plant.attack_rate()))
	if plant.ember_ready_at >= 0.0:
		if time < plant.ember_ready_at:
			return
		plant.ember_ready_at = -1.0
		plant.ember_reloaded_at = time
		plant.ember_ammo = UltimateRules.ember_ammo_cap(plant.ultimate_power)
		_cleanse_ember_plant(plant)
		_ember_molt_blast(plant)
		plant.timer = interval
		sfx("cicada_reload")
	plant.timer = minf(interval, plant.timer + dt)
	if plant.timer < interval:
		return
	var volley_count := 3 if overdrive else 2
	var targets := _pick_ember_targets(plant, volley_count)
	if targets.is_empty():
		return
	var raw_dmg := float(UltimateRules.ember_hit_damage(plant.ultimate_power))
	var burn_dps := float(UltimateRules.ember_burn_dps(plant.ultimate_power))
	var cap := UltimateRules.ember_ammo_cap(plant.ultimate_power)
	if plant.ember_ammo <= 0 and not overdrive:
		plant.ember_ammo = cap
	for target in targets:
		var shot := Shot.new()
		shot.kind = "homing"
		shot.look = "ember-ult"
		shot.start = plant.pos + Vector2(18, -32)
		shot.pos = shot.start
		shot.row = plant.row
		shot.target = target
		shot.speed = 640.0
		shot.retarget = 2
		shot.firework_radius = 0.85 * Geo.CELL_W
		shot.firework_splash = 1.0
		shot.blast = 0.85 * Geo.CELL_W
		shot.burn = burn_dps
		shot.burn_duration = 4.0
		shot.payload = {
			"revealed": 4,
			"revealed_power": plant.ultimate_power,
			"true_sight": true,
			"ignited_bonus": 0.20,
			"air": true,
		}
		_prepare_shot(shot, plant, raw_dmg)
		shots.append(shot)
	plant.action_at = time
	plant.timer = 0.0
	plant.ember_quick_pending = false
	if not overdrive:
		plant.ember_ammo -= 1
		if plant.ember_ammo <= 0:
			plant.ember_reload_at = time
			plant.ember_ready_at = time + 2.0
			_cleanse_ember_plant(plant)
			_ember_molt_blast(plant)
	sfx("cicada_shot")


func _mortar_aim_ultimate(plant: Plant, radius: float, mega: bool = false) -> Zombie:
	var all_targets: Array[Zombie] = []
	for z in zombies:
		if enemy_target(z):
			all_targets.append(z)
	if all_targets.is_empty():
		return null
	var centers: Array[Zombie] = []
	if not mega:
		for z in all_targets:
			if z.pos.x <= Geo.BOARD_X + 2.5 * Geo.CELL_W:
				centers.append(z)
	if centers.is_empty():
		centers = all_targets
	var locked_zones: Array = []
	for shot in shots:
		if not shot.dead and shot.kind == "mortar" and bool(shot.payload.get("locked", false)) and shot.src == "ultimate-mortar":
			locked_zones.append({
				"pos": Vector2(shot.tx, shot.ty + 14.0),
				"r2": float(shot.payload.get("radius", Geo.CELL_W)) * float(shot.payload.get("radius", Geo.CELL_W)),
				"dmg": float(shot.damage),
			})
	var r2 := radius * radius
	var best: Zombie = null
	var best_score := -1.0
	for center in centers:
		var score := 0.0
		var seen_boss := {}
		for other in all_targets:
			if center.pos.distance_squared_to(other.pos) > r2:
				continue
			if other.boss_role == "body":
				var slot := int(other.boss_meta.get("encounter_slot", 0))
				if seen_boss.has(slot):
					continue
				seen_boss[slot] = true
				score += 3.0
				continue
			var incoming := 0.0
			for lz in locked_zones:
				if other.pos.distance_squared_to(lz.pos) <= float(lz.r2):
					incoming += float(lz.dmg)
			var remaining := (other.hp + other.armor) - incoming
			var weight := 0.05
			if remaining > 0.0:
				var heavy_guest := other.is_large() or other.armor > 0.0 or other.type in [
					"artisan", "dreambell", "shield-envoy", "incense-thief",
					"matchmaker", "tamer", "reed-shot", "curtain-effigy",
					"sky-ferry", "sky-wick", "lantern-judge",
				]
				weight = 1.5 if heavy_guest else 1.0
			if other.pos.x <= Geo.BOARD_X + 2.5 * Geo.CELL_W:
				weight += 2.0
			score += weight
		if score > best_score or (is_equal_approx(score, best_score) and best != null and center.pos.x < best.pos.x):
			best_score = score
			best = center
	return best


func _launch_ultimate_mortar_shell(plant: Plant, heavy: bool, mega: bool) -> void:
	var radius_cells := 2.5 if mega else (1.6 if heavy else 1.4)
	var radius := radius_cells * Geo.CELL_W
	var aim_target := _mortar_aim_ultimate(plant, radius, mega)
	var aim: Vector2 = aim_target.pos if aim_target != null else Vector2(plant.mortar_burst_aim)
	if aim == Vector2.ZERO:
		aim = Vector2(Geo.BOARD_X + Geo.CELL_W * 6.5, plant.pos.y)
	else:
		plant.mortar_burst_aim = aim
	var shot := Shot.new()
	shot.kind = "mortar"
	shot.look = "mortar-ult-mega" if mega else ("mortar-ult-heavy" if heavy else "mortar-ult")
	shot.start = plant.pos + Vector2(0, -64)
	shot.pos = shot.start
	shot.row = plant.row
	shot.tx = aim.x
	shot.ty = aim.y - 14.0
	shot.flight = 1.25 if mega else (1.00 if heavy else 1.15)
	var frag_raw := float(UltimateRules.mortar_frag_damage(plant.ultimate_power)) * (1.5 if heavy else 1.0)
	shot.payload = {
		"ash": true,
		"mortar": true,
		"ult_mortar": true,
		"parallel": true,
		"sight": true,
		"air": true,
		"ascend_time": 0.35,
		"lock_lead": 0.45 if mega else 0.25,
		"radius": radius,
		"solo_focus": (not heavy and not mega),
		"frag_count": 0 if mega else (16 if heavy else 12),
		"frag_pierce": 2 if heavy else 1,
		"frag_damage": frag_raw * plant.damage_multiplier(),
		"frag_base": frag_raw * (1.0 - plant.damage_penalty),
		"knock": 0.45 if mega else 0.25,
		"zone_life": 6.0 if mega else 2.5,
		"zone_radius": (2.2 if mega else 1.3) * Geo.CELL_W,
		"zone_damage": float(UltimateRules.mortar_zone_tick_damage(plant.ultimate_power)) * (2.0 if mega else 1.0) * plant.damage_multiplier(),
		"zone_slow": 0.40 if mega else 0.30,
		"zone_haste_pen": 0.30 if mega else 0.25,
		"mega": mega,
		"heavy": heavy,
	}
	var shell_dmg := float(UltimateRules.mortar_mega_damage(plant.ultimate_power) if mega else (UltimateRules.mortar_heavy_damage(plant.ultimate_power) if heavy else UltimateRules.mortar_shell_damage(plant.ultimate_power)))
	_prepare_shot(shot, plant, shell_dmg)
	shots.append(shot)
	plant.action_at = time
	plant.recoil = 1.0
	magic_effect("v055-mortar-muzzle", plant.pos + Vector2(0, -64), 170.0 if (heavy or mega) else 135.0, 0.45)
	sfx("mortar_launch")


func _update_ultimate_mortar(plant: Plant, dt: float) -> void:
	if plant.mortar_mega_at >= 0.0 and time + 0.00001 >= plant.mortar_mega_at:
		plant.mortar_mega_at = -1.0
		_launch_ultimate_mortar_shell(plant, true, true)
		return
	if plant.mortar_salvo_left > 0:
		while plant.mortar_salvo_left > 0 and time + 0.00001 >= plant.mortar_salvo_at:
			_launch_ultimate_mortar_shell(plant, plant.mortar_salvo_heavy, false)
			plant.mortar_salvo_left -= 1
			if plant.mortar_salvo_heavy:
				plant.mortar_salvo_at += 0.15
				if plant.mortar_salvo_left == 0:
					plant.mortar_mega_at = time + 0.35
			else:
				plant.mortar_salvo_at += 0.30
		return
	var interval := 3.6 / maxf(0.01, plant.attack_rate())
	plant.timer = minf(interval, plant.timer + dt)
	plant.charge = plant.timer / interval
	if plant.timer < interval:
		return
	var target := _mortar_aim_ultimate(plant, 1.4 * Geo.CELL_W, false)
	if target == null:
		return
	plant.timer = 0.0
	plant.mortar_burst_aim = target.pos
	_launch_ultimate_mortar_shell(plant, false, false)
	plant.mortar_salvo_heavy = false
	plant.mortar_salvo_left = 2
	plant.mortar_salvo_at = time + 0.30


func _spawn_mortar_scorch_ground(center: Vector2, shot: Shot) -> void:
	var zone_life := float(shot.payload.get("zone_life", 2.5))
	var zone_radius := float(shot.payload.get("zone_radius", 1.3 * Geo.CELL_W))
	var zone_damage := float(shot.payload.get("zone_damage", 45.0))
	var zone_slow := float(shot.payload.get("zone_slow", 0.30))
	var zone_haste := float(shot.payload.get("zone_haste_pen", 0.25))
	var merge_r2 := (0.9 * Geo.CELL_W) * (0.9 * Geo.CELL_W)
	var scorch_count := 0
	var oldest_idx := -1
	for i in grounds.size():
		var g: Dictionary = grounds[i]
		if String(g.get("kind", "")) != "mortar_scorch":
			continue
		if scorch_count == 0:
			oldest_idx = i
		scorch_count += 1
		if String(g.get("owner_uid", "")) == shot.owner_uid and Vector2(g["pos"]).distance_squared_to(center) <= merge_r2:
			g["life"] = maxf(float(g["life"]), zone_life)
			g["damage"] = maxf(float(g["damage"]), zone_damage)
			g["radius"] = maxf(float(g["radius"]), zone_radius)
			g["slow"] = maxf(float(g["slow"]), zone_slow)
			g["haste_pen"] = maxf(float(g.get("haste_pen", 0.0)), zone_haste)
			g["pos"] = Vector2(g["pos"]).lerp(center, 0.35)
			return
	if scorch_count >= 8 and oldest_idx >= 0:
		grounds.remove_at(oldest_idx)
	add_ground("mortar_scorch", center, zone_radius, zone_life, zone_damage, 0.5, zone_slow, 0.6, "ultimate-mortar", {
		"owner_uid": shot.owner_uid,
		"true_sight": true,
		"haste_pen": zone_haste,
		"haste_source": "ultimate-mortar",
	})


func lantern_value(plant: Plant) -> int:
	if plant.type == "ultimate-lantern":
		return roundi(UltimateRules.lantern_incense(plant.ultimate_power) * (1.0 + plant.production_bonus))
	return roundi(float(Upgrades.EFFECTS["lantern"]["value"][plant.tier(1)]) * (1.0 + plant.production_bonus))


func lantern_interval(plant: Plant) -> float:
	var base := 5.0 if plant.type == "ultimate-lantern" else float(Upgrades.EFFECTS["lantern"]["interval"][plant.tier(2)])
	return base * (1.0 - plant.production_reduction) / (1.0 + plant.production_haste)


func _update_producer(plant: Plant, dt: float) -> void:
	if plant.tutorial_idle:
		return
	var interval = lantern_interval(plant)
	plant.timer += dt
	if plant.timer >= interval:
		plant.timer -= interval
		plant.action_at = time
		plant.pulse = 0.45
		sfx("produce")
		var value := lantern_value(plant)
		record_wish_incense(plant, value)
		if plant.type == "ultimate-lantern":
			orbs.append({
				"x": plant.pos.x, "y": plant.pos.y - 30.0, "target_y": plant.pos.y - 30.0,
				"landed": true, "life": 1.0, "value": value,
				"phase": 0.0, "dead": false, "auto_t": 0.0, "lantern_bead": true,
			})
			return
		orbs.append({
			"x": plant.pos.x + rng.randf_range(-22, 22),
			"y": plant.pos.y - 30.0,
			"target_y": plant.pos.y - 30.0,
			"landed": true, "life": 9.0, "value": value,
			"phase": rng.randf() * TAU, "dead": false, "auto_t": 0.0,
		})
		if tutorial != null and tutorial_lesson == 4 and tutorial_step() == "wish" and tutorial.orb.is_empty():
			tutorial.orb = orbs.back()
			tutorial.orb.life = 999999.0
			tutorial.orb.tutorial = true
		# 火树（2-3）：每次产出香火顺手甩出一枚灯焰
		var ember = float(Upgrades.EFFECTS["lantern"]["produce_shot"][plant.tier(2)])
		if ember > 0.0 and chapter.deck_exposed(plant):
			plant.action_at = time
			plant.recoil = 0.8
			var shot = Shot.new()
			shot.pos = plant.pos + Vector2(16.0, -16.0)
			shot.row = plant.row
			shot.speed = 460.0
			_prepare_shot(shot, plant, ember)
			shot.fire = true
			shot.fire_t = 0.5
			shots.append(shot)


func lane_target(plant: Plant) -> Zombie:
	var nearest: Zombie=null
	for z in zombies:
		if enemy_target(z) and z.row == plant.row and (plant.sees_rear or z.pos.x > plant.pos.x + 6.0) and (not _guest_airborne(z) or plant.sees_air):
			if nearest==null or absf(z.pos.x-plant.pos.x)<absf(nearest.pos.x-plant.pos.x):nearest=z
	return nearest


func _siming_can_target(plant: Plant, z: Zombie, forward_only: bool) -> bool:
	return enemy_target(z) and (not forward_only or z.pos.x >= plant.pos.x - 16.0) \
		and (not _guest_airborne(z) or plant.sees_air)


func _siming_has_target(plant: Plant) -> bool:
	for z in zombies:
		if _siming_can_target(plant, z, true):
			return true
	return false


func _update_ultimate_shooter(plant: Plant, dt: float) -> void:
	if plant.skill_shots_left > 0:
		_update_siming_volley(plant)
		return
	if time + 0.00001 < plant.skill_next_shot_at:
		return
	var interval := float(plant.def.shot.interval) / maxf(0.01, plant.attack_rate())
	plant.timer += dt
	if not plant.burst.is_empty():
		plant.burst.next_in -= dt
		while not plant.burst.is_empty() and float(plant.burst.next_in) <= 0.000001:
			_fire_siming_step(plant)
	if plant.timer + 0.000001 < interval:
		return
	if not _siming_has_target(plant):
		plant.timer = minf(plant.timer, interval)
		return
	while not plant.burst.is_empty():
		_fire_siming_step(plant)
	plant.timer = clampf(plant.timer - interval, 0.0, interval)
	plant.ult_attack_count += 1
	plant.ult_burst_step = 0
	var step_time := minf(0.025, interval * 0.65 / 15.0)
	plant.burst = {"next_in": 0.0, "step_time": step_time}
	if OS.has_feature("mobile") or "--mobile" in OS.get_cmdline_user_args():
		plant.burst.angle = deg_to_rad(22.5 if plant.ult_diag_flip else 45.0)
		plant.ult_diag_flip = not plant.ult_diag_flip
	else:
		plant.burst.directions = _pick_siming_directions()
	plant.action_at = time
	_fire_siming_step(plant)
	if plant.ult_attack_count % 4 == 0:
		_fire_siming_homing(plant)
	sfx("sign_shot")


func _pick_siming_directions() -> Array:
	var weights := PackedFloat32Array(SIMING_DIRECTION_WEIGHTS)
	var directions: Array = []
	for i in 4:
		var index := rng.rand_weighted(weights)
		directions.append(SIMING_DIRECTIONS[index])
		weights[index] = 0.0
	return directions


func _fire_siming_step(plant: Plant) -> void:
	var damage := float(UltimateRules.base_damage(plant.ultimate_power))
	_siming_shot(plant, "pea", 0.0, damage, 2)
	if plant.burst.has("directions"):
		for degrees in plant.burst.directions:
			_siming_shot(plant, "drift", deg_to_rad(float(degrees)), damage, 2)
	else:
		# 已写入旧档的连发按当时选定的方向打完。
		var angle := float(plant.burst.angle)
		_siming_shot(plant, "drift", -angle, damage, 2)
		_siming_shot(plant, "drift", angle, damage, 2)
	plant.recoil = 1.0
	plant.ult_burst_step += 1
	if plant.ult_burst_step == 16:
		plant.burst.clear()
	else:
		plant.burst.next_in += plant.burst.step_time


func _siming_shot(plant: Plant, kind: String, angle: float, damage: float, pierce: int) -> Shot:
	var shot := Shot.new()
	shot.kind = kind
	shot.row = plant.row
	shot.pos = plant.pos + Vector2(22.0, -24.0)
	shot.speed = float(plant.def.shot.speed)
	shot.pierce_left = pierce
	_prepare_shot(shot, plant, damage)
	shot.dir = Vector2.from_angle(angle)
	shots.append(shot)
	return shot


func _fire_siming_homing(plant: Plant) -> void:
	var targets: Array[Zombie] = []
	var boss_slots: Dictionary = {}
	for z in zombies:
		if not _siming_can_target(plant, z, false):
			continue
		if z.boss_role == "body":
			var slot := int(z.boss_meta.get("encounter_slot", 0))
			if boss_slots.has(slot):
				continue
			boss_slots[slot] = true
		targets.append(z)
	if targets.is_empty():
		return
	var damage := float(UltimateRules.base_damage(plant.ultimate_power))
	for k in UltimateRules.homing_count(plant.ultimate_power):
		var shot := _siming_shot(plant, "homing", 0.0, damage, 0)
		shot.look = "siming-homing"
		shot.target = targets[k % targets.size()]
		shot.hits_left = 1
		shot.retarget = 2
		shot.delay = k * 0.012


func _update_siming_volley(plant: Plant) -> void:
	var damage := float(UltimateRules.heavy_damage(plant.ultimate_power))
	while plant.skill_shots_left > 0 and time + 0.00001 >= plant.skill_next_shot_at:
		var angles := [-75, -60, -45, -30, -15, 0, 15, 30, 45, 60, 75]
		for i in 5:
			var pick := rng.randi_range(i, angles.size() - 1)
			var angle := int(angles[pick])
			angles[pick] = angles[i]
			var shot := _siming_shot(plant, "drift", deg_to_rad(angle), damage, 2)
			shot.look = "siming-heavy"
			shot.big = true
		plant.skill_shots_left -= 1
		plant.skill_next_shot_at += 0.02
		plant.action_at = time
		plant.recoil = 1.0
		if plant.skill_shots_left % 5 == 0:
			magic_effect("siming-volley", plant.pos + Vector2(20.0, -24.0), 118.0, 0.22)
			sfx("shoot")


func _update_shooter(plant: Plant, dt: float) -> void:
	if plant.skill_shots_left>0:
		_update_sign_rain(plant);return
	if not plant.burst.is_empty():
		plant.burst["timer"] = float(plant.burst["timer"]) - dt
		if int(plant.burst["left"]) > 0 and float(plant.burst["timer"]) <= 0.0:
			fire_volley_shot(plant)
		if plant.burst.is_empty() or int(plant.burst.get("left", 0)) <= 0:
			plant.burst = {}
			plant.timer = minf(1.0,maxf(0,float(plant.def.shot.interval)/plant.attack_rate()-.05)) if plant.shooter_quick_pending else 0.0
			plant.shooter_quick_pending=false
		return
	plant.timer += dt
	var target = lane_target(plant)
	var interval = float(plant.def["shot"]["interval"]) / plant.attack_rate()
	if target != null:
		if plant.timer >= interval:
			plant.timer = 0.0
			start_volley(plant)
		else:
			plant.charge = minf(1.0, plant.timer / interval)
	else:
		plant.timer = minf(plant.timer, interval)


func _shooter_team_bonus() -> int:
	var total := 0
	for source in plants:
		if source.type == "shooter" and plant_on_stage(source) and source.tier(1) == 3:
			total += 1
	return mini(total, 5)


func start_volley(plant: Plant) -> void:
	if plant.tier(3)>0 and time>=plant.shooter_quick_at and rng.randf()<float(Upgrades.EFFECTS.shooter.quick_chance[plant.tier(3)]):
		plant.shooter_quick_pending=true;plant.shooter_quick_at=time+float(Upgrades.EFFECTS.shooter.quick_cooldown[plant.tier(3)])
		magic_effect("sign-quick",plant.pos+Vector2(0,-20),80,.45)
	var fx: Dictionary = Upgrades.EFFECTS["shooter"]
	var adjacent = plant.tier(2)
	var volley = int(fx["volley"][plant.tier(1)])
	var bonus = int(fx["volley_bonus"][plant.tier(1)])
	if bonus > volley and rng.randf() < float(fx["volley_bonus_chance"][plant.tier(1)]):
		volley = bonus
	volley += _shooter_team_bonus()
	var lanes: Array = []
	var lane_shots: Array = []
	if adjacent > 0:
		if plant.row > 0:
			lanes.append(plant.row - 1)
		if plant.row < rows - 1:
			lanes.append(plant.row + 1)
		if adjacent == 1 and lanes.size() > 1:
			plant.adj_flip += 1
			lanes = [lanes[plant.adj_flip % 2]]
		# 全力（2-3）：补射总数 = 主行数 −1，两侧分摊，每侧最低一发
		var total = lanes.size()
		if bool(fx["adjacent_split"][adjacent]):
			total = maxi(lanes.size(), volley - 1)
		for i in lanes.size():
			lane_shots.append(int(total / lanes.size()) + (1 if i < total % lanes.size() else 0))
	plant.burst = {
		"left": volley,
		"index": 0,
		"timer": 0.0,
		"lanes": lanes,
		"lane_shots": lane_shots,
		"side_schedule":true,
		"crit_chance": float(fx["crit_chance"][plant.tier(3)]),
	}
	fire_volley_shot(plant)
	if plant.burst.is_empty() or int(plant.burst.get("left", 0)) <= 0:
		plant.burst = {}
		plant.timer = minf(1.0,maxf(0,float(plant.def.shot.interval)/plant.attack_rate()-.05)) if plant.shooter_quick_pending else 0.0
		plant.shooter_quick_pending=false


func fire_volley_shot(plant: Plant) -> void:
	if plant.burst.is_empty():
		return
	var index = int(plant.burst["index"])
	var raw = float(plant.def["shot"]["damage"])
	sfx("shoot")
	var shot = Shot.new()
	shot.pos = plant.pos + Vector2(20.0, -12.0 + (-2.0 if index % 2 == 0 else 2.0))
	shot.row = plant.row
	shot.speed = float(plant.def["shot"]["speed"])
	_prepare_sign_dart(shot, plant, raw, index == 0)
	shots.append(shot)
	if not plant.burst["lanes"].is_empty():
		for i in plant.burst.lanes.size():
			var count=int(plant.burst.lane_shots[i])
			var copies=1
			if bool(plant.burst.get("side_schedule",false)):
				if index>=count:continue
			else:
				# A v0.5.3 save already emitted all side darts at index zero.
				if index>0:continue
				copies=count
			for k in copies:
				var extra=Shot.new()
				extra.pos=Vector2(plant.pos.x+20,row_y(int(plant.burst.lanes[i]))-12)
				extra.row=int(plant.burst.lanes[i]);extra.speed=float(plant.def.shot.speed)
				_prepare_sign_dart(extra,plant,raw)
				shots.append(extra)
	plant.action_at = time
	plant.recoil = 1.0
	plant.charge = 0.0
	plant.burst["index"] = index + 1
	plant.burst["left"] = int(plant.burst["left"]) - 1
	plant.burst["timer"] = 0.09


## 冷炉（香炉 3-3）：塌成香灰堆，仍占着这一格，只放白板半径、白板四成的灰雾。
## 不继承任何升级、盖印、控制；香灰自己不能再产出香灰。再铲一次才腾格。
func _collapse_to_ash(plant: Plant) -> void:
	plant.ash = true
	_record_plant_loss(plant)
	plant.shell=0
	plant.upgrades = {1: 0, 2: 0, 3: 0}
	plant.timer = 0.0
	plant.hp = 1.0e9
	plant.max_hp = 1.0e9
	plant.dead = false
	float_text(plant.pos + Vector2(0, -60), "塌成香灰", Color("#cfc7b4"), 17, 1.2)
	spark(plant.pos + Vector2(0, -10), Color("#cfc7b4"), 14)
	sfx("plant_down")


## 不破（3-3）：致命伤触发一层免死——该击结算后回到新上限的 30%，
## 上限永久 -200、最低 300；每层至少隔 2 秒；把被阻止的那部分按 50% 反弹（上限 150）。
func _umbrella_death_save(plant: Plant, amount: float, from: Zombie) -> bool:
	var fx: Dictionary = Upgrades.EFFECTS["umbrella"]
	var tier3 = plant.tier(3)
	if String(plant.type) != "umbrella" or tier3 < 3:
		return false
	var left = int(fx["death_saves"][tier3]) - int(plant.save_used)
	if left <= 0 or time < float(plant.save_until):
		return false
	plant.save_used = int(plant.save_used) + 1
	plant.save_until = time + float(fx["save_icd"][tier3])
	var prevented = maxf(0.0, amount - plant.hp)
	plant.max_hp = maxf(float(fx["hp_max_floor"][tier3]),
		float(plant.max_hp) - float(fx["hp_max_loss"][tier3]))
	plant.hp = float(plant.max_hp) * float(fx["restore_ratio"][tier3])
	float_text(plant.pos + Vector2(0, -80), "不破", Color("#ffe1a1"), 19, 1.2)
	ring(plant.pos + Vector2(0, -30), Color(0.98, 0.82, 0.5, 0.7), 46.0, 0.6)
	if from != null and prevented > 0.0:
		damage_zombie(from, minf(prevented * float(fx["reflect_ratio"][tier3]),
			float(fx["reflect_cap"][tier3])), false, false, plant.type, "", false, "", plant.uid)
	return true


func bell_slow(plant: Plant) -> float:
	return float(plant.def["pulse"]["slow"])


## 铜铃：一声主铃 + 若干声余音。主铃管减速与判定，余音只补减速。
func _update_bell(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS.bell
	var tier1 = plant.tier(1)
	var tier2 = plant.tier(2)
	var tier3 = plant.tier(3)
	_update_echoes(plant, dt)
	var interval = (float(fx.main_interval[tier1]) if tier1 > 0 else float(plant.def.pulse.interval)) / plant.attack_rate()
	plant.timer = minf(plant.timer + dt, interval)
	if plant.timer < interval: return
	var acted = false
	for receiver in plants:
		if _collector_open(receiver) and receiver.tier(3)>=3 and receiver.row==plant.row and (tier3>0 or receiver.pos.x>=plant.pos.x):
			_collect_area_packet(receiver,plant,0,{"slow":bell_slow(plant),"slow_duration":float(plant.def.pulse.slow_duration)})
			acted=true
	for guest in zombies:
		if not enemy_target(guest) or (_guest_airborne(guest) and not plant.sees_air) or guest.row != plant.row or (tier3 == 0 and guest.pos.x <= plant.pos.x - 8): continue
		var previous = float(plant.bell_hits.get(guest.uid, -1000.0))
		plant.bell_hits[guest.uid] = time
		var repeated = previous >= time - interval * 1.75
		apply_slow(guest, float(plant.def.pulse.slow_duration), float(fx.repeat_slow[tier1]) if repeated else bell_slow(plant), "bell")
		if tier2 > 0 and rng.randf() < float(fx.root_chance[tier2]):
			if not guest.is_large() or tier2 == 3:
				try_hard_cc(guest, float(fx.root_duration[tier2]) * (0.5 if guest.is_large() else 1.0))
		acted = true
	if tier3 >= 2:
		for target in plants:
			if target.dead or target.row != plant.row: continue
			var changed = target.sleep_until > time or (tier3 == 3 and target.hp < target.max_hp)
			target.sleep_until = minf(target.sleep_until, time)
			if tier3 == 3: heal_plant(target,55.0)
			if changed:
				magic_effect("buff-bell", target.pos + Vector2(0,-20), 82, 0.8)
				acted = true
	if not acted: return
	plant.timer = 0.0
	plant.action_at = time
	plant.pulse = 0.55
	sfx("bell")
	magic_effect("buff-bell", plant.pos + Vector2(0,-20), 105, 0.7)
	var offsets: Array = fx.echo_offsets[tier1]
	for i in offsets.size():
		plant.echoes.append({"t":float(offsets[i]),"duration":float(fx.echo_duration[tier1]),"radius":float(fx.adjacent_radius[tier1]),"final":i == offsets.size()-1})


func _update_echoes(plant: Plant, dt: float) -> void:
	if plant.echoes.is_empty():
		return
	var fx: Dictionary = Upgrades.EFFECTS["bell"]
	var keep: Array = []
	for echo in plant.echoes:
		echo["t"] = float(echo["t"]) - dt
		if float(echo["t"]) > 0.0:
			keep.append(echo)
			continue
		var radius = float(echo["radius"]) * Geo.CELL_W
		for z in zombies:
			if not enemy_target(z):
				continue
			if z.row == plant.row:
				if z.pos.x > plant.pos.x - 8.0:
					apply_slow(z, float(echo["duration"]), bell_slow(plant), "bell")
			elif radius > 0.0 and absi(z.row - plant.row) == 1 and absf(z.pos.x - plant.pos.x) <= radius:
				apply_slow(z, float(echo["duration"]), bell_slow(plant), "bell")
		if bool(echo.get("final", false)):
			_echo_drag(plant, fx)
		ring(plant.pos + Vector2(0, -6), Color(0.56, 0.82, 0.85, 0.3), 30.0, 0.4)
	plant.echoes = keep


## 三叠：末声把本行最靠前的一名非大型敌人往回拖 0.3 格（走位移账本，大型不位移）。
func _echo_drag(plant: Plant, fx: Dictionary) -> void:
	var tier1 = plant.tier(1)
	var cells = float(fx["knock_cells"][tier1])
	var wanted = int(fx["knock_targets"][tier1])
	if cells <= 0.0:
		return
	for z in zombies:
		if wanted <= 0:
			return
		if not enemy_target(z) or z.is_large() or z.row != plant.row:
			continue
		if z.pos.x <= plant.pos.x - 8.0:
			continue
		if move_zombie(z, cells) > 0.0:
			wanted -= 1


## 引客：主铃把前方最远的一名敌人"叫回头"，成群再顺手带上他身边的同伴。
func _bell_pull(plant: Plant, fx: Dictionary, tier3: int) -> void:
	if tier3 <= 0:
		return
	var reach = float(fx["range_cells"][tier3]) * Geo.CELL_W
	var target: Zombie = null
	for z in zombies:
		if not enemy_target(z) or z.is_large() or z.row != plant.row or z.reverse_icd > 0.0:
			continue
		if z.pos.x <= plant.pos.x - 8.0 or z.pos.x - plant.pos.x > reach:
			continue
		if target == null or z.pos.x > target.pos.x:
			target = z
	if target == null:
		return
	target.reverse_t = float(fx["reverse_duration"][tier3])
	target.reverse_icd = float(fx["reverse_icd"][tier3])
	float_text(target.pos + Vector2(0, -70), "回头", Color("#cfe0f0"), 15, 0.8)
	var cap = int(fx["companion_targets"][tier3])
	if cap <= 0:
		return
	var radius = float(fx["companion_radius"][tier3]) * Geo.CELL_W
	var slowed = 0
	for z in zombies:
		if slowed >= cap or z == target or not enemy_target(z) or z.row != target.row:
			continue
		if absf(z.pos.x - target.pos.x) <= radius:
			apply_slow(z, float(fx["companion_duration"][tier3]),
				float(fx["companion_slow"][tier3]),"bell")
			slowed += 1


## 魂断：大型敌人啃铜铃时，把这次有效啃食伤害的 25% 变成自己的流血（上限 35/秒）。
## 流血是独立状态：不与灼烧混算，也不会再触发一次反伤。
func bell_backlash(plant: Plant, z: Zombie, bite_dps: float) -> float:
	if plant == null or String(plant.type) != "bell" or not z.is_large():
		return 0.0
	var fx: Dictionary = Upgrades.EFFECTS["bell"]
	var tier2 = plant.tier(2)
	var ratio = float(fx["backlash_ratio"][tier2])
	if ratio <= 0.0:
		return 0.0
	return minf(bite_dps * ratio, float(fx["backlash_dps_cap"][tier2]))


func apply_bleed(z: Zombie, dps: float, duration: float, owner_uid: String = "") -> void:
	if not enemy_target(z) or dps <= 0.0:
		return
	if dps > z.bleed_dps or (is_equal_approx(dps, z.bleed_dps) and duration > z.bleed_t):
		z.bleed_owner_uid = owner_uid
	z.bleed_dps = maxf(z.bleed_dps, dps)
	z.bleed_t = maxf(z.bleed_t, duration)


## 满街铃（铜铃 3-3）：被恶客啃毁时发出最后一声，全图定身一次。
## 同名全图事件共享冷却；铲除走 silent 分支，不触发。
func bell_death_ring(plant: Plant) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["bell"]
	var tier3 = plant.tier(3)
	if tier3 < 3 or float(fx["death_root"][tier3]) <= 0.0:
		return
	if time < bell_death_until:
		return
	bell_death_until = time + float(fx["global_death_icd"][tier3])
	for z in zombies:
		if not enemy_target(z):
			continue
		if z.is_large():
			try_hard_cc(z, float(fx["death_root_large"][tier3]))
		else:
			try_hard_cc(z, float(fx["death_root"][tier3]))
	banner = {"text": "满街铃 · 最后一声", "t": 1.6, "max": 1.6}
	shake = maxf(shake, 9.0)


## ── 地效与标记（批复 §3 的两套通用结算件）────────────────────────────────
## 地效：烟径、汤摊、火线、余光共用一条记录。同一敌人对同一条地效按 icd 节流，
## 所以"站在浓汤上"是按秒结算，不会逐帧各扣一次。
var grounds: Array = []


## extras 里可以带：cap（一次最多结算几名）、eater（站着啃草的额外每秒伤）、
## trip（绊住普通几秒）、trip_slow（大型只减速多少）。
func add_ground(kind: String, pos: Vector2, radius: float, life: float, damage: float,
		icd: float, slow: float = 0.0, slow_duration: float = 0.0,
		src: String = "censer", extras: Dictionary = {}) -> void:
	grounds.append({
		"kind": kind, "pos": pos, "radius": radius, "life": life, "damage": damage,
		"icd": icd, "slow": slow, "slow_duration": slow_duration, "src": src,
		"owner_uid": String(extras.get("owner_uid", "")),
		"cap": int(extras.get("cap", 0)),
		"eater_damage": float(extras.get("eater", 0.0)),
		"large_slow": float(extras.get("large_slow", -1.0)),
		"trip": float(extras.get("trip", 0.0)),
		"trip_slow": float(extras.get("trip_slow", 0.0)),
		"trip_slow_duration": float(extras.get("trip_slow_duration", 0.0)),
		"buff": float(extras.get("buff", 0.0)),
		"true_sight": bool(extras.get("true_sight", false)),
		"haste_pen": float(extras.get("haste_pen", 0.0)),
		"haste_source": String(extras.get("haste_source", "")),
		"hit": {},
	})
	if _updating_shots and kind == "glow":
		_projectile_glow.append(grounds.back())


func update_grounds(_dt: float) -> void:
	var keep: Array = []
	for g in grounds:
		if boss!=null:boss.damage_token="ground:%d:%.6f" % [grounds.find(g),time]
		g["life"] = float(g["life"]) - _dt
		if float(g["life"]) <= 0.0:
			continue
		# 地效是一圈，不是一列：按平面距离算，免得火盆边上的一小团火烧穿整片夜市
		var pool: Array = []
		var scorch := String(g.get("kind", "")) == "mortar_scorch"
		for z in zombies:
			if not enemy_target(z):
				continue
			if scorch and _guest_airborne(z):
				continue
			var check_pos: Vector2 = z.pos if scorch else Vector2(z.pos.x, z.pos.y - 20.0)
			if check_pos.distance_to(g["pos"]) > float(g["radius"]):
				continue
			pool.append(z)
		# 每摊同时只结算有限几名，优先离门神近的那几个
		pool.sort_custom(func(a, b): return float(a.pos.x) < float(b.pos.x))
		var limit = int(g["cap"])
		if limit > 0 and pool.size() > limit:
			pool = pool.slice(0, limit)
		for z in pool:
			if time - float(g["hit"].get(String(z.uid), -100000.0)) < float(g["icd"]):
				continue
			g["hit"][String(z.uid)] = time
			var ground_sight := bool(g.get("true_sight", false))
			if float(g["damage"]) > 0.0:
				damage_zombie(z, float(g["damage"]), false, false, String(g["src"]), "", false, "",
					String(g.get("owner_uid", "")), ground_sight, false, true)
			if float(g["eater_damage"]) > 0.0 and z.eating:
				damage_zombie(z, float(g["eater_damage"]), false, false, String(g["src"]), "", false, "",
					String(g.get("owner_uid", "")), ground_sight, false, true)
			var slow = float(g["slow"])
			var large_slow = float(g.get("large_slow", -1.0))
			if z.is_large() and large_slow >= 0.0:
				slow = large_slow
			if slow > 0.0:
				if scorch:
					apply_guest_penalty(z, "speed", slow, float(g["slow_duration"]), String(g.get("src", "ultimate-mortar")))
				else:
					apply_slow(z, float(g["slow_duration"]), slow, String(g.get("src","ground")))
			var haste_pen := float(g.get("haste_pen", 0.0))
			if haste_pen > 0.0:
				apply_guest_penalty(z, "haste", haste_pen, float(g["slow_duration"]),
					String(g.get("haste_source", g.get("src", "ground"))))
			# 绊脚残片：普通直接被绊一下（走公共控制额度），大型只吃减速
			if float(g["trip"]) > 0.0:
				if z.is_large():
					apply_slow(z, float(g["trip_slow_duration"]), float(g["trip_slow"]), String(g.get("src","ground")))
				else:
					try_hard_cc(z, float(g["trip"]))
		keep.append(g)
	grounds = keep


## 标记：敌人身上按来源分层的计数（香印／狐记／死印／针穴）。
## 层数只决定触发条件，倍率不按层数相乘——易伤一律走 apply_vulnerable 的"取最强"。
## refresh=false 只继承剩余时长，不把它刷新成完整时长（传印用）。
func add_mark(z: Zombie, kind: String, stacks: int, duration: float,
		refresh: bool = true, value: float = 0.0) -> int:
	if not enemy_target(z):
		return 0
	var mark: Dictionary = {}
	var old = z.marks.get(kind)
	if old is Dictionary:
		mark = old
	mark["stacks"] = mini(int(mark.get("stacks", 0)) + stacks, 3)
	if refresh or float(mark.get("t", 0.0)) <= 0.0:
		mark["t"] = duration
	z.marks[kind] = mark
	if value > 0.0:
		apply_vulnerable(z, float(mark["t"]), value, {"incense":"censer","fox":"cat","needle":"needle"}.get(kind,kind))
	return int(mark["stacks"])


func mark_stacks(z: Zombie, kind: String) -> int:
	var old = z.marks.get(kind)
	return int(old["stacks"]) if old is Dictionary else 0


func clear_marks(z: Zombie, kind: String) -> void:
	z.marks.erase(kind)


func update_marks(z: Zombie, dt: float) -> void:
	if z.marks.is_empty():
		return
	for kind in z.marks.keys():
		var mark: Dictionary = z.marks[kind]
		mark["t"] = maxf(0.0, float(mark["t"]) - dt)
		if float(mark["t"]) <= 0.0:
			z.marks.erase(kind)


## 传印：带印的敌人倒下时把一层印传给身边最多 2 名同伴。
## 一条链最多 2 跳，同一名敌人在同一条链里只被感染一次（chain 就是到访名单）。
func spread_marks_on_death(z: Zombie, chain: Dictionary, hops: int) -> void:
	if mark_stacks(z, "incense") <= 0:
		return
	var best_tier = 0
	for source in plants:
		if not plant_on_stage(source) or String(source.type) != "censer" or bool(source.ash):
			continue
		var tier2 = source.tier(2)
		if tier2 >= 2 and tier2 > best_tier:
			best_tier = tier2
	if best_tier <= 0:
		return
	var fx: Dictionary = Upgrades.EFFECTS["censer"]
	if hops >= int(fx["spread_hops"][best_tier]):
		return
	var radius = float(fx["spread_radius"][best_tier]) * Geo.CELL_W
	var count = 0
	for other in zombies:
		if count >= int(fx["spread_targets"][best_tier]):
			break
		if other == z or not enemy_target(other) or other.pos.distance_to(z.pos) > radius:
			continue
		var key = other.get_instance_id()
		if chain.has(key):
			continue
		chain[key] = true
		count += 1
		add_mark(other, "incense", 1, float(fx["mark_duration"][best_tier]), false,
			float(fx["vuln"][best_tier]))
		spread_marks_on_death(other, chain, hops + 1)


func censer_effect(plant: Plant) -> Dictionary:
	var base: Dictionary = plant.def["censer"]
	var fx: Dictionary = Upgrades.EFFECTS["censer"]
	return {
		"damage": float(base["damage"]),
		"radius": float(base["radius"]) if plant.tier(1) == 0 else float(fx["radius"][plant.tier(1)]) * Geo.CELL_W,
		"interval": float(fx["interval"][plant.tier(3)]),
	}


func _update_censer(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["censer"]
	if plant.ash:
		plant.timer += dt
		if plant.timer >= float(fx["ash_interval"][3]) / plant.attack_rate():
			plant.timer = 0.0
			for z in _censer_targets(plant, float(fx["ash_radius"][3]) * Geo.CELL_W):
				_damage_from_plant_for_recap(plant, z, float(fx["ash_damage"][3]) * plant.damage_multiplier(), "ash_censer")
		return
	var effect := censer_effect(plant)
	if plant.censer_followup_at >= 0.0:
		if time >= plant.censer_followup_at:
			plant.censer_followup_at = -1.0
			plant.timer = 0.0
			_censer_attack(plant, effect, fx)
		return
	var interval = float(effect["interval"]) / plant.attack_rate()
	plant.timer += dt
	plant.charge = minf(1.0, plant.timer / interval)
	if plant.timer < interval:
		return
	plant.timer = 0.0
	plant.charge = 0.0
	var hits = _censer_attack(plant, effect, fx)
	if plant.tier(3) == 3 and hits >= 3 and time >= plant.censer_followup_ready:
		plant.censer_followup_at = time + 0.3
		plant.censer_followup_ready = plant.censer_followup_at + 4.0


func _censer_targets(plant: Plant, radius: float) -> Array:
	var targets: Array = []
	for z in zombies:
		if enemy_target(z) and plant.pos.distance_to(z.pos) <= radius:
			targets.append(z)
	return targets


func _censer_attack(plant: Plant, effect: Dictionary, fx: Dictionary) -> int:
	plant.action_at = time
	plant.pulse = 0.7
	sfx("censer")
	var tier = plant.tier(2)
	var hits := 0
	var hit_boss: Dictionary={}
	_collect_area_circle(plant,plant.pos,float(effect.radius),float(effect.damage)*plant.damage_multiplier(),{})
	for z in _censer_targets(plant, float(effect["radius"])):
		if not enemy_target(z):
			continue
		var marked = mark_stacks(z, "incense") > 0
		var dealt = damage_zombie(z, float(effect["damage"]) * plant.damage_multiplier(),
			false, false, plant.type, "incense_primary" if tier == 3 else "",false,"",plant.uid)
		if dealt > 0.0 and (z.boss_role != "body" or not hit_boss.has(int(z.boss_meta.get("encounter_slot",0)))):
			hits += 1
		if z.boss_role == "body":
			hit_boss[int(z.boss_meta.get("encounter_slot",0))] = true
		if tier <= 0:
			continue
		if enemy_target(z):
			add_mark(z, "incense", 1, float(fx["mark_duration"][tier]), true, float(fx["vuln"][tier]))
		elif tier == 3 and marked:
			_censer_blast(z.pos, plant, fx)
	ring(plant.pos + Vector2(0, -4), Color(0.84, 0.78, 0.64, 0.34),
		float(effect["radius"]), 0.6)
	return hits


func _censer_blast(at: Vector2, plant: Plant, fx: Dictionary) -> void:
	var radius = 0.8 * Geo.CELL_W
	for z in zombies:
		if not enemy_target(z) or z.pos.distance_to(at) > radius:
			continue
		damage_zombie(z, 100.0 * plant.damage_multiplier(), false, false, plant.type, "incense_blast",false,"",plant.uid)
		if enemy_target(z):
			add_mark(z, "incense", 1, float(fx["mark_duration"][3]), true, float(fx["vuln"][3]))
	ring(at, Color("#e8b579"), radius, 0.5)
	spark(at, Color("#ffe2a6"), 12)
	sfx("censer")


## 同类庇护取最高值；随伤害即时查询，拆除或封印后立即失效。
func plant_guard(target: Plant) -> float:
	var result := float(target.wish_guard) if target.wish_t > 0.0 and target.wish > 0.0 else 0.0
	for source: Plant in plants:
		if source.type == "judge" and _judge_covers(source, target):
			result = maxf(result, float(Upgrades.EFFECTS["judge"]["reduction"][source.tier(1)]))
		elif source.type == "year-banyan" and _tree_covers(source, target):
			result = maxf(result, 0.25)
	return 1.0-(1.0-result)*(.7 if v072.blessed(target) else 1.0)


func _judge_covers(source: Plant, target: Plant) -> bool:
	if not plant_on_stage(source) or target.dead or source.type!="judge" or source.sealed_until>time or source.sleep_until>time: return false
	if source.skill_effect_until>time: return true
	if source.tier(2)>0 and source.row==target.row:return true
	var wide:=source.tier(1)>=3 or source.tier(3)>=3
	if source.tier(2)>0 and not wide:return false
	return maxi(absi(source.col-target.col),absi(source.row-target.row))<=(2 if wide else 1)


## 反伤：石磨走粗粝（2 路），炭火盆走铜胎（3 路），纸伞走护纸（3 路，只在收妖期间）。
## 反伤：石磨走粗粝（2 路），炭火盆走铜胎（3 路）；纸伞的刺手另走一本账。
func plant_reflect(target: Plant) -> float:
	if target.type == "wall":
		return float(Upgrades.EFFECTS["wall"]["reflect"][target.tier(2)])
	if target.type == "torch":
		return float(Upgrades.EFFECTS["torch"]["reflect_total_dps"][target.tier(3)])
	return 0.0


## 火胎（炭火盆 3 路）改的是耐久上限，升阶当场把差值一次性补进当前耐久，不按比例满血。
func apply_hp_scale(plant: Plant) -> void:
	var want = float(plant.def.get("hp", 300))
	if plant.type=="year-banyan" and plant.tier(1)>=3:want+=plant.growth_steps*150
	if plant.type=="soul-casket" and plant.tier(3)>0:
		want=minf(2000.0 if plant.tier(3)>=3 else 1000.0,400.0+plant.collector_total*10.0)
	if plant.type == "wish-till" and plant.tier(3) >= 1:
		want *= 3.0
	if plant.type == "torch":
		want += 500.0 * maxi(plant.tier(1),maxi(plant.tier(2),plant.tier(3)))
	if absf(want - plant.max_hp) < 0.01:
		return
	plant.hp += want - plant.max_hp
	plant.max_hp = want
	plant.hp = clampf(plant.hp, 1.0, plant.max_hp)


func flytrap_target(plant: Plant) -> Zombie:
	var reach = float(plant.def["chomp"]["reach"])
	var best: Zombie = null
	for z in zombies:
		if not enemy_target(z) or z.row != plant.row:
			continue
		if z.pos.x < plant.pos.x - 14.0 or z.pos.x - plant.pos.x > reach:
			continue
		if best == null or z.pos.x < best.pos.x:
			best = z
	return best


## 纸伞：主槽收妖 + 副槽、吸引、伞骨、伞盾、反噬与免死。
## 三条路分别是"收放（怎么吃）""伞盾（吃完留下什么）""伞骨（吃的时候在挨打）"。
func _update_umbrella(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["umbrella"]
	plant.reflect_paid = 0.0
	if plant.tier(2) >= 3 and plant.umbrella_shield_unlocked \
			and plant.bite_t <= 0.0 and plant.wish < float(fx["wish_hp"][3]):
		plant.wish = minf(float(fx["wish_hp"][3]),
			plant.wish + float(fx["wish_regen"][3]) * dt)
		if plant.wish > 0.0:
			plant.wish_t = 1.0e9
	if plant.chew_t > 0.0:
		plant.chew_t = maxf(0.0, plant.chew_t - dt)
		plant.charge = 1.0 - plant.chew_t / plant.chew_max if plant.chew_max > 0.0 else 0.0
		if plant.chew_t <= 0.0:
			_umbrella_finish(plant, fx, false)
	var secondary: Dictionary = plant.secondary
	if not secondary.is_empty() and bool(secondary.get("busy", false)):
		secondary["t"] = float(secondary["t"]) - dt
		if float(secondary["t"]) <= 0.0:
			plant.secondary = {}
			_umbrella_finish(plant, fx, true)
	var tertiary: Dictionary = plant.tertiary
	if not tertiary.is_empty() and bool(tertiary.get("busy", false)):
		tertiary["t"] = float(tertiary["t"]) - dt
		if float(tertiary["t"]) <= 0.0:
			plant.tertiary = {}
			_umbrella_finish(plant, fx, true)
	plant.charge = maxf(plant.charge, 0.0 if secondary.is_empty()
		else 1.0 - float(secondary["t"]) / float(secondary["max"]))
	plant.charge = maxf(plant.charge, 0.0 if tertiary.is_empty()
		else 1.0 - float(tertiary["t"]) / float(tertiary["max"]))
	if plant.chew_t>0:
		_try_umbrella_secondary(plant,fx)
		return
	plant.timer += dt
	var target = flytrap_target(plant)
	if target == null:
		plant.timer = minf(plant.timer, 0.35)
		return
	var base = float(plant.def["chomp"]["large_interval"]) if target.is_large() or target.boss_role!="" else 0.35
	var interval = base / plant.attack_rate()
	plant.charge = minf(1.0, plant.timer / interval)
	if plant.timer >= interval:
		plant.timer = 0.0
		plant.charge = 0.0
		flytrap_bite(plant, target, fx)
		_try_umbrella_secondary(plant,fx)


func _try_umbrella_secondary(plant: Plant,fx: Dictionary) -> void:
	# Independent clocks: a busy secondary slot never blocks the main slot.
	if plant.tier(3)<1 or plant.chew_t<=0:return
	var slot = "secondary" if plant.secondary.is_empty() else "tertiary"
	if slot == "tertiary" and (plant.tier(3)<3 or not plant.tertiary.is_empty()):return
	var reach=float(plant.def["chomp"]["reach"])
	for z in zombies:
		if not enemy_target(z) or z.is_large() or z.boss_role!="" or z.row!=plant.row:continue
		if z.pos.x<plant.pos.x-14 or z.pos.x>plant.pos.x+reach:continue
		_repel_for_recap(z, plant.uid)
		if plant.tier(3) >= 2:
			_umbrella_breeze(plant)
		plant.set(slot, {"busy":true,"t":float(fx.secondary_duration[plant.tier(3)]),
			"max":float(fx.secondary_duration[plant.tier(3)])})
		_umbrella_shield(plant, fx)
		break


## 副收妖只吐骨不产钱、不剥甲（批复：副槽不领主槽收益）。
func _umbrella_finish(plant: Plant, fx: Dictionary, secondary: bool) -> void:
	plant.pulse = 0.5
	plant.charge = 0.0
	var value = float(fx["capture_income"][plant.tier(2)])
	if value > 0.0:
		record_wish_incense(plant, int(value))
		orbs.append({
			"x": plant.pos.x + rng.randf_range(-13, 13),
			"y": plant.pos.y - 24.0, "target_y": plant.pos.y - 24.0,
			"landed": true, "life": 9.0, "value": int(value),
			"phase": rng.randf() * TAU, "dead": false, "auto_t": 0.0,
		})
	if not secondary:
		plant.chew_prey = ""
		plant.chew_armor = 0.0
	_umbrella_bone(plant, fx)


## 一伞收（1-3）：收完吐一根直线伞骨，命中第一名非大型并定身 0.3 秒。
## 骨钉的完成事件在同伞共享 4 秒冷却，副槽完成也不额外多吐。
func _umbrella_bone(plant: Plant, fx: Dictionary) -> void:
	var tier1 = plant.tier(1)
	if tier1 < 3:
		return
	var shot = Shot.new()
	shot.pos = plant.pos + Vector2(20, -16)
	shot.row = plant.row
	shot.speed = 420.0
	_prepare_shot(shot, plant, float(fx["bone_damage"][tier1]))
	shots.append(shot)
	plant.action_at = time
	plant.recoil = 0.8
	sfx("gravel_shot")


## 吸（1-1）：空闲且正要开吃时，把前方 1 格内一名非大型往伞口拖 0.4 格。
## 走位移账本，且同伞 6 秒一次，不能每帧拖。撞骨（1-2）只在真的拖动时结算 40。
func _umbrella_pull(plant: Plant, fx: Dictionary) -> void:
	var tier1 = plant.tier(1)
	if tier1 <= 0 or time < float(plant.pull_until):
		return
	var reach = float(fx["pull_range"][tier1]) * Geo.CELL_W
	var target: Zombie = null
	for z in zombies:
		if not enemy_target(z) or z.is_large() or z.row != plant.row:
			continue
		var dx = z.pos.x - plant.pos.x
		if dx < 0.0 or dx > reach:
			continue
		if target == null or z.pos.x < target.pos.x:
			target = z
	if target == null:
		return
	plant.pull_until = time + float(fx["pull_icd"][tier1])
	if move_zombie(target, -float(fx["pull_cells"][tier1])) > 0.0 \
			and float(fx["pull_damage"][tier1]) > 0.0:
		damage_zombie(target, float(fx["pull_damage"][tier1]) * plant.damage_multiplier(), false, false, plant.type, "", false, "", plant.uid)


## 伞盾（2-1／2-2）：为本行一株友军挂 200 点临时盾；让伞改挂给最靠近恶客的那株。
## 同一时刻只保留一把，各来源取最高而不累加。
func _wish_shield(plant: Plant, fx: Dictionary, tier2: int) -> void:
	if tier2 <= 0:
		return
	_umbrella_shield(plant, fx)


func _umbrella_shield(plant: Plant, fx: Dictionary) -> void:
	var tier2 = plant.tier(2)
	if tier2 <= 0:
		return
	plant.wish = maxf(plant.wish, float(fx["wish_hp"][tier2]))
	plant.umbrella_shield_unlocked = true
	plant.wish_t = 1.0e9
	plant.wish_guard = 0.0
	ring(plant.pos + Vector2(0, -30), Color(0.95, 0.78, 0.45, 0.5), 34.0, 0.5)


func flytrap_bite(plant: Plant, target: Zombie, fx: Dictionary) -> void:
	if not enemy_target(target):
		return
	sfx("umbrella")
	plant.action_at = time
	plant.recoil = 1.0
	plant.pulse = 0.5
	if target.is_large() or target.boss_role!="":
		damage_zombie(target, float(plant.def["chomp"]["large_damage"])
			* plant.damage_multiplier(), false, false, plant.type, "", false, "", plant.uid)
		spark(plant.pos + Vector2(22, -22), Color("#7a8f55"), 5)
		return
	if plant.tier(3) >= 2:
		_umbrella_breeze(plant)
	plant.chew_prey = String(target.def.get("tier", "l"))
	plant.chew_armor = maxf(0.0, target.armor)
	_repel_for_recap(target, plant.uid)
	var speed = float(plant.def["chomp"]["chew_speed"])
	plant.chew_max = float(plant.def["chomp"]["chew"]) * (1.0 - speed)
	plant.chew_max *= 1.0 - float(fx["chew_reduction"][plant.tier(1)])
	plant.chew_t = plant.chew_max
	_umbrella_shield(plant, fx)
	float_text(plant.pos + Vector2(0, -74), "收了", Color("#cfe0a0"), 16, 1.0)


## 刺手（3-2）：只要有槽在忙，实际啃这把伞的敌人每人 30/秒，整伞合计封顶 60/秒。
func umbrella_thorns(plant: Plant, bite_dps: float) -> float:
	if String(plant.type) != "umbrella":
		return 0.0
	var fx: Dictionary = Upgrades.EFFECTS["umbrella"]
	var tier3 = plant.tier(3)
	if tier3 < 2 or (plant.chew_t <= 0.0 and plant.secondary.is_empty()
			and plant.tertiary.is_empty()):
		return 0.0
	return float(fx["chew_reflect_dps"][tier3])


func _update_mine(plant: Plant, dt: float) -> void:
	if not plant.armed:
		plant.arm_t += dt
		if plant.arm_t < float(plant.def["mine"]["arm"]):
			return
		plant.armed = true
		plant.pulse = 0.5
		sfx("mushroom_grow")
		spark(plant.pos + Vector2(0, 12), Color("#d8e8a5"), 10)
		for i in 9:
			var a = rng.randf() * TAU
			var sp = 30.0 + rng.randf() * 70.0
			add_particle({
				"x": plant.pos.x + rng.randf_range(-12, 12), "y": plant.pos.y + 20.0,
				"vx": cos(a) * sp, "vy": -30.0 - rng.randf() * 65.0,
				"life": 0.45 + rng.randf() * 0.35, "max": 0.8,
				"size": 2.2 + rng.randf() * 3.0,
				"color": Color("#c9d99a") if i % 3 == 0 else Color("#7d6a4a"),
				"kind": "shard",
			})
	for z in zombies:
		if not enemy_target(z) or z.row != plant.row:
			continue
		var dx: float = z.pos.x - plant.pos.x
		if (dx >= -16.0 and dx <= 44.0) or (z.eating and eat_target(z) == plant):
			mine_explode(plant, z)
			return


func mine_explode(plant: Plant, target: Zombie) -> void:
	request_hit_stop(0.09)
	plant_action_effect(plant)
	plant.dead = true
	_record_plant_loss(plant)
	cells[plant.row][plant.col] = null
	sfx("mine")
	damage_zombie(target, float(plant.def["mine"]["damage"]) * plant.damage_multiplier(),
		false, false, plant.type)
	for i in 22:
		var a = rng.randf() * TAU
		var sp = 70.0 + rng.randf() * 190.0
		add_particle({
			"x": plant.pos.x, "y": plant.pos.y,
			"vx": cos(a) * sp, "vy": sin(a) * sp - 45.0,
			"life": 0.4 + rng.randf() * 0.4, "max": 0.8,
			"size": 2.5 + rng.randf() * 4.0,
			"color": Color("#b58a52") if rng.randf() < 0.5 else Color("#e0c087"),
			"kind": "shard",
		})
	shake = maxf(shake, 9.0)


func _update_kelp(plant: Plant) -> void:
	var reach = float(plant.def["tangle"]["range"])
	var target: Zombie = null
	for z in zombies:
		if not enemy_target(z) or z.row != plant.row or z.boss_role != "":
			continue
		if (bool(z.def.get("ash_immune", false)) and z.revealed_tier == 0 and not _guest_exposed(z)) or not _zombie_over_water(z):
			continue
		if z.pos.x < plant.pos.x - 24.0 or z.pos.x > plant.pos.x + reach:
			continue
		if target == null or z.pos.x < target.pos.x:
			target = z
	if target == null:
		return
	plant_action_effect(plant)
	damage_by_type[plant.type] = float(damage_by_type.get(plant.type, 0.0)) + target.hp + target.armor
	_repel_for_recap(target, plant.uid, true)
	plant.dead = true
	_record_plant_loss(plant)
	cells[plant.row][plant.col] = null
	ring(target.pos + Vector2(0, 12), Color("#8cbdc0"), 38.0, 0.45)
	sfx("splash")
	for i in 16:
		var a = rng.randf() * TAU
		var sp = 30.0 + rng.randf() * 110.0
		add_particle({
			"x": plant.pos.x, "y": plant.pos.y + 8.0,
			"vx": cos(a) * sp, "vy": -40.0 - rng.randf() * 60.0,
			"life": 0.5 + rng.randf() * 0.4, "max": 0.9,
			"size": 2.0 + rng.randf() * 4.0,
			"color": Color("#5f8f7c") if i % 3 else Color("#c7e0bd"),
			"kind": "circle",
		})
	float_text(plant.pos + Vector2(0, -40), "沉底了", Color("#bfe0cf"), 16)


func nearest_zombies(pos: Vector2, limit: int, exclude: Array = []) -> Array:
	var pool: Array = []
	for z in zombies:
		if not enemy_target(z) or exclude.has(z):
			continue
		pool.append({"z": z, "d": pos.distance_squared_to(z.pos)})
	pool.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	var out: Array = []
	for entry in pool.slice(0, limit):
		out.append(entry["z"])
	return out


func nearest_any(plant: Plant) -> Zombie:
	var best: Zombie = null
	var best_d = INF
	for z in zombies:
		if not enemy_target(z):
			continue
		var d = z.pos.distance_squared_to(plant.pos)
		if d < best_d:
			best_d = d
			best = z
	return best


## 每种来源各取最高值，不同来源的伤害增幅相加。
func _shot_damage(shot: Shot) -> float:
	return shot.damage if shot.base_damage<=0 and shot.damage>0 else shot.base_damage * (1.0 + shot.lantern_buff + shot.torch_buff + shot.glow) * (1.0+shot.relay_bonus) * shot.relay_multiplier


func _prepare_shot(shot: Shot, plant: Plant, raw: float, self_bonus: float = 0.0) -> void:
	shot.src = plant.type
	shot.owner_uid = plant.uid
	shot.base_damage = raw * (1.0 - plant.damage_penalty)
	shot.lantern_buff = plant.buff_damage + self_bonus
	if plant.sees_rear and shot.kind=="pea":
		var target: Zombie=null
		for z in zombies:
			if enemy_target(z) and z.row==shot.row and (not _guest_airborne(z) or plant.sees_air):
				if target==null or absf(z.pos.x-plant.pos.x)<absf(target.pos.x-plant.pos.x):target=z
		if target!=null and target.pos.x<plant.pos.x:shot.dir=Vector2.LEFT
	shot.damage = _shot_damage(shot)


func _update_cat(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["cat"]
	var interval = maxf(0.2, float(plant.def["homing"]["interval"])
		- float(fx["interval_reduction"][plant.tier(1)])) / plant.attack_rate()
	plant.timer += dt
	var target = nearest_any(plant)
	if target == null:
		plant.timer = minf(plant.timer, interval)
		return
	plant.charge = minf(1.0, plant.timer / interval)
	if plant.timer < interval:
		return
	plant.timer = 0.0
	plant.charge = 0.0
	fire_cat(plant, target)


## 尾形缩短出手间隔，三级有受六秒内冷却限制的十焰连发。
## 回魂（2-3）每团命中后可再追最近的另一名，无须击杀第一名。
func fire_cat(plant: Plant, main: Zombie) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["cat"]
	var home: Dictionary = plant.def["homing"]
	var tier1 = plant.tier(1)
	var tier2 = plant.tier(2)
	var tier3 = plant.tier(3)
	var count = int(fx["count"][tier2])
	if count <= 0:
		count = int(home["count"])
	var tail_damage = float(fx["volley_damage"][tier2])
	if tail_damage <= 0.0:
		tail_damage = float(home["damage"])
	var ten_flames = tier1 >= 3 and time >= plant.ten_flames_ready_at \
		and rng.randf() < float(fx["ten_flames_chance"][tier1])
	if ten_flames:
		plant.ten_flames_ready_at = time + float(fx["ten_flames_cooldown"])
		count = 10
	var picks: Array = [main]
	for z in nearest_zombies(plant.pos, count * 3):
		if picks.size() >= count:
			break
		if not picks.has(z):
			picks.append(z)
	sfx("cat_shot")
	for i in count:
		var shot = Shot.new()
		shot.kind = "homing"
		shot.target = picks[mini(i, picks.size() - 1)]
		shot.pos = plant.pos + Vector2(12, -22)
		shot.row = shot.target.row
		shot.speed = float(home["speed"])
		shot.hits_left = int(fx["hits"][tier2])
		shot.retarget = 1 if tier2 >= 3 else 0
		if ten_flames:
			shot.delay = 0.09 * float(i)
		_prepare_shot(shot, plant, tail_damage)
		# 狐记（3-1）：只有主尾火留记号，一轮至多加一层，末团与擦伤不另加
		if tier3 >= 1 and i == 0:
			shot.mark = float(fx["mark_vuln"][tier3])
			shot.mark_duration = float(fx["mark_duration"][tier3])
		if tier3 >= 2:
			shot.ignite = float(fx["explosion_damage"][tier3]) * plant.damage_multiplier()
			shot.ignite_radius = float(fx["explosion_radius"][tier3]) * Geo.CELL_W
			shot.ignite_targets = int(fx["explosion_targets"][tier3])
			shot.ignite_icd = float(fx["explosion_icd"][tier3])
		if tier3 >= 3:
			shot.lock_root = float(fx["root"][tier3])
			shot.lock_large_root = float(fx["large_root"][tier3])
			shot.lock_vuln = float(fx["vuln"][tier3])
			shot.lock_vuln_duration = float(fx["reveal_duration"][tier3])
			shot.lock_icd = float(fx["proc_icd"][tier3])
		shots.append(shot)
	plant.action_at = time
	plant.recoil = 0.7
	if ten_flames:
		ring(plant.pos + Vector2(0, -28), Color("#ffbd69"), 36, 0.48)


## 绕（1-1／1-2）：尾火贴着一个圆绕半圈再收，绕过去的路上擦伤旁边的敌人。
func _orbit_cat(shot: Shot, center: Vector2, dt: float) -> void:
	var radius = shot.orbit
	var from = shot.pos - center
	var angle = from.angle() if from.length() > 1.0 else PI
	shot.pos = center + Vector2(cos(angle), sin(angle)) * radius
	var step = (shot.speed * dt * PROJECTILE_SPEED_SCALE) / maxf(radius, 1.0)
	shot.orbit_done += step
	var moved = angle + step
	shot.pos = center + Vector2(cos(moved), sin(moved)) * radius
	_cat_graze(shot)
	if shot.orbit_done >= PI:
		shot.orbit = 0.0


func _cat_graze(shot: Shot) -> void:
	if shot.graze <= 0.0 or shot.volley.is_empty():
		return
	var done: Array = shot.volley.get("grazed", [])
	var cap = int(shot.volley.get("graze_cap", 0))
	for z in zombies:
		if done.size() >= cap:
			return
		if not enemy_target(z) or z == shot.target or done.has(z):
			continue
		if Vector2(z.pos.x, z.pos.y - 24.0).distance_to(shot.pos) > 22.0:
			continue
		done.append(z)
		damage_zombie(z, shot.graze, false, false, String(shot.src), "fox_graze", false, shot.kind, shot.owner_uid)
		spark(shot.pos, Color("#ffd9a0"), 3)


## 回魂（2-3）：目标在半路倒下时，转追最近的另一名。
## 巡灯的回焰借的是同一套追踪，它用 retarget = -1 表示「一直追最近的」。
func _homing_retarget(shot: Shot) -> Zombie:
	if shot.retarget == 0:
		return null
	if shot.src in ["ultimate-shooter", "ultimate-ember"]:
		shot.retarget -= 1
		var allow_air := _owner_air(shot.owner_uid)
		var nearest: Zombie
		var distance := INF
		for z in zombies:
			if not enemy_target(z) or (_guest_airborne(z) and not allow_air) or _shot_has_hit(shot, z):
				continue
			var gap := shot.pos.distance_squared_to(z.pos)
			if gap < distance:
				nearest = z
				distance = gap
		return nearest
	if shot.retarget < 0:
		var pool = nearest_zombies(shot.pos, 1, shot.hit_ids)
		return pool[0] if not pool.is_empty() else null
	shot.retarget -= 1
	var pool = nearest_zombies(shot.pos, 1, shot.hit_ids)
	return pool[0] if not pool.is_empty() else null


## 狐记／点火／锁魂（3-1／3-2／3-3）：主尾火命中留一层记号；
## 叠到两层当场引爆一次，叠到三层消耗记号把人定住并把易伤顶到 20%。
func _cat_mark(z: Zombie, shot: Shot) -> void:
	if not enemy_target(z) or shot.mark <= 0.0:
		return
	var stacks = add_mark(z, "fox", 1, shot.mark_duration, true, shot.mark)
	if stacks == 2 and shot.ignite > 0.0 and time >= float(z.ignite_until):
		z.ignite_until = time + shot.ignite_icd
		_cat_ignite(z, shot)
	elif stacks >= 3 and shot.lock_root > 0.0 and time >= float(z.lock_until):
		z.lock_until = time + shot.lock_icd
		clear_marks(z, "fox")
		var stopped = try_hard_cc(z, shot.lock_large_root if z.is_large() else shot.lock_root)
		apply_vulnerable(z, shot.lock_vuln_duration, 0.40 if z.is_large() and stopped else shot.lock_vuln, "cat")


func _cat_ignite(z: Zombie, shot: Shot) -> void:
	var hit = 0
	for other in zombies:
		if hit >= shot.ignite_targets:
			return
		if not enemy_target(other):
			continue
		if Vector2(other.pos.x, other.pos.y - 24.0).distance_to(
				Vector2(z.pos.x, z.pos.y - 24.0)) > shot.ignite_radius:
			continue
		hit += 1
		# 爆炸只结算伤害，不再留记号，免得引爆自己把自己点下去
		damage_zombie(other, shot.ignite, false, false, String(shot.src), "fox_ignite", false, "", shot.owner_uid)
	var at = Vector2(z.pos.x, z.pos.y - 24.0)
	ring(at, Color(1.0, 0.72, 0.3, 0.62), shot.ignite_radius, 0.32)
	spark(at, Color("#ffb63c"), 10)
	float_text(at + Vector2(0, -20), "点火", Color("#ffd08a"), 15, 0.8)
	sfx("cat_shot")


func _update_lobber(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS.lobber
	var target = _lobber_target(plant)
	var interval = float(fx.interval[plant.tier(2)]) / plant.attack_rate()
	if target == null and plant.tier(3)>0: interval *= 0.5
	if time >= plant.lob_heat_until: plant.lob_heat_stacks = 0
	if plant.lob_followup_at >= 0.0:
		if time >= plant.lob_followup_at:
			plant.lob_followup_at = -1.0
			_throw_soup(plant, target, plant.lob_followup_aim)
			plant.timer = 0.0
		return
	plant.timer = minf(plant.timer + dt, interval)
	plant.charge = minf(1.0, plant.timer / interval)
	if plant.timer < interval: return
	if target == null:
		if plant.tier(3)==0: return
		var friend = _soup_friend(plant)
		if friend == null: return
		var shot = _make_lob(plant, null, friend.pos, float(plant.def.lob.flight))
		shot.owner_uid = plant.uid
		shot.src = "lobber"
		shot.payload = {"friend":friend.uid,"warm":float(fx.warm_bonus[plant.tier(3)]),"warm_life":float(fx.warm_duration[plant.tier(3)])}
		shots.append(shot)
		plant.timer = 0.0
		plant.action_at = time
		sfx("lob_shot")
		return
	plant.timer = 0.0
	_throw_soup(plant, target, target.pos)
	if plant.tier(2)==3 and rng.randf()<0.4:
		plant.lob_followup_at = time+0.4
		plant.lob_followup_aim = target.pos


func _soup_friend(plant: Plant) -> Plant:
	var chosen: Plant = null
	for target in plants:
		if not plant_on_stage(target) or target.row != plant.row or not plant_can_attack(target): continue
		if float(target.soup_gifts.get(plant.uid, {}).get("until",0.0)) > time: continue
		var pending = false
		for shot in shots:
			if not shot.dead and shot.owner_uid == plant.uid and shot.payload.get("friend","") == target.uid: pending = true
		if pending: continue
		if chosen == null or target.pos.x < chosen.pos.x: chosen = target
	return chosen


func _soup_warm(target: Plant, owner: String, strength: float, duration: float) -> void:
	target.soup_gifts[owner] = {"amount":strength,"until":time+duration}
	magic_effect("buff-lobber", target.pos + Vector2(0,-20), 90, 0.9)
	refresh_plant_buffs()


func _lobber_target(plant: Plant) -> Zombie:
	var nearest: Zombie = null
	for guest in zombies:
		if enemy_target(guest) and guest.row == plant.row and (plant.sees_rear or plant.tier(3)>0 or guest.pos.x > plant.pos.x + 6):
			if nearest == null or guest.pos.x < nearest.pos.x: nearest = guest
	return nearest


func _throw_soup(plant: Plant, target: Zombie, fallback: Vector2) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["lobber"]
	var tier1 = plant.tier(1)
	var tier3 = plant.tier(3)
	var shot = _make_lob(plant, target, fallback, float(plant.def["lob"]["flight"]))
	var heat = plant.lob_heat_stacks if time < plant.lob_heat_until else 0
	_prepare_shot(shot, plant, float(fx["damage"][tier1]), 0.1 * heat)
	shot.owner_uid = plant.uid
	shot.payload = {
		"heat": tier1 == 3,
		"pool": float(fx["pool_radius"][tier3]) * Geo.CELL_W,
		"pool_life": float(fx["pool_duration"][tier3]),
		"pool_dps": float(fx["pool_dps"][tier3]),
		"pool_slow": float(fx["pool_slow"][tier3]),
		"large_slow": 0.25 if tier3 == 3 else -1.0,
		"merged": float(fx["merged_radius"][tier3]) * Geo.CELL_W,
		"merged_dps": float(fx["merged_dps"][tier3]),
		"merged_slow": float(fx["pool_slow"][tier3]),
	}
	shots.append(shot)
	plant.action_at = time
	plant.recoil = 0.9
	sfx("lob_shot")


func _make_lob(plant: Plant, target: Zombie, fallback: Vector2, flight: float) -> Shot:
	var shot = Shot.new()
	shot.kind = "lob"
	shot.target = target
	shot.row = plant.row
	shot.pos = plant.pos + Vector2(10, -22)
	shot.start = shot.pos
	var aim = target.pos if enemy_target(target) else fallback
	shot.tx = aim.x
	shot.ty = aim.y - 14.0
	shot.flight = flight
	return shot


func _lob_heat_on_hit(shot: Shot) -> void:
	if not bool(shot.payload.get("heat", false)):
		return
	for plant in plants:
		if plant.dead or plant.uid != shot.owner_uid:
			continue
		if time >= plant.lob_heat_until:
			plant.lob_heat_stacks = 0
		if plant.lob_heat_stacks < 5:
			plant.lob_heat_stacks += 1
			plant.lob_heat_until = time + 5.0
		return


func _star_interval(fx: Dictionary, _def: Dictionary, tier2: int) -> float:
	return float(fx.interval[tier2])


func star_direction_count(origin: Vector2, dir: Vector2) -> int:
	var n = 0
	for z in zombies:
		if not enemy_target(z):
			continue
		var delta = Vector2(z.pos.x - origin.x, (z.pos.y - 26.0) - origin.y)
		if delta.dot(dir) <= 0.0:
			continue
		if absf(delta.x * dir.y - delta.y * dir.x) <= 34.0:
			n += 1
	return n


## 发灯间隔。借风（2-1）看场上有没有烟／火／汤，连转与灯轮各给一个上限，
## 三者取最快的一档——灯轮写得很明白：与借风取更快者，不再相乘。
func star_direction_has_target(origin: Vector2, dir: Vector2) -> bool:
	for z in zombies:
		if not enemy_target(z):
			continue
		var delta = Vector2(z.pos.x - origin.x, (z.pos.y - 26.0) - origin.y)
		var along = delta.dot(dir)
		if along <= 0.0:
			continue
		if absf(delta.x * dir.y - delta.y * dir.x) <= 34.0:
			return true
	return false


func _update_star(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS.star
	if plant.star_morale_stacks > 0 and time >= plant.star_morale_until: plant.star_morale_stacks = 0
	var urgent = plant.tier(2)>=1 and time < plant.star_guardian_until
	if plant.star_speed_stacks>0 and time>=plant.star_speed_until:plant.star_speed_stacks=0
	var interval = float(fx.interval[plant.tier(2)]) / plant.attack_rate((4.0 if urgent else 0.0)+.05*plant.star_speed_stacks)
	plant.timer = minf(plant.timer + dt, interval)
	if plant.timer < interval or nearest_zombies(plant.pos,1).is_empty(): return
	plant.timer = 0.0
	plant.action_at = time
	plant.recoil = 0.7
	var origin = plant.pos + Vector2(0,-22)
	var power = float(fx.damage[plant.tier(1)])
	var extra = 0.1*plant.star_morale_stacks + (2.0 if urgent else 0.0)
	var dirs = [Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(cos(PI/3),-sin(PI/3)),Vector2(cos(PI/3),sin(PI/3))]
	for direction in dirs:
		var shot = Shot.new()
		shot.kind = "star"
		shot.look = "star"
		shot.dir = direction
		shot.pos = origin + direction * 16
		shot.row = plant.row
		shot.speed = 560
		shot.seek = plant.tier(3) in [1,2]
		shot.seek_factor = 0.5 if plant.tier(3)==1 else 1.0
		shot.payload = {"return_once":not shot.seek}
		_prepare_shot(shot,plant,power,extra)
		shots.append(shot)
	if plant.tier(3)==3:
		var targets = nearest_zombies(plant.pos,5)
		for i in 5:
			var shot = Shot.new()
			shot.kind = "homing"
			shot.look = "star"
			shot.pos = origin
			shot.row = plant.row
			shot.target = targets[i % targets.size()]
			shot.speed = 340
			_prepare_shot(shot,plant,power,extra)
			shots.append(shot)
	sfx("star_shot")


func _update_needle(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["needle"]
	var def: Dictionary = plant.def["needle"]
	var interval = float(fx["interval"][plant.tier(2)]) / plant.attack_rate()
	plant.timer += dt
	if lane_target(plant) == null or plant.timer < interval:
		plant.timer = minf(plant.timer, interval)
		plant.charge = plant.timer / interval
		return
	plant.timer = 0.0
	plant.needle_shots += 1
	var shot = Shot.new()
	shot.pos = plant.pos + Vector2(22, -16)
	shot.row = plant.row
	shot.speed = float(def["speed"])
	_prepare_shot(shot, plant, float(fx["damage"][plant.tier(1)]))
	shot.pierce_armor = true
	shot.pierce_left = int(fx["pierce_targets"][plant.tier(1)]) - 1
	shot.pierce_all = plant.tier(1) >= 3
	shot.mark = float(fx["vuln"][plant.tier(3)])
	shot.armor_vulnerability = 0.60 if plant.tier(3) >= 3 else 0.0
	if plant.tier(2) >= 3 and plant.needle_shots % 4 == 0:
		shot.pin = 0.6
		shot.pin_large = 0.3
	shots.append(shot)
	plant.action_at = time
	plant.recoil = 0.6
	sfx("needle_shot")


func _needle_impact(shot: Shot, victim: Zombie) -> void:
	if shot.src != "needle" or not enemy_target(victim):
		return
	if shot.mark > 0.0:
		apply_vulnerable(victim, 2.5, shot.mark, "needle")
	if shot.armor_vulnerability > 0.0:
		victim.armor_vuln_until = time + 2.5
		victim.armor_vuln_amount=shot.armor_vulnerability
		Attr.put(victim.vulnerability_sources,"armor","needle",shot.armor_vulnerability,2.5,time)
	if shot.pin > 0.0 and shot.hit_ids.size() == 1:
		apply_stun(victim, shot.pin_large if victim.is_large() else shot.pin)


func _update_judge(_plant: Plant, _dt: float) -> void:
	pass


func _prepare_sign_dart(shot: Shot, plant: Plant, raw: float, first: bool = false) -> void:
	var chance := float(plant.burst.get("crit_chance", 0.0))
	var roll := rng.randf() if chance > 0.0 or first else 1.0
	shot.big = roll < chance
	_prepare_shot(shot, plant, raw * (2.0 if shot.big else 1.0))
	if not shot.big and roll < chance * 2.0:
		shot.slow = 0.2
		shot.slow_duration = 2.0
		shot.look = "frost-sign"


func _update_firework(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["firework"]
	var t1 = plant.tier(1)
	var t2 = plant.tier(2)
	var t3 = plant.tier(3)
	var target = lane_target(plant)
	var interval = float(fx["interval"][t1]) / plant.attack_rate()
	plant.timer = minf(plant.timer + dt, interval)
	if plant.firework_extra_at >= 0.0 and time >= plant.firework_extra_at:
		plant.firework_extra_at = -1.0
		_firework_launch(plant, target, float(fx["damage"][t2]) * 0.5, float(fx["radius"][t2]),
			false, plant.firework_extra_aim)
		plant.timer = 0.0
	if target != null and plant.timer >= interval:
		_firework_launch(plant, target, float(fx["damage"][t2]), float(fx["radius"][t2]))
		plant.timer = 0.0
		if t1 >= 3 and rng.randf() < 0.3:
			plant.firework_extra_at = time + 0.6
			plant.firework_extra_aim = target.pos
	if t3 <= 0:
		return
	var seek_interval = 1.6 / plant.attack_rate()
	plant.firework_seek_timer = minf(seek_interval, plant.firework_seek_timer + dt)
	if plant.firework_seek_timer >= seek_interval:
		var nearest = nearest_any(plant)
		if nearest != null:
			_firework_launch(plant, nearest, float(fx["damage"][t2]) if t3 == 3 else 40.0 * t3,
				float(fx["radius"][t2]) if t3 == 3 else 0.0, true)
			plant.firework_seek_timer = 0.0


func _firework_launch(plant: Plant, target: Zombie, raw: float, radius: float,
		homing: bool = false, fallback: Vector2 = Vector2.ZERO) -> void:
	var shot = Shot.new()
	shot.kind = "homing" if homing else "lob"
	shot.look = "firework"
	shot.pos = plant.pos + Vector2(22, -26)
	shot.start = shot.pos
	var aim = target.pos if target != null else fallback
	shot.row = target.row if target != null else plant.row
	shot.target = target
	shot.speed = 460.0
	shot.flight = clampf(absf(aim.x - plant.pos.x) / 570.0, 0.34, 0.9)
	shot.tx = aim.x
	shot.ty = aim.y - 14.0
	shot.firework_radius = radius * Geo.CELL_W
	shot.firework_splash = float(Upgrades.EFFECTS["firework"]["splash"][plant.tier(2)])
	_prepare_shot(shot, plant, raw)
	shots.append(shot)
	plant.action_at = time
	plant.recoil = 0.75
	sfx("lob_shot")


const SQUASH_WINDUP := 0.28
const SQUASH_LEAP := 0.26
const SQUASH_RANGE_CELLS := 1.2
const DRAGON_SWITCH_TIME := 0.40


func _update_squash(plant: Plant) -> void:
	if plant.squash_at < 0.0:
		var target: Zombie = null
		var nearest := Geo.CELL_W * SQUASH_RANGE_CELLS + 0.01
		for z in zombies:
			if not enemy_target(z) or z.row != plant.row or (bool(z.def.get("ash_immune", false)) and z.revealed_tier == 0 and not _guest_exposed(z)):
				continue
			var distance = absf(z.pos.x - plant.pos.x)
			if distance < nearest:
				target = z
				nearest = distance
		if target == null:
			return
		plant.squash_target = target
		plant.squash_aim = Vector2(target.pos.x, plant.pos.y)
		plant.squash_at = time
		plant.action_at = time
		return
	var age = time - plant.squash_at
	if age < SQUASH_WINDUP and enemy_target(plant.squash_target):
		var reach := Geo.CELL_W * SQUASH_RANGE_CELLS
		var x = clampf(plant.squash_target.pos.x, plant.pos.x - reach, plant.pos.x + reach)
		plant.squash_aim.x = x
	if age < SQUASH_WINDUP + SQUASH_LEAP:
		return
	var at = plant.squash_aim
	request_hit_stop(0.08)
	plant.dead = true
	_record_plant_loss(plant)
	cells[plant.row][plant.col] = null
	var radius := Geo.CELL_W * 0.5
	for z in zombies:
		if enemy_target(z) and z.pos.distance_to(at) <= radius:
			damage_zombie(z, 1800.0 * plant.damage_multiplier(), false, false, "squash", "", false, "", plant.uid)
	ring(at, Color("#d4bd73"), radius, 0.45)
	spark(at, Color("#b0a374"), 24)
	add_particle({"x": at.x, "y": at.y + Geo.cell_h(rows) * 0.3,
		"vx": 0.0, "vy": 0.0, "life": 0.24, "max": 0.24, "size": 88.0,
		"color": Color.WHITE, "kind": "plant_action", "actor": "squash"})
	shake = maxf(shake, 6.0)
	sfx("lion")


func _dragon_near_targets(plant: Plant, reach: float) -> Array:
	var targets: Array = []
	for z in zombies:
		var dx = z.pos.x - plant.pos.x
		if enemy_target(z) and z.row == plant.row and dx >= -4.0 and dx <= reach:
			targets.append(z)
	return targets


func _update_dragon(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["dragon"]
	var t3 = plant.tier(3)
	var reach = float(fx["near_range"][plant.tier(1)]) * Geo.CELL_W
	var targets = _dragon_near_targets(plant, reach)
	var distant = _lobber_target(plant)
	var mode = "near"
	if t3 > 0:
		if targets.is_empty() and (distant != null or plant.dragon_mode != "near"):
			mode = "far"
		elif t3 == 3 and not targets.is_empty():
			mode = "dual"
	if plant.dragon_volley_left > 0:
		mode = plant.dragon_mode
	if mode != plant.dragon_mode:
		plant.dragon_from = plant.dragon_mode
		plant.dragon_mode = mode
		plant.dragon_switch_at = time
		plant.dragon_switch_until = time + DRAGON_SWITCH_TIME
	if time < plant.dragon_switch_until:
		return

	var near_interval = 0.25 / plant.attack_rate()
	plant.dragon_near_timer = minf(plant.dragon_near_timer + dt, near_interval)
	if mode != "far" and not targets.is_empty() and plant.dragon_near_timer >= near_interval:
		plant.dragon_near_timer = 0.0
		var damage = float(fx["near_damage"][plant.tier(2)]) * plant.damage_multiplier()
		_collect_area_beam(plant,Vector2.RIGHT,reach,damage,{})
		for z in targets:
			damage_zombie(z, damage, true, false, plant.type, "dragon_breath", plant.tier(2) == 3,"",plant.uid)
		plant.dragon_near_at = time
		plant.action_at = time
		plant.pulse = 0.35
		if time - plant.dragon_far_at > 0.1:
			sfx("censer")
	if t3 <= 0 or mode == "near":
		return

	var rate = 1.4 if t3 >= 3 and targets.is_empty() else 1.0
	var interval = 2.0 / plant.attack_rate(rate - 1.0)
	if plant.dragon_volley_left > 0:
		if time >= plant.dragon_volley_at:
			_dragon_fire(plant, distant)
			plant.dragon_volley_left -= 1
			plant.dragon_volley_at += 0.15
			if plant.dragon_volley_left == 0:
				plant.dragon_far_timer = 0.0
		return
	plant.dragon_far_timer = minf(plant.dragon_far_timer + dt, interval)
	if distant == null or plant.dragon_far_timer < interval:
		return
	plant.dragon_aim = distant.pos
	_dragon_fire(plant, distant)
	plant.dragon_volley_left = 2
	plant.dragon_volley_at = time + 0.15


func _dragon_fire(plant: Plant, target: Zombie) -> void:
	var factor = 1
	if plant.tier(3) >= 2:
		var roll = rng.randf()
		factor = 3 if roll < 0.30 else (2 if roll < 0.60 else 1)
	var flight = float(Content.PLANTS["lobber"]["lob"]["flight"]) * 2.0
	var shot = _make_lob(plant, target, plant.dragon_aim, flight)
	shot.look = "dragon_%d" % factor
	_prepare_shot(shot, plant, 40.0 * factor)
	shots.append(shot)
	plant.dragon_far_at = time
	plant.action_at = time
	plant.recoil = 0.72
	sfx("lob_shot")


func _update_gust(plant: Plant, dt: float) -> void:
	plant.timer += dt
	if plant.timer < float(plant.def["gust"]["fuse"]):
		return
	plant_action_effect(plant)
	plant.dead = true
	_record_plant_loss(plant)
	cells[plant.row][plant.col] = null
	sfx("bell")
	for z in zombies:
		if not enemy_target(z) or z.boss_role != "":
			continue
		z.gust_left = 0.8
		z.gust_speed = Geo.CELL_W * (1.0 if z.is_large() else 2.0) / z.gust_left
	for row in rows:
		add_particle({"x": Geo.BOARD_X - 8.0, "y": row_y(row) - 12.0,
			"vx": Geo.BOARD_W / 0.8, "vy": 0.0, "life": 0.8, "max": 0.8,
			"size": 36.0, "color": Color("#9ecfc7"), "kind": "gust_trail"})


func _step_gust(z: Zombie, dt: float) -> void:
	var elapsed = minf(z.gust_left, dt)
	var start_x: float = z.pos.x
	var end_x = start_x + elapsed * z.gust_speed
	var start_col = maxi(0, int(floor((z.pos.x - Geo.BOARD_X) / Geo.CELL_W)))
	var end_col = mini(Geo.COLS - 1, int(floor((end_x - Geo.BOARD_X) / Geo.CELL_W)))
	for col in range(start_col + 1, end_col + 1):
		if String(tile_at(col, z.row)["kind"]) in ["blocked", "object", "obstacle"]:
			end_x = Geo.BOARD_X + col * Geo.CELL_W - 0.1
			elapsed = z.gust_left
			break
	z.pos.x = end_x
	z.gust_left -= elapsed
	if z.vault_t > 0.0:
		var displacement: float = end_x - start_x
		z.vault_from += displacement
		z.vault_to += displacement


## 醒狮：街面上最横的一块石头。三条路分别管"嘴里存什么"、"撞完站在哪"、
## "倒下之前还能为别人做什么"。伤害、间隔与白板击退都在 content 的 melee 里。
func _update_lion(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["lion"]
	var melee: Dictionary = plant.def["melee"]
	var tier1 = plant.tier(1)
	var tier2 = plant.tier(2)
	var tier3 = plant.tier(3)
	var haste := 0.0
	if plant.dance_t > 0.0:
		plant.dance_t = maxf(0.0, plant.dance_t - dt)
		haste += 1.0
	var interval = (1.8 if tier2>=3 else float(melee.interval)) / plant.attack_rate(haste)
	plant.timer += dt
	var reach = float(melee["reach"])
	if tier2 == 1:
		reach = 3.0 * Geo.CELL_W
	elif tier2 >= 2:
		reach = Geo.BOARD_W
	var target: Zombie = null
	var candidates: Array = []
	for z in zombies:
		if not enemy_target(z) or z.row != plant.row:
			continue
		if tier2 < 2 and (z.pos.x < plant.pos.x - 12.0 or z.pos.x - plant.pos.x > reach):
			continue
		candidates.append(z)
		if target == null or z.pos.x < target.pos.x:
			target = z
	if target == null:
		plant.timer = minf(plant.timer, interval)
		return
	plant.charge = minf(1.0, plant.timer / interval)
	if plant.timer < interval:
		return
	plant.timer = 0.0
	plant.charge = 0.0
	sfx("lion")
	if tier2 >= 1:
		plant.lion_wave_t = 0.34
		plant.lion_wave_end = maxf(plant.pos.x + 32.0,
			Geo.BOARD_X + Geo.BOARD_W if tier2 >= 3 else target.pos.x)
	var raw = float(melee["damage"]) if tier1 == 0 else float(fx["head_damage"][tier1])
	var damage = raw * plant.damage_multiplier(1.0 if plant.dance_t > 0.0 else 0.0)
	plant.action_at = time
	plant.recoil = 1.0
	_collect_area_beam(plant,Vector2.RIGHT,Geo.CELL_W*(9 if tier2>=2 else (3 if tier2==1 else 1.1)),damage,{})
	var hit = false
	for victim in (candidates if tier2 >= 3 else [target]):
		if not enemy_target(victim):
			continue
		var armored = victim.armor > 0.0
		hit = damage_zombie(victim, damage, false, false, plant.type,"",false,"",plant.uid) > 0.0 or hit
		if tier1 >= 3 and enemy_target(victim):
			_lion_throw(plant, victim, armored)
	var recovery = float(fx["heal_per_attack"][tier3])
	if hit and recovery > 0.0:
		heal_plant(plant,recovery)
		if tier3 == 3:
			for col in [plant.col - 1, plant.col + 1]:
				var ally = main_plant_at(col, plant.row)
				if ally != null and not ally.dead:
					heal_plant(ally,recovery)


func _lion_throw(plant: Plant, target: Zombie, armored: bool) -> void:
	if target.is_large() or target.boss_role != "" or time < plant.lion_throw_until:
		return
	if not armored and rng.randf() >= 0.30:
		return
	if move_zombie(target, 1.0, false) > 0.0:
		plant.lion_throw_until = time + 3.0
		_lion_cheer(plant, Upgrades.EFFECTS["lion"])
		ring(target.pos, Color("#f0cb81"), 34.0, 0.38)


## 狮步：一阶把目标往自己这边带一点；二阶换成踩伤与推回；三阶留下蹲桩。
func _lion_step(plant: Plant, target: Zombie, fx: Dictionary, tier2: int, large: bool) -> void:
	if tier2 <= 0:
		return
	if tier2 == 1:
		if time >= float(target.step_until):
			target.step_until = time + float(fx["pull_icd"][1])
			move_zombie(target, -float(fx["pull_cells"][1]))
		return
	if not large and move_zombie(target, float(fx["knock_cells"][tier2])) > 0.0:
		_lion_cheer(plant, fx)
	# 前探路径上至多 2 名敌人各吃一次踩伤，一轮每敌只算一次
	var cap = int(fx["step_target_cap"][tier2])
	var reach = float(plant.def["melee"]["reach"])
	var hit = 0
	for z in zombies:
		if hit >= cap or not enemy_target(z) or z.row != plant.row:
			continue
		if z.pos.x < plant.pos.x - 12.0 or z.pos.x - plant.pos.x > reach:
			continue
		if time < float(z.step_hit_until):
			continue
		z.step_hit_until = time + 1.0
		hit += 1
		damage_zombie(z, float(fx["step_damage"][tier2]) * plant.damage_multiplier(), false, false, plant.type,"lion_step",false,"",plant.uid)


## 踩街（2-3）：撞后蹲桩 0.8 秒，贴身的敌人每次蹲桩最多 2 名各受 60，共享 3 秒触发间隔。
func _lion_brace(plant: Plant, fx: Dictionary, dt: float) -> void:
	if plant.brace_t <= 0.0:
		return
	plant.brace_t = maxf(0.0, plant.brace_t - dt)
	if plant.brace_t > 0.0 or time < float(plant.brace_until):
		return
	var tier2 = plant.tier(2)
	plant.brace_until = time + float(fx["brace_icd"][tier2])
	var hit = 0
	for z in zombies:
		if hit >= int(fx["brace_targets"][tier2]) or not enemy_target(z) or z.row != plant.row:
			continue
		if absf(z.pos.x - plant.pos.x) > 52.0:
			continue
		hit += 1
		damage_zombie(z, float(fx["brace_damage"][tier2]) * plant.damage_multiplier(), false, false, plant.type,"lion_brace",false,"",plant.uid)
	ring(plant.pos + Vector2(0, -12), Color(0.9, 0.62, 0.3, 0.5), 44.0, 0.5)


## 喝彩（3-2）：把击退换来的气势传给同一行左右相邻的友军，最多三层，仍与其他攻速取最高。
func _lion_cheer(plant: Plant, fx: Dictionary) -> void:
	var tier:=plant.tier(3)
	if tier<2:return
	var allies=plants.filter(func(p):return not p.dead and not p.is_lily and p!=plant)
	allies.sort_custom(func(a,b):return a.paid_incense>b.paid_incense if a.paid_incense!=b.paid_incense else a.uid.naturalnocasecmp_to(b.uid)<0)
	allies=allies.slice(0,mini(allies.size(),5 if tier>=3 else 3))
	if tier>=3:allies.append(plant)
	for ally in allies:
		var value:=float(fx.haste_per_stack[tier])
		if ally.cheer_t<=0 or value>=ally.cheer_value:
			ally.cheer=mini(3,ally.cheer+1) if value==ally.cheer_value else 1
			ally.cheer_value=value;ally.cheer_t=3.0
			magic_effect("lion-cheer",ally.pos+Vector2(0,-24),100,.7)
	plant.pulse=.5


## 最后一舞（3-3）：被恶客击倒时进入 3 秒延迟退场，攻速翻倍、每撞回 100，
## 第 3 秒强制退场；一个生命周期只触发一次，铲除不触发，治疗不能续期。
func _start_last_dance(plant: Plant) -> bool:
	var fx: Dictionary = Upgrades.EFFECTS["lion"]
	if plant.tier(3) < 3 or bool(plant.danced):
		return false
	plant.danced = true
	plant.dance_t = float(fx["last_dance_seconds"][3])
	plant.timer = 0.0
	float_text(plant.pos + Vector2(0, -86), "最后一舞", Color("#ffe1a1"), 20, 1.4)
	ring(plant.pos + Vector2(0, -20), Color(0.98, 0.76, 0.4, 0.7), 56.0, 0.8)
	return true


func _finish_dance(plant: Plant) -> void:
	plant.dance_t = 0.0
	plant.haste = 0.0
	kill_plant(plant, true)


func _update_wall(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["wall"]
	var heal_tier = plant.tier(1)
	if heal_tier > 0 and plant.hp < plant.max_hp and (
			bool(fx["heal_while_eaten"][heal_tier]) or plant.bite_t <= 0.0):
		heal_plant(plant,float(fx["heal"][heal_tier])*dt,true)
		if rng.randf() < dt * 1.8:
			add_particle({
				"x": plant.pos.x + rng.randf_range(-12, 12),
				"y": plant.pos.y - 4.0 - rng.randf() * 18.0,
				"vx": rng.randf_range(-5, 5), "vy": -18.0 - rng.randf() * 20.0,
				"life": 0.5, "max": 0.5, "size": 1.6 + rng.randf() * 1.6,
				"color": Color("#9fc7a4"), "kind": "circle",
			})
	var tier = plant.tier(3)
	if tier <= 0:
		return
	plant.timer += dt
	var interval = float(fx["gravel_interval"]) / plant.attack_rate()
	var target = lane_target(plant)
	if target == null:
		plant.timer = minf(plant.timer, interval)
		return
	plant.charge = minf(1.0, plant.timer / interval)
	if plant.timer < interval:
		return
	plant.timer -= interval
	plant.charge = 0.0
	var shot = Shot.new()
	shot.pos = plant.pos + Vector2(24, -10)
	shot.row = plant.row
	shot.speed = 430.0
	_prepare_shot(shot, plant, float(fx["gravel_damage"][tier]))
	shot.vuln = float(fx["vuln"][tier])
	shot.vuln_duration = float(fx["vuln_duration"])
	shot.knock = float(fx["knock_cells"][tier])
	shots.append(shot)
	plant.action_at = time
	plant.recoil = 0.8
	sfx("gravel_shot")


## 碾磨（石磨 2-3）：被啃毁时炸一圈石屑，代价是磨盘自己散掉。
func wall_blast(plant: Plant) -> void:
	request_hit_stop(0.09)
	var fx: Dictionary = Upgrades.EFFECTS["wall"]
	var damage = float(fx["bomb_damage"][plant.tier(2)])
	if damage <= 0.0:
		return
	var radius = float(fx["bomb_radius"][plant.tier(2)])
	sfx("explode")
	for z in zombies:
		if enemy_target(z) and z.pos.distance_to(plant.pos) <= radius:
			_damage_from_plant_for_recap(plant, z, damage * plant.damage_multiplier(), "ash_wall")
	for i in 24:
		var a = rng.randf() * TAU
		var sp = 60.0 + rng.randf() * 200.0
		add_particle({
			"x": plant.pos.x, "y": plant.pos.y,
			"vx": cos(a) * sp, "vy": sin(a) * sp - 50.0,
			"life": 0.4 + rng.randf() * 0.4, "max": 0.8,
			"size": 2.6 + rng.randf() * 4.0,
			"color": Color("#a8a294") if rng.randf() < 0.6 else Color("#e0d6bd"),
			"kind": "shard",
		})
	shake = maxf(shake, 10.0)


func plant_action_effect(plant: Plant) -> void:
	add_particle({
		"x": plant.pos.x, "y": plant.pos.y + Geo.cell_h(rows) * 0.3,
		"vx": 0.0, "vy": 0.0, "life": 0.40, "max": 0.40,
		"size": float(plant.def.get("sprite_h", 92)), "color": Color.WHITE,
		"kind": "plant_action", "actor": plant.type,
	})


func explode(plant: Plant) -> void:
	request_hit_stop(0.09)
	plant_action_effect(plant)
	plant.dead = true
	_record_plant_loss(plant)
	cells[plant.row][plant.col] = null
	sfx("explode")
	var radius = float(plant.def["bomb"]["radius"])
	var damage = float(plant.def["bomb"]["damage"]) * plant.damage_multiplier()
	for layer in 3:
		add_particle({
			"x": plant.pos.x, "y": plant.pos.y - 18.0,
			"vx": 0.0, "vy": 0.0,
			"life": 0.45 + layer * 0.11, "max": 0.45 + layer * 0.11,
			"size": radius * (0.56 + layer * 0.22),
			"color": Color("#fff0bd") if layer == 0 else Color("#ff9c46")
				if layer == 1 else Color("#a3442c"),
			"kind": "bomb_blast", "delay": layer * 0.055,
		})
	for z in zombies:
		if not enemy_target(z):
			continue
		if z.pos.distance_to(plant.pos) <= radius:
			_damage_from_plant_for_recap(plant, z, damage)
	for i in 30:
		var a = rng.randf() * TAU
		var sp = 80.0 + rng.randf() * 260.0
		add_particle({
			"x": plant.pos.x, "y": plant.pos.y,
			"vx": cos(a) * sp, "vy": sin(a) * sp - 60.0,
			"life": 0.45 + rng.randf() * 0.45, "max": 0.9,
			"size": 3.0 + rng.randf() * 5.0,
			"color": Color("#ff8b3d") if rng.randf() < 0.5 else Color("#ffd36b"),
			"kind": "circle",
		})
	for i in 16:
		var a = TAU * float(i) / 16.0 + rng.randf_range(-0.1, 0.1)
		var speed = rng.randf_range(65.0, 145.0)
		add_particle({
			"x": plant.pos.x, "y": plant.pos.y - 18.0,
			"vx": cos(a) * speed, "vy": sin(a) * speed - 32.0,
			"life": 0.55, "max": 0.55,
			"size": rng.randf_range(5.0, 10.0),
			"color": Color("#b2a19a"), "kind": "bomb_smoke",
		})
	shake = maxf(shake, 14.0)


# ── 恶客行为 ────────────────────────────────────────────────────────────────
func eat_target(z: Zombie) -> Plant:
	return _eat_target_from(z, plants)


func _eat_target_from(z: Zombie, candidates: Array) -> Plant:
	if not enemy_target(z):
		return null
	var reach = float(z.def.get("reach", 38.0))
	var best: Plant = null
	var first_x: float=z.pos.x-reach
	var last_x: float=z.pos.x+2.0
	for plant: Plant in candidates:
		if plant.row != z.row or plant.pos.x < first_x or plant.pos.x > last_x: continue
		if not chapter.deck_exposed(plant) or (plant.type=="squash" and plant.squash_at>=0): continue
		if z.scene_route_active and ShopTerrain.has_cell(self, "balconies", plant.col, plant.row): continue
		if plant.is_lily and main_plant_at(plant.col, plant.row) != null: continue
		if best == null or plant.pos.x > best.pos.x: best=plant
	return best


func _tick_guest_special(z: Zombie) -> void:
	if not z.def.has("special_period") or time < z.guest_special_at or time < z.silence_until:
		return
	z.guest_special_at = time + float(z.def["special_period"])
	z.guest_action_at = time
	if z.type=="shield-envoy":
		_grant_shields(z)
	elif z.type == "matchmaker":
		pending_spawns.append({"type": "sedan", "row": z.row, "x": z.pos.x + 24.0,
			"wave_no": z.wave_no, "sedan_bride": true, "guest_summoned": true})
		ring(z.pos, Color("#b65a65"), 34.0, 0.42)
		sfx("bell")
	elif z.type == "tamer":
		for i in 2:
			var row = choose_spawn_row("phaseguard")
			pending_spawns.append({"type": "phaseguard", "row": row, "x": z.pos.x + 26.0 + i * 28.0,
				"wave_no": z.wave_no, "guest_summoned": true})
		ring(z.pos, Color("#d7a36a"), 38.0, 0.48)
		sfx("bell")
	elif z.type == "dreambell":
		var available: Array = []
		for plant in plants:
			if not plant.dead and not plant.is_lily and not plant.ash and plant.row == z.row \
					and not (plant.type == "ultimate-ember" and plant.ember_ready_at >= 0.0):
				available.append(plant)
		if not available.is_empty():
			var target = available[rng.randi_range(0, available.size() - 1)]
			target.sleep_until = maxf(target.sleep_until, time + 3.0)
			ring(target.pos, Color("#b6a2d7"), 34.0, 0.6)
			sfx("bell")


func _revive_guest(z: Zombie) -> void:
	z.attribute_penalties.clear();z.vulnerability_sources.clear()
	z.revive_at = -1.0
	z.revived = true
	z.dying = false
	z.death_t = 0.0
	z.hp = z.max_hp
	z.speed *= 1.5
	z.slow_t = 0.0
	z.stun_t = 0.0
	z.vuln_t = 0.0
	z.burn_t = 0.0
	z.bleed_t = 0.0
	z.reverse_t = 0.0
	z.marks.clear()
	ring(z.pos, Color("#eac179"), 36.0, 0.55)
	sfx("bell")


func _update_reed_guest(z: Zombie, dt: float) -> bool:
	if not z.reed_stationary:
		var speed = z.speed * z.endless_speed_mul * guest_attribute_factor(z,"speed")
		if z.reverse_t > 0.0 or z.pos.x - speed * dt > z.reed_stop_x:
			return false
		z.pos.x = minf(z.pos.x, z.reed_stop_x)
		z.reed_stationary = true
		z.reed_fire_at = time + float(z.def.reed_shot.interval)
	z.eating = false
	if time >= z.reed_fire_at and time >= z.silence_until:
		z.reed_fire_at = time + float(z.def.reed_shot.interval)
		z.guest_action_at = time
		var shot := Shot.new()
		shot.kind = "enemy"
		shot.look = "reed"
		shot.pos = z.pos + Vector2(-18, -30)
		shot.row = z.row
		shot.speed = 550.0
		shot.damage = float(z.def.reed_shot.damage)
		shot.owner_uid = z.uid
		shots.append(shot)
		sfx("shoot")
	return true


func _update_enemy_shot(shot: Shot, dt: float) -> void:
	var start_x: float = shot.pos.x
	shot.pos.x -= shot.speed * PROJECTILE_SPEED_SCALE * dt
	var target: Plant = null
	for plant in plants:
		if plant.dead or plant.row != shot.row:
			continue
		if plant.is_lily and main_plant_at(plant.col, plant.row) != null:
			continue
		if plant.pos.x + 22.0 >= shot.pos.x and plant.pos.x - 22.0 <= start_x:
			if target == null or plant.pos.x > target.pos.x:
				target = plant
	if target != null:
		damage_plant(target, shot.damage)
		shot.dead = true
		spark(shot.pos, Color("#d0c18a"), 5)
	elif shot.pos.x < Geo.MOWER_X:
		shot.dead = true


func _zombie_over_water(z: Zombie) -> bool:
	var column := floori((z.pos.x - Geo.BOARD_X) / Geo.CELL_W)
	if level.get("map", "") == "island" and shore.enabled(): return shore.over_water(z, column)
	if column < 0: return false
	return String(tile_at(mini(column,Geo.COLS-1), z.row).get("water", "")) != ""


func _update_water_pose(z: Zombie, dt: float) -> void:
	z.water_entry_t = maxf(0.0, z.water_entry_t - dt)
	z.water_exit_t = maxf(0.0, z.water_exit_t - dt)
	z.raft_sink_t = maxf(0.0, z.raft_sink_t - dt)
	if level.get("water_rows", []).is_empty() and not (level.get("map", "") == "island" and shore.enabled()):
		return
	var in_water := _zombie_over_water(z)
	if not in_water and z.type == "reedboat" and z.armor > 0.0 and (z.water_entered or (level.get("map", "") == "island" and shore.enabled())):
		# A landing does not deal damage or count as a broken-armour hit.
		z.armor = 0.0
		z.raft_sink_t = 0.0
	if z.water_entered == in_water:
		return
	z.water_entered = in_water
	z.water_entry_t = 0.68 if in_water else 0.0
	z.water_exit_t = 0.0 if in_water else 0.44
	ring(z.pos + Vector2(0, 22), Color(0.45, 0.75, 0.78, 0.7), 24, 0.52)
	sfx("splash")


func update_zombies(dt: float) -> void:
	var lantern_speed := _lantern_enemy_speed_factor() if _desktop_rules else 1.0
	var fox_duel: bool = fox.prepare_duels()
	var map := String(level.get("map", ""))
	var theatre := map == "theatre"
	var shore_enabled: bool = shore.enabled()
	var ground_current := shore_enabled and (map == "water" or map == "market")
	var cavern_gate := shore_enabled and map == "cavern"
	var fireline := ShopTerrain.active(self, "street_fireline")
	var water_map: bool = not level.get("water_rows", []).is_empty() or (map == "island" and shore_enabled)
	var judge_sources: Array = []
	var bite_lanes: Array[Array] = []
	for lane in rows:
		bite_lanes.append([])
	for source: Plant in plants:
		if source.type == "judge" and source.tier(2) > 0: judge_sources.append(source)
		if not source.dead and source.row >= 0 and source.row < rows:
			bite_lanes[source.row].append(source)
	for z: Zombie in zombies:
		if z.dead:
			continue
		if z.boss_role!="":
			continue
		if z.revive_at >= 0.0:
			if time >= z.revive_at and time>=z.silence_until:
				_revive_guest(z)
			continue
		if z.dying:
			z.raft_sink_t = maxf(0.0, z.raft_sink_t - dt)
			z.death_t += dt
			if z.death_t >= z.death_dur:
				z.dead = true
				z.dying = false
			continue
		if fireline:
			ShopTerrain.mark_fireline(self, z)
		if z.charmed_until > time:
			fox.step_charmed(z, dt, judge_sources)
			continue
		if not z.charmed_owner_uid.is_empty():
			z.charmed_owner_uid = ""
			z.eating = false
			z.eat_bite = 0.0
		if time >= z.guest_special_at and z.carrier_uid.is_empty(): _tick_guest_special(z)
		z.hurt = maxf(0.0, z.hurt - dt)
		if z.pull_row >= 0:
			_step_lane_pull(z)
		if (water_map or z.water_entry_t != 0.0 or z.water_exit_t != 0.0 or z.raft_sink_t != 0.0) and not _guest_airborne(z):
			_update_water_pose(z, dt)
		if z.terrain_hop_from != z.terrain_hop_to:
			z.object_hop = maxf(0.0, z.object_hop - dt)
			z.pos.x = lerpf(z.terrain_hop_from, z.terrain_hop_to, 1.0 - z.object_hop / 0.34)
			if z.object_hop <= 0.0:
				z.terrain_hop_from = z.terrain_hop_to
			continue
		_refresh_guest_attributes(z, judge_sources)
		if z.slow_t > 0.0 and z.attribute_penalties.is_empty():
			z.slow_t = maxf(0.0, z.slow_t - dt)
			if z.slow_t <= 0.0:
				z.slow_amount = 0.0
		if z.vuln_t > 0.0 and z.vulnerability_sources.is_empty():
			z.vuln_t = maxf(0.0, z.vuln_t - dt)
			if z.vuln_t <= 0.0:
				z.vuln = 0.0
		if z.burn_t > 0.0:
			z.burn_t = maxf(0.0, z.burn_t - dt)
			damage_zombie(z, z.burn_dps * dt, true, false, String(z.burn_src), "burn_tick", false, "",
				z.burn_owner_uid, false, false, true)
			if not z.alive():
				continue
			if z.burn_t <= 0.0:
				z.burn_dps = 0.0
		if z.suppress_t > 0.0:
			z.suppress_t = maxf(0.0, z.suppress_t - dt)
		# 封益（钟馗像 2-3）：按住的这几秒里增益不走表也不新增，护具与负面状态照旧
		if z.rage_t > 0.0 and z.suppress_t <= 0.0:
			z.rage_t = maxf(0.0, z.rage_t - dt)
		# 贴馅（汤圆仔 1-3）：挂上去的那颗两秒后炸，按本体最大生命结算
		if z.bomb_t > 0.0:
			z.bomb_t = maxf(0.0, z.bomb_t - dt)
			if z.bomb_t <= 0.0 and z.alive():
				var boom = z.bomb_damage
				z.bomb_damage = 0.0
				if boom > 0.0:
					damage_zombie(z, boom, false, true, "lobber", "soup_burst", false, "", z.bomb_owner_uid)
					ring(Vector2(z.pos.x, z.pos.y - 24.0), Color(1.0, 0.7, 0.35, 0.62),
						44.0, 0.45)
					sfx("lob_shot")
		z.aura_pulse = maxf(0.0, z.aura_pulse - dt)
		z.support_pulse = maxf(0.0, z.support_pulse - dt)
		z.armor_pulse = maxf(0.0, z.armor_pulse - dt)
		z.wail_t = maxf(0.0, z.wail_t - dt)
		if z.gust_left > 0.0:
			z.scene_haste_until = 0.0
			z.eating = false
			_step_gust(z, dt)
			continue
		if z.stun_t > 0.0:
			z.scene_haste_until = 0.0
			z.stun_t = maxf(0.0, z.stun_t - dt)
			z.eating = false
			if rng.randf() < dt * 2.5:
				add_particle({
					"x": z.pos.x + rng.randf_range(-10, 10),
					"y": z.pos.y - 48.0 + rng.randf_range(-5, 5),
					"vx": 8.0, "vy": -18.0, "life": 0.4, "max": 0.4,
					"size": 1.8, "color": Color("#ffe09a"), "kind": "circle",
				})
			continue
		# 再控免疫从"控完"那一刻才开始走，不能在被控期间就偷偷耗掉
		z.cc_immune = maxf(0.0, z.cc_immune - dt)
		z.reverse_icd = maxf(0.0, z.reverse_icd - dt)
		update_marks(z, dt)
		if z.bleed_t > 0.0:
			z.bleed_t = maxf(0.0, z.bleed_t - dt)
			damage_zombie(z, z.bleed_dps * dt, true, false, "bell", "", false, "", z.bleed_owner_uid, false, false, true)
			if z.bleed_t <= 0.0:
				z.bleed_dps = 0.0
		if not z.carrier_uid.is_empty():
			var carrier := guest_uid(z.carrier_uid)
			if carrier != null and carrier.alive() and _guest_airborne(carrier):
				z.pos = carrier.pos + Vector2(-18, 0); z.row = carrier.row; z.eating = false
				continue
			z.carrier_uid = ""
		if fox_duel and fox.retaliate(z, dt):
			continue
		if z.type == "incense-thief" and _step_incense_thief(z): continue
		if z.type in ["sky-wick", "sky-ferry"] and _step_sky_wick(z,dt):continue
		if z.type=="oar-barge" and _step_barge(z,dt):continue
		if z.def.has("aura") and time>=z.silence_until:
			z.aura_t -= dt
			if z.aura_t <= 0.0:
				mourner_wail(z)
		if z.def.has("support") and time>=z.silence_until:
			z.support_t -= dt
			if z.support_t <= 0.0:
				artisan_grant(z)
		if z.vault_t > 0.0:
			z.vault_t = maxf(0.0, z.vault_t - dt)
			var dur = float(z.def["vault"]["duration"])
			var k = 1.0 - z.vault_t / dur
			z.pos.x = lerpf(z.vault_from, z.vault_to, k)
			z.vault_arc = sin(PI * clampf(k, 0.0, 1.0))
			z.anim += dt * 2.4
			z.eating = false
			if z.vault_t <= 0.0:
				z.vaulted = true
				z.speed = float(z.def["vault"]["speed_after"])
				z.vault_arc = 0.0
				for i in 7:
					add_particle({
						"x": z.pos.x + rng.randf_range(-13, 13), "y": z.pos.y + 24.0,
						"vx": rng.randf_range(-40, 40), "vy": -20.0 - rng.randf() * 40.0,
						"life": 0.4 + rng.randf() * 0.3, "max": 0.7,
						"size": 2.0 + rng.randf() * 3.0,
						"color": Color(0.72, 0.65, 0.52, 0.8), "kind": "circle",
					})
				shake = maxf(shake, 2.5)
			continue
		var bite_candidates := bite_lanes[z.row] if z.row >= 0 and z.row < rows else plants
		if z.def.has("vault") and not z.vaulted:
			var obstacle := _eat_target_from(z, bite_candidates)
			if obstacle != null:
				z.vault_from = z.pos.x
				z.vault_to = maxf(Geo.BOARD_X + 8.0, obstacle.pos.x - 42.0)
				z.vault_t = float(z.def["vault"]["duration"])
				z.vault_arc = 0.0
				z.eating = false
				for i in 6:
					add_particle({
						"x": z.pos.x + rng.randf_range(-11, 11), "y": z.pos.y + 26.0,
						"vx": rng.randf_range(-45, 45), "vy": -35.0 - rng.randf() * 50.0,
						"life": 0.35 + rng.randf() * 0.3, "max": 0.65,
						"size": 2.0 + rng.randf() * 3.0,
						"color": Color(0.77, 0.69, 0.55, 0.8), "kind": "circle",
					})
				float_text(z.pos + Vector2(0, -66), "跳幡！", Color("#f0d59a"), 15, 0.9)
				continue
		if z.def.has("reed_shot") and _update_reed_guest(z, dt):
			continue
		var target := _eat_target_from(z, bite_candidates)
		if target != null:
			z.scene_haste_until = 0.0
			z.eating = true
			z.chomp += dt
			z.eat_bite = maxf(0.0, z.eat_bite - dt * 8.0)
			z.eat_snd_t -= dt
			if z.eat_snd_t <= 0.0:
				z.eat_bite = 1.0
				target.bite_t = 0.2
				sfx("eat")
				z.eat_snd_t = 0.3 + rng.randf() * 0.12
				for i in 4:
					add_particle({
						"x": z.pos.x - 26.0 + rng.randf_range(-8, 8),
						"y": z.pos.y - 22.0 + rng.randf_range(-7, 7),
						"vx": -30.0 - rng.randf() * 60.0, "vy": -35.0 - rng.randf() * 70.0,
						"life": 0.32 + rng.randf() * 0.22, "max": 0.54,
						"size": 2.0 + rng.randf() * 2.6,
						"color": Color("#c7cba8") if target.shell > 0.0 else Color("#e0c58c"),
						"kind": "shard" if i % 2 else "circle",
					})
			var guard := plant_guard(target) if target.type == "bell" or target.type == "umbrella" else 0.0
			var bite_dps: float = float(z.def["dps"]) * z.endless_dps_mul
			damage_plant(target, bite_dps * guest_attribute_factor(z,"haste") * dt, z)
			var reflect = plant_reflect(target)
			if reflect > 0.0:
				damage_zombie(z, reflect * target.damage_multiplier() * dt, true, false,
					target.type, "", false, "", target.uid)
			var bleed = bell_backlash(target, z, bite_dps * (1.0 - guard))
			if bleed > 0.0:
				apply_bleed(z, bleed, float(
					Upgrades.EFFECTS["bell"]["backlash_duration"][target.tier(2)]), target.uid)
			var thorns = umbrella_thorns(target, bite_dps * (1.0 - guard))
			if thorns > 0.0:
				damage_zombie(z, thorns * target.damage_multiplier() * dt, true, false, target.type, "", false, "", target.uid)
			if rng.randf() < dt * 4.0:
				add_particle({
					"x": target.pos.x + rng.randf_range(-10, 10), "y": target.pos.y - 6.0,
					"vx": rng.randf_range(-20, 20), "vy": -30.0 - rng.randf() * 40.0,
					"life": 0.5, "max": 0.5, "size": 2.0 + rng.randf() * 2.0,
					"color": Color("#c7cba8") if target.shell > 0.0 else Color("#d9c08a"),
					"kind": "circle",
				})
			continue
		z.eating = false
		z.eat_bite = 0.0
		z.eat_snd_t = 0.0
		var slow_mult := (1.0 - float(z.slow_amount)) if z.slow_t > 0.0 else 1.0
		var rage := _guest_bonus(z, "speed")
		var step := z.speed * z.endless_speed_mul * slow_mult * rage * lantern_speed * dt
		if theatre:
			chapter.try_route(z)
		if time>=z.silence_until:
			match z.type:
				"cloud-porter":
					var group: int=chapter.platform_group(floori((z.pos.x-Geo.BOARD_X)/Geo.CELL_W),z.row) if map=="sky" else -1
					var lift: Dictionary=chapter.lift_state(time)
					if group>=0 and lift.moving and float(lift.direction_a if group==0 else lift.direction_b)>0:step*=1.35
				"gong-imp":
					if z.phase_switched and time-z.guest_action_at<2:step*=1.45
				"curtain-effigy":
					if z.scene_route_done and not z.scene_route_active and time-z.guest_action_at<3:step*=1.35
				"wick-pilgrim":
					if chapter.event_active() and (chapter.market_all or int(z.row/2)==chapter.market_pair):step*=1.30
		if theatre:
			step *= chapter.haste_multiplier(z)
		if z.scene_route_active or ground_current:
			var route_factor: float = chapter.route_speed_factor(z) if z.scene_route_active else 1.0
			var shore_factor: float = shore.speed(z) if ground_current else 1.0
			step *= route_factor * shore_factor
		z.scene_walk_distance += step
		if z.reverse_t > 0.0:
			# 回头：往进场方向走一小段，不传送、不换行、不强制停止啃食
			z.reverse_t = maxf(0.0, z.reverse_t - dt)
			z.pos.x = minf(Geo.RETREAT_MAX_X, z.pos.x + step)
		else:
			var next_x := z.pos.x - step
			z.pos.x = shore.stop_position(z, next_x) if cavern_gate else next_x
			if fireline and z.shop_fireline_state == 1 and z.pos.x < ShopTerrain.FIRELINE_X:
				ShopTerrain.mark_fireline(self, z)
		if z.scene_route_active:
			chapter.step_route(z)
		z.anim += dt * slow_mult * rage
		var col := int((z.pos.x - Geo.BOARD_X) / Geo.CELL_W)
		if col >= 0 and col < Geo.COLS:
			var tile = tile_at(col, z.row)
			if tile["kind"] in ["pit", "obstacle"]:
				var direction := 1 if z.reverse_t > 0.0 else -1
				var end_col: int = col + direction
				while end_col >= 0 and end_col < Geo.COLS and tile_at(end_col, z.row)["kind"] in ["pit", "obstacle"]:
					end_col += direction
				z.terrain_hop_from = z.pos.x
				z.terrain_hop_to = Geo.BOARD_X + (end_col + (0.04 if direction > 0 else 0.96)) * Geo.CELL_W
				z.object_hop = 0.34
				continue
			if tile["kind"] == "object":
				var key = "%d:%d" % [z.row, col]
				if z.last_object != key:
					z.last_object = key
					z.pos.x = maxf(Geo.BOARD_X + 6.0, z.pos.x - Geo.CELL_W * 0.62)
					z.object_hop = 0.34
					for i in 5:
						add_particle({
							"x": z.pos.x + rng.randf_range(-11, 11), "y": z.pos.y + 22.0,
							"vx": rng.randf_range(-35, 35), "vy": -18.0 - rng.randf() * 35.0,
							"life": 0.35 + rng.randf() * 0.25, "max": 0.6,
							"size": 2.0 + rng.randf() * 2.5,
							"color": Color(0.71, 0.78, 0.75, 0.75), "kind": "circle",
						})
			else:
				z.last_object = ""
		if z.object_hop > 0.0:
			z.object_hop = maxf(0.0, z.object_hop - dt)
		if z.pos.x < Geo.BREACH_X and not z.breached \
				and (bool(mowers[z.row]["ready"]) or z.pos.x < Geo.BREACH_X - 96.0):
			breach(z)


func mourner_wail(z: Zombie) -> void:
	var aura: Dictionary = z.def["aura"]
	z.aura_t = float(aura["interval"])
	z.aura_pulse = 0.85
	z.wail_t = 0.95
	var buffed = false
	for other in zombies:
		if not enemy_target(other) or other == z:
			continue
		if other.pos.distance_to(z.pos) > float(aura["radius"]):
			continue
		var current = maxf(1.0, other.rage_mult) if other.rage_t > 0.0 else 1.0
		var haste = float(aura["haste"])
		if haste > current + 0.0001:
			other.rage_mult = haste
			other.rage_t = float(aura["duration"])
		elif absf(haste - current) <= 0.0001:
			other.rage_t = maxf(other.rage_t, float(aura["duration"]))
		buffed = true
	ring(z.pos + Vector2(0, -6), Color(0.77, 0.49, 0.4, 0.4) if buffed
		else Color(0.59, 0.51, 0.47, 0.32), maxf(30.0, float(aura["radius"]) - 26.0), 0.7)
	for i in 8:
		add_particle({
			"x": z.pos.x + rng.randf_range(-13, 13),
			"y": z.pos.y - 32.0 - rng.randf() * 22.0,
			"vx": rng.randf_range(-18, 18) - 18.0, "vy": -24.0 - rng.randf() * 30.0,
			"life": 0.55 + rng.randf() * 0.35, "max": 0.9,
			"size": 1.8 + rng.randf() * 2.4,
			"color": Color(0.69, 0.84, 0.89, 0.75) if i % 2 else Color(0.86, 0.91, 0.93, 0.55),
			"kind": "circle",
		})
	sfx("wail")


## 纸扎匠优先给没有护具、护具最薄的低阶恶客发甲。
static func _later_armor_first(a: Zombie, b: Zombie) -> bool:
	var aa = 1 if a.armor > 0.0 else 0
	var bb = 1 if b.armor > 0.0 else 0
	if aa != bb:
		return aa < bb
	return a.armor < b.armor


func artisan_grant(z: Zombie) -> void:
	var support: Dictionary = z.def["support"]
	z.support_t = float(support["interval"])
	z.support_pulse = 0.85
	var hp_mult = hp_mul * float(difficulty_mult()["hp"])
	var armor_value = maxf(40.0, round(float(support["armor"]) * hp_mult))
	var pool: Array = []
	for other in zombies:
		if not enemy_target(other) or other == z:
			continue
		if String(other.def.get("tier", "")) != "l":
			continue
		if other.pos.distance_to(z.pos) > float(support["radius"]):
			continue
		pool.append(other)
	pool.sort_custom(_later_armor_first)
	for other in pool.slice(0, int(support["targets"])):
		other.max_armor = maxf(other.max_armor, armor_value)
		other.armor = minf(other.max_armor, maxf(other.armor, armor_value))
		other.armor_type = "charm"
		other.armor_name = String(support["name"])
		other.armor_pulse = 0.9
		float_text(other.pos + Vector2(0, -62), "纸甲", Color("#e5d6a4"), 14, 1.1)
	ring(z.pos + Vector2(0, -20), Color(0.88, 0.8, 0.59, 0.55) if not pool.is_empty()
		else Color(0.67, 0.63, 0.55, 0.3), 54.0, 0.65)
	sfx("grant")


func breach(z: Zombie) -> void:
	z.breached = true
	if z.row < lane_breaches.size():
		lane_breaches[z.row] = int(lane_breaches[z.row]) + 1
	var mower: Dictionary = mowers[z.row]
	if bool(mower["ready"]):
		if _desktop_rules:
			recap.intercepts[z.row] += 1
		mower["ready"] = false
		mower["triggered"] = true
		for plant in plants:
			if not plant.dead and plant.type == "star" and plant.tier(2) >= 1:
				plant.star_guardian_until = time + 10.0
		mower["active"] = true
		mower["x"] = Geo.MOWER_X
		sfx("mower")
		shake = maxf(shake, 8.0)
		float_text(Vector2(Geo.BOARD_X + 60.0, row_y(z.row) - 40.0), "门神显灵！",
			Color("#ffd98a"), 18, 1.4)
		# 冲门的恶客由门神当场扫倒；后续恶客须走完无人守护的路才算失守。
		damage_zombie(z, z.hp + z.armor + 100000.0, false, true, "mower")
		if factor("unguarded")==1:
			for guardian in mowers:guardian.ready=false;guardian.active=false;guardian["absent"]=true
		return
	if training:
		z.dead = true
		z.dying = false
		float_text(Vector2(Geo.BOARD_X + 80.0, row_y(z.row) - 36.0), "训练场不判负",
			Color("#ffd98a"), 16, 1.4)
		return
	if on_lose.is_valid():
		on_lose.call(z)


# ── 射弹 ────────────────────────────────────────────────────────────────────
const PROJECTILE_CELL := 64.0
var _projectile_torches: Array[Plant] = []
var _projectile_torch_min_x := INF
var _projectile_torch_max_x := -INF
var _projectile_glow: Array[Dictionary] = []
var _projectile_corpses: Array[Zombie] = []
var _projectile_lanes: Dictionary[Vector2i, Array] = {}
var _projectile_cells: Dictionary[Vector2i, Array] = {}
var _projectile_order: Dictionary[Zombie, int] = {}
var _projectile_empty: Array = []
var _projectile_index_dirty := false
var _updating_shots := false

func _index_projectile_guests() -> void:
	_projectile_lanes.clear()
	_projectile_cells.clear()
	_projectile_order.clear()
	for i in zombies.size():
		var guest: Zombie = zombies[i]
		_projectile_order[guest] = i
		var at: Vector2 = guest.pos
		var cell := Vector2i(floori(at.x / PROJECTILE_CELL), floori(at.y / PROJECTILE_CELL))
		if not _projectile_cells.has(cell):
			_projectile_cells[cell] = []
		_projectile_cells[cell].append(guest)
		# The old straight-shot test includes the edge of the 32-pixel interval.
		# Put each guest in the lane cells that can hit it, keeping array order.
		var left := floori((at.x - 32.001) / PROJECTILE_CELL)
		var right := floori((at.x + 32.001) / PROJECTILE_CELL)
		for col in range(left, right + 1):
			var lane_cell := Vector2i(col, guest.row)
			if not _projectile_lanes.has(lane_cell):
				_projectile_lanes[lane_cell] = []
			_projectile_lanes[lane_cell].append(guest)
	_projectile_index_dirty = false


func _projectile_guests(bounds: Rect2) -> Array:
	if not _updating_shots or zombies.size() < 16:
		return zombies
	if _projectile_index_dirty:
		_index_projectile_guests()
	var first := Vector2i(floori(bounds.position.x / PROJECTILE_CELL), floori(bounds.position.y / PROJECTILE_CELL))
	var last := Vector2i(floori(bounds.end.x / PROJECTILE_CELL), floori(bounds.end.y / PROJECTILE_CELL))
	if (last.x - first.x + 1) * (last.y - first.y + 1) > zombies.size():
		return zombies
	if first == last:
		return _projectile_cells.get(first, _projectile_empty)
	var candidates: Array = _projectile_empty
	var merged := false
	for row in range(first.y, last.y + 1):
		for col in range(first.x, last.x + 1):
			var cell := Vector2i(col, row)
			if not _projectile_cells.has(cell):
				continue
			if candidates.is_empty():
				candidates = _projectile_cells[cell]
			else:
				# Copy only when a second occupied cell must be merged.
				if not merged:
					candidates = candidates.duplicate()
					merged = true
				candidates.append_array(_projectile_cells[cell])
	return candidates

func update_shots(dt: float) -> void:
	if shots.is_empty():
		if boss != null:
			boss.damage_token = ""
		return
	# At this point planting and transplanting have finished. Test the live state
	# at the actual crossing, since an earlier enemy shot can take out a torch.
	_projectile_torches.clear()
	_projectile_torch_min_x = INF
	_projectile_torch_max_x = -INF
	for plant: Plant in plants:
		if plant.type == "torch":
			_projectile_torches.append(plant)
			_projectile_torch_min_x = minf(_projectile_torch_min_x, plant.pos.x)
			_projectile_torch_max_x = maxf(_projectile_torch_max_x, plant.pos.x)
	_projectile_glow.clear()
	for ground: Dictionary in grounds:
		if String(ground["kind"]) == "glow":
			_projectile_glow.append(ground)
	_projectile_corpses.clear()
	for guest: Zombie in zombies:
		if guest.dying:
			_projectile_corpses.append(guest)
	_projectile_index_dirty = true
	_updating_shots = true
	var has_collectors := not _collector_pool().is_empty()
	for shot: Shot in shots:
		if shot.dead:
			continue
		if shot.uid=="":shot.uid="s%d" % shot.get_instance_id()
		if boss!=null:boss.damage_token="shot:"+shot.uid
		if has_collectors and _collect_incoming(shot, dt):
			continue
		if shot.kind != "enemy" and not _projectile_glow.is_empty():
			_apply_glow_pass(shot)
		match shot.kind:
			"enemy":
				_update_enemy_shot(shot, dt)
			"homing":
				_update_homing(shot, dt)
			"drift":
				_update_drifting(shot, dt)
			"lob":
				_update_lob_shot(shot, dt)
			"mortar":
				_update_mortar_shot(shot,dt)
			"star":
				_update_star_shot(shot, dt)
			_:
				_update_straight(shot, dt)
	if boss!=null:boss.damage_token=""
	_updating_shots = false
	_projectile_torches.clear()
	_projectile_glow.clear()
	_projectile_corpses.clear()
	_projectile_lanes.clear()
	_projectile_cells.clear()
	_projectile_order.clear()


## 满城（1-3）：友军射弹穿过余光时，只取这一类增幅的最高值。
func _apply_glow_pass(shot: Shot) -> void:
	var candidates: Array = _projectile_glow if _updating_shots else grounds
	for g: Dictionary in candidates:
		if not _updating_shots and String(g["kind"]) != "glow":
			continue
		var buff = float(g.get("buff", 0.0))
		if buff <= 0.0 or shot.glow >= buff:
			continue
		var at: Vector2 = shot.pos
		if at.distance_to(g["pos"]) > float(g["radius"]):
			continue
		shot.glow = buff
		shot.damage = _shot_damage(shot)


func _apply_torch_pass(shot: Shot, previous: Vector2) -> void:
	var candidates: Array = _projectile_torches if _updating_shots else plants
	if candidates.is_empty():
		return
	var at := shot.pos
	var is_star := shot.kind == "star"
	var left := at.x - 52.0 if is_star else minf(previous.x, at.x - 12.0)
	var right := at.x + 52.0 if is_star else maxf(previous.x, at.x + 12.0)
	if _updating_shots and (right < _projectile_torch_min_x or left > _projectile_torch_max_x):
		return
	var geometric_lane := shot.kind == "homing" or shot.kind == "drift"
	for plant: Plant in candidates:
		var plant_pos: Vector2 = plant.pos
		if plant_pos.x < left or plant_pos.x > right or (not _updating_shots and plant.type != "torch"):
			continue
		var crossed = false
		if is_star:
			crossed = at.distance_squared_to(plant_pos + Vector2(0, -18)) < 2704.0
		else:
			crossed = (previous.x - plant_pos.x) * (at.x - plant_pos.x) <= 0.0
			if crossed and geometric_lane:
				var flight_x := at.x - previous.x
				var crossing_y := at.y
				if not is_zero_approx(flight_x):
					crossing_y = lerpf(previous.y, at.y, (plant_pos.x - previous.x) / flight_x)
				crossed = absf(crossing_y - plant_pos.y) < 52.0
			elif not geometric_lane:
				crossed = crossed and shot.row == plant.row
			if not crossed:
				crossed = absf(at.x - plant_pos.x) < 12.0
		if not crossed or plant.sleep_until > time or plant.sealed_until > time or not plant_on_stage(plant):
			continue
		if time - plant.action_at >= 0.42:
			plant.action_at = time
		var fx: Dictionary = Upgrades.EFFECTS["torch"]
		var tier1 = plant.tier(1)
		var tier2 = plant.tier(2)
		_torch_give_pierce(shot,plant.tier(3))
		# 多个火盆只取最高值。
		var buff = float(fx["buff"][tier1])
		if buff > shot.torch_buff + 0.0001:
			shot.torch_buff = buff
			shot.damage = _shot_damage(shot)
		# 灼烧有两处来源：火色（1 路）的火箭与余烬（2 路）的余烬，取最强的一份
		var burn = float(fx["burn_dps"][tier1])
		var burn_dur = float(fx["burn_duration"][tier1])
		if float(fx["ember"][tier2]) > burn:
			burn = float(fx["ember"][tier2])
			burn_dur = float(fx["ember_duration"][tier2])
		if burn > shot.burn + 0.0001:
			shot.burn = burn
			shot.burn_duration = burn_dur
		# 不熄（1-3）：既把弹推得更快，也把主射弹磨穿——斗笠石帽陶瓮铁面都挡不住。
		# 穿的只是这一发本体：灼烧、火星和溅射各算各的账。
		if float(fx["shot_speed"][tier1]) > 0.0 and not shot.speed_boosted:
			shot.speed *= 1.0 + float(fx["shot_speed"][tier1])
			shot.speed_boosted = true
		if bool(fx["pierce_main"][tier1]):
			shot.pierce_armor = true
		if float(fx["splash_ratio"][tier1]) > 0.0:
			shot.torch_splash_ratio = maxf(shot.torch_splash_ratio,
				float(fx["splash_ratio"][tier1]))
			shot.torch_splash_radius = maxf(shot.torch_splash_radius,
				float(fx["splash_radius"][tier1]) * Geo.CELL_W)
		_torch_sparks(plant, shot, fx, tier1)
		# 燎原（2-3）：命中后炸开，状态溅给 0.5 格内的恶客
		shot.blast = maxf(shot.blast, float(fx["explode_radius"][tier2]))
		if shot.torch_buff > 0.0 or shot.burn > 0.0:
			shot.fire = true
			shot.fire_t = maxf(shot.fire_t, 0.6)


## 掉星（1-2）：穿过火盆的射弹在盆边落火星，每颗是一块 1 秒的小地火。
## 一颗一颗地从盆的每秒预算里扣，所以再密的弹幕也只能每秒掉两颗。
func _torch_sparks(plant: Plant, shot: Shot, fx: Dictionary, tier1: int) -> void:
	var per = int(fx["sparks_per_projectile"][tier1])
	var radius = float(fx["spark_radius"][tier1]) * Geo.CELL_W
	var dropped = 0
	while dropped < per and plant.spark_window >= 1.0:
		plant.spark_window -= 1.0
		dropped += 1
		add_ground("spark", Vector2(plant.pos.x + rng.randf_range(-18, 18), plant.pos.y - 18.0),
			radius, float(fx["spark_duration"][tier1]), float(fx["spark_dps"][tier1]),
			1.0, 0.0, 0.0, "torch", {"owner_uid": plant.uid})
	if dropped > 0:
		spark(shot.pos, Color("#ffcf7a"), 4)


## 泼油（3-2）：真被啃到才往啃它的家伙脚下一摊油。同一盆 2 秒一次，
## 油本身按 icd 每秒结算一次，所以站上去不会被同一片油连扣两下。
func _torch_oil(plant: Plant, from: Zombie) -> void:
	var tier3 = plant.tier(3)
	if String(plant.type) != "torch" or from == null or tier3 < 2:
		return
	var fx: Dictionary = Upgrades.EFFECTS["torch"]
	if float(fx["oil_dps"][tier3]) <= 0.0 or time < float(plant.oil_until):
		return
	plant.oil_until = time + float(fx["oil_icd"][tier3])
	add_ground("oil", Vector2(from.pos.x, from.pos.y - 20.0),
		float(fx["oil_radius"][tier3]) * Geo.CELL_W,
		float(fx["oil_duration"][tier3]), float(fx["oil_dps"][tier3]),
		1.0, 0.0, 0.0, "torch", {"owner_uid": plant.uid})


## 火墙（3-3）：被啃塌的那一下炸开一圈 1.5 格、烧 3 秒的火。
func _torch_wall(plant: Plant) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["torch"]
	var radius = float(fx["wall_radius"][3]) * Geo.CELL_W
	add_ground("wall", plant.pos + Vector2(0, -18), radius,
		float(fx["wall_duration"][3]), float(fx["wall_dps"][3]), 1.0, 0.0, 0.0, "torch")
	ring(plant.pos + Vector2(0, -18), Color(1.0, 0.56, 0.22, 0.72), radius, 0.6)
	sfx("torch")


func _update_straight(shot: Shot, dt: float) -> void:
	var previous: Vector2 = shot.pos
	if shot.dir.length_squared()<.001:shot.dir=Vector2.RIGHT
	if shot.delay>0:shot.delay=maxf(0,shot.delay-dt);return
	shot.pos.x += shot.dir.x * shot.speed * dt * PROJECTILE_SPEED_SCALE
	_apply_torch_pass(shot, previous)
	var x: float = shot.pos.x
	var row: int = shot.row
	var candidates: Array = zombies
	if _updating_shots and zombies.size() >= 16:
		if _projectile_index_dirty:
			_index_projectile_guests()
		candidates = _projectile_lanes.get(Vector2i(floori(x / PROJECTILE_CELL), row), _projectile_empty)
	var victim: Zombie = null
	var distance := INF
	for z: Zombie in candidates:
		var z_x: float = z.pos.x
		if z.row != row or x + 8.0 < z_x - 24.0 or x - 8.0 > z_x + 24.0:
			continue
		if z.dead or z.charmed_until > time or (_guest_airborne(z) and not _owner_air(shot.owner_uid)) or _shot_has_hit(shot, z):
			continue
		var gap := absf(z_x - previous.x)
		if gap < distance:
			distance = gap
			victim = z
	if victim != null:
		_strike_straight(shot, victim)
		return
	if shot.pos.x > 1360.0 or shot.pos.x<Geo.BOARD_X-100:
		shot.dead = true


## 直弹结算。透骨针的穿堂（1 路）让同一根针接着往前穿：
## 每一档按 pierce_factors 吃主伤，一根针不会重复命中同一名。
func _strike_straight(shot: Shot, victim: Zombie) -> void:
	shot.hit_ids.append(victim)
	var factor = 1.0
	var step = shot.hit_ids.size() - 1
	if not shot.pierce_factors.is_empty() and step < shot.pierce_factors.size():
		factor = float(shot.pierce_factors[step])
	shot.damage = _shot_damage(shot) * factor
	if victim.dying:
		shot.dead = true
		spark(shot.pos, Color("#c9bda0"), 3)
		return
	var large = victim.is_large()
	var damage = shot.damage * 2.0 if (shot.knock > 0.0 and large) else shot.damage
	if large and bool(shot.payload.get("toad_large",false)):damage*=2
	if shot.armor_double and victim.armor > 0.0:
		damage *= 2.0
	var dealt:=damage_zombie(victim,damage,false,shot.pierce_armor,String(shot.src),"",false,shot.kind,shot.owner_uid,false,shot.pierce_all or shot.pierce_left>0)
	if dealt>0 and shot.src=="blank-orchid":v072.on_orchid_hit(shot.owner_uid)
	# 排针（1-3）：针过去时另削 40 护具，削不完的留在护具上，不溢出本体
	if shot.armor_strip > 0.0:
		var before := float(victim.armor)
		victim.armor = maxf(0.0, victim.armor - shot.armor_strip)
		_armor_hit_stop(victim, before)
	_needle_impact(shot, victim)
	apply_shot_statuses(victim, shot)
	apply_shot_blast(shot, victim)
	if shot.knock > 0.0 and not large and victim.alive():
		victim.pos.x = minf(Geo.RETREAT_MAX_X, victim.pos.x + shot.knock * Geo.CELL_W)
		if _updating_shots:
			_projectile_index_dirty = true
		ring(Vector2(victim.pos.x, victim.pos.y + 8.0), Color(0.78, 0.7, 0.55, 0.6), 18.0, 0.4)
	spark(shot.pos, Color("#ffe9a8") if shot.big else Color("#f0dca8"),
		8 if shot.big else 3)
	if shot.pierce_all or shot.hit_ids.size() <= shot.pierce_left:
		return
	shot.dead = true


func _update_homing(shot: Shot, dt: float) -> void:
	if shot.delay > 0.0:
		shot.delay = maxf(0.0, shot.delay - dt)
		return
	var previous = shot.pos
	_apply_torch_pass(shot, previous)
	if not enemy_target(shot.target) \
		or (shot.src == "ultimate-shooter" and _guest_airborne(shot.target) and not _owner_air(shot.owner_uid)):
		if shot.dir.length_squared() < 0.001 and shot.target != null:
			shot.dir = (Vector2(shot.target.pos.x, shot.target.pos.y - 24) - shot.pos).normalized()
		shot.target = _homing_retarget(shot)
	if shot.target == null:
		shot.kind = "drift"
		shot.drift_from_homing = true
		if shot.look.is_empty():shot.look="homing"
		if shot.dir.length_squared() < 0.001:
			shot.dir = Vector2.RIGHT
		_update_drifting(shot, dt)
		return
	var aim = Vector2(shot.target.pos.x, shot.target.pos.y - 24.0)
	if aim.distance_squared_to(shot.pos) > 0.001:
		shot.dir = (aim - shot.pos).normalized()
	var delta = aim - shot.pos
	var distance = delta.length()
	# 绕（1-1／1-2）：进了圈子就先把半圈绕完，绕完才落到目标身上
	if shot.orbit > 0.0 and (shot.orbit_done > 0.0 or distance <= shot.orbit + 16.0):
		_orbit_cat(shot, aim, dt)
		return
	if distance < 15.0:
		var victim = shot.target
		if _relay_impact(shot,victim):return
		shot.hit_ids.append(victim)
		if shot.look == "star":
			_star_impact(shot, victim)
		else:
			shot.damage=_shot_damage(shot)*_torch_hit_factor(shot)
			var ignited_bonus := float(shot.payload.get("ignited_bonus", 0.0))
			if ignited_bonus > 0.0 and victim.burn_t > 0.0:
				shot.damage *= 1.0 + ignited_bonus
			var sight := bool(shot.payload.get("sight", false)) or bool(shot.payload.get("true_sight", false))
			damage_zombie(victim, shot.damage, false, false, String(shot.src), "", false, shot.kind, shot.owner_uid, sight)
			_cat_mark(victim, shot)
			apply_shot_statuses(victim, shot)
			apply_shot_blast(shot, victim)
		spark(shot.pos, Color("#ffd08a"), 5)
		shot.hits_left -= 1
		shot.torch_hit_count+=1
		if shot.torch_pierce_tier>0:
			shot.kind="drift";shot.dead=shot.torch_hit_count>shot.pierce_left
			shot.drift_from_homing = true
			return
		if shot.hits_left > 0:
			var next = nearest_zombies(shot.pos, 1, shot.hit_ids)
			if not next.is_empty():
				shot.target = next[0]
				# 换人之后重新绕一圈：上一名的半圈已经绕完了
				shot.orbit_done = 0.0
				return
		shot.dead = true
		return
	shot.pos = shot.pos.move_toward(aim, shot.speed * dt * PROJECTILE_SPEED_SCALE)
	_apply_torch_pass(shot, previous)
	if rng.randf() < dt * 24.0:
		add_particle({
			"x": shot.pos.x, "y": shot.pos.y,
			"vx": rng.randf_range(-8, 8), "vy": -12.0 - rng.randf() * 16.0,
			"life": 0.35, "max": 0.35, "size": 1.8 + rng.randf() * 1.4,
			"color": Color("#ffb45e"), "kind": "circle",
		})
	var corpses: Array = _projectile_corpses if _updating_shots else zombies
	for z: Zombie in corpses:
		if not z.dying:
			continue
		# 已经被这团尾火咬过的尸体不再挡它——回魂要能带着尾火继续追下一个
		if shot.hit_ids.has(z):
			continue
		if Vector2(z.pos.x, z.pos.y - 24.0).distance_to(shot.pos) > 22.0:
			continue
		shot.dead = true
		return


func _shot_has_hit(shot: Shot, z: Zombie) -> bool:
	if shot.hit_ids.has(z):
		return true
	if shot.src in ["ultimate-shooter", "ultimate-mortar"] and z.boss_role == "body":
		var slot := int(z.boss_meta.get("encounter_slot", 0))
		for other in shot.hit_ids:
			if other != null and other.boss_role == "body" and int(other.boss_meta.get("encounter_slot", 0)) == slot:
				return true
	return false


func _update_drifting(shot: Shot, dt: float) -> void:
	var previous: Vector2 = shot.pos
	shot.pos += shot.dir * shot.speed * dt * PROJECTILE_SPEED_SCALE
	_apply_torch_pass(shot, previous)
	var victim: Zombie = null
	var distance := INF
	var search := Rect2(previous, Vector2.ZERO).expand(shot.pos).grow(23.01)
	var guest_bounds := Rect2(search.position + Vector2(0, 24), search.size).grow(0.001)
	for z: Zombie in _projectile_guests(guest_bounds):
		var center: Vector2 = z.pos - Vector2(0, 24)
		if not search.has_point(center) or not enemy_target(z) or _shot_has_hit(shot, z) or (_guest_airborne(z) and not _owner_air(shot.owner_uid)):
			continue
		var closest := Geometry2D.get_closest_point_to_segment(center, previous, shot.pos)
		if center.distance_to(closest) > 23.0:
			continue
		var along := previous.distance_squared_to(closest)
		if along < distance or (along == distance and victim != null \
				and _projectile_order.get(z, 0) < _projectile_order.get(victim, 0)):
			distance = along
			victim = z
	if victim != null:
		var factor := _torch_hit_factor(shot)
		if shot.torch_pierce_tier == 0 and shot.hit_ids.size() < shot.pierce_factors.size():
			factor = float(shot.pierce_factors[shot.hit_ids.size()])
		shot.damage = _shot_damage(shot) * factor
		var ignited_bonus := float(shot.payload.get("ignited_bonus", 0.0))
		if ignited_bonus > 0.0 and victim.burn_t > 0.0:
			shot.damage *= 1.0 + ignited_bonus
		if shot.look == "star": _star_impact(shot, victim)
		else:
			var homing: bool = shot.drift_from_homing or not shot.relay_original.is_empty() \
				or shot.look in ["homing", "siming-homing"] or shot.src in ["cat", "ember-cicada", "ultimate-ember"]
			var delivery := "homing" if homing else String(shot.kind)
			var penetrating := shot.pierce_all or shot.pierce_left > 0
			var sight := bool(shot.payload.get("sight", false)) or bool(shot.payload.get("true_sight", false))
			damage_zombie(victim, shot.damage, false, not homing and shot.pierce_armor, shot.src, "", false, delivery, shot.owner_uid, sight, penetrating)
			_cat_mark(victim, shot)
			apply_shot_statuses(victim, shot)
			apply_shot_blast(shot, victim)
		shot.hit_ids.append(victim);shot.torch_hit_count+=1
		shot.dead = not (shot.pierce_all or shot.hit_ids.size() <= shot.pierce_left)
		return
	if shot.pos.x < Geo.BOARD_X - 90 or shot.pos.x > Geo.RETREAT_MAX_X + 90 or shot.pos.y < 80 or shot.pos.y > Geo.BOARD_Y + Geo.BOARD_H + 150:
		shot.dead = true


func _update_lob_shot(shot: Shot, dt: float) -> void:
	if shot.delay > 0.0:
		shot.delay = maxf(0.0, shot.delay - dt)
		return
	var friend: Plant = null
	if shot.payload.has("friend"):
		for plant in plants:
			if not plant.dead and plant.uid == shot.payload.friend:
				friend = plant
				shot.tx = plant.pos.x
				shot.ty = plant.pos.y - 14
	if enemy_target(shot.target):
		shot.tx = shot.target.pos.x
		shot.ty = shot.target.pos.y - 14.0
		if shot.src == "sky-kite":
			shot.row = shot.target.row
	var previous = shot.pos
	var fire_speed = 1.0 + float(Upgrades.EFFECTS["torch"]["shot_speed"][3]) if shot.speed_boosted else 1.0
	shot.t += dt * PROJECTILE_SPEED_SCALE * fire_speed
	var k = minf(1.0, shot.t / shot.flight)
	shot.pos.x = lerpf(shot.start.x, shot.tx, k)
	var base_y = lerpf(shot.start.y, shot.ty, k)
	shot.pos.y = base_y - 108.0 * 4.0 * k * (1.0 - k)
	_apply_torch_pass(shot, previous)
	if k < 1.0:
		return
	shot.dead = true
	if shot.payload.has("friend"):
		if friend != null: _soup_warm(friend,shot.owner_uid,float(shot.payload.warm),float(shot.payload.warm_life))
		return
	var victim: Zombie = null
	for z in zombies:
		if not enemy_target(z) or z.row != shot.row:
			continue
		if shot.src=="vow-toad" and _guest_airborne(z) and not _owner_air(shot.owner_uid):continue
		if victim == null or absf(z.pos.x - shot.tx) < absf(victim.pos.x - shot.tx):
			victim = z
	if shot.src == "lobber":
		_soup_ground(shot)
	if shot.src == "vow-toad":
		additions.coin_impact(shot,victim if victim!=null and absf(victim.pos.x-shot.tx)<=54.0 else null)
		return
	if victim == null or absf(victim.pos.x - shot.tx) > 54.0:
		if shot.src == "firework":
			_firework_ground_splash(shot)
		else:
			spark(shot.pos, Color("#e8d6a8"), 4)
		return
	if shot.src == "firework":
		damage_zombie(victim, shot.damage, false, false, shot.src, "", false, shot.kind, shot.owner_uid)
		apply_shot_blast(shot, victim)
		spark(shot.pos, Color("#ffd080"), 18)
	elif shot.src == "sky-kite":
		var target: Zombie = shot.target if enemy_target(shot.target) else victim
		damage_zombie(target, shot.damage, false, false, shot.src, "", false, shot.kind, shot.owner_uid)
		apply_shot_statuses(target, shot)
		target.silence_until = maxf(target.silence_until, time + float(shot.payload.get("silence", 0.0)))
		_kite_bounce(shot, target)
		spark(shot.pos, Color("#a6c8b6"), 9)
	elif shot.src == "dragon":
		damage_zombie(victim, shot.damage, false, false, shot.src, "", false, shot.kind, shot.owner_uid)
		apply_shot_statuses(victim, shot)
		apply_shot_blast(shot, victim)
		spark(shot.pos, Color("#efc07f"), 9)
	else:
		_soup_impact(shot, victim)


func _firework_ground_splash(shot: Shot) -> void:
	var center = Vector2(shot.tx, shot.ty + 14.0)
	for z in zombies:
		if enemy_target(z) and z.pos.distance_to(center) <= shot.firework_radius:
			damage_zombie(z, shot.damage * shot.firework_splash, false, false, "firework", "", false, "area", shot.owner_uid)
	ring(shot.pos, Color("#f5b461"), shot.firework_radius, 0.36)
	spark(shot.pos, Color("#ffd080"), 15)


## 落点砸中人的那一本账：数馅只涨这一笔、砸飞削护具、贴馅挂在大个身上、大汤溅开。
func _soup_impact(shot: Shot, victim: Zombie) -> void:
	var p: Dictionary = shot.payload
	damage_zombie(victim, shot.damage * (1.0 + shot.crowd), false, false, String(shot.src), "", false, shot.kind, shot.owner_uid)
	_lob_heat_on_hit(shot)
	# 砸飞（1-2）：带甲的这一下最多削 40，剩下的护具还在；一击剥不掉整件
	var chip = float(p.get("chip", 0.0))
	if chip > 0.0 and enemy_target(victim) and victim.armor > 0.0:
		var before := float(victim.armor)
		victim.armor = maxf(0.0, victim.armor - chip)
		_armor_hit_stop(victim, before)
		if victim.armor <= 0.0:
			_soup_debris(victim, p, String(shot.src))
	# 贴馅（1-3）：大型躲不开那一口——挂一颗两秒后炸的，按最大生命 8%、封顶 160
	if float(p.get("attach", 0.0)) > 0.0 and enemy_target(victim) and victim.is_large() \
			and time >= float(victim.attach_until) and victim.bomb_t <= 0.0:
		victim.attach_until = time + float(p.get("attach_icd", 0.0))
		victim.bomb_t = float(p.get("attach", 0.0))
		victim.bomb_damage = minf(float(victim.max_hp) * float(p.get("attach_ratio", 0.0)),
			float(p.get("attach_cap", 0.0)))
		victim.bomb_owner_uid = shot.owner_uid
		float_text(Vector2(victim.pos.x, victim.pos.y - 108), "贴馅",
			Color("#f0c26e"), 15, 1.0)
	# 三更（2-3）：大汤溅开，额外目标各吃基础直伤的四成，至多 3 名
	if shot.big_soup and shot.splash_radius > 0.0:
		var extra = 0
		for z in zombies:
			if extra >= shot.splash_targets:
				break
			if not enemy_target(z) or z == victim:
				continue
			if Vector2(z.pos.x, z.pos.y - 20.0).distance_to(
					Vector2(victim.pos.x, victim.pos.y - 20.0)) > shot.splash_radius:
				continue
			extra += 1
			damage_zombie(z, shot.base_damage * shot.splash_ratio, false, false,
				String(shot.src), "", false, "area", shot.owner_uid)
		ring(shot.pos + Vector2(0, 8), Color(0.94, 0.76, 0.5, 0.55), shot.splash_radius, 0.5)
	apply_shot_statuses(victim, shot)
	apply_shot_blast(shot, victim)
	spark(shot.pos, Color("#f0dca8"), 7)
	ring(shot.pos + Vector2(0, 8), Color(0.9, 0.82, 0.67, 0.5), 18.0, 0.4)


## 砸飞（1-2）：护具被打穿的那一下掉一地残片，4 秒里普通绊 0.2 秒、大型只减速。
## 同一名 4 秒最多一片，免得一轮汤圆把街口铺满碎壳。
func _soup_debris(victim: Zombie, p: Dictionary, src: String) -> void:
	if time < float(victim.debris_until):
		return
	victim.debris_until = time + float(p.get("debris_icd", 0.0))
	add_ground("debris", Vector2(victim.pos.x, victim.pos.y - 20.0), 30.0,
		float(p.get("debris_life", 0.0)), 0.0, 1.0, 0.0, 0.0, src,
		{"trip": float(p.get("trip", 0.0)),
			"trip_slow": float(p.get("trip_slow", 0.0)),
			"trip_slow_duration": float(p.get("trip_slow_duration", 0.0))})
	float_text(Vector2(victim.pos.x, victim.pos.y - 92), "砸飞", Color("#e8d6a8"), 15, 0.9)


## 一摊（3-1）／合流（3-2）／封口（3-3）：汤摊落在落点上，两摊相交熬成一锅浓汤。
## 新摊能刷新浓汤的时间，但不会再把它摊大、摊烫；三摊也不会连成一片。
func _soup_ground(shot: Shot) -> void:
	var p: Dictionary = shot.payload
	var radius = float(p.get("pool", 0.0))
	if radius <= 0.0:
		return
	var at = Vector2(shot.tx, shot.ty + 6.0)
	var merged = float(p.get("merged", 0.0))
	var broth: Dictionary = {}
	var thin: Dictionary = {}
	for g in grounds:
		if String(g["kind"]) == "broth":
			if Vector2(g["pos"].x, g["pos"].y).distance_to(at) \
					<= float(g["radius"]) + radius:
				broth = g
				break
		elif String(g["kind"]) == "soup" and merged > 0.0:
			if Vector2(g["pos"].x, g["pos"].y).distance_to(at) <= float(g["radius"]) + radius:
				thin = g
	if not broth.is_empty():
		# 已经熬成一锅：新汤只能续火，不能改锅的大小和温度
		broth["life"] = float(broth["life"]) + float(p.get("pool_life", 0.0))
		return
	if merged > 0.0 and not thin.is_empty():
		grounds.erase(thin)
		add_ground("broth", (Vector2(thin["pos"].x, thin["pos"].y) + at) * 0.5, merged,
			float(p.get("pool_life", 0.0)), float(p.get("merged_dps", 0.0)), 1.0,
			float(p.get("merged_slow", 0.0)), 1.5, String(shot.src),
			{"cap": int(p.get("cap", 0)), "eater": float(p.get("eater", 0.0)),
				"large_slow": float(p.get("large_slow", -1.0)), "owner_uid": shot.owner_uid})
		ring(at + Vector2(0, -6), Color(0.86, 0.62, 0.32, 0.5), merged, 0.45)
		return
	add_ground("soup", at, radius, float(p.get("pool_life", 0.0)),
		float(p.get("pool_dps", 0.0)), 1.0, float(p.get("pool_slow", 0.0)), 1.5,
		String(shot.src), {"cap": int(p.get("cap", 0)), "large_slow": float(p.get("large_slow", -1.0)), "owner_uid": shot.owner_uid})


func _update_star_shot(shot: Shot, dt: float) -> void:
	var previous = shot.pos
	shot.pos += shot.dir * shot.speed * dt * PROJECTILE_SPEED_SCALE
	_apply_torch_pass(shot, previous)
	var bounds = Rect2(Geo.BOARD_X-45,Geo.BOARD_Y-65,Geo.RETREAT_MAX_X-Geo.BOARD_X+90,Geo.BOARD_H+130)
	if not bounds.has_point(shot.pos):
		if shot.seek:
			var next = nearest_zombies(shot.pos,1)
			if not next.is_empty():
				shot.kind = "homing"
				shot.target = next[0]
				shot.row = next[0].row
				shot.speed = 340.0
				shot.damage *= shot.seek_factor
				shot.base_damage *= shot.seek_factor
				shot.seek = false
				shot.retarget = 0
				return
		elif bool(shot.payload.get("return_once",false)) and not bool(shot.payload.get("returned",false)):
			shot.payload["returned"] = true
			shot.dir = -shot.dir
			shot.pos = Vector2(clampf(shot.pos.x,bounds.position.x+1,bounds.end.x-1),clampf(shot.pos.y,bounds.position.y+1,bounds.end.y-1))
			return
		shot.dead = true
		return
	var victim: Zombie = null
	var distance := INF
	var at: Vector2 = shot.pos
	var guest_bounds := Rect2(at - Vector2(28.001, 14.001), Vector2(56.002, 80.002))
	for z: Zombie in _projectile_guests(guest_bounds):
		var gap := absf(z.pos.x - at.x)
		if gap > 28.0 or absf(z.pos.y - 26.0 - at.y) > 40.0:
			continue
		if not enemy_target(z) or shot.hit_ids.has(z):
			continue
		if gap < distance or (gap == distance and victim != null \
				and _projectile_order.get(z, 0) < _projectile_order.get(victim, 0)):
			distance = gap
			victim = z
	if victim == null:
		return
	shot.damage=_shot_damage(shot)*_torch_hit_factor(shot)
	shot.hit_ids.append(victim);shot.torch_hit_count+=1
	shot.dead=shot.torch_pierce_tier<=0 or shot.torch_hit_count>shot.pierce_left
	_star_impact(shot, victim)
	spark(shot.pos, Color("#ffcf7a") if shot.fire else Color("#ffe08a"), 5)


## 灯焰落身的那一下：聚照按「这一轮第几道撞同一名」加钱，重灯把小型推回半格，
## 满城的灯焰在落点留一秒余光，让后面经过的友军射弹被点亮。
func _star_impact(shot: Shot, victim: Zombie) -> void:
	var damage = shot.damage
	if shot.converge > 0.0 and not shot.counted and not shot.volley.is_empty():
		var hits: Dictionary = shot.volley.get("hits", {})
		var key = victim.get_instance_id()
		var seen = int(hits.get(key, 0)) + 1
		hits[key] = seen
		shot.counted = true
		if seen >= 2:
			damage *= 1.0 + shot.converge
	var dealt = damage_zombie(victim,damage,false,false,String(shot.src),"",false,shot.kind,shot.owner_uid,false,shot.pierce_left>0)
	if not victim.alive() and shot.owner_uid != "":
		for plant in plants:
			if plant.uid!=shot.owner_uid or plant.dead:continue
			if plant.tier(1)>=3:
				if time>=plant.star_morale_until:plant.star_morale_stacks=0
				if plant.star_morale_stacks<5:
					plant.star_morale_stacks+=1;plant.star_morale_until=time+5.0
			if plant.tier(2)>=3:
				if time>=plant.star_speed_until:plant.star_speed_stacks=0
				if plant.star_speed_stacks<5:
					plant.star_speed_stacks+=1;plant.star_speed_until=time+5.0
			break
	# 灯轮（2-3）：重灯多推 0.3 格，走公共位移账本，同一名 3 秒一次
	if shot.heavy and shot.heavy_knock > 0.0 and victim.alive() \
			and not victim.is_large() and time >= float(victim.heavy_until):
		victim.heavy_until = time + shot.heavy_knock_icd
		if move_zombie(victim, shot.heavy_knock) > 0.0:
			ring(Vector2(victim.pos.x, victim.pos.y + 6.0),
				Color(0.98, 0.82, 0.44, 0.55), 26.0, 0.4)
	var p: Dictionary = shot.payload
	var radius = float(p.get("glow_r", 0.0))
	if radius > 0.0 and dealt > 0.0:
		add_ground("glow", Vector2(victim.pos.x, victim.pos.y - 26.0), radius,
			float(p.get("glow_life", 0.0)), 0.0, 1.0, 0.0, 0.0, String(shot.src),
			{"buff": float(p.get("glow_buff", 0.0))})
	apply_shot_statuses(victim, shot)
	apply_shot_blast(shot, victim)


# ── 伤害与死亡 ──────────────────────────────────────────────────────────────
func _damage_from_plant_for_recap(plant: Plant, guest: Zombie, amount: float, key := "") -> void:
	damage_zombie(guest, amount, false, false, plant.type, key, false, "", "", false,
		false, false, false, plant.uid)


func _repel_for_recap(guest: Zombie, uid: String, ash := false) -> void:
	if not _desktop_rules:
		kill_zombie(guest, true, ash)
		return
	var before := maxf(0.0, guest.hp) + maxf(0.0, guest.armor)
	kill_zombie(guest, true, ash, uid)
	if not guest.alive():
		var remaining := maxf(0.0, guest.hp) + maxf(0.0, guest.armor) if guest.revive_at >= 0.0 else 0.0
		record_recap_damage(uid, before - remaining)


func damage_zombie(z: Zombie, amount: float, silent: bool = false,
		pierce_armor: bool = false, source: String = "", event_key: String = "",
		parallel_armor: bool = false, delivery: String = "", owner_uid: String = "", true_sight: bool = false,
		penetrating: bool = false, wish_attribution_only: bool = false, allow_charmed: bool = false,
		recap_owner_uid: String = "") -> float:
	if z == null or not z.alive() or (not allow_charmed and z.charmed_until > time):
		return 0.0
	var was_linked := z.fox_linked and z.charmed_until <= time
	var attack_type := V072.primary(source,event_key,delivery)
	var split := (z.armor_type in EXTERNAL_ARMOR or bool(z.def.get("projectile_shield",false))) and (attack_type==8 or (attack_type==1 and (penetrating or pierce_armor)))
	amount*=v072.vulnerability(z,attack_type)
	var before:float=maxf(0,z.hp)+maxf(0,z.armor)
	# Delayed damage can credit a source while keeping its original airborne and reveal rules.
	var attack_owner := "" if wish_attribution_only else owner_uid
	var credit := owner_uid if recap_owner_uid.is_empty() else recap_owner_uid
	var dealt:=_damage_zombie_impl(z,amount,silent,pierce_armor,source,event_key,parallel_armor or split,delivery,attack_owner,true_sight,split,credit)
	if z.boss_role == "body":
		record_wish_damage(owner_uid, dealt)
		record_recap_damage(credit, dealt)
		if was_linked and event_key != "fox_link":
			fox.relay_damage(z, dealt, event_key)
	else:
		var actual := maxf(0.0, before - maxf(0, z.hp) - maxf(0, z.armor))
		record_wish_damage(owner_uid, actual)
		if z.boss_role.is_empty():
			record_recap_damage(credit, actual)
		if was_linked and event_key != "fox_link":
			fox.relay_damage(z, actual, event_key)
		if vital_numbers.mode != "off":
			vital_numbers.record(z.uid, z.pos, actual, false, silent, float(z.def.get("sprite_h",100)))
	if dealt>0.0:v072.observe(z,attack_type)
	return dealt

func record_recap_damage(uid: String, amount: float) -> void:
	if _desktop_rules and not uid.is_empty() and amount > 0.0:
		recap.damage(uid, amount)


func _damage_zombie_impl(z: Zombie, amount: float, silent: bool = false,
		pierce_armor: bool = false, source: String = "", event_key: String = "",
		parallel_armor: bool = false, delivery: String = "", owner_uid: String = "", true_sight: bool = false,
		split: bool = false, recap_owner_uid: String = "") -> float:
	if z == null or not z.alive():
		return 0.0
	if source=="sky-mortar" and delivery=="homing":event_key="mortar_soul"
	if _guest_airborne(z) and not _owner_air(owner_uid) and (delivery in ["pea","star","drift"] or (delivery=="" and source in ["bell","censer","lion","dragon","reed-chime","torch"])):
		return 0.0
	if source in ["ember-cicada", "ultimate-ember"]:
		var reveal_uid := recap_owner_uid if owner_uid.is_empty() else owner_uid
		if reveal_uid != "":
			for owner in plants:
				if owner.uid == reveal_uid:
					if source == "ultimate-ember":
						_apply_ember_reveal(z, 4, owner.ultimate_power, owner.uid)
					else:
						z.revealed_tier = maxi(z.revealed_tier, owner.tier(3))
					break
	if not true_sight and amount > 0.0 and z.revealed_tier == 0 and not z.eating and z.def.has("miss_chance") and not _guest_exposed(z) and rng.randf() < float(z.def.miss_chance):
		ring(z.pos + Vector2(0, -25), Color("#7dada5"), 22.0, 0.24)
		return 0.0
	if not true_sight and z.revealed_tier == 0 and bool(z.def.get("ash_immune", false)) and not _guest_exposed(z) and (source in ["bomb", "mushroom", "kelp", "squash", "ruin-cap"]
			or event_key.begins_with("ash_")):
		return 0.0
	if z.boss_role=="body":
		z.hurt=0.08
		if boss==null:return 0.0
		var previous=String(boss.damage_token)
		if previous!="" and event_key!="":boss.damage_token=previous+":"+event_key
		var dealt_boss=float(boss.damage(z,amount,source,silent))
		if dealt_boss>0:last_guest_damage_at=time
		boss.damage_token=previous
		return dealt_boss
	if not silent and amount >= 8.0:
		# 打在本体上和打在护具上是两种声音：护具还带着自己的材质
		sfx("hit", {"armor": String(z.armor_type), "armor_left": z.armor,
			"heavy": amount >= 40.0})
		if z.armor <= 0.0 and float(z.get_meta("armor_was", 0.0)) > 0.0:
			sfx("armor_break", {"armor": String(z.armor_type)})
	z.set_meta("armor_was", z.armor)
	var damage = amount
	var dawn_damage := event_key == "percent:dawn"
	if z.type=="lantern-judge" and not z.phase_switched and not silent and amount>=80 and time>=z.silence_until:
		z.phase_switched=true
		z.guest_action_at=time
		damage-=40
		ring(z.pos+Vector2(0,-28),Color("#eeb17b"),34,.38)
	if not dawn_damage:
		if z.scene_route_active or (not z.carrier_uid.is_empty() and guest_uid(z.carrier_uid)!=null and guest_uid(z.carrier_uid).scene_route_active): damage *= chapter.route_damage_multiplier()
		damage *= chapter.market_ward_multiplier(z)
		if z.type == "phaseguard":
			var resisted = delivery != "" if z.phase_form == 0 else delivery == "lob"
			damage *= 0.5 if resisted else 1.2
	if bool(z.def.get("projectile_shield", false)) or z.armor_type=="shield":
		pierce_armor = delivery not in ["pea", "star", "drift", "homing"]
	if split:pierce_armor=false
	var vulnerability := 0.0 if dawn_damage else guest_vulnerability(z) - 1.0
	if not dawn_damage:
		damage *= 1.0 + vulnerability
		damage = quantized_damage(z.damage_carry, source + ":" + event_key, damage, silent)
	var dealt = 0.0
	var defer_break := false
	if not pierce_armor and z.armor > 0.0:
		var body_factor := 1.0 + vulnerability
		var armor_factor := guest_vulnerability(z,true) / body_factor
		var absorbed = minf(z.armor, roundf(damage * armor_factor))
		var before := float(z.armor)
		z.armor -= absorbed
		_armor_hit_stop(z, before)
		if not parallel_armor:
			damage = maxf(0.0, roundf(damage - absorbed / armor_factor))
		dealt += absorbed
		if z.armor <= 0.0:
			z.armor = 0.0
			defer_break=split
			if not defer_break:break_armor(z, recap_owner_uid)
	if dealt>0.0 or damage>0.0:last_guest_damage_at=time
	if damage > 0.0 and z.alive():
		z.hp -= damage
		dealt += damage
	if defer_break and z.hp>0:break_armor(z, recap_owner_uid)
	if z.type=="gong-imp" and not z.phase_switched and z.hp>0 and z.hp<=z.max_hp*.5 and time>=z.silence_until:
		z.phase_switched=true
		z.guest_action_at=time
		ring(z.pos,Color("#e6a766"),27,.38)
	if z.type == "phaseguard" and not z.phase_switched and z.hp > 0.0 and z.hp <= z.max_hp * 0.5:
		z.phase_switched = true
		z.phase_form = 1 - z.phase_form
		z.guest_action_at = time
		ring(z.pos, Color("#d0b68c"), 32.0, 0.45)
	z.hurt = 0.14
	if source != "" and dealt > 0.0:
		damage_by_type[source] = float(damage_by_type.get(source, 0.0)) + dealt
	if dealt > 0.0 and z.def.has("hurt_speed"):
		z.speed = float(z.def.hurt_speed)
	if z.hp <= 0.0:
		var ash_damage:=source in ["bomb","mushroom","kelp","squash","ruin-cap"] or event_key.begins_with("ash_")
		kill_zombie(z, event_key != "incense_primary", ash_damage, recap_owner_uid)
		if source in ["ember-cicada", "ultimate-ember"] and z.revive_at < 0.0:
			_ember_reclaim(recap_owner_uid if (source == "ultimate-ember" and owner_uid.is_empty()) else owner_uid)
	return dealt


func break_armor(z: Zombie, recap_owner_uid: String = "") -> void:
	if z.type in ["sky-wick", "sky-ferry"]:_land_sky_wick(z, true, recap_owner_uid)
	if z.type=="oar-barge":_sink_barge(z)
	if z.max_armor > 0.0:
		request_hit_stop(0.095)
	sfx("shell")
	if z.type == "reedboat":
		z.raft_sink_t = 0.52 if z.water_entered else 0.0
		if z.raft_sink_t > 0.0:
			ring(z.pos + Vector2(0, 22), Color("#8cbdc0"), 33.0, 0.55)
	var colors = {
		"shield": Color("#a88b61"), "raft": Color("#a18d65"),
		"paper": Color("#efe6cf"), "sedan": Color("#c77a55"), "straw": Color("#d7b26a"),
		"stonehat": Color("#a8a69a"), "urn": Color("#b07a4e"), "mask": Color("#7d858a"),
		"charm": Color("#e5d6a4"),
	}
	var color: Color = colors.get(z.armor_type, Color("#efe6cf"))
	for i in 10:
		add_particle({
			"x": z.pos.x + rng.randf_range(-14, 14),
			"y": z.pos.y - 24.0 - rng.randf() * 22.0,
			"vx": rng.randf_range(-70, 70), "vy": -40.0 - rng.randf() * 100.0,
			"life": 0.55, "max": 0.75, "size": 3.0 + rng.randf() * 5.0,
			"color": color,
			"kind": "shard" if z.armor_type in ["paper", "charm"] else "circle",
		})
	if z.def.has("split") and not z.split_done:
		z.split_done = true
		var split: Dictionary = z.def["split"]
		var count = int(split["count"])
		for i in count:
			pending_spawns.append({
				"type": split["type"], "row": z.row,
				"x": z.pos.x + (i - (count - 1) * 0.5) * 20.0,
				"hp_factor": float(split["hp"]), "wave_no": z.wave_no, "sedan_split": true,
			})
		if z.sedan_has_bride:
			pending_spawns.append({"type": "bride", "row": z.row,
				"x": z.pos.x + 23.0, "hp_factor": 1.0, "wave_no": z.wave_no, "sedan_split": true})
		float_text(z.pos + Vector2(0, -76), "轿子散了！", Color("#ffd0a0"), 17, 1.4)
		shake = maxf(shake, 6.0)
		kill_zombie(z, true, false, recap_owner_uid)
		z.death_dur = 0.22
	if z.max_armor > 0.0:
		if not recap_owner_uid.is_empty():
			for p in plants:
				if not p.dead and p.uid == recap_owner_uid and p.type == "ultimate-ember":
					_ember_reclaim(recap_owner_uid)
					break
		if z.revealed_tier >= 4 and not z.ember_shattered:
			z.ember_shattered = true
			var owner: Plant = null
			for p in plants:
				if not p.dead and p.uid == z.revealed_owner_uid and p.type == "ultimate-ember":
					owner = p
					break
			if owner == null:
				for p in plants:
					if not p.dead and p.type == "ultimate-ember":
						owner = p
						break
			var mult := owner.damage_multiplier() if owner != null else 1.0
			var owner_id := owner.uid if owner != null else z.revealed_owner_uid
			var shatter := minf(900.0, 200.0 + z.max_armor * 0.25) * mult
			for other in zombies.duplicate():
				if enemy_target(other) and other.pos.distance_to(z.pos) <= Geo.CELL_W:
					damage_zombie(other, shatter, false, false, "ultimate-ember", "ember_shatter", false, "area", owner_id, true)
			magic_effect("ember-shatter", z.pos, 130.0, 0.55)


func kill_zombie(z: Zombie, spread_incense: bool = true, ash_damage: bool = false, recap_owner_uid: String = "") -> void:
	if not z.alive():
		return
	if z.type == "sky-ferry": _release_passenger(z, true, recap_owner_uid)
	if not z.carrier_uid.is_empty():
		var carrier := guest_uid(z.carrier_uid)
		if carrier != null: carrier.passenger_uid = ""
		z.carrier_uid = ""
	if z.type == "incense-thief" and z.stolen_incense > 0:
		_spawn_stolen_incense(z)
	if z.boss_role=="body":
		# Instant capture/execute cannot remove a shared-health boss.
		return
	if z.boss_role!="":
		if boss!=null:boss.break_prop(z)
		return
	fox.clear_link(z)
	z.charmed_until = -10.0
	z.charmed_owner_uid = ""
	if z.type == "returner" and not z.revived and not ash_damage:
		z.hp = 0.0
		z.dying = true
		if _updating_shots:
			_projectile_corpses.append(z)
		z.eating = false
		z.revive_at = time + 1.0
		z.guest_action_at = time
		ring(z.pos, Color("#a3743d"), 27.0, 0.4)
		return
	shore.bridge_wood(z)
	z.dying = not ash_damage
	if _updating_shots and z.dying:
		_projectile_corpses.append(z)
	z.dead = ash_damage
	z.death_t = 0.0
	if ash_damage:
		spark(z.pos+Vector2(0,-24),Color("#b9a78a"),14,1.2)
	z.hp = 0.0
	z.eating = false
	if spread_incense:
		spread_marks_on_death(z, {z.get_instance_id(): true}, 0)
	z.stun_t = 0.0
	z.breached = true
	sfx("zombie_die")
	kills += 1
	if _desktop_rules and not recap_owner_uid.is_empty():
		recap.repel(recap_owner_uid)
	vital_numbers.defeated(z.pos)
	_on_guest_defeated(z.row)
	sfx("kill")
	var colors = {
		"mountain": Color("#5a4030"), "paper": Color("#efe6cf"),
		"mourner": Color("#d8d2c4"), "sedan": Color("#a83a2e"),
		"tongue": Color("#87a87d"), "straw": Color("#c9a45e"),
		"stonehat": Color("#9a978b"), "bucket": Color("#8f999b"),
		"vault": Color("#a98252"), "artisan": Color("#e8ddc1"),
		"ironjudge": Color("#6f7679"),
	}
	var color: Color = colors.get(z.type, Color("#9fb3a2"))
	for i in 10:
		add_particle({
			"x": z.pos.x + rng.randf_range(-13, 13),
			"y": z.pos.y - 10.0 - rng.randf() * 30.0,
			"vx": rng.randf_range(-70, 70), "vy": -30.0 - rng.randf() * 120.0,
			"life": 0.5 + rng.randf() * 0.4, "max": 0.9,
			"size": 3.0 + rng.randf() * 4.0, "color": color, "kind": "shard",
		})
	if bool(z.def.get("large", false)):
		shake = maxf(shake, 5.0)
	if tutorial != null and String(tutorial["step"]) == "battle" and tutorial["zombie"] == z:
		tutorial["step"] = "finishing"
		tutorial["done_t"] = 0.9
		float_text(z.pos + Vector2(0, -58), "干得漂亮", Color("#ffe1a1"), 22, 1.4)


# ── 门神与太阳 ──────────────────────────────────────────────────────────────
func update_mowers(dt: float) -> void:
	for mower in mowers:
		if not bool(mower["active"]):
			continue
		mower["x"] = float(mower["x"]) + 640.0 * dt
		for z in zombies:
			if enemy_target(z) and z.boss_role!="body" and z.row == int(mower["row"]) \
					and absf(z.pos.x - float(mower["x"])) < 56.0:
				kill_zombie(z)
		if float(mower["x"]) > 1360.0:
			mower["active"] = false


func restore_mowers() -> void:
	if factor("unguarded")>0:return
	for mower in mowers:
		mower["ready"] = true
		mower["active"] = false
		mower["triggered"] = false
		mower["x"] = Geo.MOWER_X

func used_guardians() -> int:
	var used:=0
	for guardian in mowers:
		if bool(guardian.get("triggered",false)) or (not bool(guardian.ready) and not bool(guardian.get("absent",false))):used+=1
	return used


func update_orbs(dt: float) -> void:
	for orb in orbs:
		if bool(orb["dead"]):
			continue
		if bool(orb.get("lantern_bead", false)):
			orb.auto_t = float(orb.auto_t) + dt
			var lift := clampf(float(orb.auto_t) / 0.5, 0.0, 1.0)
			orb.y = float(orb.target_y) - sin(lift * PI * 0.5) * 42.0
			if lift >= 1.0:
				collect_orb(orb)
			continue
		if not bool(orb["landed"]):
			orb["y"] = float(orb["y"]) + 130.0 * dt
			if float(orb["y"]) >= float(orb["target_y"]):
				orb["y"] = float(orb["target_y"])
				orb["landed"] = true
			continue
		orb["life"] = float(orb["life"]) - dt
		# 教学关的香火不设时限，也不能被自动拾取（v0.2.4 曾在这里把 life 改回 10 卡死教学）。
		if auto_collect and tutorial == null:
			orb["auto_t"] = float(orb["auto_t"]) + dt
			if float(orb["auto_t"]) >= collect_delay:
				collect_orb(orb)
				continue
		if float(orb["life"]) <= 0.0:
			orb["dead"] = true


func collect_orb(orb: Dictionary) -> void:
	if bool(orb["dead"]):
		return
	orb["dead"] = true
	var received := gain_incense(int(orb["value"]))
	float_text(Vector2(float(orb["x"]), float(orb["y"]) - 12.0),
		"+%d" % received, Color("#ffd98a"), 18, 0.9)
	spark(Vector2(float(orb["x"]), float(orb["y"])), Color("#ffcf7a"), 6)
	sfx("collect")
	if tutorial != null and String(tutorial["step"]) == "collect" and tutorial["orb"] == orb:
		tutorial["step"] = "plant"
		tutorial["orb"] = {}
	elif tutorial != null and tutorial_lesson == 4 and tutorial_step() == "wish" and is_same(tutorial.orb, orb):
		tutorial.step = "evolve"
		tutorial.orb = {}


func pick_orb(at: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for orb in orbs:
		if bool(orb["dead"]):
			continue
		var center := Geo.to_screen(Vector2(float(orb["x"]), float(orb["y"])))
		var radius := 94.0 if orb.get("tutorial", false) else 44.0
		var d := center.distance_to(at)
		if d <= radius and d < best_d:
			best_d = d
			best = orb
	return best


func update_particles(dt: float) -> void:
	for p in particles:
		if String(p["kind"]) in ["ring", "bomb_blast", "plant_action", "shovel_lift", "capstone_seal", "magic", "reed_beam", "relay_collect", "barge_sink", "theft"]:
			p["life"] = float(p["life"]) - dt
			continue
		if String(p["kind"]) != "gust_trail":
			p["vy"] = float(p["vy"]) + (260.0 if String(p["kind"]) == "shard" else 180.0) * dt
		p["x"] = float(p["x"]) + float(p["vx"]) * dt
		p["y"] = float(p["y"]) + float(p["vy"]) * dt
		p["life"] = float(p["life"]) - dt
	for f in floaters:
		f["y"] = float(f["y"]) - 26.0 * dt
		f["life"] = float(f["life"]) - dt


func auto_collect_enabled() -> bool:
	return auto_collect


# ── 训练场 ──────────────────────────────────────────────────────────────────
func grant_training_wish() -> void:
	if not training:
		return
	for plant in plants:
		if plant.wish_unlocked():
			plant.wish_a1 += 100


func summon_training(type: String, count: int, lane: int) -> void:
	if not training:
		return
	var def: Dictionary = Content.ZOMBIES.get(type, Content.ZOMBIES["ghost"])
	for i in count:
		var row = clampi(lane, 0, rows - 1) if lane >= 0 else rng.randi_range(0, rows - 1)
		spawn_zombie(String(def.get("id", type)), row,
			{"x": Geo.BOARD_X + Geo.BOARD_W + rng.randf() * Geo.SPAWN_BUFFER})
	floaters.append({
		"x": Geo.VIEW.x * 0.5, "y": 300.0,
		"text": "召来 %s ×%d" % [String(def["name"]), count],
		"color": Color("#ffd0a0"), "life": 1.6, "max": 1.6, "size": 20,
	})
	sfx("wave")


func clear_plants() -> void:
	if not training:
		return
	for plant in plants.duplicate():
		kill_plant(plant, true)
	plants.clear()
	lilies.clear()
	for r in rows:
		for c in Geo.COLS:
			cells[r][c] = null
	floaters.append({
		"x": Geo.VIEW.x * 0.5, "y": 310.0, "text": "草木已清空",
		"color": Color("#ffe1a1"), "life": 1.6, "max": 1.6, "size": 20,
	})
	sfx("explode")


func kill_all_zombies() -> int:
	var count = 0
	if boss!=null and boss.alive():
		boss.damage_token="";boss.damage(null,boss.max_hp*2)
		return 1
	for z in zombies:
		if z.alive():
			kill_zombie(z)
			count += 1
	return count


# ── 教学关 ──────────────────────────────────────────────────────────────────
const TUTORIAL_PLANT_CELLS := {
	"lantern": Vector2i(1, 0), "wall": Vector2i(4, 1),
	"shooter": Vector2i(2, 1), "lobber": Vector2i(1, 1),
	"censer": Vector2i(4, 2), "umbrella": Vector2i(3, 3),
	"bomb": Vector2i(6, 0), "cat": Vector2i(2, 2), "torch": Vector2i(3, 1),
}


func tutorial_planting_cell() -> Vector2i:
	if tutorial_lesson != 2 or tutorial == null:
		return Vector2i(-1, -1)
	return TUTORIAL_PLANT_CELLS.get(tutorial_step(), Vector2i(-1, -1))


func start_tutorial(lesson: int = 1) -> void:
	tutorial_lesson = clampi(lesson, 1, 4 if _desktop_rules else 3)
	level = {
		"id": 0, "day": 1, "day_name": "第一天", "day_sub": "夜市街",
		"map": "street", "rows": 5, "water_rows": [], "object_cells": [],
		"name": "新手教程", "tag": "第 %d 课" % tutorial_lesson, "threat": 1.0,
		"start_sun": 300, "waves": [],
	}
	level_id = 0
	rows = 5
	difficulty = "easy"
	count_mul = 1.0
	hp_mul = 1.0
	training = false
	no_cooldown = false
	tutorial = {
		"lesson": tutorial_lesson,
		"step": "collect", "orb": {}, "lantern": null, "shooter": null, "wall": null,
		"zombie": null, "battle_t": 0.0, "done_t": 0.0, "t": 0.0, "row": 2,
		"demo": "", "demo_next": "", "show_t": 0.0, "demo_guests": [],
		"tasks": {"almanac": false, "cheat": false, "speed": false},
	}
	match tutorial_lesson:
		2:
			_tutorial_start_plants()
		3:
			_tutorial_start_housekeeping()
		4:
			_tutorial_start_ultimate()
		_:
			_tutorial_start_street()


## 第一课：收香火、请签筒、升阶、请石磨，然后放一只恶客进来。
func _tutorial_start_street() -> void:
	# 300 = 签筒 100 + 升阶 100 + 石磨 50，再留一点余量给手滑的玩家
	level["start_sun"] = 300
	_reset(["shooter", "wall"])
	var lantern = place_free("lantern", 0, 2)
	if lantern != null:
		lantern.tutorial_idle = true
	var orb = {
		"x": (lantern.pos.x if lantern != null else 400.0) + 78.0,
		"y": (lantern.pos.y if lantern != null else 460.0) - 56.0,
		"target_y": (lantern.pos.y if lantern != null else 460.0) - 12.0,
		"landed": false, "life": 999999.0, "value": 25,
		"phase": 0.0, "dead": false, "auto_t": 0.0, "tutorial": true,
	}
	# v0.2.4 在落地时统一把 life 改成 10，教学香火因此会过期；本作教学香火不设时限。
	orbs.append(orb)
	tutorial["orb"] = orb
	tutorial["lantern"] = lantern


func _tutorial_start_plants() -> void:
	level["start_sun"] = 1400
	_reset(TUTORIAL_PLANT_CELLS.keys())
	tutorial["step"] = "lantern"


## 第三课：不教打法，教摊外的几件事——图鉴、作弊菜单、倍速、难度。
## 场上留一株签筒和两只走得很慢的恶客，让倍速切起来看得见变化。
func _tutorial_start_housekeeping() -> void:
	level["start_sun"] = 800
	_reset(["shooter", "wall"])
	tutorial["step"] = "tasks"
	var keeper = place_free("shooter", 0, 2)
	if keeper != null:
		keeper.tutorial_idle = true
	for row in [1, 3]:
		var z = spawn_zombie("ghost", row, {"x": Geo.BOARD_X + Geo.BOARD_W - 30.0})
		if z == null:
			continue
		z.hp = 99999.0
		z.max_hp = 99999.0
		# 走完整条街要十三分钟，玩家在教程里怎么磨蹭都不会被它攻破。
		z.speed = 2.0


func _tutorial_start_ultimate() -> void:
	level.start_sun = 22000
	_reset(["lantern"])
	tutorial.step = "wish"
	auto_collect = false
	natural_timer = 999999.0
	for route in range(1, 4):
		var lantern := place_free("lantern", 2, route)
		lantern.upgrades[route] = 3
		lantern.tutorial_idle = route != 2
		if route == 2:
			tutorial.lantern = lantern
			lantern.wish_a2 = UltimateRules.MIN_PLANT_WISH - 1
	refresh_plant_buffs()
	var keeper: Plant = tutorial.lantern
	keeper.wish_incense_carry = UltimateRules.INCENSE_PER_WISH - lantern_value(keeper)
	keeper.timer = lantern_interval(keeper) - 2.5


func spawn_tutorial_zombie() -> void:
	if tutorial == null:
		return
	var shooter: Plant = tutorial["shooter"]
	var row = shooter.row if shooter != null else 2
	var base_x = shooter.pos.x if shooter != null else Geo.BOARD_X + 300.0
	var x = minf(Geo.BOARD_X + Geo.BOARD_W - 12.0, maxf(1000.0, base_x + 260.0))
	var z = spawn_zombie("ghost", row, {"x": x})
	if z == null:
		return
	z.hp = 120.0
	z.max_hp = 120.0
	z.speed = 14.0
	tutorial["zombie"] = z
	banner = {"text": "恶客上门 · 看签筒出手", "t": 2.2, "max": 2.2}


func _tutorial_guest(type: String, row: int, x: float, hp: float, moving_speed: float = 0.0) -> Zombie:
	var guest := spawn_zombie(type, row, {"x": x})
	guest.hp = hp
	guest.max_hp = hp
	guest.speed = moving_speed
	tutorial.demo_guests.append(guest)
	return guest


func _show_tutorial_plant(plant: Plant) -> void:
	var order := TUTORIAL_PLANT_CELLS.keys()
	var lesson_index := order.find(plant.type)
	tutorial.demo_next = order[lesson_index + 1] if lesson_index + 1 < order.size() else "done"
	tutorial.demo = plant.type
	tutorial.step = "show"
	var wait := 3.0
	match plant.type:
		"lantern":
			plant.timer = float(plant.def.produce.interval) - 0.3
			_tutorial_guest("ghost", 0, cell_pos(6, 0).x, 160.0)
			wait = 2.4
		"wall":
			_tutorial_guest("straw", plant.row, plant.pos.x + 42.0, 160.0, 18.0)
		"shooter":
			_tutorial_guest("shieldguard", plant.row, cell_pos(6, plant.row).x, 180.0)
			wait = 4.6
		"lobber":
			wait = 6.1
		"censer":
			_tutorial_guest("ghost", plant.row, plant.pos.x + 75.0, 100.0)
			_tutorial_guest("straw", plant.row, plant.pos.x + 117.0, 100.0)
			_tutorial_guest("tongue", plant.row + 1, plant.pos.x + 60.0, 100.0)
		"umbrella":
			_tutorial_guest("tongue", plant.row, plant.pos.x + 42.0, 150.0, 10.0)
		"bomb":
			wait = 3.6
		"cat":
			_tutorial_guest("flinch", 3, cell_pos(5, 3).x, 140.0)
			wait = 3.6
		"torch":
			_tutorial_guest("stonehat", plant.row, cell_pos(6, plant.row).x, 140.0)
			wait = 4.0
	tutorial.show_t = wait


func _finish_tutorial_plant_demo() -> void:
	var next := String(tutorial.demo_next)
	# 抛弹接着攻击射弹步骤留下的同一位持牌鬼，让玩家看清盾牌与本体的差别。
	if next != "lobber":
		for guest: Zombie in tutorial.demo_guests:
			if guest.alive(): guest.dead = true
	if next != "lobber" or not _desktop_rules:
		tutorial.demo_guests.clear()
	if next == "bomb":
		var cell := cell_pos(TUTORIAL_PLANT_CELLS.bomb.x, TUTORIAL_PLANT_CELLS.bomb.y)
		_tutorial_guest("ghost", 0, cell.x - 72.0, 100.0)
		_tutorial_guest("tongue", 0, cell.x + 10.0, 100.0)
		_tutorial_guest("straw", 0, cell.x + 88.0, 100.0)
	tutorial.step = next


func advance_tutorial_plant_demo() -> bool:
	if not _desktop_rules or tutorial == null or tutorial_lesson != 2 or tutorial_step() != "show":
		return false
	if tutorial.demo == "bomb":
		var cell: Vector2i = TUTORIAL_PLANT_CELLS.bomb
		kill_plant(main_plant_at(cell.x, cell.y), true)
	_finish_tutorial_plant_demo()
	return true


func update_tutorial(dt: float) -> void:
	tutorial["t"] = float(tutorial["t"]) + dt
	var lesson = int(tutorial.get("lesson", 1))
	var step = String(tutorial["step"])
	if lesson == 1:
		_tutorial_fix()
	if step == "battle" and float(tutorial["battle_t"]) > 0.0:
		tutorial["battle_t"] = float(tutorial["battle_t"]) - dt
		if float(tutorial["battle_t"]) <= 0.0:
			spawn_tutorial_zombie()
	if lesson == 2 and step == "show":
		tutorial.show_t = float(tutorial.show_t) - dt
		if float(tutorial.show_t) <= 0.0:
			_finish_tutorial_plant_demo()
	if lesson == 3 and step == "tasks" and _tutorial_tasks_done():
		# 留一点时间让最后一条"记住了"的浮字落地，再进结算。
		tutorial["done_t"] = float(tutorial["done_t"]) + dt
		if float(tutorial["done_t"]) >= 1.2:
			tutorial["step"] = "done"
	if step == "finishing":
		tutorial["done_t"] = float(tutorial["done_t"]) - dt
		if float(tutorial["done_t"]) <= 0.0:
			tutorial["step"] = "done"


## 第三课记录门道考、作弊菜单和战斗速度。
func tutorial_task(id: String) -> void:
	if tutorial == null or int(tutorial.get("lesson", 1)) != 3:
		return
	if String(tutorial["step"]) != "tasks":
		return
	var tasks: Dictionary = tutorial["tasks"]
	if not tasks.has(id) or bool(tasks[id]):
		return
	tasks[id] = true
	sfx("click")
	float_text(Vector2(Geo.BOARD_X + Geo.BOARD_W * 0.5, 300.0), "这一件记住了", Color("#ffe1a1"), 20, 1.4)


func _tutorial_tasks_done() -> bool:
	var tasks: Dictionary = tutorial["tasks"]
	for key in tasks.keys():
		if not bool(tasks[key]):
			return false
	return true


## 旧版第六步是"看完图鉴才结束"。现在图鉴挪到第三课，这里只当作一项任务记下。
func finish_tutorial_almanac() -> void:
	tutorial_task("almanac")


func tutorial_step() -> String:
	return String(tutorial["step"]) if tutorial != null else ""


## 教学容错：目标株没了（被吃、被别的机制弄死）就退回还能继续的那一步，并把香火补够。
## 铲子那一侧已经在 shovel_at 里挡掉了，这里兜住剩下的所有情况。
func _tutorial_fix() -> void:
	var step = String(tutorial["step"])
	var shooter: Plant = tutorial["shooter"]
	var gone = shooter == null or shooter.dead
	if step in ["upgrade", "wall"] and gone:
		tutorial["shooter"] = null
		tutorial["step"] = "plant"
		# 补够"签筒 + 升一级 + 石磨"三样，退回上一步不该反而买不起后面的课
		var need = float(Content.PLANTS["shooter"]["cost"]) \
			+ float(Upgrades.tier_cost("shooter", 1, 1)) \
			+ float(Content.PLANTS["wall"]["cost"])
		sun = maxf(sun, need)
		float_text(Vector2(Geo.BOARD_X + 260.0, 320.0), "再来一次：先种下签筒",
			Color("#ffe1a1"), 18)
	elif step == "battle" and gone:
		# 已经开打了就没有再等的道理：直接在后排补一株免费的签筒
		for col in [2, 1, 3, 4]:
			var fresh = place_free("shooter", col, int(tutorial["row"]))
			if fresh != null:
				tutorial["shooter"] = fresh
				float_text(fresh.pos + Vector2(0, -74), "补一株签筒", Color("#ffe1a1"), 17)
				break


# ── 快照（存档）──────────────────────────────────────────────────────────────
func serialize(capture_units := false) -> Dictionary:
	var plant_rows: Array = []
	for plant in plants:
		if plant.dead or plant.is_lily:
			continue
		plant_rows.append({
			"type": plant.type, "c": plant.col, "r": plant.row,
			"hp": plant.hp, "shell": plant.shell,
			"up": plant.upgrades.duplicate(), "timer": plant.timer,
			"armed": plant.armed, "arm_t": plant.arm_t,
			"chew_t": plant.chew_t, "chew_max": plant.chew_max,
			"ash": plant.ash, "echoes": plant.echoes.duplicate(true),
			"save_used": plant.save_used, "wish": plant.wish, "wish_t": plant.wish_t,
			"lion_charge": plant.lion_charge, "cheer": plant.cheer,
			"cheer_t": plant.cheer_t, "danced": plant.danced,
			"wish_guard": plant.wish_guard, "chew_prey": plant.chew_prey,
			"state_v040":_unit_fields(plant) if capture_units else pack_unit(plant),
		})
	var lily_rows: Array = []
	for key in lilies:
		var lily: Plant = lilies[key]
		if lily.dead:
			continue
		var lily_row := {"c": lily.col, "r": lily.row, "hp": lily.hp, "ward_spent": lily.ward_spent,
			"ward_until": lily.ward_until, "ward_ready_at": lily.ward_ready_at}
		if _desktop_rules:
			lily_row["uid"] = lily.uid
		lily_rows.append(lily_row)
	var zombie_rows: Array = []
	for z in zombies:
		if z.dead or z.boss_role!="":
			continue
		zombie_rows.append({
			"type": z.type, "r": z.row, "x": z.pos.x, "hp": z.hp,
			"max_hp": z.max_hp, "armor": z.armor, "max_armor": z.max_armor,
			"armor_type": z.armor_type, "armor_name": z.armor_name,
			"speed": z.speed, "slow_t": z.slow_t, "slow": z.slow_amount,
			"vuln_t": z.vuln_t, "vuln": z.vuln, "burn_t": z.burn_t,
			"burn_dps": z.burn_dps, "vaulted": z.vaulted,
			"split_done": z.split_done,
			"cc_immune": z.cc_immune, "cc_log": z.cc_log.duplicate(true),
			"mv_log": z.mv_log.duplicate(true), "stun_t": z.stun_t,
			"reverse_t": z.reverse_t, "reverse_icd": z.reverse_icd,
			"bleed_t": z.bleed_t, "bleed_dps": z.bleed_dps,
			"marks": z.marks.duplicate(true), "punish_until": z.punish_until,
			"ignite_until": z.ignite_until, "lock_until": z.lock_until,
			"nail_walk": z.nail_walk, "suppress_t": z.suppress_t,
			"suppress_until": z.suppress_until, "execute_until": z.execute_until,
			"attach_until": z.attach_until, "bomb_t": z.bomb_t, "bomb_damage": z.bomb_damage,
			"state_v040":_unit_fields(z) if capture_units else pack_unit(z),
		})
	var orb_rows: Array = []
	for orb in orbs:
		if bool(orb["dead"]):
			continue
		orb_rows.append({
			"x": orb["x"], "y": orb["y"], "target_y": orb["target_y"],
			"landed": orb["landed"], "life": orb["life"], "value": orb["value"],
		})
	var mower_rows: Array = []
	for mower in mowers:
		mower_rows.append({"ready": mower["ready"]})
	var cooldowns: Dictionary = {}
	for card in cards:
		cooldowns[card["id"]] = card["cd"]
	var shot_rows: Array=[]
	var volleys: Array=[]
	for shot in shots:
		if shot.dead:continue
		if shot.uid=="":shot.uid="s%d" % shot.get_instance_id()
		var item := _unit_fields(shot) if capture_units else pack_unit(shot)
		var group=-1
		if not shot.volley.is_empty():
			for i in volleys.size():
				if is_same(volleys[i],shot.volley):group=i;break
			if group<0:group=volleys.size();volleys.append(shot.volley)
		item.volley_group=group;shot_rows.append(item)
	var snapshot := {
		"plant_rule_revision":61,"skill_serial":skill_serial,"unique_skill_ready_at":unique_skill_ready_at,"global_silence_until":global_silence_until,
		"chapter_dynamics":chapter.serialize(),
		"shore_dynamics":shore.save(),
		"plant_additions_v070":additions.serialize(),
		"plant_additions_v072":v072.save(),
		"fox_link_serial":fox.link_sequence,"fox_link_pulses":_pack_value(fox_link_pulses),
		"card_discounts":cards.map(func(c):return int(c.get("discount",0))),
		"level_id": level_id, "rows": rows, "time": time, "sun": sun, "last_guest_damage_at":last_guest_damage_at,
		"nightmare_losses":nightmare_losses,"nightmare_failed":nightmare_failed,"incense_window":incense_window.duplicate(true),"curfew_until":curfew_until,
		"wave_index": wave_index, "kills": kills, "plants_lost": plants_lost,
		"difficulty": difficulty, "count_mul": count_mul, "hp_mul": hp_mul,
		"plants": plant_rows, "lilies": lily_rows, "zombies": zombie_rows,
		"orbs": orb_rows, "mowers": mower_rows, "cooldowns": cooldowns,
		"cards": cards.map(func(c): return String(c["id"])),
		"spawn_queue": spawn_queue.duplicate(true),
		"training": training, "no_cooldown": no_cooldown,"no_skill_cooldown":no_skill_cooldown,"nightmare_rules_revision":20261115,
		"island_seed": str(island_seed),
		"cheated": cheated,
		"format":4,"level_snapshot":level.duplicate(true),
		"boss":boss.serialize() if boss!=null else {},
		"rng_state":str(rng.state),"rng_seed":str(rng.seed),
		"grounds":_pack_value(grounds),"damage_by_type":damage_by_type.duplicate(true),
		"wave_peak":wave_peak.duplicate(true),"rows_planted":rows_planted.duplicate(true),
		"lane_breaches":lane_breaches.duplicate(),"bell_death_until":bell_death_until,
		"shots_v040":shot_rows,"pending_spawns":_pack_value(pending_spawns),
		"natural_timer":natural_timer,"orbs_v040":_pack_value(orbs),"mowers_v040":_pack_value(mowers),
		"special_bosses_completed":special_bosses_completed,"wave_time_offset":wave_time_offset,
		"special_rest_until":special_rest_until,"boss_history":boss_history.duplicate(true),
		"ruin_craters": ruin_craters.duplicate(true), "battle_hot": battle_hot,
	}
	if endless_active:
		for key in ENDLESS_FIELDS:
			var value: Variant = get(key)
			snapshot[key] = value.duplicate(true) if value is Array or value is Dictionary else value
		if _desktop_rules:
			snapshot["endless_shop"] = endless_shop.duplicate(true)
	for key in LANTERN_FIELDS:
		snapshot[key] = get(key)
	if _empty_batch_due_at >= 0.0:
		snapshot["empty_batch_due_at"] = _empty_batch_due_at
	if _desktop_rules:
		snapshot["recap"] = recap.save()
	return snapshot


func restore(data: Dictionary) -> void:
	skill_serial=int(data.get("skill_serial",0));unique_skill_ready_at=float(data.get("unique_skill_ready_at",0));global_silence_until=float(data.get("global_silence_until",0))
	var lvl = Content.get_level(int(data.get("level_id", 1)))
	# Existing v0.3 runs keep their saved wave schedule instead of suddenly gaining new waves.
	if data.has("level_snapshot"):
		lvl=Dictionary(data.level_snapshot).duplicate(true)
		# Snapshot already contains the shortened schedule.
		if String(data.get("difficulty",""))=="nightmare" and int(Dictionary(lvl.get("nightmare_factors",{})).get("rush",0))>0:
			var first: float=float(lvl.waves[0].t) if not lvl.get("waves",[]).is_empty() else 0.0
			for wave in lvl.get("waves",[]):wave.t=first+(float(wave.t)-first)/0.75
	elif int(data.get("format",0))<4:
		lvl=lvl.duplicate(true);lvl.waves=Content.build_waves(String(lvl.band),4)
		lvl.wave_groups=4;lvl.boss_id=""
	setup(lvl, data.get("cards", []), String(data.get("difficulty", "easy")))
	fox.link_sequence = int(data.get("fox_link_serial", 0))
	fox_link_pulses = Array(_unpack_value(data.get("fox_link_pulses", [])))
	for key in LANTERN_FIELDS:
		if data.has(key):
			var value: Variant = data[key]
			set(key, int(value) if get(key) is int else value)
	for key in ENDLESS_FIELDS:
		if data.has(key):
			var current: Variant = get(key)
			var value: Variant = data[key]
			if current is Array or current is Dictionary:
				value = value.duplicate(true)
			elif current is int:
				value = int(value)
			set(key, value)
	if _desktop_rules and endless_active:
		endless_shop.merge(Dictionary(data.get("endless_shop", {})).duplicate(true), true)
	skill_serial=int(data.get("skill_serial",0));unique_skill_ready_at=float(data.get("unique_skill_ready_at",0));global_silence_until=float(data.get("global_silence_until",0))
	if data.has("island_seed") and String(lvl.get("map", "")) == "island":
		island_seed = int(data["island_seed"])
		tiles = _make_tiles()
	time = float(data.get("time", 0.0))
	chapter.restore(Dictionary(data.get("chapter_dynamics", {})))
	shore.restore(Dictionary(data.get("shore_dynamics", {})), int(data.get("wave_index", 0)))
	ShopTerrain.sync_permanent(self)
	additions.restore(Dictionary(data.get("plant_additions_v070",{})))
	v072.restore(Dictionary(data.get("plant_additions_v072",{})))
	last_guest_damage_at=float(data.get("last_guest_damage_at",time))
	sun = int(data.get("sun", 100))
	wave_index = int(data.get("wave_index", 0))
	last_group = Content.wave_group_of(level, wave_index - 1)
	kills = int(data.get("kills", 0))
	plants_lost = int(data.get("plants_lost", 0))
	nightmare_losses=int(data.get("nightmare_losses",0));nightmare_failed=bool(data.get("nightmare_failed",false));curfew_until=float(data.get("curfew_until",0.0))
	incense_window=Array(data.get("incense_window",[])).duplicate(true)
	count_mul = float(data.get("count_mul", count_mul))
	hp_mul = float(data.get("hp_mul", hp_mul))
	training = bool(data.get("training", false))
	no_cooldown = bool(data.get("no_cooldown", false))
	no_skill_cooldown=training and bool(data.get("no_skill_cooldown",false))
	if not data.has("nightmare_rules_revision") and factor("unguarded")==1:
		nightmare_factors.unguarded=2 # 已有无门神存档保留原本无门神的语义。
		level["nightmare_factors"]=nightmare_factors.duplicate(true)
	cheated = bool(data.get("cheated", false))
	spawn_queue = data.get("spawn_queue", []).duplicate(true)
	if _desktop_rules and endless_active and int(endless_shop.extra_slots) > 0:
		var limit := Nightmare.loadout_limit(nightmare_factors) + clampi(int(endless_shop.extra_slots), 0, 2)
		cards.clear()
		for id: String in data.get("cards", []):
			if cards.size() >= limit:
				break
			if Content.PLANTS.has(id) and not Content.PLANTS[id].get("is_ultimate", false) \
					and Nightmare.allows_plant(id, nightmare_factors) and not cards.any(func(card): return card.id == id):
				cards.append(_new_card(id))
	var cooldowns: Dictionary = data.get("cooldowns", {})
	for card in cards:
		card["cd"] = float(cooldowns.get(card["id"], 0.0))
	for index in mini(cards.size(),Array(data.get("card_discounts",[])).size()):cards[index]["discount"]=int(data.card_discounts[index])
	_restoring_cloud_units = true
	for row_data in data.get("lilies", []):
		var lily = place_free("lily", int(row_data["c"]), int(row_data["r"]))
		if lily != null:
			if _desktop_rules:
				lily.uid = String(row_data.get("uid", lily.uid))
			lily.hp = float(row_data.get("hp", lily.hp))
			lily.ward_spent = bool(row_data.get("ward_spent", false))
			lily.ward_until = float(row_data.get("ward_until", 0.0))
			lily.ward_ready_at=float(row_data.get("ward_ready_at",0))
	for row_data in data.get("plants", []):
		var plant = place_free(String(row_data["type"]), int(row_data["c"]),
			int(row_data["r"]))
		if plant == null:
			continue
		var upgrades: Dictionary = row_data.get("up", {})
		for key in upgrades:
			plant.upgrades[int(key)] = int(upgrades[key])
		# 铜胎抬的是上限，先把上限立起来再回填存档里的当前血量
		apply_hp_scale(plant)
		plant.hp = minf(float(row_data.get("hp", plant.hp)), plant.max_hp)
		plant.shell = float(row_data.get("shell", 0.0))
		plant.shell_max = float(Upgrades.EFFECTS["shell"]["hp"])
		plant.timer = float(row_data.get("timer", 0.0))
		plant.armed = bool(row_data.get("armed", false))
		plant.arm_t = float(row_data.get("arm_t", 0.0))
		plant.chew_t = float(row_data.get("chew_t", 0.0))
		plant.chew_max = float(row_data.get("chew_max", 0.0))
		plant.ash = bool(row_data.get("ash", false))
		plant.save_used = int(row_data.get("save_used", 0))
		plant.lion_charge = float(row_data.get("lion_charge", 0.0))
		plant.cheer = int(row_data.get("cheer", 0))
		plant.cheer_t = float(row_data.get("cheer_t", 0.0))
		plant.danced = bool(row_data.get("danced", false))
		plant.wish = float(row_data.get("wish", 0.0))
		plant.wish_t = float(row_data.get("wish_t", 0.0))
		plant.wish_guard = float(row_data.get("wish_guard", 0.0))
		plant.chew_prey = String(row_data.get("chew_prey", ""))
		plant.echoes = Array(row_data.get("echoes", []))
		if row_data.has("state_v040"):unpack_unit(plant,Dictionary(row_data.state_v040))
		else:
			for path in Upgrades.paths_for(plant.type):
				for i in plant.tier(int(path.id)):plant.paid_incense+=int(path.tiers[i].cost)
	_restoring_cloud_units = false
	chapter.sync_platforms()
	refresh_plant_buffs()
	for row_data in data.get("zombies", []):
		var z = spawn_zombie(String(row_data["type"]), int(row_data["r"]),
			{"x": float(row_data["x"]), "hp_factor": 1.0, "sedan_split": true, "restore_unit": true})
		if z == null:
			continue
		z.hp = float(row_data.get("hp", z.hp))
		z.max_hp = float(row_data.get("max_hp", z.max_hp))
		z.armor = float(row_data.get("armor", z.armor))
		z.max_armor = float(row_data.get("max_armor", z.max_armor))
		z.armor_type = String(row_data.get("armor_type", z.armor_type))
		z.armor_name = String(row_data.get("armor_name", z.armor_name))
		z.speed = float(row_data.get("speed", z.speed))
		z.slow_t = float(row_data.get("slow_t", 0.0))
		z.slow_amount = float(row_data.get("slow", 0.0))
		z.vuln_t = float(row_data.get("vuln_t", 0.0))
		z.vuln = float(row_data.get("vuln", 0.0))
		z.burn_t = float(row_data.get("burn_t", 0.0))
		z.cc_immune = float(row_data.get("cc_immune", 0.0))
		z.cc_log = Array(row_data.get("cc_log", []))
		z.mv_log = Array(row_data.get("mv_log", []))
		z.stun_t = float(row_data.get("stun_t", 0.0))
		z.reverse_t = float(row_data.get("reverse_t", 0.0))
		z.reverse_icd = float(row_data.get("reverse_icd", 0.0))
		z.bleed_t = float(row_data.get("bleed_t", 0.0))
		z.bleed_dps = float(row_data.get("bleed_dps", 0.0))
		z.marks = Dictionary(row_data.get("marks", {}))
		z.punish_until = float(row_data.get("punish_until", 0.0))
		z.ignite_until = float(row_data.get("ignite_until", 0.0))
		z.lock_until = float(row_data.get("lock_until", 0.0))
		z.nail_walk = float(row_data.get("nail_walk", 0.0))
		z.suppress_t = float(row_data.get("suppress_t", 0.0))
		z.suppress_until = float(row_data.get("suppress_until", 0.0))
		z.execute_until = float(row_data.get("execute_until", 0.0))
		z.attach_until = float(row_data.get("attach_until", 0.0))
		z.bomb_t = float(row_data.get("bomb_t", 0.0))
		z.bomb_damage = float(row_data.get("bomb_damage", 0.0))
		z.burn_dps = float(row_data.get("burn_dps", 0.0))
		z.vaulted = bool(row_data.get("vaulted", false))
		z.split_done = bool(row_data.get("split_done", false))
		if row_data.has("state_v040"):unpack_unit(z,Dictionary(row_data.state_v040))
		z.pos.x = minf(z.pos.x, Geo.SPAWN_X)
	orbs.clear()
	for row_data in data.get("orbs", []):
		orbs.append({
			"x": row_data["x"], "y": row_data["y"],
			"target_y": row_data["target_y"], "landed": row_data["landed"],
			"life": row_data["life"], "value": row_data["value"],
			"phase": 0.0, "dead": false, "auto_t": 0.0,
		})
	var saved_mowers: Array = data.get("mowers", [])
	for i in mini(saved_mowers.size(), mowers.size()):
		mowers[i]["ready"] = bool(saved_mowers[i]["ready"])
		mowers[i]["active"] = false
		mowers[i]["x"] = Geo.MOWER_X
	ruin_craters = Array(data.get("ruin_craters", [])).duplicate(true)
	if endless_active:
		ruin_craters = ruin_craters.filter(func(crater):
			return not ShopTerrain.has_cell(self, "filled_pits", int(crater.c), int(crater.r)))
	for crater in ruin_craters:
		tiles[int(crater.r)][int(crater.c)] = {"kind": "pit", "obj": -1, "water": String(crater.base.get("water", ""))}
	battle_hot = bool(data.get("battle_hot", false))
	grounds=Array(_unpack_value(data.get("grounds",[])))
	damage_by_type=Dictionary(data.get("damage_by_type",{})).duplicate(true)
	wave_peak=Dictionary(data.get("wave_peak",{})).duplicate(true)
	rows_planted={}
	for key in Dictionary(data.get("rows_planted",{})):rows_planted[int(key)]=true
	lane_breaches=Array(data.get("lane_breaches",lane_breaches))
	if _desktop_rules:
		recap.restore(Dictionary(data.get("recap", {})), lane_breaches)
		for plant in plants:
			recap.register(plant)
	bell_death_until=float(data.get("bell_death_until",0.0))
	special_bosses_completed=int(data.get("special_bosses_completed",0))
	wave_time_offset=float(data.get("wave_time_offset",0.0));special_rest_until=float(data.get("special_rest_until",0.0))
	_empty_batch_due_at = float(data.get("empty_batch_due_at", -1.0)) if _desktop_rules else -1.0
	boss_history=Array(data.get("boss_history",[])).duplicate(true)
	if not Dictionary(data.get("boss",{})).is_empty():
		boss=preload("res://scripts/boss_group.gd").new() if Dictionary(data.boss).has("members") else preload("res://scripts/boss_encounter.gd").new()
		var queued = spawn_queue.duplicate(true)
		boss.restore(self,Dictionary(data.boss))
		spawn_queue = queued
	# Resolve references only after all normal enemies and boss proxies exist.
	for row_data in data.get("plants",[]):
		var p=main_plant_at(int(row_data.c),int(row_data.r))
		if p!=null and row_data.has("state_v040"):unpack_unit(p,Dictionary(row_data.state_v040))
		if p!=null and int(data.get("plant_rule_revision",0))<61 and p.type in ["torch","dragon"]:apply_hp_scale(p)
	shots.clear()
	var volleys: Dictionary={}
	for row in data.get("shots_v040",[]):
		var shot=Shot.new();var item=Dictionary(row).duplicate(true)
		var group=int(item.get("volley_group",-1));item.erase("volley_group")
		unpack_unit(shot,item)
		if group>=0:
			if volleys.has(group):shot.volley=volleys[group]
			else:volleys[group]=shot.volley
		shots.append(shot)
	if data.has("orbs_v040"):orbs=Array(_unpack_value(data.orbs_v040))
	if data.has("mowers_v040"):mowers=Array(_unpack_value(data.mowers_v040))
	natural_timer=float(data.get("natural_timer",natural_timer))
	pending_spawns=Array(_unpack_value(data.get("pending_spawns",[])))
	if data.has("rng_seed"):rng.seed=int(String(data.rng_seed))
	if data.has("rng_state"):rng.state=int(String(data.rng_state))


static func _unit_fields(unit) -> Dictionary:
	var fields := inst_to_dict(unit)
	fields.erase("@path")
	fields.erase("@subpath")
	fields.erase(&"def")
	return fields


## Finish the detached copy on the autosave writer. Unit references are
## only read for their immutable ID. They are kept alive by the capture.
static func pack_captured_units(snapshot: Dictionary) -> void:
	for row in snapshot.plants:
		_pack_captured_fields(row.state_v040)
	for row in snapshot.zombies:
		_pack_captured_fields(row.state_v040)
	for row in snapshot.shots_v040:
		_pack_captured_fields(row)


static func _pack_captured_fields(fields: Dictionary) -> void:
	for key in fields.keys():
		var value: Variant = fields[key]
		match typeof(value):
			TYPE_OBJECT:
				if value is Zombie:
					fields[key] = {"__enemy": value.uid}
				else:
					fields.erase(key)
			TYPE_CALLABLE:
				fields.erase(key)
			TYPE_VECTOR2:
				fields[key] = [value.x, value.y]
			TYPE_DICTIONARY, TYPE_ARRAY:
				fields[key] = _pack_value(value)


static var _pack_unit_keys: Dictionary = {}

func pack_unit(unit) -> Dictionary:
	var script: Script = unit.get_script()
	if not _pack_unit_keys.has(script):
		var keys := PackedStringArray()
		for prop in unit.get_property_list():
			if (int(prop.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and prop.name != "def":
				keys.append(String(prop.name))
		_pack_unit_keys[script] = keys
	var data: Dictionary = {}
	for key in _pack_unit_keys[script]:
		var value = unit.get(key)
		if value is Zombie:
			data[key] = _pack_value(value)
			continue
		if value is Object or value is Callable:
			continue
		if value is Vector2:
			data[key] = [value.x, value.y]
		elif value is Dictionary or value is Array:
			data[key] = _pack_value(value)
		else:
			data[key] = value
	return data


func unpack_unit(unit, data: Dictionary) -> void:
	for key in data:
		if String(key)=="def":continue
		var current=unit.get(String(key))
		if current is Vector2:
			unit.set(String(key),Vector2(float(data[key][0]),float(data[key][1])))
		elif String(key)=="upgrades":
			var up: Dictionary={}
			for k in data[key]:up[int(k)]=int(data[key][k])
			unit.set(String(key),up)
		elif current is int:unit.set(String(key),int(data[key]))
		else:unit.set(String(key),_unpack_value(data[key]))


static func _pack_value(value):
	if value is Vector2:return {"__xy":[value.x,value.y]}
	if value is Color:return {"__color":value.to_html()}
	if value is Array:
		var out: Array=[]
		for v in value:out.append(_pack_value(v))
		return out
	if value is Dictionary:
		var out: Dictionary={}
		for key in value:
			var k="__enemy_key:"+String(key.uid) if key is Zombie else str(key)
			out[k]=_pack_value(value[key])
		return out
	if value is Zombie:return {"__enemy":value.uid}
	if value is Object:return null
	return value


func _unpack_value(value):
	if value is Array:
		var out: Array=[]
		for v in value:out.append(_unpack_value(v))
		return out
	if value is Dictionary:
		if value.has("__xy"):return Vector2(float(value.__xy[0]),float(value.__xy[1]))
		if value.has("__color"):return Color(String(value.__color))
		if value.has("__enemy"):
			for z in zombies:
				if z.uid==String(value.__enemy):return z
			return null
		var out: Dictionary={}
		for key in value:
			var actual=key
			if String(key).begins_with("__enemy_key:"):
				for z in zombies:
					if z.uid==String(key).trim_prefix("__enemy_key:"):actual=z;break
			out[actual]=_unpack_value(value[key])
		return out
	return value

static func quantized_damage(carry: Dictionary, key: String, amount: float, continuous: bool) -> float:
	if not continuous:
		return roundf(amount)
	var accumulated := amount + float(carry.get(key, 0.0))
	var whole := roundf(accumulated)
	carry[key] = accumulated - whole
	return whole


func _create_crater(col: int, row: int) -> void:
	if ShopTerrain.has_cell(self, "filled_pits", col, row):
		return
	var base: Dictionary = tiles[row][col].duplicate(true)
	if String(base.kind) == "pit":
		return
	var support := lily_at(col, row)
	if support != null:
		kill_plant(support, true)
	ruin_craters.append({"c": col, "r": row, "until": time + 60.0, "base": base})
	tiles[row][col] = {"kind": "pit", "obj": -1, "water": String(base.get("water", ""))}


func _update_craters() -> void:
	for index in range(ruin_craters.size() - 1, -1, -1):
		var crater: Dictionary = ruin_craters[index]
		if time >= float(crater.until):
			tiles[int(crater.r)][int(crater.c)] = Dictionary(crater.base).duplicate(true)
			ruin_craters.remove_at(index)


func _healer_covers(healer: Plant, target: Plant) -> bool:
	if not plant_on_stage(healer) or not plant_on_stage(target):
		return false
	var tier := healer.tier(1)
	if tier >= 3:
		return true
	if tier == 2:
		return target.row == healer.row or target.col == healer.col
	if tier == 1:
		return target.row == healer.row
	return target.row == healer.row and target.col >= healer.col and target.col <= healer.col + 3


func _update_healer(plant: Plant, dt: float) -> void:
	var fx: Dictionary = Upgrades.EFFECTS["herb-gourd"]
	var interval := float(fx.interval[plant.tier(2)]) / plant.attack_rate()
	plant.timer = minf(interval, plant.timer + dt)
	if plant.timer < interval:
		return
	var targets: Array[Plant] = []
	var covered: Array[Plant] = []
	for target in plants:
		if _healer_covers(plant, target):
			covered.append(target)
			if target.hp < target.max_hp:
				targets.append(target)
	if targets.is_empty():
		if plant.tier(3) == 0 or covered.is_empty():
			return
		for target in covered:
			if not plant_can_attack(target) or target.type=="soul-casket":continue
			var strength := float(fx.haste[plant.tier(3)])
			if plant.tier(3) == 3 and (target.type in ["cat","ember-cicada","ultimate-ember"] or (target.type=="star" and target.tier(3)==3)):
				strength = 0.4
			var previous := target.herbal_haste if target.herbal_until > time else 0.0
			if strength >= previous:
				target.herbal_haste = strength
				target.herbal_damage = .2 if plant.tier(3)==3 and (target.type in ["cat","ember-cicada","ultimate-ember"] or (target.type=="star" and target.tier(3)==3)) else 0.0
				target.herbal_until = time + 3.5
				magic_effect("buff-herb", target.pos + Vector2(0, -20), 72.0, 0.7)
	else:
		targets.sort_custom(func(a, b): return a.hp < b.hp)
		var count := mini(2 if plant.tier(2) == 3 else 1, targets.size())
		for index in count:
			var target := targets[index]
			var amount := minf(target.max_hp - target.hp, float(fx.heal[plant.tier(2)]))
			heal_plant(target,amount)
			magic_effect("buff-herb", target.pos + Vector2(0, -22), 95.0, 0.65)
			ring(target.pos, Color("#b2d5aa"), 32.0, 0.55)
	plant.timer = 0.0
	plant.action_at = time
	sfx("herb_heal")


func magic_effect(kind: String, at: Vector2, height: float, duration: float, extra: Dictionary = {}) -> void:
	var particle := {"x": at.x, "y": at.y, "life": duration, "max": duration,
		"size": height, "color": Color.WHITE, "kind": "magic", "effect": kind}
	particle.merge(extra)
	add_particle(particle)


func _umbrella_breeze(plant: Plant) -> void:
	for z in zombies:
		if not enemy_target(z) or z.boss_role != "" or z.row != plant.row:
			continue
		var gap: float = z.pos.x - plant.pos.x
		if gap < 0.0 or gap > 2.0 * Geo.CELL_W:
			continue
		z.gust_left = 0.42
		z.gust_speed = Geo.CELL_W * (0.45 if z.is_large() else 0.9) / z.gust_left
	magic_effect("buff-herb", plant.pos + Vector2(45, -15), 100.0, 0.6)


func _kite_bounce(shot: Shot, victim: Zombie) -> void:
	var remaining := int(shot.payload.get("bounces", 0))
	if remaining <= 0:
		return
	var target: Zombie = null
	var closest := INF
	for guest in zombies:
		if not enemy_target(guest) or guest.row != victim.row or guest.pos.x >= victim.pos.x or shot.hit_ids.has(guest):
			continue
		var gap: float = victim.pos.x - guest.pos.x
		if gap < closest:
			target = guest
			closest = gap
	if target == null:
		return
	var bounce := Shot.new()
	bounce.kind = "lob"
	bounce.look = "kite"
	bounce.src = shot.src
	bounce.owner_uid = shot.owner_uid
	bounce.row = target.row
	bounce.pos = victim.pos + Vector2(0, -22)
	bounce.start = bounce.pos
	bounce.target = target
	bounce.tx = target.pos.x
	bounce.ty = target.pos.y - 14.0
	bounce.flight = clampf(closest / 700.0, 0.15, 0.55)
	bounce.payload = shot.payload.duplicate(true)
	bounce.payload.bounces = remaining - 1
	var first := not bool(shot.payload.get("bounced", false))
	var retain := first and bool(shot.payload.get("bounce_full_first", false))
	bounce.payload.bounced = true
	bounce.base_damage = shot.base_damage * (1.0 if retain else 0.5)
	bounce.lantern_buff = shot.lantern_buff
	bounce.torch_buff = shot.torch_buff
	bounce.glow = shot.glow
	bounce.relay_bonus=shot.relay_bonus
	bounce.relay_multiplier=shot.relay_multiplier
	bounce.relay_visits=shot.relay_visits.duplicate()
	bounce.damage = _shot_damage(bounce)
	bounce.slow = shot.slow
	bounce.slow_duration = shot.slow_duration
	bounce.hit_ids = shot.hit_ids.duplicate()
	bounce.hit_ids.append(victim)
	shots.append(bounce)


## Conservative coverage check: false warnings are worse than missing a rare case.
func can_reach_guest(plant: Plant,z: Zombie) -> bool:
	if plant.dead or plant.sleep_until>time or plant.sealed_until>time or plant.ash:return false
	var dx=z.pos.x-plant.pos.x
	if plant.sees_rear and plant_projectile(plant):dx=absf(dx)
	var dy=absi(z.row-plant.row)
	match plant.type:
		"cat","ember-cicada","ultimate-ember","star","soul-casket","sky-mortar","ultimate-mortar":return true
		"reed-chime":return dx>=-8 and dx<=Geo.CELL_W*3 and (dy==0 or plant.tier(1)>0)
		"sky-kite":return dy==0
		"lobber":return dy==0 and (dx>=-8 or plant.tier(3)>0)
		"censer":return plant.pos.distance_to(z.pos)<=float(censer_effect(plant).radius)
		"shooter":return dx>=-8 and (dy==0 or (dy==1 and plant.tier(2)>0))
		"ultimate-shooter":return z.pos.x >= plant.pos.x - 16.0 and (not _guest_airborne(z) or plant.sees_air)
		"firework","needle":return dy==0 and dx>=-8
		"year-banyan":return plant.tier(2)>0 and dy==0 and dx>=-8
		"judge":return false and dy==0 and dx>=-8
		"lion":return dy==0 and dx>=-8 and (plant.tier(2)>=2 or dx<=(3 if plant.tier(2)==1 else 1.1)*Geo.CELL_W)
		"dragon":return dy==0 and dx>=-8
		"umbrella":return dy==0 and dx>=-8 and dx<=float(plant.def.chomp.reach)
		"torch":return false # 第三路已改为穿薪，旧火墙不再提供直接输出
	return false

func guest_behind_defenders(z: Zombie) -> bool:
	if not enemy_target(z) or z.boss_role!="" or z.pos.x<Geo.BREACH_X:return false
	var ahead=false
	for plant in plants:
		if can_reach_guest(plant,z):return false
		if not plant.dead and plant.row==z.row and plant.pos.x>z.pos.x and plant_can_attack(plant):ahead=true
	return ahead

func update_rear_notices() -> void:
	if time<_rear_check_at or tutorial!=null:return
	_rear_check_at=time+2.0
	var living=false
	for z in zombies:
		if not enemy_target(z):continue
		living=true
		if guest_behind_defenders(z) and time-float(_rear_notices.get(z.row,-1000))>=30:
			_rear_notices[z.row]=time
			float_text(Vector2(Geo.BOARD_X+45,row_y(z.row)-35),"摊后有客 · 可用追魂或回身攻击应对",Color("#f1cf91"),17,4)
	if living and spawn_queue.is_empty() and pending_spawns.is_empty() and (training or wave_index>=Array(level.waves).size()) and boss==null and time-last_guest_damage_at>=60 and time-_stalemate_notice_at>=60:
		_stalemate_notice_at=time
		banner={"text":"还有恶客留在摊后","subtitle":"可用追魂、范围攻击解围；也可铲开它面前的草木，让门神出手。","t":7.0,"max":7.0}


# ── v0.5.4: bamboo beam and projectile relay ─────────────────────────────────
func _beam_targets(origin: Vector2,direction: Vector2,length: float,width: float=26.0,owner: Plant=null) -> Array:
	var result: Array=[]
	for z in zombies:
		if not enemy_target(z) or (_guest_airborne(z) and (owner==null or not owner.sees_air)):continue
		var delta: Vector2=z.pos-origin
		var along:=delta.dot(direction)
		if along>=-8.0 and along<=length and absf(delta.cross(direction))<=width:result.append(z)
	return result

func _update_reed_chime(plant: Plant,dt: float) -> void:
	var tier:=plant.tier(3)
	var interval: float=Upgrades.EFFECTS["reed-chime"].interval[tier]
	interval=maxf(.2,interval-(.5 if plant.reed_quick else 0.0))/plant.attack_rate()
	plant.timer+=dt
	var angles: Array=[0.0]
	if plant.tier(1)>=3:angles=[-PI/2,-PI/3,-PI/6,0.0,PI/6,PI/3,PI/2]
	else:
		if plant.tier(1)>=1:angles.append_array([-PI/2,PI/2])
		if plant.tier(1)>=2:angles.append_array([-PI/4,PI/4])
	var armed: Array=[]
	for angle in angles:
		var direction:=Vector2(cos(angle),sin(angle))
		if not _beam_targets(plant.pos,direction,Geo.CELL_W*3,26.0,plant).is_empty():armed.append(angle)
	if armed.is_empty():plant.timer=minf(plant.timer,interval);return
	if plant.timer<interval:return
	plant.timer-=interval;plant.reed_quick=false;plant.action_at=time;plant.recoil=1.0
	var damage: float=Upgrades.EFFECTS["reed-chime"].damage[tier]*plant.damage_multiplier()
	var slow: float=Upgrades.EFFECTS["reed-chime"].slow[plant.tier(2)]
	var front_hits:=0
	for angle in armed:
		var direction:=Vector2(cos(angle),sin(angle))
		add_particle({"kind":"reed_beam","x":plant.pos.x,"y":plant.pos.y-22,"dir":direction,"length":Geo.CELL_W*3,"life":.34,"max":.34,"color":Color("#b1bb8c")})
		_collect_area_beam(plant,direction,Geo.CELL_W*3,damage,{"slow":slow,"slow_duration":2.0})
		for z in _beam_targets(plant.pos,direction,Geo.CELL_W*3,26.0,plant):
			if damage_zombie(z,damage,false,false,plant.type,"",false,"",plant.uid)>0:
				if is_zero_approx(angle):front_hits+=1
				if slow>0:apply_slow(z,2.0,slow, "reed-chime")
	if tier==3 and front_hits>=5:plant.reed_quick=true
	sfx("reed_breath")

func _collector_open(plant: Plant) -> bool:
	return plant_on_stage(plant) and plant.type=="soul-casket" and plant.sleep_until<=time and plant.sealed_until<=time and time>=plant.collector_ready_at

func _relay_capture(plant: Plant,shot: Shot) -> void:
	var packet: Dictionary=pack_unit(shot)
	packet.uid="";packet.dead=false
	packet.relay_original=shot.relay_original if shot.relay_original!="" else shot.kind
	var visits: Array=shot.relay_visits.duplicate();visits.append(plant.uid);packet.relay_visits=visits
	# Completed flight and stale targets must not consume a stored projectile before release.
	packet.target=null;packet.delay=0.0;packet.t=0.0
	plant.collector_store.append(packet);plant.collector_total+=1
	var old_max: float=plant.max_hp
	apply_hp_scale(plant)
	if plant.tier(3)>=3 and old_max>=2000.0:heal_plant(plant,50)
	plant.pulse=.24
	add_particle({"kind":"relay_collect","x":plant.pos.x,"y":plant.pos.y-25,"life":.32,"max":.32,"color":Color("#c0bb83")})
	var cap: int=[5,7,10,10][plant.tier(1)]
	if plant.collector_store.size()<cap:return
	var cargo: Array=plant.collector_store.duplicate(true);plant.collector_store.clear()
	plant.collector_ready_at=time+float([3.5,3.0,2.5,0.0][plant.tier(1)])
	var index:=0
	for stored in cargo:
		_relay_release(plant,stored,index*.09)
		if plant.tier(2)>=3:_relay_release(plant,stored,index*.09+.18)
		index+=1
	plant.action_at=time;plant.recoil=1.0;sfx("relay_release")

func _relay_release(plant: Plant,packet: Dictionary,delay: float) -> Shot:
	var shot:=Shot.new();unpack_unit(shot,packet)
	shot.uid="s%d" % shot.get_instance_id();shot.dead=false
	if shot.look=="":shot.look=shot.relay_original
	shot.kind="homing";shot.pos=plant.pos+Vector2(22,-27);shot.start=shot.pos
	var targets:=nearest_zombies(plant.pos,1,shot.hit_ids)
	shot.target=targets[0] if not targets.is_empty() else null;shot.row=plant.row;shot.delay=delay;shot.dir=Vector2.RIGHT
	shot.speed=maxf(180.0,shot.speed if shot.speed>0 else 500.0)
	shot.relay_bonus+=float(Upgrades.EFFECTS["soul-casket"].bonus[plant.tier(2)])
	shot.relay_multiplier*=plant.damage_multiplier()
	if shot.base_damage<=0:shot.base_damage=shot.damage
	shot.damage=_shot_damage(shot)
	shots.append(shot);return shot

func _collector_pool() -> Array:
	if _collector_cache_at!=time:
		_collector_cache_at=time
		_collector_candidates=plants.filter(func(p):return not p.dead and p.type=="soul-casket")
	return _collector_candidates

func _collect_incoming(shot: Shot,dt: float) -> bool:
	var collectors:=_collector_pool()
	if collectors.is_empty():return false
	if shot.kind in ["enemy","mortar"] or shot.delay>0 or shot.dead:return false
	var direction: Vector2=shot.dir
	if shot.kind=="lob":direction=Vector2(shot.tx,shot.ty)-shot.pos
	elif shot.kind=="homing" and shot.target!=null:direction=shot.target.pos+Vector2(0,-24)-shot.pos
	elif shot.kind not in ["drift","star","pea"]:direction=Vector2.RIGHT
	if direction.length_squared()<.01:direction=Vector2.RIGHT
	var end: Vector2=shot.pos+direction.normalized()*maxf(shot.speed,500)*dt*PROJECTILE_SPEED_SCALE
	var closest: Plant=null;var distance:=INF
	for plant in collectors:
		if not _collector_open(plant) or shot.relay_visits.has(plant.uid):continue
		if shot.kind=="lob" and plant.tier(3)<2:continue
		var center: Vector2=plant.pos+Vector2(0,-25)
		if shot.kind!="lob" and Geometry2D.get_closest_point_to_segment(center,shot.pos,end).distance_to(center)>29:continue
		if shot.kind=="lob" and shot.pos.distance_to(center)>43:continue
		var travelled: float=shot.pos.distance_to(center)
		if travelled<distance:closest=plant;distance=travelled
	if closest==null:return false
	_relay_capture(closest,shot);shot.dead=true;return true

func _collect_area_beam(owner: Plant,direction: Vector2,length: float,damage: float,status: Dictionary={}) -> void:
	for plant in plants:
		if not _collector_open(plant) or plant.tier(3)<3 or plant==owner:continue
		var delta: Vector2=plant.pos-owner.pos
		if delta.dot(direction)<-8 or delta.dot(direction)>length or absf(delta.cross(direction))>26:continue
		_collect_area_packet(plant,owner,damage,status)

func _collect_area_circle(owner: Plant,center: Vector2,radius: float,damage: float,status: Dictionary={}) -> void:
	for plant in plants:
		if _collector_open(plant) and plant.tier(3)>=3 and plant!=owner and plant.pos.distance_to(center)<=radius:
			_collect_area_packet(plant,owner,damage,status)

func _collect_area_packet(plant: Plant,owner: Plant,damage: float,status: Dictionary) -> void:
	# One packet per actual attack; two overlapping components of that attack are not two hits.
	var key: String=owner.uid+":"+str(time)
	if plant.collector_area_seen.has(key):return
	plant.collector_area_seen[key]=true
	for old in plant.collector_area_seen.keys():
		if float(String(old).get_slice(":",1))+2<time:plant.collector_area_seen.erase(old)
	var shot:=Shot.new();_prepare_shot(shot,owner,damage/maxf(.01,owner.damage_multiplier()))
	shot.kind="area_echo";shot.look="range-echo";shot.speed=440
	for property in status:shot.set(property,status[property])
	_relay_capture(plant,shot)

func _relay_impact(shot: Shot,victim: Zombie) -> bool:
	if shot.relay_original=="":return false
	if shot.relay_original=="lob":
		if shot.src=="vow-toad":
			shot.tx=victim.pos.x;shot.ty=victim.pos.y-14
			additions.coin_impact(shot,victim)
		elif shot.src=="lobber":_soup_ground(shot);_soup_impact(shot,victim)
		else:
			damage_zombie(victim,shot.damage,false,shot.pierce_armor,shot.src,"",false,"homing",shot.owner_uid)
			apply_shot_statuses(victim,shot);apply_shot_blast(shot,victim)
			if shot.src=="sky-kite":
				victim.silence_until=maxf(victim.silence_until,time+float(shot.payload.get("silence",0)))
				_kite_bounce(shot,victim)
		shot.dead=true;return true
	if shot.relay_original not in ["homing","star","area_echo"]:
		_strike_straight(shot,victim)
		if not shot.dead:
			var targets:=nearest_zombies(shot.pos,1,shot.hit_ids)
			if targets.is_empty():shot.kind="drift"
			else:shot.target=targets[0]
		return true
	return false

# ── v0.5.4 guest equipment and watercraft ────────────────────────────────────
func guest_uid(uid: String) -> Zombie:
	if uid.is_empty(): return null
	for guest in zombies:
		if guest.uid == uid: return guest
	return null

func _step_incense_thief(z: Zombie) -> bool:
	if time >= z.theft_ready_at and time >= z.silence_until:
		var amount := mini(35, maxi(0, sun))
		sun -= amount
		z.stolen_incense += amount
		if z.theft_count > 0: z.stolen_incense = maxi(0, z.stolen_incense - 15)
		z.theft_count += 1
		z.theft_ready_at = time + 7.0
		z.guest_action_at = time
		float_text(z.pos + Vector2(0, -70), "窃香 −%d" % amount, Color("#d79e65"), 18, 1.2)
		add_particle({"kind":"theft","x":z.pos.x,"y":z.pos.y-30,"life":.85,"max":.85,"color":Color("#dca65d")})
		sfx("relay_collect")
	if time - z.guest_action_at < .85:
		z.eating = false
		return true
	return false

func _spawn_stolen_incense(z: Zombie) -> void:
	var amount := z.stolen_incense
	z.stolen_incense = 0
	orbs.append({"x":z.pos.x,"y":z.pos.y-25,"target_y":z.pos.y-25,"landed":true,
		"life":15.0,"value":amount,"phase":0.0,"dead":false,"auto_t":0.0})
	float_text(z.pos + Vector2(0, -65), "追回 %d 香火" % amount, Color("#e6ca80"), 17, 1.3)

func _try_pickup(carrier: Zombie) -> void:
	if time<carrier.silence_until:return
	for guest in zombies:
		if guest == carrier or not enemy_target(guest) or guest.boss_role != "" or not guest.carrier_uid.is_empty(): continue
		if guest.row != carrier.row or _guest_airborne(guest) or guest.vault_t > 0 or guest.pull_row >= 0: continue
		if absf(guest.pos.x - carrier.pos.x) > 48: continue
		carrier.pickup_used = true
		carrier.passenger_uid = guest.uid
		carrier.guest_action_at = time
		guest.carrier_uid = carrier.uid
		guest.eating = false
		guest.terrain_hop_from = guest.pos.x; guest.terrain_hop_to = guest.pos.x; guest.object_hop = 0
		guest.pos = carrier.pos + Vector2(-18, 0)
		float_text(carrier.pos + Vector2(0, -100), "浮灯载客", Color("#afc5b0"), 16, 1)
		sfx("shell")
		return

func _release_passenger(carrier: Zombie, broken: bool, recap_owner_uid := "") -> void:
	var guest := guest_uid(carrier.passenger_uid)
	carrier.passenger_uid = ""
	if guest == null: return
	guest.carrier_uid = ""
	if not guest.alive(): return
	guest.pos = carrier.pos + Vector2(-18, 0); guest.row = carrier.row
	if _updating_shots:
		_projectile_index_dirty = true
	guest.water_entered = _zombie_over_water(guest)
	guest.water_entry_t = .68 if guest.water_entered else 0.0
	guest.guest_action_at = time
	# A forced landing uses the existing flying-unit rule on impassable scenery.
	var tile := _guest_tile(guest)
	if broken and String(tile.kind) in ["obstacle", "object", "blocked", "pit"]:
		_repel_for_recap(guest, recap_owner_uid)
	else:
		ring(guest.pos, Color("#c5b78c"), 30, .6)

func _guest_airborne(z: Zombie) -> bool:
	if not z.carrier_uid.is_empty():
		var carrier := guest_uid(z.carrier_uid)
		return carrier != null and carrier.alive() and carrier.armor > 0 and carrier.flight_landing_at < 0
	return bool(z.def.get("flying_tool",false)) and z.armor>0 and z.flight_landing_at<0

func _guest_tile(z: Zombie) -> Dictionary:
	var col:=floori((z.pos.x-Geo.BOARD_X)/Geo.CELL_W)
	return tile_at(col,z.row) if col>=0 and col<Geo.COLS else {"kind":"edge"}

func _land_sky_wick(z: Zombie, broken := false, recap_owner_uid := "") -> void:
	if z.flight_landing_at>=0:return
	if z.type == "sky-ferry": _release_passenger(z, broken, recap_owner_uid)
	var tile:=_guest_tile(z)
	if broken and String(tile.kind) in ["obstacle","object","blocked","pit"]:
		z.armor = 0
		z.flight_landing_at = time
		kill_zombie(z, true, false, recap_owner_uid)
		return
	z.armor=0;z.flight_landing_at=time;z.flight_water=_zombie_over_water(z);z.flight_broken=broken
	z.water_entered=z.flight_water;z.water_entry_t=0.0
	z.guest_action_at=time;z.eating=false
	if z.flight_water:ring(z.pos+Vector2(0,16),Color("#89b7b4"),40,.7);sfx("splash")
	else:spark(z.pos,Color("#c1ae85"),8);sfx("shell")

func _step_sky_wick(z: Zombie,dt: float) -> bool:
	if z.flight_landing_at>=0:return time-z.flight_landing_at<.7
	if not _guest_airborne(z):return false
	if z.type == "sky-ferry" and not z.pickup_used: _try_pickup(z)
	var tile:=_guest_tile(z)
	if z.pos.x<=Geo.BREACH_X+4*Geo.CELL_W and String(tile.kind) not in ["obstacle","object","blocked","pit","edge"]:
		_land_sky_wick(z);return true
	z.eating=false
	chapter.try_route(z)
	var speed: float=z.speed*z.endless_speed_mul*guest_attribute_factor(z,"speed",.5)*chapter.route_speed_factor(z)
	z.pos.x+=speed*dt*(1 if z.reverse_t>0 else -1)
	chapter.step_route(z)
	z.reverse_t=maxf(0,z.reverse_t-dt);z.anim+=dt
	if not z.passenger_uid.is_empty():
		var passenger := guest_uid(z.passenger_uid)
		if passenger != null: passenger.pos = z.pos + Vector2(-18, 0); passenger.row = z.row
	if z.pos.x<=Geo.BREACH_X:_land_sky_wick(z)
	return true

func _grant_shields(z: Zombie) -> void:
	z.guest_action_at=time;z.support_pulse=.6
	for other in zombies:
		if not enemy_target(other) or other==z or String(other.def.get("tier",""))!="l" or other.armor>0:continue
		if other.pos.distance_to(z.pos)>Geo.CELL_W*2.2:continue
		var armor: float=1080*hp_mul*float(difficulty_mult().hp)
		other.armor=armor;other.max_armor=armor;other.armor_type="shield";other.armor_name="护身牌";other.armor_pulse=.8
		ring(other.pos+Vector2(-16,-30),Color("#a29671"),25,.5)
	sfx("shell")

func _step_barge(z: Zombie,dt: float) -> bool:
	if z.type!="oar-barge" or z.armor<=0:return false
	if time<z.silence_until:return false
	var phase: float=fposmod(z.barge_clock,2.4)
	z.barge_clock+=dt;z.anim=z.barge_clock
	var target:=eat_target(z)
	z.eating=target!=null
	if phase<.75:
		if target!=null:
			if not z.barge_hit:
				z.barge_hit=true;z.guest_action_at=time
				if ShopTerrain.barge_protected(self, target):
					z.armor = 0.0
					break_armor(z)
				else:
					damage_plant(target,300,z);sfx("boss_impact");shake=maxf(shake,3.0)
		else:
			var step: float=z.speed*z.endless_speed_mul*dt*guest_attribute_factor(z,"speed",2.2)
			if z.row in [1, 3] and z.water_entered and ShopTerrain.active(self, "water_stele"):
				step *= .75
			z.pos.x+=step*(1 if z.reverse_t>0 else -1)
			if z.pos.x<Geo.BREACH_X and not z.breached:breach(z)
	else:z.barge_hit=false
	z.reverse_t=maxf(0,z.reverse_t-dt)
	return true

func _sink_barge(z: Zombie) -> void:
	if z.split_done:return
	z.split_done=true;z.raft_sink_t=.85;z.dying=true;z.death_t=0;z.death_dur=.85;z.eating=false
	if _updating_shots:
		_projectile_corpses.append(z)
	add_particle({"kind":"barge_sink","x":z.pos.x,"y":z.pos.y,"life":.85,"max":.85,"color":Color.WHITE})
	for index in 5:
		pending_spawns.append({"type":"ghost","row":z.row,"x":z.pos.x+(index-2)*48,"mass_scale":maxf(1,z.hp)/(450.0*maxf(.01,hp_mul)*float(difficulty_mult().hp)),"sedan_split":true,"boss_wave":boss!=null,"wave_no":z.wave_no,"water_entry_t":.4})
	ring(z.pos+Vector2(0,16),Color("#84aeb3"),68,.85);sfx("splash")



# v0.5.5 -- persistent growth, split production/attack clocks, and sky artillery.
func banyan_value(plant: Plant) -> int:
	return roundi((50+15*plant.growth_steps)*(1.0+plant.production_bonus))

func _banyan_income(plant: Plant) -> void:
	var value:=banyan_value(plant)
	record_wish_incense(plant, value)
	orbs.append({"x":plant.pos.x,"y":plant.pos.y-42,"target_y":plant.pos.y-8,"landed":false,"life":10.0,"value":value,"phase":plant.phase,"dead":false,"auto_t":0.0})
	plant.pulse=.35;plant.action_at=time;sfx("banyan_income")
	magic_effect("v055-tree-income",plant.pos+Vector2(0,-30),80,.6)

func _update_banyan(plant: Plant,dt: float) -> void:
	if plant.growth_next<0:plant.growth_next=time-dt+30.0
	var cap:=4 if Upgrades.capstone(plant.upgrades)>0 else 2
	if plant.growth_steps<cap and time>=plant.growth_next:
		plant.growth_steps+=1;plant.growth_at=time;plant.growth_next=time+30
		apply_hp_scale(plant);refresh_plant_buffs()
		magic_effect("v055-tree-grow",plant.pos+Vector2(0,-20),125,.9);sfx("banyan_grow")
		if plant.tier(1)>=3:plant.growth_extra_at=time+1;plant.tree_bonus_next=time+30
	if plant.growth_extra_at>=0 and time>=plant.growth_extra_at:
		plant.growth_extra_at=-1;_banyan_income(plant)
	if plant.tier(1)>=3 and plant.growth_steps>=cap:
		if plant.tree_bonus_next<0:plant.tree_bonus_next=time+30
		if time>=plant.tree_bonus_next:plant.tree_bonus_next=time+30;_banyan_income(plant)
	var interval:=3.0*(1.0-plant.production_reduction)/(1.0+plant.production_haste)
	if bool(plant.burst.get("produced",false)):interval=float([10.0,9.0,8.0,8.0][plant.tier(1)])*(1.0-plant.production_reduction)/(1.0+plant.production_haste)
	else:interval=3.0*(1.0-plant.production_reduction)/(1.0+plant.production_haste)
	plant.timer+=dt
	if plant.timer>=interval:
		plant.timer-=interval;plant.burst["produced"]=true;_banyan_income(plant)
	if plant.tier(2)<1 or not chapter.deck_exposed(plant):return
	plant.tree_shot_timer=minf(1.4/plant.attack_rate(),plant.tree_shot_timer+dt)
	var target:=lane_target(plant)
	if target==null or plant.tree_shot_timer<1.4/plant.attack_rate():return
	plant.tree_shot_timer=0;plant.action_at=time;plant.recoil=.6
	var count:=2+plant.growth_steps if plant.tier(2)>=3 else 1
	var power:=30.0+4*plant.growth_steps if plant.tier(2)>=2 else 20.0
	for i in count:
		var shot:=Shot.new();shot.row=plant.row;shot.pos=plant.pos+Vector2(18,-25);shot.speed=500;shot.look="banyan-seed";shot.delay=i*.09
		_prepare_shot(shot,plant,power);shots.append(shot)
	sfx("banyan_shot")

func _mortar_can_target(plant: Plant, target: Zombie) -> bool:
	return enemy_target(target) and (not _guest_airborne(target) or plant.tier(3) >= 1 or plant.sees_air)

func _mortar_aim(plant: Plant = null) -> Zombie:
	var best: Zombie = null
	var score := -1
	for candidate in zombies:
		if not enemy_target(candidate) or (plant != null and not _mortar_can_target(plant, candidate)): continue
		var count := 0
		for other in zombies:
			if enemy_target(other) and (plant == null or _mortar_can_target(plant, other)) and candidate.pos.distance_squared_to(other.pos) <= Geo.CELL_W * Geo.CELL_W: count += 1
		if count > score: best = candidate; score = count
	return best

func active_skill_status(plant: Plant) -> Dictionary:
	if plant != null and not plant.dead and plant.type == "ultimate-ember" and plant.ember_ready_at >= 0.0:
		_guard_ember_shell(plant)
	var data: Dictionary=Skills.for_plant(plant) if plant!=null else {}
	var unlocked:=plant!=null and not plant.dead and Skills.unlocked(plant)
	var exists:=unlocked
	var reason:=""
	if unlocked and bool(data.unique) and _unique_skill_owner(plant.type)!=plant:
		exists=false;reason="唯一技能由最先升至此阶的在场%s持有" % plant.def.name
	var ready_at:float=plant.skill_ready_at if unlocked else 0.0
	if unlocked and plant.type=="sky-mortar":ready_at=maxf(ready_at,plant.mortar_active_ready_at)
	if unlocked and bool(data.unique):ready_at=maxf(ready_at,additions.bloom_skill_ready_at if plant.type=="watch-bloom" else unique_skill_ready_at)
	var left:=0.0 if training and no_skill_cooldown else maxf(0,ready_at-time)
	if exists:
		if plant.transplant_until>time:reason="正在搬迁，落稳后再施放"
		elif _unprotected_in_tide(plant):reason="草木正泡在水中，暂不能施放"
		elif plant.type == "ultimate-lantern" and not chapter.deck_exposed(plant):reason="浮台尚未归位，暂不能施放"
		elif not chapter.present(plant) and plant.type!="vow-toad":reason="浮台尚未归位，暂不能施放"
		elif plant.sleep_until>time:reason="草木沉睡，暂不能施放"
		elif plant.sealed_until>time:reason="草木受封，暂不能施放"
		elif plant.skill_shots_left>0 or plant.mortar_burst_left>0:reason="技能正在连发"
		elif plant.type == "ultimate-ember" and plant.ember_flare_at >= 0.0:reason="曜照长夜蓄势中"
		elif plant.type == "ultimate-mortar" and (plant.mortar_salvo_left > 0 or plant.mortar_mega_at >= 0.0):reason="技能正在连发"
		elif plant.fox_array_end_at > time:reason="九尾魅阵生效中"
		elif plant.type == "ultimate-lantern" and is_dawn_active():reason="点亮天明生效中"
		elif left>0:reason="%s · 还需%d秒"%[data.name,ceili(left)]
	var cooldown: float=0.0 if plant!=null and plant.type=="vow-toad" and plant.tier(3)>=3 else float(data.get("cooldown",1))
	if plant != null and plant.type == "ultimate-shooter":
		cooldown = float(UltimateRules.cooldown(plant.ultimate_power))
	elif plant != null and plant.type == "ultimate-cat":
		cooldown = float(UltimateRules.fox_cooldown(plant.ultimate_power))
	elif plant != null and plant.type == "ultimate-lantern":
		cooldown = float(UltimateRules.lantern_dawn_cooldown(plant.ultimate_power))
	elif plant != null and plant.type == "ultimate-ember":
		cooldown = float(UltimateRules.ember_cooldown(plant.ultimate_power))
	elif plant != null and plant.type == "ultimate-mortar":
		cooldown = float(UltimateRules.mortar_cooldown(plant.ultimate_power))
	var rush_cost := 0
	if exists and _desktop_rules and endless_active and not endless_shop_open() and int(endless_shop.counts.get("cd_rush_pact", 0)) > 0:
		var rush_left := left
		if plant.type == "vow-toad" and plant.tier(3) >= 3 and plant.toad_mode == "fire":
			rush_left = maxf(rush_left, plant.toad_overclock_ready_at - time)
		if rush_left > 0.0:
			rush_cost = (600 + ceili(rush_left) * 35) * (1 << mini(int(endless_shop.rush_wave_uses), 5))
	return {"exists":exists,"unlocked":unlocked,"ready":exists and reason.is_empty(),"left":left,"cooldown":cooldown,"name":String(data.get("name","")),"id":String(data.get("id","")),"path":int(data.get("path",0)),"unique":bool(data.get("unique",false)),"icon":String(data.get("icon","")),"summary":String(data.get("summary","")),"reason":reason,
		"rush_cost": rush_cost, "rush_ready": rush_cost > 0 and sun >= rush_cost}


func rush_active_skill(plant: Plant) -> bool:
	var status := active_skill_status(plant)
	if int(status.rush_cost) <= 0:
		return false
	if not status.rush_ready:
		deny("燃香催阵还缺 %d 香火" % (int(status.rush_cost) - sun), plant.pos)
		return false
	sun -= int(status.rush_cost)
	endless_shop.rush_wave_uses = int(endless_shop.rush_wave_uses) + 1
	plant.skill_ready_at = time
	match plant.type:
		"sky-mortar": plant.mortar_active_ready_at = time
		"vow-toad": plant.toad_overclock_ready_at = time
		"watch-bloom": additions.bloom_skill_ready_at = time
		"judge": unique_skill_ready_at = time
	if lantern_realm_tier > 0:
		update_lantern_realm(0.0)
	float_text(plant.pos + Vector2(0, -58), "燃香催阵 · 消耗 %d 香火" % int(status.rush_cost), Color("#ffde8b"), 18, 1.3)
	sfx("grant")
	return true


func activate_skill(plant: Plant) -> bool:
	var status:=active_skill_status(plant)
	if not status.ready:
		if status.unlocked:deny(String(status.reason),plant.pos)
		return false
	if plant.type not in ["judge","ember-cicada","watch-bloom","vow-toad","blank-orchid","ultimate-shooter","ultimate-cat","ultimate-lantern","ultimate-ember"] and (_mortar_aim_ultimate(plant, 1.6 * Geo.CELL_W)==null if plant.type=="ultimate-mortar" else (_mortar_aim(plant)==null if plant.type=="sky-mortar" else lane_target(plant)==null)):
		deny("暂时没有可攻击的恶客",plant.pos);return false
	plant.skill_ready_at=time+(0.0 if training and no_skill_cooldown else float(status.cooldown));plant.skill_cast_at=time;plant.action_at=time
	if plant.type=="watch-bloom":additions.cast_bloom(plant)
	elif plant.type=="ember-cicada":additions.cast_flare(plant)
	elif plant.type == "ultimate-lantern":
		_cast_lantern_dawn(plant)
		if tutorial != null and tutorial_lesson == 4:
			tutorial.step = "finishing"
			tutorial.done_t = 4.0
	elif plant.type=="vow-toad":additions.cycle_toad(plant);refresh_plant_buffs()
	elif plant.type=="blank-orchid":v072.cast_orchid(plant);refresh_plant_buffs()
	elif plant.type=="judge":
		unique_skill_ready_at=plant.skill_ready_at;plant.skill_effect_until=time+8;global_silence_until=maxf(global_silence_until,time+8)
		for ally in plants:
			ally.penalties.clear();ally.damage_penalty=0;ally.haste_penalty=0;ally.sleep_until=0;ally.sealed_until=0
			magic_effect("judge-cleanse",ally.pos+Vector2(0,-20),100,.8)
		for guest in zombies:guest.silence_until=maxf(guest.silence_until,global_silence_until)
		refresh_plant_buffs();magic_effect("judge-sanctuary",plant.pos,360,1.2);sfx("judge_skill")
	elif plant.type=="shooter":
		plant.skill_shots_left=130;plant.skill_next_shot_at=time;plant.burst.clear();plant.timer=0
		_update_sign_rain(plant);sfx("sign_rain")
	elif plant.type == "ultimate-shooter":
		plant.skill_shots_left = 110
		plant.skill_next_shot_at = time
		plant.burst.clear()
		plant.ult_burst_step = 0
		plant.timer = 0.0
		_update_siming_volley(plant)
		sfx("sign_rain")
	elif plant.type == "ultimate-cat":
		fox.cast(plant)
	elif plant.type == "ultimate-ember":
		plant.ember_ammo = UltimateRules.ember_ammo_cap(plant.ultimate_power)
		plant.ember_ready_at = -1.0
		plant.ember_reloaded_at = time
		_cleanse_ember_plant(plant)
		plant.ember_flare_at = time + 1.0
		plant.skill_effect_until = time + 1.0
		magic_effect("ember-flare-rise", plant.pos + Vector2(0, -40), 320.0, 1.0)
		sfx("cicada_shot")
	elif plant.type == "ultimate-mortar":
		plant.mortar_salvo_heavy = true
		plant.mortar_salvo_left = UltimateRules.mortar_heavy_count(plant.ultimate_power)
		plant.mortar_salvo_at = time
		plant.mortar_mega_at = -1.0
		_update_ultimate_mortar(plant, 0.0)
	else:
		plant.mortar_active_ready_at=plant.skill_ready_at;plant.mortar_burst_left=7;plant.mortar_burst_at=time
		plant.mortar_burst_aim=_mortar_aim(plant).pos;_update_mortar(plant,0)
	float_text(plant.pos+Vector2(0,-100),String(status.name),Color("#f2cb7c"),24,2)
	return true


func _update_mortar(plant: Plant, dt: float) -> void:
	if plant.mortar_burst_left > 0:
		while plant.mortar_burst_left > 0 and time + .00001 >= plant.mortar_burst_at:
			var target := _mortar_aim(plant)
			if target != null: plant.mortar_burst_aim = target.pos
			_mortar_launch(plant, plant.mortar_burst_aim, 300+50*_evolution_count(plant))
			plant.mortar_burst_left -= 1
			plant.mortar_burst_at += .25
		return
	if plant.mortar_followup_at >= 0:
		if time >= plant.mortar_followup_at:
			plant.mortar_followup_at = -1
			var target := _mortar_aim(plant)
			_mortar_launch(plant, target.pos if target != null else plant.mortar_followup_aim)
			plant.timer = 0
		return
	var interval: float = [6.9,6.2,5.5,4.8][plant.tier(1)] / plant.attack_rate()
	plant.timer = minf(interval, plant.timer + dt); plant.charge = plant.timer / interval
	if plant.timer < interval: return
	var target := _mortar_aim(plant)
	if target == null: return
	plant.timer = 0; _mortar_launch(plant, target.pos)
	if plant.tier(1) >= 3: plant.mortar_followup_at = time + .8; plant.mortar_followup_aim = target.pos


func _evolution_count(plant: Plant) -> int:
	return plant.tier(1)+plant.tier(2)+plant.tier(3)

func _mortar_launch(plant: Plant, aim: Vector2, heavy_damage: float = 0) -> void:
	var shot := Shot.new()
	shot.kind = "mortar"; shot.look = "mortar-heavy" if heavy_damage > 0 else "mortar-shell"
	shot.start = plant.pos + Vector2(0,-60); shot.pos = shot.start; shot.row = plant.row
	shot.tx = aim.x; shot.ty = aim.y - 14; shot.flight = 1.5
	shot.payload = {"ash": true, "mortar": true, "parallel": plant.tier(2) >= 3,
		"sight": plant.tier(3) >= 1, "air": plant.tier(3) >= 1 or plant.sees_air,
		"fragments": plant.tier(3) >= 2, "fragment_damage": 45 * plant.damage_multiplier()}
	shot.payload.fragment_base = 45 * (1.0 - plant.damage_penalty)
	var damage: float = heavy_damage if heavy_damage > 0 else float([185,265,345,475][plant.tier(2)]) * (.75 if plant.tier(1) >= 3 else 1.0)
	_prepare_shot(shot, plant, damage)
	shots.append(shot); plant.action_at = time; plant.recoil = 1.0
	magic_effect("v055-mortar-muzzle", plant.pos + Vector2(0,-60), 140 if heavy_damage > 0 else 110, .45)
	sfx("mortar_launch")

func _update_mortar_shot(shot: Shot, dt: float) -> void:
	shot.t+=dt
	var ascend_time := float(shot.payload.get("ascend_time", 0.45))
	var lock_lead := float(shot.payload.get("lock_lead", 0.25))
	if shot.t>=shot.flight-lock_lead and not bool(shot.payload.get("locked",false)):_lock_mortar(shot)
	if shot.t<ascend_time:shot.pos=shot.start.lerp(Vector2(shot.start.x,-100),shot.t/maxf(0.01,ascend_time))
	elif not bool(shot.payload.get("locked",false)):shot.pos=Vector2(shot.start.x,-100)
	else:shot.pos=Vector2(shot.tx,lerpf(-100,shot.ty,pow(clampf((shot.t-shot.flight+lock_lead)/maxf(0.01,lock_lead),0,1),1.15)))
	if shot.t>=shot.flight:_mortar_impact(shot)


func _mortar_impact(shot: Shot) -> void:
	if not bool(shot.payload.get("locked",false)):_lock_mortar(shot)
	shot.dead = true
	var center := Vector2(shot.tx, shot.ty + 14)
	if bool(shot.payload.get("ult_mortar", false)):
		if shot.uid == "":
			shot.uid = "s%d" % shot.get_instance_id()
		var prev_boss_token := ""
		if boss != null:
			prev_boss_token = String(boss.damage_token)
			if prev_boss_token.is_empty():
				boss.damage_token = "shot:" + shot.uid
		var radius := float(shot.payload.get("radius", Geo.CELL_W))
		var hits: Array[Zombie] = []
		var seen_boss := {}
		var target_count := 0
		for z in zombies:
			if not enemy_target(z) or z.pos.distance_to(center) > radius:
				continue
			hits.append(z)
			if z.boss_role == "body":
				var slot := int(z.boss_meta.get("encounter_slot", 0))
				if not seen_boss.has(slot):
					seen_boss[slot] = true
					target_count += 1
			else:
				target_count += 1
		var impact_dmg: float = float(shot.damage)
		if bool(shot.payload.get("solo_focus", false)) and target_count > 0 and target_count <= 2:
			impact_dmg *= 1.45
		var mega := bool(shot.payload.get("mega", false))
		var heavy := bool(shot.payload.get("heavy", false))
		var boss_cc := {}
		for z in hits:
			damage_zombie(z, impact_dmg, false, false, shot.src, "ash_mortar", true, "lob", shot.owner_uid, true)
			if enemy_target(z):
				if not z.is_large() and z.boss_role == "":
					move_zombie(z, float(shot.payload.get("knock", 0.25)), true)
				apply_guest_penalty(z, "speed", float(shot.payload.get("zone_slow", 0.30)), 2.5, "ultimate-mortar")
				apply_guest_penalty(z, "haste", float(shot.payload.get("zone_haste_pen", 0.25)), 2.5, "ultimate-mortar")
				if mega:
					if z.boss_role == "body" and boss != null:
						var slot := int(z.boss_meta.get("encounter_slot", 0))
						if not boss_cc.has(slot):
							boss_cc[slot] = true
							boss.control(1.0, z)
					else:
						try_hard_cc(z, 0.5 if z.is_large() else 1.0)
		var frag_count := int(shot.payload.get("frag_count", 0))
		if frag_count > 0:
			var frag_pierce := int(shot.payload.get("frag_pierce", 1))
			var frag_dmg := float(shot.payload.get("frag_damage", 75.0))
			var frag_base := float(shot.payload.get("frag_base", 75.0))
			for i in frag_count:
				var fragment := Shot.new()
				fragment.kind = "drift"
				fragment.look = "mortar-ult-frag"
				fragment.src = shot.src
				fragment.pos = center - Vector2(0, 24)
				fragment.row = shot.row
				fragment.dir = Vector2.from_angle(i * TAU / float(frag_count))
				fragment.speed = 700.0
				fragment.pierce_left = frag_pierce
				fragment.payload = {"sight": true, "true_sight": true, "air": true}
				fragment.base_damage = frag_base
				fragment.damage = frag_dmg
				fragment.owner_uid = shot.owner_uid
				fragment.lantern_buff = shot.lantern_buff
				shots.append(fragment)
		_spawn_mortar_scorch_ground(center, shot)
		if mega:
			magic_effect("mortar-mega-blast", center, 520.0, 1.05)
			request_hit_stop(0.11)
			shake = maxf(shake, 11.0)
			sfx("capstone")
		else:
			magic_effect("mortar-ult-blast", center, 330.0 if heavy else 275.0, 0.80 if heavy else 0.72)
			request_hit_stop(0.08 if heavy else 0.06)
			shake = maxf(shake, 8.0 if heavy else 6.5)
			sfx("mortar_impact")
		if boss != null:
			boss.damage_token = prev_boss_token
		return
	for z in zombies.duplicate():
		if not enemy_target(z) or (_guest_airborne(z) and not bool(shot.payload.get("air",false))): continue
		if z.pos.distance_to(center) <= Geo.CELL_W:
			damage_zombie(z, shot.damage, false, false, shot.src, "ash_mortar", bool(shot.payload.get("parallel",false)), "lob", shot.owner_uid, bool(shot.payload.get("sight",false)))
	if bool(shot.payload.get("fragments",false)):
		for i in 8:
			var fragment := Shot.new()
			fragment.kind = "drift"; fragment.look = "mortar-fragment"; fragment.src = shot.src
			fragment.pos = center - Vector2(0,24); fragment.row = shot.row
			fragment.dir = Vector2.from_angle(i * TAU / 8.0); fragment.speed = float(Content.PLANTS.shooter.shot.speed) * 2.0 / 3.0
			fragment.base_damage = float(shot.payload.get("fragment_base",45)); fragment.damage = float(shot.payload.fragment_damage); fragment.owner_uid = shot.owner_uid
			fragment.lantern_buff = shot.lantern_buff
			shots.append(fragment)
	magic_effect("v055-mortar-blast", center, 285 if shot.look == "mortar-heavy" else 230, .75)
	request_hit_stop(.075); shake = maxf(shake, 6); sfx("mortar_impact")

## v0.6.1 skills and independent attribute origins.
func _unique_skill_owner(type: String="judge") -> Plant:
	var owner:Plant=null
	for p in plants:
		if p.dead or p.type!=type or not Skills.unlocked(p):continue
		if p.skill_order<=0:skill_serial+=1;p.skill_order=skill_serial
		if owner==null or p.skill_order<owner.skill_order:owner=p
	return owner

func _update_sign_rain(plant: Plant) -> void:
	while plant.skill_shots_left>0 and time+.00001>=plant.skill_next_shot_at:
		var shot:=Shot.new();shot.row=plant.row;shot.pos=plant.pos+Vector2(24,-14+float(plant.skill_shots_left%3-1)*3)
		shot.speed=float(plant.def.shot.speed);shot.look="sign-rain"
		_prepare_shot(shot,plant,float(plant.def.shot.damage));shots.append(shot)
		plant.skill_shots_left-=1;plant.skill_next_shot_at+=.02;plant.action_at=time;plant.recoil=1
		if plant.skill_shots_left%5==0:magic_effect("sign-rain-muzzle",plant.pos+Vector2(20,-20),75,.15);sfx("shoot")

func _lock_mortar(shot: Shot) -> void:
	if bool(shot.payload.get("ult_mortar", false)):
		var owner: Plant = null
		for p in plants:
			if not p.dead and p.uid == shot.owner_uid:
				owner = p
				break
		var radius := float(shot.payload.get("radius", 1.4 * Geo.CELL_W))
		var mega := bool(shot.payload.get("mega", false))
		var target := _mortar_aim_ultimate(owner, radius, mega)
		if target != null:
			shot.tx = target.pos.x
			shot.ty = target.pos.y - 14.0
			shot.row = target.row
		shot.payload.locked = true
		if mega:
			magic_effect("mortar-mega-lock", Vector2(shot.tx, shot.ty + 14.0), Geo.CELL_W * 5.0, 0.45)
		else:
			magic_effect("mortar-lock", Vector2(shot.tx, shot.ty + 14.0), Geo.CELL_W * (3.2 if bool(shot.payload.get("heavy", false)) else 2.6), 0.25)
		return
	var target:Zombie=null;var score:=-1
	for candidate in zombies:
		if not enemy_target(candidate) or (_guest_airborne(candidate) and not bool(shot.payload.get("air",false))):continue
		var count:=0
		for other in zombies:
			if enemy_target(other) and (not _guest_airborne(other) or bool(shot.payload.get("air",false))) and candidate.pos.distance_squared_to(other.pos)<=Geo.CELL_W*Geo.CELL_W:count+=1
		if count>score:target=candidate;score=count
	if target!=null:shot.tx=target.pos.x;shot.ty=target.pos.y-14;shot.row=target.row
	shot.payload.locked=true
	magic_effect("mortar-lock",Vector2(shot.tx,shot.ty+14),Geo.CELL_W*2,.25)

func _judge_covers_guest(source: Plant, guest: Zombie) -> bool:
	if not plant_on_stage(source) or source.type!="judge" or source.sleep_until>time or source.sealed_until>time:return false
	if source.skill_effect_until>time:return true
	if guest.row==source.row and source.tier(2)>0:return true
	var wide:=source.tier(1)>=3 or source.tier(3)>=3
	if source.tier(2)>0 and not wide:return false
	var reach:=2 if wide else 1
	return absi(source.row-guest.row)<=reach and absf(source.pos.x-guest.pos.x)<=(reach+.5)*Geo.CELL_W

func _refresh_guest_attributes(z: Zombie, judge_sources = null) -> void:
	if not z.managed_slows and z.slow_t>0:
		Attr.put(z.attribute_penalties,"speed","legacy",z.slow_amount,z.slow_t,time);z.managed_slows=true
	if not z.managed_vulnerability and z.vuln_t>0:
		Attr.put(z.vulnerability_sources,"body","legacy",z.vuln,z.vuln_t,time);z.managed_vulnerability=true
	if not z.attribute_penalties.is_empty():
		z.attribute_penalties.erase("judge:speed")
	for source in (plants if judge_sources == null else judge_sources):
		if source.type=="judge" and source.tier(2)>0 and _judge_covers_guest(source,z) and (source.tier(2)>=2 or not z.is_large()):
			var strength:=.4 if source.skill_effect_until>time else float(Upgrades.EFFECTS.judge.slow[source.tier(2)])
			Attr.put(z.attribute_penalties,"speed","judge",strength,.05,time)
	if not z.attribute_penalties.is_empty(): Attr.prune(z.attribute_penalties,time)
	if not z.attribute_bonuses.is_empty(): Attr.prune(z.attribute_bonuses,time)
	if not z.vulnerability_sources.is_empty(): Attr.prune(z.vulnerability_sources,time)
	if z.managed_slows or not z.attribute_penalties.is_empty():
		z.managed_slows=true
		z.slow_amount=1.0-Attr.penalty(z.attribute_penalties,"speed",time);z.slow_t=Attr.remaining(z.attribute_penalties,"speed",time)
	if z.managed_vulnerability or not z.vulnerability_sources.is_empty():
		z.managed_vulnerability=true
		z.vuln=guest_vulnerability(z)-1;z.vuln_t=Attr.remaining(z.vulnerability_sources,"body",time)

func guest_status_lines(z: Zombie) -> Array:
	var lines: Array = []
	var soft := Color("#e1aa83")
	var bright := Color("#b9d4aa")
	var move:=guest_attribute_factor(z,"speed")
	if absf(move-1.0)>.009: lines.append({"text":"移速 %+.0f%%" % ((move-1)*100.0),"ink":bright if move>1 else soft})
	var bite:=guest_attribute_factor(z,"damage")
	if absf(bite-1.0)>.009: lines.append({"text":"攻击 %+.0f%%" % ((bite-1)*100.0),"ink":bright if bite>1 else soft})
	var vulnerable:=guest_vulnerability(z)
	if vulnerable>1.009: lines.append({"text":"受到的伤害 +%.0f%%" % ((vulnerable-1)*100.0),"ink":soft})
	var armor_vulnerable:=guest_vulnerability(z,true)
	if z.armor>0 and armor_vulnerable>vulnerable+.009: lines.append({"text":"护具受到的伤害 +%.0f%%" % ((armor_vulnerable-1)*100.0),"ink":soft})
	if z.burn_t>0: lines.append({"text":"灼烧 · %.1f 秒" % z.burn_t,"ink":soft})
	if z.bleed_t>0: lines.append({"text":"流血 · %.1f 秒" % z.bleed_t,"ink":soft})
	if z.stun_t>0: lines.append({"text":"眩晕 · %.1f 秒" % z.stun_t,"ink":soft})
	if z.suppress_t>0: lines.append({"text":"增益受限 · %.1f 秒" % z.suppress_t,"ink":soft})
	if z.fox_linked: lines.append({"text":"牵魂印","ink":Color("#efa983")})
	if z.charmed_until > time: lines.append({"text":"九尾魅阵 · 倒戈 %.1f 秒" % (z.charmed_until-time),"ink":Color("#ecabd6")})
	if z.revealed_tier >= 4: lines.append({"text":"曜魂印 · 永久看破，碎甲引发爆炸","ink":Color("#ffb35c")})
	if lines.is_empty(): lines.append({"text":"当前没有额外状态","ink":Color("#b9ab95")})
	return lines

func _guest_bonus(z: Zombie, kind: String) -> float:
	var bonus := 0.0 if z.attribute_bonuses.is_empty() else Attr.bonus(z.attribute_bonuses, kind, time) - 1.0
	if kind=="speed" and z.rage_t>0 and z.suppress_t<=0:bonus+=maxf(0,z.rage_mult-1)
	if kind=="speed" and z.armor>0 and (z.type!="reedboat" or z.water_entered):bonus+=maxf(0,float(z.def.get("armor_speed",1))-1)
	return 1.0+bonus

func _lantern_enemy_speed_factor() -> float:
	return (0.8 if lantern_realm_tier >= 3 else 1.0) * (0.65 if is_dawn_active() else 1.0)


func guest_attribute_factor(z: Zombie, kind: String, form_bonus: float = 0.0) -> float:
	var penalty:=Attr.penalty(z.attribute_penalties,kind,time)
	if kind=="speed" and z.attribute_penalties.is_empty() and z.slow_t>0:penalty=1.0-z.slow_amount
	if kind == "speed" and z.boss_role == "" and enemy_target(z):
		penalty *= _lantern_enemy_speed_factor()
	return (_guest_bonus(z,kind)+form_bonus)*penalty*(chapter.haste_multiplier(z) if kind=="speed" else 1.0)

func guest_vulnerability(z: Zombie, armor: bool = false) -> float:
	if z.vulnerability_sources.is_empty() and z.revealed_tier < 2 and (not armor or time >= z.armor_vuln_until):
		return 1.0 + z.vuln if not z.managed_vulnerability and z.vuln_t > 0.0 else 1.0
	var by_source:Dictionary={}
	for effect in z.vulnerability_sources.values():
		if float(effect.get("until",0))<=time or (String(effect.kind)=="armor" and not armor):continue
		by_source[effect.source]=maxf(float(by_source.get(effect.source,0)),float(effect.amount))
	if not z.managed_vulnerability and z.vulnerability_sources.is_empty() and z.vuln_t>0:by_source.legacy=z.vuln
	if z.revealed_tier >= 4:
		by_source["ember-cicada"] = maxf(float(by_source.get("ember-cicada", 0.0)), UltimateRules.ember_body_vuln(z.revealed_power))
	elif z.revealed_tier >= 3:
		by_source["ember-cicada"] = maxf(float(by_source.get("ember-cicada", 0.0)), .25)
	if armor and z.revealed_tier >= 4:
		by_source["ember-cicada"] = maxf(float(by_source.get("ember-cicada", 0.0)), UltimateRules.ember_armor_vuln(z.revealed_power))
	elif armor and z.revealed_tier >= 2:
		by_source["ember-cicada"] = maxf(float(by_source.get("ember-cicada", 0.0)), .5)
	if armor and time<z.armor_vuln_until:by_source.needle=maxf(float(by_source.get("needle",0)),z.armor_vuln_amount)
	var factor:=1.0
	for value in by_source.values():factor*=1.0+float(value)
	return factor

func _torch_give_pierce(shot: Shot, tier: int) -> void:
	if tier<=0 or shot.kind not in ["pea","star","homing","drift"] or shot.relay_original in ["lob","area_echo"]:return
	if not shot.torch_checked_pierce:
		shot.torch_checked_pierce=true
		shot.torch_natural_pierce=shot.pierce_all or shot.pierce_left>0 or shot.hits_left>1 or shot.retarget>0
	if shot.torch_natural_pierce or tier<=shot.torch_pierce_tier:return
	shot.torch_pierce_tier=tier;shot.pierce_left=int(Upgrades.EFFECTS.torch.pierce_count[tier]);shot.pierce_factors=Upgrades.EFFECTS.torch.pierce_factors[tier].duplicate()
	if shot.kind=="homing":shot.hits_left=shot.pierce_left+1

func apply_guest_penalty(z: Zombie, kind: String, reduction: float, duration: float, source: String) -> void:
	if not enemy_target(z) or kind not in ["damage","haste","speed"]:return
	if kind=="speed":z.managed_slows=true
	Attr.put(z.attribute_penalties,kind,source,clampf(reduction,0,.95),duration,time)
	_refresh_guest_attributes(z)

func _torch_hit_factor(shot: Shot) -> float:
	if shot.torch_pierce_tier<=0:return 1.0
	var factors:Array=Upgrades.EFFECTS.torch.pierce_factors[shot.torch_pierce_tier]
	return float(factors[mini(shot.torch_hit_count,factors.size()-1)])

func heal_plant(plant: Plant, amount: float, continuous: bool = false, reach_submerged: bool = false) -> float:
	if plant==null or plant.dead or (not reach_submerged and not chapter.deck_exposed(plant)) or amount<=0:return 0.0
	var actual:=minf(maxf(0,plant.max_hp-plant.hp),amount)
	plant.hp+=actual
	vital_numbers.record(plant.uid,plant.pos,actual,true,continuous,float(plant.def.get("sprite_h",100)))
	return actual

func heal_zombie(guest: Zombie, amount: float, continuous: bool = false) -> float:
	if guest==null or not guest.alive() or amount<=0:return 0.0
	var actual:=minf(maxf(0,guest.max_hp-guest.hp),amount)
	guest.hp+=actual
	vital_numbers.record(guest.uid,guest.pos,actual,true,continuous,float(guest.def.get("sprite_h",100)))
	return actual
