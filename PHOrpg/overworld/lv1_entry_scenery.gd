class_name Lv1EntryScenery
extends Node2D
## 第 1 关《惯性牢笼》入口：错阶观景桥 · 前景地表层（z_index = -5，v10 粗粝字符画基准）。
## - 深渊黑底独立在 Lv1AbyssBackdrop（z_index = -20）；
## - 100% 12×18 字符格铺装 + 力学刻痕符号 + Brogue 3.5 档量化路灯照明；
## - 西/东引桥延伸出画面边缘，西端石拱门双柱遵循 3/4 北延 + 贴墙根接触阴影；
## - 路灯全部由独立 lamp_mech 节点承载，画面零显式地名。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -22
const COL_MAX := 156
const ROW_MIN := -6
const ROW_MAX := 44

const C_CONCRETE_BG := Color("#262f40")
const C_CONCRETE_FG := Color("#4e5c78")
const C_WALK_BG := Color("#344057")
const C_WALK_FG := Color("#7d8eae")
const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_CLIFF_BG := Color("#101521")
const C_CLIFF_FG := Color("#424e69")
const C_RUST_FG := Color("#b86342")
const C_WALL_TOP_BG := Color("#9e5a3c")
const C_WALL_TOP_FG := Color("#f0e6d2")
const C_WALL_FRONT_BG := Color("#522c22")
const C_WALL_FRONT_FG := Color("#c97e5c")
const C_AMBER := Color("#f0b43c")
const C_BONE := Color("#efe6d2")
const C_CABLE_BG := Color("#161b26")
const C_CABLE_FG := Color("#7484a3")
const C_MOSS_BG := Color("#21382c")
const C_MOSS_FG := Color("#5cb882")
const C_MECH_GLYPH := Color("#5f7396")

const MECH_GLYPHS := [
	"ω", "θ", "τ", "α", "β", "ρ", "σ", "Σ", "Φ", "Ω",
	"≈", "≡", "∂", "∇", "∞", "→", "⊥", "△", "F", "p", "L", "k", "a", "v",
]

const DECKS := [
	Rect2(-260.0, 320.0, 320.0, 160.0),  # 西侧引桥延伸出界
	Rect2(40.0, 320.0, 640.0, 160.0),    # 西侧到达段（承接高树）
	Rect2(520.0, 150.0, 440.0, 190.0),   # 北侧探出观景台
	Rect2(640.0, 260.0, 920.0, 160.0),   # 东侧错阶引桥
	Rect2(1540.0, 260.0, 320.0, 160.0),  # 东侧引桥延伸出界
]

const WALKWAYS := [
	Rect2(-260.0, 362.0, 924.0, 76.0),
	Rect2(580.0, 196.0, 320.0, 170.0),
	Rect2(640.0, 302.0, 1220.0, 76.0),
]

## 西端双门柱（3/4 顶盖向北伸出 WALL_H=24px）
const PIERS := [
	Rect2(44.0, 322.0, 36.0, 42.0),
	Rect2(44.0, 434.0, 36.0, 44.0),
]
const PIER_H := 24.0

const LAMPS := [
	Vector2(210.0, 344.0),
	Vector2(740.0, 186.0),
	Vector2(1120.0, 294.0),
]

var _fg_cells: Array = []
var _occluder: Lv1WallOccluder = null
var _time: float = 0.0
# 41 复 T1 非线性大角度耦合动力学实时 RK4 模拟状态（x, vx, theta, omega）
var _sim_x: float = 0.18
var _sim_vx: float = 2.4
var _sim_th: float = 2.65       # 初始大角度，直接进入越过 ±π 的混沌乱甩态！
var _sim_om: float = 5.2
var _bob_trail: Array[Vector2] = []

