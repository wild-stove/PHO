class_name Lv1HCircleScenery
extends Node2D
## 第 1 关《惯性牢笼》隐藏线关底 · 圆形门（z_index = -5，绝对镜像对称的室内圆形石殿 + 北墙内嵌拱门）。
## - 北墙内嵌拱门入（↑北入，接 lv1_h_wing 顶部折返南出，绝不延伸出屏顶）-> 战后圆心开启青光离章出口（通 lv2_entry）；
## - 左右像素级严格镜像对称的 3/4 压扁圆形石殿，地面仅留一条银白中轴对称线与三道同心对称环。

const DoorHelper := preload("res://overworld/lv1_h_door_helper.gd")

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := 0
const COL_MAX := 108
const ROW_MIN := 0
const ROW_MAX := 52

const CENTER := Vector2(636.0, 522.0)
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

## 北墙内嵌拱门门槛凹槽（仅深入北墙 1 行供触发 Portal，绝不拉出屏顶！）
const NORTH_DOOR_RECESS := Rect2(600.0, 216.0, 72.0, 42.0)
const NORTH_DOOR_DRAW := Rect2(594.0, 162.0, 84.0, 72.0)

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
	return NORTH_DOOR_RECESS.has_point(pt)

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
					var ch_b := "║" if is_pilaster else "─"
					_cells.append([Vector2(px, py), ch_b, C_NWALL_BODY_FG.darkened(0.25), C_NWALL_BASE_BG])
				elif face_row > 0:
					var bg_w := C_NWALL_BODY_ALT if is_pilaster else C_NWALL_BODY_BG
					var ch_w := "║" if is_pilaster else ("▒" if (sym_c + face_row) % 3 == 0 else "░")
					_cells.append([Vector2(px, py), ch_w, C_NWALL_BODY_FG, bg_w])
				elif n1:
					_cells.append([Vector2(px, py), "─", C_SOUTH_CUT_FG, C_SOUTH_CUT_BG])
				else:
					var d_out := _ellip_dist(pt)
					if absf(d_out - 460.0) < 12.0 or absf(d_out - 580.0) < 12.0:
						_cells.append([Vector2(px, py), "·", Color("#2c244d"), C_ROCK_BG_ALT])

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-60.0, -40.0, 1400.0, 980.0), C_ROCK_BG, true)
	var font := ThemeDB.fallback_font
	for item in _cells:
		var pos: Vector2 = item[0]
		var ch: String = item[1]
		var fg: Color = item[2]
		var bg: Color = item[3]
		draw_rect(Rect2(pos, Vector2(CELL_W, CELL_H)), bg, true)
		if ch != "" and ch != " ":
			draw_string(font, pos + Vector2(1.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, fg)

	# 北墙内嵌拱门（↑北入，严格居中镜像对称）
	DoorHelper.draw_north_door(self, NORTH_DOOR_DRAW, false)

	# 圆心诺特对称阵纹（战后圆心开启青光离章出口）
	var pulse := 0.5 + 0.5 * sin(_time * 2.2)
	var col := C_CYAN if _center_exit_open else C_SILVER
	draw_arc(CENTER, 46.0, 0.0, TAU, 48, col * Color(1, 1, 1, 0.45 + 0.25 * pulse), 2.0)
	draw_arc(CENTER, 24.0, 0.0, TAU, 36, col * Color(1, 1, 1, 0.72), 2.0)
	for k in range(8):
		var ang := float(k) * PI * 0.25
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(CENTER + dir * 28.0, CENTER + dir * 42.0, col * Color(1, 1, 1, 0.32 + 0.22 * pulse), 1.4)
	draw_circle(CENTER, 5.0 + 1.5 * pulse, col * Color(1, 1, 1, 0.78))
	if _center_exit_open:
		draw_circle(CENTER, 18.0, C_CYAN * Color(1, 1, 1, 0.35 + 0.2 * pulse))
