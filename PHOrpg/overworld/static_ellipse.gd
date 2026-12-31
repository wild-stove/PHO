class_name StaticEllipse
extends Node2D
## 静态解析椭圆碰撞体：支持实心内障碍（hollow = false，如中央轴承井）
## 与空心外环边界（hollow = true，如圆形/椭圆大厅外墙，可通过 openings 留出引桥豁口）。
## 彻底告别粗糙的阶梯矩形拼接，玩家沿椭圆弧贴边滑行如丝般顺滑。

@export var radii: Vector2 = Vector2(256.0, 200.0)
## false = 实心（禁止进入椭圆内部）；true = 空心外边界（禁止走出椭圆外部，豁口 openings 除外）
@export var hollow: bool = false
## 仅 hollow = true 生效：世界坐标矩形列表，玩家位于任一豁口矩形内时允许穿出外环进入引桥/侧翼
@export var openings: Array[Rect2] = []
@export var enabled: bool = true

func in_opening(pt: Vector2) -> bool:
	for rv in openings:
		if (rv as Rect2).has_point(pt):
			return true
	return false
