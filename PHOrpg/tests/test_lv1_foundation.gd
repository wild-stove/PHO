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
	var sw := inst.get_node_or_null("InspectPendulumSwitch")
	assert_true(damper != null and sw != null, "lv1_plain 应包含 DamperLandmark 与 InspectPendulumSwitch")
	assert_eq(int(damper.get("pendulum_mode")), 0)
	assert_eq(int(sw.call("cycle_mode")), 1)
	assert_eq(int(damper.get("pendulum_mode")), 1)
	assert_true(String(sw.get("lines")[0]).contains("g/ω²"), "调谐档应反馈 g/ω²")
	assert_eq(int(sw.call("cycle_mode")), 2)
	assert_eq(int(sw.call("cycle_mode")), 0)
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
