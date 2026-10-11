class_name GlyphAppearances
extends RefCounted
## 内置外观块。换字动画（Scramble）是"符号变成乱码再散掉"的实现。
## 拖尾（Trail）不在这里 —— 它需要历史位置，属于渲染器能力。

## 淡出。curve 为空则线性；给了 Curve 就能做"先亮后暗"之类的时间曲线。
class Fade extends GlyphAppearance:
	var curve: Curve
	func _init(c: Curve = null) -> void:
		curve = c
	func apply(p: GlyphParticle, _dt: float, _ctx: Dictionary) -> void:
		var t := p.progress()
		var k := curve.sample(t) if curve != null else t
		p.color.a = clampf(1.0 - k, 0.0, 1.0)

## 缩放：from -> to，按生命进度插值。
class Shrink extends GlyphAppearance:
	var from_scale: float
	var to_scale: float
	func _init(f: float = 1.0, t: float = 0.2) -> void:
		from_scale = f
		to_scale = t
	func apply(p: GlyphParticle, _dt: float, _ctx: Dictionary) -> void:
		p.scale = lerpf(from_scale, to_scale, p.progress())

## 自转。
class Spin extends GlyphAppearance:
	var speed: float
	func _init(s: float = 4.0) -> void:
		speed = s
	func apply(p: GlyphParticle, dt: float, _ctx: Dictionary) -> void:
		p.rot += speed * dt

## 脉动：绝对缩放（不叠乘，避免逐帧累积漂移）。Σ 的边缘脉动用这个。
class Pulse extends GlyphAppearance:
	var amount: float
	var freq: float
	func _init(a: float = 0.08, f: float = 3.0) -> void:
		amount = a
		freq = f
	func apply(p: GlyphParticle, _dt: float, _ctx: Dictionary) -> void:
		var t: float = _ctx.get("time", 0.0)
		var phase := GlyphSeeder.rand01(p.seed_value, 5) * TAU
		p.scale = 1.0 + sin(t * TAU * freq + phase) * amount

## 换字乱码：生命进度超过 start_at 后，字符按 rate 次/秒变成池子里的随机字符。
class Scramble extends GlyphAppearance:
	var pool: String
	var start_at: float
	var rate: float
	func _init(p: String = "!@#$%^&*()_+-=[]{};:,.<>?~", start: float = 0.35, r: float = 14.0) -> void:
		pool = p
		start_at = start
		rate = r
	func apply(p: GlyphParticle, dt: float, _ctx: Dictionary) -> void:
		if p.progress() < start_at or pool.is_empty():
			return
		p.phase += dt * rate
		if p.phase >= 1.0:
			p.phase -= floor(p.phase)
			var salt := int(p.age * 977.0)
			var i := int(GlyphSeeder.rand01(p.seed_value, salt) * float(pool.length()))
			p.ch = pool.substr(clampi(i, 0, pool.length() - 1), 1)