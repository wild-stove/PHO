@tool
extends McpTestSuite
## M2a 移动模型测试。
## 验收口径：同一套控制跑通侧视与俯视（切模型只改数据）；自定义重力场与阻力张量数值正确。

class PushRightField extends VectorField:
	func sample(_pos: Vector2) -> Vector2:
		return Vector2(300.0, 0.0)

class CouplingTensor extends TensorField:
	func sample(_pos: Vector2) -> Mat2:
		return Mat2.new(1.0, 0.5, 0.5, 1.0)

var _bodies: Array = []

func suite_name() -> String:
	return "movement"

func teardown() -> void:
	_bodies.clear()

func _body(model: MovementModel) -> AgentBody:
	var b := track(AgentBody.new()) as AgentBody
	b.resolver = MovementResolver.new(model)
	_bodies.append(b)
	return b

func _step(body: AgentBody, seconds: float, input: Vector2) -> void:
	var dt := 1.0 / 60.0
	var n := int(round(seconds / dt))
	for _i in range(n):
		body.integrate(dt, input)

# ---------------------------------------------------------------- Mat2

func test_mat2_basic_ops() -> void:
	var m := Mat2.new(1.0, 2.0, 3.0, 4.0)
	assert_true(is_equal_approx(m.det(), -2.0))
	assert_true(is_equal_approx(m.trace(), 5.0))
	var t := m.transpose()
	assert_true(is_equal_approx(t.xy, 3.0) and is_equal_approx(t.yx, 2.0))
	assert_true(absf(Mat2.identity().mul(Vector2(7, -3)).length() - Vector2(7, -3).length()) < 0.0001)

func test_mat2_symmetric_eigen_reconstructs() -> void:
	var m := Mat2.new(3.0, 1.0, 1.0, 3.0)
	var e := m.eigen_symmetric()
	assert_true(absf(e.x - 4.0) < 0.0001, "特征值1 应为 4")
	assert_true(absf(e.y - 2.0) < 0.0001, "特征值2 应为 2")
	assert_true(absf(e.z - PI / 4.0) < 0.0001, "特征向量角应为 45 度")

func test_exp_decay_isotropic() -> void:
	var d := Mat2.isotropic(2.0).exp_decay(0.5)
	assert_true(absf(d.xx - exp(-1.0)) < 0.0001)
	assert_true(absf(d.yy - exp(-1.0)) < 0.0001)
	assert_true(absf(d.xy) < 0.0001)

func test_exp_decay_anisotropic_keeps_other_axis() -> void:
	var d := Mat2.diagonal(10.0, 0.0).exp_decay(1.0)
	var v := d.mul(Vector2(1.0, 1.0))
	assert_true(absf(v.x - exp(-10.0)) < 1e-6, "x 轴应被强烈衰减")
	assert_true(absf(v.y - 1.0) < 1e-6, "y 轴阻力为 0，应原样保留")

func test_exp_decay_is_stable_where_explicit_would_explode() -> void:
	# 显式积分 v -= K*v*dt 会得到 1 - 1000*0.5 = -499（发散）；指数形式必须稳。
	var d := Mat2.diagonal(1000.0, 1000.0).exp_decay(0.5)
	assert_true(is_finite(d.xx) and is_finite(d.yy))
	assert_true(absf(d.xx) < 1e-100, "大系数只应趋近 0")

func test_exp_decay_nonsymmetric_matches_first_order() -> void:
	var m := Mat2.new(1.0, 2.0, 0.0, 1.0)
	var i0 := m.exp_decay(0.0)
	assert_true(is_equal_approx(i0.xx, 1.0) and is_equal_approx(i0.xy, 0.0), "dt=0 应为单位阵")
	var small := m.exp_decay(0.001)
	assert_true(absf(small.xy - (-0.002)) < 1e-5, "非对称张量走级数近似，一阶项应正确")

# ---------------------------------------------------------------- 场

func test_point_source_pulls_toward_center() -> void:
	var f := VectorFields.PointSource.new(Vector2.ZERO, 100.0, 0.0)
	var a := f.sample(Vector2(50.0, 0.0))
	assert_true(a.x < 0.0, "应指回中心")
	assert_true(absf(a.length() - 100.0) < 0.0001, "falloff=0 时强度恒定")

func test_linear_gradient_is_per_component() -> void:
	var f := VectorFields.LinearGradient.new(Vector2(10.0, 0.0), Vector2(0.0, 2.0))
	var a := f.sample(Vector2(5.0, 5.0))
	assert_true(absf(a.x - 10.0) < 0.0001)
	assert_true(absf(a.y - 10.0) < 0.0001)

