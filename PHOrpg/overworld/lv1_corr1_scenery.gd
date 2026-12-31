class_name Lv1Corr1Scenery
extends Node2D
## 第 1 关主线过渡：阻尼风廊 · 前景地表层（z_index = -5，v16 粗粝字符画基准）。
## - 连接 lv1_plain（西/北接入）与 lv1_rotary（东侧通向旋转回廊）；
## - 东西两端引桥延伸出画面边缘，中段设 2 道 3/4 北延防风挡墙（带 Lv1WallOccluder 遮挡）；
## - 东侧地表逐渐浮现弧形极坐标刻度纹，无字预告下一张图「旋转回廊」。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -22
const COL_MAX := 156
const ROW_MIN := 4
const ROW_MAX := 38

const C_CONCRETE_BG := Color("#262f40")
const C_CONCRETE_FG := Color("#4e5c78")
const C_WALK_BG := Color("#344057")
const C_WALK_FG := Color("#7d8eae")
const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_CLIFF_BG := Color("#101521")
const C_CLIFF_FG := Color("#424e69")
const C_RUST_FG := Color("#b86342")
const C_WALL_TOP_BG := Color("#9e5a3c")
const C_WALL_TOP_FG := Color("#f0e6d2")
const C_WALL_FRONT_BG := Color("#522c22")
const C_WALL_FRONT_FG := Color("#c97e5c")
const C_AMBER := Color("#f0b43c")
const C_BONE := Color("#efe6d2")
const C_CABLE_BG := Color("#161b26")
const C_CABLE_FG := Color("#7484a3")
const C_MECH_GLYPH := Color("#5f7396")

const MECH_GLYPHS := [
	"ω", "θ", "τ", "α", "β", "γ", "Σ", "Φ", "Ω", "≈", "≡", "→", "⊥", "F", "p", "L", "k",
]

const DECKS := [
	Rect2(-260.0, 290.0, 380.0, 140.0),  # 西侧引桥延伸出界
	Rect2(108.0, 216.0, 560.0, 288.0),   # 西段宽风洞厅
	Rect2(648.0, 252.0, 320.0, 216.0),   # 中段收缩喉道
	Rect2(948.0, 216.0, 540.0, 288.0),   # 东段展开前厅（预告旋转回廊）
	Rect2(1476.0, 290.0, 380.0, 140.0),  # 东侧引桥延伸出界
]

const WALKWAYS := [
	Rect2(-260.0, 324.0, 2116.0, 72.0),
]

const BAFFLES := [
	Rect2(360.0, 234.0, 48.0, 126.0),
	Rect2(1176.0, 360.0, 48.0, 126.0),
]
const WALL_H := 32.0

const LAMPS := [
	Vector2(240.0, 270.0),
	Vector2(804.0, 286.0),
	Vector2(1344.0, 270.0),
]

var _fg_cells: Array = []
var _occluder: Lv1WallOccluder = null
var _time: float = 0.0

func _ready() -> void:
	z_index = -5
	_occluder = Lv1WallOccluder.new()
	_occluder.name = "WallOccluder"
	add_child(_occluder)
	_bake_grid()
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _in_any(pt: Vector2, rects: Array) -> bool:
	for rv in rects:
		if (rv as Rect2).has_point(pt):
			return true
	return false

