class_name Lv1PlainScenery
extends Node2D
## 第 1 关《惯性牢笼》阻尼平原 · 前景地表层（z_index = -5）。
## 核心结构升级（v9）：
##   1. 两阶内部高度差：北侧西北台与油池悬臂观景台为「上层高台」（明度 +14% + 内部 2 格 36px 石崖立面 + 底部硬阴影 + 嵌入 2 格等高石阶）；
##   2. 防绕过单通道：北侧悬臂高台在东端 x=1380 断头俯瞰油池，彻底封死绕过「受迫振动」的路径；
##   3. 41 复 T1「调摆长 l=g/ω² 反相吸振」大世界小游戏开关区（3 档摆长指示灯槽，踩对后大楼稳住开路）。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -20
const COL_MAX := 196
const ROW_MIN := -14
const ROW_MAX := 86

# 下层平台色（基准）
const C_LOW_CONCRETE_BG := Color("#262f40")
const C_LOW_CONCRETE_FG := Color("#4e5c78")
const C_LOW_WALK_BG := Color("#344057")
const C_LOW_WALK_FG := Color("#7d8eae")

# 上层高台色（比下层提亮 ~14%，一眼读出高出 2 阶！）
const C_HIGH_CONCRETE_BG := Color("#354259")
const C_HIGH_CONCRETE_FG := Color("#697b9c")
const C_HIGH_WALK_BG := Color("#455573")
const C_HIGH_WALK_FG := Color("#9db0d1")

const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_INT_CLIFF_BG := Color("#151b29")   # 内部高低阶交界悬崖立面
const C_INT_CLIFF_BASE_BG := Color("#0e131e") # 悬崖墙根暗基座（无缝贴合投影）
const C_INT_CLIFF_FG := Color("#687899")
const C_CLIFF_BG := Color("#101521")       # 外缘深渊悬崖立面
const C_CLIFF_FG := Color("#424e69")
const C_MECH_GLYPH_LOW := Color("#5f7396")
const C_MECH_GLYPH_HIGH := Color("#7d94ba")

## 力学刻痕符号表（参考第 0 章树干 ArtPalette.BARK，仅用 NotoSansSC 实测有字字符）
const MECH_GLYPHS := [
	"ω", "θ", "τ", "α", "β", "ρ", "σ", "Σ", "Φ", "Ω",
	"≈", "≡", "∂", "∇", "∞", "→", "⊥", "△", "F", "p", "L", "k", "a", "v",
]
const C_RUST_FG := Color("#b86342")
const C_WALL_TOP_BG := Color("#9e5a3c")
const C_WALL_TOP_FG := Color("#f0e6d2")
const C_WALL_FRONT_BG := Color("#522c22")
const C_WALL_FRONT_FG := Color("#c97e5c")
const C_AMBER := Color("#f0b43c")
const C_BONE := Color("#efe6d2")
const C_CYAN := Color("#5ef2e6")
const C_CABLE_BG := Color("#161b26")
const C_CABLE_FG := Color("#7484a3")
const C_MOSS_BG := Color("#21382c")
const C_MOSS_FG := Color("#5cb882")
const C_BUSH_BG := Color("#0d1c14")
const C_BUSH_FG := Color("#489c6a")
const C_BUSH_DARK := Color("#26593c")
const C_HIDDEN_GLOW := Color("#b892ff")
const C_WOOD := Color("#9e8264")

## 上层高台（高出下层 2 格 = 36px，北侧悬臂在 x=1380 断头俯瞰油池，彻底杜绝绕过受迫振动！）
const UPPER_DECKS := [
	Rect2(360.0, 110.0, 500.0, 370.0),   # 西北观景高台
	Rect2(720.0, 152.0, 660.0, 150.0),   # 北侧断头悬臂观景高台（止于 x=1380！）
]