func _ready() -> void:
	z_index = -5
	_occluder = Lv1WallOccluder.new()
	_occluder.name = "WallOccluder"
	add_child(_occluder)
	_bake_grid()
	# 预热一小段混沌轨迹，进图第一帧即可见大角度甩动残影
	for _i in range(18):
		_step_chaotic_t1(1.0 / 60.0)
	queue_redraw()

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt
	# 子步 RK4 保证强非线性越 π 甩动数值稳定不炸飞
	var sub := 4
	var h := dt / float(sub)
	for _i in range(sub):
		_step_chaotic_t1(h)
	queue_redraw()

func _t1_accel(x: float, vx: float, th: float, om: float, t: float) -> Vector2:
	# 严格 41 复 T1 耦合非线性方程（不做小角近似！）
	const M_MASS := 1.0
	const m_MASS := 0.45
	const L_LEN := 1.0
	const G_ACC := 9.8
	const K_SPR := 15.0
	const GAMMA := 0.055
	var f_wind := 26.0 * cos(3.55 * t) + 9.0 * sin(5.7 * t)
	var c := cos(th)
	var s := sin(th)
	var denom := M_MASS + m_MASS * s * s
	var num_x := f_wind - K_SPR * x + m_MASS * L_LEN * om * om * s + m_MASS * G_ACC * s * c + GAMMA * m_MASS * om * c
	var ax := num_x / denom
	var ath := (-ax * c - G_ACC * s - GAMMA * om) / L_LEN
	return Vector2(ax, ath)

func _step_chaotic_t1(h: float) -> void:
	var a1 := _t1_accel(_sim_x, _sim_vx, _sim_th, _sim_om, _time)
	var a2 := _t1_accel(_sim_x + 0.5 * h * _sim_vx, _sim_vx + 0.5 * h * a1.x, _sim_th + 0.5 * h * _sim_om, _sim_om + 0.5 * h * a1.y, _time + 0.5 * h)
	var a3 := _t1_accel(_sim_x + 0.5 * h * (_sim_vx + 0.5 * h * a1.x), _sim_vx + 0.5 * h * a2.x, _sim_th + 0.5 * h * (_sim_om + 0.5 * h * a1.y), _sim_om + 0.5 * h * a2.y, _time + 0.5 * h)
	var a4 := _t1_accel(_sim_x + h * (_sim_vx + 0.5 * h * a2.x), _sim_vx + h * a3.x, _sim_th + h * (_sim_om + 0.5 * h * a2.y), _sim_om + h * a3.y, _time + h)
	_sim_x += (h / 6.0) * (_sim_vx + 2.0 * (_sim_vx + 0.5 * h * a1.x) + 2.0 * (_sim_vx + 0.5 * h * a2.x) + (_sim_vx + h * a3.x))
	_sim_vx += (h / 6.0) * (a1.x + 2.0 * a2.x + 2.0 * a3.x + a4.x)
	_sim_th += (h / 6.0) * (_sim_om + 2.0 * (_sim_om + 0.5 * h * a1.y) + 2.0 * (_sim_om + 0.5 * h * a2.y) + (_sim_om + h * a3.y))
	_sim_om += (h / 6.0) * (a1.y + 2.0 * a2.y + 2.0 * a3.y + a4.y)
	# 防止能量偶然衰减掉回小角：若角速度与势能都偏低，给一阵强风扰动维持越 π 鬼畜态
	if absf(_sim_om) < 2.2 and cos(_sim_th) > 0.6:
		_sim_om += 4.2 * (1.0 if sin(_time * 7.3) >= 0.0 else -1.0)
	_sim_om = clampf(_sim_om, -18.0, 18.0)
	_sim_x = clampf(_sim_x, -2.4, 2.4)
	_sim_vx = clampf(_sim_vx, -14.0, 14.0)

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _in_any(pt: Vector2, rects: Array) -> bool:
	for rv in rects:
		if (rv as Rect2).has_point(pt):
			return true
	return false

