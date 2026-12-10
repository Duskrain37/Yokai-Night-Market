## Shenhuo entities, shared boss marks, and charm combat for 焚夜九尾.
extends RefCounted

const Rules = preload("res://data/ultimates.gd")
const THREATS := ["artisan", "dreambell", "shield-envoy", "incense-thief",
	"matchmaker", "tamer", "reed-shot", "curtain-effigy"]
const ARRAY_SECONDS := 6.0
const LINK_PULSE_SECONDS := .32
const LINK_PULSE_LIMIT := 72
const CHARM_REACH := 48.0

var _owner: WeakRef
var _slash_fx_at := -1.0
var _charmed: Array = []
var link_sequence := 0


func _init(sim) -> void:
	_owner = weakref(sim)


func reset() -> void:
	_slash_fx_at = -1.0
	_charmed.clear()
	link_sequence = 0


func init_spirits(plant) -> void:
	plant.fox_spirits.clear()
	var count := Rules.fox_spirit_count(plant.ultimate_power)
	for i in count:
		var angle := i * TAU / count
		plant.fox_spirits.append({"id": i, "pos": guard_position(plant, angle),
			"angle": angle, "target_uid": "", "slash_cd": 0.0, "trail": [], "orbit": false})


func guard_position(plant, angle: float) -> Vector2:
	return plant.pos + Vector2(0, -40) + Vector2.from_angle(angle) * Vector2(37, 21)


func canonical_target(guest):
	if guest.boss_role != "body":
		return guest
	var sim = _owner.get_ref()
	if sim.boss == null:
		return guest
	var encounter = sim.boss.owner_of(guest) if sim.boss.has_method("owner_of") else sim.boss
	if encounter.body_targets.is_empty():
		return guest
	return encounter.body_targets[0]


func matching_proxies(guest) -> Array:
	var sim = _owner.get_ref()
	if guest.boss_role != "body" or sim.boss == null:
		return [guest]
	var encounter = sim.boss.owner_of(guest) if sim.boss.has_method("owner_of") else sim.boss
	return encounter.body_targets if not encounter.body_targets.is_empty() else [guest]


func targets(linked_only := false) -> Array:
	var sim = _owner.get_ref()
	var result: Array = []
	var seen: Dictionary = {}
	for guest in sim.zombies:
		if not sim.enemy_target(guest):
			continue
		var canonical = canonical_target(guest)
		if (canonical != guest and not sim.enemy_target(canonical)) or (linked_only and not canonical.fox_linked) or seen.has(canonical.uid):
			continue
		seen[canonical.uid] = true
		result.append(canonical)
	return result


func _priority(guest) -> int:
	if guest.type in THREATS:
		return 2
	return int(guest.boss_role == "body" or guest.def.get("tier", "") == "h")


static func _target_first(a: Array, b: Array) -> bool:
	if a[1] != b[1]:
		return a[1] > b[1]
	if not is_equal_approx(a[2], b[2]):
		return a[2] < b[2]
	return a[3] < b[3]


func _charm_first(a, b) -> bool:
	var high_a: bool = a.def.get("tier", "") == "h"
	var high_b: bool = b.def.get("tier", "") == "h"
	if high_a != high_b:
		return high_a
	var dps_a := float(a.def.get("dps", 40.0))
	var dps_b := float(b.def.get("dps", 40.0))
	if not is_equal_approx(dps_a, dps_b):
		return dps_a > dps_b
	if not is_equal_approx(a.pos.x, b.pos.x):
		return a.pos.x < b.pos.x
	return String(a.uid) < String(b.uid)


func step_plant(plant, dt: float) -> void:
	var sim = _owner.get_ref()
	if plant.fox_array_end_at > 0.0 and sim.time >= plant.fox_array_end_at:
		plant.fox_array_end_at = -10.0
		detonate(plant)
	if plant.fox_spirits.is_empty():
		init_spirits(plant)
	var on_duty: bool = sim.plant_on_stage(plant) and plant.sleep_until <= sim.time and plant.sealed_until <= sim.time \
		and plant.transplant_until <= sim.time and not sim.shore.transit(plant)
	var available: Array = []
	if on_duty:
		for guest in targets():
			available.append([guest, _priority(guest), guest.pos.x, String(guest.uid)])
	available.sort_custom(_target_first)
	var locks: Dictionary = {}
	for tail: Dictionary in plant.fox_spirits:
		var target = null
		for entry: Array in available:
			var candidate = entry[0]
			var cap := 5 if candidate.boss_role == "body" else 3
			if sim.enemy_target(candidate) and int(locks.get(candidate.uid, 0)) < cap:
				target = candidate
				locks[candidate.uid] = int(locks.get(candidate.uid, 0)) + 1
				break
		_step_spirit(plant, tail, target, dt, on_duty)


