class_name TriggerShape
extends Resource
## 触发区形状。**暂定矩形，但矩形只是默认实现** —— 加形状只需加一个子类，
## TriggerArea 和所有调用方都不用改。
##
## 判定在**局部坐标**里做，所以区域移动/缩放/改大小都不需要动判定代码。

## local 是相对区域原点的坐标；size 是 TriggerArea 的尺寸（可运行时改）。
func test(_local: Vector2, _size: Vector2) -> bool:
	return false

func bounds(size: Vector2) -> Rect2:
	return Rect2(-size * 0.5, size)

## 调试用轮廓：局部坐标下的闭合折线（不重复首尾点）。
## 默认给包围矩形 —— 形状子类可覆写画出更精确的轮廓。
func outline(size: Vector2) -> PackedVector2Array:
	var h := size * 0.5
	return PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
