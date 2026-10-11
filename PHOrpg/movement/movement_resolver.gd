class_name MovementResolver
extends RefCounted
## 运行时解析器：模型栈 + 过渡混合。
##
## 混合发生在**采样层**而不是玩家状态层：过渡到俯视时重力逐渐消失、竖直控制逐渐接管。
## 玩家代码只看到一个连续变化的采样结果，不需要知道"正在过渡"。

var _base_model: MovementModel
var _stack: Array = []
var _from: MovementModel = null
var _to: MovementModel = null
var _blend_elapsed: float = 0.0
var _blend_duration: float = 0.0

func _init(base_model: MovementModel = null) -> void:
	_base_model = base_model if base_model != null else MovementModel.side_default()

func set_base(model: MovementModel) -> void:
	_base_model = model

func base_model() -> MovementModel:
	return _base_model

func push(model: MovementModel) -> void:
	if model != null:
		_stack.append(model)

func pop() -> void:
	if not _stack.is_empty():
		_stack.pop_back()

func stack() -> Array:
	return _stack.duplicate()

func has_override() -> bool:
	return not _stack.is_empty()

## 当前生效的模型。过渡中返回**目标**模型：手感参数立即切换，只有重力/阻力/竖直归属连续。
func current() -> MovementModel:
	if _to != null:
		return _to
	if not _stack.is_empty():
		return _stack.back()
	return _base_model

func transition_to(model: MovementModel, duration: float) -> void:
	_from = current()
	_to = model
	_blend_duration = maxf(duration, 0.0)
	_blend_elapsed = 0.0
	if _blend_duration <= 0.0:
		_finish()

func is_transitioning() -> bool:
	return _to != null

func blend_ratio() -> float:
	if _to == null:
		return 1.0
	return clampf(_blend_elapsed / maxf(_blend_duration, 0.0001), 0.0, 1.0)

func advance(dt: float) -> void:
	if _to == null:
		return
	_blend_elapsed += dt
	if _blend_elapsed >= _blend_duration:
		_finish()

func _finish() -> void:
	if _to != null:
		if _stack.is_empty():
			_stack.append(_to)
		else:
			_stack[_stack.size() - 1] = _to
	_from = null
	_to = null
	_blend_elapsed = 0.0
	_blend_duration = 0.0

## 每帧对某个位置采样一次 -> {model, gravity, drag, vertical_blend}
func sample(pos: Vector2) -> Dictionary:
	var active := current()
	var g := active.gravity_at(pos)
	var k := active.drag_at(pos)
	var w := active.vertical_blend()
	if _from != null and _to != null:
		var t := blend_ratio()
		g = _from.gravity_at(pos).lerp(_to.gravity_at(pos), t)
		k = _from.drag_at(pos).lerp_to(_to.drag_at(pos), t)
		w = lerpf(_from.vertical_blend(), _to.vertical_blend(), t)
	return {"model": active, "gravity": g, "drag": k, "vertical_blend": w}