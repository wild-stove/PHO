class_name GlyphMotions
extends RefCounted
## 内置运动块。第0关的六种飞离效果全部由这些块拼出来，不需要新写运动。
## 需要新轨迹时优先"叠块"，实在不行才继承 GlyphMotion。

## 匀速直线：把 seeder 给的初速度兑现成位移。
class Linear extends GlyphMotion:
	func apply(p: GlyphParticle, dt: float, _ctx: Dictionary) -> void:
		p.pos += p.vel * dt

## 重力（默认向下）。
class Gravity extends GlyphMotion:
	var accel: Vector2
	func _init(a: Vector2 = Vector2(0.0, 420.0)) -> void:
		accel = a
	func apply(p: GlyphParticle, dt: float, _ctx: Dictionary) -> void:
		p.vel += accel * dt

## 空气阻力：速度按指数衰减。和 Linear 叠加就是"飞出去然后慢下来"。
class Drag extends GlyphMotion:
	var k: float
	func _init(damping: float = 1.6) -> void:
		k = maxf(damping, 0.0)
	func apply(p: GlyphParticle, dt: float, _ctx: Dictionary) -> void:
		p.vel *= exp(-k * dt)

## 螺旋外飞：绕中心转，同时向外扩张。
class Spiral extends GlyphMotion:
	var omega: float
	var outward: float
	func _init(angular_speed: float = 3.0, out_speed: float = 60.0) -> void:
		omega = angular_speed
		outward = out_speed
	func apply(p: GlyphParticle, dt: float, ctx: Dictionary) -> void:
		var c := GlyphMotion.ctx_vec(ctx, "center", p.home)
		var d := p.pos - c
		var r := d.length()
		var a := d.angle() + omega * dt
		p.pos = c + Vector2(cos(a), sin(a)) * (r + outward * dt)
		p.rot += omega * dt

## 涡旋：加切向加速度，绕中心打转（不带方向偏好）。
class Vortex extends GlyphMotion:
	var strength: float
	func _init(s: float = 240.0) -> void:
		strength = s
	func apply(p: GlyphParticle, dt: float, ctx: Dictionary) -> void:
		var c := GlyphMotion.ctx_vec(ctx, "center", p.home)
		var d := p.pos - c
		if d.length_squared() < 1.0:
			return
		p.vel += Vector2(-d.y, d.x).normalized() * strength * dt

## 追踪：把粒子/碎片吸向 target（没有 target 就回到出生点）。
class Seek extends GlyphMotion:
	var strength: float
	func _init(pull: float = 8.0) -> void:
		strength = pull
	func apply(p: GlyphParticle, dt: float, ctx: Dictionary) -> void:
		var t := GlyphMotion.ctx_vec(ctx, "target", p.home)
		p.vel += (t - p.pos) * strength * dt