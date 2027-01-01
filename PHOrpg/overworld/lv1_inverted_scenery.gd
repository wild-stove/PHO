class_name Lv1InvertedScenery
extends Node2D
## 第 1 关《惯性牢笼》倒立回廊 · 前景地表与倒置尖塔字符纵深层（z_index = -5，CPhO 40 决 T2）。
## - 对标 lv1_plain / lv1_rotary 工艺标准，全面废除 1.5px 细矢量线框：
##   1) 12×18 字符格逐层收缩的「倒置尖塔深渊纵深层」（3 阶暗蓝灰砌块桁架向下收束）；
##   2) 真实两阶内部高度差：北卡皮察实验高台提亮 +14%，与南广场间设 2 格(36px)石崖立面 + 贴墙根阴影 + 嵌入石阶；
##   3) 北高台中央挖出 360×252px 下沉激振井，重型电缆槽把两侧 SVG 飞轮踏板连入井口；
##   4) 自动按 12×18 字符格生成贴合外周与中心井的零缝隙矩形碰撞箱。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -12
const COL_MAX := 146
const ROW_MIN := -10
const ROW_MAX := 108

const C_LOW_CONCRETE_BG := Color("#262f40")
const C_LOW_CONCRETE_FG := Color("#4e5c78")
const C_LOW_WALK_BG := Color("#344057")
const C_LOW_WALK_FG := Color("#7d8eae")

const C_HIGH_CONCRETE_BG := Color("#354259")
const C_HIGH_CONCRETE_FG := Color("#697b9c")
const C_HIGH_WALK_BG := Color("#455573")
const C_HIGH_WALK_FG := Color("#9db0d1")

const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_INT_CLIFF_BG := Color("#151b29")
const C_INT_CLIFF_BASE_BG := Color("#0e131e")
const C_INT_CLIFF_FG := Color("#687899")
const C_CLIFF_BG := Color("#101521")
const C_CLIFF_FG := Color("#424e69")
const C_CABLE_BG := Color("#161b26")
const C_CABLE_FG := Color("#7484a3")
const C_RUST_FG := Color("#b86342")
const C_WALL_TOP_BG := Color("#9e5a3c")
const C_WALL_TOP_FG := Color("#f0e6d2")
const C_WALL_FRONT_BG := Color("#522c22")
const C_WALL_FRONT_FG := Color("#c97e5c")
const C_AMBER := Color("#f0b43c")
const C_CYAN := Color("#5ef2e6")
const C_MECH_GLYPH_LOW := Color("#5f7396")
const C_MECH_GLYPH_HIGH := Color("#7d94ba")

const MECH_GLYPHS := ["S'", "S''", "ω", "θ", "φ", "A", "g", "⊥", "↕", "≈", "≡", "Σ"]

## 上层高台（北卡皮察实验台 + 北悬桥 + 中段收束通道，高出下层 2 格 = 36px）
const UPPER_DECKS := [
	Rect2(360.0, 288.0, 880.0, 522.0),    # 北卡皮察巨型实验高台
	Rect2(720.0, -144.0, 160.0, 450.0),   # 北悬桥（由卡皮察倒立摆撑起，延伸出界）
	Rect2(684.0, 792.0, 232.0, 198.0),    # 中段收束高台通道（「非惯性系」必经区）
]

## 下层平台（南到达广场 + 南引桥 + 西侧半球支线悬桥）
const LOWER_DECKS := [
	Rect2(360.0, 990.0, 880.0, 612.0),    # 南广场
	Rect2(720.0, 1566.0, 160.0, 342.0),   # 南入口引桥（延伸出界）
	Rect2(-144.0, 1080.0, 520.0, 144.0),  # 西侧悬桥（通 lv1_side_hemi，延伸出界）
]

## 嵌入上下两阶交界处的 2 格（36px）等高石阶
const STAIR_RECT := Rect2(732.0, 990.0, 136.0, 36.0)

## 中央下沉卡皮察激振井（360×252px，对标 lv1_rotary 中心井体量！）
const PIT_RECT := Rect2(620.0, 360.0, 360.0, 252.0)

