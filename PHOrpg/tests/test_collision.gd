@tool
extends McpTestSuite
## M2c 测试：分轴 AABB 推进 + AgentBody 落地。
##
## 注意：推进是**非扫掠**的（先移动再解重叠），所以单帧位移大于障碍厚度会穿过去。
## 实际帧位移由 max_fall_speed 限住（780 -> 60fps 下 13px/帧），远小于任何碰撞体厚度。

func suite_name() -> String:
	return "collision"

func _colliders(specs: Array) -> ColliderSet:
	var root := track(Node2D.new()) as Node2D
	for spec in specs:
		var r := StaticRect.new()
		r.position = Vector2(spec[0], spec[1])
		r.size = Vector2(spec[2], spec[3])
		if spec.size() > 4:
			r.enabled = bool(spec[4])
		root.add_child(r)
	var cs := ColliderSet.new()
	cs.build_from(root)
	return cs

func test_empty_set_is_transparent() -> void:
	var cs := ColliderSet.new()
	assert_true(cs.is_empty())
	var res := cs.move_and_collide(Vector2.ZERO, Vector2(8, 8), Vector2(100, 100))
	assert_eq(res.position, Vector2(100, 100))
	assert_false(res.on_floor)

func test_lands_on_ground() -> void:
	# 地面中心 y=100、高 20 -> 顶面 y=90；半高 18 -> 应停在 y=72
	var cs := _colliders([[0.0, 100.0, 400.0, 20.0]])
	var res := cs.move_and_collide(Vector2(0, 60), Vector2(7, 18), Vector2(0, 40))
	assert_true(res.on_floor, "应报 on_floor")
	assert_true(res.blocked_y)
	assert_true(absf(res.position.y - 72.0) < 0.001, "应停在地面顶减去半高")
	assert_true(absf(res.position.x) < 0.001, "X 不应被影响")

func test_ceiling_blocks_upward() -> void:
	# 天花板中心 y=-100、高 20 -> 底面 y=-90；半高 18 -> 应停在 y=-72
	var cs := _colliders([[0.0, -100.0, 400.0, 20.0]])
	var res := cs.move_and_collide(Vector2(0, -60), Vector2(7, 18), Vector2(0, -40))
	assert_true(res.on_ceiling)
	assert_true(absf(res.position.y - (-72.0)) < 0.001)

func test_wall_blocks_horizontal() -> void:
	# 墙中心 x=100、宽 20 -> 左面 x=90；半宽 7 -> 应停在 x=83
	var cs := _colliders([[100.0, 0.0, 20.0, 200.0]])
	var res := cs.move_and_collide(Vector2(0, 0), Vector2(7, 18), Vector2(95, 0))
	assert_true(res.blocked_x)
	assert_true(absf(res.position.x - 83.0) < 0.001)
	assert_false(res.on_floor)

func test_diagonal_into_floor_keeps_horizontal_motion() -> void:
	# 分轴推进的关键性质：撞地面的那一帧，水平位移不能被吞掉
	var cs := _colliders([[0.0, 100.0, 400.0, 20.0]])
	var res := cs.move_and_collide(Vector2(0, 60), Vector2(7, 18), Vector2(30, 40))
	assert_true(res.on_floor, "应被地面接住")
	assert_true(absf(res.position.x - 30.0) < 0.001, "X 不应因为撞地面而丢失")
	assert_true(absf(res.position.y - 72.0) < 0.001)

func test_disabled_rect_is_ignored() -> void:
	var cs := _colliders([[0.0, 100.0, 200.0, 20.0, false]])
	assert_true(cs.is_empty(), "禁用的碰撞体不应被收集")

func test_tunneling_limit_is_known() -> void:
	# 把已知限制本身钉成测试：非扫掠推进 + 超大单帧位移 = 穿过去。
	# 运行时靠 max_fall_speed 限速规避；若将来出现超薄平台 + 超高速，需要改扫掠。
	var cs := _colliders([[0.0, 100.0, 400.0, 20.0]])
	var res := cs.move_and_collide(Vector2.ZERO, Vector2(7, 18), Vector2(0, 500))
	assert_false(res.on_floor, "单帧 500px 会穿过 20px 厚地面 —— 已知限制")

func test_agent_body_lands_and_reports_floor() -> void:
	var cs := _colliders([[0.0, 100.0, 400.0, 20.0]])
	var body := track(AgentBody.new()) as AgentBody
	body.resolver = MovementResolver.new(MovementModel.side_default())
	body.collider_set = cs
	body.global_position = Vector2.ZERO
	var dt := 1.0 / 60.0
	for _i in range(120):
		body.integrate(dt, Vector2.ZERO)
	assert_true(body.is_on_floor, "落地后应报 on_floor")
	assert_true(absf(body.global_position.y - 72.0) < 1.0, "应停在地面上")
	assert_true(absf(body.velocity.y) < 1.0, "落地后竖直速度应归零")

func test_agent_body_without_colliders_falls_through() -> void:
	var body := track(AgentBody.new()) as AgentBody
	body.resolver = MovementResolver.new(MovementModel.side_default())
	body.global_position = Vector2.ZERO
	var dt := 1.0 / 60.0
	for _i in range(60):
		body.integrate(dt, Vector2.ZERO)
	assert_false(body.is_on_floor)
	assert_true(body.global_position.y > 100.0, "没有碰撞体就应该一直下坠")
