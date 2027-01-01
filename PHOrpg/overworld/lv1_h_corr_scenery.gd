class_name Lv1HCorrScenery
extends Node2D
## 第 1 关《惯性牢笼》隐藏线 · 相空间折廊（z_index = -5，严格对齐草图 #14 + 地图内部内嵌门洞）。
## - 东南内部南门阶入（↓南入，门后转 90° 朝西）-> 中央竖脊北上（拦腰横穿图 13 主横道空间 + 混编刷怪）；
## - 顶部折西（北墙嵌唯一暖木「质心」商店单门 + 路人 δq）-> 南折 -> 西折 -> 内部西门洞出（←西出 lv1_h_wing）。

const DoorHelper := preload("res://overworld/lv1_h_door_helper.gd")

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := 0
const COL_MAX := 134
const ROW_MIN := 0
const ROW_MAX := 54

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

## 严格对应草图 #14：南入(内门) -> 西折 -> 北上主脊 -> 顶西(质心门) -> 南折 -> 西折 -> 西出(内门)
const HIGH_RECTS := [
	Rect2(360.0, 198.0, 576.0, 126.0),    # 顶段西向走廊（北墙嵌「质心」暖木单门）
	Rect2(360.0, 306.0, 132.0, 270.0),    # 西端南折短廊
	Rect2(156.0, 450.0, 336.0, 126.0),    # 门前折返西出走廊
	Rect2(120.0, 486.0, 36.0, 72.0),      # 内部西墙门洞（←西出 lv1_h_wing，不触屏边！）
]
const LOW_RECTS := [
	Rect2(792.0, 702.0, 588.0, 126.0),    # 南段东西横廊（东南北墙内门入后转 90° 朝西）
	Rect2(1260.0, 684.0, 72.0, 24.0),     # 东南北墙拱门门槛凹槽（↓南入，回程朝北进门！）
]
const SPINE_RECT := Rect2(792.0, 306.0, 144.0, 414.0)  # 中央竖向阶梯主脊（横穿图 13 横道）

## 顶部北墙中央嵌入式「质心」暖木门（x ∈ [576, 704], y ∈ [126, 198]）
const SHOP_DOOR_RECT := Rect2(576.0, 126.0, 128.0, 72.0)

## 地图内部内嵌门洞矩形（绘制用）
const DOOR_NORTH_IN := Rect2(1254.0, 630.0, 84.0, 72.0)
const DOOR_WEST_OUT := Rect2(120.0, 486.0, 36.0, 72.0)

const SCONCES := [
	Vector2(456.0, 198.0),
	Vector2(828.0, 198.0),
	Vector2(276.0, 450.0),
	Vector2(984.0, 702.0),
	Vector2(1152.0, 702.0),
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
	if SPINE_RECT.has_point(pt):
		return 3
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
				var bg := C_FLOOR_HIGH_BG if tier == 2 else C_FLOOR_LOW_BG
				var fg := C_FLOOR_HIGH_FG if tier == 2 else C_FLOOR_LOW_FG
				var ch := " "
				if tier == 3:
					bg = C_FLOOR_LOW_BG.lerp(C_FLOOR_HIGH_BG, 0.5).darkened(0.10 if (r % 2 == 0) else 0.0)
					fg = C_SILVER * Color(1, 1, 1, 0.45)
					ch = "═" if (r % 2 == 0) else " "
				else:
					if (c % 8 == 0 and r % 4 == 0):
						ch = "+"
						fg = C_ORTHO
					elif h % 19 == 0:
						ch = "·"
					elif h % 71 == 0:
						ch = PHASE_GLYPHS[h % PHASE_GLYPHS.size()]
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
					var d_orbit := Vector2((wx - 800.0) / 560.0, (wy - 480.0) / 340.0).length()
					if absf(d_orbit - 0.55) < 0.035 or absf(d_orbit - 0.85) < 0.035 or absf(d_orbit - 1.12) < 0.035:
						_cells.append([Vector2(px, py), "·", C_ORBIT_FG, C_ROCK_BG_ALT])
					elif h % 31 == 0:
						_cells.append([Vector2(px, py), "░", C_ROCK_FG, C_ROCK_BG])

func _draw() -> void:
	draw_rect(Rect2(-100.0, -60.0, 1800.0, 1100.0), C_ROCK_BG, true)
	var font := ThemeDB.fallback_font
	for item in _cells:
		var pos: Vector2 = item[0]
		var ch: String = item[1]
		var fg: Color = item[2]
		var bg: Color = item[3]
		draw_rect(Rect2(pos, Vector2(CELL_W, CELL_H)), bg, true)
		if ch != "" and ch != " ":
			draw_string(font, pos + Vector2(1.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, fg)

	# 顶部北墙嵌入式暖木「质心」商店单门（与冷紫银暗廊形成温暖反差）
	var dr := SHOP_DOOR_RECT
	draw_rect(Rect2(dr.position - Vector2(10.0, 12.0), dr.size + Vector2(20.0, 12.0)), Color("#472a12"), true)
	draw_rect(Rect2(dr.position - Vector2(10.0, 12.0), Vector2(dr.size.x + 20.0, 8.0)), Color("#f2d088"), true)
	draw_rect(dr, C_WOOD_BG, true)
	draw_rect(Rect2(dr.position.x + 10.0, dr.position.y + 8.0, dr.size.x * 0.5 - 14.0, dr.size.y - 16.0), Color("#59381c"), true)
	draw_rect(Rect2(dr.position.x + dr.size.x * 0.5 + 4.0, dr.position.y + 8.0, dr.size.x * 0.5 - 14.0, dr.size.y - 16.0), Color("#59381c"), true)
	draw_rect(Rect2(dr.position.x + dr.size.x * 0.5 - 2.0, dr.position.y, 4.0, dr.size.y), Color("#2b190b"), true)
	draw_circle(Vector2(dr.position.x + dr.size.x * 0.5 - 8.0, dr.position.y + dr.size.y * 0.54), 3.0, C_WOOD_FG)
	draw_circle(Vector2(dr.position.x + dr.size.x * 0.5 + 8.0, dr.position.y + dr.size.y * 0.54), 3.0, C_WOOD_FG)
	draw_rect(Rect2(dr.position.x - 10.0, dr.end.y, dr.size.x + 20.0, 12.0), Color("#ffd678", 0.16), true)

	# 地图内部内嵌门洞：东南北墙拱门入（承接图13南出）+ 西侧内嵌门洞出
	DoorHelper.draw_north_door(self, DOOR_NORTH_IN, false)
	DoorHelper.draw_west_door(self, DOOR_WEST_OUT, false)

	for sp in SCONCES:
		var p: Vector2 = sp
		draw_circle(p + Vector2(0.0, -28.0), 16.0, Color("#b892ff", 0.14))
		draw_rect(Rect2(p.x - 4.0, p.y - 34.0, 8.0, 12.0), Color("#2b1c40"), true)
		draw_rect(Rect2(p.x - 2.0, p.y - 32.0, 4.0, 8.0), C_SILVER, true)