## 下层梯田（西到达坪 + 南强风广场 + 东联络脊 + 东侧支线台 + 东向北台球引桥 + 西/南延伸出界）
const LOWER_DECKS := [
	Rect2(-240.0, 626.0, 320.0, 126.0),  # 西侧引桥延伸出界
	Rect2(1410.0, 1140.0, 138.0, 340.0), # 南侧主线缓坡延伸出界
	Rect2(60.0, 480.0, 660.0, 440.0),    # 西侧到达坪
	Rect2(640.0, 680.0, 1020.0, 480.0),  # 南侧强风测试主广场
	Rect2(1480.0, 310.0, 340.0, 670.0),  # 东侧联络脊（位于下层，与北高台断开！）
	Rect2(1780.0, 440.0, 400.0, 350.0),  # 东侧支线台（通纯滚台球）
	Rect2(1920.0, -220.0, 132.0, 680.0), # 东侧向北支线引桥（延伸出界 -> lv1_side_rolling）
]

## 嵌入上下两阶交界处的 2 格（36px）等高石阶（精准匹配高差！）
const STAIR_RECT := Rect2(476.0, 474.0, 90.0, 42.0)

const WALKWAYS := [
	Rect2(-240.0, 646.0, 914.0, 86.0),
	Rect2(476.0, 192.0, 90.0, 482.0),
	Rect2(620.0, 836.0, 910.0, 96.0),
	Rect2(1430.0, 836.0, 98.0, 644.0),
	Rect2(1540.0, 340.0, 96.0, 550.0),
	Rect2(1540.0, 560.0, 488.0, 76.0),   # 东侧通往台球支线步道
	Rect2(1944.0, -220.0, 84.0, 856.0),  # 东侧向北台球引桥步道
	Rect2(476.0, 192.0, 874.0, 70.0),    # 北高台俯瞰步道（至断头栏杆）
]

const BAFFLES := [
	Rect2(760.0, 680.0, 50.0, 180.0),
	Rect2(1160.0, 960.0, 50.0, 200.0),
	Rect2(1760.0, 450.0, 45.0, 170.0),
]

const LAMPS := [
	Vector2(290.0, 636.0),
	Vector2(576.0, 250.0),
	Vector2(1120.0, 756.0),
	Vector2(1548.0, 964.0),
]

const MINI_RIGS := [
	{"pos": Vector2(430.0, 330.0), "freq": 1.9, "amp": 18.0},
	{"pos": Vector2(1590.0, 390.0), "freq": 3.4, "amp": 7.0},
	{"pos": Vector2(880.0, 1040.0), "freq": 1.3, "amp": 10.0},
	{"pos": Vector2(1380.0, 820.0), "freq": 2.6, "amp": 13.0},
]

const OIL_CENTER := Vector2(1120.0, 495.0)
const OIL_RADIUS := 196.0
const WALL_H := 36.0

var _fg_cells: Array = []
var _occluder: Lv1WallOccluder = null
var _time: float = 0.0
var _wind_strength: float = 0.0
var _last_locked_main: bool = false

func _ready() -> void:
	z_index = -5
	_occluder = Lv1WallOccluder.new()
	_occluder.name = "WallOccluder"
	add_child(_occluder)
	_last_locked_main = (Progress.lv1_route == "main")
	_bake_foreground_grid()
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	# 若玩家已把 41 复 T1 阻尼摆调谐至匹配摆长 l=g/ω²，风压显著减弱！
	var damper := get_parent().get_node_or_null("DamperLandmark")
	var tuned := (damper != null and int(damper.get("pendulum_mode")) == 1)
	# 从左往右风的【占空比】与【风力强度】同步递增（明确右边风强！）：
	# 西侧轻风（占空比 28%、-115 px/s）-> 东/南侧持续强风（占空比 100%、-390 px/s > 步行速度），
	# 调谐至 l ≈ g/ω² 后，强风全图平息为微风。
	const PERIOD := 4.0
	var phase := fmod(_time, PERIOD) / PERIOD
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var px := p.global_position.x if p != null else 700.0
	var east_t := clampf((px - 620.0) / 640.0, 0.0, 1.0)
	var duty := lerpf(0.28, 1.00, east_t)
	var gust := 0.0
	if duty >= 0.99:
		gust = 1.0
	elif phase < duty:
		var edge := minf(0.10, duty * 0.22)
		var env := 1.0
		if phase < edge:
			env = phase / maxf(edge, 0.001)
		elif phase > duty - edge:
			env = (duty - phase) / maxf(edge, 0.001)
		gust = clampf(env, 0.0, 1.0)
	_wind_strength = gust * (0.08 if tuned else 1.0)
	if _wind_strength > 0.05 and GameState.top() == GameState.Mode.OVERWORLD:
		if p != null and p.has_method("add_external_drift"):
			var force := lerpf(115.0, 390.0, east_t)
			p.call("add_external_drift", Vector2(-force * _wind_strength, 0.0))
	var now_main := (Progress.lv1_route == "main")
	if now_main != _last_locked_main:
		_last_locked_main = now_main
		_bake_foreground_grid()
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _in_any(pt: Vector2, rects: Array) -> bool:
	for rv in rects:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _in_all_decks(pt: Vector2) -> bool:
	return _in_any(pt, UPPER_DECKS) or _in_any(pt, LOWER_DECKS)

