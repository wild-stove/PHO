class_name Lv1HCircleScenery
extends Node2D
## 第 1 关《惯性牢笼》隐藏线关底 · 圆形门（z_index = -5，绝对镜像对称的室内圆形石殿）。
## - 北入（接 lv1_h_wing 折返南出）-> 战后圆心开启青光离章出口（通 lv2_entry）；
## - 全章最安静、最克制的房间：从深墨紫实心流形体中雕琢出 3/4 压扁（Y_SQUASH=0.78）的左右绝对镜像对称圆形石殿，
##   5 行高弧形北墙 + 2 列厚弧形侧墙 + 1 行南沿 cutaway 切边；
## - 地面仅留一条银白中轴对称线与三道同心对称环（呼应诺特定理平移/旋转/时间对称 -> 动量/角动量/能量守恒）。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -2
const COL_MAX := 110
const ROW_MIN := 0
const ROW_MAX := 54

const CENTER := Vector2(640.0, 522.0)
const Y_SQUASH := 0.78
const ROOM_R := 360.0

const C_ROCK_BG := Color("#0c0917")
const C_ROCK_BG_ALT := Color("#100c1f")
const C_ROCK_FG := Color("#1e1836")

const C_NWALL_TRIM_BG := Color("#6b4c94")
const C_NWALL_TRIM_FG := Color("#f2eeff")
const C_NWALL_BODY_BG := Color("#3b2257")
const C_NWALL_BODY_ALT := Color("#472a69")
const C_NWALL_BODY_FG := Color("#8a64b8")
const C_NWALL_BASE_BG := Color("#1f1230")
const C_SOUTH_CUT_BG := Color("#191329")
const C_SOUTH_CUT_FG := Color("#66578f")

const C_FLOOR_BG := Color("#545570")
const C_FLOOR_RING := Color("#686a8a")
const C_SILVER := Color("#f5f2ff")
const C_CYAN := Color("#3df5ea")

## 正北入口短廊（严格左右对称，接 lv1_h_wing 南出）
const NORTH_ENTRY := Rect2(568.0, -36.0, 144.0, 290.0)

var _cells: Array = []
var _time: float = 0.0
var _center_exit_open: bool = false

func _ready() -> void:
	z_index = -5
	_bake_grid()
	_build_cell_colliders()
	queue_redraw()

func set_center_exit_open(v: bool) -> void:
	_center_exit_open = v
	queue_redraw()

static func _ellip_dist(pt: Vector2) -> float:
	var dv := pt - CENTER
	return Vector2(dv.x, dv.y / Y_SQUASH).length()

static func _in_walk(pt: Vector2) -> bool:
	if _ellip_dist(pt) <= ROOM_R:
		return true
	return NORTH_ENTRY.has_point(pt)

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

	var c_start := 0
	var c_end := 106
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
			# 绝对左右镜像对称的坐标哈希（保证左右每一格像素级严格镜像！）
			var sym_dx := absf(wx - CENTER.x)
			var sym_c := int(roundf(sym_dx / CELL_W))

			if _in_walk(pt):
				var d := _ellip_dist(pt)
				var on_axis := sym_dx < 7.0
				var on_ring := (absf(d - 110.0) < 10.0 or absf(d - 210.0) < 10.0 or absf(d - 310.0) < 10.0)
				var bg := C_FLOOR_RING if (on_ring or on_axis) else C_FLOOR_BG
				var fg := C_SILVER if on_axis else (C_SILVER.darkened(0.22) if on_ring else Color("#7d7fa1"))
				var ch := "│" if on_axis else ("·" if on_ring else " ")
				if not _in_walk(pt + Vector2(0.0, -CELL_H)):
					bg = bg.darkened(0.26)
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
				var is_pilaster := (sym_c % 8 == 0)

				if is_top:
					var top_n := _is_wall_foot(pt + Vector2(0.0, CELL_H * 3.0))
					_cells.append([Vector2(px, py), "▀" if not top_n else "·", C_NWALL_TRIM_FG, C_NWALL_TRIM_BG])
				elif face_row == 0:
					_cells.append([Vector2(px, py), "║" if is_pilaster else "─", C_NWALL_BODY_FG.darkened(0.25), C_NWALL_BASE_BG])
				elif face_row == 1:
					_cells.append([Vector2(px, py), "║" if is_pilaster else "▒", C_NWALL_TRIM_FG.darkened(0.18) if is_pilaster else C_NWALL_BODY_FG, C_NWALL_BODY_ALT if is_pilaster else C_NWALL_BODY_BG])
				elif face_row == 2:
					_cells.append([Vector2(px, py), "║" if is_pilaster else "═", C_NWALL_TRIM_FG.darkened(0.15) if is_pilaster else C_NWALL_BODY_FG.lightened(0.08), C_NWALL_BODY_ALT if is_pilaster else C_NWALL_BODY_ALT.darkened(0.08)])
				elif face_row == 3:
					_cells.append([Vector2(px, py), "║" if is_pilaster else "▒", C_NWALL_BODY_FG if is_pilaster else C_NWALL_BODY_FG.darkened(0.18), C_NWALL_BODY_BG.darkened(0.18)])
				elif n1:
					_cells.append([Vector2(px, py), "─", C_SOUTH_CUT_FG, C_SOUTH_CUT_BG])
				else:
					_cells.append([Vector2(px, py), " ", C_ROCK_FG, C_ROCK_BG])

func _process(delta: float) -> void:
	_time += minf(delta, 0.05)
	queue_redraw()

func _draw() -> void:
	var f := NpcVisual._font()
	for cell in _cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])

	# 圆心银白脉动对称印记（战后圆心原地开启青光离章出口！）
	var pulse := 0.55 + 0.35 * sin(_time * 2.0)
	var col_c := C_CYAN if _center_exit_open else Color(0.95, 0.94, 1.0, pulse)
	var pts := PackedVector2Array()
	for k in range(49):
		var a := float(k) * TAU / 48.0
		pts.append(CENTER + Vector2(cos(a) * 44.0, sin(a) * 44.0 * Y_SQUASH))
	draw_polyline(pts, col_c, 2.2)
	if _center_exit_open:
		draw_circle(CENTER, 18.0, Color(0.24, 0.96, 0.92, 0.35))
