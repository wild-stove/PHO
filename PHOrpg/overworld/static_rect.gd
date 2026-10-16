class_name StaticRect
extends GlyphGrid
## 静态矩形碰撞体 —— **不可见**。
##
## 口径（用户定稿）：**前景层负责告诉玩家哪里可以站，碰撞箱独立存在**。
## 所以这里只有判定，没有外观：
##   * 判定 = world_rect()（世界坐标，和 AgentBody 的积分一致）
##   * 要看它在哪，用 ⟨overworld/debug_overlay.gd⟩ 的调试边框（可调粗细），
##     不要在这个节点上填字符 —— 那是"依据判定框填贴图"，已经明确否掉了。
##
## 节点位置 = 矩形中心；size 运行时可改。
@export var size: Vector2 = Vector2(64.0, 32.0):
	set(v):
		size = v

@export var enabled: bool = true

func _ready() -> void:
	# 只是为了让父类 GlyphGrid 的初始化不报错；本节点不画任何东西。
	if font == null:
		font = ThemeDB.fallback_font
	set_text([])
	visible = false

func world_rect() -> Rect2:
	return Rect2(global_position - size * 0.5, size)
