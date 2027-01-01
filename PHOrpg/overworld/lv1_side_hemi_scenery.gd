class_name Lv1SideHemiScenery
extends Node2D
## 第 1 关《惯性牢笼》临界穹顶台 · 前景地表与 35 决 T1 动态字符半球演示层（z_index = -5）。
## - 3/4 压扁同心等高线穹顶台（Y_SQUASH = 0.78）：
##   1) 外圈深灰石台 -> 醒目琥珀金临界脱离环（cosθ_c = 2/3）-> 提亮内圈穹顶台；
##   2) 中央下沉 264×162px 动态字符剖面井：严格还原 CPhO 35 决 T1 图，光滑水平桌面上的半球 M，
##      小球 m 从顶点 θ=0 滚落至临界角 θ_c 亮青脱离并沿切线抛飞循环演示；
##   3) 自动按 12×18 字符格生成贴合外缘与中心井的零缝隙矩形碰撞箱。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -4
const COL_MAX := 100
const ROW_MIN := 0
const ROW_MAX := 50

const CENTER := Vector2(460.0, 420.0)
const Y_SQUASH := 0.78
const DECK_R := 372.0
const CRIT_IN_R := 248.0
const CRIT_OUT_R := 292.0
const PIT_RECT := Rect2(328.0, 336.0, 264.0, 162.0)

const C_LOW_BG := Color("#262f40")
const C_LOW_FG := Color("#4e5c78")
const C_HIGH_BG := Color("#354259")
const C_HIGH_FG := Color("#697b9c")
const C_CRIT_BG := Color("#4d3d1f")
const C_CRIT_FG := Color("#ffb82e")
const C_WALK_BG := Color("#344057")
const C_WALK_FG := Color("#7d8eae")
const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_CLIFF_BG := Color("#101521")
const C_CLIFF_FG := Color("#424e69")
const C_PIT_BG := Color("#0a0f1c")
const C_PIT_WALL := Color("#162033")
const C_RUST_FG := Color("#b86342")
const C_AMBER := Color("#ffb82e")
const C_CYAN := Color("#3df5ea")
const C_BONE := Color("#fff8e6")
const C_MECH_GLYPH := Color("#5f7396")

const MECH_GLYPHS := ["θ", "R", "r", "μ", "N", "g", "M", "m", "2/3", "≈"]

## 东侧入口引桥（延伸出界，接 lv1_inverted 西侧悬桥）+ 西侧观测挑战台
const EXTRA_DECKS := [
	Rect2(760.0, 348.0, 420.0, 144.0),   # 东入口引桥（延伸出界）
	Rect2(72.0, 348.0, 120.0, 144.0),    # 西侧临界观测台
]

const LAMPS := [
	Vector2(800.0, 372.0),
	Vector2(800.0, 468.0),
	Vector2(220.0, 420.0),
]

var _fg_cells: Array = []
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

static func _ellip_dist(pt: Vector2) -> float:
	var dv := pt - CENTER
	return Vector2(dv.x, dv.y / Y_SQUASH).length()

static func _in_extra(pt: Vector2) -> bool:
	for rv in EXTRA_DECKS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _in_deck(pt: Vector2) -> bool:
	if PIT_RECT.has_point(pt):
		return false
	if _ellip_dist(pt) <= DECK_R:
		return true
	return _in_extra(pt)

