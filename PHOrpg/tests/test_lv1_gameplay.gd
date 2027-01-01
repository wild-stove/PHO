@tool
extends McpTestSuite
## 第 1 关《惯性牢笼》全章战斗、双线锁死、物品、商店与隐藏线终章自动化回归测试。

func suite_name() -> String:
	return "lv1_gameplay"

func test_all_16_lv1_items_loaded() -> void:
	ItemLibrary.reset_cache()
	var ids := [
		"fx991", "frag_damping", "frag_tension", "frag_impulse", "frag_resonance",
		"omega", "ang_mom", "non_inertial", "accel_a",
		"mu_roll", "coupled_omega", "theta_c",
		"delta_r", "lagrangian", "action_s", "poisson",
	]
	for iid in ids:
		assert_true(ItemLibrary.get_item(iid) != null, "缺少第1关物品: " + iid)
	assert_true(is_equal_approx(ItemLibrary.get_item("fx991").amount, 0.45), "fx991 增伤应为 +0.45")

func test_shop_com_catalog() -> void:
	var sw := ShopWindow.new()
	sw.shop_name = "质心"
	var rs := sw.rows()
	assert_eq(rs.size(), 5, "质心商店仅售第 1 章 4 种碎片 + 离开选项")
	sw.free()

func test_all_16_lv1_npcs_loaded() -> void:
	var npcs := [
		"forced_osc", "ang_momentum", "non_inertial",
		"rolling", "coupled_osc", "hemisphere", "accel_boss",
		"virtual_work", "lagrangian", "hamilton_jacobi", "poisson_bracket", "noether", "fake_a",
		"lv1_friction", "lv1_constraint", "lv1_coord_q", "lv1_mom_p",
	]
	for nid in npcs:
		var nd := load("res://data/npc/%s.tres" % nid) as NPCDefinition
		assert_true(nd != null and nd.id == nid and not nd.patterns.is_empty(), "NPC 加载失败: " + nid)

func test_equip_capacity_grows_after_two_lv1_npcs() -> void:
	Progress.reset_run()
	assert_eq(Progress.inventory.equip_capacity, 3, "初始装备容量为 3")
	Progress.mark_understood("forced_osc")
	assert_eq(Progress.inventory.equip_capacity, 3, "解决 1 位后仍为 3")
	Progress.mark_defeated("rolling")
	assert_eq(Progress.inventory.equip_capacity, 4, "解决 2 位第1关有名 NPC 后成长为 4")
	Progress.reset_run()

func test_route_lock_guards_bush_and_hidden_west_portals() -> void:
	Progress.reset_run()
	var plain := (load("res://maps/lv1_plain.tscn") as PackedScene).instantiate()
	var bush := plain.get_node_or_null("InspectBushGap") as Portal
	assert_true(bush != null and bush.is_usable(), "未锁线前枯树草丛可进入隐藏线")
	Progress.lock_lv1_route("main")
	assert_false(bush.is_usable(), "锁 main 后枯树草丛永久合拢")
	assert_false(Progress.lock_lv1_route("hidden"), "已锁 main 后不可覆写为 hidden")
	assert_eq(String(Progress.lv1_shop_return_target().get("map")), "lv1_hub_shop", "main 线商店回程为 lv1_hub_shop")
	plain.free()

	Progress.reset_run()
	var hvirt := (load("res://maps/lv1_h_virtual.tscn") as PackedScene).instantiate()
	var wport := hvirt.get_node_or_null("PortalToPlain") as Portal
	assert_true(wport != null and wport.is_usable(), "未锁 hidden 前西门可退回平原")
	Progress.lock_lv1_route("hidden")
	assert_false(wport.is_usable(), "锁 hidden 后西门永久合拢")
	assert_eq(String(Progress.lv1_shop_return_target().get("map")), "lv1_h_corr", "hidden 线商店回程为 lv1_h_corr")
	hvirt.free()
	Progress.reset_run()

func test_hidden_line_deduction_hp_threshold_gate() -> void:
	var vw_def := load("res://data/npc/virtual_work.tres") as NPCDefinition
	var ses := BattleSession.new(vw_def, [])
	ses.start()
	ses.enemy.ponder()
	ses.enemy.ponder()
	assert_false(ses.can_understand(), "满血时即使寻思 2 次也不能理解虚功（先算后悟）")
	ses.enemy.attack(1.0, 3.0) # 7.5 - 4.0 = 3.5 (46.7% <= 55%)
	assert_true(ses.can_understand(), "暴算削血至 <=55% 后立刻解锁理解")

