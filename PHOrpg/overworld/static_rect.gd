class_name StaticRect
extends Node2D
## 静态矩形碰撞体（占位树干、地面、平台）。
##
## 节点位置 = 矩形中心；size 运行时可改。判定在**世界坐标**里做，
## 和 AgentBody 的世界坐标积分一致。

@export var size: Vector2 = Vector2(64.0, 32.0)
@export var enabled: bool = true

func world_rect() -> Rect2:
	return Rect2(global_position - size * 0.5, size)
