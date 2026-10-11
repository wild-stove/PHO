class_name TriggerArea
extends Node2D
## 事件触发区域。
##
## **只报告"谁进来了"，不知道事件是什么。** 接什么事件由地图/关卡脚本连信号决定：
## 切图、进战斗、播对话、刷敌人、改移动模型、触发剧情…… 全部接得上。
##
## size 与 position 都是运行时可改的：下一帧自然生效，不需要额外通知。

signal triggered(agent: Node)
signal exited(agent: Node)

enum TriggerMode {
	EDGE,   ## 进入时触发一次（默认）。不是防抖：无冷却、无计时器、出去再进来立刻再触发
	LEVEL,  ## 在区域内每帧都报
}

@export var size: Vector2 = Vector2(32.0, 32.0)
@export var enabled: bool = true
@export var shape: TriggerShape
@export var mode: TriggerMode = TriggerMode.EDGE
@export var candidates_group: String = "trigger_agent"

## 条件门。默认通过；关卡脚本可以赋值一个 Callable 或覆写 requirements_met()。
## 刻意不直接读全局进度，好让触发区域本身不依赖 autoload。
var require_callable: Callable = Callable()

var _inside: Array = []

func _ready() -> void:
	if shape == null:
		shape = TriggerShapes.RectShape.new()

func _process(_delta: float) -> void:
	if not is_inside_tree():
		return
	poll(get_tree().get_nodes_in_group(candidates_group))

## 条件不满足 = 完全不响应、无提示。
func requirements_met() -> bool:
	if require_callable.is_valid():
		return bool(require_callable.call(self))
	return true

## 局部坐标判定。
func test(agent: Node) -> bool:
	if shape == null:
		return false
	return shape.test(to_local(agent_position(agent)), size)

func agent_position(agent: Node) -> Vector2:
	if agent is Node2D:
		return (agent as Node2D).global_position
	return global_position

func is_inside(agent: Node) -> bool:
	return _inside.has(agent)

func inside_count() -> int:
	return _inside.size()

## 跑一次边沿判定。_process 用它自动驱动；测试/脚本也可以拿候选列表手动驱动。
func poll(candidates: Array) -> void:
	if not enabled or not requirements_met():
		_inside.clear()
		return
	var now: Array = []
	for a in candidates:
		if not test(a):
			continue
		var was_inside := _inside.has(a)
		now.append(a)
		if not was_inside or mode == TriggerMode.LEVEL:
			triggered.emit(a)
	for a in _inside:
		if not now.has(a):
			exited.emit(a)
	_inside = now
