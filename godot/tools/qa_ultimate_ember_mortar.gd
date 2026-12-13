extends SceneTree

const Sim := preload("res://scripts/sim.gd")
const Ultimates := preload("res://data/ultimates.gd")
const EndlessShop := preload("res://scripts/endless_shop_buffs.gd")

var failures := 0
var checks := 0


func _initialize() -> void:
	_run()
	print("ULTIMATE_EMBER_MORTAR_QA ", checks, " checks, FAILURES ", failures)
	quit(1 if failures > 0 else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _new_sim(cards: Array = ["ember-cicada", "sky-mortar", "lantern", "torch", "wall", "herb-gourd"]) -> Sim:
	var sim := Sim.new()
	sim.setup(Content.get_level(1), cards, "normal", 20261213)
	return sim


func _tick(sim: Sim, seconds: float, dt: float = 1.0 / 60.0) -> void:
	var steps := roundi(seconds / dt)
	for i in steps:
		sim.tick(dt)


func _run() -> void:
	_test_catalog_and_evolution()
	_test_ember_formulas_and_combat()
	_test_ember_shell_shatter_and_daybreak()
	_test_mortar_formulas_and_aiming()
	_test_mortar_combat_scorch_and_thunder()
	_test_endless_and_persistence()


func _test_catalog_and_evolution() -> void:
	_check(not ("ultimate-ember" in Content.PLANT_ORDER), "ultimate-ember excluded from PLANT_ORDER")
	_check(not ("ultimate-mortar" in Content.PLANT_ORDER), "ultimate-mortar excluded from PLANT_ORDER")
	_check(Content.PLANTS.has("ultimate-ember") and Content.PLANTS.has("ultimate-mortar"), "PLANTS has both ultimates")
	_check(Ultimates.has_ultimate("ember-cicada") and Ultimates.has_ultimate("sky-mortar"), "Ultimates registry has both origins")

	var sim := _new_sim()
	var e1 := sim.place_free("ember-cicada", 1, 1)
	var e2 := sim.place_free("ember-cicada", 2, 1)
	var e3 := sim.place_free("ember-cicada", 3, 1)
	var e_extra := sim.place_free("ember-cicada", 4, 1)
	e1.upgrades = {1: 3, 2: 0, 3: 0}
	_check(e1.wish_unlocked(), "ember-cicada tier 3 unlocks wish")
	e2.upgrades = {1: 0, 2: 3, 3: 0}
	e3.upgrades = {1: 0, 2: 0, 3: 3}
	for ep in [e1, e2, e3]:
		ep.wish_a1 = 250; ep.wish_a2 = 30; ep.paid_incense = 3100
	e1.shell = 320.0; e1.shell_max = 400.0; e1.on_lily = true
	sim.sun = 5000
	var lost_before: int = sim.plants_lost
	var res := sim.evolve_ultimate(e1)
	_check(bool(res.ok), "ember-cicada evolves into ultimate-ember")
	_check(e1.type == "ultimate-ember" and e1.is_ultimate and e1.ultimate_power == 100, "ultimate-ember evolves at power 100")
	_check(e1.tier(1) == 0 and e1.tier(2) == 0 and e1.tier(3) == 0, "ultimate-ember clears base upgrades")
	_check(e1.shell == 320.0 and e1.on_lily, "evolve_ultimate preserves shell and lily")
	_check(e2.dead and e3.dead and e_extra.dead, "evolve_ultimate sacrifices all same-origin non-ultimate plants")
	_check(sim.plants_lost == lost_before, "sacrificed plants do not increment plants_lost")
	_check(e1.ember_ammo == Ultimates.ember_ammo_cap(100), "initializes ember ammo cap to 12")

	var m1 := sim.place_free("sky-mortar", 1, 3)
	var m2 := sim.place_free("sky-mortar", 2, 3)
	var m3 := sim.place_free("sky-mortar", 3, 3)
	m1.upgrades = {1: 3, 2: 0, 3: 0}
	_check(m1.wish_unlocked(), "sky-mortar tier 3 unlocks wish")
	m2.upgrades = {1: 0, 2: 3, 3: 0}
	m3.upgrades = {1: 0, 2: 0, 3: 3}
	for mp in [m1, m2, m3]:
		mp.wish_a1 = 250; mp.wish_a2 = 30; mp.paid_incense = 3100
	var mres := sim.evolve_ultimate(m1)
	_check(bool(mres.ok) and m1.type == "ultimate-mortar" and m1.ultimate_power == 100, "sky-mortar evolves cleanly")

	# herb-gourd 3-3 & can_reach_guest checks
	_check(sim.can_reach_guest(e1, sim.spawn_zombie("ghost", 4, {"x": Geo.BOARD_X + 700.0})), "ultimate-ember covers whole board")
	_check(sim.can_reach_guest(m1, sim.spawn_zombie("ghost", 0, {"x": Geo.BOARD_X + 700.0})), "ultimate-mortar covers whole board")


func _test_ember_formulas_and_combat() -> void:
	_check(Ultimates.ember_ammo_cap(40) == 8 and Ultimates.ember_ammo_cap(55) == 9 and Ultimates.ember_ammo_cap(100) == 12 and Ultimates.ember_ammo_cap(115) == 13, "ember ammo scaling")
	_check(Ultimates.ember_hit_damage(40) == 140 and Ultimates.ember_hit_damage(70) == 185 and Ultimates.ember_hit_damage(100) == 230 and Ultimates.ember_hit_damage(115) == 251, "ember hit damage scaling")
	_check(Ultimates.ember_molt_damage(40) == 350 and Ultimates.ember_molt_damage(100) == 590 and Ultimates.ember_molt_damage(115) == 646, "ember molt damage scaling")
	_check(Ultimates.ember_burn_dps(40) == 60 and Ultimates.ember_burn_dps(100) == 120 and Ultimates.ember_burn_dps(115) == 134, "ember burn scaling")
	_check(is_equal_approx(Ultimates.ember_body_vuln(40), 0.30) and is_equal_approx(Ultimates.ember_body_vuln(100), 0.40) and is_equal_approx(Ultimates.ember_body_vuln(115), 0.42), "ember body vuln scaling")
	_check(is_equal_approx(Ultimates.ember_armor_vuln(40), 0.60) and is_equal_approx(Ultimates.ember_armor_vuln(100), 1.00) and is_equal_approx(Ultimates.ember_armor_vuln(115), 1.08), "ember armor vuln scaling")
	_check(Ultimates.ember_cooldown(40) == 48 and Ultimates.ember_cooldown(100) == 36 and Ultimates.ember_cooldown(115) == 33, "ember cooldown scaling")
	_check(Ultimates.ember_flare_damage(40) == 600 and Ultimates.ember_flare_damage(100) == 1500 and Ultimates.ember_flare_damage(115) == 1725, "ember flare scaling")

	var sim := _new_sim()
	var ember := sim.place_free("ultimate-ember", 1, 2)
	ember.ultimate_power = 100
	ember.ember_ammo = Ultimates.ember_ammo_cap(100)
	var airborne := sim.spawn_zombie("sky-wick", 4, {"x": Geo.BOARD_X + 520.0})
	airborne.hp = 5000.0; airborne.max_hp = 5000.0
	var formless := sim.spawn_zombie("formless", 0, {"x": Geo.BOARD_X + 540.0})
	formless.hp = 5000.0; formless.max_hp = 5000.0
	ember.timer = 1.0
	sim.tick(0.016)
	_check(sim.shots.size() == 2, "ultimate-ember fires 2 homing bolts per normal attack")
	_tick(sim, 1.2)
	_check(airborne.hp < 5000.0, "ultimate-ember hits airborne sky-wick with true sight")
	_check(formless.revealed_tier == 4 and formless.hp < 5000.0, "formless receives tier 4 mark and damage")
	var bride := sim.spawn_zombie("bride", 1, {"x": Geo.BOARD_X + 420.0, "sedan_split": true})
	sim._apply_ember_reveal(bride, 4, 100, ember.uid)
	var bride_before := bride.hp
	sim.damage_zombie(bride, 200.0, false, false, "bomb", "ash_test")
	_check(bride.hp < bride_before, "tier 4曜魂印 breaks bride ash immunity")

	# Boss proxy reveal sync & heterogeneous vulnerability multiplication
	var boss_sim := _new_sim()
	var b_ember := boss_sim.place_free("ultimate-ember", 1, 2)
	b_ember.ultimate_power = 100
	var b_cat := boss_sim.place_free("ultimate-cat", 1, 1)
	b_cat.ultimate_power = 100
	boss_sim.begin_boss("earth")
	_check(boss_sim.boss != null and boss_sim.boss.body_targets.size() >= 2, "boss spawns multi-row proxies")
	var p0: Sim.Zombie = boss_sim.boss.body_targets[0]
	var p1: Sim.Zombie = boss_sim.boss.body_targets[1]
	boss_sim._apply_ember_reveal(p0, 4, 100, b_ember.uid)
	_check(p1.revealed_tier == 4 and p1.revealed_power == 100, "曜魂印 syncs across boss body proxies")
	for _s in 3:
		boss_sim.fox.add_link_stack(p0)
	var v_body := boss_sim.guest_vulnerability(p0, false)
	_check(is_equal_approx(v_body, 1.40 * 1.40), "ember body vuln multiplies heterogeneously with ultimate-cat (1.40 * 1.40 on large/boss)")
	var norm_z := boss_sim.spawn_zombie("paper", 0, {"x": Geo.BOARD_X + 500.0})
	norm_z.revealed_tier = 4; norm_z.revealed_power = 100
	for _s in 3:
		boss_sim.fox.add_link_stack(norm_z)
	_check(is_equal_approx(boss_sim.guest_vulnerability(norm_z, false), 1.40 * 1.25), "ember + cat vuln multiplies on normal guest (1.40 * 1.25)")
	_check(is_equal_approx(boss_sim.guest_vulnerability(norm_z, true), 2.00 * 1.25), "ember + cat armor vuln multiplies (2.00 * 1.25)")


func _test_ember_shell_shatter_and_daybreak() -> void:
	var sim := _new_sim()
	var ember := sim.place_free("ultimate-ember", 2, 2)
	ember.ultimate_power = 100
	ember.ember_ammo = 1
	var cluster_a := sim.spawn_zombie("mountain", 2, {"x": Geo.BOARD_X + 480.0})
	cluster_a.hp = 10000.0; cluster_a.max_hp = 10000.0
	var cluster_b := sim.spawn_zombie("mountain", 2, {"x": Geo.BOARD_X + 510.0})
	cluster_b.hp = 10000.0; cluster_b.max_hp = 10000.0
	ember.timer = 1.0
	sim.tick(0.016)
	_check(ember.ember_ammo == 0 and ember.ember_ready_at > sim.time, "draining ammo triggers合翅金蜕")
	var hp_after_enter := cluster_a.hp
	_check(hp_after_enter < 10000.0 and cluster_a.slow_t > 0.0, "enter shell triggers火蜕爆破 and slow")

	# Shell 50% DR & sleep/seal immunity
	var bell := sim.spawn_zombie("dreambell", 2, {"x": Geo.BOARD_X + 600.0})
	bell.hp = 10000.0
	ember.sealed_until = sim.time + 5.0
	ember.sleep_until = sim.time + 5.0
	var hp_pre := ember.hp
	sim.damage_plant(ember, 200.0)
	_check(is_equal_approx(hp_pre - ember.hp, 100.0), "合翅金蜕 reduces incoming plant damage by 50%")
	sim.tick(0.016)
	_check(ember.sleep_until <= sim.time and ember.sealed_until <= sim.time, "合翅金蜕 clears sleep and seal")

	# Early breakout via burn/kill reclaim after >0.2s
	sim.time += 0.35
	var dying := sim.spawn_zombie("ghost", 0, {"x": Geo.BOARD_X + 460.0})
	dying.hp = 2.0
	sim.apply_burn(dying, 3.0, 120.0, "ultimate-ember", ember.uid)
	_tick(sim, 0.08)
	_check(ember.ember_ready_at < 0.0 and ember.ember_ammo == 1 and ember.ember_quick_pending, "burn kill reclaims 1 ammo and breaks shell early")

	# Reclaim anti-spam cooldown (0.12s) + shatter explosion without recursion
	ember.ember_ammo = 2
	ember.ember_reclaim_cd_at = -1.0
	var bucket1 := sim.spawn_zombie("bucket", 1, {"x": Geo.BOARD_X + 450.0})
	var bucket2 := sim.spawn_zombie("bucket", 1, {"x": Geo.BOARD_X + 470.0})
	bucket1.revealed_tier = 4; bucket1.revealed_power = 100; bucket1.revealed_owner_uid = ember.uid
	bucket2.revealed_tier = 4; bucket2.revealed_power = 100; bucket2.revealed_owner_uid = ember.uid
	var b2_before: float = bucket2.hp + bucket2.armor
	sim.damage_zombie(bucket1, bucket1.armor + 10.0, false, false, "ultimate-ember", "", false, "homing", ember.uid, true)
	_check(bucket1.ember_shattered and bucket2.hp + bucket2.armor < b2_before, "breaking tier-4 armor triggers碎甲爆 onto neighbors")
	sim.damage_zombie(bucket2, bucket2.armor + 10.0, false, false, "ultimate-ember", "", false, "homing", ember.uid, true)
	_check(ember.ember_ammo == 3, "reclaim 0.12s guard limits burst refunds cleanly")

	# Active skill曜照长夜 (Boss dedup + 1s burst + 6s 3-shot overdrive)
	var b_sim := _new_sim()
	var d_ember := b_sim.place_free("ultimate-ember", 1, 2)
	d_ember.ultimate_power = 100
	d_ember.ember_ammo = 2
	b_sim.begin_boss("earth")
	var boss_hp0: float = b_sim.boss.hp
	var foe := b_sim.spawn_zombie("stonehat", 4, {"x": Geo.BOARD_X + 560.0})
	foe.hp = 6000.0; foe.max_hp = 6000.0
	_check(b_sim.activate_skill(d_ember), "曜照长夜 activates cleanly")
	_check(d_ember.ember_ammo == 12 and d_ember.ember_flare_at > b_sim.time, "曜照长夜 instantly refills ammo and schedules flare")
	_tick(b_sim, 1.05)
	_check(d_ember.ember_overdrive_until > b_sim.time, "曜照长夜 starts 6s overdrive after 1s")
	_check(foe.silence_until > b_sim.time and foe.revealed_tier == 4 and foe.hp < 6000.0, "曜照长夜 silences, reveals, and damages field")
	var boss_dmg: float = boss_hp0 - b_sim.boss.hp
	_check(boss_dmg > 0.0 and boss_dmg < Ultimates.ember_flare_damage(100) * 1.5, "曜照长夜 hits 2-row boss only once (no double count)")
	b_sim.shots.clear()
	d_ember.timer = 1.0
	d_ember.ember_ammo = 5
	b_sim.tick(0.016)
	_check(b_sim.shots.size() == 3 and d_ember.ember_ammo == 5, "overdrive fires 3 homing bolts without consuming ammo")


func _test_mortar_formulas_and_aiming() -> void:
	_check(Ultimates.mortar_shell_damage(40) == 420 and Ultimates.mortar_shell_damage(70) == 600 and Ultimates.mortar_shell_damage(100) == 780 and Ultimates.mortar_shell_damage(115) == 864, "mortar shell scaling")
	_check(Ultimates.mortar_frag_damage(40) == 75 and Ultimates.mortar_frag_damage(70) == 115 and Ultimates.mortar_frag_damage(100) == 155 and Ultimates.mortar_frag_damage(115) == 175, "mortar frag scaling")
	_check(Ultimates.mortar_zone_tick_damage(40) == 45 and Ultimates.mortar_zone_tick_damage(100) == 105 and Ultimates.mortar_zone_tick_damage(115) == 119, "mortar zone scaling")
	_check(Ultimates.mortar_heavy_count(40) == 9 and Ultimates.mortar_heavy_count(100) == 13 and Ultimates.mortar_heavy_count(115) == 14, "mortar heavy salvo scaling")
	_check(Ultimates.mortar_heavy_damage(100) == 1560 and Ultimates.mortar_mega_damage(100) == 3120 and Ultimates.mortar_cooldown(100) == 37, "mortar skill & cd scaling")

	var sim := _new_sim()
	var mortar := sim.place_free("ultimate-mortar", 0, 2)
	mortar.ultimate_power = 100
	# Crowd at col 8 vs urgent doorway threat at col 1
	for i in 5:
		sim.spawn_zombie("ghost", i % sim.rows, {"x": Geo.BOARD_X + 7.2 * Geo.CELL_W})
	var door_foe := sim.spawn_zombie("ghost", 1, {"x": Geo.BOARD_X + 1.2 * Geo.CELL_W})
	door_foe.hp = 5000.0
	var picked := sim._mortar_aim_ultimate(mortar, 1.4 * Geo.CELL_W, false)
	_check(picked == door_foe, "doorway priority picks col 1-3 threat ahead of far right crowd")

	# Anti-overkill split targeting: locked shell covering cluster A redirects shell 2 to cluster B
	var s2 := _new_sim()
	var m2 := s2.place_free("ultimate-mortar", 0, 2)
	m2.ultimate_power = 100
	var ca := s2.spawn_zombie("ghost", 0, {"x": Geo.BOARD_X + 5.5 * Geo.CELL_W}); ca.hp = 200.0
	var ca2 := s2.spawn_zombie("ghost", 0, {"x": Geo.BOARD_X + 5.6 * Geo.CELL_W}); ca2.hp = 200.0
	var cb := s2.spawn_zombie("ghost", 4, {"x": Geo.BOARD_X + 7.0 * Geo.CELL_W}); cb.hp = 900.0
	var locked_shot := Sim.Shot.new()
	locked_shot.kind = "mortar"; locked_shot.src = "ultimate-mortar"
	locked_shot.tx = ca.pos.x; locked_shot.ty = ca.pos.y - 14.0
	locked_shot.damage = 780.0
	locked_shot.payload = {"locked": true, "radius": 1.4 * Geo.CELL_W, "ult_mortar": true}
	s2.shots.append(locked_shot)
	_check(s2._mortar_aim_ultimate(m2, 1.4 * Geo.CELL_W, false) == cb, "anti-overkill splits away from already-overkilled cluster")


func _test_mortar_combat_scorch_and_thunder() -> void:
	var sim := _new_sim()
	var mortar := sim.place_free("ultimate-mortar", 0, 2)
	mortar.ultimate_power = 100
	# Solo focus +45% on single target with parallel armor + body
	var lonely := sim.spawn_zombie("bucket", 2, {"x": Geo.BOARD_X + 6.0 * Geo.CELL_W})
	lonely.armor = 5000.0; lonely.max_armor = 5000.0
	lonely.hp = 5000.0; lonely.max_hp = 5000.0
	var a0: float = lonely.armor; var h0: float = lonely.hp
	mortar.timer = 4.0
	sim.tick(0.016)
	_check(sim.shots.size() == 1 and mortar.mortar_salvo_left == 2, "3.6s cycle fires round 1 and queues 2 more")
	_tick(sim, 0.30)
	_check(mortar.mortar_salvo_left == 1, "fires round 2 at +0.30s")
	_tick(sim, 0.30)
	_check(mortar.mortar_salvo_left == 0, "fires round 3 at +0.60s")
	_tick(sim, 1.20)
	var armor_lost := a0 - lonely.armor
	var hp_lost := h0 - lonely.hp
	_check(hp_lost >= roundf(780.0 * 1.45) - 5.0 and armor_lost >= roundf(780.0 * 1.45) - 5.0,
		"solo focus applies +45% and full parallel damage to body and armor")
	_check(sim.grounds.size() == 1 and String(sim.grounds[0].kind) == "mortar_scorch",
		"repeated hits in same location merge into single non-stacking mortar_scorch zone")
	_check(sim.guest_attribute_factor(lonely, "speed") < 0.75 and sim.guest_attribute_factor(lonely, "haste") < 0.80,
		"mortar applies speed and haste penalties")

	# Airborne enemies skipped by scorch ground, shards pass through torch & hit formless
	var air := sim.spawn_zombie("sky-wick", 2, {"x": lonely.pos.x})
	var air_hp0 := air.hp
	_tick(sim, 0.6)
	_check(air.hp == air_hp0, "mortar_scorch ground excludes airborne sky-wick")

	# Torch pass & formless true_sight
	var t_sim := _new_sim()
	var tm := t_sim.place_free("ultimate-mortar", 0, 2)
	tm.ultimate_power = 100
	var torch := t_sim.place_free("torch", 4, 2)
	torch.upgrades = {1: 2, 2: 2, 3: 0}
	var form := t_sim.spawn_zombie("formless", 2, {"x": torch.pos.x + 90.0})
	form.hp = 5000.0; form.max_hp = 5000.0
	tm.mortar_burst_aim = Vector2(torch.pos.x - 100.0, torch.pos.y)
	tm.timer = 4.0
	t_sim.tick(0.016)
	_tick(t_sim, 1.45)
	_check(form.hp < 5000.0, "shrapnel crosses torch and strikes formless with true_sight")

	# Active skill九霄鸣雷 & boss single-hit dedup on both primary + piercing shard + +45% solo focus on 2-row boss
	var b_sim := _new_sim()
	var bm := b_sim.place_free("ultimate-mortar", 0, 2)
	bm.ultimate_power = 100
	b_sim.begin_boss("earth")
	var solo_boss: Sim.Zombie = b_sim.boss.body_targets[0]
	var bh0: float = b_sim.boss.hp
	b_sim._launch_ultimate_mortar_shell(bm, false, false)
	var pshot: Sim.Shot = b_sim.shots[0]
	pshot.tx = solo_boss.pos.x
	pshot.ty = solo_boss.pos.y - 14.0
	pshot.payload.locked = true
	b_sim._mortar_impact(pshot)
	var boss_hit_dmg: float = bh0 - b_sim.boss.hp
	var expected_solo := float(Ultimates.mortar_shell_damage(100)) * 1.45
	_check(boss_hit_dmg >= expected_solo * 0.90 and boss_hit_dmg <= expected_solo * 1.15,
		"2-row boss counts as 1 target for +45%% solo focus and does not double-count impact")
	b_sim.shots.clear()
	bh0 = b_sim.boss.hp
	_check(b_sim.activate_skill(bm), "九霄鸣雷 activates when boss on field")
	_check(bm.mortar_salvo_heavy and bm.mortar_salvo_left == 12, "starts 13-shell salvo (1 fired + 12 queued)")
	_tick(b_sim, 0.15 * 12 + 0.40)
	_check(bm.mortar_mega_at < 0.0, "fires 镇世鸣霄弹 0.35s after heavy salvo")
	_tick(b_sim, 1.35)
	_check(b_sim.boss.hp < bh0, "九霄鸣雷 and 镇世鸣霄弹 damage boss")
	var has_mega_zone := b_sim.grounds.any(func(gr): return String(gr.kind) == "mortar_scorch" and float(gr.life) > 3.5)
	_check(has_mega_zone, "镇世鸣霄弹 leaves extended 6s thunder zone")
	_check(bm.mortar_salvo_left == 0, "mortar salvo completely drained")

	# Cloud-drop pause handling & plant/guest status lines
	var sky_sim := Sim.new()
	sky_sim.setup(Content.get_level(Content.level_id_for(6, 0)), ["ember-cicada", "sky-mortar", "lantern"], "normal", 99)
	var ce := sky_sim.place_free("ultimate-ember", 1, 2)
	ce.ember_flare_at = sky_sim.time + 0.8
	sky_sim._pause_cloud_plant(ce, 0.25)
	_check(is_equal_approx(ce.ember_flare_at, sky_sim.time + 1.05), "cloud pause shifts ember_flare_at")
	var lines: PackedStringArray = sky_sim.plant_effect_lines(ce, true)
	_check(Array(lines).any(func(l): return "曜照长夜" in String(l)), "plant_effect_lines shows active ember flare")
	var gz := sky_sim.spawn_zombie("paper", 0, {"x": Geo.BOARD_X + 500.0})
	gz.revealed_tier = 4; gz.revealed_power = 100
	var glines := sky_sim.guest_status_lines(gz)
	_check(glines.any(func(l): return "曜魂印" in String(l.text)), "guest_status_lines shows曜魂印")


func _test_endless_and_persistence() -> void:
	var sim := _new_sim()
	sim.endless_active = true
	var shop_state: Dictionary = sim.endless_shop
	_check(EndlessShop.eligible(sim, "twin_ultimate"), "twin_ultimate eligible")
	var twin_choices := EndlessShop.choices(sim, "twin_ultimate").map(func(item): return String(item.key))
	_check("ember-cicada" in twin_choices and "sky-mortar" in twin_choices, "twin_ultimate choices include ember-cicada and sky-mortar")
	EndlessShop.apply(sim, "twin_ultimate", {"target": "ember-cicada"})
	EndlessShop.apply(sim, "twin_ultimate", {"target": "sky-mortar"})
	_check("ember-cicada" in shop_state.unlocked_twin_ultimates and "sky-mortar" in shop_state.unlocked_twin_ultimates,
		"twin_ultimate unlocks both origins")

	var e := sim.place_free("ultimate-ember", 1, 2)
	e.ultimate_power = 100
	e.ember_ammo = 11
	e.ember_overdrive_until = sim.time + 4.0
	EndlessShop.apply(sim, "taiji_cauldron", {"target": e.uid})
	_check(e.ultimate_power == 115 and e.ember_ammo == 12, "taiji_cauldron raises power to 115 and tops up 1 ammo")

	var m := sim.place_free("ultimate-mortar", 1, 3)
	m.ultimate_power = 100
	m.mortar_salvo_left = 4
	m.mortar_salvo_heavy = true
	m.mortar_mega_at = sim.time + 0.5
	sim.add_ground("mortar_scorch", Vector2(400, 300), 120.0, 4.0, 99.0, 0.5, 0.3, 0.6, "ultimate-mortar", {"owner_uid": m.uid, "true_sight": true, "haste_pen": 0.25})
	var foe := sim.spawn_zombie("paper", 0, {"x": 550.0})
	foe.revealed_tier = 4; foe.revealed_power = 115; foe.revealed_owner_uid = e.uid

	var snap := sim.serialize()
	var restored := _new_sim()
	restored.restore(snap)
	var re: Sim.Plant = restored.main_plant_at(1, 2)
	var rm: Sim.Plant = restored.main_plant_at(1, 3)
	_check(re != null and re.ember_ammo == 12 and is_equal_approx(re.ember_overdrive_until, e.ember_overdrive_until),
		"serialize/restore preserves ultimate-ember overdrive & ammo")
	_check(rm != null and rm.mortar_salvo_left == 4 and rm.mortar_salvo_heavy and is_equal_approx(rm.mortar_mega_at, m.mortar_mega_at),
		"serialize/restore preserves ultimate-mortar salvo & mega timer")
	_check(restored.grounds.size() == 1 and bool(restored.grounds[0].get("true_sight", false)),
		"serialize/restore preserves mortar_scorch zone")
	var rfoe: Sim.Zombie = null
	for z in restored.zombies:
		if z.type == "paper": rfoe = z
	_check(rfoe != null and rfoe.revealed_tier == 4 and rfoe.revealed_power == 115 and rfoe.revealed_owner_uid == e.uid,
		"serialize/restore preserves guest tier-4 reveal metadata")