func _bake_foreground_grid() -> void:
	_fg_cells.clear()
	var wall_buckets: Array = []
	for bv in BAFFLES:
		var b: Rect2 = bv
		wall_buckets.append({"sort_y": b.position.y + 8.0, "cells": []})
	var main_locked := (Progress.lv1_route == "main")

	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)

			if pt.distance_to(OIL_CENTER) <= OIL_RADIUS + 18.0:
				continue

			var on_upper := _in_any(pt, UPPER_DECKS)
			var on_lower := _in_any(pt, LOWER_DECKS)
			var on_deck := on_upper or on_lower
			var h := _h2(c, r)
			var has_cell := false
			var bg := C_LOW_CONCRETE_BG
			var fg := C_LOW_CONCRETE_FG
			var ch := ""

			# 1) 内部高低阶交界悬崖（上层高台南缘正下方 2 格 = 36px 落差立面 + 第 3 格下层地面阴影！）
			var upper_drop := 0
			if not on_upper:
				for d in range(1, 4):
					if _in_any(pt + Vector2(0.0, -float(d) * CELL_H), UPPER_DECKS):
						upper_drop = d
						break

			if STAIR_RECT.has_point(pt):
				# ---- 嵌入上下两阶交界处的 2 格等高石阶（═══ 横纹踏步 + 两侧护缘）----
				has_cell = true
				var side_cheek := (wx < STAIR_RECT.position.x + 12.0 or wx > STAIR_RECT.end.x - 12.0)
				if side_cheek:
					bg = C_CURB_BG
					fg = C_BONE
					ch = "║"
				else:
					var tread_row := posmod(r, 2)
					bg = C_HIGH_WALK_BG if tread_row == 0 else C_LOW_WALK_BG
					fg = C_BONE if tread_row == 0 else C_AMBER
					ch = "═"
			elif upper_drop in [1, 2] and on_lower:
				# ---- 内部 36px 石崖立面（上格承重肋 + 下格暗色墙根基座，无缝衔接墙根阴影）----
				has_cell = true
				if upper_drop == 1:
					bg = C_INT_CLIFF_BG
					fg = C_RUST_FG if (h % 9 == 0) else C_INT_CLIFF_FG
					ch = "╠" if (posmod(c, 3) == 0) else ("▓" if (h % 2 == 0) else "▒")
				else:
					bg = C_INT_CLIFF_BASE_BG
					fg = Color("#3a4661") if (h % 7 != 0) else Color("#5c3a2b")
					ch = "▄" if (posmod(c, 2) == 0) else "▓"
			elif on_deck:
				has_cell = true
				var on_walk := _in_any(pt, WALKWAYS)
				var nw_moss_t := clampf((630.0 - wx) / 110.0, 0.0, 1.0) * clampf((310.0 - wy) / 90.0, 0.0, 1.0)
				var is_moss := (on_upper and wx >= 364.0 and wy >= 114.0 and nw_moss_t > float(h % 100) / 100.0)

				if is_moss:
					bg = C_MOSS_BG
					fg = C_MOSS_FG if (h % 3 != 0) else C_BUSH_DARK
					var m_pool := ["'", "\"", ",", ".", ":", "·", " "]
					ch = m_pool[h % m_pool.size()]
				elif on_walk:
					var near_edge := (
						not _in_any(pt + Vector2(0.0, -CELL_H), WALKWAYS)
						or not _in_any(pt + Vector2(0.0, CELL_H), WALKWAYS)
						or not _in_any(pt + Vector2(-CELL_W, 0.0), WALKWAYS)
						or not _in_any(pt + Vector2(CELL_W, 0.0), WALKWAYS)
					)
					if near_edge and (h % 5 != 0):
						bg = C_CURB_BG
						fg = C_CURB_FG if (h % 4 != 0) else C_RUST_FG
						ch = "░" if (h % 2 == 0) else "▒"
					else:
						bg = C_HIGH_WALK_BG if on_upper else C_LOW_WALK_BG
						fg = C_HIGH_WALK_FG if on_upper else C_LOW_WALK_FG
						if posmod(c, 7) == 0 and (h % 3 != 0):
							ch = "│"
							fg = bg.darkened(0.32)
						elif _h2(c / 3, r) % 23 == 0 and (h % 2 == 0):
							# 步道暗刻力学符号（克制点缀，保持主通道干净）
							ch = MECH_GLYPHS[_h2(c / 3, r * 3 + 7) % MECH_GLYPHS.size()]
							fg = (C_MECH_GLYPH_HIGH if on_upper else C_MECH_GLYPH_LOW).lerp(bg, 0.25)
						else:
							var w_pool := ["·", " ", " ", ".", "∙", " ", ",", " "]
							ch = w_pool[h % w_pool.size()]
				else:
					bg = C_HIGH_CONCRETE_BG if on_upper else C_LOW_CONCRETE_BG
					# 参考第 0 章树干：在混凝土铺装中沿板缝短条/散点刻入物理力学符号
					var seg_h := _h2(c / 4, r / 2)
					var on_groove := (posmod(r, 3) == 1 and seg_h % 7 == 0 and (h % 3 != 0))
					var on_scatter := (h % 13 == 0)
					if on_groove or on_scatter:
						var sym_idx := (seg_h if on_groove else h) % MECH_GLYPHS.size()
						ch = MECH_GLYPHS[sym_idx]
						if h % 19 == 0:
							fg = C_RUST_FG.lerp(bg, 0.22)
						else:
							fg = C_MECH_GLYPH_HIGH if on_upper else C_MECH_GLYPH_LOW
					else:
						fg = C_RUST_FG if (h % 29 == 0) else (C_HIGH_CONCRETE_FG if on_upper else C_LOW_CONCRETE_FG)
						var c_pool := [".", ",", ":", "·", "'", " ", "░", " ", "°", " "]
						ch = c_pool[h % c_pool.size()]
					if (c >= 25 and c <= 29 and r >= 29 and r <= 30) \
						or (c >= 55 and c <= 59 and r >= 52 and r <= 53) \
						or (c >= 86 and c <= 90 and r >= 59 and r <= 60) \
						or (c >= 134 and c <= 138 and r >= 33 and r <= 34):
						bg = Color("#121724")
						fg = Color("#62708c")
						ch = "╬" if ((c + r) % 2 == 0) else "▓"

				# 内部高台在墙根正下方投射贴墙 AO 阴影（石阶出口处不投悬崖阴影，避免台阶像悬空）
				var below_stair := (wx >= STAIR_RECT.position.x and wx <= STAIR_RECT.end.x)
				if upper_drop == 3 and on_lower and not below_stair:
					bg = bg.darkened(0.52)
					fg = fg.darkened(0.45)

				# 护栏与高台/外缘顶棱
				var is_n := not (_in_any(pt + Vector2(0.0, -CELL_H), UPPER_DECKS) if on_upper else _in_all_decks(pt + Vector2(0.0, -CELL_H)))
				var is_s := not (_in_any(pt + Vector2(0.0, CELL_H), UPPER_DECKS) if on_upper else _in_all_decks(pt + Vector2(0.0, CELL_H)))
				var is_w := not (_in_any(pt + Vector2(-CELL_W, 0.0), UPPER_DECKS) if on_upper else _in_all_decks(pt + Vector2(-CELL_W, 0.0)))
				var is_e := not (_in_any(pt + Vector2(CELL_W, 0.0), UPPER_DECKS) if on_upper else _in_all_decks(pt + Vector2(CELL_W, 0.0)))
				if is_n:
					bg = bg.darkened(0.15)
					fg = C_AMBER if (h % 19 == 0) else Color("#95a6c4")
					ch = "╤" if (posmod(c, 4) == 0) else ("═" if (h % 9 != 0) else "─")
				elif is_s:
					bg = C_CURB_BG
					fg = C_BONE if (h % 3 != 0) else C_RUST_FG
					ch = "▀" if (h % 4 != 0) else "▓"
				elif is_w or is_e:
					# 北高台东端断头俯瞰处画醒目暖金栏杆！
					if on_upper and is_e and wx > 1350.0:
						bg = C_CURB_BG
						fg = C_AMBER
						ch = "╣" if (posmod(r, 2) == 0) else "║"
					else:
						bg = C_CURB_BG.darkened(0.10)
						fg = Color("#8fa0bf")
						ch = "▌" if is_w else "▐"

				# 地面重型电缆管网
				if on_lower:
					var on_cable := (
						(r == 39 and c >= 55 and c <= 108)
						or (c == 69 and r >= 39 and r <= 47)
						or (r == 27 and c >= 109 and c <= 132)
						or (c == 132 and r >= 22 and r <= 27)
					)
					if on_cable:
						bg = C_CABLE_BG
						fg = C_AMBER if (h % 11 == 0) else C_CABLE_FG
						ch = "╬" if ((c == 69 and r == 39) or (c == 132 and r == 27)) else ("═" if (r == 39 or r == 27) else "║")

				# 西北高台枯树草丛（隐藏线入口：位于主线受迫振动与台球支线之前！）
				var bush_r := Rect2(372.0, 122.0, 216.0, 144.0)
				if on_upper and bush_r.has_point(pt):
					var is_cleft := (not main_locked and wx >= 456.0 and wx <= 504.0 and wy <= 228.0)
					if is_cleft:
						bg = Color("#121024")
						fg = C_HIDDEN_GLOW
						ch = "·" if (h % 3 == 0) else ("'" if (r < 9 or r > 11) else " ")
					else:
						bg = C_BUSH_BG
						fg = C_BUSH_FG if (h % 3 != 0) else C_BUSH_DARK
						var b_pool := ["\"", "'", "♣", "▓", "\"", "'", "▒"]
						ch = b_pool[h % b_pool.size()]
			else:
				# 悬空南侧 3/4 钢桁架立面（外缘深渊 54px）
				var cliff_depth := 0
				for d in range(1, 5):
					if _in_all_decks(pt + Vector2(0.0, -float(d) * CELL_H)):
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

			# 三道 3/4 立体防风挡墙（顶盖向北伸出 WALL_H=36px）
			var wall_hit := -1
			for bi in range(BAFFLES.size()):
				var b: Rect2 = BAFFLES[bi]
				var top_r := Rect2(b.position.x, b.position.y - WALL_H, b.size.x, b.size.y)
				var front_r := Rect2(b.position.x, b.end.y - WALL_H, b.size.x, WALL_H)
				var shadow_r := Rect2(b.position.x, b.end.y, b.size.x, CELL_H)
				if front_r.has_point(pt):
					has_cell = true
					wall_hit = bi
					bg = C_WALL_FRONT_BG
					fg = C_WALL_FRONT_FG
					ch = "▓" if (b.end.y - wy < 16.0) else ("╬" if (posmod(c, 2) == 0) else "▒")
				elif top_r.has_point(pt):
					has_cell = true
					wall_hit = bi
					bg = C_WALL_TOP_BG
					var near_lip := (top_r.end.y - wy <= 16.0)
					fg = C_AMBER if near_lip else C_WALL_TOP_FG
					ch = "▀" if near_lip else ("█" if (h % 4 == 0) else "▓")
				elif shadow_r.has_point(pt) and has_cell:
					bg = bg.darkened(0.42)
					fg = fg.darkened(0.42)

			if not has_cell:
				continue

			# Brogue 离散暖光
			if on_deck and wall_hit < 0:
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
			if wall_hit >= 0:
				(wall_buckets[wall_hit]["cells"] as Array).append(cell_dict)
	if _occluder != null:
		_occluder.wall_groups = wall_buckets

