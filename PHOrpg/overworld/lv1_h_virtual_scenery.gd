class_name Lv1HVirtualScenery
extends Node2D
## 第 1 关《惯性牢笼》隐藏线 · 虚功走廊（z_index = -5，完全非浮岛 · 实心流形挖凿室内暗廊基准）。
## 室内 Top-Down 严格绘制规范：
##   1) 绝不画浮岛与深渊：整屏不可行走区为无限延展的深墨紫实心「约束岩/流形体」，表面带克制等高线与 (δq, N) 刻痕；
##   2) 绝不画前墙（南墙立面）：南沿仅留 1 格极薄切边（cutaway lip）直接接入深墨紫实心岩，绝不遮挡角色；
##   3) 北墙画完整 3 行（54px）竖直雕刻内壁 + 顶缘亮银切线 + 贴墙根 1 行硬阴影；
##   4) 前低后高三阶发夹折返：北段（高层 +16%）-> 东阶梯 -> 中段（中层 +8%，图 14 横穿锚点）-> 西阶梯 -> 南段（低层基准）-> 门前 90° 朝南出 ↓；
##      平行道之间为实心岩壁（上道南切边 + 实心岩体 + 下道 3 行北墙立面），层次分明且零穿帮！

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -4
const COL_MAX := 166
const ROW_MIN := 0
const ROW_MAX := 80

## 实心墨紫约束岩（最暗底色，彻底压沉以衬托高墙与明亮石板路）
const C_ROCK_BG := Color("#0c0917")
const C_ROCK_BG_ALT := Color("#110d21")
const C_ROCK_FG := Color("#211a3b")
const C_ROCK_CONTOUR := Color("#302554")

## 北墙 5 行（90px）高耸雕刻内壁：高饱和深梅紫砖石（与冷银灰地面形成强烈色相 + 明度反差！）
const C_NWALL_TRIM_BG := Color("#6b4c94")   # 顶缘亮紫银压顶
const C_NWALL_TRIM_FG := Color("#efe8ff")
const C_NWALL_BODY_BG := Color("#3b2257")   # 墙身主色（浓郁梅紫石砖）
const C_NWALL_BODY_ALT := Color("#472a69")  # 墙身砖缝/壁柱高光
const C_NWALL_BODY_FG := Color("#8a64b8")
const C_NWALL_BASE_BG := Color("#1f1230")   # 墙脚暗踢脚线

## 东西侧墙薄切边 & 南沿 cutaway 切边（绝不画前墙立面！）
const C_SIDE_TRIM_BG := Color("#352652")
const C_SIDE_TRIM_FG := Color("#b7a6de")
const C_SOUTH_CUT_BG := Color("#191329")
const C_SOUTH_CUT_FG := Color("#66578f")

## 前低后高三阶地板色：中性偏亮的冷银灰石板（与浓郁梅紫北墙 0.05 秒彻底分离！）
const C_FLOOR_T3_BG := Color("#61627d")  # 北段（高层 +16%）
const C_FLOOR_T3_FG := Color("#9ea1bd")
const C_FLOOR_T2_BG := Color("#53546e")  # 中段（中层 +8%）
const C_FLOOR_T2_FG := Color("#8d90ab")
const C_FLOOR_T1_BG := Color("#464760")  # 南段（低层 基准）
const C_FLOOR_T1_FG := Color("#7d809c")

const C_SILVER := Color("#f2eeff")
const C_VIOLET := Color("#b494ff")
const C_ORTHO := Color("#7d78a6")

const ANALYTIC_GLYPHS := ["δ", "⊥", "q", "r", "L", "N", "≡", "≈", "∫"]

## 三阶发夹折返可行走暗廊（为 5 行 90px 高北墙留足平行道间实心岩壁！）
const TIER3_RECTS := [
	Rect2(-48.0, 234.0, 1708.0, 144.0),   # 北段（高层）：西入延伸出界至东折返头
]
const TIER2_RECTS := [
	Rect2(312.0, 648.0, 1348.0, 144.0),   # 中段（中层）：自东向西折返（图 14 横穿锚点）
]
const TIER1_RECTS := [
	Rect2(312.0, 1062.0, 1180.0, 144.0),  # 南段（低层）：自西向东折返
	Rect2(1348.0, 1188.0, 144.0, 280.0),  # 东端门前 90° 朝南出口廊道 ↓（延伸出屏底）
	Rect2(108.0, 1098.0, 216.0, 108.0),   # 西南孤立等高线暗龛（底边与南段走廊 y=1206 齐平，消除阶梯凸角）
]

