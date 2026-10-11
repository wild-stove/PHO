class_name BattleAvatar
extends AgentBody
## 战斗里的玩家化身：**同一个 AgentBody**，只是换成俯视移动模型 + 竞技场四壁。
##
## 复用是有意的 —— 进出战斗的移动是同一套积分器，不是两份代码。

const GLYPH := "@"

func _ready() -> void:
	if resolver == null:
		resolver = MovementResolver.new(MovementModel.topdown_default())
	half_extent = Vector2(8.0, 8.0)
	add_to_group("battle_avatar")

func _process(delta: float) -> void:
	# 轮询 + 手动边沿：注入输入不派发事件（计划坑 24）
	var input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
	integrate(delta, input)

func _draw() -> void:
	draw_rect(Rect2(-half_extent, half_extent * 2.0), Color(0.85, 0.9, 1.0, 0.55), false, 1.0)
	draw_char(ThemeDB.fallback_font, Vector2(-6.0, 6.0), GLYPH, 16, Color(0.97, 0.97, 1.0))
