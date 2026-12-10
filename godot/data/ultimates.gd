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
}

static func has_ultimate(type: String) -> bool:
	return DEFINITIONS.has(type)

static func base_damage(power: int) -> int:
	return 25 + floori((clampi(power, MIN_POWER, MAX_POWER) - MIN_POWER) / 2.0)

static func homing_count(power: int) -> int:
	return 16 + floori((clampi(power, MIN_POWER, MAX_POWER) - MIN_POWER) / 3.0)

static func heavy_damage(power: int) -> int:
	return 2 * base_damage(power)

static func cooldown(power: int) -> int:
	return 40 - floori((clampi(power, MIN_POWER, MAX_POWER) - MIN_POWER) / 6.0)


static func _steps(power: int, step: float) -> int:
	return floori((clampi(power, MIN_POWER, MAX_POWER) - MIN_POWER) / step)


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