func _build_cell_colliders() -> void:
	var holder := get_node_or_null("AutoCellColliders")
	if holder != null:
		holder.queue_free()
	holder = Node2D.new()
	holder.name = "AutoCellColliders"
	add_child(holder)

	var c_start := 0
	var c_end := 94
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var run_c0 := -9999
		for c in range(c_start, c_end + 1):
			var wx := (float(c) + 0.5) * CELL_W
			var pt := Vector2(wx, wy)
			var solid := false
			if c < c_end:
				var inside := _in_deck(pt)
				if not inside:
					var touches_walk := false
					for dr in [-1, 0, 1]:
						for dc in [-1, 0, 1]:
							if dr == 0 and dc == 0:
								continue
							if _in_deck(pt + Vector2(float(dc) * CELL_W, float(dr) * CELL_H)):
								touches_walk = true
								break
						if touches_walk:
							break
					solid = touches_walk
				else:
					if not _in_deck(pt + Vector2(0.0, CELL_H)) and not PIT_RECT.has_point(pt + Vector2(0.0, CELL_H)):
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
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)

			if PIT_RECT.has_point(pt):
				continue

			if _in_deck(pt):
				var d := _ellip_dist(pt)
				var on_crit := (d >= CRIT_IN_R and d <= CRIT_OUT_R)
				var on_inner := (d < CRIT_IN_R)
				var on_walk := (wy >= 384.0 and wy <= 456.0 and wx >= 700.0)
				var bg := C_CRIT_BG if on_crit else (C_HIGH_BG if on_inner else (C_WALK_BG if on_walk else C_LOW_BG))
				var fg := C_CRIT_FG if on_crit else (C_HIGH_FG if on_inner else (C_WALK_FG if on_walk else C_LOW_FG))
				var ch := " "

				if on_crit:
					ch = "▒" if (h % 3 == 0) else ("·" if (h % 2 == 0) else "─")
				elif on_walk:
					var wp := ["·", " ", " ", ".", "∙", " "]
					ch = wp[h % wp.size()]
				else:
					var seg_h := _h2(c / 4, r / 2)
					if seg_h % 5 == 0:
						bg = bg.lightened(0.05)
					elif seg_h % 5 == 1:
						bg = bg.darkened(0.05)
					if h % 11 == 0:
						ch = "▒"
						fg = C_RUST_FG.darkened(0.24) if (h % 33 == 0) else fg.darkened(0.10)
					elif h % 19 == 0:
						ch = MECH_GLYPHS[h % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH
					else:
						var cp := [" ", "·", ".", " ", " ", ","]
						ch = cp[h % cp.size()]

				var dn := _in_deck(pt + Vector2(0.0, -CELL_H))
				var ds := _in_deck(pt + Vector2(0.0, CELL_H))
				var dw := _in_deck(pt + Vector2(-CELL_W, 0.0))
				var de := _in_deck(pt + Vector2(CELL_W, 0.0))
				if not ds:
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

				var glow := 0.0
				for lp in LAMPS:
					var dist := pt.distance_to(lp)
					if dist < 130.0:
						glow = maxf(glow, 1.0 - dist / 130.0)
				if glow > 0.0:
					var band := floorf(glow * 3.0) / 3.0
					bg = bg.lerp(Color("#6b5839"), band * 0.40)
					fg = fg.lerp(C_AMBER, band * 0.34)
				_fg_cells.append([Vector2(px, py), ch, fg, bg])
			else:
				var n1 := _in_deck(pt + Vector2(0.0, -CELL_H))
				var n2 := _in_deck(pt + Vector2(0.0, -CELL_H * 2.0))
				if n1 or n2:
					var bg := C_CLIFF_BG.lightened(0.05) if n1 else C_CLIFF_BG
					var fg := C_RUST_FG.darkened(0.28) if (h % 9 == 0) else C_CLIFF_FG
					var ch := "│" if (c % 2 == 0) else " "
					if n1 and (c % 5 == 0):
						ch = "┼"
					_fg_cells.append([Vector2(px, py), ch, fg, bg])

func _process(delta: float) -> void:
	_time += minf(delta, 0.05)
	queue_redraw()

func _draw() -> void:
	var f := NpcVisual._font()
	# 1) 地表字符格
	for cell in _fg_cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])

	# 2) 中央 264×162px 下沉剖面演示井（严格还原 CPhO 35 决 T1 动态纯字符半球脱离演示）
	draw_rect(PIT_RECT, C_PIT_BG, true)
	var pcols := int(PIT_RECT.size.x / CELL_W)
	for c in range(pcols):
		var px := PIT_RECT.position.x + float(c) * CELL_W
		draw_rect(Rect2(px, PIT_RECT.position.y, CELL_W + 0.5, CELL_H), C_PIT_WALL, true)
		draw_string(f, Vector2(px, PIT_RECT.position.y + CELL_H - 3.0), "▓" if (c % 3 == 0) else "▒", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#3a4866"))

	# 光滑水平桌面基线 + 阴影斜线（35 决 T1 原图桌面）
	var base_y := PIT_RECT.end.y - 26.0
	var hemi_c := Vector2(PIT_RECT.position.x + PIT_RECT.size.x * 0.44, base_y)
	var hemi_r := 76.0
	draw_string(f, Vector2(PIT_RECT.position.x + 12.0, base_y + 6.0), "═════════════════", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#7d90b3"))
	draw_string(f, Vector2(PIT_RECT.position.x + 12.0, base_y + 19.0), "/////////////////", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#3a4a6b"))

	# 字符画光滑半球 M（半圆弧字符点阵）
	for k in range(19):
		var ang := PI + float(k) * PI / 18.0
		var hp := hemi_c + Vector2(cos(ang) * hemi_r, sin(ang) * hemi_r)
		draw_string(f, hp + Vector2(-5.0, 5.0), "▓" if (k % 2 == 0) else "▒", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#9eb2d4"))
	draw_string(f, hemi_c + Vector2(-14.0, -24.0), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, C_BONE)
	draw_string(f, hemi_c + Vector2(18.0, -14.0), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#9eb2d4"))

	# 临界脱离角 θ_c = arccos(2/3) ≈ 0.841 rad 标线
	var th_c := acos(2.0 / 3.0)
	var det_pt := hemi_c + Vector2(sin(th_c) * (hemi_r + 8.0), -cos(th_c) * (hemi_r + 8.0))
	for s in range(1, 5):
		var lp := hemi_c.lerp(det_pt, float(s) / 5.0)
		draw_string(f, lp + Vector2(-3.0, 4.0), "·", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_AMBER)
	draw_string(f, det_pt + Vector2(10.0, -4.0), "θc", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_AMBER)

	# 实时演示小球 m 从顶点 θ=0 沿半球滚下，抵达 θ_c 亮青脱离并沿切线平抛飞出！
	var cycle := fmod(_time * 0.65, 2.2)
	var ball_p := Vector2.ZERO
	var detached := false
	if cycle < 1.1:
		var u := cycle / 1.1
		var th := u * u * th_c
		ball_p = hemi_c + Vector2(sin(th) * (hemi_r + 10.0), -cos(th) * (hemi_r + 10.0))
	else:
		detached = true
		var tf := cycle - 1.1
		var tan_v := Vector2(cos(th_c), sin(th_c)) * 68.0
		ball_p = det_pt + tan_v * tf + Vector2(0.0, 95.0 * tf * tf)
		ball_p.y = minf(ball_p.y, base_y - 6.0)
		ball_p.x = minf(ball_p.x, PIT_RECT.end.x - 14.0)
	var bcol := C_CYAN if detached else C_AMBER
	draw_string(f, ball_p + Vector2(-6.0, 5.0), "◉", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, bcol)
