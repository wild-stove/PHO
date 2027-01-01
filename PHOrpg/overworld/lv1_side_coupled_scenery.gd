class_name Lv1SideCoupledScenery
extends Node2D
## 第 1 关《惯性牢笼》简正圆环厅 · 前景地表与动态圆环振子层（z_index = -5，CPhO 41 决 T2）。
## - 对标高工艺标准升级：
##   1) 中央下沉圆环井加入 2 行井壁深度 + 机械格栅井底 + 随简正频率脉动的字符共振波纹（≈ / ~）；
##   2) 12 颗高饱和大珠 M（#ffb82e）与小珠 m（#3df5ea）+ 12 段弹簧 k + 1 号珠黄铜锁定销钉；
##   3) 北侧观测台提亮 +14% 形成清晰台基层次 + 井底高对比简正模式相位条（声学支 ↔ 光学支）；
##   4) 自动按 12×18 字符格生成贴合边缘的零缝隙矩形碰撞箱。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -4
const COL_MAX := 96
const ROW_MIN := 0
const ROW_MAX := 56

const CENTER := Vector2(550.0, 420.0)
const Y_SQUASH := 0.78
const DECK_R := 396.0
const PIT_R := 236.0
const HOOP_R := 178.0

const C_CONCRETE_BG := Color("#262f40")
const C_CONCRETE_FG := Color("#4e5c78")
const C_HIGH_BG := Color("#354259")
const C_HIGH_FG := Color("#697b9c")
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

const MECH_GLYPHS := ["Ω", "ω", "k", "M", "m", "α", "x", "Σ", "≈", "≡"]

const EXTRA_DECKS := [
	Rect2(478.0, 620.0, 144.0, 340.0),
	Rect2(466.0, 108.0, 168.0, 120.0),
]

const LAMPS := [
	Vector2(452.0, 676.0),
	Vector2(648.0, 676.0),
]