func _step_spirit(plant, tail: Dictionary, target, dt: float, on_duty: bool) -> void:
	var sim = _owner.get_ref()
	var next_uid := String(target.uid) if target != null else ""
	if next_uid != tail.target_uid:
		tail.target_uid = next_uid
		tail.orbit = false
	tail.angle = fposmod(float(tail.angle) + dt * 5.2, TAU)
	if on_duty:
		tail.slash_cd = maxf(-dt, float(tail.slash_cd) - dt)
	var at: Vector2 = tail.pos
	if target == null:
		tail.pos = at.move_toward(guard_position(plant, tail.angle), 880.0 * dt)
	else:
		var center: Vector2 = target.pos + Vector2(0, -24)
		var gap: float = at.distance_to(center)
		var circling: bool = gap <= 48.0 or (bool(tail.get("orbit", false)) and gap <= 68.0)
		tail.orbit = circling
		if circling:
			var radius := 38.0 + posmod(int(tail.id), 5) * 3.5
			var aim := center + Vector2.from_angle(tail.angle) * Vector2(radius, radius * .68)
			tail.pos = at.move_toward(aim, 880.0 * dt)
			if float(tail.slash_cd) <= .000001:
				tail.slash_cd = maxf(0.0, float(tail.slash_cd) + .3 / maxf(.01, plant.attack_rate()))
				_slash(plant, target, int(tail.id))
		else:
			var flight := (center - at).normalized().rotated(sin(float(tail.angle)) * .23)
			tail.pos = at + flight * minf(gap, 880.0 * dt)
	var trail: Array = tail.trail
	trail.append(at)
	if trail.size() > 8:
		trail.pop_front()


func _attack(guest, raw: float, owner_uid: String, key: String, token: String,
		continuous: bool, delivery := "homing") -> float:
	var sim = _owner.get_ref()
	if guest.boss_role != "body" or sim.boss == null:
		return sim.damage_zombie(guest, raw, continuous, false, "ultimate-cat", key, false, delivery, owner_uid, true)
	var previous := String(sim.boss.damage_token)
	sim.boss.damage_token = token
	var dealt: float = sim.damage_zombie(guest, raw, continuous, false, "ultimate-cat", key, false, delivery, owner_uid, true)
	sim.boss.damage_token = previous
	return dealt


func _slash(plant, target, spirit_id: int) -> void:
	var sim = _owner.get_ref()
	var raw: float = Rules.fox_slash_damage(plant.ultimate_power) * plant.damage_multiplier()
	var token := "fox-slip:%s:%d:%.6f" % [plant.uid, spirit_id, sim.time]
	if _attack(target, raw, plant.uid, "", token, false) > 0.0 and sim.enemy_target(target):
		add_link_stack(target)
	plant.action_at = sim.time
	if sim.time >= _slash_fx_at:
		sim.magic_effect("fox-slash", target.pos + Vector2(0, -24), 86, .27)
		_slash_fx_at = sim.time + .10


func add_link_stack(guest) -> void:
	var sim = _owner.get_ref()
	var target = canonical_target(guest)
	if not sim.enemy_target(target):
		return
	target.fox_link_stacks += 1
	if target.fox_link_stacks < 3:
		for proxy in matching_proxies(target):
			proxy.fox_link_stacks = target.fox_link_stacks
		return
	target.fox_link_stacks = 0
	if sim.time + .000001 >= target.fox_link_cc_at + 5.0:
		if sim.try_hard_cc(target, .4 if target.is_large() or target.boss_role == "body" else .8):
			target.fox_link_cc_at = sim.time
	for proxy in matching_proxies(target):
		proxy.fox_link_stacks = 0
		proxy.fox_link_cc_at = target.fox_link_cc_at
		if not proxy.fox_linked:
			proxy.fox_linked = true
			sim.apply_vulnerable(proxy, 1.0e12, .40 if proxy.is_large() or proxy.boss_role == "body" else .25, "ultimate-cat")


func clear_link(guest) -> void:
	guest.fox_link_stacks = 0
	guest.fox_linked = false
	guest.fox_link_cc_at = -10.0
	guest.vulnerability_sources.erase("ultimate-cat:body")