func _bake_grid() -> void:
	_fg_cells.clear()
	var wall_buckets: Array = []
	for pv in PIERS:
		var p: Rect2 = pv
		wall_buckets.append({"sort_y": p.position.y + 8.0, "cells": []})
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)
			var on_deck := _in_any(pt, DECKS)
			var has_cell := false
			var bg := C_CONCRETE_BG
			var fg := C_CONCRETE_FG
			var ch := ""

			if on_deck:
				has_cell = true
				var on_walk := _in_any(pt, WALKWAYS)
				# 西端残留的第 0 关苔藓微草过渡（自然衔接高树）
				var is_moss := (wx >= 84.0 and wx <= 310.0 and not on_walk and (h % 5 == 0))
				if is_moss:
					bg = C_MOSS_BG
					fg = C_MOSS_FG
					var m_pool := ["'", "\"", ",", ".", "·"]
					ch = m_pool[h % m_pool.size()]
				elif on_walk:
					var near_edge := (
						not _in_any(pt + Vector2(0.0, -CELL_H), WALKWAYS)
						or not _in_any(pt + Vector2(0.0, CELL_H), WALKWAYS)
					)
					if near_edge and (h % 5 != 0):
						bg = C_CURB_BG
						fg = C_CURB_FG if (h % 4 != 0) else C_RUST_FG
						ch = "░" if (h % 2 == 0) else "▒"
					else:
						bg = C_WALK_BG
						fg = C_WALK_FG
						if posmod(c, 8) == 0 and (h % 3 != 0):
							ch = "│"
							fg = bg.darkened(0.32)
						elif _h2(c / 3, r) % 23 == 0 and (h % 2 == 0):
							ch = MECH_GLYPHS[_h2(c / 3, r * 3 + 7) % MECH_GLYPHS.size()]
							fg = C_MECH_GLYPH.lerp(bg, 0.25)
						else:
							var w_pool := ["·", " ", " ", ".", "∙", " ", ",", " "]
							ch = w_pool[h % w_pool.size()]
				else:
					bg = C_CONCRETE_BG
					var seg_h := _h2(c / 4, r / 2)
					var on_groove := (posmod(r, 3) == 1 and seg_h % 7 == 0 and (h % 3 != 0))
					var on_scatter := (h % 13 == 0)
					if on_groove or on_scatter:
						ch = MECH_GLYPHS[(seg_h if on_groove else h) % MECH_GLYPHS.size()]
						fg = C_RUST_FG.lerp(bg, 0.22) if (h % 19 == 0) else C_MECH_GLYPH
					else:
						fg = C_RUST_FG if (h % 29 == 0) else C_CONCRETE_FG
						var c_pool := [".", ",", ":", "·", "'", " ", "░", " ", "°", " "]
						ch = c_pool[h % c_pool.size()]

				# 零星排水格栅
				if (c >= 36 and c <= 39 and r == 25) or (c >= 73 and c <= 76 and r == 21) or (c >= 111 and c <= 114 and r == 21):
					bg = Color("#121724")
					fg = Color("#62708c")
					ch = "╬" if ((c + r) % 2 == 0) else "▓"

				# 桥边电缆槽
				if (c == 45 and r >= 10 and r <= 16) or (r == 16 and c >= 45 and c <= 128):
					bg = C_CABLE_BG
					fg = C_AMBER if (h % 11 == 0) else C_CABLE_FG
					ch = "╬" if (c == 45 and r == 16) else ("║" if c == 45 else "═")

				# 护栏与外缘顶棱
				var is_n := not _in_any(pt + Vector2(0.0, -CELL_H), DECKS)
				var is_s := not _in_any(pt + Vector2(0.0, CELL_H), DECKS)
				var is_w := not _in_any(pt + Vector2(-CELL_W, 0.0), DECKS)
				var is_e := not _in_any(pt + Vector2(CELL_W, 0.0), DECKS)
				if is_n:
					bg = bg.darkened(0.15)
					# 北侧观景台栏杆用琥珀暖金强调眺望边界
					var on_balcony := (wx >= 520.0 and wx <= 960.0 and wy < 180.0)
					fg = C_AMBER if (on_balcony or h % 17 == 0) else Color("#95a6c4")
					ch = "╤" if (posmod(c, 4) == 0) else ("═" if (h % 9 != 0) else "─")
				elif is_s:
					bg = C_CURB_BG
					fg = C_BONE if (h % 3 != 0) else C_RUST_FG
					ch = "▀" if (h % 4 != 0) else "▓"
				elif is_w or is_e:
					bg = C_CURB_BG.darkened(0.10)
					fg = Color("#8fa0bf")
					ch = "▌" if is_w else "▐"
			else:
				# 悬空南侧 3/4 钢桁架立面（54px 深渊悬崖）
				var cliff_depth := 0
				for d in range(1, 5):
					if _in_any(pt + Vector2(0.0, -float(d) * CELL_H), DECKS):
						cliff_depth = d
						break
				if cliff_depth in [1, 2, 3]:
					has_cell = true
					bg = C_CLIFF_BG
					fg = C_RUST_FG if (h % 8 == 0) else C_CLIFF_FG
					if cliff_depth == 1:
						ch = "╠" if (posmod(c, 4) == 0) else ("╬" if (posmod(c, 4) == 2) else "═")
					elif cliff_depth == 2:
						ch = "║" if (posmod(c, 2) == 0) else ("▓" if (h % 3 == 0) else "░")
					else:
						ch = "╩" if (posmod(c, 4) == 0) else ("▒" if (h % 3 == 0) else "═")
				elif cliff_depth == 4:
					has_cell = true
					bg = Color(0.02, 0.03, 0.06, 0.72)
					fg = Color("#181f2e")
					ch = "░" if (h % 3 == 0) else ""

			# 西端 3/4 立体双门柱（顶盖向北伸出 PIER_H=24px）
			var pier_hit := -1
			for pi in range(PIERS.size()):
				var p: Rect2 = PIERS[pi]
				var top_r := Rect2(p.position.x, p.position.y - PIER_H, p.size.x, p.size.y)
				var front_r := Rect2(p.position.x, p.end.y - PIER_H, p.size.x, PIER_H)
				var shadow_r := Rect2(p.position.x, p.end.y, p.size.x, CELL_H)
				if front_r.has_point(pt):
					has_cell = true
					pier_hit = pi
					bg = C_WALL_FRONT_BG
					fg = C_WALL_FRONT_FG
					ch = "▓" if (p.end.y - wy < 14.0) else ("╬" if (posmod(c, 2) == 0) else "▒")
				elif top_r.has_point(pt):
					has_cell = true
					pier_hit = pi
					bg = C_WALL_TOP_BG
					var near_lip := (top_r.end.y - wy <= 14.0)
					fg = C_AMBER if near_lip else C_WALL_TOP_FG
					ch = "▀" if near_lip else ("█" if (h % 4 == 0) else "▓")
				elif shadow_r.has_point(pt) and has_cell:
					bg = bg.darkened(0.42)
					fg = fg.darkened(0.42)

			if not has_cell:
				continue

			# Brogue 3.5 档量化暖光（围绕 3 盏独立 lamp_mech 路灯）
			if on_deck and pier_hit < 0:
				var best_light := 0.0
				for lv in LAMPS:
					var d_l := pt.distance_to(lv as Vector2)
					if d_l < 130.0:
						best_light = maxf(best_light, 1.0 - d_l / 130.0)
				if best_light > 0.02:
					var dither: float = (float(h % 10) - 5.0) * 0.03
					var q: float = floorf(clampf(best_light + dither, 0.0, 1.0) * 3.5) / 3.5
					bg = bg.lerp(Color("#59492e"), q * 0.50)
					fg = fg.lerp(C_BONE, q * 0.62)

			var jitter := (float(h % 13) - 6.0) * 0.007
			bg = Color(clampf(bg.r + jitter, 0.0, 1.0), clampf(bg.g + jitter, 0.0, 1.0), clampf(bg.b + jitter, 0.0, 1.0), bg.a)
			var cell_dict := {"x": px, "y": py, "bg": bg, "fg": fg, "ch": ch}
			_fg_cells.append(cell_dict)
			if pier_hit >= 0:
				(wall_buckets[pier_hit]["cells"] as Array).append(cell_dict)
	if _occluder != null:
		_occluder.wall_groups = wall_buckets

