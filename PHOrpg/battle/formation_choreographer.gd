class_name FormationChoreographer
extends RefCounted
## Lv0 各战斗单位的「纯字符面/线/墙」宏观编舞器：
##   将每个 Boss 的数学内核翻译成干净利落、一眼可读的字符墙/切片/缺口环，
##   主色克制为高对比纯白 + 轻主题描边（参考 Undertale 的极简高辨识度）。

var _timer: float = 0.0
var _step: int = 0
var _npc_id: String = ""

## 这些单位已升级为宏观字符面/墙主导（抑制旧的零散散点发射器，保持画面极度清爽）
static func owns_primary_bullets(npc_id: String) -> bool:
	return npc_id in [
		"int_face", "partial", "teach_int_delta",
		"lim", "matrix", "grad", "epsdelta", "i", "contour", "fusion",
	]

## 4 种随机小怪的专属特色纯字符编舞（组合同场时各司其职、互不糊脸）
static func is_choreographed_mob(npc_id: String) -> bool:
	return npc_id in ["series", "diff", "remainder", "product"]

## 单只小怪的特色出招，返回下一次出招的基础冷却（秒）
static func fire_mob_step(npc_id: String, step_idx: int, field: GlyphField, arena: Rect2, av_pos: Vector2, npc_pos: Vector2) -> float:
	if field == null:
		return 1.6
	var w_col := Color(0.92, 0.96, 1.0, 1.0)
	var acc_gold := Color(1.0, 0.86, 0.48, 1.0)
	var acc_rose := Color(1.0, 0.58, 0.72, 1.0)
	var acc_cyan := Color(0.62, 0.94, 1.0, 1.0)
	var to_p := av_pos - npc_pos
	var dir := to_p.normalized() if to_p.length_squared() > 4.0 else Vector2.DOWN

	match npc_id:
		"series":
			# 级数 Σaₙ：锁定发射瞬间方向推出 1 根 5 项前密后疏的「级数长矛」，逼玩家横向切位
			var spread_ang := 0.0 if (step_idx % 2 == 0) else (0.14 if (step_idx % 4 == 1) else -0.14)
			GlyphFormations.spawn_series_lance(field, npc_pos, dir.rotated(spread_ang), 5, 190.0, "Σa+a=", acc_gold, 2.0)
			return 1.65

		"diff":
			# 微分 dy=f'(x)dx：先亮 0.65s 淡色斜切线预警，再瞬间划出一道锋利短切线光刃（零残弹污染）
			var tangent_ang := dir.angle() + (0.35 if (step_idx % 2 == 0) else -0.35)
			var tdir := Vector2(cos(tangent_ang), sin(tangent_ang))
			var p0 := av_pos - tdir * 165.0
			var p1 := av_pos + tdir * 165.0
			# 夹在战场内
			p0 = Vector2(clampf(p0.x, arena.position.x + 14.0, arena.end.x - 14.0), clampf(p0.y, arena.position.y + 14.0, arena.end.y - 14.0))
			p1 = Vector2(clampf(p1.x, arena.position.x + 14.0, arena.end.x - 14.0), clampf(p1.y, arena.position.y + 14.0, arena.end.y - 14.0))
			GlyphFormations.spawn_beam(field, p0, p1, 0.65, 0.34, "dy/dx", acc_rose, 2.0, 22.0, 8.0, 19)
			return 1.75

		"remainder":
			# 泰勒余项 Rₙ：在当前瞬移落点先淡预览、再展开一圈带 95° 宽安全缺口的紧凑余项环
			var gap_ang := dir.angle() + (0.65 if (step_idx % 2 == 0) else -0.65)
			GlyphFormations.spawn_ring(field, npc_pos, 26.0, 138.0, gap_ang, 1.65, "Rn=o()", acc_cyan, 2.0, 18, 3.4, 7.5, 18)
			return 1.95

		"product":
			# 连乘 ∏aₖ：+ 字与 × 字每拍交替的 4 向正交 3 字符短棍，几何感强且无永久死角
			var ang_off := 0.0 if (step_idx % 2 == 0) else (PI * 0.25)
			GlyphFormations.spawn_cross_bars(field, npc_pos, ang_off, 145.0, "∏a*", w_col, 2.0, 3, 18.0, 3.8, 7.5, 18)
			return 1.75

	return 1.8

func reset(npc_id: String) -> void:
	_npc_id = npc_id
	_timer = 0.35
	_step = 0

func step(delta: float, field: GlyphField, arena: Rect2, av_pos: Vector2, npc_pos: Vector2, phase_index: int, interval_scale: float) -> void:
	if field == null or not owns_primary_bullets(_npc_id):
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var scale := maxf(interval_scale, 0.5)
	var base_cd := _fire_step(field, arena, av_pos, npc_pos, phase_index)
	_step += 1
	_timer = base_cd * scale

