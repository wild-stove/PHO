class_name TriggerShapes
extends RefCounted
## 内置触发形状。

## 矩形（暂定默认）。
class RectShape extends TriggerShape:
	func test(local: Vector2, size: Vector2) -> bool:
		return absf(local.x) <= size.x * 0.5 and absf(local.y) <= size.y * 0.5

## 圆。size 取较短边作为直径，方便和矩形共用同一个尺寸字段。
class CircleShape extends TriggerShape:
	func test(local: Vector2, size: Vector2) -> bool:
		var r := minf(size.x, size.y) * 0.5
		return local.length_squared() <= r * r

	func outline(size: Vector2) -> PackedVector2Array:
		var r := minf(size.x, size.y) * 0.5
		var pts := PackedVector2Array()
		var steps := 24
		for i in range(steps):
			var a := TAU * float(i) / float(steps)
			pts.append(Vector2(cos(a), sin(a)) * r)
		return pts
