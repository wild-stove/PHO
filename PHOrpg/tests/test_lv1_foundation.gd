@tool
extends McpTestSuite
## 第 1 关底层引擎（Phase 1）单测：
## - Top-Down 8 向对角线归一化 + 平面力学场 external_drift
## - Progress.lv1_route 不可逆路线锁定 + 单门「质心」商店回程绑定
## - BattleAvatar 蓝奇点重力态、四向重力 0.6s 预告切换、BattlePlatform 单向穿底与简谐载人

func suite_name() -> String:
	return "lv1_foundation"

# ---------------------------------------------------------------- Top-Down & 平面场

func test_topdown_diagonal_speed_is_normalized() -> void:
	var body := track(AgentBody.new()) as AgentBody
	body.resolver = MovementResolver.new(MovementModel.topdown_default())
	# 持续斜向输入 1 秒，达到稳态速度
	for _i in range(60):
		body.integrate(1.0 / 60.0, Vector2(1.0, 1.0))
	var spd := body.velocity.length()
	var max_s := MovementModel.topdown_default().max_speed
	assert_true(absf(spd - max_s) < 5.0, "斜走稳态速率应接近 max_speed(%f)，实得 %f" % [max_s, spd])

func test_external_drift_applies_and_auto_clears() -> void:
	var body := track(AgentBody.new()) as AgentBody
	body.resolver = MovementResolver.new(MovementModel.topdown_default())
	body.global_position = Vector2.ZERO
	body.add_external_drift(Vector2(60.0, 0.0))
	body.integrate(0.1, Vector2.ZERO)
	assert_true(absf(body.global_position.x - 6.0) < 0.1, "外场漂移 60px/s * 0.1s 应推进 6px")
	# 下一帧未注入外场时不应残留漂移
	body.integrate(0.1, Vector2.ZERO)
	assert_true(absf(body.global_position.x - 6.0) < 0.1, "外场漂移应在积分后自动清零")

# ---------------------------------------------------------------- lv1_route 锁定与商店防串线

func test_lv1_route_locks_once_and_binds_shop_door() -> void:
	var prev_route := Progress.lv1_route
	Progress.lv1_route = ""
	assert_false(Progress.is_lv1_route_locked())
	assert_true(Progress.lock_lv1_route("hidden"), "首次锁定 hidden 应成功")
	assert_true(Progress.is_lv1_route_locked())
	assert_false(Progress.lock_lv1_route("main"), "锁定后不可覆盖为 main")
	assert_eq(Progress.lv1_route, "hidden")
	var ret := Progress.lv1_shop_return_target()
	assert_eq(String(ret["map"]), "lv1_h_corr", "hidden 线商店南门必须回 lv1_h_corr")

	# 验证持久化序列化
	var snap := Progress.to_dict()
	assert_eq(String(snap["lv1_route"]), "hidden")
	Progress.lv1_route = ""
	Progress.apply_dict(snap)
	assert_eq(Progress.lv1_route, "hidden", "读档后应保留 lv1_route")

	# 验证 main 线绑定
	Progress.lv1_route = ""
	assert_true(Progress.lock_lv1_route("main"))
	assert_eq(String(Progress.lv1_shop_return_target()["map"]), "lv1_hub_shop")
	Progress.lv1_route = prev_route

# ---------------------------------------------------------------- 蓝奇点重力与盒内平台

func _make_blue_avatar() -> BattleAvatar:
	var av := track(BattleAvatar.new()) as BattleAvatar
	av.half_extent = Vector2(8.0, 8.0)
	av.arena_bounds = Rect2(190.0, 140.0, 900.0, 460.0)
	av.set_gravity_mode(true, Vector2.DOWN)
	return av

