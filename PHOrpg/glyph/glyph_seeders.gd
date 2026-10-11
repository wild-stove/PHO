class_name GlyphSeeders
extends RefCounted
## 内置初态块。wave_speed > 0 时会产生"波前"式逐字延迟 —— 碎裂按距离错开，
## 而不是整体炸开（Lv3-0 反馈原则要求的效果）。

## 放射：从 origin（默认粒子出生点）向外飞。
class Radial extends GlyphSeeder:
	var power: float
	var jitter: float
	var wave_speed: float
	func _init(p: float = 140.0, j: float = 0.6, w: float = 0.0) -> void:
		power = p
		jitter = j
		wave_speed = w
	func seed(p: GlyphParticle, index: int, total: int, ctx: Dictionary) -> void:
		var o: Vector2 = ctx.get("origin", p.home)
		var dir := p.pos - o
		if dir.length_squared() < 0.0001:
			dir = Vector2.RIGHT.rotated(TAU * float(index) / maxf(float(total), 1.0))
		var speed := power * (1.0 + GlyphSeeder.rand11(p.seed_value, 1) * jitter)
		p.vel = dir.normalized() * speed
		if wave_speed > 0.0:
			p.delay += (p.pos - o).length() / wave_speed

## 随机散落：方向完全随机（Σ 消散成碎片散落各处）。
class Scatter extends GlyphSeeder:
	var power: float
	var jitter: float
	var wave_speed: float
	func _init(p: float = 140.0, j: float = 0.8, w: float = 0.0) -> void:
		power = p
		jitter = j
		wave_speed = w
	func seed(p: GlyphParticle, _index: int, _total: int, ctx: Dictionary) -> void:
		var a := GlyphSeeder.rand01(p.seed_value, 2) * TAU
		var speed := power * (1.0 + GlyphSeeder.rand11(p.seed_value, 3) * jitter)
		p.vel = Vector2(cos(a), sin(a)) * speed
		if wave_speed > 0.0:
			var o: Vector2 = ctx.get("origin", p.home)
			p.delay += (p.pos - o).length() / wave_speed

## 成列推进：沿固定方向、按序号错开（公式字符成行推进）。
class Line extends GlyphSeeder:
	var dir: Vector2
	var power: float
	var delay_per_index: float
	func _init(d: Vector2 = Vector2.UP, p: float = 120.0, delay_index: float = 0.02) -> void:
		dir = d
		power = p
		delay_per_index = delay_index
	func seed(p: GlyphParticle, index: int, _total: int, ctx: Dictionary) -> void:
		var d: Vector2 = ctx.get("dir", dir)
		p.vel = d.normalized() * power
		p.delay += float(index) * delay_per_index

## 原地震动后消散：不动，只吃延迟抖动（UI 元素碎裂前的征兆）。
class Still extends GlyphSeeder:
	var delay_jitter: float
	func _init(j: float = 0.15) -> void:
		delay_jitter = j
	func seed(p: GlyphParticle, _index: int, _total: int, _ctx: Dictionary) -> void:
		p.vel = Vector2.ZERO
		p.delay += GlyphSeeder.rand01(p.seed_value, 7) * delay_jitter