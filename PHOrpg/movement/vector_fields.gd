class_name VectorFields
extends RefCounted
## 内置矢量场（重力场）。第1关「惯性牢笼」可以让重力转向，就是换这里的场。

## 零场：俯视模式的默认值。
class Zero extends VectorField:
	func sample(_pos: Vector2) -> Vector2:
		return Vector2.ZERO

## 常量场：侧视模式的默认值（例如 (0, 900) 向下）。
class Constant extends VectorField:
	var accel: Vector2
	func _init(a: Vector2 = Vector2(0.0, 900.0)) -> void:
		accel = a
	func sample(_pos: Vector2) -> Vector2:
		return accel

## 点吸引：所有点被吸向 center。mag = strength * dist^(-falloff)
## falloff = 0 常量强度；1 反比；2 平方反比。
class PointSource extends VectorField:
	var center: Vector2
	var strength: float
	var falloff: float
	var min_dist: float
	func _init(c: Vector2 = Vector2.ZERO, s: float = 900.0, f: float = 0.0, md: float = 16.0) -> void:
		center = c
		strength = s
		falloff = f
		min_dist = maxf(md, 0.001)
	func sample(pos: Vector2) -> Vector2:
		var d := center - pos
		var dist := maxf(d.length(), min_dist)
		var mag := strength * pow(dist, -falloff)
		return d.normalized() * mag if d.length_squared() > 0.0 else Vector2.ZERO

## 点排斥：向外推。
class RadialOut extends VectorField:
	var center: Vector2
	var strength: float
	var falloff: float
	var min_dist: float
	func _init(c: Vector2 = Vector2.ZERO, s: float = 900.0, f: float = 0.0, md: float = 16.0) -> void:
		center = c
		strength = s
		falloff = f
		min_dist = maxf(md, 0.001)
	func sample(pos: Vector2) -> Vector2:
		var d := pos - center
		var dist := maxf(d.length(), min_dist)
		var mag := strength * pow(dist, -falloff)
		return d.normalized() * mag if d.length_squared() > 0.0 else Vector2.ZERO

## 线性梯度：a = base + (slope.x * pos.x, slope.y * pos.y)，逐分量线性。
class LinearGradient extends VectorField:
	var base: Vector2
	var slope: Vector2
	func _init(b: Vector2 = Vector2.ZERO, s: Vector2 = Vector2.ZERO) -> void:
		base = b
		slope = s
	func sample(pos: Vector2) -> Vector2:
		return base + Vector2(slope.x * pos.x, slope.y * pos.y)