func _draw() -> void:
	var f := NpcVisual._font()
	# 远景 41 复 T1 图 1a 超大原图构型（实时 RK4 非线性越 π 大角度混沌鬼畜模拟！）
	_draw_distant_t1_diagram(f, Vector2(960.0, -78.0))

	for cv in _fg_cells:
		var cell: Dictionary = cv
		var px: float = cell["x"]
		var py: float = cell["y"]
		draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), cell["bg"], true)
		var ch: String = cell["ch"]
		if ch != "" and ch != " ":
			draw_string(f, Vector2(px, py + CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell["fg"])

	# 西端门柱紧贴墙根接触阴影
	for pv in PIERS:
		var p: Rect2 = pv
		draw_rect(Rect2(p.position.x, p.end.y, p.size.x, 6.0), Color(0.03, 0.04, 0.08, 0.68), true)

	# 东端敞口引桥缓坡刻度（建筑视觉引导，与 Portal 判定区分离）
	for st in range(4):
		var sx := 1484.0 + float(st) * 18.0
		draw_line(Vector2(sx, 304.0), Vector2(sx, 376.0), Color(0.75, 0.84, 0.96, 0.28 + float(st) * 0.10), 2.0)
	draw_string(f, Vector2(1514.0, 346.0), "»", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.94, 0.71, 0.24, 0.55 + 0.25 * sin(_time * 2.5)))

