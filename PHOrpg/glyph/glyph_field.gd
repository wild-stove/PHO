class_name GlyphField
extends Node2D
## 字符粒子的世界：持有粒子、每帧推进、批量绘制。
##
## 性能红线：**绝不允许「一个字符一个 Node」**。粒子都是纯数据对象，绘制在单次
## _draw() 里批量发出，粒子对象走池子复用。
##
## 为什么内部容器用无类型 Array 而不是 Array[GlyphParticle]：
##   1. 类型化数组对元素做逐次脚本类型校验，大量粒子的赋值会明显变慢；
##   2. 脚本热重载后，旧实例会被类型化数组判为「类型不符」而抛运行时错误。
##
## 注意：本节点必须处于单位变换 —— 粒子坐标就是世界坐标。

@export var font: Font
@export var default_font_size: int = 16
@export var default_lifetime: float = 1.2
@export var pool_limit: int = 8192

var motions: Array = []
var appearances: Array = []
var ctx: Dictionary = {}

## 上一次 step() 的 CPU 耗时（微秒）。性能验收用，不参与逻辑。
var last_step_usec: int = 0

var _particles: Array = []
var _pool: Array = []

func particle_count() -> int:
	return _particles.size()

func pooled_count() -> int:
	return _pool.size()

func particles() -> Array:
	return _particles

func bullet_count() -> int:
	var n := 0
	for p in _particles:
		if p.is_bullet:
			n += 1
	return n

func reset() -> void:
	for p in _particles:
		_recycle(p)
	_particles.clear()

# ---------------------------------------------------------------- 池

func acquire():
	var p
	if _pool.is_empty():
		p = GlyphParticle.new()
	else:
		p = _pool.pop_back()
	p.reset()
	p.alive = true
	p.lifetime = default_lifetime
	p.font_size = default_font_size
	_particles.append(p)
	return p

func _recycle(p) -> void:
	if _pool.size() < pool_limit:
		_pool.append(p)

# ---------------------------------------------------------------- 推进

func _process(delta: float) -> void:
	ctx["time"] = float(ctx.get("time", 0.0)) + delta
	step(delta)
	queue_redraw()

func step(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var write := 0
	for read in range(_particles.size()):
		var p = _particles[read]
		# 外部把它标成不活了（例如弹幕被打中消耗掉）也要立刻退场
		if not p.alive:
			_recycle(p)
			continue
		p.age += delta
		if p.age >= p.lifetime:
			p.alive = false
			_recycle(p)
			continue
		if p.is_born():
			for m in motions:
				m.apply(p, delta, ctx)
			for a in appearances:
				a.apply(p, delta, ctx)
		_particles[write] = p
		write += 1
	_particles.resize(write)
	last_step_usec = Time.get_ticks_usec() - t0

# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	if font == null:
		return
	for p in _particles:
		if not p.alive or not p.is_born() or p.color.a <= 0.001:
			continue
		draw_set_transform_matrix(matrix_for(p))
		if p.is_bullet:
			_draw_bullet(p)
		else:
			var cw0: float = font.get_string_size(p.ch, HORIZONTAL_ALIGNMENT_LEFT, -1, p.font_size).x
			draw_char(font, Vector2(-cw0 * 0.5, float(p.font_size) * 0.34), p.ch, p.font_size, p.color)
	draw_set_transform_matrix(Transform2D.IDENTITY)

## 弹幕极简高对比绘制（对标 Undertale 清爽度）：
##   去掉每个点外围显碎显乱的独立圆框，靠粗描边 + 纯白高对比字芯让紧排字符自然融合成整条「墙 / 线 / 环」。
func _draw_bullet(p) -> void:
	var a: float = p.color.a
	var c: Color = p.color
	var hr: float = maxf(p.hit_radius, 7.5)
	var bsize: int = maxi(p.font_size + 2, 21)
	var cw: float = font.get_string_size(p.ch, HORIZONTAL_ALIGNMENT_LEFT, -1, bsize).x
	var off := Vector2(-cw * 0.5, float(bsize) * 0.34)
	# 1) 极柔和背景辉光（紧排时自然连成光带，不割裂成泡状散点）
	draw_circle(Vector2.ZERO, hr * 1.1, Color(c.r, c.g, c.b, 0.14 * a))
	# 2) 利落外描边
	draw_char_outline(font, off, p.ch, bsize, 3, Color(c.r, c.g, c.b, 0.85 * a))
	# 3) 纯白高亮字芯
	draw_char(font, off, p.ch, bsize, Color(1.0, 1.0, 1.0, a))

## 逐字仿射矩阵：旋转 + 缩放 + 斜切，全部塞进 2x3 矩阵。
func matrix_for(p) -> Transform2D:
	var m := Transform2D(p.rot, Vector2(p.scale, p.scale))
	if not is_zero_approx(p.skew):
		m = m * Transform2D(Vector2(1.0, 0.0), Vector2(tan(p.skew), 1.0), Vector2.ZERO)
	m.origin = p.pos
	return m