## 3/4 竖立砖墙挡板（中段双侧防绕过 + 南广场双侧节奏挡墙）
const WALL_RECTS := [
	Rect2(360.0, 792.0, 324.0, 54.0),     # 中段西侧收束砖墙
	Rect2(916.0, 792.0, 324.0, 54.0),     # 中段东侧收束砖墙
	Rect2(504.0, 1260.0, 48.0, 144.0),    # 南广场西侧防风柱墙
	Rect2(1048.0, 1260.0, 48.0, 144.0),   # 南广场东侧防风柱墙
]
const WALL_H := 36.0

## 地面重型电缆槽（连接两侧飞轮踏板与中央卡皮察激振井）
const CABLE_RECTS := [
	Rect2(516.0, 486.0, 108.0, 18.0),
	Rect2(976.0, 486.0, 108.0, 18.0),
	Rect2(792.0, 612.0, 18.0, 54.0),
]

## 4 座工业高频卡皮察立柱（重型铸铁底座 + 高频微颤立杆）
const MINI_RODS := [
	Vector2(456.0, 1140.0),
	Vector2(1144.0, 1140.0),
	Vector2(456.0, 420.0),
	Vector2(1144.0, 420.0),
]

const LAMPS := [
	Vector2(660.0, 1510.0),
	Vector2(940.0, 1510.0),
	Vector2(540.0, 680.0),
	Vector2(1060.0, 680.0),
	Vector2(640.0, 324.0),
	Vector2(960.0, 324.0),
]

var _fg_cells: Array = []
var _abyss_cells: Array = []
var _occluder: Lv1WallOccluder = null
var _mini_tex: Texture2D = null
var _time: float = 0.0

func _ready() -> void:
	z_index = -5
	_occluder = Lv1WallOccluder.new()
	_occluder.name = "WallOccluder"
	add_child(_occluder)
	if ResourceLoader.exists("res://art/mini_kapitza.svg"):
		_mini_tex = load("res://art/mini_kapitza.svg") as Texture2D
	_bake_grid()
	_build_cell_colliders()
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _in_upper(pt: Vector2) -> bool:
	if PIT_RECT.has_point(pt):
		return false
	for rv in UPPER_DECKS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _in_lower(pt: Vector2) -> bool:
	for rv in LOWER_DECKS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _in_deck(pt: Vector2) -> bool:
	return _in_upper(pt) or _in_lower(pt)

static func _in_wall_base(pt: Vector2) -> bool:
	for rv in WALL_RECTS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _in_cable(pt: Vector2) -> bool:
	for rv in CABLE_RECTS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

## 自动按 12×18 字符格生成贴合外周、内部崖面、砖墙底座与中心激振井的精准矩形碰撞箱
func _build_cell_colliders() -> void:
	var holder := get_node_or_null("AutoCellColliders")
	if holder != null:
		holder.queue_free()
	holder = Node2D.new()
	holder.name = "AutoCellColliders"
	add_child(holder)

	var c_start := -2
	var c_end := 135
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var run_c0 := -9999
		for c in range(c_start, c_end + 1):
			var wx := (float(c) + 0.5) * CELL_W
			var pt := Vector2(wx, wy)
			var solid := false
			if c < c_end:
				var walk := _in_deck(pt) and not _in_wall_base(pt)
				if not walk:
					var touches_walk := false
					for dr in [-1, 0, 1]:
						for dc in [-1, 0, 1]:
							if dr == 0 and dc == 0:
								continue
							var np := pt + Vector2(float(dc) * CELL_W, float(dr) * CELL_H)
							if _in_deck(np) and not _in_wall_base(np):
								touches_walk = true
								break
						if touches_walk:
							break
					solid = touches_walk
				else:
					# 外缘南沿路缘石唇（排除嵌入石阶）：纳入碰撞箱防踩空
					if not _in_deck(pt + Vector2(0.0, CELL_H)) and not PIT_RECT.has_point(pt + Vector2(0.0, CELL_H)):
						solid = true
					# 上下阶交界内部石崖（非楼梯段）作为不可直接跳下/爬上的高差崖墙
					if _in_lower(pt) and not STAIR_RECT.has_point(pt):
						if _in_upper(pt + Vector2(0.0, -CELL_H)) or _in_upper(pt + Vector2(0.0, -CELL_H * 2.0)):
							solid = true
			if solid and run_c0 == -9999:
				run_c0 = c
			elif not solid and run_c0 != -9999:
				var cnt := c - run_c0
				var sr := StaticRect.new()
				sr.size = Vector2(float(cnt) * CELL_W, CELL_H)
				sr.position = Vector2((float(run_c0) + float(cnt) * 0.5) * CELL_W, wy)
				holder.add_child(sr)
				run_c0 = -9999