func _fire_step(field: GlyphField, arena: Rect2, av_pos: Vector2, npc_pos: Vector2, phase_index: int) -> float:
	var c := arena.get_center()
	var w_col := Color(0.92, 0.96, 1.0, 1.0)
	var acc_cyan := Color(0.62, 0.94, 1.0, 1.0)
	var acc_rose := Color(1.0, 0.62, 0.72, 1.0)
	var acc_gold := Color(1.0, 0.88, 0.52, 1.0)
	var alt := 1.0 if (_step % 2 == 0) else -1.0

	match _npc_id:
		"int_face":
			# 整条竖直「积分切片墙」留清晰缺口横推全场（大脑只看 1 堵墙 + 1 个缺口！）
			var offsets := [-105.0, 95.0, -20.0, 115.0, -90.0]
			var gap_y := clampf(c.y + offsets[_step % offsets.size()], arena.position.y + 80.0, arena.end.y - 80.0)
			GlyphFormations.spawn_wall(field, arena, "v", -1.0, gap_y, 118.0, 165.0, "∫f(x)dx", w_col, 1.0)
			return 2.05

		"partial":
			# 正交预警切片面（∂/∂x 水平切 + ∂/∂y 竖直切交替），干净利落切分空间
			if _step % 2 == 0:
				var y := clampf(av_pos.y, arena.position.y + 42.0, arena.end.y - 42.0)
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y), Vector2(arena.end.x - 12.0, y),
					0.68, 0.36, "∂/∂x", w_col, 1.0)
			else:
				var x := clampf(av_pos.x, arena.position.x + 42.0, arena.end.x - 42.0)
				GlyphFormations.spawn_beam(field, Vector2(x, arena.position.y + 12.0), Vector2(x, arena.end.y - 12.0),
					0.68, 0.36, "∂/∂y", acc_rose, 1.0)
			return 1.35

		"teach_int_delta":
			# 积分缺口墙与偏导预警切线交替教学
			if _step % 2 == 0:
				var gap_y := c.y + alt * 85.0
				GlyphFormations.spawn_wall(field, arena, "v", -1.0, gap_y, 122.0, 160.0, "∫dx", w_col, 1.0)
				return 1.75
			else:
				var y := clampf(av_pos.y, arena.position.y + 44.0, arena.end.y - 44.0)
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y), Vector2(arena.end.x - 12.0, y),
					0.70, 0.36, "∂f", acc_cyan, 1.0)
				return 1.45

		"lim":
			# 极限逼近墙：缝隙逐次收窄但始终保留可穿过的清晰窗口（120 -> 104 -> 92）
			var gaps := [120.0, 104.0, 92.0]
			var gsize: float = gaps[mini(_step % 3, 2)]
			var gy := clampf(c.y + sin(float(_step) * 1.3) * 110.0, arena.position.y + 80.0, arena.end.y - 80.0)
			GlyphFormations.spawn_wall(field, arena, "v", -1.0, gy, gsize, 180.0, "lim→", w_col, 2.0)
			return 1.75

		"matrix":
			# 真正的「矩阵行变换 / 列变换」：同时预警两条清晰行/列，整排齐亮切片！
			if _step % 2 == 0:
				var y1 := clampf(av_pos.y, arena.position.y + 46.0, arena.end.y - 46.0)
				var y2 := arena.position.y + 72.0 if y1 > c.y else arena.end.y - 72.0
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y1), Vector2(arena.end.x - 12.0, y1),
					0.68, 0.36, "[A]", w_col, 2.0)
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y2), Vector2(arena.end.x - 12.0, y2),
					0.68, 0.36, "[A]", w_col, 2.0)
			else:
				var x1 := clampf(av_pos.x, arena.position.x + 60.0, arena.end.x - 60.0)
				var x2 := arena.position.x + 140.0 if x1 > c.x else arena.end.x - 140.0
				GlyphFormations.spawn_beam(field, Vector2(x1, arena.position.y + 12.0), Vector2(x1, arena.end.y - 12.0),
					0.68, 0.36, "detA", acc_cyan, 2.0)
				GlyphFormations.spawn_beam(field, Vector2(x2, arena.position.y + 12.0), Vector2(x2, arena.end.y - 12.0),
					0.68, 0.36, "detA", acc_cyan, 2.0)
			return 1.45

		"grad":
			# P1：等势线扩张缺口环；P2：叠加一条指向玩家的梯度预警切线
			var gap_ang := (av_pos - npc_pos).angle() + alt * 0.55
			GlyphFormations.spawn_ring(field, npc_pos, 32.0, 145.0, gap_ang, 1.15, "∇φ=", w_col, 2.0, 26, 4.2)
			if phase_index >= 1 and _step % 2 == 1:
				var dir := (av_pos - npc_pos).normalized()
				var p0 := npc_pos - dir * 20.0
				var p1 := npc_pos + dir * 680.0
				GlyphFormations.spawn_beam(field, p0, p1, 0.70, 0.34, "∇→", acc_gold, 2.0)
			return 1.65

		"epsdelta":
			# 真正的 ε-δ 邻域夹逼：先横墙定 ε 窗口，再左右对称双竖墙夹逼 δ 安全带！
			if _step % 2 == 0:
				var gx := clampf(c.x + alt * 155.0, arena.position.x + 120.0, arena.end.x - 120.0)
				GlyphFormations.spawn_wall(field, arena, "h", 1.0, gx, 130.0, 145.0, "(ε)", w_col, 3.0)
			else:
				var gy := clampf(c.y + alt * 85.0, arena.position.y + 85.0, arena.end.y - 85.0)
				GlyphFormations.spawn_wall(field, arena, "v", -1.0, gy, 118.0, 165.0, "δ|", acc_cyan, 3.0)
				GlyphFormations.spawn_wall(field, arena, "v", 1.0, gy, 118.0, 165.0, "|δ", acc_cyan, 3.0)
			return 1.85

		"i":
			# 复平面单位圆：整圈带缺口的欧拉扩张字符环 + 沿旋转半径的指针预警光束！
			var gap_ang := float(_step) * 1.15
			GlyphFormations.spawn_ring(field, c + Vector2(0.0, -18.0), 38.0, 140.0, gap_ang, 1.08, "eiθ", w_col, 3.0, 28, 4.4)
			if _step % 2 == 1:
				var ang := float(_step) * 0.78
				var dir := Vector2(cos(ang), sin(ang))
				GlyphFormations.spawn_beam(field, c - dir * 360.0, c + dir * 360.0, 0.72, 0.34, "i·", acc_cyan, 3.0)
			return 1.60

		"contour":
			# 围道积分：从外向内收缩的闭合字符环（留缺口逃出）+ 极点脉冲环交替
			if _step % 2 == 0:
				var gap_ang := (av_pos - c).angle() + alt * 0.65
				GlyphFormations.spawn_ring(field, c, 260.0, -110.0, gap_ang, 1.15, "∮dz", w_col, 3.0, 32, 2.35)
			else:
				var pole := c + Vector2(alt * 110.0, -10.0)
				var gap_ang := (av_pos - pole).angle() + 0.55
				GlyphFormations.spawn_ring(field, pole, 24.0, 150.0, gap_ang, 1.15, "Res", acc_gold, 3.0, 24, 3.8)
			return 1.75

		"fusion":
			if phase_index == 0:
				# P1（∂主导）：十字双线预警切片（横+竖同时预告，清晰干净！）
				var y := clampf(av_pos.y, arena.position.y + 44.0, arena.end.y - 44.0)
				var x := clampf(av_pos.x, arena.position.x + 60.0, arena.end.x - 60.0)
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y), Vector2(arena.end.x - 12.0, y),
					0.68, 0.36, "∂/∂x", w_col, 2.0)
				GlyphFormations.spawn_beam(field, Vector2(x, arena.position.y + 12.0), Vector2(x, arena.end.y - 12.0),
					0.68, 0.36, "∂/∂y", w_col, 2.0)
				return 1.45
			elif phase_index == 1:
				# P2（∫主导）：左右交替推进的积分缺口墙 + 偶发横切
				var gy := clampf(c.y + alt * 92.0, arena.position.y + 82.0, arena.end.y - 82.0)
				GlyphFormations.spawn_wall(field, arena, "v", -alt, gy, 112.0, 175.0, "∫f(x)", w_col, 3.0)
				if _step % 2 == 1:
					var y := clampf(av_pos.y, arena.position.y + 44.0, arena.end.y - 44.0)
					GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y), Vector2(arena.end.x - 12.0, y),
						0.72, 0.34, "F(b)", acc_cyan, 3.0)
				return 1.65
			else:
				# P3（傅里叶融合）：连续正弦波带 + 扩张缺口环交替，高潮压迫且极其规整！
				if _step % 2 == 0:
					GlyphFormations.spawn_wave_band(field, arena, -1.0, c.y - 55.0, 95.0, 1.5, float(_step), 175.0, "sinωt", w_col, 3.0, 16)
					GlyphFormations.spawn_wave_band(field, arena, 1.0, c.y + 55.0, 95.0, 1.5, float(_step) + PI, 175.0, "cosωt", acc_gold, 3.0, 16)
				else:
					var gap_ang := (av_pos - c).angle() + alt * 0.5
					GlyphFormations.spawn_ring(field, c, 34.0, 155.0, gap_ang, 1.05, "∫∂=1", w_col, 3.0, 28, 4.0)
				return 1.65

	return 1.8
