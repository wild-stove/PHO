extends Node2D
## M2a 运行时验证：把测试里的关键结论在真实引擎里再跑一遍，数字打进游戏日志。
## 没有视觉内容 —— 它的作用是"引擎真的能算对"。

class CouplingTensor extends TensorField:
	func sample(_pos: Vector2) -> Mat2:
		return Mat2.new(1.0, 0.5, 0.5, 1.0)

func _make(model: MovementModel) -> AgentBody:
	var b := AgentBody.new()
	b.resolver = MovementResolver.new(model)
	add_child(b)
	return b

func _run(b: AgentBody, seconds: float, input: Vector2) -> void:
	var dt := 1.0 / 60.0
	for _i in range(int(round(seconds / dt))):
		b.integrate(dt, input)

func _ready() -> void:
	var side := MovementModel.side_default()
	var top := MovementModel.topdown_default()

	# 1) 侧视：重力向下
	var a := _make(side)
	_run(a, 0.5, Vector2(1.0, 0.0))
	print("[movement_lab] SIDE      v=(%.1f, %.1f) pos=(%.1f, %.1f)" % [a.velocity.x, a.velocity.y, a.global_position.x, a.global_position.y])

	# 2) 俯视：竖直与水平完全一致（同一句 integrate）
	var h := _make(top)
	var v := _make(top)
	_run(h, 0.5, Vector2(1.0, 0.0))
	_run(v, 0.5, Vector2(0.0, 1.0))
	print("[movement_lab] TOPDOWN   vx=%.4f vy=%.4f  diff=%.8f  posdiff=%.8f" % [
		h.velocity.x, v.velocity.y, absf(h.velocity.x - v.velocity.y),
		absf(h.global_position.x - v.global_position.y)])

	# 3) 同一运动体：只换模型数据，代码不动
	var swap := _make(side)
	_run(swap, 0.5, Vector2(0.0, -1.0))
	var side_vy := swap.velocity.y
	swap.velocity = Vector2.ZERO
	swap.resolver.set_base(top)
	_run(swap, 0.5, Vector2(0.0, -1.0))
	print("[movement_lab] SWAP      side_vy=%.1f -> topdown_vy=%.1f" % [side_vy, swap.velocity.y])

	# 4) 过渡：重力连续衰减
	var r := MovementResolver.new(side)
	r.transition_to(top, 1.0)
	r.advance(0.5)
	var mid := r.sample(Vector2.ZERO)
	var gm: Vector2 = mid.gravity
	var wm: float = mid.vertical_blend
	r.advance(0.6)
	var end := r.sample(Vector2.ZERO)
	var ge: Vector2 = end.gravity
	var we: float = end.vertical_blend
	print("[movement_lab] BLEND     mid(g=%.1f w=%.2f) -> end(g=%.3f w=%.2f)" % [gm.y, wm, ge.y, we])

	# 5) 自定义阻力张量：耦合
	var m := MovementModel.topdown_default()
	m.drag_field = CouplingTensor.new()
	m.ground_friction = 0.0
	m.accel = 0.0
	var c := _make(m)
	c.velocity = Vector2(100.0, 0.0)
	_run(c, 0.1, Vector2.ZERO)
	print("[movement_lab] TENSOR    v=(%.2f, %.2f)  <- x 方向速度produce y 分量" % [c.velocity.x, c.velocity.y])
