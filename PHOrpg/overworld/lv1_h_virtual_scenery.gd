class_name Lv1HVirtualScenery
extends Node2D
## 第 1 关《惯性牢笼》隐藏线 · 虚功走廊（z_index = -5，严格对齐草图 #13 + 地图内部内嵌门洞）。
## - 西侧内嵌门洞入（锁 hidden 后合拢）-> 存档 -> a 告别 -> 东端「推演死胡同(草稿)」分支；
## - 三折发夹弯：北层 -> 东阶梯 -> 中层（虚功 δW）-> 西阶梯 -> 南主横道（拉格朗日量 L，图 14 横穿锚点）；
## - 南主横道最东端向北延伸入圆形孤台（CASIO fx-991CN X）；
## - 南主横道东偏中折向南（影子初闪）-> 地图内部南切面门阶（↓门前转 90° 南出 -> lv1_h_corr）。

const DoorHelper := preload("res://overworld/lv1_h_door_helper.gd")

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := 0
const COL_MAX := 160
const ROW_MIN := 0
const ROW_MAX := 76

const C_ROCK_BG := Color("#0c0917")
const C_ROCK_BG_ALT := Color("#110d21")
const C_ROCK_FG := Color("#211a3b")
const C_ROCK_CONTOUR := Color("#302554")

const C_NWALL_TRIM_BG := Color("#6b4c94")
const C_NWALL_TRIM_FG := Color("#efe8ff")
const C_NWALL_BODY_BG := Color("#3b2257")
const C_NWALL_BODY_ALT := Color("#472a69")
const C_NWALL_BODY_FG := Color("#8a64b8")
const C_NWALL_BASE_BG := Color("#1f1230")
const C_SOUTH_CUT_BG := Color("#191329")
const C_SOUTH_CUT_FG := Color("#66578f")

const C_FLOOR_T3_BG := Color("#61627d")
const C_FLOOR_T3_FG := Color("#9ea1bd")
const C_FLOOR_T2_BG := Color("#53546e")
const C_FLOOR_T2_FG := Color("#8d90ab")
const C_FLOOR_T1_BG := Color("#464760")
const C_FLOOR_T1_FG := Color("#7d809c")

const C_SILVER := Color("#f2eeff")
const C_ORTHO := Color("#7d78a6")
const ANALYTIC_GLYPHS := ["δ", "⊥", "q", "r", "L", "N", "≡", "≈", "∫"]

## 三阶发夹折返 + 东上圆形孤台（fx-991CN X）+ 地图内部门洞
const TIER3_RECTS := [
	Rect2(144.0, 180.0, 1008.0, 126.0),   # 北层主道（西内门 -> 存档 -> a告别 -> 东折返头）
	Rect2(1152.0, 180.0, 336.0, 108.0),   # 东北「推演死胡同(草稿)」
	Rect2(108.0, 216.0, 36.0, 72.0),      # 西墙内嵌入口门洞（不触屏边！）
]
const TIER2_RECTS := [
	Rect2(396.0, 486.0, 756.0, 126.0),    # 中层折返道（虚功 δW）
]
const TIER1_RECTS := [
	Rect2(396.0, 792.0, 1152.0, 126.0),   # 南层主横道（拉格朗日量 L · 图 14 横穿锚点）
	Rect2(1212.0, 900.0, 132.0, 288.0),   # 门前 90° 朝南短廊（影子初闪）
	Rect2(1236.0, 1188.0, 84.0, 36.0),    # 内部南门阶过渡区（不触屏底！）
	Rect2(1452.0, 486.0, 96.0, 324.0),    # 最东端向北通往 fx-991 圆形孤台细廊
	Rect2(1524.0, 432.0, 72.0, 90.0),     # 细廊接入圆台过渡口
]
const STAIR_WELLS := [
	Rect2(1020.0, 288.0, 132.0, 216.0),   # 东阶梯井（T3 -> T2）
	Rect2(396.0, 594.0, 132.0, 216.0),    # 西阶梯井（T2 -> T1）
]

## 东上圆形孤台（fx-991CN X，对齐草图 #13 粉红圆圈）
const FX_CENTER := Vector2(1668.0, 432.0)
const FX_RADIUS := 108.0
const FX_Y_SQUASH := 0.85

## 地图内部内嵌门洞矩形（绘制用）
const DOOR_WEST_IN := Rect2(108.0, 216.0, 36.0, 72.0)
const DOOR_SOUTH_OUT := Rect2(1236.0, 1188.0, 84.0, 54.0)

