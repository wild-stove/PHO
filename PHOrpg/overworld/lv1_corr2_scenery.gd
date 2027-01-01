class_name Lv1Corr2Scenery
extends Node2D
## 第 1 关《惯性牢笼》惯性斜廊 · 前景地表与 3/4 隔墙层（z_index = -5）。
## - 全面废除 1.5px 细矢量线框：
##   1) 深渊中以 12×18 字符格堆叠倒置尖塔轮廓（预告 lv1_inverted）；
##   2) 地面以嵌入石砖字符格表现错位非惯性参考系 S' 框 + 4×2 混凝土分块、锈斑、电缆槽与 Brogue 暖光圈；
##   3) 两座交错 3/4 竖立砖墙（含北伸出顶盖 + Lv1WallOccluder 遮挡）。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -16
const COL_MAX := 148
const ROW_MIN := 0
const ROW_MAX := 42

const C_CONCRETE_BG := Color("#262f40")
const C_CONCRETE_FG := Color("#4e5c78")
const C_WALK_BG := Color("#344057")
const C_WALK_FG := Color("#7d8eae")
const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_CLIFF_BG := Color("#101521")
const C_CLIFF_FG := Color("#424e69")
const C_CABLE_BG := Color("#161b26")
const C_CABLE_FG := Color("#7484a3")
const C_RUST_FG := Color("#b86342")
const C_WALL_TOP_BG := Color("#9e5a3c")
const C_WALL_TOP_FG := Color("#f0e6d2")
const C_WALL_FRONT_BG := Color("#522c22")
const C_WALL_FRONT_FG := Color("#c97e5c")
const C_AMBER := Color("#f0b43c")
const C_CYAN := Color("#5ef2e6")
const C_MECH_GLYPH := Color("#5f7396")

const MECH_GLYPHS := ["S'", "a", "g", "θ", "ω", "⊥", "↕", "≈", "≡"]

const DECK_RECTS := [
	Rect2(-192.0, 270.0, 740.0, 180.0),   # 西段宽廊（延伸出界）
	Rect2(500.0, 234.0, 620.0, 252.0),    # 中段斜移扩宽厅
	Rect2(1072.0, 270.0, 720.0, 180.0),   # 东段宽廊（延伸出界）
]

const BAFFLES := [
	Rect2(612.0, 234.0, 48.0, 126.0),
	Rect2(936.0, 360.0, 48.0, 126.0),
]
const WALL_H := 36.0

## 地面嵌入式非惯性参考系 S' 字符格边框（替代细矢量矩形）
const FRAME_RECTS := [
	Rect2(252.0, 306.0, 120.0, 108.0),
	Rect2(744.0, 306.0, 120.0, 108.0),
	Rect2(1212.0, 306.0, 120.0, 108.0),
]

const LAMPS := [
	Vector2(420.0, 294.0),
	Vector2(800.0, 260.0),
	Vector2(1180.0, 294.0),
]

var _fg_cells: Array = []
var _abyss_cells: Array = []
var _occluder: Lv1WallOccluder = null
var _time: float = 0.0

func _ready() -> void:
	z_index = -5
	_occluder = Lv1WallOccluder.new()
	_occluder.name = "WallOccluder"
	add_child(_occluder)
	_bake_grid()
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _in_deck(pt: Vector2) -> bool:
	for rv in DECK_RECTS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _in_baffle_base(pt: Vector2) -> bool:
	for rv in BAFFLES:
		if (rv as Rect2).has_point(pt):
			return true
	return false