func test_fake_a_one_hit_collapse_and_no_understand() -> void:
	var fa_def := load("res://data/npc/fake_a.tres") as NPCDefinition
	var ses := BattleSession.new(fa_def, [])
	ses.start()
	assert_false(ses.can_understand(), "假 BOSS a 不可理解")
	ses.perform(BattleSession.Action.ATTACK, {"accuracy": 1.0})
	assert_true(ses.enemy.is_defeated(), "假 BOSS a 单次暴算即碎裂")

func test_lv1_fragments_instant_heal_and_impulse_burst() -> void:
	Progress.reset_run()
	Progress.player_hp = 10.0
	Progress.effects.apply(ItemDefinition.Effect.INSTANT_HEAL, 7.0, 0.0, Progress)
	assert_true(is_equal_approx(Progress.player_hp, 17.0), "谐振碎片立即回复 +7 HP")
	Progress.effects.apply(ItemDefinition.Effect.IMPULSE_BURST, 1.2, 0.0, Progress)
	var vw_def := load("res://data/npc/virtual_work.tres") as NPCDefinition
	var ses := BattleSession.new(vw_def, [])
	ses.player_state = Progress
	ses.start()
	var res := ses.perform(BattleSession.Action.ATTACK, {"accuracy": 0.5})
	assert_true(float(res["damage"]) >= 2.8, "冲量碎片强制 1.65x 暴击 + 1.2 附加直伤")
	Progress.reset_run()

func test_blue_singularity_gravity_arena_setups() -> void:
	var bl := BattleLayer.new()
	var av := BattleAvatar.new()
	av.name = "Avatar"
	bl.add_child(av)
	bl.avatar = av
	bl._setup_lv1_gravity_arena("non_inertial", 0)
	assert_true(av.gravity_mode and bl._platforms.size() == 5, "非惯性系启用蓝奇点重力 + 5 块立体踏板")
	bl._setup_lv1_gravity_arena("lagrangian", 0)
	assert_true(av.gravity_mode and bl._platforms.size() == 5, "拉格朗日量启用 5 块双势阱立体踏板")
	bl._setup_lv1_gravity_arena("accel_boss", 0)
	assert_true((not av.gravity_mode) and bl._platforms.is_empty(), "BOSS a 一阶段为自由态")
	bl._setup_lv1_gravity_arena("accel_boss", 1)
	assert_true(av.gravity_mode and bl._platforms.size() == 5, "BOSS a 二阶段切入蓝奇点重力 + 5 块立体踏板")
	# 验证减重力高跳可达所有踏板且重力模式下 # 碎片不悬空
	var max_jump_h := (av.gravity_jump_speed * av.gravity_jump_speed) / (2.0 * av.gravity_accel)
	assert_true(max_jump_h >= 145.0, "蓝奇点减重力后最大跳高 >= 145px")
	var low_plat := bl._platforms[0] as BattlePlatform
	assert_true((BattleLayer.ARENA.end.y - low_plat.global_position.y) <= max_jump_h - 40.0, "下层踏板轻松一跳可达")
	var frag := ActionFragment.new(0, Vector2(640, 160), "#")
	bl._clamp_fragment_for_gravity(frag, 0)
	assert_true(frag.pos.y >= 240.0, "重力模式下 # 碎片必在踏板/地面可跳及高度内")
	bl.free()

func test_all_lv1_npcs_have_choreographed_patterns() -> void:
	for nid in ["forced_osc", "ang_momentum", "non_inertial", "rolling", "coupled_osc",
			"hemisphere", "accel_boss", "virtual_work", "lagrangian", "hamilton_jacobi",
			"poisson_bracket", "noether", "fake_a"]:
		assert_true(FormationChoreographer.owns_primary_bullets(nid), "缺少专属编舞: " + nid)
	for mid in ["lv1_friction", "lv1_constraint", "lv1_coord_q", "lv1_mom_p"]:
		assert_true(FormationChoreographer.is_choreographed_mob(mid), "缺少小怪专属编舞: " + mid)
	var nd := load("res://data/npc/noether.tres") as NPCDefinition
	assert_eq(nd.phases.size(), 3, "诺特定理应有 3 个对称性战斗阶段")