func relay_damage(guest, actual: float, event_key: String) -> void:
	var sim = _owner.get_ref()
	if actual <= 0.0 or event_key == "fox_link" or guest.charmed_until > sim.time:
		return
	var fox = null
	for plant in sim.plants:
		if plant.type == "ultimate-cat" and not plant.dead:
			fox = plant
			break
	if fox == null:
		return
	var origin = canonical_target(guest)
	var peers := targets(true)
	peers.erase(origin)
	var source: Vector2 = guest.pos
	var nearest: Array = []
	var distances: Array[float] = []
	for peer in peers:
		var point: Vector2 = peer.pos
		var distance := point.distance_squared_to(source)
		if distances.size() == 4 and distance > distances.back():
			continue
		var index := distances.bsearch(distance)
		distances.insert(index, distance)
		nearest.insert(index, peer)
		if nearest.size() > 4:
			distances.pop_back()
			nearest.pop_back()
	# Preserve the old sort order for equal distances, including a tie for third.
	for i in mini(3, maxi(0, distances.size() - 1)):
		if distances[i] == distances[i + 1]:
			peers.sort_custom(func(a, b): return a.pos.distance_squared_to(source) < b.pos.distance_squared_to(source))
			nearest = peers
			break
	var raw := actual * Rules.fox_link_rate(fox.ultimate_power)
	link_sequence += 1
	for i in mini(3, nearest.size()):
		var other = nearest[i]
		var token := "fox-link:%d:%s:%.6f" % [link_sequence, other.uid, sim.time]
		_attack(other, raw, fox.uid, "fox_link", token, true)
		sim.fox_link_pulses.append({"from": source, "to": other.pos,
			"at": sim.time, "until": sim.time + LINK_PULSE_SECONDS})
		if sim.fox_link_pulses.size() > LINK_PULSE_LIMIT:
			sim.fox_link_pulses.pop_front()


func cast(plant) -> void:
	var sim = _owner.get_ref()
	plant.fox_array_end_at = sim.time + ARRAY_SECONDS
	plant.skill_effect_until = plant.fox_array_end_at
	var candidates: Array = []
	for guest in sim.zombies:
		if not sim.enemy_target(guest):
			continue
		if guest.is_large() or guest.boss_role == "body":
			sim.apply_guest_penalty(guest, "haste", .50, ARRAY_SECONDS, "fox-charm")
			sim.apply_vulnerable(guest, ARRAY_SECONDS, .30, "fox-charm")
		elif guest.boss_role.is_empty() and not sim._guest_airborne(guest) and not sim._zombie_over_water(guest):
			candidates.append(guest)
	candidates.sort_custom(_charm_first)
	for i in mini(Rules.fox_charm_count(plant.ultimate_power), candidates.size()):
		var guest = candidates[i]
		guest.charmed_until = plant.fox_array_end_at
		guest.charmed_owner_uid = plant.uid
		guest.eating = false
		guest.eat_bite = 0.0
		guest.vault_t = 0.0
		guest.vault_arc = 0.0
		guest.reed_stationary = false
		guest.gust_left = 0.0
		guest.reverse_t = 0.0
		guest.pull_row = -1
		for tail: Dictionary in plant.fox_spirits:
			if tail.target_uid == guest.uid:
				tail.target_uid = ""
				tail.orbit = false
	sim.magic_effect("fox-cast", plant.pos, 420, 1.25)
	sim.sfx("judge_skill")


func detonate(plant) -> void:
	var sim = _owner.get_ref()
	var network := targets(true)
	var scale := 1.0 + minf(1.5, .15 * network.size())
	var power := clampi(plant.ultimate_power, Rules.MIN_POWER, Rules.MAX_POWER)
	var raw := (800.0 + (power - 40) * 20.0) * scale
	for guest in network:
		var token := "fox-array:%s:%s:%.6f" % [plant.uid, guest.uid, sim.time]
		_attack(guest, raw, plant.uid, "fox_link", token, false, "area")
		sim.magic_effect("fox-detonation", guest.pos, 142.0, .78)
	if not network.is_empty():
		sim.sfx("capstone")


func prepare_duels() -> bool:
	var sim = _owner.get_ref()
	var now: float = sim.time
	_charmed.clear()
	for guest in sim.zombies:
		if guest.charmed_until > now and guest.alive():
			_charmed.append(guest)
	return not _charmed.is_empty()


