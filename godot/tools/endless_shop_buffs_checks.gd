extends RefCounted

const Effects = preload("res://scripts/endless_shop_buffs.gd")
const ContentRules = preload("res://data/endless_shop.gd")
const Ult = preload("res://data/ultimates.gd")
const Skills = preload("res://data/active_skills.gd")
static func _shop(sim: Sim, id: String) -> void:
	sim.endless_shop.open = true
	sim.endless_shop.shelves = [id]
	sim.endless_shop.sold = [false]
	sim.sun = 200000


static func _buy(sim: Sim, id: String, target = null) -> bool:
	_shop(sim, id)
	var result := sim.buy_endless_item(0, {} if target == null else {"target": target})
	sim.close_endless_shop()
	return result


static func _model(difficulty := "easy") -> Sim:
	var sim := Sim.new()
	sim.setup(Content.get_level(1), ["shooter", "cat", "lantern", "blank-orchid", "sky-mortar", "watch-bloom"], difficulty, 656)
	sim.time = 55.0
	sim.enter_endless(true)
	sim.endless_wave = 8
	sim.endless_cleared_waves = 8
	sim.endless_shop.k = 2
	return sim


static func run(check: Callable) -> void:
	var _check := func(value: bool, label: String): check.call(label, value)
	var sim := _model()
	_check.call(not Effects.eligible(sim, "wish_candles"), "candles unavailable without a willing plant")
	var flowers: Array[Sim.Plant] = []
	for i in 8:
		var plant := sim.place_free("shooter", i, 1)
		plant.hp = 3.0
		flowers.append(plant)
	var signer := flowers[0]
	sim.attach_shell(signer)
	signer.shell = 50.0
	signer.upgrades[3] = 3
	_check.call(_buy(sim, "armor_reforge"), "reforge bought through shop")
	_check.call(flowers.all(func(p): return p.hp == p.max_hp) and flowers.filter(func(p): return p.shell > 0).size() == 7 		and signer.shell == signer.shell_max, "reforge heals all and adds six extra shells")
	_check.call(_buy(sim, "wish_candles") and signer.wish_a1 == 80 and flowers[1].wish_a1 == 0, "only wish-enabled plant accrues candles")

	sim.breach(sim.spawn_zombie("ghost", 3))
	_shop(sim, "restore_guardian")
	_check.call(sim.endless_shop_choices(0).size() == 1 and sim.endless_shop_choices(0)[0].key == 3, "spent guardian lane is eligible")
	_check.call(not sim.buy_endless_item(0, {"target": 0}), "can't buy a ready guardian")
	_check.call(sim.buy_endless_item(0, {"target": 3}) and sim.mowers[3].ready and not sim.mowers[3].active 		and not sim.mowers[3].triggered and sim.mowers[3].x == Geo.MOWER_X, "selected guardian returns safely")
	sim.close_endless_shop()

	var lamp := sim.place_free("ultimate-lantern", 1, 2)
	_check.call(_buy(sim, "paper_decoy") and _buy(sim, "paper_decoy") and sim.endless_shop.paper_decoys == 4, "paper stock capped at four")
	_check.call(not Effects.eligible(sim, "paper_decoy"), "full stock filters paper")
	var defender := flowers[1]
	defender.wish = 50.0
	defender.wish_t = 7.0
	sim.damage_plant(defender, 30.0)
	_check.call(defender.wish == 20.0 and sim.endless_shop.paper_decoys == 4, "伞盾 intercepts first")
	sim.attach_shell(defender)
	sim.damage_plant(defender, 5000.0)
	_check.call(defender.shell == 0.0 and sim.endless_shop.paper_decoys == 4, "龟甲 intercepts before paper")
	defender.hp = 7.0
	defender.sleep_until = sim.time + 9.0
	defender.sealed_until = sim.time + 9.0
	var pre_save := sim.lantern_wave_saves
	sim.damage_plant(defender, 5000.0)
	_check.call(sim.endless_shop.paper_decoys == 3 and defender.hp == defender.max_hp * 0.5 and defender.ward_until == sim.time + 2.5 		and defender.sleep_until <= sim.time and defender.sealed_until <= sim.time and sim.lantern_wave_saves == pre_save, "paper protects and prevents lantern charge")
	sim.damage_plant(defender, 5000.0)
	_check.call(sim.endless_shop.paper_decoys == 3 and not defender.dead, "paper protection does not consume another paper")

	var mortar := sim.place_free("sky-mortar", 2, 2)
	var toad := sim.place_free("vow-toad", 3, 2)
	for card in sim.cards:
		card.cd = 4.0
	for plant in [signer, mortar, toad]:
		plant.skill_ready_at = sim.time + 50
	mortar.mortar_active_ready_at = sim.time + 60
	toad.toad_overclock_ready_at = sim.time + 70
	sim.unique_skill_ready_at = sim.time + 5
	sim.additions.bloom_skill_ready_at = sim.time + 4
	_check.call(_buy(sim, "urgent_incense"), "urgent incense buys")
	_check.call(sim.cards.all(func(card): return card.cd == 0.0) and signer.skill_ready_at <= sim.time 		and mortar.mortar_active_ready_at <= sim.time and toad.toad_overclock_ready_at <= sim.time 		and sim.unique_skill_ready_at <= sim.time and sim.additions.bloom_skill_ready_at <= sim.time, "all card and active cooldown forms clear")
	sim._start_endless_wave()
	var began := sim.time
	signer.skill_ready_at = began + 40.0
	sim.time = began + 5.0
	Effects.tick(sim, 5.0)
	_check.call(sim.active_skill_status(signer).left == 30.0, "skill cooldown progresses twice as fast")
	sim.time = began + 12.0
	Effects.tick(sim, 7.0)
	_check.call(sim.active_skill_status(signer).left == 18.0, "boost stops precisely after ten seconds")

	_check.call(_buy(sim, "cd_rush_pact") and not Effects.eligible(sim, "cd_rush_pact"), "rush pact buyout retreats")
	sim.endless_rest_until = 0.0
	sim.sun = 3900
	sim.update_lantern_realm(0.0)
	signer.skill_ready_at = sim.time + 37.4
	var cost := 600 + 38 * 35
	_check.call(sim.active_skill_status(signer).rush_cost == cost, "rush formula rounds remaining seconds up")
	_check.call(sim.rush_active_skill(signer) and sim.sun == 3900 - cost and sim.active_skill_status(signer).ready, "rush deducts once and readies selected skill")
	mortar.upgrades[3] = 3
	mortar.skill_ready_at = sim.time + 8.1
	mortar.mortar_active_ready_at = sim.time + 9.0
	_check.call(sim.active_skill_status(mortar).rush_cost == 2 * (600 + 9 * 35), "rush doubles after same-wave use")
	sim.sun = 1500
	_check.call(not sim.rush_active_skill(mortar) and sim.endless_shop.rush_wave_uses == 1, "unaffordable rush leaves budget unchanged")
	_check.call(sim.lantern_realm_tier >= 2 and sim.lantern_below_2_t == 0.0, "rush does not bypass eight-second realm grace")
	sim._start_endless_wave()
	_check.call(sim.endless_shop.rush_wave_uses == 0, "new wave resets rush uses")

	_check.call(_buy(sim, "frenzy_array"), "frenzy bought")
	sim._start_endless_wave()
	sim.sun = 3200
	Effects.tick(sim, 1.0)
	_check.call(sim.sun == 3000 and sim.plant_bonus_sources[signer.uid]["焚香狂飙"] == Vector2(.25, .35), "frenzy adds a distinct 25/35 buff and charges by seconds")
	Effects.tick(sim, 1.0)
	Effects.tick(sim, 1.0)
	_check.call(sim.sun == 2600 and not sim.endless_shop.frenzy_active, "frenzy pauses below threshold")
	sim.sun = 2999
	Effects.tick(sim, .5)
	_check.call(not sim.endless_shop.frenzy_active and sim.sun == 2999, "frenzy hysteresis holds below 3000")
	sim.sun = 3000
	Effects.tick(sim, .5)
	_check.call(sim.endless_shop.frenzy_active, "frenzy resumes at 3000")
	sim.endless_wave += 4
	Effects.tick(sim, .5)
	_check.call(not sim.endless_shop.frenzy_active and Effects.eligible(sim, "frenzy_array"), "frenzy expires after four waves")

	var orchid := sim.place_free("blank-orchid", 0, 0)
	orchid.upgrades[2] = 3
	orchid.upgrades[3] = 2
	_check.call(not sim.upgrade_status(orchid, 3).ok, "ordinary capstone still exclusive")
	_check.call(_buy(sim, "dual_capstone", orchid.uid) and sim.upgrade_status(orchid, 3).ok, "selected dual capstone bypasses exclusivity")
	_check.call(sim.try_upgrade(orchid, 3, Vector2.ZERO).ok and orchid.tier(2) == 3 and orchid.tier(3) == 3 		and not Skills.for_plant(orchid).is_empty(), "both orchid paths stable through actual upgrade")

	var fox := sim.place_free("ultimate-cat", 1, 0)
	fox.ultimate_power = 100
	sim.fox.init_spirits(fox)
	_check.call(_buy(sim, "taiji_cauldron", fox.uid) and fox.ultimate_power == 115 and fox.fox_spirits.size() == 10 		and Ult.fox_slash_damage(115) > Ult.fox_slash_damage(100), "new 115 formulas and tenth real tail")
	_check.call(not Effects.choices(sim, "taiji_cauldron").any(func(choice): return choice.key == fox.uid), "taiji once per plant")

	_check.call(_buy(sim, "twin_ultimate", "lantern"), "lantern twin route unlocked")
	var lamp_stock: Array[Sim.Plant] = []
	for i in 3:
		var stem := sim.place_free("lantern", i + 3, 0)
		stem.upgrades[i + 1] = 3
		stem.wish_a1 = 500
		lamp_stock.append(stem)
	var twin := lamp_stock[0]
	_check.call(sim.evolve_ultimate(twin).ok, "second lantern evolves while first is alive")
	twin.ultimate_power = 110
	_check.call(sim.lantern_source() == twin, "strongest working lantern selected")
	twin.sealed_until = sim.time + 3.0
	_check.call(sim.lantern_source() == lamp, "working lantern preferred over sealed stronger duplicate")
	twin.sealed_until = -1.0
	sim.sun = 6500
	sim.update_lantern_realm(0.0)
	sim.refresh_plant_buffs()
	_check.call(is_equal_approx(signer.buff_damage, Ult.lantern_damage_bonus(110)), "two lanterns do not stack aura damage")

	var copy := Sim.new()
	copy.restore(JSON.parse_string(JSON.stringify(sim.serialize())))
	var revived := copy.main_plant_at(0, 0)
	var restored_fox := copy.main_plant_at(1, 0)
	_check.call(revived.dual_capstone and revived.tier(2) == 3 and revived.tier(3) == 3, "two capstones persist")
	_check.call(restored_fox.ult_overlimit_used and restored_fox.ultimate_power == 115 and restored_fox.fox_spirits.size() == 10, "taiji and ten spirits persist")
	_check.call(copy.endless_shop.paper_decoys == 3 and "lantern" in copy.endless_shop.unlocked_twin_ultimates 		and int(copy.endless_shop.counts.cd_rush_pact) == 1, "paper, twin unlock and rush buyout persist")

	var nightmare := _model("nightmare")
	nightmare.nightmare_factors = {"unguarded": 1, "one_path": 1}
	var restricted := nightmare.place_free("shooter", 1, 0)
	restricted.upgrades[1] = 3
	nightmare.mowers[1].ready = false
	_check.call(not Effects.eligible(nightmare, "restore_guardian") and not Effects.eligible(nightmare, "dual_capstone"), "nightmare constraints remove conflicting offers")