func _bake_grid() -> void:
	_fg_cells.clear()
	_abyss_cells.clear()
	var wall_groups_map: Dictionary = {}

	# 1) 烘焙深渊中 3 层向内收缩的 12×18 倒置尖塔字符桁架（彻底替代 1.5px 细线框！）
	var abyss_tiers := [
		{"rect": Rect2(144.0, 144.0, 1312.0, 1512.0), "bg": Color("#0c111d"), "fg": Color("#24304a"), "thick": 24.0},
		{"rect": Rect2(240.0, 216.0, 1120.0, 1368.0), "bg": Color("#0e1524"), "fg": Color("#2f3f61"), "thick": 24.0},
		{"rect": Rect2(312.0, 252.0, 976.0, 1296.0), "bg": Color("#111a2b"), "fg": Color("#3c4f78"), "thick": 18.0},
	]
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)

			# 严格 3/4 墙体双侧几何：top_r 长度 = 底座纵深 wr.size.y（向北伸出 WALL_H），front_r 高度 = WALL_H（36px = 2 行）
			var hit_wall_idx := -1
			var is_wall_top := false
			var is_top_edge := false
			for wi in range(WALL_RECTS.size()):
				var wr: Rect2 = WALL_RECTS[wi]
				var top_r := Rect2(wr.position.x, wr.position.y - WALL_H, wr.size.x, wr.size.y)
				var front_r := Rect2(wr.position.x, wr.end.y - WALL_H, wr.size.x, WALL_H)
				if top_r.has_point(pt):
					hit_wall_idx = wi
					is_wall_top = true
					is_top_edge = (wy < top_r.position.y + CELL_H or wy >= top_r.end.y - CELL_H)
					break
				elif front_r.has_point(pt):
					hit_wall_idx = wi
					is_wall_top = false
					break
			if hit_wall_idx >= 0:
				var bg := C_WALL_TOP_BG if is_wall_top else C_WALL_FRONT_BG
				var fg := C_WALL_TOP_FG if is_wall_top else C_WALL_FRONT_FG
				var ch := ("▀" if is_top_edge else ("▒" if (h % 3 == 0) else "·")) if is_wall_top else ("▓" if (h % 3 == 0) else "▒")
				_fg_cells.append([Vector2(px, py), ch, fg, bg])
				var wr_hit: Rect2 = WALL_RECTS[hit_wall_idx]
				var sy := wr_hit.position.y
				if not wall_groups_map.has(hit_wall_idx):
					wall_groups_map[hit_wall_idx] = {"sort_y": sy, "cells": []}
				(wall_groups_map[hit_wall_idx]["cells"] as Array).append({"x": px, "y": py, "ch": ch, "fg": fg, "bg": bg})
				continue

			# 激振井区交由 InvertedLandmark 精绘，仅在井缘外侧留出厚重路缘石
			if PIT_RECT.has_point(pt):
				continue

			var up := _in_upper(pt)
			var lo := _in_lower(pt)
			if up or lo:
				# 内部两阶高差石崖立面（2 格 = 36px，非楼梯段）+ 贴墙根阴影
				var is_int_cliff_1 := lo and not STAIR_RECT.has_point(pt) and _in_upper(pt + Vector2(0.0, -CELL_H))
				var is_int_cliff_2 := lo and not STAIR_RECT.has_point(pt) and not is_int_cliff_1 and _in_upper(pt + Vector2(0.0, -CELL_H * 2.0))
				var is_int_shadow := lo and not STAIR_RECT.has_point(pt) and not is_int_cliff_1 and not is_int_cliff_2 and _in_upper(pt + Vector2(0.0, -CELL_H * 3.0))

				if is_int_cliff_1 or is_int_cliff_2:
					var cbg := C_INT_CLIFF_BG if is_int_cliff_1 else C_INT_CLIFF_BASE_BG
					var cfg := C_RUST_FG.darkened(0.25) if (h % 8 == 0) else C_INT_CLIFF_FG
					var cch := "▓" if is_int_cliff_1 else ("│" if (c % 2 == 0) else "▒")
					_fg_cells.append([Vector2(px, py), cch, cfg, cbg])
					continue

				# 嵌入石阶
				if STAIR_RECT.has_point(pt):
					var sbg := Color("#465573") if (r % 2 == 0) else Color("#354259")
					var sfg := C_CURB_FG
					_fg_cells.append([Vector2(px, py), "═", sfg, sbg])
					continue

				# 重型地面电缆槽
				if _in_cable(pt):
					var ch_cab := "═" if (c % 3 != 0) else "┼"
					_fg_cells.append([Vector2(px, py), ch_cab, C_CABLE_FG, C_CABLE_BG])
					continue

				var on_walk := (
					(wx >= 744.0 and wx <= 856.0)
					or (wy >= 1110.0 and wy <= 1194.0 and wx <= 856.0)
					or (up and wy >= 630.0 and wy <= 702.0 and wx >= 500.0 and wx <= 1100.0)
					or (up and (wx >= 504.0 and wx <= 588.0 or wx >= 1012.0 and wx <= 1096.0) and wy >= 340.0 and wy <= 702.0)
				)
				var bg := (C_HIGH_WALK_BG if up else C_LOW_WALK_BG) if on_walk else (C_HIGH_CONCRETE_BG if up else C_LOW_CONCRETE_BG)
				var fg := (C_HIGH_WALK_FG if up else C_LOW_WALK_FG) if on_walk else (C_HIGH_CONCRETE_FG if up else C_LOW_CONCRETE_FG)
				var ch := " "
				if on_walk:
					if _h2(c / 3, r) % 21 == 0 and (h % 2 == 0):
						ch = MECH_GLYPHS[_h2(c / 3, r * 3 + 7) % MECH_GLYPHS.size()]
						fg = (C_MECH_GLYPH_HIGH if up else C_MECH_GLYPH_LOW)
					else:
						var wp := ["·", " ", " ", ".", "∙", " ", ","]
						ch = wp[h % wp.size()]
				else:
					# 4×2 混凝土地砖分块 + 锈斑 + 刻痕符号
					var seg_h := _h2(c / 4, r / 2)
					if seg_h % 5 == 0:
						bg = bg.lightened(0.05)
					elif seg_h % 5 == 1:
						bg = bg.darkened(0.06)
					if h % 11 == 0:
						ch = "▒"
						fg = C_RUST_FG.darkened(0.24) if (h % 33 == 0) else fg.darkened(0.10)
					elif h % 19 == 0:
						ch = MECH_GLYPHS[h % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH_HIGH if up else C_MECH_GLYPH_LOW
					else:
						var cp := [" ", "·", ".", " ", " ", ","]
						ch = cp[h % cp.size()]

				# 外缘与激振井缘路缘石
				var dn := _in_deck(pt + Vector2(0.0, -CELL_H))
				var ds := _in_deck(pt + Vector2(0.0, CELL_H))
				var dw := _in_deck(pt + Vector2(-CELL_W, 0.0))
				var de := _in_deck(pt + Vector2(CELL_W, 0.0))
				if not ds and not STAIR_RECT.has_point(pt + Vector2(0.0, CELL_H)):
					bg = C_CURB_BG
					fg = C_RUST_FG if (h % 6 == 0) else C_CURB_FG
					ch = "▀" if (h % 4 != 0) else "▒"
				elif not dn:
					bg = C_CURB_BG.darkened(0.12)
					fg = C_CURB_FG.darkened(0.18)
					ch = "─" if (h % 5 != 0) else "┬"
				elif not dw or not de:
					bg = C_CURB_BG.darkened(0.06)
					fg = C_CURB_FG.darkened(0.12)
					ch = "▌" if not dw else "▐"

				# 贴内部崖面墙根阴影 + 贴砖墙根部阴影
				if is_int_shadow or _in_wall_base(pt + Vector2(0.0, -CELL_H)):
					bg = bg.darkened(0.32)

				# 暖灯离散阶跃光照
				var glow := 0.0
				for lp in LAMPS:
					var dist := pt.distance_to(lp)
					if dist < 135.0:
						glow = maxf(glow, 1.0 - dist / 135.0)
				if glow > 0.0:
					var band := floorf(glow * 3.0) / 3.0
					bg = bg.lerp(Color("#6b5839"), band * 0.38)
					fg = fg.lerp(C_AMBER, band * 0.32)
				_fg_cells.append([Vector2(px, py), ch, fg, bg])
			else:
				# 平台外缘南向 2 行悬崖立面
				var n1 := _in_deck(pt + Vector2(0.0, -CELL_H))
				var n2 := _in_deck(pt + Vector2(0.0, -CELL_H * 2.0))
				if n1 or n2:
					var bg := C_CLIFF_BG.lightened(0.05) if n1 else C_CLIFF_BG
					var fg := C_RUST_FG.darkened(0.28) if (h % 9 == 0) else C_CLIFF_FG
					var ch := "│" if (c % 2 == 0) else " "
					if n1 and (c % 5 == 0):
						ch = "┼"
					_fg_cells.append([Vector2(px, py), ch, fg, bg])
				else:
					# 倒置尖塔 3 阶深渊字符桁架框
					for td in abyss_tiers:
						var tr: Rect2 = td["rect"]
						var thk: float = float(td["thick"])
						var inner := tr.grow(-thk)
						if tr.has_point(pt) and not inner.has_point(pt):
							var ach := "┼" if (c % 6 == 0 and r % 4 == 0) else ("═" if (wy < inner.position.y or wy > inner.end.y) else "│")
							_abyss_cells.append([Vector2(px, py), ach, td["fg"], td["bg"]])
							break

	if _occluder != null:
		var groups: Array = []
		for k in wall_groups_map.keys():
			groups.append(wall_groups_map[k])
		_occluder.wall_groups = groups

func _process(delta: float) -> void:
	_time += minf(delta, 0.05)
	queue_redraw()

func _draw() -> void:
	var f := NpcVisual._font()
	# 1) 倒置尖塔深渊字符桁架层
	for cell in _abyss_cells:
		var pos: Vector2 = cell[0]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), cell[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])

	# 2) 地表与建筑字符格
	for cell in _fg_cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])

	# 3) 4 座简约 SVG 高频卡皮察小立柱（整体随高频节拍轻微竖向颤动）
	for mp in MINI_RODS:
		var bp: Vector2 = mp
		var vib := roundf(sin(_time * 28.0 + bp.x * 0.03) * 2.0)
		if _mini_tex != null:
			draw_texture_rect(_mini_tex, Rect2(bp + Vector2(-24.0, -76.0 + vib), Vector2(48.0, 88.0)), false)

	# 4) 北方悬桥断口：未倒立稳定时呈现清晰的深渊断崖（北侧 1 行路缘石 + 1 行石崖立面 + 深黑虚空），
	#    细杆倒立稳定后，实心青光钢桥面板铺满缺口！
	var lm := get_parent().get_node_or_null("InvertedLandmark") if get_parent() != null else null
	var open_now: bool = bool(lm.call("is_inverted_stable")) if lm != null else false
	var gap_rect := Rect2(720.0, 234.0, 160.0, 54.0)
	if not open_now:
		draw_rect(gap_rect, Color("#070b14"), true)
		# 北桥端南沿路缘石 + 1 行悬崖立面（直观表达「这里断开了、下面是深渊」）
		for c in range(13):
			var px := 722.0 + float(c) * 12.0
			draw_rect(Rect2(px, 216.0, 12.5, 18.0), C_CURB_BG, true)
			draw_string(f, Vector2(px, 231.0), "▀" if (c % 4 != 0) else "▒", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_CURB_FG)
			draw_rect(Rect2(px, 234.0, 12.5, 18.0), C_CLIFF_BG, true)
			draw_string(f, Vector2(px, 249.0), "│" if (c % 2 == 0) else " ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_CLIFF_FG)
		# 断口南缘收口线
		for c in range(13):
			var px := 722.0 + float(c) * 12.0
			draw_rect(Rect2(px, 288.0, 12.5, 18.0), C_CURB_BG.darkened(0.12), true)
			draw_string(f, Vector2(px, 303.0), "─", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_CURB_FG.darkened(0.18))
	else:
		draw_rect(gap_rect, Color("#244959"), true)
		for r in range(3):
			var py := 234.0 + float(r) * 18.0
			for c in range(13):
				var px := 722.0 + float(c) * 12.0
				draw_string(f, Vector2(px, py + 15.0), "═" if (c % 3 != 0) else "┼", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_CYAN)
		draw_rect(gap_rect, C_CYAN, false, 2.0)