func _bake_grid() -> void:
	_fg_cells.clear()
	var wall_buckets: Array = []
	for bv in BAFFLES:
		var b: Rect2 = bv
		wall_buckets.append({"sort_y": b.position.y + 8.0, "cells": []})

	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)
			var on_deck := _in_any(pt, DECKS)
			var has_cell := false
			var bg := C_CONCRETE_BG
			var fg := C_CONCRETE_FG
			var ch := ""

			if on_deck:
				has_cell = true
				var on_walk := _in_any(pt, WALKWAYS)
				if on_walk:
					var near_edge := (
						not _in_any(pt + Vector2(0.0, -CELL_H), WALKWAYS)
						or not _in_any(pt + Vector2(0.0, CELL_H), WALKWAYS)
					)
					if near_edge and (h % 5 != 0):
						bg = C_CURB_BG
						fg = C_CURB_FG if (h % 4 != 0) else C_RUST_FG
						ch = "░" if (h % 2 == 0) else "▒"
					else:
						bg = C_WALK_BG
						fg = C_WALK_FG
						if posmod(c, 8) == 0 and (h % 3 != 0):
							ch = "│"
							fg = bg.darkened(0.32)
						elif _h2(c / 3, r) % 23 == 0 and (h % 2 == 0):
							ch = MECH_GLYPHS[_h2(c / 3, r * 3 + 7) % MECH_GLYPHS.size()]
							fg = C_MECH_GLYPH.lerp(bg, 0.25)
						else:
							var w_pool := ["·", " ", " ", ".", "∙", " ", ",", " "]
							ch = w_pool[h % w_pool.size()]
				else:
					bg = C_CONCRETE_BG
					var seg_h := _h2(c / 4, r / 2)
					if (posmod(r, 3) == 1 and seg_h % 7 == 0 and (h % 3 != 0)) or (h % 13 == 0):
						ch = MECH_GLYPHS[(seg_h if h % 2 == 0 else h) % MECH_GLYPHS.size()]
						fg = C_RUST_FG.lerp(bg, 0.22) if (h % 19 == 0) else C_MECH_GLYPH
					else:
						fg = C_RUST_FG if (h % 29 == 0) else C_CONCRETE_FG
						var c_pool := [".", ",", ":", "·", "'", " ", "░", " "]
						ch = c_pool[h % c_pool.size()]

				# 风洞格栅通风口
				if (c >= 42 and c <= 46 and r >= 23 and r <= 24) or (c >= 86 and c <= 90 and r >= 15 and r <= 16):
					bg = Color("#121724")
					fg = Color("#62708c")
					ch = "╬" if ((c + r) % 2 == 0) else "▓"

				# 电缆槽
				if r == 16 and c >= 14 and c <= 122:
					bg = C_CABLE_BG
					fg = C_AMBER if (h % 11 == 0) else C_CABLE_FG
					ch = "═"

				var is_n := not _in_any(pt + Vector2(0.0, -CELL_H), DECKS)
				var is_s := not _in_any(pt + Vector2(0.0, CELL_H), DECKS)
				var is_w := not _in_any(pt + Vector2(-CELL_W, 0.0), DECKS)
				var is_e := not _in_any(pt + Vector2(CELL_W, 0.0), DECKS)
				if is_n:
					bg = bg.darkened(0.15)
					fg = C_AMBER if (h % 17 == 0) else Color("#95a6c4")
					ch = "╤" if (posmod(c, 4) == 0) else "═"
				elif is_s:
					bg = C_CURB_BG
					fg = C_BONE if (h % 3 != 0) else C_RUST_FG
					ch = "▀" if (h % 4 != 0) else "▓"
				elif is_w or is_e:
					bg = C_CURB_BG.darkened(0.10)
					fg = Color("#8fa0bf")
					ch = "▌" if is_w else "▐"
			else:
				var cliff_depth := 0
				for d in range(1, 5):
					if _in_any(pt + Vector2(0.0, -float(d) * CELL_H), DECKS):
						cliff_depth = d
						break
				if cliff_depth in [1, 2, 3]:
					has_cell = true
					bg = C_CLIFF_BG
					fg = C_RUST_FG if (h % 8 == 0) else C_CLIFF_FG
					ch = "╠" if (cliff_depth == 1 and posmod(c, 4) == 0) else ("║" if cliff_depth == 2 else "═")
				elif cliff_depth == 4:
					has_cell = true
					bg = Color(0.02, 0.03, 0.06, 0.72)
					fg = Color("#181f2e")
					ch = "░" if (h % 3 == 0) else ""

			var wall_hit := -1
			for bi in range(BAFFLES.size()):
				var b: Rect2 = BAFFLES[bi]
				var top_r := Rect2(b.position.x, b.position.y - WALL_H, b.size.x, b.size.y)
				var front_r := Rect2(b.position.x, b.end.y - WALL_H, b.size.x, WALL_H)
				var shadow_r := Rect2(b.position.x, b.end.y, b.size.x, CELL_H)
				if front_r.has_point(pt):
					has_cell = true
					wall_hit = bi
					bg = C_WALL_FRONT_BG
					fg = C_WALL_FRONT_FG
					ch = "▓" if (b.end.y - wy < 16.0) else ("╬" if (posmod(c, 2) == 0) else "▒")
				elif top_r.has_point(pt):
					has_cell = true
					wall_hit = bi
					bg = C_WALL_TOP_BG
					var near_lip := (top_r.end.y - wy <= 16.0)
					fg = C_AMBER if near_lip else C_WALL_TOP_FG
					ch = "▀" if near_lip else ("█" if (h % 4 == 0) else "▓")
				elif shadow_r.has_point(pt) and has_cell:
					bg = bg.darkened(0.42)
					fg = fg.darkened(0.42)

			if not has_cell:
				continue

			if on_deck and wall_hit < 0:
				var best_light := 0.0
				for lv in LAMPS:
					var d_l := pt.distance_to(lv as Vector2)
					if d_l < 130.0:
						best_light = maxf(best_light, 1.0 - d_l / 130.0)
				if best_light > 0.02:
					var dither: float = (float(h % 10) - 5.0) * 0.03
					var q: float = floorf(clampf(best_light + dither, 0.0, 1.0) * 3.5) / 3.5
					bg = bg.lerp(Color("#59492e"), q * 0.50)
					fg = fg.lerp(C_BONE, q * 0.62)

			var jitter := (float(h % 13) - 6.0) * 0.007
			bg = Color(clampf(bg.r + jitter, 0.0, 1.0), clampf(bg.g + jitter, 0.0, 1.0), clampf(bg.b + jitter, 0.0, 1.0), bg.a)
			var cell_dict := {"x": px, "y": py, "bg": bg, "fg": fg, "ch": ch}
			_fg_cells.append(cell_dict)
			if wall_hit >= 0:
				(wall_buckets[wall_hit]["cells"] as Array).append(cell_dict)
	if _occluder != null:
		_occluder.wall_groups = wall_buckets

func _draw() -> void:
	var f := NpcVisual._font()
	for cv in _fg_cells:
		var cell: Dictionary = cv
		var px: float = cell["x"]
		var py: float = cell["y"]
		draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), cell["bg"], true)
		var ch: String = cell["ch"]
		if ch != "" and ch != " ":
			draw_string(f, Vector2(px, py + CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell["fg"])

	for bv in BAFFLES:
		var b: Rect2 = bv
		draw_rect(Rect2(b.position.x, b.end.y, b.size.x, 6.0), Color(0.03, 0.04, 0.08, 0.68), true)

	# 东段地面微弱极坐标弧纹（无字预告下一张「旋转回廊」）
	var c_arc := Color(0.45, 0.62, 0.85, 0.25)
	for rad in [84.0, 132.0]:
		draw_arc(Vector2(1480.0, 360.0), rad, PI * 0.68, PI * 1.32, 20, c_arc, 1.5)
	# 微弱气流丝
	for i in range(6):
		var wx := fposmod(1600.0 - _time * 220.0 + float(i) * 260.0, 1620.0)
		var wy := 260.0 + float((i * 53) % 200)
		draw_string(f, Vector2(wx, wy), "≈──", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.80, 0.78, 0.68, 0.26))
