class_name Lv1HWingScenery
extends Node2D
## 第 1 关《惯性牢笼》隐藏线 · 倒立塔侧翼（z_index = -5，实心流形室内暗廊标杆）。
## - 西入（接 lv1_h_corr 西出）-> 折北沿西侧裂缝盘升 -> 折东横穿主脊 -> 出口前再折返朝南出 ↓（通 lv1_h_circle）；
## - 西侧实心岩壁裂开 3 道狭长冷蓝透光缝，透过裂缝隐约可见另一维度主线倒立回廊的冷蓝微颤微光！
## - 延续 5 行高北墙 + 2 列厚侧墙 + 1 行南切边室内标杆。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -4
const COL_MAX := 146
const ROW_MIN := 0
const ROW_MAX := 90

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

## 西入 -> 折北盘升 -> 东横脊 -> 出口前再折返朝南出 ↓
const TIER3_RECTS := [
	Rect2(504.0, 234.0, 912.0, 144.0),    # 北段高层：东横穿脊（泊松括号 {·,·}）
]
const TIER2_RECTS := [
	Rect2(504.0, 360.0, 144.0, 810.0),    # 西侧裂缝攀升长廊（HJ + 3 道西壁冷蓝裂缝）
	Rect2(1272.0, 360.0, 144.0, 684.0),   # 东侧下行回廊
]
const TIER1_RECTS := [
	Rect2(-48.0, 1116.0, 696.0, 144.0),   # 西南入口横廊（西入接 lv1_h_corr）
	Rect2(960.0, 1026.0, 456.0, 144.0),   # 东南折返前室
	Rect2(960.0, 1152.0, 144.0, 420.0),   # 出口前折返朝南出 ↓（通 lv1_h_circle）
]

## 西侧实心岩壁上的 3 道冷蓝透光裂缝（隐约窥见主线倒立回廊）
const RIFT_SLITS := [
	Rect2(396.0, 504.0, 84.0, 72.0),
	Rect2(396.0, 702.0, 84.0, 72.0),
	Rect2(396.0, 900.0, 84.0, 72.0),
]

const SCONCES := [
	Vector2(240.0, 1116.0),
	Vector2(720.0, 234.0),
	Vector2(1140.0, 234.0),
	Vector2(1160.0, 1026.0),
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

	var c_start := -2
	var c_end := 142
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
				var bg := C_FLOOR_T3_BG if tier == 3 else (C_FLOOR_T2_BG if tier == 2 else C_FLOOR_T1_BG)
				var fg := C_FLOOR_T3_FG if tier == 3 else (C_FLOOR_T2_FG if tier == 2 else C_FLOOR_T1_FG)
				var ch := " "
				var seg_h := _h2(c / 4, r / 2)
				if seg_h % 5 == 0:
					bg = bg.lightened(0.04)
				elif seg_h % 5 == 1:
					bg = bg.darkened(0.05)
				if h % 23 == 0:
					ch = HJ_GLYPHS[h % HJ_GLYPHS.size()]
					fg = C_ORTHO
				else:
					var fp := ["·", " ", " ", ".", " ", "∙", " "]
					ch = fp[h % fp.size()]
				if not _in_walk(pt + Vector2(0.0, -CELL_H)):
					bg = bg.darkened(0.26)
				if not _in_walk(pt + Vector2(-CELL_W, 0.0)):
					bg = bg.darkened(0.24)
				# 西侧裂缝透入地面的冷蓝微光
				for rv in RIFT_SLITS:
					var rd := pt.distance_to((rv as Rect2).get_center())
					if rd < 140.0:
						var rb := floorf((1.0 - rd / 140.0) * 3.0) / 3.0
						bg = bg.lerp(Color("#1f4d61"), rb * 0.42)
						fg = fg.lerp(C_CYAN_RIFT, rb * 0.35)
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
				# 西侧裂缝透视窗（窥见主线倒立回廊的冷蓝格栅）
				var in_rift := false
				for rv in RIFT_SLITS:
					if (rv as Rect2).has_point(pt):
						in_rift = true
						break
				if in_rift:
					var rch := "║" if (c % 2 == 0) else "░"
					_cells.append([Vector2(px, py), rch, C_CYAN_RIFT.darkened(0.15), Color("#112c3b")])
					continue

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
					var wave := sin(wx * 0.013 - wy * 0.015)
					var on_contour := absf(fposmod(wave + 2.0, 0.55) - 0.275) < 0.045
					var rbg := C_ROCK_BG_ALT if (_h2(c / 5, r / 3) % 3 == 0) else C_ROCK_BG
					var rfg := C_ROCK_CONTOUR if on_contour else C_ROCK_FG
					var rch := "░" if on_contour else ("·" if (h % 19 == 0) else " ")
					_cells.append([Vector2(px, py), rch, rfg, rbg])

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

	# 裂缝中遥远主线倒立摆的冷蓝高频微颤竖影（静默跨维度呼应）
	var vib := roundf(sin(_time * 26.0) * 2.0)
	for rv in RIFT_SLITS:
		var r: Rect2 = rv
		var cx := r.get_center().x
		draw_string(f, Vector2(cx - 4.0, r.get_center().y + vib), "║", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, C_CYAN_RIFT)
		draw_string(f, Vector2(cx - 4.0, r.get_center().y - 16.0 + vib), "◉", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#ffb82e"))
