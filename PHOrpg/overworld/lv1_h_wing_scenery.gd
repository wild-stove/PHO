class_name Lv1HWingScenery
extends Node2D
## 第 1 关《惯性牢笼》隐藏线 · 倒立塔侧翼（z_index = -5，严格对齐草图 #15 + 地图内部内嵌门洞）。
## - 西南内部西门洞入（←西入折返弯：拐北 -> 东）-> 存档 -> 折北折西（哈密顿-雅可比 HJ）；
## - 折北折东（泊松括号 {·,·} + 东端「残页」死胡同）-> 折北折西 -> 折北折东（影子更清晰）；
## - 顶部东端「出口前再折返朝南」-> 地图内部南切面门阶（↓通 lv1_h_circle），绝不拖到屏底！
## - 西侧实心岩壁裂开 3 道狭长冷蓝透光缝，隐约窥见另一维度主线倒立回廊的微颤立杆。

const DoorHelper := preload("res://overworld/lv1_h_door_helper.gd")

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := 0
const COL_MAX := 140
const ROW_MIN := 0
const ROW_MAX := 88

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
const C_CYAN_RIFT := Color("#3df5ea")
const C_ORTHO := Color("#7d78a6")
const HJ_GLYPHS := ["S", "H", "{", "}", "∂", "q", "p", "≡"]

## 严格对齐草图 #15 的 5 层发夹折返 + 顶部出口前再折返内部南门
const TIER3_RECTS := [
	Rect2(504.0, 162.0, 888.0, 108.0),    # Band 4 顶层（影子更清晰）
	Rect2(1260.0, 252.0, 132.0, 144.0),   # 顶东「出口前再折返朝南」短折廊
	Rect2(1284.0, 396.0, 84.0, 36.0),     # 内部南门阶过渡区（不触屏底！）
	Rect2(504.0, 414.0, 648.0, 108.0),    # Band 3 次顶折返道
	Rect2(504.0, 252.0, 120.0, 180.0),    # 西连廊（Band 3 -> Band 4）
]
const TIER2_RECTS := [
	Rect2(468.0, 666.0, 840.0, 108.0),    # Band 2 中层（泊松括号 {·,·} + 东端残页死胡同）
	Rect2(1032.0, 504.0, 120.0, 180.0),   # 东连廊（Band 2 -> Band 3）
	Rect2(468.0, 918.0, 684.0, 108.0),    # Band 1 中下层（哈密顿-雅可比 HJ）
	Rect2(468.0, 756.0, 120.0, 180.0),    # 西连廊（Band 1 -> Band 2）
]
const TIER1_RECTS := [
	Rect2(348.0, 1188.0, 804.0, 108.0),   # Band 0 底层（存档）
	Rect2(1032.0, 1008.0, 120.0, 198.0),  # 东连廊（Band 0 -> Band 1）
	Rect2(348.0, 1278.0, 120.0, 216.0),   # 西南折返竖拐（拐北 -> 东）
	Rect2(348.0, 1404.0, 204.0, 90.0),    # 西南入口短横袋（从东侧内门朝西走出后折北！）
	Rect2(552.0, 1413.0, 36.0, 72.0),     # 东墙内嵌入口门洞（←西入折返弯，承接图14西出！）
]

## 西侧实心岩壁上的 3 道冷蓝透光裂缝（隐约窥见主线倒立回廊）
const RIFT_SLITS := [
	Rect2(240.0, 450.0, 96.0, 72.0),
	Rect2(240.0, 684.0, 96.0, 72.0),
	Rect2(240.0, 936.0, 96.0, 72.0),
]

## 地图内部内嵌门洞矩形（绘制用）
const DOOR_EAST_IN := Rect2(552.0, 1413.0, 36.0, 72.0)
const DOOR_SOUTH_OUT := Rect2(1284.0, 396.0, 84.0, 54.0)

const SCONCES := [
	Vector2(660.0, 162.0),
	Vector2(1056.0, 162.0),
	Vector2(780.0, 414.0),
	Vector2(780.0, 666.0),
	Vector2(780.0, 918.0),
	Vector2(648.0, 1188.0),
]

var _cells: Array = []
var _time: float = 0.0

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
				var bg := C_FLOOR_T3_BG if tier == 3 else (C_FLOOR_T2_BG if tier == 2 else C_FLOOR_T1_BG)
				var fg := C_FLOOR_T3_FG if tier == 3 else (C_FLOOR_T2_FG if tier == 2 else C_FLOOR_T1_FG)
				var ch := " "
				if (c % 8 == 0 and r % 4 == 0):
					ch = "+"
					fg = C_ORTHO
				elif h % 19 == 0:
					ch = "·"
				elif h % 67 == 0:
					ch = HJ_GLYPHS[h % HJ_GLYPHS.size()]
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
					var band := sin(wx * 0.012 - wy * 0.008) + 0.4 * cos(wx * 0.006 + wy * 0.011)
					if absf(band) < 0.07:
						_cells.append([Vector2(px, py), "·", C_ROCK_CONTOUR, C_ROCK_BG_ALT])
					elif h % 31 == 0:
						_cells.append([Vector2(px, py), "░", C_ROCK_FG, C_ROCK_BG])

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-100.0, -60.0, 1880.0, 1660.0), C_ROCK_BG, true)
	var font := ThemeDB.fallback_font
	for item in _cells:
		var pos: Vector2 = item[0]
		var ch: String = item[1]
		var fg: Color = item[2]
		var bg: Color = item[3]
		draw_rect(Rect2(pos, Vector2(CELL_W, CELL_H)), bg, true)
		if ch != "" and ch != " ":
			draw_string(font, pos + Vector2(1.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, fg)

	# 西侧实心岩壁 3 道冷蓝透光裂缝（隐约窥见另一维度的主线倒立细杆）
	var vib := sin(_time * 18.0) * 1.8
	for rv in RIFT_SLITS:
		var r: Rect2 = rv
		draw_rect(r, Color("#0a1426"), true)
		draw_rect(r, C_CYAN_RIFT * Color(1, 1, 1, 0.42), false, 2.0)
		var cx := r.get_center().x
		draw_line(Vector2(cx + vib, r.position.y + 10.0), Vector2(cx - vib, r.end.y - 10.0), C_CYAN_RIFT, 2.5)
		draw_circle(Vector2(cx + vib, r.position.y + 12.0), 3.0, Color("#f2c864"))

	# 地图内部内嵌门洞：西南入口袋东墙门洞入（承接图14西出）+ 顶东折返南门阶出
	DoorHelper.draw_east_door(self, DOOR_EAST_IN, false)
	DoorHelper.draw_south_door(self, DOOR_SOUTH_OUT, false)

	for sp in SCONCES:
		var p: Vector2 = sp
		draw_circle(p + Vector2(0.0, -28.0), 16.0, Color("#b892ff", 0.14))
		draw_rect(Rect2(p.x - 4.0, p.y - 34.0, 8.0, 12.0), Color("#2b1c40"), true)
		draw_rect(Rect2(p.x - 2.0, p.y - 32.0, 4.0, 8.0), C_SILVER, true)