func _draw() -> void:
	var f := NpcVisual._font()
	for cv in _fg_cells:
		var cell: Dictionary = cv
		var px: float = cell["x"]
		var py: float = cell["y"]
		draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), cell["bg"], true)
		var ch: String = cell["ch"]
		if ch != "" and ch != " ":
			draw_string(f, Vector2(px, py + CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell["fg"])

	# 内部高台墙根紧贴接触阴影带（彻底消除石崖底行与投影之间的任何视觉缝隙）
	var cliff_root_y := 29.0 * CELL_H # 522.0，紧贴第 28 行石崖墙根
	draw_rect(Rect2(360.0, cliff_root_y, STAIR_RECT.position.x - 360.0, 7.0), Color(0.03, 0.04, 0.08, 0.72), true)
	draw_rect(Rect2(STAIR_RECT.end.x, cliff_root_y, 720.0 - STAIR_RECT.end.x, 7.0), Color(0.03, 0.04, 0.08, 0.72), true)
	# 挡风墙墙根紧贴接触阴影带
	for bv in BAFFLES:
		var b: Rect2 = bv
		draw_rect(Rect2(b.position.x, b.end.y, b.size.x, 6.0), Color(0.03, 0.04, 0.08, 0.68), true)

	# 41 复 T1 双绞盘张紧钢缆轨（由两个 SVG 绞盘直连油池，不再画丑陋矩形黑框）
	var damper := get_parent().get_node_or_null("DamperLandmark")
	var tuned := (damper != null and bool(damper.call("is_tuned")))
	var c_cab := C_CYAN if tuned else Color("#9e6b40")
	draw_line(Vector2(624.0, 728.0), Vector2(624.0, 696.0), c_cab, 2.2)
	draw_line(Vector2(708.0, 728.0), Vector2(708.0, 696.0), c_cab, 2.2)
	draw_line(Vector2(624.0, 696.0), Vector2(760.0, 696.0), c_cab, 2.2)
	draw_line(Vector2(810.0, 696.0), Vector2(924.0, 696.0), c_cab, 2.2)

	for rv in MINI_RIGS:
		var rig: Dictionary = rv
		_draw_mini_rig(f, rig["pos"], float(rig["freq"]), float(rig["amp"]))
	_draw_dead_tree(f, Vector2(396.0, 74.0))

	if _wind_strength > 0.08:
		# 视觉风丝从左往右越密越亮（直观体现右边风强！）
		for i in range(18):
			var wx := fposmod(2200.0 - _time * 420.0 + float(i) * 145.0, 2220.0)
			var wy := 160.0 + float(i * 113 % 980)
			var right_boost := clampf((wx - 600.0) / 800.0, 0.22, 1.0)
			var wa := _wind_strength * 0.62 * right_boost
			draw_string(f, Vector2(wx, wy), "≈══~" if wx > 1050.0 else "≈──~", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.84, 0.80, 0.68, wa))

