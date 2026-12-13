## Shared evolution formulas and definitions for the simulation and its views.
class_name Ultimates
extends RefCounted

const SURVIVE_SECONDS_PER_WISH := 10.0
const DAMAGE_PER_WISH := 500.0
const INCENSE_PER_WISH := 50.0
const MIN_PLANT_WISH := 100
const BASE_COST := 16000
const MIN_COST := 2000
const MAX_A_DISCOUNT := 10000
const MAX_B_DISCOUNT := 4000
const MIN_POWER := 40
const MAX_POWER := 100
const MAX_ENDLESS_POWER := 115

const DEFINITIONS := {
	"shooter": {
		"ultimate_type": "ultimate-shooter",
		"name": "万应司命",
		"skill_id": "siming-volley",
		"skill_name": "掌万签",
		"banner_title": "万应归位 · 司命降世",
		"sacrifice_fx": "siming-sacrifice", "arrival_fx": "siming-arrival", "accent": "#e6a34f",
	},
	"cat": {
		"ultimate_type": "ultimate-cat",
		"name": "焚夜九尾",
		"skill_id": "fox-charm-array",
		"skill_name": "九尾魅阵",
		"banner_title": "九尾齐现 · 妖火焚夜",
		"sacrifice_fx": "fox-sacrifice", "arrival_fx": "fox-arrival", "accent": "#f37865",
	},
	"lantern": {
		"ultimate_type": "ultimate-lantern",
		"name": "不夜灯尊",
		"skill_id": "lantern-dawn",
		"skill_name": "点亮天明",
		"banner_title": "华灯凌霄 · 不夜天成",
		"sacrifice_fx": "lantern-sacrifice", "arrival_fx": "lantern-arrival", "accent": "#ffcc70",
	},
	"ember-cicada": {
		"ultimate_type": "ultimate-ember",
		"name": "曜夜金蝉",
		"skill_id": "ember-daybreak",
		"skill_name": "曜照长夜",
		"banner_title": "金蝉蜕壳 · 曜破长夜",
		"sacrifice_fx": "ember-sacrifice", "arrival_fx": "ember-arrival", "accent": "#ff8a3d",
	},
	"sky-mortar": {
		"ultimate_type": "ultimate-mortar",
		"name": "鸣霄神炮",
		"skill_id": "mortar-thunder",
		"skill_name": "九霄鸣雷",
		"banner_title": "雷火贯霄 · 鸣霄炮降",
		"sacrifice_fx": "mortar-sacrifice", "arrival_fx": "mortar-arrival", "accent": "#d98448",
	},
}

static func has_ultimate(type: String) -> bool:
	return DEFINITIONS.has(type)

static func base_damage(power: int) -> int:
	return 25 + _steps(power, 2.0)

static func homing_count(power: int) -> int:
	return 16 + _steps(power, 3.0)

static func heavy_damage(power: int) -> int:
	return 2 * base_damage(power)

static func cooldown(power: int) -> int:
	return 40 - _steps(power, 6.0)


static func _steps(power: int, step: float) -> int:
	return floori((clampi(power, MIN_POWER, MAX_ENDLESS_POWER) - MIN_POWER) / step)


static func fox_spirit_count(power: int) -> int:
	return 5 + _steps(power, 15.0)


static func fox_slash_damage(power: int) -> int:
	return 40 + _steps(power, 3.0) * 2


static func fox_link_rate(power: int) -> float:
	return 0.12 + _steps(power, 6.0) * 0.01


static func fox_cooldown(power: int) -> int:
	return 48 - _steps(power, 5.0)


static func fox_charm_count(power: int) -> int:
	return 4 + _steps(power, 10.0)


static func fox_detonation_base_damage(power: int) -> int:
	return 800 + (clampi(power, MIN_POWER, MAX_ENDLESS_POWER) - MIN_POWER) * 20


static func lantern_incense(power: int) -> int:
	return 400 + _steps(power, 2.0) * 10


static func lantern_damage_bonus(power: int) -> float:
	return 0.20 + _steps(power, 4.0) * 0.01


static func lantern_haste_bonus(power: int) -> float:
	return 0.20 + _steps(power, 6.0) * 0.01


static func lantern_save_cost(power: int) -> int:
	return 500 - _steps(power, 6.0) * 25


static func lantern_save_cooldown(power: int) -> int:
	return 12 - _steps(power, 10.0)


static func lantern_dawn_cooldown(power: int) -> int:
	return 65 - _steps(power, 4.0)


static func lantern_dawn_duration(power: int) -> int:
	return 7 + _steps(power, 15.0)


static func ember_ammo_cap(power: int) -> int:
	return 8 + _steps(power, 15.0)


static func ember_hit_damage(power: int) -> int:
	return 140 + _steps(power, 2.0) * 3


static func ember_molt_damage(power: int) -> int:
	return 350 + _steps(power, 2.0) * 8


static func ember_burn_dps(power: int) -> int:
	return 60 + _steps(power, 2.0) * 2


static func ember_body_vuln(power: int) -> float:
	return 0.30 + _steps(power, 12.0) * 0.02


static func ember_armor_vuln(power: int) -> float:
	return 0.60 + _steps(power, 6.0) * 0.04


static func ember_cooldown(power: int) -> int:
	return 48 - _steps(power, 5.0)


static func ember_flare_damage(power: int) -> int:
	return 600 + _steps(power, 1.0) * 15


static func mortar_shell_damage(power: int) -> int:
	return 420 + _steps(power, 2.0) * 12


static func mortar_frag_damage(power: int) -> int:
	return 75 + _steps(power, 3.0) * 4


static func mortar_zone_tick_damage(power: int) -> int:
	return 45 + _steps(power, 2.0) * 2


static func mortar_heavy_count(power: int) -> int:
	return 9 + _steps(power, 15.0)


static func mortar_heavy_damage(power: int) -> int:
	return 2 * mortar_shell_damage(power)


static func mortar_mega_damage(power: int) -> int:
	return 4 * mortar_shell_damage(power)


static func mortar_cooldown(power: int) -> int:
	return 52 - _steps(power, 4.0)