## 连接前后阶梯的竖向阶梯井（东阶梯 T3->T2，西阶梯 T2->T1）
const STAIR_WELLS := [
	Rect2(1516.0, 360.0, 144.0, 306.0),   # 东阶梯井（下至中层）
	Rect2(312.0, 774.0, 144.0, 306.0),    # 西阶梯井（下至低层）
]

## 北墙嵌壁冷银微光壁灯（克制柔和，无工业暖黄）
const SCONCES := [
	Vector2(240.0, 234.0),
	Vector2(720.0, 234.0),
	Vector2(1240.0, 234.0),
	Vector2(1280.0, 648.0),
	Vector2(760.0, 648.0),
	Vector2(560.0, 1062.0),
	Vector2(1080.0, 1062.0),
]

var _cells: Array = []

func _ready() -> void:
	z_index = -5
	_bake_grid()
	_build_cell_colliders()
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _tier_of(pt: Vector2) -> int:
	for rv in TIER3_RECTS:
		if (rv as Rect2).has_point(pt):
			return 3
	for rv in TIER2_RECTS:
		if (rv as Rect2).has_point(pt):
			return 2
	for rv in TIER1_RECTS:
		if (rv as Rect2).has_point(pt):
			return 1
	for rv in STAIR_WELLS:
		if (rv as Rect2).has_point(pt):
			return 4  # 阶梯井
	return 0

static func _in_walk(pt: Vector2) -> bool:
	return _tier_of(pt) > 0

static func _is_wall_foot(pt: Vector2) -> bool:
	if _in_walk(pt):
		return false
	if _in_walk(pt + Vector2(0.0, CELL_H)):
		return true
	for dc in [-2, -1, 1, 2]:
		var np := pt + Vector2(float(dc) * CELL_W, 0.0)
		if _in_walk(np) or _in_walk(np + Vector2(0.0, CELL_H)):
			return true
	return false

