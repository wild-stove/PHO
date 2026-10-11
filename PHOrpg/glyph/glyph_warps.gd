class_name GlyphWarps
extends RefCounted
## 内置非线性形变。

## 波浪：横向按正弦上下起伏，并随时间流动。
class Wave extends GlyphWarp:
	var amplitude: float
	var wavelength: float
	var speed: float
	func _init(amp: float = 6.0, wl: float = 48.0, spd: float = 2.0) -> void:
		amplitude = amp
		wavelength = maxf(wl, 0.001)
		speed = spd
	func warp(local: Vector2, ctx: Dictionary) -> Array:
		var t: float = ctx.get("time", 0.0)
		var y := local.y + sin(local.x / wavelength + t * speed) * amplitude
		return [Vector2(local.x, y), 0.0, 1.0]

## 弯曲：像树干一样绕着圆心弯，同时也给出该处的朝向。
class Bend extends GlyphWarp:
	var curvature: float
	func _init(c: float = 0.004) -> void:
		curvature = c
	func warp(local: Vector2, ctx: Dictionary) -> Array:
		var a := local.x * curvature
		var r := 1.0 / maxf(absf(curvature), 0.0001)
		var c: Vector2 = ctx.get("center", Vector2.ZERO)
		var pos := c + Vector2(sin(a), 1.0 - cos(a)) * r
		pos.y += local.y
		return [pos, a, 1.0]