func test_two_calculators_do_not_stack() -> void:
	var inv := Inventory.new()
	inv.equip_capacity = 4
	inv.add("fx82ex", 1)
	inv.add("fx991", 1)
	inv.equip("fx82ex")
	inv.equip("fx991")
	var ses := BattleSession.new(load("res://data/npc/forced_osc.tres"), [])
	ses.inventory = inv
	assert_true(is_equal_approx(ses._equipped_attack_bonus(), 0.45), "同时带两台计算器不叠加，只取最强 0.45")

func test_ponder_gated_by_hp_and_prerequisites() -> void:
	var vw_def := load("res://data/npc/virtual_work.tres") as NPCDefinition
	var ses := BattleSession.new(vw_def, [])
	ses.start()
	assert_false(ses.can_ponder(), "虚功满血未达刻度线时禁止寻思")
	ses.enemy.attack(1.0, 3.0)
	assert_true(ses.can_ponder(), "虚功血量 <=55% 后开放寻思")

	var boss_def := load("res://data/npc/accel_boss.tres") as NPCDefinition
	var bses := BattleSession.new(boss_def, [])
	bses.understood = ["forced_osc", "ang_momentum"]
	bses.start()
	assert_false(bses.can_ponder(), "缺少主线理解前置时 BOSS a 不开放寻思")
	bses.understood = ["forced_osc", "ang_momentum", "non_inertial"]
	assert_true(bses.can_ponder(), "满足 3 个主线前置后 BOSS a 开放寻思")

	var fa_ses := BattleSession.new(load("res://data/npc/fake_a.tres"), [])
	fa_ses.start()
	assert_false(fa_ses.can_ponder(), "假 BOSS a 永远不开放寻思")

func test_wall_covers_top_and_bottom_edges_and_noether_ring_has_gaps() -> void:
	var f := GlyphField.new()
	var ar := Rect2(190.0, 140.0, 900.0, 460.0)
	GlyphFormations.spawn_wall(f, ar, "v", -1.0, 370.0, 100.0, 180.0, "∫", Color.WHITE, 1.0)
	var min_y := 9999.0
	var max_y := -9999.0
	for p in f.particles():
		if p.alive:
			min_y = minf(min_y, p.pos.y)
			max_y = maxf(max_y, p.pos.y)
	assert_true(min_y <= ar.position.y + 8.0, "竖墙必须覆盖到顶端边线")
	assert_true(max_y >= ar.end.y - 8.0, "竖墙必须覆盖到底端边线")
	f.reset()
	var made := GlyphFormations.spawn_ring(f, ar.get_center(), 32.0, 160.0, 0.0, 1.05, "○", Color.WHITE, 2.0, 30, 4.0, 8.0, 19, true)
	assert_true(made > 12 and made < 26, "诺特双对称缺口环必须留有清晰缺口")
	f.free()

func test_lv1_equipment_runtime_hooks_and_cameo_vanish() -> void:
	Progress.reset_run()
	# S（哈密顿-雅可比）推弹验证 + S' 重力切换无敌帧验证
	var bl := BattleLayer.new()
	var f := GlyphField.new()
	var p = f.acquire()
	p.is_bullet = true
	p.alive = true
	p.pos = Vector2(540.0, 370.0)
	bl._fields = [f]
	var pushed := bl._push_bullets_away(Vector2(500.0, 370.0), 28.0)
	assert_eq(pushed, 1, "S 装备应向外推移场上弹幕")
	assert_true(p.pos.x >= 567.5, "弹幕向外退开 >= 28px")

	var inv := Inventory.new()
	inv.equip_capacity = 4
	inv.add("non_inertial", 1)
	inv.equip("non_inertial")
	bl.inventory_source = inv
	var ses := BattleSession.new(load("res://data/npc/non_inertial.tres"), [])
	ses.start()
	bl.session = ses
	bl._on_avatar_gravity_changed(Vector2.UP)
	assert_true(ses._invuln >= 0.39, "装备 S' 时重力方向切换立刻赋予 0.4s 无敌帧")
	f.free()
	bl.free()

	# Lv1ACameo 交互后消失并持久化
	var cameo_sc := load("res://overworld/lv1_a_cameo.gd") as Script
	var cameo = cameo_sc.new()
	cameo.event_flag = "lv1_a_cameo_rotary"
	cameo.lock_route = "main"
	cameo._activate()
	assert_false(cameo.visible, "a 过场现身交互后应立即退场消失")
	assert_eq(Progress.lv1_route, "main", "旋转回廊 a 初现应同步锁定 main 线")
	cameo.free()
	Progress.reset_run()