func _draw_mini_rig(f: Font, pos: Vector2, freq: float, amp: float) -> void:
	draw_rect(Rect2(pos.x - 24.0, pos.y + 4.0, 48.0, 12.0), Color(0.0, 0.0, 0.0, 0.45), true)
	draw_string(f, pos + Vector2(-24.0, -40.0), "╔═══╗", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_CURB_FG)
	draw_string(f, pos + Vector2(-24.0, -22.0), "║   ║", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#626e87"))
	draw_string(f, pos + Vector2(-24.0, -4.0), "╩   ╩", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_RUST_FG)
	var sway := sin(_time * freq) * amp
	var bob := pos + Vector2(sway, -8.0)
	draw_string(f, pos + Vector2(sway * 0.45, -24.0), "│", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, C_BONE)
	draw_string(f, bob + Vector2(-5.0, 4.0), "◉", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, C_AMBER if amp >= 16.0 else C_BONE)

func _draw_dead_tree(f: Font, orig: Vector2) -> void:
	var rows := [
		"  \\  | / ",
		"   \\|/  /",
		"    ▓__/ ",
		"   /▓    ",
		"  / ▓\\   ",
		" ───╨─── ",
	]
	for i in range(rows.size()):
		draw_string(f, orig + Vector2(0.0, float(i + 1) * 17.0), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, C_WOOD)