func test_tensor_field_diagonal() -> void:
	var k := TensorFields.Diagonal.new(3.0, 0.5).sample(Vector2.ZERO)
	assert_true(is_equal_approx(k.xx, 3.0) and is_equal_approx(k.yy, 0.5))
	assert_true(is_equal_approx(k.xy, 0.0))

func test_custom_vector_field_steers_body() -> void:
	var m := MovementModel.topdown_default()
	m.gravity_field = PushRightField.new()
	m.vertical_mode = MovementModel.VerticalMode.GRAVITY
	m.max_fall_speed = 100000.0
	var b := _body(m)
	_step(b, 0.5, Vector2.ZERO)
	assert_true(b.velocity.x > 100.0, "自定义场应把运动体往右推")

func test_custom_tensor_field_couples_axes() -> void:
	var m := MovementModel.topdown_default()
	m.drag_field = CouplingTensor.new()
	m.ground_friction = 0.0
	m.accel = 0.0
	var b := _body(m)
	b.velocity = Vector2(100.0, 0.0)
	_step(b, 0.1, Vector2.ZERO)
	assert_true(absf(b.velocity.y) > 1.0, "带耦合的张量应让 x 方向速度produce y 方向分量")

# ---------------------------------------------------------------- 侧视

func test_side_mode_gravity_pulls_down() -> void:
	var b := _body(MovementModel.side_default())
	_step(b, 0.3, Vector2.ZERO)
	assert_true(b.velocity.y > 0.0, "侧视默认重力向下")

func test_side_mode_jump_overrides_gravity() -> void:
	var b := _body(MovementModel.side_default())
	b.is_on_floor = true
	b.jump()
	b.integrate(1.0 / 60.0, Vector2.ZERO)
	assert_true(b.velocity.y < 0.0, "跳跃应产生向上速度")

# ---------------------------------------------------------------- 俯视 & 同一套控制

func test_topdown_vertical_matches_horizontal_exactly() -> void:
	var model := MovementModel.topdown_default()
	var a := _body(model)
	var b := _body(model)
	_step(a, 0.5, Vector2(1.0, 0.0))
	_step(b, 0.5, Vector2(0.0, 1.0))
	assert_true(absf(a.velocity.x - b.velocity.y) < 0.0001, "俯视下竖直与水平必须完全一致")
	assert_true(absf(a.global_position.x - b.global_position.y) < 0.0001, "位移也必须一致")
	assert_true(absf(a.velocity.y) < 0.0001, "俯视无重力，竖直不应有自发速度")

func test_topdown_jump_does_nothing() -> void:
	var b := _body(MovementModel.topdown_default())
	b.jump()
	b.integrate(1.0 / 60.0, Vector2.ZERO)
	assert_true(absf(b.velocity.y) < 0.0001, "俯视没有跳跃概念")

func test_only_data_changes_between_modes() -> void:
	# 严格同一条代码路径：只换 resolver 的模型，integrate() 一个字都不改。
	var b := _body(MovementModel.side_default())
	_step(b, 0.5, Vector2(0.0, -1.0))
	assert_true(b.velocity.y > 0.0, "侧视：竖直输入不给速度，重力仍把玩家往下拉")

	b.velocity = Vector2.ZERO
	b.resolver.set_base(MovementModel.topdown_default())
	_step(b, 0.5, Vector2(0.0, -1.0))
	assert_true(b.velocity.y < -100.0, "俯视：同一句 integrate，竖直输入直接产生向上速度")

# ---------------------------------------------------------------- 过渡

func test_transition_blends_gravity_continuously() -> void:
	var base := MovementModel.side_default()
	var r := MovementResolver.new(base)
	r.transition_to(MovementModel.topdown_default(), 1.0)
	assert_true(r.is_transitioning())

	r.advance(0.5)
	var mid := r.sample(Vector2.ZERO)
	var gw: Vector2 = mid.gravity
	var bw: float = mid.vertical_blend
	assert_true(absf(bw - 0.5) < 0.03, "竖直归属应在中间")
	# 基准重力从模型里取，不写死 —— 重力是可调参数，写死就会在调参时假失败。
	var base_g: float = base.gravity_at(Vector2.ZERO).y
	assert_true(absf(gw.y - base_g * 0.5) < 30.0,
		"重力应衰减一半（基准 %.0f -> 期望 %.0f，实际 %.0f）" % [base_g, base_g * 0.5, gw.y])

	r.advance(0.6)
	var done := r.sample(Vector2.ZERO)
	var gd: Vector2 = done.gravity
	var bd: float = done.vertical_blend
	assert_true(absf(gd.y) < 0.001, "过渡结束后重力为 0")
	assert_true(absf(bd - 1.0) < 0.001)
	assert_false(r.is_transitioning(), "过渡应结束")