func test_all_16_lv1_maps_instantiate_cleanly() -> void:
	var maps := [
		"lv1_entry", "lv1_plain", "lv1_side_rolling", "lv1_corr_1",
		"lv1_rotary", "lv1_side_coupled", "lv1_hub_shop", "lv1_shop_com",
		"lv1_corr_2", "lv1_inverted", "lv1_side_hemi", "lv1_core_a",
		"lv1_h_virtual", "lv1_h_corr", "lv1_h_wing", "lv1_h_circle",
	]
	for mid in maps:
		var ps := load("res://maps/%s.tscn" % mid) as PackedScene
		var inst := ps.instantiate() if ps != null else null
		assert_true(inst != null, "地图加载失败: " + mid)
		if inst != null:
			inst.free()

func test_lv1_dialogue_bank_per_round_and_gates() -> void:
	var bank_sc := load("res://data/lv1_dialogue_bank.gd") as Script
	assert_true(bank_sc != null, "Lv1DialogueBank 脚本可正常加载")
	var all_ids := [
		"forced_osc", "ang_momentum", "non_inertial",
		"rolling", "coupled_osc", "hemisphere", "accel_boss",
		"virtual_work", "lagrangian", "hamilton_jacobi", "poisson_bracket",
		"noether", "fake_a",
		"lv1_friction", "lv1_constraint", "lv1_coord_q", "lv1_mom_p",
	]
	for nid in all_ids:
		assert_true(bool(bank_sc.call("has_entry", nid)), "Lv1DialogueBank 缺少条目: " + nid)

	# 分轮不同选项 + fx82ex 条件选项验证
	var inv := Inventory.new()
	var ses := BattleSession.new(load("res://data/npc/forced_osc.tres"), [])
	ses.inventory = inv
	ses.use_dialogue_bank = true
	ses.start()
	var opts_r1 := ses.ponder_options()
	assert_eq(opts_r1.size(), 3, "forced_osc R1 应有 3 个选项")
	var c1 := ses.ponder_correct()
	assert_true(c1 >= 0 and c1 < opts_r1.size(), "forced_osc R1 应有合法正确项")
	var res1 := ses.perform(BattleSession.Action.PONDER, {"choice": c1})
	assert_true(bool(res1.get("correct", false)), "选对 R1 应判定正确")
	var opts_r2_no_calc := ses.ponder_options()
	assert_eq(opts_r2_no_calc.size(), 3, "未持有 fx82ex 时 forced_osc R2 应有 3 个选项")
	assert_true(opts_r2_no_calc != opts_r1, "R2 选项应与 R1 完全不同")
	inv.add("fx82ex", 1)
	var opts_r2_with_calc := ses.ponder_options()
	assert_eq(opts_r2_with_calc.size(), 4, "持有 fx82ex 时 forced_osc R2 应解锁第 4 个计算器选项")

	# 前置门控 missing_req 与隐藏线血量门控 hp_gate_line
	var ses_a := BattleSession.new(load("res://data/npc/accel_boss.tres"), [])
	ses_a.use_dialogue_bank = true
	ses_a.start()
	assert_true(ses_a.enemy_line().find("听不见我") >= 0, "未理解三精英时 accel_boss 应显示 missing_req")

	var ses_vw := BattleSession.new(load("res://data/npc/virtual_work.tres"), [])
	ses_vw.use_dialogue_bank = true
	ses_vw.start()
	assert_true(ses_vw.enemy_line().find("太实了") >= 0, "满血时 virtual_work 应显示 hp_gate_line")

func test_lv1_audio_assets_load_and_map_routing() -> void:
	var am_sc := load("res://core/audio_manager.gd") as Script
	var am = am_sc.new()
	var bgms := [
		"lv1_main_explore", "lv1_hidden_explore", "lv1_shop_com",
		"lv1_battle_mob", "lv1_battle_elite", "lv1_battle_accel", "lv1_battle_noether",
	]
	for b in bgms:
		var st = am._find_stream(am.BGM_DIR, b, am.BGM_EXTS)
		assert_true(st != null, "第 1 章 BGM 加载失败: " + b)
	var sfxs := [
		"lv1_striker_hit", "lv1_striker_miss", "lv1_lever_up", "lv1_door_open", "lv1_dash",
	]
	for s in sfxs:
		var sst = am._find_stream(am.SFX_DIR, s, am.SFX_EXTS)
		assert_true(sst != null, "第 1 章 SFX 加载失败: " + s)
	am.free()