func _bake_grid() -> void:
	_fg_cells.clear()
	_abyss_cells.clear()
	var wall_bucket: Array = []

	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)

			# 严格 3/4 墙体双侧几何：top_r 长度 = 底座纵深 br.size.y（向北伸出 WALL_H），front_r 高度 = WALL_H（36px = 2 行）
			var hit_bi := -1
			var is_baffle_top := false
			var is_top_edge := false
			for bi in range(BAFFLES.size()):
				var br: Rect2 = BAFFLES[bi]
				var top_r := Rect2(br.position.x, br.position.y - WALL_H, br.size.x, br.size.y)
				var front_r := Rect2(br.position.x, br.end.y - WALL_H, br.size.x, WALL_H)
				if top_r.has_point(pt):
					hit_bi = bi
					is_baffle_top = true
					is_top_edge = (wy < top_r.position.y + CELL_H or wy >= top_r.end.y - CELL_H)
					break
				elif front_r.has_point(pt):
					hit_bi = bi
					is_baffle_top = false
					break

			if hit_bi >= 0:
				var bg := C_WALL_TOP_BG if is_baffle_top else C_WALL_FRONT_BG
				var fg := C_WALL_TOP_FG if is_baffle_top else C_WALL_FRONT_FG
				var ch := ("▀" if is_top_edge else ("▒" if (h % 3 == 0) else "·")) if is_baffle_top else ("▓" if (h % 3 == 0) else "▒")
				_fg_cells.append([Vector2(px, py), ch, fg, bg])
				wall_bucket.append({"x": px, "y": py, "ch": ch, "fg": fg, "bg": bg})
				continue

			if _in_deck(pt):
				var on_walk := (wy >= 316.0 and wy <= 404.0)
				var bg := C_WALK_BG if on_walk else C_CONCRETE_BG
				var fg := C_WALK_FG if on_walk else C_CONCRETE_FG
				var ch := " "
				if on_walk:
					if _h2(c / 3, r) % 21 == 0 and (h % 2 == 0):
						ch = MECH_GLYPHS[h % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH
					else:
						var wp := ["·", " ", " ", ".", "∙", " ", ","]
						ch = wp[h % wp.size()]
				else:
					var seg_h := _h2(c / 4, r / 2)
					if seg_h % 5 == 0:
						bg = C_CONCRETE_BG.lightened(0.05)
					elif seg_h % 5 == 1:
						bg = C_CONCRETE_BG.darkened(0.06)
					if h % 11 == 0:
						ch = "▒"
						fg = C_RUST_FG.darkened(0.24) if (h % 33 == 0) else C_CONCRETE_FG.darkened(0.10)
					elif h % 19 == 0:
						ch = MECH_GLYPHS[h % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH
					else:
						var cp := [" ", "·", ".", " ", " ", ","]
						ch = cp[h % cp.size()]

				# 嵌入石砖的字符格 S' 参考系镶边（纯 12×18 字符画）
				for frv in FRAME_RECTS:
					var fr: Rect2 = frv
					if fr.has_point(pt):
						var on_l := wx < fr.position.x + CELL_W
						var on_r := wx > fr.end.x - CELL_W
						var on_t := wy < fr.position.y + CELL_H
						var on_b := wy > fr.end.y - CELL_H
						if on_l or on_r or on_t or on_b:
							bg = bg.lerp(Color("#1d3647"), 0.45)
							fg = Color("#4cb8c4")
							if on_t and on_l:
								ch = "┌"
							elif on_t and on_r:
								ch = "┐"
							elif on_b and on_l:
								ch = "└"
							elif on_b and on_r:
								ch = "┘"
							elif on_t or on_b:
								ch = "─"
							else:
								ch = "│"
						break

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

				if _in_baffle_base(pt + Vector2(0.0, -CELL_H)):
					bg = bg.darkened(0.32)

				var glow := 0.0
				for lp in LAMPS:
					var dist := pt.distance_to(lp)
					if dist < 135.0:
						glow = maxf(glow, 1.0 - dist / 135.0)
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
				else:
					# 深渊中 12×18 字符画倒置尖塔轮廓（预告 lv1_inverted，无细线框）
					for sx in [312.0, 804.0, 1272.0]:
						if wy >= 36.0 and wy <= 198.0:
							var half_w := lerpf(48.0, 6.0, (wy - 36.0) / 162.0)
							if absf(wx - sx) <= half_w:
								var ach := "▓" if (wy < 72.0) else ("▒" if (wy < 144.0) else "│")
								_abyss_cells.append([Vector2(px, py), ach, Color("#24324f"), Color("#0d1321")])
								break
						elif wy >= 522.0 and wy <= 684.0:
							var half_w := lerpf(42.0, 6.0, (wy - 522.0) / 162.0)
							if absf(wx - sx) <= half_w:
								var ach := "▓" if (wy < 558.0) else ("▒" if (wy < 630.0) else "│")
								_abyss_cells.append([Vector2(px, py), ach, Color("#24324f"), Color("#0d1321")])
								break

	if _occluder != null:
		var g1: Array = []
		var g2: Array = []
		for wb in wall_bucket:
			if float(wb["x"]) < 800.0:
				g1.append(wb)
			else:
				g2.append(wb)
		_occluder.wall_groups = [
			{"sort_y": 234.0, "cells": g1},
			{"sort_y": 360.0, "cells": g2},
		]

func _process(delta: float) -> void:
	_time += minf(delta, 0.05)
	if GameState.top() == GameState.Mode.OVERWORLD:
		var p := get_tree().get_first_node_in_group("player") as Node2D
		if p != null and p.has_method("add_external_drift"):
			var drift_y := sin(_time * 1.45) * 38.0
			p.call("add_external_drift", Vector2(0.0, drift_y))

func _draw() -> void:
	var f := NpcVisual._font()
	for cell in _abyss_cells:
		var pos: Vector2 = cell[0]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), cell[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])

	for cell in _fg_cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])