func test_blue_gravity_lands_on_floor_and_jumps() -> void:
	var av := _make_blue_avatar()
	av.global_position = Vector2(640.0, 500.0)
	for _i in range(60):
		av.step_gravity(1.0 / 60.0, Vector2.ZERO, false, false)
	assert_true(av.gravity_grounded, "蓝奇点应稳稳落在底壁")
	assert_true(absf(av.global_position.y - (600.0 - 8.0)) < 0.5)

	var y0 := av.global_position.y
	av.step_gravity(1.0 / 60.0, Vector2(0.0, -1.0), true, true)
	for _i in range(8):
		av.step_gravity(1.0 / 60.0, Vector2(0.0, -1.0), false, true)
	assert_true(av.global_position.y < y0 - 30.0, "起跳后应明显离地上升")
	assert_false(av.gravity_grounded)

func test_blue_gravity_one_way_platform_and_harmonic_ride() -> void:
	var av := _make_blue_avatar()
	var plat := track(BattlePlatform.new()) as BattlePlatform
	plat.setup(Vector2(640.0, 420.0), Vector2(160.0, 14.0), Vector2(60.0, 0.0), 2.0, 0.0, true)
	av.platforms = [plat]
	# 从踏板上方落下来
	av.global_position = Vector2(640.0, 380.0)
	for _i in range(40):
		plat.step_platform(1.0 / 60.0)
		av.step_gravity(1.0 / 60.0, Vector2.ZERO, false, false)
	assert_true(av.gravity_grounded, "应落在单向平台上")
	var expected_y := 420.0 - 7.0 - 8.0
	assert_true(absf(av.global_position.y - expected_y) < 1.0, "应贴紧平台上表面 y=%f，实得 %f" % [expected_y, av.global_position.y])
	assert_true(absf(av.global_position.x - 640.0) > 5.0, "应随简谐移动平台水平同步位移")

func test_blue_gravity_scheduled_direction_flip() -> void:
	var av := _make_blue_avatar()
	av.global_position = Vector2(640.0, 370.0)
	var changed_to: Array = []
	av.gravity_dir_changed.connect(func(d: Vector2) -> void: changed_to.append(d))
	av.schedule_gravity_dir(Vector2.RIGHT, 0.60)
	assert_true(av.gravity_warn_ratio() > 0.9, "预约后预告比应接近 1.0")
	assert_eq(av.gravity_dir, Vector2.DOWN, "预告期内重力方向尚未切换")

	# 步进 0.7 秒完成切换并向右壁坠落
	for _i in range(60):
		av.step_gravity(1.0 / 60.0, Vector2.ZERO, false, false)
	assert_eq(av.gravity_dir, Vector2.RIGHT, "0.6s 预告结束后重力应切向右")
	assert_eq(changed_to.size(), 1)
	assert_true(av.global_position.x > 700.0, "切向右重力后奇点应向右壁加速坠落")

func test_blue_gravity_extra_air_jump() -> void:
	var av := _make_blue_avatar()
	av.extra_air_jumps = 1
	av.global_position = Vector2(640.0, 592.0)
	av.step_gravity(1.0 / 60.0, Vector2.ZERO, false, false)
	assert_true(av.gravity_grounded)
	# 一段跳
	av.step_gravity(1.0 / 60.0, Vector2(0.0, -1.0), true, true)
	for _i in range(10):
		av.step_gravity(1.0 / 60.0, Vector2.ZERO, false, false)
	# 空中二段跳（S' 装备预留）
	av.step_gravity(1.0 / 60.0, Vector2(0.0, -1.0), true, true)
	assert_true(av.velocity.y < -250.0, "空中二段跳应重新赋予向上初速")