func _build_cell_colliders() -> void:
	var holder := get_node_or_null("AutoCellColliders")
	if holder != null:
		holder.queue_free()
	holder = Node2D.new()
	holder.name = "AutoCellColliders"
	add_child(holder)

	var c_start := -2
	var c_end := 162
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var run_c0 := -9999
		for c in range(c_start, c_end + 1):
			var wx := (float(c) + 0.5) * CELL_W
			var pt := Vector2(wx, wy)
			var solid := false
			if c < c_end:
				if not _in_walk(pt):
					var touches := false
					for dr in [-1, 0, 1]:
						for dc in [-1, 0, 1]:
							if dr == 0 and dc == 0:
								continue
							if _in_walk(pt + Vector2(float(dc) * CELL_W, float(dr) * CELL_H)):
								touches = true
								break
						if touches:
							break
					solid = touches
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
	_cells.clear()
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)
			var tier := _tier_of(pt)

			if tier > 0:
				# 可行走暗廊地板（按前低后高分阶提亮）
				var bg := C_FLOOR_T1_BG
				var fg := C_FLOOR_T1_FG
				var ch := " "
				if tier == 3:
					bg = C_FLOOR_T3_BG
					fg = C_FLOOR_T3_FG
				elif tier == 2:
					bg = C_FLOOR_T2_BG
					fg = C_FLOOR_T2_FG
				elif tier == 4:
					# 竖向石阶（逐行明暗踏面/踢面 + 左侧墙投影）
					bg = C_FLOOR_T2_BG.lightened(0.06) if (r % 2 == 0) else C_FLOOR_T1_BG.darkened(0.08)
					fg = C_SILVER.darkened(0.22) if (r % 2 == 0) else C_FLOOR_T1_FG.darkened(0.25)
					ch = "═"

				if tier != 4:
					var seg_h := _h2(c / 4, r / 2)
					if seg_h % 5 == 0:
						bg = bg.lightened(0.04)
					elif seg_h % 5 == 1:
						bg = bg.darkened(0.05)
					# 廊道边沿正交法向虚功刻痕（N ⊥ δr：垂直于走廊的淡紫短线）
					var near_n := not _in_walk(pt + Vector2(0.0, -CELL_H))
					var near_s := not _in_walk(pt + Vector2(0.0, CELL_H))
					if (near_n or near_s) and (c % 5 == 0):
						ch = "⊥"
						fg = C_ORTHO
					elif h % 23 == 0:
						ch = ANALYTIC_GLYPHS[h % ANALYTIC_GLYPHS.size()]
						fg = C_ORTHO.darkened(0.15)
					else:
						var fp := ["·", " ", " ", ".", " ", "∙", " "]
						ch = fp[h % fp.size()]

					# 贴北墙根部 1 行硬阴影（立体室内感关键！）
					if near_n:
						bg = bg.darkened(0.26)

				# 西墙根 1 列投影（含石阶左侧同步投下阴影，立体感贯通！）
				var dw := _in_walk(pt + Vector2(-CELL_W, 0.0))
				if not dw:
					bg = bg.darkened(0.24)

				# 北墙冷银微光壁灯离散光晕
				var glow := 0.0
				for sp in SCONCES:
					var dist := pt.distance_to(sp)
					if dist < 130.0:
						glow = maxf(glow, 1.0 - dist / 130.0)
				if glow > 0.0:
					var band := floorf(glow * 3.0) / 3.0
					bg = bg.lerp(Color("#544b7a"), band * 0.42)
					fg = fg.lerp(C_SILVER, band * 0.35)

				_cells.append([Vector2(px, py), ch, fg, bg])
			else:
				# 严格按 Blender 正交 3/4 投影公式（墙高 H = 4 行 = 72px，无多余侧墙内面、侧墙南端立面与地板底边齐平）
				var is_top := _is_wall_foot(pt + Vector2(0.0, CELL_H * 4.0))
				var face_row := -1
				if not is_top:
					if _is_wall_foot(pt):
						face_row = 0
						for dk in range(1, 4):
							if _is_wall_foot(pt + Vector2(0.0, CELL_H * float(dk))):
								face_row = dk
							else:
								break
					else:
						for fk in range(1, 5):
							if _is_wall_foot(pt + Vector2(0.0, CELL_H * float(fk))):
								face_row = fk - 1
								break
				var n1 := _in_walk(pt + Vector2(0.0, -CELL_H))
				var is_pilaster := (c % 8 == 0)

				if is_top:
					var top_n := _is_wall_foot(pt + Vector2(0.0, CELL_H * 3.0))
					var tch := "▀" if not top_n else ("▒" if (h % 3 == 0) else "·")
					_cells.append([Vector2(px, py), tch, C_NWALL_TRIM_FG, C_NWALL_TRIM_BG])
				elif face_row == 0:
					_cells.append([Vector2(px, py), "║" if is_pilaster else ("▓" if (c % 3 == 0) else "─"), C_NWALL_BODY_FG.darkened(0.25), C_NWALL_BASE_BG])
				elif face_row == 1:
					var is_sconce := false
					for sp in SCONCES:
						if absf(wx - sp.x) < 10.0 and absf(wy - (sp.y - CELL_H * 1.5)) < 14.0:
							is_sconce = true
							break
					if is_sconce:
						_cells.append([Vector2(px, py), "◆", C_SILVER, Color("#60438a")])
					elif is_pilaster:
						_cells.append([Vector2(px, py), "║", C_NWALL_TRIM_FG.darkened(0.18), C_NWALL_BODY_ALT])
					else:
						_cells.append([Vector2(px, py), "▓" if (h % 3 == 0) else "▒", C_NWALL_BODY_FG, C_NWALL_BODY_BG])
				elif face_row == 2:
					_cells.append([Vector2(px, py), "║" if is_pilaster else ("═" if (c % 2 == 0) else "▓"), C_NWALL_TRIM_FG.darkened(0.15) if is_pilaster else C_NWALL_BODY_FG.lightened(0.08), C_NWALL_BODY_ALT if is_pilaster else C_NWALL_BODY_ALT.darkened(0.08)])
				elif face_row == 3:
					_cells.append([Vector2(px, py), "║" if is_pilaster else ("▒" if (h % 2 == 0) else "▓"), C_NWALL_BODY_FG if is_pilaster else C_NWALL_BODY_FG.darkened(0.18), C_NWALL_BODY_BG.darkened(0.18)])
				elif n1:
					_cells.append([Vector2(px, py), "─" if (c % 3 != 0) else "┬", C_SOUTH_CUT_FG, C_SOUTH_CUT_BG])
				else:
					var wave := sin(wx * 0.011 + wy * 0.017) + 0.5 * cos(wx * 0.007 - wy * 0.013)
					var on_contour := absf(fposmod(wave + 2.0, 0.55) - 0.275) < 0.045
					var rbg := C_ROCK_BG_ALT if (_h2(c / 5, r / 3) % 3 == 0) else C_ROCK_BG
					var rfg := C_ROCK_CONTOUR if on_contour else C_ROCK_FG
					var rch := "░" if on_contour else ("·" if (h % 19 == 0) else " ")
					_cells.append([Vector2(px, py), rch, rfg, rbg])

func _draw() -> void:
	var f := NpcVisual._font()
	for cell in _cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])