func _bite_pose(guest, dt: float) -> void:
	guest.eating = true
	guest.chomp += dt
	guest.eat_bite = 0.5 + 0.5 * sin(guest.chomp * TAU * 3.0)


func step_charmed(guest, dt: float, judge_sources: Array) -> void:
	var sim = _owner.get_ref()
	guest.hurt = maxf(0.0, guest.hurt - dt)
	guest.stun_t = maxf(0.0, guest.stun_t - dt)
	guest.burn_t = maxf(0.0, guest.burn_t - dt)
	guest.bleed_t = maxf(0.0, guest.bleed_t - dt)
	guest.bomb_t = maxf(0.0, guest.bomb_t - dt)
	if guest.bomb_t <= 0.0:
		guest.bomb_damage = 0.0
	sim._refresh_guest_attributes(guest, judge_sources)
	sim.update_marks(guest, dt)
	if guest.terrain_hop_from != guest.terrain_hop_to:
		guest.object_hop = maxf(0.0, guest.object_hop - dt)
		guest.pos.x = lerpf(guest.terrain_hop_from, guest.terrain_hop_to, 1.0 - guest.object_hop / .34)
		if guest.object_hop <= 0.0:
			guest.terrain_hop_from = guest.terrain_hop_to
		return
	var target = null
	var best := CHARM_REACH
	for other in sim.zombies:
		if not sim.enemy_target(other) or other.row != guest.row or sim._guest_airborne(other):
			continue
		if not other.boss_role.is_empty() and other.boss_role != "body":
			continue
		var gap: float = other.pos.x - guest.pos.x
		if gap >= -8.0 and absf(gap) <= best:
			target = other
			best = absf(gap)
	if target != null:
		_bite_pose(guest, dt)
		var dps := maxf(45.0, float(guest.def.get("dps", 40.0))) * 2.5
		_attack(target, dps * dt, guest.charmed_owner_uid, "fox_bite",
			"fox-bite:%s:%.6f" % [guest.uid, sim.time], true, "")
		return
	guest.eating = false
	guest.eat_bite = 0.0
	var step: float = guest.speed * 1.25 * sim.chapter.route_speed_factor(guest) * dt
	var next_x: float = minf(Geo.RETREAT_MAX_X, guest.pos.x + step)
	if sim.level.get("map", "") == "cavern" and guest.row == int(sim.shore.state.gate_row) \
			and sim.time < float(sim.shore.state.gate_until) and guest.pos.x <= sim.shore.CAVE_GATE_X:
		next_x = minf(next_x, sim.shore.CAVE_GATE_X)
	guest.pos.x = next_x
	guest.scene_walk_distance += step
	guest.anim += dt * 1.25
	if guest.scene_route_active and guest.pos.x >= sim.chapter.route_right(guest):
		guest.scene_route_active = false
		guest.row = guest.scene_route_from
		guest.pos.y = sim.row_y(guest.row)
	else:
		sim.chapter.step_route(guest)
	sim._update_water_pose(guest, dt)
	var col := floori((guest.pos.x - Geo.BOARD_X) / Geo.CELL_W)
	if col >= 0 and col < Geo.COLS and sim.tile_at(col, guest.row).kind in ["pit", "obstacle"]:
		var safe_col := col + 1
		while safe_col < Geo.COLS and sim.tile_at(safe_col, guest.row).kind in ["pit", "obstacle"]:
			safe_col += 1
		guest.terrain_hop_from = guest.pos.x
		guest.terrain_hop_to = minf(Geo.RETREAT_MAX_X, Geo.BOARD_X + (safe_col + .04) * Geo.CELL_W)
		guest.object_hop = .34


func retaliate(guest, dt: float) -> bool:
	var sim = _owner.get_ref()
	if _charmed.is_empty() or sim._guest_airborne(guest):
		return false
	var target = null
	var best := CHARM_REACH
	for ally in _charmed:
		if not ally.alive() or ally.row != guest.row:
			continue
		var gap: float = guest.pos.x - ally.pos.x
		if gap >= -8.0 and absf(gap) <= best:
			target = ally
			best = absf(gap)
	if target == null:
		return false
	_bite_pose(guest, dt)
	var dps: float = float(guest.def.get("dps",40.0)) * guest.endless_dps_mul * sim.guest_attribute_factor(guest,"haste")
	sim.damage_zombie(target, dps * dt, true, false, "", "fox_duel", false, "", "", true, false, false, true)
	return true