func test_lv1_plain_pendulum_switch_cycles_damper() -> void:
	var ps := load("res://maps/lv1_plain.tscn") as PackedScene
	assert_true(ps != null, "lv1_plain.tscn 应可加载")
	var inst := ps.instantiate()
	var damper := inst.get_node_or_null("DamperLandmark")
	var w_short := inst.get_node_or_null("WinchShort")
	var w_long := inst.get_node_or_null("WinchLong")
	assert_true(damper != null and w_short != null and w_long != null, "lv1_plain 应包含 DamperLandmark 与双绞盘 WinchShort/WinchLong")
	Progress.reach.erase("lv1_t1_tuned")
	assert_true(not bool(damper.call("is_tuned")), "初始摆长应处于失谐态")
	# 站在放长绞盘踏板上持续约 1.8s（0.52 + 1.8*0.28 = 1.024）精准落入反相吸振甜蜜点
	for _i in range(18):
		w_long.call("step_adjust", 0.1)
	assert_true(bool(damper.call("is_tuned")), "站立放长摆臂至 l≈1.0 应达成反相吸振")
	assert_true(Progress.count("lv1_t1_tuned") > 0, "达成反相吸振应持久化记录")
	# 继续站着不走会调过头重新失谐！
	for _i in range(10):
		w_long.call("step_adjust", 0.1)
	assert_true(not bool(damper.call("is_tuned")), "继续站立应调过头重新失谐")
	# 改踩收短绞盘回拉至甜蜜点
	for _i in range(10):
		w_short.call("step_adjust", 0.1)
	assert_true(bool(damper.call("is_tuned")), "改踩收短绞盘应能回拉至反相吸振甜蜜点")
	Progress.reach.erase("lv1_t1_tuned")
	inst.free()

func test_lv1_entry_layered_structure() -> void:
	var ps := load("res://maps/lv1_entry.tscn") as PackedScene
	assert_true(ps != null, "lv1_entry.tscn 应可加载")
	var inst := ps.instantiate()
	assert_true(inst.get_node_or_null("AbyssBackdrop") != null, "lv1_entry 应具备独立 AbyssBackdrop")
	assert_true(inst.get_node_or_null("Scenery") != null, "lv1_entry 应具备 Scenery")
	assert_true(inst.get_node_or_null("LampWest") != null, "lv1_entry 应具备独立路灯 LampWest")
	var lamp_b := inst.get_node("LampBalcony") as Node2D
	var overlook := inst.get_node("InspectOverlook") as Node2D
	assert_eq(String(overlook.get("icon_id")), "telescope", "观景台眺望点应具备黄铜望远镜视觉锚点")
	assert_true(lamp_b.position.distance_to(overlook.position) >= 100.0, "观景台望远镜与路灯触发区应充分错开避免叠框")
	assert_true((inst.get("camera_limits") as Rect2).size.x > 0.0, "lv1_entry 应设置 camera_limits 防止露边")
	inst.free()

func test_save_select_defaults_to_last_slot() -> void:
	var prev := Progress.current_slot
	Progress.current_slot = 2
	var ss := SaveSelect.new()
	ss.mode = SaveSelect.Mode.SAVE
	ss.summary_source = func() -> Array:
		return [{"exists": true}, {"exists": false}, {"exists": true}]
	ss.refresh()
	assert_eq(ss.cursor, 2, "存档窗口应默认将光标停在上一次读/存的槽位 2")
	ss.free()
	Progress.current_slot = prev

