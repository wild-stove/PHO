class_name Player
extends AgentBody
## 玩家：把输入映射接到 AgentBody.integrate()。
## 只做"读输入"这一件事 —— 侧视还是俯视由 resolver 里的移动模型决定。

## 上升沿自己算，不用 Input.is_action_just_pressed：
## 程序化注入的输入（自动测试、回放）只设置 pressed，不会设置 just_pressed 标志。
var _up_held: bool = false

func _ready() -> void:
	super()
	add_to_group("trigger_agent")
	add_to_group("player")

func _process(delta: float) -> void:
	var input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))

	var up := Input.is_action_pressed("move_up")
	if up and not _up_held:
		jump()
	_up_held = up

	integrate(delta, input)