var _fg_cells: Array = []
var _pit_cells: Array = []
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
	var d := _ellip_dist(pt)
	if d <= PIT_R:
		return false
	if d <= DECK_R:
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
	var c_end := 92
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
					var d := _ellip_dist(pt)
					if d > PIT_R + 30.0 and not _in_deck(pt + Vector2(0.0, CELL_H)):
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
	_pit_cells.clear()
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)
			var on_deck := _in_deck(pt)
			var d := _ellip_dist(pt)
			if on_deck:
				var on_north_stage := (wx >= 466.0 and wx <= 634.0 and wy <= 198.0)
				var on_walk := (d >= 290.0 and d <= 346.0) or (wx >= 502.0 and wx <= 598.0 and wy >= 610.0)
				var bg := C_HIGH_BG if on_north_stage else (C_WALK_BG if on_walk else C_CONCRETE_BG)
				var fg := C_HIGH_FG if on_north_stage else (C_WALK_FG if on_walk else C_CONCRETE_FG)
				var ch := " "
				if on_walk:
					if _h2(c / 3, r) % 21 == 0 and (h % 2 == 0):
						ch = MECH_GLYPHS[_h2(c / 3, r * 3 + 5) % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH.lerp(bg, 0.25)
					else:
						var wp := ["·", " ", " ", ".", "∙", " ", ","]
						ch = wp[h % wp.size()]
				else:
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
					bg = bg.lerp(Color("#6b5839"), band * 0.42)
					fg = fg.lerp(C_AMBER, band * 0.36)
				_fg_cells.append([Vector2(px, py), ch, fg, bg])
			elif d <= PIT_R:
				# 下沉圆环振子展示井（北侧 2 行深井壁 + 井底格栅与字符共振波纹）
				if d >= PIT_R - 14.0:
					var rim_bg := Color("#394661") if wy < CENTER.y else Color("#1c2436")
					var rim_fg := C_CYAN if (absi(c + r) % 7 == 0) else C_BONE.darkened(0.28)
					_fg_cells.append([Vector2(px, py), "▓" if wy < CENTER.y else "▒", rim_fg, rim_bg])
				elif wy < CENTER.y - 80.0 and d >= PIT_R - 46.0:
					_fg_cells.append([Vector2(px, py), "│" if (c % 2 == 0) else "▒", Color("#3a4866"), C_PIT_WALL])
				else:
					_pit_cells.append({"pos": Vector2(px, py), "c": c, "r": r, "d": d})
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

static func _hoop_pt(ang: float, r_offset: float = 0.0) -> Vector2:
	var r := HOOP_R + r_offset
	return CENTER + Vector2(cos(ang) * r, sin(ang) * r * Y_SQUASH)

func _draw() -> void:
	var f := NpcVisual._font()
	var mode_blend := 0.5 + 0.5 * sin(_time * 0.42)  # 0=声学支, 1=光学支

	# 1) 下沉井底格栅与随简正模式扩散的字符共振波纹
	for pv in _pit_cells:
		var cell: Dictionary = pv
		var pos: Vector2 = cell["pos"]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), C_PIT_BG, true)
		var wp := fposmod(float(cell["d"]) - _time * lerpf(24.0, 56.0, mode_blend), 62.0)
		if wp < 9.0:
			var wcol := C_AMBER.lerp(C_CYAN, mode_blend)
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), "≈" if (int(cell["c"]) % 2 == 0) else "~", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(wcol.r, wcol.g, wcol.b, 0.28))
		elif (int(cell["c"]) % 3 == 0) and (int(cell["r"]) % 2 == 0):
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), "┼", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#182238"))

	# 2) 地表字符格
	for cell in _fg_cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])

	# 3) 中央 41 决 T2 一维刚性大圆环 + 12 颗交替大珠 M / 小珠 m + 12 段轻弹簧 k
	var hoop_pts := PackedVector2Array()
	for k in range(65):
		var a := float(k) * TAU / 64.0
		hoop_pts.append(_hoop_pt(a))
	draw_polyline(hoop_pts, Color("#627aa8"), 3.6)

	var n_beads := 12
	var angles := PackedFloat32Array()
	angles.resize(n_beads)
	for i in range(n_beads):
		var base_a := -PI * 0.5 + float(i) * TAU / float(n_beads)
		var is_big := (i % 2 == 0)
		var wave_k := sin(float(i) * PI / float(n_beads))
		var disp_ac := 0.10 * wave_k * sin(_time * 2.0)
		var disp_op := (0.06 if is_big else -0.11) * wave_k * sin(_time * 5.2)
		angles[i] = base_a + lerpf(disp_ac, disp_op, mode_blend)

	for i in range(n_beads):
		var a0 := angles[i]
		var a1 := angles[(i + 1) % n_beads]
		if a1 < a0:
			a1 += TAU
		var spts := PackedVector2Array()
		var segs := 12
		for s in range(segs + 1):
			var t := float(s) / float(segs)
			var ang := lerpf(a0, a1, t)
			var zig := 0.0 if (s == 0 or s == segs) else (6.5 if (s % 2 == 1) else -6.5)
			spts.append(_hoop_pt(ang, zig))
		var col_sp := C_AMBER.lerp(C_CYAN, mode_blend)
		draw_polyline(spts, col_sp, 1.8)

	for i in range(n_beads):
		var pt := _hoop_pt(angles[i])
		var is_big := (i % 2 == 0)
		var rad := 13.5 if is_big else 9.0
		var col := C_AMBER if is_big else C_CYAN
		draw_circle(pt, rad, col)
		draw_arc(pt, rad, 0.0, TAU, 18, Color("#0a0e18"), 2.2)
		var lbl := "M" if is_big else "m"
		draw_string(f, pt + Vector2(-4.5, 4.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#0a0e18"))
		if i == 0:
			# 1 号珠黄铜锁定销钉
			draw_rect(Rect2(pt.x - 4.5, pt.y - rad - 9.0, 9.0, 9.0), C_BONE, true)
			draw_rect(Rect2(pt.x - 4.5, pt.y - rad - 9.0, 9.0, 9.0), Color("#0a0e18"), false, 1.6)