func test_lv1_phase3_batch1_maps_and_rotary_minigame() -> void:
	for path in ["res://maps/lv1_side_rolling.tscn", "res://maps/lv1_corr_1.tscn", "res://maps/lv1_rotary.tscn"]:
		var ps := load(path) as PackedScene
		assert_true(ps != null, "应能加载 %s" % path)
		var inst := ps.instantiate()
		assert_true((inst.get("camera_limits") as Rect2).size.x > 0.0, "%s 应配置 camera_limits" % path)
		if path.ends_with("lv1_rotary.tscn"):
			var lm := inst.get_node_or_null("RotaryLandmark")
			var sw := inst.get_node_or_null("InspectRotarySwitch")
			assert_true(lm != null and sw != null, "lv1_rotary 应包含 RotaryLandmark 与 InspectRotarySwitch")
			# 不在正西窗口时敲击应判定击空
			lm.set("_phi", 0.0)
			var miss: Dictionary = sw.call("strike")
			assert_true(not bool(miss["hit"]), "小球不在正西准星时敲击应击空")
			# 瞄准正西窗口施加冲量：顺势（δ̇ ≥ 0）叠加增大振幅，逆势（δ̇ < 0）抵消减小振幅！
			var w0 := float(lm.call("current_omega"))
			lm.set("_phi", PI)
			var r1: Dictionary = sw.call("strike")
			assert_true(bool(r1["hit"]) and bool(r1["pumped"]), "第 1 次顺势敲击应激发章动")
			lm.set("_phi", PI)
			var r2: Dictionary = sw.call("strike")
			assert_true(bool(r2["hit"]) and float(r2["amp_after"]) > float(r1["amp_after"]), "同相顺势第 2 次敲击应继续叠加增大振幅")
			# 反相（向内回摆 δ̇ < 0）敲击应抵消一部分振幅
			lm.set("_delta", 0.0)
			lm.set("_delta_dot", -0.50)
			lm.set("_phi", PI)
			var r3: Dictionary = sw.call("strike")
			assert_true(bool(r3["hit"]) and float(r3["amp_after"]) < float(r3["amp_before"]), "逆势回摆敲击应抵消减小振幅")
			# 验证 θ = θ_M 慢速谷底与 θ = θ_min 加速波峰
			lm.set("_delta", 0.50)
			var w_min := float(lm.call("current_omega"))
			lm.set("_delta", -0.35)
			var w_max := float(lm.call("current_omega"))
			assert_true(w_min < w0 and w_max > w0, "由 42 复 T6 第 (2) 问：章动后 ω(t) 应在 ω₀ 上下周期振荡")
		inst.free()

func test_static_ellipse_solid_and_hollow() -> void:
	var root_n := Node2D.new()
	var pit := StaticEllipse.new()
	pit.position = Vector2(500.0, 500.0)
	pit.radii = Vector2(100.0, 80.0)
	pit.hollow = false
	root_n.add_child(pit)
	var ring := StaticEllipse.new()
	ring.position = Vector2(500.0, 500.0)
	ring.radii = Vector2(300.0, 240.0)
	ring.hollow = true
	ring.openings = Array([Rect2(150.0, 460.0, 120.0, 80.0)], TYPE_RECT2, "", null)
	root_n.add_child(ring)
	var cs := ColliderSet.new()
	cs.build_from(root_n)
	# 试图闯入内椭圆 -> 被平滑推回边界外
	var res_in := cs.move_and_collide(Vector2(550.0, 500.0), Vector2(10.0, 10.0), Vector2(-10.0, 0.0))
	assert_true((res_in["position"] as Vector2).x >= 609.0, "实心椭圆应把玩家平滑推回边界外")
	# 试图从非豁口走出外椭圆 -> 被拉回外环内
	var res_out := cs.move_and_collide(Vector2(500.0, 740.0), Vector2(10.0, 10.0), Vector2(0.0, 30.0))
	assert_true((res_out["position"] as Vector2).y <= 731.0, "空心椭圆非豁口处应把玩家留在环内")
	# 从西侧豁口走出 -> 允许穿过
	var res_open := cs.move_and_collide(Vector2(210.0, 500.0), Vector2(10.0, 10.0), Vector2(-30.0, 0.0))
	assert_true((res_open["position"] as Vector2).x <= 181.0, "空心椭圆豁口处应允许自由穿出")
	root_n.free()

