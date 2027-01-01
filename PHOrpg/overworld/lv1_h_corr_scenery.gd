class_name Lv1HCorrScenery
extends Node2D
## 第 1 关《惯性牢笼》隐藏线 · 相空间折廊（z_index = -5，实心流形室内暗廊标杆）。
## - 南侧入（接 lv1_h_virtual 朝南出口）-> 折向西 -> 折向北纵穿 -> 折向西出（通 lv1_h_wing）；
## - 南段北墙嵌有一扇唯一暖木「质心」商店门（与冷紫银暗廊形成强烈冷暖反差，按 lv1_route=="hidden" 严格单门防串线）；
## - 实心暗紫岩体中浮现巨型 (q, p) 闭合相轨等能椭圆，延续 5 行高北墙 + 2 列厚侧墙 + 1 行南切边规范。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -4
const COL_MAX := 138
const ROW_MIN := 0
const ROW_MAX := 58

const C_ROCK_BG := Color("#0c0917")
const C_ROCK_BG_ALT := Color("#110d21")
const C_ROCK_FG := Color("#211a3b")
const C_ORBIT_FG := Color("#3d306b")

const C_NWALL_TRIM_BG := Color("#6b4c94")
const C_NWALL_TRIM_FG := Color("#efe8ff")
const C_NWALL_BODY_BG := Color("#3b2257")
const C_NWALL_BODY_ALT := Color("#472a69")
const C_NWALL_BODY_FG := Color("#8a64b8")
const C_NWALL_BASE_BG := Color("#1f1230")
const C_SOUTH_CUT_BG := Color("#191329")
const C_SOUTH_CUT_FG := Color("#66578f")

const C_FLOOR_HIGH_BG := Color("#5b5c78")
const C_FLOOR_HIGH_FG := Color("#9699b5")
const C_FLOOR_LOW_BG := Color("#494a63")
const C_FLOOR_LOW_FG := Color("#8184a1")

const C_WOOD_BG := Color("#7d522a")
const C_WOOD_FG := Color("#ffd678")
const C_SILVER := Color("#f2eeff")
const C_ORTHO := Color("#7d78a6")

const PHASE_GLYPHS := ["q", "p", "H", "E", "δ", "≈", "≡", "○"]

## 相空间折廊：南入 -> 西折 -> 北上（高阶）-> 西出
const HIGH_RECTS := [
	Rect2(-48.0, 234.0, 1188.0, 144.0),   # 北段高层：西出延伸出界（通 lv1_h_wing）
]
const LOW_RECTS := [
	Rect2(360.0, 648.0, 984.0, 144.0),    # 南段低层：东西横廊（北墙嵌「质心」暖木门）
	Rect2(1200.0, 774.0, 144.0, 240.0),   # 东南入口竖廊（接 lv1_h_virtual 南出）
]
const STAIR_RECT := Rect2(360.0, 360.0, 144.0, 306.0)  # 西侧竖向石阶（连接南低层与北高层）

## 南段北墙中央嵌入式「质心」暖木门（x ∈ [720, 848], y ∈ [576, 648]）
const SHOP_DOOR_RECT := Rect2(720.0, 576.0, 128.0, 72.0)

