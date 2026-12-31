class_name AgentBody
extends Node2D
## 2D 运动体：只做积分与 AABB 碰撞，**不认识侧视还是俯视**。
##
## 两个外部输入决定它的行为：
##   - MovementResolver 给 gravity / drag / vertical_blend（决定侧视还是俯视）
##   - ColliderSet 给碰撞（决定有没有地面）
## 所以"过渡到俯视"在这里只是数据变化，不是分支代码。

@export var base_model: MovementModel

var resolver: MovementResolver
## 由地图在切图时注入
var collider_set: ColliderSet = null
var half_extent: Vector2 = Vector2(7.0, 18.0)

var velocity: Vector2 = Vector2.ZERO
## 外部平面动力学场漂移速度（像素/秒，如第1关阻尼风、旋转切向漂移）。每帧由场景场通过 add_external_drift() 注入，积分后自动清零。
var external_drift: Vector2 = Vector2.ZERO

## 外部速度倍率。默认 1 —— 玩家由 ⟨Progress.effects.speed_multiplier()⟩ 每帧写入
## （微分碎片的限时加速 + ▽ 的贴危险加速都汇总在那里）。
var speed_scale: float = 1.0
var is_on_floor: bool = false
var on_ceiling: bool = false
var facing: int = 1
var want_jump: bool = false
const COYOTE_TIME := 0.10
const JUMP_BUFFER_TIME := 0.12
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0

func _ready() -> void:
	if resolver == null:
		resolver = MovementResolver.new(base_model if base_model != null else MovementModel.side_default())

func add_external_drift(drift: Vector2) -> void:
	external_drift += drift

func jump() -> void:
	want_jump = true
	_jump_buffer_timer = JUMP_BUFFER_TIME

## 每帧调用一次。input: x = 水平输入, y = 竖直输入，各自 -1..1。
func integrate(delta: float, input: Vector2) -> void:
	if resolver == null:
		resolver = MovementResolver.new(MovementModel.side_default())
	resolver.advance(delta)

	var s := resolver.sample(global_position)
	var model: MovementModel = s.model
	var g: Vector2 = s.gravity
	var k: Mat2 = s.drag
	var w: float = s.vertical_blend

	# 侧视看地形；俯视没有"地面"概念，一律按有支撑处理（否则停下只能靠阻力）
	var has_ground: bool = is_on_floor or w >= 1.0
	var control: float = 1.0 if has_ground else model.air_control
	if is_on_floor:
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	# 俯视模式下对角线输入归一化，避免斜走快 41%
	var eff_input := input
	if w >= 1.0 and eff_input.length() > 1.0:
		eff_input = eff_input.normalized()

	# ---- 水平轴：有输入才加速；无输入时只有落地才摩擦，空中保持惯性 ----
	if not is_zero_approx(eff_input.x):
		var target_vx := (eff_input.x if w >= 1.0 else signf(eff_input.x)) * model.max_speed * speed_scale
		velocity.x = move_toward(velocity.x, target_vx, model.accel * control * delta)
	elif has_ground:
		velocity.x = move_toward(velocity.x, 0.0, model.ground_friction * model.max_speed * delta)

	# ---- 竖直轴：w 在"重力主导"与"输入主导"之间连续插值 ----
	if w > 0.0 and not is_zero_approx(eff_input.y):
		var target_vy := (eff_input.y if w >= 1.0 else signf(eff_input.y)) * model.max_speed * speed_scale
		velocity.y = move_toward(velocity.y, target_vy, model.accel * delta * w)
	elif w >= 1.0:
		velocity.y = move_toward(velocity.y, 0.0, model.ground_friction * model.max_speed * delta)
	if w < 1.0 and (want_jump or _jump_buffer_timer > 0.0) and (is_on_floor or _coyote_timer > 0.0):
		velocity.y = -model.jump_speed * (1.0 - w)
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
	want_jump = false
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	# ---- 外力（重力按 (1-w) 衰减）+ 张量阻力，两模式共用 ----
	velocity += g * (1.0 - w) * delta
	# 只夹**下落**速度。原来是对称夹（-max_fall_speed .. +max_fall_speed），
	# 结果把起跳也夹住了 —— 名字叫 max_fall_speed 的夹子不该限制向上。
	# 症状很隐蔽：往上调 jump_speed 完全没效果，因为起跳一出手就被夹成 720。
	if w < 1.0 and velocity.y > model.max_fall_speed:
		velocity.y = model.max_fall_speed
	velocity = k.exp_decay(delta).mul(velocity)

	# ---- 位移 + 碰撞（叠加本帧外部平面场漂移后自动清零）----
	var res := move_with_collision((velocity + external_drift) * delta)
	external_drift = Vector2.ZERO
	global_position = res.position
	if bool(res.blocked_x):
		velocity.x = 0.0
	if bool(res.blocked_y):
		velocity.y = 0.0
	is_on_floor = bool(res.on_floor)
	on_ceiling = bool(res.on_ceiling)

	if not is_zero_approx(input.x):
		facing = 1 if input.x > 0.0 else -1

## 碰撞接缝：没有 collider_set 时就是"直接位移"。
func move_with_collision(desired: Vector2) -> Dictionary:
	if collider_set == null or collider_set.is_empty():
		return {
			"position": global_position + desired,
			"blocked_x": false,
			"blocked_y": false,
			"on_floor": false,
			"on_ceiling": false,
		}
	return collider_set.move_and_collide(global_position, half_extent, desired)
