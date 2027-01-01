class_name FormationChoreographer
extends RefCounted
## Lv0 各战斗单位的「纯字符面/线/墙」宏观编舞器：
##   将每个 Boss 的数学内核翻译成干净利落、一眼可读的字符墙/切片/缺口环，
##   主色克制为高对比纯白 + 轻主题描边（参考 Undertale 的极简高辨识度）。

var _timer: float = 0.0
var _step: int = 0
var _npc_id: String = ""
var gravity_dir: Vector2 = Vector2.DOWN

## 这些单位已升级为宏观字符面/墙主导（抑制旧的零散散点发射器，保持画面极度清爽）
static func owns_primary_bullets(npc_id: String) -> bool:
	return npc_id in [
		"int_face", "partial", "teach_int_delta",
		"lim", "matrix", "grad", "epsdelta", "i", "contour", "fusion",
		"forced_osc", "ang_momentum", "non_inertial",
		"rolling", "coupled_osc", "hemisphere", "accel_boss",
		"virtual_work", "lagrangian", "hamilton_jacobi", "poisson_bracket",
		"noether", "fake_a",
	]

## 4 种第 0 关 + 4 种第 1 关随机小怪的专属特色纯字符编舞（组合同场时各司其职、互不糊脸）
static func is_choreographed_mob(npc_id: String) -> bool:
	return npc_id in [
		"series", "diff", "remainder", "product",
		"lv1_friction", "lv1_constraint", "lv1_coord_q", "lv1_mom_p",
	]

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

		"lv1_friction":
			var sp_f := 0.0 if (step_idx % 2 == 0) else (0.16 if (step_idx % 4 == 1) else -0.16)
			GlyphFormations.spawn_series_lance(field, npc_pos, dir.rotated(sp_f), 5, 185.0, "f=-μN", acc_gold, 2.0)
			return 1.65

		"lv1_constraint":
			var perp := Vector2(-dir.y, dir.x)
			var q0 := av_pos - perp * 170.0
			var q1 := av_pos + perp * 170.0
			q0 = Vector2(clampf(q0.x, arena.position.x + 14.0, arena.end.x - 14.0), clampf(q0.y, arena.position.y + 14.0, arena.end.y - 14.0))
			q1 = Vector2(clampf(q1.x, arena.position.x + 14.0, arena.end.x - 14.0), clampf(q1.y, arena.position.y + 14.0, arena.end.y - 14.0))
			GlyphFormations.spawn_beam(field, q0, q1, 0.65, 0.34, "N⊥T", acc_cyan, 2.0, 22.0, 8.0, 19)
			return 1.75

		"lv1_coord_q":
			var gq := dir.angle() + (0.60 if (step_idx % 2 == 0) else -0.60)
			GlyphFormations.spawn_ring(field, npc_pos, 26.0, 142.0, gq, 1.55, "q(t)", Color(0.78, 0.66, 1.0, 1.0), 2.0, 18, 3.4, 7.5, 18)
			return 1.90

		"lv1_mom_p":
			var ang_p := 0.0 if (step_idx % 2 == 0) else (PI * 0.25)
			GlyphFormations.spawn_cross_bars(field, npc_pos, ang_p, 150.0, "p=∂L", Color(0.86, 0.78, 1.0, 1.0), 2.0, 3, 18.0, 3.8, 7.5, 18)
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

		# ==================== 第 1 关《惯性牢笼》全章多阶段力学与蓝心重力编舞 ====================
		"forced_osc":
			# 受迫振动（2 阶段强化）：P0 双波带+摆锤墙；P1 叠加共振追踪横梁+高速交替窄缝墙！
			if phase_index == 0:
				if _step % 2 == 0:
					GlyphFormations.spawn_wave_band(field, arena, -1.0, c.y - 68.0, 74.0, 1.7, float(_step) * 0.9, 200.0, "Hcosωt", acc_gold, 2.0, 16)
					GlyphFormations.spawn_wave_band(field, arena, -1.0, c.y + 72.0, 74.0, 1.7, float(_step) * 0.9 + PI, 200.0, "-γv'", acc_cyan, 2.0, 16)
					return 1.55
				else:
					var gy := clampf(c.y + sin(float(_step) * 1.5) * 128.0, arena.position.y + 76.0, arena.end.y - 76.0)
					GlyphFormations.spawn_wall(field, arena, "v", -alt, gy, 102.0, 215.0, "∿ω∿", w_col, 2.0)
					return 1.35
			else:
				var gy2 := clampf(av_pos.y + alt * 70.0, arena.position.y + 74.0, arena.end.y - 74.0)
				GlyphFormations.spawn_wall(field, arena, "v", -alt, gy2, 96.0, 235.0, "∿ω∿", acc_gold, 2.0)
				if _step % 2 == 1:
					var by := clampf(av_pos.y, arena.position.y + 42.0, arena.end.y - 42.0)
					GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, by), Vector2(arena.end.x - 12.0, by), 0.62, 0.32, "Hcosωt", acc_cyan, 2.0)
				return 1.22

		"ang_momentum":
			# 角动量定理（2 阶段强化）：P0 旋转细杆+守恒环；P1 双反旋十字细杆+切向力矩交叉光束！
			var rot := float(_step) * 0.56
			if phase_index == 0:
				if _step % 2 == 0:
					GlyphFormations.spawn_cross_bars(field, c, rot, 180.0, "●──●", acc_cyan, 2.0, 5, 22.0, 3.8, 8.0, 20)
					return 1.35
				else:
					var gap_a := (av_pos - c).angle() + alt * 0.55
					GlyphFormations.spawn_ring(field, c, 32.0, 170.0, gap_a, 1.02, "L=r×p", acc_gold, 2.0, 28, 4.0)
					return 1.40
			else:
				GlyphFormations.spawn_cross_bars(field, c, rot, 195.0, "●──●", acc_cyan, 2.0, 5, 22.0, 3.6, 8.0, 20)
				var d_ang := (av_pos - c).angle()
				var d_v := Vector2(cos(d_ang), sin(d_ang))
				GlyphFormations.spawn_beam(field, c - d_v * 380.0, c + d_v * 380.0, 0.60, 0.32, "τ=dL", acc_gold, 2.0)
				return 1.20

		"non_inertial":
			# 非惯性系（2 阶段 · Undertale 蓝心骨栏+四向摔壁）：P0 低/高成对缺口骨栏；P1 双骨栏连发+垂直惯性力预警杆！
			if phase_index == 0:
				if _step % 2 == 0:
					var low_h := 48.0 if (_step % 4 == 0) else 76.0
					GlyphFormations.spawn_bone_gap_pair(field, arena, gravity_dir, -alt, low_h, 118.0, 225.0, "│S'│", acc_cyan, 2.0)
					return 1.45
				else:
					GlyphFormations.spawn_jump_hurdle(field, arena, gravity_dir, alt, 56.0, 0.0, 230.0, "S''", acc_gold, 2.0)
					return 1.25
			else:
				var low_h2 := 54.0 if (_step % 2 == 0) else 86.0
				GlyphFormations.spawn_bone_gap_pair(field, arena, gravity_dir, -alt, low_h2, 112.0, 245.0, "│S'│", acc_cyan, 2.0)
				if _step % 2 == 1:
					var gx := clampf(av_pos.x, arena.position.x + 52.0, arena.end.x - 52.0)
					GlyphFormations.spawn_beam(field, Vector2(gx, arena.position.y + 12.0), Vector2(gx, arena.end.y - 12.0), 0.66, 0.30, "-ma₀", acc_rose, 2.0)
				return 1.25

		"rolling":
			# 纯滚台球：±30° 经验角分叉三连矛 + 垂直反弹双线
			var to_p := (av_pos - npc_pos).normalized() if (av_pos - npc_pos).length_squared() > 4.0 else Vector2.LEFT
			if _step % 2 == 0:
				GlyphFormations.spawn_series_lance(field, npc_pos, to_p, 5, 240.0, "●μ●", acc_cyan, 2.0)
				GlyphFormations.spawn_series_lance(field, npc_pos, to_p.rotated(0.52), 5, 235.0, "Q●30°", acc_gold, 2.0)
				GlyphFormations.spawn_series_lance(field, npc_pos, to_p.rotated(-0.52), 5, 235.0, "T●30°", w_col, 2.0)
				return 1.38
			else:
				var y := clampf(av_pos.y, arena.position.y + 44.0, arena.end.y - 44.0)
				var x := clampf(av_pos.x, arena.position.x + 56.0, arena.end.x - 56.0)
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y), Vector2(arena.end.x - 12.0, y), 0.62, 0.30, "v=ωR", acc_cyan, 2.0)
				GlyphFormations.spawn_beam(field, Vector2(x, arena.position.y + 12.0), Vector2(x, arena.end.y - 12.0), 0.62, 0.30, "7R/5", acc_gold, 2.0)
				return 1.32

		"coupled_osc":
			# 耦合振子：声学支波带 + 光学支反相双墙交错
			if _step % 2 == 0:
				GlyphFormations.spawn_wave_band(field, arena, -1.0, c.y - 54.0, 72.0, 1.5, float(_step), 195.0, "M~m~k", acc_cyan, 2.0, 16)
				GlyphFormations.spawn_wave_band(field, arena, 1.0, c.y + 54.0, 72.0, 1.5, float(_step), 195.0, "Ω₊Ω₋", acc_gold, 2.0, 16)
				return 1.55
			else:
				var gx := clampf(c.x + alt * 145.0, arena.position.x + 100.0, arena.end.x - 100.0)
				GlyphFormations.spawn_wall(field, arena, "h", alt, gx, 108.0, 195.0, "M·m·", w_col, 2.0)
				return 1.35

		"hemisphere":
			# 半球脱离（蓝心重力，全三层平台覆盖）：骨栏低跳 + 下/上层同扫（逼上中层） + cosθ=2/3 顶点抛射切线！
			if _step % 3 == 0:
				GlyphFormations.spawn_bone_gap_pair(field, arena, gravity_dir, -alt, 52.0, 118.0, 225.0, "θc=2/3", acc_gold, 2.0)
				return 1.38
			elif _step % 3 == 1:
				GlyphFormations.spawn_jump_hurdle(field, arena, gravity_dir, alt, 50.0, 98.0, 220.0, "N=0", acc_cyan, 2.0)
				GlyphFormations.spawn_jump_hurdle(field, arena, gravity_dir, -alt, 54.0, 300.0, 220.0, "θc", acc_gold, 2.0)
				return 1.30
			else:
				var top_c := Vector2(c.x, arena.position.y + 18.0)
				var tdir := (av_pos - top_c).normalized()
				GlyphFormations.spawn_beam(field, top_c, top_c + tdir * 540.0, 0.66, 0.30, "2/3", acc_gold, 2.0)
				return 1.35

		"accel_boss":
			# 主线大 BOSS a（3 阶段全面强化）：P0 自由四向冲刺；P1 蓝心缺口骨栏+四向摔壁；P2 蓝心双骨栏+踏板扫射+法向切线！
			if phase_index == 0:
				if _step % 2 == 0:
					var gy := clampf(av_pos.y, arena.position.y + 70.0, arena.end.y - 70.0)
					GlyphFormations.spawn_wall(field, arena, "v", -alt, gy, 100.0, 235.0, "→a→", acc_gold, 3.0)
					GlyphFormations.spawn_wall(field, arena, "h", alt, clampf(av_pos.x, arena.position.x + 100.0, arena.end.x - 100.0), 112.0, 185.0, "F=ma", w_col, 3.0)
				else:
					var y := clampf(av_pos.y, arena.position.y + 42.0, arena.end.y - 42.0)
					var x := clampf(av_pos.x, arena.position.x + 54.0, arena.end.x - 54.0)
					GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y), Vector2(arena.end.x - 12.0, y), 0.60, 0.32, "F=ma", acc_gold, 3.0)
					GlyphFormations.spawn_beam(field, Vector2(x, arena.position.y + 12.0), Vector2(x, arena.end.y - 12.0), 0.60, 0.32, "F=ma", w_col, 3.0)
				return 1.30
			elif phase_index == 1:
				var lh := 50.0 if (_step % 2 == 0) else 82.0
				GlyphFormations.spawn_bone_gap_pair(field, arena, gravity_dir, -alt, lh, 114.0, 235.0, "↓a↓", acc_cyan, 3.0)
				return 1.28
			else:
				var lh2 := 54.0 if (_step % 2 == 0) else 88.0
				GlyphFormations.spawn_bone_gap_pair(field, arena, gravity_dir, -alt, lh2, 108.0, 250.0, "aτ+an", acc_rose, 3.0)
				if _step % 2 == 1:
					var gx := clampf(av_pos.x, arena.position.x + 52.0, arena.end.x - 52.0)
					GlyphFormations.spawn_beam(field, Vector2(gx, arena.position.y + 12.0), Vector2(gx, arena.end.y - 12.0), 0.64, 0.30, "→a⃗", acc_gold, 3.0)
				return 1.22

		"virtual_work":
			# 虚功 δW（2 阶段，零大安全区）：P0 横竖交替零功墙+追踪切线；P1 双侧合围零功笼！
			var vio := Color(0.76, 0.62, 1.0, 1.0)
			if phase_index == 0:
				if _step % 2 == 0:
					var gy := clampf(c.y + sin(float(_step) * 1.5) * 125.0, arena.position.y + 74.0, arena.end.y - 74.0)
					GlyphFormations.spawn_wall(field, arena, "v", -alt, gy, 104.0, 210.0, "N⊥δr", vio, 2.0)
				else:
					var gx := clampf(c.x + cos(float(_step) * 1.5) * 200.0, arena.position.x + 100.0, arena.end.x - 100.0)
					GlyphFormations.spawn_wall(field, arena, "h", alt, gx, 110.0, 185.0, "δW=0", w_col, 2.0)
				return 1.35
			else:
				var gy2 := clampf(av_pos.y, arena.position.y + 72.0, arena.end.y - 72.0)
				GlyphFormations.spawn_wall(field, arena, "v", -alt, gy2, 98.0, 225.0, "N⊥δr", vio, 2.0)
				var y := clampf(av_pos.y, arena.position.y + 42.0, arena.end.y - 42.0)
				var x := clampf(av_pos.x, arena.position.x + 54.0, arena.end.x - 54.0)
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y), Vector2(arena.end.x - 12.0, y), 0.62, 0.32, "N⊥δr", vio, 2.0)
				GlyphFormations.spawn_beam(field, Vector2(x, arena.position.y + 12.0), Vector2(x, arena.end.y - 12.0), 0.62, 0.32, "δW=0", acc_cyan, 2.0)
				return 1.28

		"lagrangian":
			# 拉格朗日量 L（2 阶段 · 紧扣 5 板三层高度，杜绝上层挂机安全区！）：
			# P0：Step 0 同扫底面(0) + 上层板(296)逼上中层板；Step 1 扫中层板(104..228)逼落底或登顶板！
			# P1：全高缺口骨栏 + 底/顶对向夹击！
			var vio := Color(0.84, 0.74, 1.0, 1.0)
			if phase_index == 0:
				if _step % 2 == 0:
					GlyphFormations.spawn_jump_hurdle(field, arena, gravity_dir, -1.0, 56.0, 0.0, 215.0, "T", acc_cyan, 2.0)
					GlyphFormations.spawn_jump_hurdle(field, arena, gravity_dir, 1.0, 58.0, 296.0, 215.0, "-V", vio, 2.0)
					return 1.45
				else:
					GlyphFormations.spawn_jump_hurdle(field, arena, gravity_dir, -alt, 118.0, 104.0, 225.0, "L=T-V", w_col, 2.0)
					return 1.32
			else:
				if _step % 2 == 0:
					GlyphFormations.spawn_bone_gap_pair(field, arena, gravity_dir, -alt, 62.0, 114.0, 240.0, "δS=0", vio, 2.0)
					return 1.32
				else:
					GlyphFormations.spawn_jump_hurdle(field, arena, gravity_dir, 1.0, 52.0, 0.0, 230.0, "T", acc_cyan, 2.0)
					GlyphFormations.spawn_jump_hurdle(field, arena, gravity_dir, -1.0, 56.0, 296.0, 230.0, "-V", vio, 2.0)
					return 1.30

		"hamilton_jacobi":
			# 哈密顿-雅可比 HJ（2 阶段）：P0 扩张/收缩波前环；P1 波前环+法向聚焦光束！
			var vio := Color(0.76, 0.64, 1.0, 1.0)
			if _step % 2 == 0:
				var gap_a := (av_pos - c).angle() + alt * 0.52
				GlyphFormations.spawn_ring(field, c, 34.0, 175.0, gap_a, 1.02, "∂S/∂t", vio, 2.0, 28, 4.0)
			else:
				var gap_b := (av_pos - c).angle() - alt * 0.52
				GlyphFormations.spawn_ring(field, c, 255.0, -125.0, gap_b, 1.08, "+H=0", acc_cyan, 2.0, 30, 2.1)
			if phase_index >= 1:
				var ray := (av_pos - c).normalized()
				GlyphFormations.spawn_beam(field, c - ray * 360.0, c + ray * 360.0, 0.64, 0.30, "∇S", w_col, 2.0)
			return 1.35 if phase_index >= 1 else 1.48

		"poisson_bracket":
			# 泊松括号 {·,·}（2 阶段）：P0 对偶双竖墙+镜像切线；P1 四向正则翻转双墙+双镜像切线！
			var vio := Color(0.86, 0.80, 1.0, 1.0)
			if _step % 2 == 0:
				var gy := clampf(c.y + alt * 90.0, arena.position.y + 78.0, arena.end.y - 78.0)
				GlyphFormations.spawn_wall(field, arena, "v", -1.0, gy, 108.0, 200.0, "{f,H}", vio, 2.0)
				GlyphFormations.spawn_wall(field, arena, "v", 1.0, c.y * 2.0 - gy, 108.0, 200.0, "{q,p}", acc_cyan, 2.0)
				return 1.50 if phase_index == 0 else 1.32
			else:
				var y := clampf(av_pos.y, arena.position.y + 42.0, arena.end.y - 42.0)
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, y), Vector2(arena.end.x - 12.0, y), 0.62, 0.32, "{f,H}", vio, 2.0)
				var mir_y := clampf(c.y * 2.0 - y, arena.position.y + 42.0, arena.end.y - 42.0)
				GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, mir_y), Vector2(arena.end.x - 12.0, mir_y), 0.62, 0.32, "{q,p}", acc_cyan, 2.0)
				if phase_index >= 1:
					var x := clampf(av_pos.x, arena.position.x + 52.0, arena.end.x - 52.0)
					GlyphFormations.spawn_beam(field, Vector2(x, arena.position.y + 12.0), Vector2(x, arena.end.y - 12.0), 0.64, 0.30, "=1", w_col, 2.0)
				return 1.35 if phase_index == 0 else 1.24

		"noether":
			# 诺特定理（隐藏线真 BOSS · 3 阶段严格左右镜像对称弹幕！）：
			# P0 平移对称(动量 p)：左右同步镜像夹逼墙；P1 旋转对称(角动量 L)：双同心对称环+对称十字；P2 时间对称(能量 H)：上下镜像正弦波+对称中轴光束！
			var sil := Color(0.95, 0.94, 1.0, 1.0)
			var vio := Color(0.76, 0.64, 1.0, 1.0)
			if phase_index == 0:
				var gy := clampf(c.y + alt * 96.0, arena.position.y + 78.0, arena.end.y - 78.0)
				GlyphFormations.spawn_wall(field, arena, "v", -1.0, gy, 114.0, 200.0, "→p→", sil, 2.0)
				GlyphFormations.spawn_wall(field, arena, "v", 1.0, gy, 114.0, 200.0, "←p←", vio, 2.0)
				return 1.48
			elif phase_index == 1:
				var rot_n := float(_step) * 0.55
				if _step % 2 == 0:
					# 单环双对称缺口（gap 与 gap+PI 严格镜像对称且绝不封死！）
					GlyphFormations.spawn_ring(field, c, 32.0, 175.0, rot_n, 1.05, "↻L↻", sil, 2.0, 30, 4.0, 8.0, 19, true)
				else:
					GlyphFormations.spawn_cross_bars(field, c, rot_n, 185.0, "⟨○⟩", vio, 2.0, 5, 22.0, 3.8, 8.0, 20)
				return 1.42
			else:
				if _step % 2 == 0:
					GlyphFormations.spawn_wave_band(field, arena, -1.0, c.y - 60.0, 74.0, 1.6, float(_step), 195.0, "H≡E", sil, 3.0, 16)
					GlyphFormations.spawn_wave_band(field, arena, 1.0, c.y + 60.0, 74.0, 1.6, float(_step), 195.0, "H≡E", vio, 3.0, 16)
				else:
					var dy := clampf(absf(av_pos.y - c.y), 32.0, 175.0)
					GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, c.y - dy), Vector2(arena.end.x - 12.0, c.y - dy), 0.62, 0.34, "⟨○⟩", sil, 3.0)
					GlyphFormations.spawn_beam(field, Vector2(arena.position.x + 12.0, c.y + dy), Vector2(arena.end.x - 12.0, c.y + dy), 0.62, 0.34, "⟨○⟩", vio, 3.0)
				return 1.32

		"fake_a":
			# 假 BOSS a：缓慢失焦崩解的碎片飘落，明显展现其已无法维持力学体系
			GlyphFormations.spawn_ring(field, c + Vector2(0.0, -40.0), 48.0, 55.0, float(_step) * 0.9, 2.4, "a·×", Color(0.70, 0.62, 0.85, 0.72), 1.0, 10, 3.0)
			return 1.95

	return 1.8