const SCONCES := [
	Vector2(240.0, 234.0),
	Vector2(680.0, 234.0),
	Vector2(1020.0, 234.0),
	Vector2(560.0, 648.0),
	Vector2(1040.0, 648.0),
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
	for rv in HIGH_RECTS:
		if (rv as Rect2).has_point(pt):
			return 2
	for rv in LOW_RECTS:
		if (rv as Rect2).has_point(pt):
			return 1
	if STAIR_RECT.has_point(pt):
		return 3
	return 0

static func _in_walk(pt: Vector2) -> bool:
	return _tier_of(pt) > 0

## 3D 墙体底座（严格对应 Blender 正交 3/4 建模：北墙 1 行厚 + 东西侧墙 2 列厚，绝不建前墙！）
static func _is_wall_foot(pt: Vector2) -> bool:
	if _in_walk(pt):
		return false
	# 北墙底座（紧邻地板北侧 1 行）
	if _in_walk(pt + Vector2(0.0, CELL_H)):
		return true
	# 东西侧墙底座（紧邻地板或北墙底座左右各 2 列）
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
	var c_end := 136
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
	var orbit_c := Vector2(800.0, 504.0)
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
				var bg := C_FLOOR_HIGH_BG if tier == 2 else C_FLOOR_LOW_BG
				var fg := C_FLOOR_HIGH_FG if tier == 2 else C_FLOOR_LOW_FG
				var ch := " "
				if tier == 3:
					bg = C_FLOOR_LOW_BG.lightened(0.08) if (r % 2 == 0) else C_FLOOR_LOW_BG.darkened(0.08)
					fg = C_SILVER.darkened(0.22) if (r % 2 == 0) else C_FLOOR_LOW_FG.darkened(0.25)
					ch = "═"
				else:
					var seg_h := _h2(c / 4, r / 2)
					if seg_h % 5 == 0:
						bg = bg.lightened(0.04)
					elif seg_h % 5 == 1:
						bg = bg.darkened(0.05)
					if h % 23 == 0:
						ch = PHASE_GLYPHS[h % PHASE_GLYPHS.size()]
						fg = C_ORTHO
					else:
						var fp := ["·", " ", " ", ".", " ", "∙", " "]
						ch = fp[h % fp.size()]
					if not _in_walk(pt + Vector2(0.0, -CELL_H)):
						bg = bg.darkened(0.26)
				# 西侧墙投下的 1 列阴影（涵盖石阶左侧！）
				if not _in_walk(pt + Vector2(-CELL_W, 0.0)):
					bg = bg.darkened(0.24)
				# 商店门前 1 行暖石门槛 + 暖光溢出
				if wx >= 720.0 and wx <= 848.0 and wy >= 648.0 and wy < 666.0:
					bg = Color("#595044")
					fg = C_WOOD_FG
					ch = "═"
				var shop_dist := pt.distance_to(Vector2(784.0, 648.0))
				if shop_dist < 140.0:
					var sb := floorf((1.0 - shop_dist / 140.0) * 3.0) / 3.0
					bg = bg.lerp(Color("#7a5c32"), sb * 0.45)
					fg = fg.lerp(C_WOOD_FG, sb * 0.35)
				else:
					var glow := 0.0
					for sp in SCONCES:
						var dist := pt.distance_to(sp)
						if dist < 130.0:
							glow = maxf(glow, 1.0 - dist / 130.0)
					if glow > 0.0:
						var band := floorf(glow * 3.0) / 3.0
						bg = bg.lerp(Color("#5d5485"), band * 0.38)
						fg = fg.lerp(C_SILVER, band * 0.32)
				_cells.append([Vector2(px, py), ch, fg, bg])
			else:
				# 嵌在南段北墙中的唯一暖木「质心」商店门（冷紫暗廊中的一抹暖光！）
				if SHOP_DOOR_RECT.has_point(pt):
					var is_post := (wx < SHOP_DOOR_RECT.position.x + 14.0 or wx > SHOP_DOOR_RECT.end.x - 14.0)
					var is_lintel := (wy < SHOP_DOOR_RECT.position.y + CELL_H)
					if is_post:
						_cells.append([Vector2(px, py), "║", C_WOOD_FG, C_WOOD_BG.darkened(0.32)])
					elif is_lintel:
						_cells.append([Vector2(px, py), "═" if (c % 2 == 0) else "╬", C_WOOD_FG, Color("#52351a")])
					else:
						var dch := "│" if (c == 65) else ("◉" if (wy >= 612.0 and wy < 630.0 and (c == 64 or c == 66)) else "▒")
						_cells.append([Vector2(px, py), dch, C_WOOD_FG if dch == "◉" else Color("#4a2d14"), C_WOOD_BG])
					continue

				# 严格按 Blender 正交 3/4 投影公式（墙高 H = 4 行 = 72px）：
				# 1) 顶面（黄）：_is_wall_foot(pt + (0, +4*CELL_H))
				# 2) 朝南竖直立面（红，含北墙立面 + 东西侧墙南端立面，底边与地板底边严丝合缝齐平！）：
				#    存在 k ∈ [0, 3] 使 _is_wall_foot(pt + (0, +k*CELL_H)) 为真（且不处于顶面）
				# 3) 地板南沿：仅 1 行极薄 cutaway 切边，绝不向下垂挂多余悬崖！
				var is_top := _is_wall_foot(pt + Vector2(0.0, CELL_H * 4.0))
				var face_row := -1  # 0=底行(踢脚线) .. 3=顶行(檐下)，北墙与东西侧墙南端立面完全一致！
				if not is_top:
					if _is_wall_foot(pt):
						# 东西侧墙南端立面：向下数距底端还有几行
						face_row = 0
						for dk in range(1, 4):
							if _is_wall_foot(pt + Vector2(0.0, CELL_H * float(dk))):
								face_row = dk
							else:
								break
					else:
						# 北墙正面：向下数距底座还有几行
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
					# 实心岩体中浮现巨型 (q, p) 闭合相轨等能椭圆
					var dv := pt - orbit_c
					var ed := Vector2(dv.x / 1.55, dv.y).length()
					var on_ring := (absf(fposmod(ed, 110.0) - 55.0) < 9.0)
					var on_axis := (absf(dv.x) < 6.0 or absf(dv.y) < 9.0)
					var rbg := C_ROCK_BG_ALT if (_h2(c / 5, r / 3) % 3 == 0) else C_ROCK_BG
					var rfg := C_ORBIT_FG if (on_ring or on_axis) else C_ROCK_FG
					var rch := "░" if on_ring else ("─" if absf(dv.y) < 9.0 else ("│" if absf(dv.x) < 6.0 else ("·" if (h % 21 == 0) else " ")))
					_cells.append([Vector2(px, py), rch, rfg, rbg])

func _draw() -> void:
	var f := NpcVisual._font()
	for cell in _cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])