func test_lv1_batch2_maps_and_kapitza() -> void:
	var reg: MapRegistry = load("res://data/map_registry.tres") as MapRegistry
	for mid in ["lv1_side_coupled", "lv1_hub_shop", "lv1_corr_2", "lv1_inverted"]:
		assert_true(reg.has_map(mid), "Batch 2 地图 %s 应已注册" % mid)
		var ps := load(String(reg.entries[mid]["scene"])) as PackedScene
		assert_true(ps != null, "Batch 2 地图 %s 应能正常加载" % mid)
		if ps != null:
			var inst := ps.instantiate()
			assert_true(bool(inst.get("topdown_mode")), "%s 应启用 Top-Down 模式" % mid)
			inst.free()

	# 验证 CPhO 40 决 T2 卡皮察倒立摆真实物理：
	# 1) ω < ω_c 时从底部起摆不能稳定倒立；
	# 2) ω > ω_c 时从底部起摆能稳定锁在 θ ≈ π 并打开北方悬桥门。
	var inv_ps := load("res://maps/lv1_inverted.tscn") as PackedScene
	if inv_ps != null:
		var inst := inv_ps.instantiate()
		var lm := inst.get_node_or_null("InvertedLandmark")
		var kick := inst.get_node_or_null("InspectKapitzaKick")
		var gate := inst.get_node_or_null("NorthBridgeGate")
		assert_true(lm != null and kick != null and gate != null, "lv1_inverted 应包含卡皮察地标、起摆杠杆与北桥门")
		if lm != null and kick != null and gate != null:
			assert_false(bool(lm.call("is_inverted_stable")), "初始低频下卡皮察细杆不应倒立稳定")
			assert_true(bool(gate.get("enabled")), "初始时北桥门应关闭阻挡")
			# 低频 ω = 14 < ω_c ≈ 25.82 轻推，模拟 4 秒后应倒回下方
			kick.call("kick")
			for _i in range(200):
				lm.call("_process", 0.02)
			assert_false(bool(lm.call("is_inverted_stable")), "低频 ω < ω_c 轻推后不应稳定倒立")
			# 升频至 ω = 38 > ω_c 后再轻推，模拟 4 秒后应稳稳倒立在 θ ≈ π 并自动打开北桥门
			lm.call("set_drive_omega", 38.0)
			lm.set("_theta", 0.08)
			lm.set("_theta_dot", 0.0)
			kick.call("kick")
			for _i in range(200):
				lm.call("_process", 0.02)
			assert_true(bool(lm.call("is_inverted_stable")), "高频 ω > ω_c 轻推后应稳定倒立于 θ ≈ π")
			assert_false(bool(gate.get("enabled")), "卡皮察倒立稳定后北桥门应自动打开")
		inst.free()

func test_lv1_batch3_main_finale() -> void:
	var reg: MapRegistry = load("res://data/map_registry.tres") as MapRegistry
	for mid in ["lv1_side_hemi", "lv1_core_a"]:
		assert_true(reg.has_map(mid), "Batch 3 地图 %s 应已注册" % mid)
		var ps := load(String(reg.entries[mid]["scene"])) as PackedScene
		assert_true(ps != null, "Batch 3 地图 %s 应能正常加载" % mid)
		if ps != null:
			var inst := ps.instantiate()
			assert_true(bool(inst.get("topdown_mode")), "%s 应启用 Top-Down 模式" % mid)
			inst.free()

	# 验证方形门推开机关：初始门锁闭，调用 open_door() 后门打开
	var core_ps := load("res://maps/lv1_core_a.tscn") as PackedScene
	if core_ps != null:
		var inst := core_ps.instantiate()
		var door := inst.get_node_or_null("InspectSquareDoor")
		var gate := inst.get_node_or_null("SquareDoorGate")
		assert_true(door != null and gate != null, "lv1_core_a 应包含方形门交互与碰撞门")
		if door != null and gate != null:
			assert_true(bool(gate.get("enabled")), "方形门初始应关闭")
			door.call("open_door")
			assert_false(bool(gate.get("enabled")), "推开方形门后应解除通道阻挡")
		inst.free()

func test_lv1_hidden_line_maps() -> void:
	var reg: MapRegistry = load("res://data/map_registry.tres") as MapRegistry
	for mid in ["lv1_h_virtual", "lv1_h_corr", "lv1_h_wing", "lv1_h_circle"]:
		assert_true(reg.has_map(mid), "隐藏线地图 %s 应已注册" % mid)
		var ps := load(String(reg.entries[mid]["scene"])) as PackedScene
		assert_true(ps != null, "隐藏线地图 %s 应能正常加载" % mid)
		if ps != null:
			var inst := ps.instantiate()
			assert_true(bool(inst.get("topdown_mode")), "%s 应启用 Top-Down 模式" % mid)
			inst.free()
