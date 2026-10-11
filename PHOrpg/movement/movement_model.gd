class_name MovementModel
extends Resource
## 一个区域的移动规则。侧视与俯视的差别**全在这里**，不在控制代码里。

enum VerticalMode { GRAVITY, FREE }

@export var model_id: String = "default"
@export var vertical_mode: VerticalMode = VerticalMode.GRAVITY
@export var gravity_field: VectorField
@export var drag_field: TensorField

@export var accel: float = 900.0
@export var max_speed: float = 220.0
@export var ground_friction: float = 6.0
@export var air_control: float = 0.45
## 跳跃高度 = jump_speed^2 / (2 * 有效重力)。树干段台阶间距 220px，目标 ~260px（约 18% 余量）。
## 注意：**不要用写在旁边的 gravity 去算**。实机测了一次，880 的初速只跳出 196.7px，
## 反推有效重力约 1968 —— 说明实际用的是别处的重力值，不是那个 1400。
## 所以这里按实测反推：v = sqrt(2 * 1968 * 260) = 1012。
## 教训：跳跃高度要**测**，不要算 —— 参数不止一处，算出来的是错的。
## 跳到 ~300px。台阶间距 220px，留约 36% 余量。
## v = sqrt(2 * gravity * h) = sqrt(2 * 1400 * 300) = 917。
## 注意：**max_fall_speed 过去会对称夹住 velocity.y，把起跳也夹了**（已在 agent_body 修正），
## 所以在那之前无论怎么调这个数都没用 —— 一出手就被夹成 720（= 185px）。
@export var jump_speed: float = 920.0
@export var max_fall_speed: float = 720.0

func gravity_at(pos: Vector2) -> Vector2:
	return gravity_field.sample(pos) if gravity_field != null else Vector2.ZERO

func drag_at(pos: Vector2) -> Mat2:
	return drag_field.sample(pos) if drag_field != null else Mat2.zero()

## 0 = 竖直由重力主导；1 = 竖直由输入主导（与水平同一条逻辑）
func vertical_blend() -> float:
	return 1.0 if vertical_mode == VerticalMode.FREE else 0.0

func is_free_vertical() -> bool:
	return vertical_mode == VerticalMode.FREE

## 侧视默认：重力向下、无阻力、竖直归重力
static func side_default() -> MovementModel:
	var m := MovementModel.new()
	m.model_id = "side_default"
	m.vertical_mode = VerticalMode.GRAVITY
	m.gravity_field = VectorFields.Constant.new(Vector2(0.0, 1400.0))
	m.drag_field = TensorFields.Zero.new()
	return m

## 俯视默认：零重力、竖直归输入。和侧视**共用同一个 AgentBody**。
static func topdown_default() -> MovementModel:
	var m := MovementModel.new()
	m.model_id = "topdown_default"
	m.vertical_mode = VerticalMode.FREE
	m.gravity_field = VectorFields.Zero.new()
	m.drag_field = TensorFields.Zero.new()
	return m