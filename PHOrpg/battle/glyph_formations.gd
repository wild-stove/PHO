class_name GlyphFormations
extends RefCounted
## 纯字符宏观弹幕编队器（全 8 章通用）：
##   只生成标准 GlyphParticle，不引入任何额外节点/图形对象，却能靠紧密编队与预警延迟
##   在视觉与判定上形成真正的「墙 (WALL) / 切片射线 (BEAM) / 缺口环 (RING) / 连续波带 (WAVE)」。
##
## 设计原则（对标 Undertale 纯黑白也能极度清爽且高压）：
##   - 一次只出 1~2 个宏观整体对象，大脑按格式塔分组瞬间读懂，彻底告别“满屏碎点”
##   - 配色克制为高对比纯白 + 极轻主题描边，靠形态而非彩虹分色区分威胁
##   - 所有粒子均为标准 GlyphParticle，天然兼容暂停定格、lim 减速、i 残影吸收、∮ 清弹

const COL_WHITE := Color(0.95, 0.97, 1.0, 1.0)
const COL_TELEGRAPH := Color(0.72, 0.84, 1.0, 0.42)

## 1) 整排带缺口的移动字符墙（axis: "v"=竖墙横推, "h"=横墙纵推；dir_sign: -1 左/上, +1 右/下）
static func spawn_wall(
	field: GlyphField,
	arena: Rect2,
	axis: String,
	dir_sign: float,
	gap_center: float,
	gap_size: float,
	speed: float,
	glyphs: String,
	color: Color,
	damage: float,
	spacing: float = 22.0,
	hit_radius: float = 8.5,
	font_size: int = 20
) -> int:
	if field == null or glyphs.is_empty():
		return 0
	var made := 0
	var half_gap := gap_size * 0.5
	if axis == "v":
		var x := arena.end.x - 8.0 if dir_sign < 0.0 else arena.position.x + 8.0
		var travel := arena.size.x + 36.0
		var life := travel / maxf(speed, 20.0)
		var y := arena.position.y + 14.0
		var idx := 0
		while y <= arena.end.y - 14.0:
			if absf(y - gap_center) >= half_gap:
				var p = field.acquire()
				p.ch = glyphs.substr(idx % glyphs.length(), 1)
				p.pos = Vector2(x, y)
				p.home = p.pos
				p.vel = Vector2(dir_sign * speed, 0.0)
				p.font_size = font_size
				p.color = color
				p.lifetime = life
				p.is_bullet = true
				p.damage = damage
				p.hit_radius = hit_radius
				made += 1
				idx += 1
			y += spacing
	else:
		var y := arena.end.y - 8.0 if dir_sign < 0.0 else arena.position.y + 8.0
		var travel := arena.size.y + 36.0
		var life := travel / maxf(speed, 20.0)
		var x := arena.position.x + 14.0
		var idx := 0
		while x <= arena.end.x - 14.0:
			if absf(x - gap_center) >= half_gap:
				var p = field.acquire()
				p.ch = glyphs.substr(idx % glyphs.length(), 1)
				p.pos = Vector2(x, y)
				p.home = p.pos
				p.vel = Vector2(0.0, dir_sign * speed)
				p.font_size = font_size
				p.color = color
				p.lifetime = life
				p.is_bullet = true
				p.damage = damage
				p.hit_radius = hit_radius
				made += 1
				idx += 1
			x += spacing
	return made

## 2) 预警 -> 实体切片字符射线（利用 GlyphParticle.delay 零额外计时器实现）
static func spawn_beam(
	field: GlyphField,
	p0: Vector2,
	p1: Vector2,
	telegraph_time: float,
	active_time: float,
	glyphs: String,
	color: Color,
	damage: float,
	spacing: float = 22.0,
	hit_radius: float = 9.0,
	font_size: int = 21
) -> int:
	if field == null or glyphs.is_empty():
		return 0
	var seg := p1 - p0
	var dist := seg.length()
	if dist < 8.0:
		return 0
	var count := maxi(int(floor(dist / spacing)), 2)
	var made := 0
	for i in range(count + 1):
		var t := float(i) / float(count)
		var pos := p0.lerp(p1, t)
		var ch := glyphs.substr(i % glyphs.length(), 1)
		# 预警字符（无伤、淡色、在 telegraph_time 内提前标出整条切线）
		var pre = field.acquire()
		pre.ch = "·" if (i % 2 == 1) else ch
		pre.pos = pos
		pre.home = pos
		pre.vel = Vector2.ZERO
		pre.font_size = font_size - 4
		pre.color = Color(color.r, color.g, color.b, 0.36)
		pre.lifetime = telegraph_time
		pre.delay = 0.0
		pre.is_bullet = false
		# 实体激活字符（telegraph_time 结束后瞬间整条亮起并带伤害）
		var act = field.acquire()
		act.ch = ch
		act.pos = pos
		act.home = pos
		act.vel = Vector2.ZERO
		act.font_size = font_size
		act.color = color
		act.delay = telegraph_time
		act.lifetime = telegraph_time + active_time
		act.is_bullet = true
		act.damage = damage
		act.hit_radius = hit_radius
		made += 1
	return made