const SCONCES := [
	Vector2(288.0, 180.0),
	Vector2(684.0, 180.0),
	Vector2(1020.0, 180.0),
	Vector2(1332.0, 180.0),
	Vector2(900.0, 486.0),
	Vector2(576.0, 486.0),
	Vector2(684.0, 792.0),
	Vector2(1080.0, 792.0),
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

static func _in_fx_circle(pt: Vector2) -> bool:
	var dv := pt - FX_CENTER
	return Vector2(dv.x, dv.y / FX_Y_SQUASH).length() <= FX_RADIUS

static func _tier_of(pt: Vector2) -> int:
	if _in_fx_circle(pt):
		return 2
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
			return 4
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

	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var run_c0 := -9999
		for c in range(COL_MIN, COL_MAX + 1):
			var wx := (float(c) + 0.5) * CELL_W
			var pt := Vector2(wx, wy)
			var solid := false
			if c < COL_MAX and not _in_walk(pt):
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
					bg = C_FLOOR_T2_BG.darkened(0.14 if (r % 2 == 0) else 0.04)
					fg = C_SILVER * Color(1, 1, 1, 0.55)
					ch = "═" if (r % 2 == 0) else " "

				if tier != 4:
					if (c % 8 == 0 and r % 4 == 0):
						ch = "+"
						fg = C_ORTHO
					elif h % 19 == 0:
						ch = "·"
					elif h % 67 == 0:
						ch = ANALYTIC_GLYPHS[h % ANALYTIC_GLYPHS.size()]
						fg = fg.lightened(0.15)
					if h % 13 == 0:
						bg = bg.lightened(0.04)
					elif h % 17 == 0:
						bg = bg.darkened(0.04)

				if not _in_walk(pt + Vector2(0.0, -CELL_H)):
					bg = bg.darkened(0.28)
				elif not _in_walk(pt + Vector2(-CELL_W, 0.0)):
					bg = bg.darkened(0.16)
				_cells.append([Vector2(px, py), ch, fg, bg])
			else:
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
					var top_w := _is_wall_foot(pt + Vector2(-CELL_W, CELL_H * 4.0))
					var top_e := _is_wall_foot(pt + Vector2(CELL_W, CELL_H * 4.0))
					var ch_t := "·"
					if not top_n:
						ch_t = "▀"
					elif not top_w or not top_e:
						ch_t = "█"
					_cells.append([Vector2(px, py), ch_t, C_NWALL_TRIM_FG, C_NWALL_TRIM_BG])
				elif face_row == 0:
					var ch_b := "║" if is_pilaster else ("▓" if (c + r) % 4 == 0 else "─")
					_cells.append([Vector2(px, py), ch_b, C_NWALL_BODY_FG.darkened(0.25), C_NWALL_BASE_BG])
				elif face_row > 0:
					var bg_w := C_NWALL_BODY_ALT if (is_pilaster or ((c + face_row) % 5 == 0)) else C_NWALL_BODY_BG
					var ch_w := "║" if is_pilaster else ("▒" if (c + face_row) % 3 == 0 else ("░" if (c + face_row) % 2 == 0 else "─"))
					_cells.append([Vector2(px, py), ch_w, C_NWALL_BODY_FG, bg_w])
				elif n1:
					_cells.append([Vector2(px, py), "─" if c % 3 != 0 else "┬", C_SOUTH_CUT_FG, C_SOUTH_CUT_BG])
				else:
					var band := sin(wx * 0.011 + wy * 0.009) + 0.5 * cos(wx * 0.007 - wy * 0.013)
					if absf(band) < 0.075:
						_cells.append([Vector2(px, py), "·", C_ROCK_CONTOUR, C_ROCK_BG_ALT])
					elif h % 29 == 0:
						_cells.append([Vector2(px, py), "░", C_ROCK_FG, C_ROCK_BG])
					elif h % 53 == 0:
						_cells.append([Vector2(px, py), "·", C_ROCK_FG, C_ROCK_BG_ALT])

func _draw() -> void:
	draw_rect(Rect2(-120.0, -80.0, 2160.0, 1520.0), C_ROCK_BG, true)
	var font := ThemeDB.fallback_font
	for item in _cells:
		var pos: Vector2 = item[0]
		var ch: String = item[1]
		var fg: Color = item[2]
		var bg: Color = item[3]
		draw_rect(Rect2(pos, Vector2(CELL_W, CELL_H)), bg, true)
		if ch != "" and ch != " ":
			draw_string(font, pos + Vector2(1.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, fg)

	# 东上 fx-991 圆形孤台同心刻痕
	draw_arc(FX_CENTER, 76.0, 0.0, TAU, 36, Color("#b892ff", 0.30), 2.0)

	# 地图内部内嵌门洞：西墙入口（锁 hidden 后合拢）+ 南切面下行门阶出口
	var sealed_west := (Progress.lv1_route == "hidden")
	DoorHelper.draw_west_door(self, DOOR_WEST_IN, sealed_west)
	DoorHelper.draw_south_door(self, DOOR_SOUTH_OUT, false)

	# 北墙嵌壁冷银微光壁灯
	for sp in SCONCES:
		var p: Vector2 = sp
		draw_circle(p + Vector2(0.0, -28.0), 16.0, Color("#b892ff", 0.14))
		draw_rect(Rect2(p.x - 4.0, p.y - 34.0, 8.0, 12.0), Color("#2b1c40"), true)
		draw_rect(Rect2(p.x - 2.0, p.y - 32.0, 4.0, 8.0), C_SILVER, true)