func _draw_distant_t1_diagram(f: Font, o: Vector2) -> void:
	var c_line := Color(0.46, 0.62, 0.86, 0.56)
	var c_hatch := Color(0.34, 0.48, 0.70, 0.38)
	var c_dash := Color(0.46, 0.62, 0.86, 0.34)
	var c_bob := Color(0.96, 0.72, 0.28, 0.82)
	var c_wind := Color(0.42, 0.88, 0.86, 0.62)

	var theta := _sim_th
	var mx := clampf(_sim_x * 26.0, -56.0, 56.0)
	var wind_val := cos(3.55 * _time)

	# 1) 左侧固定竖直墙 + 底部水平地面（超大原图尺度：宽 ~470px × 高 ~300px）
	var wall_x := o.x
	var ground_y := o.y + 292.0
	draw_line(Vector2(wall_x, o.y + 162.0), Vector2(wall_x, ground_y), c_line, 2.8)
	for i in range(9):
		var hy := o.y + 170.0 + float(i) * 14.0
		draw_line(Vector2(wall_x, hy), Vector2(wall_x - 12.0, hy + 12.0), c_hatch, 1.5)
	draw_line(Vector2(wall_x - 14.0, ground_y), Vector2(o.x + 480.0, ground_y), c_line, 2.8)
	for i in range(28):
		var hx := wall_x - 6.0 + float(i) * 17.0
		draw_line(Vector2(hx, ground_y), Vector2(hx - 10.0, ground_y + 11.0), c_hatch, 1.5)

	# 2) 水平弹簧 k（随实时耦合位移 mx 剧烈拉压！）
	var sp_y := o.y + 240.0
	var sp_x0 := wall_x
	var sp_x1 := o.x + 204.0 + mx
	var pts := PackedVector2Array()
	pts.append(Vector2(sp_x0, sp_y))
	pts.append(Vector2(sp_x0 + 14.0, sp_y))
	var coils := 9
	var span := maxf(36.0, (sp_x1 - 14.0) - (sp_x0 + 14.0))
	for i in range(coils):
		var cx := sp_x0 + 14.0 + span * (float(i) + 0.5) / float(coils)
		var cy := sp_y + (-14.0 if i % 2 == 0 else 14.0)
		pts.append(Vector2(cx, cy))
	pts.append(Vector2(sp_x1 - 14.0, sp_y))
	pts.append(Vector2(sp_x1, sp_y))
	draw_polyline(pts, c_line, 2.4)
	draw_string(f, Vector2((sp_x0 + sp_x1) * 0.5 - 6.0, sp_y + 32.0), "k", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c_line)

	# 3) 刚体大楼框架 M（原图 1a 比例放大，随摆球反冲乱抖）
	var bx0 := sp_x1
	var bx1 := bx0 + 152.0
	var by0 := o.y + 172.0
	draw_rect(Rect2(bx0, by0, bx1 - bx0, ground_y - by0), Color(0.18, 0.26, 0.42, 0.16), true)
	draw_line(Vector2(bx0, by0), Vector2(bx1, by0), c_line, 3.0)
	draw_line(Vector2(bx0, by0), Vector2(bx0, ground_y), c_line, 3.0)
	draw_line(Vector2(bx1, by0), Vector2(bx1, ground_y), c_line, 3.0)
	draw_string(f, Vector2(bx1 - 38.0, by0 + 44.0), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c_line)

	# 顶部悬点立柱（留足 360° 越 π 旋转空间！）
	var piv := Vector2(bx0 + 76.0, o.y + 82.0)
	draw_line(Vector2(piv.x, by0), piv, c_line, 2.6)
	# 竖直虚线基准线
	for dy in range(12, 86, 12):
		draw_line(piv + Vector2(0.0, float(dy)), piv + Vector2(0.0, float(dy) + 6.0), c_dash, 1.5)

	# 4) 大角度 > π 实时混沌乱甩单摆 l / m + 动态残影轨迹
	var rod_len := 88.0
	var bob := piv + Vector2(-sin(theta) * rod_len, cos(theta) * rod_len)
	_bob_trail.append(bob)
	if _bob_trail.size() > 16:
		_bob_trail.pop_front()
	for i in range(1, _bob_trail.size()):
		var t_a := float(i) / float(_bob_trail.size())
		draw_line(_bob_trail[i - 1], _bob_trail[i], Color(0.96, 0.72, 0.28, t_a * 0.40), 2.2)

	draw_line(piv, bob, c_bob, 2.8)
	draw_circle(piv, 4.5, c_line)
	draw_circle(bob, 14.0, Color(0.96, 0.72, 0.28, 0.26))
	draw_arc(bob, 14.0, 0.0, TAU, 24, c_bob, 2.4)
	draw_string(f, bob + Vector2(-7.5, 5.5), "m", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c_bob)
	draw_string(f, piv.lerp(bob, 0.5) + Vector2(-18.0, -4.0), "l", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c_bob)
	draw_string(f, piv + Vector2(10.0, 26.0), "θ", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c_dash)

	# 5) 右侧交变风力箭头 F（随 cos(ωt) 实时伸长反向！）
	var fy := o.y + 226.0
	var flen := 32.0 + absf(wind_val) * 34.0
	var f_tip := Vector2(bx1 + 10.0, fy)
	var f_tail := Vector2(bx1 + 10.0 + flen, fy)
	if wind_val >= 0.0:
		draw_line(f_tail, f_tip, c_wind, 2.6)
		draw_line(f_tip + Vector2(11.0, -7.0), f_tip, c_wind, 2.6)
		draw_line(f_tip + Vector2(11.0, 7.0), f_tip, c_wind, 2.6)
	else:
		draw_line(f_tip, f_tail, c_wind, 2.6)
		draw_line(f_tail + Vector2(-11.0, -7.0), f_tail, c_wind, 2.6)
		draw_line(f_tail + Vector2(-11.0, 7.0), f_tail, c_wind, 2.6)
	draw_string(f, Vector2(bx1 + 24.0, fy - 12.0), "F(t)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c_wind)