## 3) 带清晰逃生缺口的扩张/收缩字符圆环（speed > 0 扩张，< 0 收缩）
static func spawn_ring(
	field: GlyphField,
	center: Vector2,
	start_r: float,
	speed: float,
	gap_angle: float,
	gap_arc: float,
	glyphs: String,
	color: Color,
	damage: float,
	segments: int = 28,
	lifetime: float = 3.8,
	hit_radius: float = 8.0,
	font_size: int = 19
) -> int:
	if field == null or glyphs.is_empty() or segments < 6:
		return 0
	var made := 0
	var half_gap := gap_arc * 0.5
	for i in range(segments):
		var ang := float(i) * TAU / float(segments)
		var diff := absf(wrapf(ang - gap_angle, -PI, PI))
		if diff < half_gap:
			continue
		var dir := Vector2(cos(ang), sin(ang))
		var p = field.acquire()
		p.ch = glyphs.substr(i % glyphs.length(), 1)
		p.pos = center + dir * start_r
		p.home = p.pos
		p.vel = dir * speed
		p.font_size = font_size
		p.color = color
		p.lifetime = lifetime
		p.is_bullet = true
		p.damage = damage
		p.hit_radius = hit_radius
		made += 1
	return made

## 4) 连续正弦波带（整条连贯字符波，供 fusion P3 等高阶演出）
static func spawn_wave_band(
	field: GlyphField,
	arena: Rect2,
	dir_sign: float,
	y_center: float,
	amp: float,
	cycles: float,
	phase: float,
	speed: float,
	glyphs: String,
	color: Color,
	damage: float,
	count: int = 16,
	hit_radius: float = 8.0,
	font_size: int = 19
) -> int:
	if field == null or glyphs.is_empty():
		return 0
	var start_x := arena.end.x - 10.0 if dir_sign < 0.0 else arena.position.x + 10.0
	var life := (arena.size.x + 180.0) / maxf(speed, 20.0)
	var made := 0
	for i in range(count):
		var frac := float(i) / float(maxi(count - 1, 1))
		var delay := frac * 0.65
		var y := clampf(y_center + sin(frac * TAU * cycles + phase) * amp, arena.position.y + 20.0, arena.end.y - 20.0)
		var p = field.acquire()
		p.ch = glyphs.substr(i % glyphs.length(), 1)
		p.pos = Vector2(start_x, y)
		p.home = p.pos
		p.vel = Vector2(dir_sign * speed, 0.0)
		p.font_size = font_size
		p.color = color
		p.delay = delay
		p.lifetime = delay + life
		p.is_bullet = true
		p.damage = damage
		p.hit_radius = hit_radius
		made += 1
	return made

## 5) 级数递进长矛（Series Lance）：沿锁定方向发出一列前紧后疏的连贯字符序列（模拟收敛级数尾巴）
static func spawn_series_lance(
	field: GlyphField,
	origin: Vector2,
	dir: Vector2,
	count: int,
	base_speed: float,
	glyphs: String,
	color: Color,
	damage: float,
	lifetime: float = 4.2,
	hit_radius: float = 7.5,
	font_size: int = 19
) -> int:
	if field == null or glyphs.is_empty():
		return 0
	var d := dir.normalized() if dir.length_squared() > 0.001 else Vector2.DOWN
	var made := 0
	var acc_delay := 0.0
	for i in range(count):
		# 项间距按调和/几何规律微增：前密后疏，视觉像一根有节奏尾巴的级数长矛
		var p = field.acquire()
		p.ch = glyphs.substr(i % glyphs.length(), 1)
		p.pos = origin + d * 18.0
		p.home = p.pos
		p.vel = d * (base_speed * (1.0 - float(i) * 0.04))
		p.font_size = font_size
		p.color = color
		p.delay = acc_delay
		p.lifetime = acc_delay + lifetime
		p.is_bullet = true
		p.damage = damage
		p.hit_radius = hit_radius
		acc_delay += 0.085 + float(i) * 0.018
		made += 1
	return made

## 6) 连乘正交短棍阵（Product Cross-Bars）：向 4 个正交方向各推出一根 3 字符短棍，按角度交替成 + 与 ×
static func spawn_cross_bars(
	field: GlyphField,
	origin: Vector2,
	angle_offset: float,
	speed: float,
	glyphs: String,
	color: Color,
	damage: float,
	bar_len: int = 3,
	spacing: float = 18.0,
	lifetime: float = 4.2,
	hit_radius: float = 7.5,
	font_size: int = 18
) -> int:
	if field == null or glyphs.is_empty():
		return 0
	var made := 0
	for arm in range(4):
		var ang := angle_offset + float(arm) * (PI * 0.5)
		var dir := Vector2(cos(ang), sin(ang))
		var perp := dir.orthogonal()
		for k in range(bar_len):
			var lateral := (float(k) - float(bar_len - 1) * 0.5) * spacing
			var p = field.acquire()
			p.ch = glyphs.substr((arm + k) % glyphs.length(), 1)
			p.pos = origin + dir * 24.0 + perp * lateral
			p.home = p.pos
			p.vel = dir * speed
			p.font_size = font_size
			p.color = color
			p.lifetime = lifetime
			p.is_bullet = true
			p.damage = damage
			p.hit_radius = hit_radius
			made += 1
	return made
